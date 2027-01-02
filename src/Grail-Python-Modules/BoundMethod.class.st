"A first-class handle to a Smalltalk method on a specific receiver, used to
support Python ""function as value"" semantics in the dispatch model.

Background. Python lets you read a function as a value:

    f = abs
    f(-5)              # 5

In the current dispatch model (see docs/Rewrite_Dispatch_Model.md), the
direct call `abs(-5)` compiles to a fast-path Smalltalk method send
`(builtins instance) abs: -5`. But the assignment `f = abs` requires
something callable to be stored in the local `f`. We can't store a
CompiledMethod and send `value:` to it directly (current GemStone does
not allow that), so we wrap it in a small object that knows its receiver
and selector.

Selectors for common arities (0..3 positional args) are precomputed at
construction time, avoiding the ~230 ns per-call cost of building them
dynamically via WriteStream + asSymbol. The dispatch path tries the
precomputed fixed-arity selector first; if that selector has no matching
method, it falls back to the `_name:kw:` varargs convention (also
precomputed).

"
Class {
	#name : 'BoundMethod',
	#superclass : 'Object',
	#instVars : [
		'receiver',
		'selector',
		'sel0',
		'sel1',
		'sel2',
		'sel3',
		'selVarargs',
		'definingClass',
		'pinGeneration'
	],
	#classVars : [
		'GrailPinnedSelectors',
		'GrailPinGeneration'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Annotations' }
BoundMethod class >> ___annotationsCacheFor___: aFunction create: aBoolean [
	"Where this session keeps aFunction's COMPILED annotations dict: ``{ table.
	key }'', or nil when there is no such place (a handle bound to nothing) or,
	with aBoolean false, none was made yet.  See ___sessionAnnotationsOf___:compute:.

	Keyed by the function's annotate object when it has one: that is shared
	exactly as CPython's function object is -- ``C.m'', ``C().m'' and ``D.m''
	answer the same interned one (___internedAnnotateForClass___:name:), and a
	module function's is its def's block -- and a redefinition makes a new one,
	so it starts a new dict.  A function with nothing annotated has no annotate
	object, and is keyed by the module or class it is read through and its name.

	The annotate object is not kept alive by its entry: held strongly, every one
	whose annotations were read stayed for the session, with the class it was
	compiled in."

	| temps token owner table perOwner |
	temps := SessionTemps current.
	token := aFunction @env1:___annotationsCacheToken___.
	(token isNil or: [token == None]) ifFalse: [
		table := aBoolean
			ifTrue: [temps at: #'GrailFunctionAnnotationsCache'
				ifAbsentPut: [GrailFunctionTable new]]
			ifFalse: [temps at: #'GrailFunctionAnnotationsCache' otherwise: nil].
		^ table isNil ifTrue: [nil] ifFalse: [{ table. token }]].
	owner := aFunction @env1:___annotationsCacheOwner___.
	owner isNil ifTrue: [^ nil].
	table := aBoolean
		ifTrue: [temps at: #'GrailUnannotatedFunctionAnnotationsCache'
			ifAbsentPut: [IdentityKeyValueDictionary new]]
		ifFalse: [temps at: #'GrailUnannotatedFunctionAnnotationsCache' otherwise: nil].
	table isNil ifTrue: [^ nil].
	perOwner := aBoolean
		ifTrue: [table at: owner ifAbsentPut: [KeyValueDictionary new]]
		ifFalse: [table at: owner otherwise: nil].
	perOwner isNil ifTrue: [^ nil].
	^ { perOwner. aFunction @env1:___annotationsCacheName___ }

]

{ #category : 'Grail-Annotations' }
BoundMethod class >> ___annotationsComputedBy___: anAnnotate [
	"anAnnotate called with Format.VALUE, which must answer a dict -- CPython's
	TypeError names what it answered instead."

	| annotations |
	annotations := anAnnotate @env1:___pyCallValue___: { 1 } kw: nil.
	(annotations isKindOf: KeyValueDictionary) ifFalse: [
		TypeError @env1:___signal___: ('__annotate__ returned non-dict of type '''
			, ((Python at: #bytes) @env1:___pyTypeNameOf___: annotations) , '''')].
	^ annotations

]

{ #category : 'Grail-Annotations' }
BoundMethod class >> ___annotationsOf___: aFunction ifNotAssigned: aBlock [
	"What ``f.__annotations__'' answers for aFunction, a function that keeps its
	attributes in dynamic instVars: the dict an assignment cached, or what an
	ASSIGNED __annotate__ computes -- None answers an empty dict, a callable is
	called with Format.VALUE and must answer a dict (function___annotations___
	get, Objects/funcobject.c) -- cached as CPython caches it.  With nothing
	assigned, aBlock answers the compiled annotations, which the callers cache
	for the SESSION (___sessionAnnotationsOf___:compute:), not here: a module
	function can sit in committed globals, and a read that cached on the handle
	would be a write on every first read there (#851)."

	| annotate annotations |
	(aFunction dynamicInstVarAt: #'__annotations__') ifNotNil: [:cached | ^ cached].
	annotate := aFunction dynamicInstVarAt: #'__annotate__'.
	annotate isNil ifTrue: [^ aBlock value].
	annotations := annotate == None
		ifTrue: [(Python at: #'PyDict') new]
		ifFalse: [self ___annotationsComputedBy___: annotate].
	aFunction dynamicInstVarAt: #'__annotations__' put: annotations.
	^ annotations

]

{ #category : 'Grail-Python Names' }
BoundMethod class >> ___callableTypeAttributeFor___: aTypeName [
	"The _types module's name for the class CPython calls aTypeName, for
	___callableTypeNamed___:.  Anything else Grail implements natively is a
	builtin_function_or_method."

	#( #('function' #FunctionType) #('method' #MethodType)
		#('method-wrapper' #MethodWrapperType) #('method_descriptor' #MethodDescriptorType)
		#('wrapper_descriptor' #WrapperDescriptorType)
		#('classmethod_descriptor' #ClassMethodDescriptorType) )
			do: [:pair | (pair at: 1) = aTypeName ifTrue: [^ pair at: 2]].
	^ #BuiltinFunctionType

]

{ #category : 'Grail-Annotations' }
BoundMethod class >> ___checkAnnotationWrite___: aSymbol value: aValue [
	"The setters' refusals for the two PEP 649 names, which every kind of
	function shares (function___annotate___set_impl and
	function___annotations___set_impl, Objects/funcobject.c): __annotate__ takes
	None or a callable, __annotations__ None or a dict.  Grail took anything, so
	``f.__annotate__ = 42'' was stored and called later."

	aSymbol == #'__annotate__' ifTrue: [
		(aValue == None or: [((Python at: #builtins) ___instance___) @env1:callable: aValue])
			ifFalse: [TypeError @env1:___signal___: '__annotate__ must be callable or None']].
	aSymbol == #'__annotations__' ifTrue: [
		(aValue == None or: [aValue isKindOf: KeyValueDictionary])
			ifFalse: [TypeError @env1:___signal___: '__annotations__ must be set to a dict object']]

]

{ #category : 'Grail-Attribute Access' }
BoundMethod class >> ___checkFunctionAttrWritable___: attrName writing: aValue [
	"CPython's func_set_* guards, which Grail had none of: EVERY write to a
	function attribute was accepted, including the ones that leave the object
	incoherent.  ``f.__name__ = 7'' put an integer where every traceback, repr
	and pickle expects a string; ``f.__code__ = 7'' replaced the code object
	with a number; ``f.__closure__ = ()'' discarded the cells the body reads.
	None of it raised, and the damage surfaced later, somewhere else.

	Two kinds of rule, and CPython uses a DIFFERENT exception for each, so
	they are not interchangeable:

	  * READ-ONLY (__closure__, __globals__, __builtins__) -> AttributeError,
	    because the attribute has no setter at all;
	  * TYPE-CHECKED (__name__, __qualname__, __code__, __defaults__,
	    __kwdefaults__, __dict__) -> TypeError, because there IS a setter and
	    the value was the wrong shape.

	``__class__'' is a TypeError too: a function's layout is fixed, and CPython
	refuses with ``__class__ assignment only supported for mutable types''.

	Lives on BoundMethod because that is the class a MODULE-LEVEL ``def'' is
	in Grail -- which is what Python calls a function.  A closure is an
	ExecBlock, a KERNEL class whose Grail extensions are filed into the shared
	extent by install_base.sh rather than per user, so it is left alone here;
	closures keep the old permissive behaviour and are called out in the tests."

	| sym pyClass |
	"The type classes are looked up at RUNTIME rather than named as compile-time
	globals: BoundMethod.gs is filed BEFORE Tuple.gs and PyDict.gs, so naming
	them directly is an ``undefined symbol'' at install time.  A class that
	cannot be resolved skips its check rather than failing the write."
	pyClass := [:n | Python @env0:at: n otherwise: nil].
	sym := attrName asSymbol.
	((self ___readOnlyFunctionAttrNames___) includes: sym) ifTrue: [
		AttributeError @env1:___signal___:
			('attribute ''' , sym asString , ''' of ''function'' objects is not writable')].
	sym == #'__class__' ifTrue: [
		TypeError @env1:___signal___:
			'__class__ assignment only supported for mutable types or ModuleType subclasses'].
	(sym == #'__name__' or: [sym == #'__qualname__']) ifTrue: [
		(aValue isKindOf: CharacterCollection) ifFalse: [
			TypeError @env1:___signal___: (sym asString , ' must be set to a string object')]].
	sym == #'__defaults__' ifTrue: [
		self
			___requireNoneOr___: aValue
			kind: (pyClass value: #'tuple')
			message: '__defaults__ must be set to a tuple object'].
	sym == #'__kwdefaults__' ifTrue: [
		self
			___requireNoneOr___: aValue
			kind: (pyClass value: #'PyDict')
			message: '__kwdefaults__ must be set to a dict object'].
	sym == #'__dict__' ifTrue: [
		| d bcls |
		d := pyClass value: #'PyDict'.
		(d notNil and: [(aValue isKindOf: d) not]) ifTrue: [
			"CPython names the offending type in this one, and so does the
			closure path in ExecBlockAttrs -- the same rule reported two
			different ways read as two different rules."
			bcls := pyClass value: #'bytes'.
			TypeError @env1:___signal___: (bcls isNil
				ifTrue: ['__dict__ must be set to a dictionary']
				ifFalse: ['__dict__ must be set to a dictionary, not a '''
					, (bcls @env1:___pyTypeNameOf___: aValue) , ''''])]].
	sym == #'__code__' ifTrue: [
		| c |
		c := pyClass value: #'PyCode'.
		(c notNil and: [(aValue isKindOf: c) not]) ifTrue: [
			TypeError @env1:___signal___: '__code__ must be set to a code object']].
	self ___checkAnnotationWrite___: sym value: aValue.
	^ self

]

{ #category : 'Grail-Annotations' }
BoundMethod class >> ___deleteAnnotationsOf___: aFunction [
	"``del f.__annotations__'': the dict goes and so does __annotate__, which then
	reads None -- never an error, as CPython's setter takes a NULL like a None."

	self ___dropAnnotationsOf___: aFunction.
	aFunction dynamicInstVarAt: #'__annotate__' put: None

]

{ #category : 'Grail-Annotations' }
BoundMethod class >> ___dropAnnotationsOf___: aFunction [
	"Forget the dict aFunction's __annotations__ cached, so the next read
	computes it again."

	(aFunction dynamicInstVarAt: #'__annotations__') isNil ifFalse: [
		aFunction removeDynamicInstVar: #'__annotations__']

]

{ #category : 'Grail-Attribute Access' }
BoundMethod class >> ___methodDescriptorNames___ [
	"The names the METHOD type itself exposes, as against ones it merely
	forwards.  CPython's method object carries __func__, __self__ and __doc__
	as read-only descriptors, so assigning to them is ``attribute 'X' of
	'method' objects is not writable'' -- an attribute that is there and has no
	setter.  Any other name is ``no attribute 'X' and no __dict__ for setting
	new attributes'', which is a different complaint and a different message."

	^ #( #'__func__' #'__self__' #'__doc__' )

]

{ #category : 'Grail-Attribute Access' }
BoundMethod class >> ___nativeFunctionsWithADict___ [
	"By module, the functions Grail writes in Smalltalk that have a __dict__ in
	CPython, which writes them in Python -- or has a class or an instance where
	Grail has a function (enum.auto, exit).  type() calls them built-in
	functions, as it does every function of a NativeModule, and those have no
	__dict__ (BoundMethod >> ___lacksDict___).

	Measured against CPython 3.14.  A function missing here answers as a
	built-in one does; a module that moves to CPython's own source needs its
	entry no longer."

	^ SessionTemps current at: #'___GrailNativeFunctionsWithADict___' ifAbsentPut: [ | d |
		d := IdentityKeyValueDictionary new.
		#(	#(#builtins #exit #help #quit)
			#(#copyreg #'add_extension' #'clear_extension_cache' #constructor #pickle
				#'pickle_complex' #'pickle_super' #'remove_extension')
			#(#enum #'_simple_enum' #'_test_simple_enum' #auto #'global_enum' #member
				#nonmember #'show_flag_values' #unique #verify)
			#(#functools #cache #'lru_cache' #singledispatch #singledispatchmethod
				#'total_ordering' #'update_wrapper' #wraps)
			#(#html #escape #unescape)
			#(#os #fdopen #fsdecode #fsencode #getenv #makedirs #walk)
			#(#'os_path' #abspath #basename #dirname #isabs #isdir #isfile #islink #join
				#normcase #split #splitdrive #splitext)
			#(#secrets #choice #randbelow #randbits #'token_bytes' #'token_hex'
				#'token_urlsafe')
			#(#warnings #'_deprecated' #filterwarnings #formatwarning #resetwarnings
				#showwarning #simplefilter)
		) do: [:row |
			d at: row first put: (IdentitySet withAll: (row copyFrom: 2 to: row size))].
		d]

]

{ #category : 'Grail-Attribute Access' }
BoundMethod class >> ___noteAssignedCode___: aCode of: compiledCode [
	"``f.__code__ = aCode'' on a function whose def is compiled to a method;
	compiledCode is the code that def has in its class's table, or nil.

	The function object keeps aCode, and a call still runs the method: Grail
	has no bytecode to run instead.  What a call makes -- a generator, a frame
	-- starts from the method and finds compiledCode there, so the assignment is
	recorded against that as well, for the session, and both report aCode as
	CPython's do (#3680).  By identity: two defs can have equal codes.

	The def's name is kept in a set of its own.  Every generator made by a
	method asks that set first, and asyncio's import assigns one __code__
	(types.coroutine), so the question has to be cheap when the answer is no."

	| temps table names |
	compiledCode isNil ifTrue: [^ self].
	temps := SessionTemps current.
	table := temps at: #'GrailAssignedCodes' otherwise: nil.
	table isNil ifTrue: [
		aCode == compiledCode ifTrue: [^ self].
		table := IdentityKeyValueDictionary new.
		temps at: #'GrailAssignedCodes' put: table].
	names := temps at: #'GrailAssignedCodeNames' otherwise: nil.
	names isNil ifTrue: [
		names := Set new.
		temps at: #'GrailAssignedCodeNames' put: names].
	names add: (compiledCode dynamicInstVarAt: #'co_name') asString.
	"Assigning the compiled code back is recorded too, so that a generator
	made before still tells its code apart from a later one."
	table at: compiledCode put: aCode

]

{ #category : 'Grail-Python Attribute Hook' }
BoundMethod class >> ___pythonValueAttrs___ [
	"``__name__'' / ``__qualname__'' / ``__module__'' are Python
	identifying-metadata *value* attributes: ``f.__name__'' is the name
	STRING, not a callable.  Decorators (functools.wraps) and flask's
	``_endpoint_from_view_func'' read ``view_func.__name__'' and key
	``view_functions'' by it.  Without this hook ``___pyAttrLoad___''
	wraps the dunder as a BoundMethod, so the lookup key becomes a
	BoundMethod instead of 'hello' and dispatch KeyErrors.  These
	selectors are answered by the env-1 accessors below."

	^ IdentitySet new
		add: #'__name__';
		add: #'__qualname__';
		add: #'__module__';
		add: #'__func__';
		add: #'__self__';
		add: #'__annotations__';
		add: #'__annotate__';
		add: #'__signature_spec__';
		add: #'__defaults__';
		add: #'__kwdefaults__';
		add: #'__doc__';
		add: #'__text_signature__';
		add: #'__code__';
		add: #'__closure__';
		"``__globals__'' is a value for the same reason ``__closure__'' beside it
		 is: it answers the module's namespace DICT, and without this hook
		 ___pyAttrLoad___ wraps the accessor as a BoundMethod -- measured, before
		 this line, as ``type(top.__globals__).__name__ == 'BoundMethod''' and
		 ``top.__globals__ is globals()'' False, which reads as an identity bug
		 rather than as an attribute that was never evaluated."
		add: #'__globals__';
		"``__builtins__'' answers a namespace DICT too, and needs the hook for
		 the identical reason as ``__globals__'' above: unlisted, the accessor
		 comes back wrapped as a BoundMethod, so ``f.__builtins__ is
		 __builtins__'' is False and the attribute looks broken rather than
		 unevaluated."
		add: #'__type_params__';
		add: #'__builtins__';
		add: #'__dict__';
		yourself

]

{ #category : 'Grail-Attribute Access' }
BoundMethod class >> ___readOnlyFunctionAttrNames___ [
	"The FUNCTION attributes CPython exposes with a getter and no setter, so
	that assignment and deletion both answer AttributeError.  test_funcattrs
	checks both directions for each -- its cannot_set_attr helper fails unless
	setattr and delattr each raise."

	^ #( #'__closure__' #'__globals__' #'__builtins__' )

]

{ #category : 'Grail-Attribute Access' }
BoundMethod class >> ___refuseAttribute___: attrName of: typeName [
	"Signal CPython's error for storing or deleting attrName on a callable whose
	type has no __dict__ (___lacksDict___, #3623): typeName is one of
	'builtin_function_or_method', 'method-wrapper', 'method_descriptor' and
	'wrapper_descriptor'.

	Which error depends on what the type itself has under the name: a getset
	descriptor with no setter, a read-only member, a method, or nothing.  The
	names of each are measured on CPython 3.14."

	| attr isDescriptor |
	attr := attrName asString.
	isDescriptor := typeName = 'method_descriptor' or: [typeName = 'wrapper_descriptor'].
	((isDescriptor and: [#('__name__' '__objclass__') includes: attr])
		or: [typeName = 'method-wrapper' and: [attr = '__self__']]) ifTrue: [
			^ AttributeError @env1:___signal___: 'readonly attribute'].
	((#('__doc__' '__qualname__' '__text_signature__') includes: attr)
		or: [(isDescriptor not and: [attr = '__name__'])
		or: [(typeName = 'builtin_function_or_method' and: [attr = '__self__'])
		or: [typeName = 'method-wrapper' and: [attr = '__objclass__']]]]) ifTrue: [
			^ AttributeError @env1:___signal___:
				'attribute ''' , attr , ''' of ''' , typeName , ''' objects is not writable'].
	((#('__call__' '__delattr__' '__dir__' '__eq__' '__format__' '__ge__' '__getattribute__'
		'__getstate__' '__gt__' '__hash__' '__init__' '__init_subclass__' '__le__' '__lt__'
		'__ne__' '__new__' '__reduce__' '__reduce_ex__' '__repr__' '__setattr__'
		'__sizeof__' '__str__' '__subclasshook__') includes: attr)
			or: [isDescriptor and: [attr = '__get__']]) ifTrue: [
				^ AttributeError @env1:___signal___:
					'''' , typeName , ''' object attribute ''' , attr , ''' is read-only'].
	^ AttributeError @env1:___signal___:
		'''' , typeName , ''' object has no attribute ''' , attr
			, ''' and no __dict__ for setting new attributes'

]

{ #category : 'Grail-Attribute Access' }
BoundMethod class >> ___requireNoneOr___: aValue kind: aClassOrNil message: aMessage [
	"aValue must be None/nil or an instance of aClassOrNil.  A nil class means
	the type is not resolvable yet (see ___checkFunctionAttrWritable___), and
	an unresolvable type is not a reason to reject a write."

	aClassOrNil isNil ifTrue: [^ self].
	(aValue isNil or: [aValue == None]) ifTrue: [^ self].
	(aValue isKindOf: aClassOrNil) ifTrue: [^ self].
	^ TypeError @env1:___signal___: aMessage

]

{ #category : 'Grail-Annotations' }
BoundMethod class >> ___sessionAnnotationsOf___: aFunction compute: aBlock [
	"aFunction's compiled annotations dict -- aBlock computes it -- the SAME dict
	on every read in this session, as CPython's function caches it on the first
	read: ``f.__annotations__ is f.__annotations__'', and a key added to it is
	still there on the next read (#2922).  It was a new dict every time, for
	module functions and methods alike; a nested def's is memoized in its slot
	table (ExecBlock >> __annotations__).

	Held in SessionTemps, keyed as ___annotationsCacheFor___:create: says, and
	never on the function: a module function or a class a deployed module
	committed must not be written by a read (#851).  So each session computes
	its own on its first read, as it does the annotate function.  A failing
	aBlock (a NameError in an annotation) stores nothing, so every read raises."

	| slot table key found |
	slot := self ___annotationsCacheFor___: aFunction create: true.
	slot isNil ifTrue: [^ aBlock value].
	table := slot at: 1.
	key := slot at: 2.
	found := table at: key otherwise: nil.
	found isNil ifFalse: [^ found].
	found := aBlock value.
	table at: key put: found.
	^ found

]

{ #category : 'Grail-Annotations' }
BoundMethod class >> ___setAnnotate___: aValue of: aFunction [
	"``f.__annotate__ = v'', after the write check: a callable drops the cached
	__annotations__, so the next read calls it; None keeps the cache, as
	CPython's setter does."

	"None KEEPS a dict already read -- which this session holds apart from the
	handle (___sessionAnnotationsOf___:compute:), so it moves onto the handle,
	where the reader looks before __annotate__.  Read nothing yet, and there is
	nothing to keep: the next read answers an empty dict, as CPython's does."
	(aValue == None and: [(aFunction dynamicInstVarAt: #'__annotations__') isNil]) ifTrue: [
		(self ___annotationsCacheFor___: aFunction create: false) ifNotNil: [:slot |
			((slot at: 1) at: (slot at: 2) otherwise: nil) ifNotNil: [:read |
				aFunction dynamicInstVarAt: #'__annotations__' put: read]]].
	aFunction dynamicInstVarAt: #'__annotate__' put: aValue.
	aValue == None ifFalse: [self ___dropAnnotationsOf___: aFunction]

]

{ #category : 'Grail-Annotations' }
BoundMethod class >> ___setAnnotations___: aValue of: aFunction [
	"``f.__annotations__ = d'', after the write check: d is the dict from now on
	and __annotate__ reads None.  None is a delete, as in CPython."

	aValue == None ifTrue: [^ self ___deleteAnnotationsOf___: aFunction].
	aFunction dynamicInstVarAt: #'__annotations__' put: aValue.
	aFunction dynamicInstVarAt: #'__annotate__' put: None

]

{ #category : 'Grail-Attribute Access' }
BoundMethod class >> ___signalUnwritable___: attrName [
	"CPython's error for storing or deleting one of ___methodDescriptorNames___ on
	a bound method: __doc__ is a getset descriptor, the other two read-only
	members, and each kind words it in its own way."

	^ AttributeError @env1:___signal___: (attrName asString = '__doc__'
		ifTrue: ['attribute ''__doc__'' of ''method'' objects is not writable']
		ifFalse: ['readonly attribute'])

]

{ #category : 'Grail-Python Names' }
BoundMethod >> ___instanceCallableTypeName___ [
	"CPython's type for a method bound to an INSTANCE: ``method'' for a def
	compiled from Python, which has a code object, and otherwise a native
	method -- ``method-wrapper'' for a slot, a bound slot wrapper, and
	``builtin_function_or_method'' for the rest.

	Decided by the METHOD -- whether the class implementing it is one of
	CPython's built-in types (UnboundMethod >> ___isBuiltinTypeMethod___) --
	and not by whether the receiver's class backs a kernel type: ``set().add''
	is set's native method although no kernel class stands behind Grail's set,
	and it was reported as a bound Python method.  Every method bound to a C
	extension's object is native: the class behind it is the shim's proxy."

	((receiver isKindOf: ShimForeignObject)
		or: [(UnboundMethod @env1:definingClass: receiver class selector: selector)
			___isBuiltinTypeMethod___]) ifFalse: [^ 'method'].
	^ self ___isSlotWrapper___
		ifTrue: ['method-wrapper']
		ifFalse: ['builtin_function_or_method']

]

{ #category : 'Grail-Testing' }
BoundMethod >> ___isHandleOf___: aSymbol in: aModule [
	"See Object >> ___isHandleOf___:in:.  A module's slot holds me once the
	program has read the def as a value (module >> ___functionHandleFor___:),
	and my call would end in the same send.

	Not when that send could differ: __defaults__ or __kwdefaults__ assigned in
	a shape that only my own call path binds (___writeDefaultsThrough___:value:
	leaves the attribute here), or a selector pinned in this session
	(___pinnedSelectorFor___:receiver:)."

	^ receiver == aModule
		and: [selector == aSymbol
		and: [GrailPinnedSelectors == nil
		and: [(self dynamicInstVarAt: #'__defaults__') == nil
		and: [(self dynamicInstVarAt: #'__kwdefaults__') == nil]]]]

]

{ #category : 'Grail-Python Names' }
BoundMethod >> ___isSlotWrapper___ [
	"A native slot method: one of UnboundMethod class >> ___slotWrapperNames___
	that the receiver's type does not define as an ordinary method instead."

	^ (UnboundMethod ___slotWrapperNames___ includes: selector)
		and: [(UnboundMethod ___methodDescriptorOverrides___ includes:
			((receiver @env1:__class__) @env1:__name__) asString , '.' , selector) not]

]

{ #category : 'Grail-Private' }
BoundMethod >> _receiverHasSelector: aSymbol [
	"True if the receiver's class chain implements `aSymbol` in env 1.
	Walks ``whichClassIncludesSelector:environmentId:`` so inherited
	methods (e.g. ``values`` on KeyValueDictionary, invoked through
	an IdentityKeyValueDictionary instance) are visible."

	^ ((receiver class) whichClassIncludesSelector: aSymbol environmentId: 1) notNil

]

{ #category : 'Grail-Private' }
BoundMethod >> _selectorForArgCount: nargs [
	"Return the selector for the given arity.  0..3 are precomputed
	at construction time (sel0/sel1/sel2/sel3 — the hot path).
	4..16 are built lazily here; higher arities are rare enough that
	the per-call string concatenation cost is fine — and the lookup
	path tries the varargs form first when defaults are present, so
	this only fires for true fixed-arity calls (Python ``def f(a, b,
	c, d, e, f, g, h, i):'' compiles to ``f:_:_:_:_:_:_:_:_:'').

	NIL past GemStone's 1,024-character Symbol limit, near 512 arguments: no
	method can have that selector, and building it raised an uncatchable
	ImproperOperation (#1540).  Every caller already treats nil as ``no
	fixed-arity form'' and goes on to the varargs one.  The same limit as
	CallAst class >> ___fixedAritySelectorFits___:arity: at compile time."

	| s |
	nargs == 0 ifTrue: [^ sel0].
	nargs == 1 ifTrue: [^ sel1].
	nargs == 2 ifTrue: [^ sel2].
	nargs == 3 ifTrue: [^ sel3].
	nargs < 0 ifTrue: [^ nil].
	selector asString size + 1 + (2 * (nargs - 1)) > 1024 ifTrue: [^ nil].
	"Build ``name:'' followed by ``_:'' repeated (nargs - 1) times."
	s := selector asString , ':'.
	2 to: nargs do: [:_ | s := s , '_:'].
	^ s asSymbol

]

{ #category : 'Grail-Private' }
BoundMethod >> _setDefiningClass: aClass [
	"Record the class an unbound (receiver-less) reference's selector is defined
	on -- the staticmethod-style invocation fallback in value:value:."

	definingClass := aClass

]

{ #category : 'Grail-Private' }
BoundMethod >> _setObjectNew [
	"``object.__new__''.  With no class it is refused; the unary ``__new__'' it
	would send is ``object()'' (#3844)."

	sel0 := #'___staticNewWithoutClass___'

]

{ #category : 'Grail-Private' }
BoundMethod >> _setPinGeneration: aGeneration [
	"Count as made when aGeneration was the latest pin (PyKnownCall >>
	boundMethod)."

	pinGeneration := aGeneration

]

{ #category : 'Grail-Private' }
BoundMethod >> _setReceiver: aReceiver selector: aSymbol [
	"Initialize and precompute arity-resolved selectors for arities 0..3
	plus the varargs `_name:kw:` selector. Selector building happens ONCE
	at construction time, not on every call."

	| s |
	receiver := aReceiver.
	selector := aSymbol.
	s := aSymbol asString.
	sel0 := aSymbol.
	sel1 := (s , ':') asSymbol.
	sel2 := (s , ':_:') asSymbol.
	sel3 := (s , ':_:_:') asSymbol.
	selVarargs := ('_' , s , ':kw:') asSymbol.
	"WHEN THIS CAPTURE WAS MADE, so ___pinnedSelectorFor___ can tell a capture
	that PREDATES a pin from a lookup made afterwards.  Pinning by selector alone
	cannot: after ``del D.m'' a fresh ``d.m'' must find the INHERITED method, and
	it has the same selector as the capture that must still find D's.  One class
	variable read and one store, both literal-cheap, on a path that already does
	five symbol constructions."
	pinGeneration := GrailPinGeneration

]

{ #category : 'Grail-Private' }
BoundMethod >> _setReceiver: aReceiver selector: aSymbol everyCallTo: aVarargsSelector [
	"Reads as aSymbol bound to aReceiver, but every call reaches
	aVarargsSelector with the whole argument list -- no fixed-arity selector is
	answered, so value:value: takes the varargs one, and the method there
	checks the arguments itself."

	self _setReceiver: aReceiver selector: aSymbol.
	sel0 := sel1 := sel2 := sel3 := #'___grailNoFixedArity___'.
	selVarargs := aVarargsSelector

]

{ #category : 'Grail-Initialization' }
BoundMethod >> _setReceiverOnly: aReceiver [

	receiver := aReceiver

]

{ #category : 'Grail-Private' }
BoundMethod >> _setStaticExceptionNewOn: aClass [
	"``Exc.__new__'' for a built-in exception class: reads as ``__new__'' bound
	to aClass, but every call reaches BaseException class >>
	___excStaticNew:kw: with the whole argument list, ``cls'' first."

	self _setReceiver: aClass selector: #'__new__' everyCallTo: #'___excStaticNew:kw:'

]

{ #category : 'Grail-Private' }
BoundMethod >> _setStaticNew [
	"``X.__new__'' read off a built-in value type.  A call with only the class
	-- ``str.__new__(cls)'' -- would otherwise send the same ``__new__:'' as
	``str(cls)'', which converts its argument.  With more, the fixed-arity
	``__new__:'' methods take a leading class for cls and anything else for a
	constructor argument, so ``int.__new__('ff', 16)'' was 255: the check that
	cls is a class comes first (#3893).  An arity the type has no method for
	keeps its selector and goes on to ___new__:kw:."

	sel0 := #'___staticNewWithoutClass___'.
	sel1 := #'___staticNewOf___:'.
	(receiver class whichClassIncludesSelector: sel2 environmentId: 1) notNil
		ifTrue: [sel2 := #'___staticNewOf___:_:'].
	(receiver class whichClassIncludesSelector: sel3 environmentId: 1) notNil
		ifTrue: [sel3 := #'___staticNewOf___:_:_:']

]

{ #category : 'Grail-Comparison' }
BoundMethod >> = other [
	"Smalltalk equality mirrors the Python __eq__ (receiver identity +
	selector) so a BoundMethod works as a Python set/dict key -- Grail's
	set/dict key on Smalltalk =/hash, not on __hash__/__eq__.  BoundMethods
	are transient (minted per attribute access, never stored in a committed
	hashed collection), so overriding hash carries no rehash hazard."

	^ (other isKindOf: BoundMethod)
		and: [receiver == (other receiver) and: [selector == (other selector)]]

]

{ #category : 'Grail-Accessing' }
BoundMethod >> boundTo: aReceiver [
	"A bound method like me for aReceiver, made without the symbols that
	_setReceiver:selector: builds.  I have no attributes of my own."

	^ self shallowCopy _setReceiverOnly: aReceiver

]

{ #category : 'Grail-Accessing' }
BoundMethod >> definingClass [
	"The class whose method dictionary a receiver-LESS (unbound) BoundMethod's
	selector is defined on, or nil.  Set only for a class-body plain-def sibling
	referenced as a value (NameAst emits ``receiver: nil ... definingClass:
	<class>''); it lets value:value: invoke the method staticmethod-style when
	the popped receiver's class does not implement the selector (a gnv called as
	_generate_next_value_(name, ...), where name is a plain string).  nil for
	every ordinary BoundMethod -> no behaviour change for them."

	^ definingClass

]

{ #category : 'Grail-Comparison' }
BoundMethod >> hash [
	^ receiver identityHash bitXor: selector hash

]

{ #category : 'Grail-Private' }
BoundMethod >> pinGeneration [
	"The latest pin when I was made, or nil: see _setReceiver:selector:."

	^ pinGeneration

]

{ #category : 'Grail-Accessing' }
BoundMethod >> receiver [
	^ receiver

]

{ #category : 'Grail-Accessing' }
BoundMethod >> selector [
	^ selector

]

Extension { #name : 'grail' }

{ #category : 'Grail-Fresh Import' }
grail >> ___endFreshImport___: aName keepingInstance: keep [
	"The body of _end_fresh_import / _end_fresh_import_kept."

	| name set mod classes |
	name := aName @env0:asString.
	set := SessionTemps @env0:current @env0:at: #'GrailFreshImports' otherwise: nil.
	set == nil ifFalse: [set @env0:remove: name ifAbsent: []].
	mod := importlib @env1:modules @env0:at: name @env0:asSymbol otherwise: nil.
	importlib @env1:modules @env0:removeKey: name @env0:asSymbol ifAbsent: [].
	classes := importlib @env0:___sessionModuleClasses___.
	mod == nil ifFalse: [
		(classes @env0:keys @env0:select: [:k | (classes @env0:at: k) == mod @env0:class])
			@env0:do: [:k | classes @env0:removeKey: k].
		"...and the per-session singleton registry (module class >>
		___sessionInstances___), keyed by that class: the last thing holding it."
		keep ifFalse: [
			module @env0:___sessionInstances___ @env0:removeKey: mod @env0:class ifAbsent: []]].
	^ None

]

{ #category : 'Grail-Function Support' }
grail >> ___moduleFunctionForCode___: aCode [
	"The function a MODULE-LEVEL def compiled aCode for, or nil: its module,
	bound to the def's selector.

	Such a def is a method of its module's class, and its code object an
	entry in that class's code table (BoundMethod >> __code__).  So the entry
	is looked up by co_filename and co_name and accepted only by IDENTITY: a
	later def of the same name replaces the entry, and a different code
	object under that name belongs to a different def.  The function is
	built from the selector rather than read as the module's attribute, which
	a later assignment may have rebound to anything."

	| file name |
	file := aCode @env0:dynamicInstVarAt: #'co_filename'.
	name := aCode @env0:dynamicInstVarAt: #'co_name'.
	((file @env0:isKindOf: CharacterCollection)
		@env0:and: [name @env0:isKindOf: CharacterCollection]) ifFalse: [^ nil].
	(importlib @env1:modules) @env0:do: [:mod |
		((mod @env0:isKindOf: module)
			@env0:and: [((importlib @env0:___moduleCodeFilename___: mod)
				@env0:= file) @env0:== true])
				ifTrue: [ | table |
					table := mod @env0:class ___grailMethodCodeTable___.
					(table @env0:notNil
						@env0:and: [(table @env0:at: name otherwise: nil) @env0:== aCode])
							ifTrue: [^ BoundMethod receiver: mod selector: name @env0:asSymbol]]].
	^ nil

]

{ #category : 'Grail-Slots' }
grail >> ___slotValue___: aSym of: anObject [
	"What anObject keeps in the slot, nil when it is empty.  Kept per object when
	the slot has no position -- a str subclass has no room for one -- or had none
	when the value was stored."

	| idx value |
	idx := anObject ___pySlotIndexFor___: aSym.
	value := idx == 0 ifTrue: [nil] ifFalse: [anObject ___pySlotAt___: idx].
	^ value == nil ifTrue: [anObject @env0:dynamicInstVarAt: aSym] ifFalse: [value]

]

{ #category : 'Grail-Annotations' }
grail >> _annotate_native_format: anAnnotate _: aFormat [
	"grail._annotate_native_format(annotate, format) -- what annotationlib calls
	annotate with to have it answer FORWARDREF or STRING itself: a private
	stand-in when annotate is a compiler-generated annotate function, None when
	it should simply be called with format (PyAnnotate class >>
	___nativeFormatFor___:format:).

	CPython's generated function refuses both formats, and so does Grail's when
	called with them; annotationlib's port has no fake globals to fall back on,
	so it asks for them this way instead."

	| native |
	native := PyAnnotate ___nativeFormatFor___: anAnnotate format: aFormat.
	native == nil ifTrue: [^ None].
	^ native

]

{ #category : 'Grail-Fresh Import' }
grail >> _begin_fresh_import: aName [
	"grail._begin_fresh_import(name) -- the next import of ``name'' builds a
	SESSION-LOCAL module: cold, recorded in no canonical registry, its class
	filed in the session dictionary (importlib class >>
	___isSessionLocalModule___:).  Paired with _end_fresh_import; only
	import_fresh_module calls either."

	(SessionTemps @env0:current @env0:at: #'GrailFreshImports'
		ifAbsentPut: [Set @env0:new]) @env0:add: aName @env0:asString.
	^ None

]

{ #category : 'Grail-Built Classes' }
grail >> _claim_built_class: aName [
	"grail._claim_built_class(name) -- the next class created is built by a call
	under ``name'', and keeps its identity across rebuilds of the module whose
	body is running (importlib class >> ___claimBuiltClass___:).
	collections.namedtuple calls it just before its class statement."

	importlib @env0:___claimBuiltClass___: aName.
	^ None

]

{ #category : 'Grail-Function Support' }
grail >> _code_reads_only_its_arguments: aCode [
	"grail._code_reads_only_its_arguments(code) -- True when code is a def's,
	and that def reads nothing but its own arguments (PyCode >>
	___readsOnlyItsArguments___), so its compiled body computes the same
	thing under any globals.  types.FunctionType asks."

	(aCode @env0:isKindOf: PyCode) ifFalse: [^ false].
	^ aCode @env0:___readsOnlyItsArguments___

]

{ #category : 'Grail-Function Support' }
grail >> _command_lines: aCode [
	"grail._command_lines(code) -- the lines of the code given to ./grail -c, if
	code is a function of it, else an empty list."

	^ importlib @env0:___commandLinesFor___: aCode

]

{ #category : 'Grail-Slots' }
grail >> _declares_slot: anObject _: aName [
	"grail._declares_slot(obj, name) -- is name in the __slots__ of obj's class or
	of one it inherits from?  Then _slot_read, _slot_store and _slot_delete reach
	what obj keeps there."

	^ (anObject @env0:isKindOf: Behavior) @env0:not
		@env0:and: [anObject @env0:class ___pyDeclaredSlotInChain___: aName @env0:asSymbol]

]

{ #category : 'Grail-Fresh Import' }
grail >> _end_fresh_import_kept: aName [
	"grail._end_fresh_import_kept(name) -- _end_fresh_import, but the fresh
	module STAYS its class's session singleton, so it lives for the session.

	For a copy whose code will run: a method reaches its module's globals
	through ``<module class> ___instance___'', and with the registry entry gone
	that mints ANOTHER instance and re-runs the module body.  test_statistics'
	pure-Python copy (import_fresh_module with blocked=) then compared its
	NormalDist instances against a third module's class and found them unequal.
	A plain fresh import keeps the dropping form: what test_struct checks there
	is that the module can be collected, and it never calls into it again."

	^ self ___endFreshImport___: aName keepingInstance: true

]

{ #category : 'Grail-Fresh Import' }
grail >> _end_fresh_import: aName [
	"grail._end_fresh_import(name) -- end the fresh import of ``name'', and let
	go of everything that still holds its module but the caller: the name's
	sys.modules entry (CPython's helper restores sys.modules too), its class in
	the session dictionary, and its entry in the module-singleton registry --
	found by asking the kernel for the module's referrers, since nothing else
	names them.  The class has to go as well, because generated
	code resolves names against that dictionary AHEAD of PythonModules: left
	there, a later ordinary import of the same name would compile against the
	fresh module's class."

	^ self ___endFreshImport___: aName keepingInstance: false

]

{ #category : 'Grail-Buffer Protocol' }
grail >> _export_while_reachable: aView [
	"grail._export_while_reachable(view) -- count view, a memoryview over a
	bytearray, as an export of it while the view is unreleased and anything
	reaches it, which is what CPython's refcount does for every view.
	_pyio.BytesIO.getbuffer calls it, so that the bytearray under the stream
	refuses write, truncate and close as _io's does (memoryview >>
	___keepExportWhileReachable___).  A view over anything else is left as
	it is."

	(aView isKindOf: memoryview) ifTrue: [aView ___keepExportWhileReachable___].
	^ None

]

{ #category : 'Grail-Buffer Protocol' }
grail >> _export_while_reachable: aView _: anExporter [
	"grail._export_while_reachable(view, exporter) -- the same for a view that
	exporter's __buffer__ answers over its own storage: the view's ``obj'' is
	then exporter, as an array's is in CPython, and not the bytearray in which
	Grail keeps the array's items."

	(aView isKindOf: memoryview) ifTrue: [
		aView @env0:dynamicInstVarAt: #'obj' put: anExporter].
	^ self _export_while_reachable: aView

]

{ #category : 'Grail-Import Support' }
grail >> _forget_session_import: aName [
	"grail._forget_session_import(name) -- forget that this session imported
	``name'' or any module under it, as the import machinery does when it
	unloads a module itself (importlib class >> ___forgetHashStateFor___:,
	the companion of removeModule:).  Call it after taking the module out of
	sys.modules: the next import of a deployed module then binds its committed
	instance, as a fresh session's import would, instead of raising D6's
	``removed from sys.modules in this session''
	(docs/Persistent_Modules_and_Classes.md D6 and D9).

	test.support.import_helper calls it when it takes modules out of
	sys.modules to put back what a test found there (modules_cleanup,
	CleanImport).  That is the harness restoring state, not the program
	asking for the fresh execution that D6 refuses, and the refusal cost
	test_importlib 41 errors on a stone where earlier sessions had deployed
	email.parser, csv, types and marshal.  A program's own
	``del sys.modules[m]'' still raises."

	importlib @env0:___forgetHashStateFor___: aName @env0:asString.
	^ None

]

{ #category : 'Grail-Import Support' }
grail >> _fresh_native_module: aName [
	"A freshly built copy of the NATIVE module aName, or None.

	test.support.import_helper.import_fresh_module asks for this when it is
	given ``fresh='': CPython's helper answers a NEW module object, and
	test_warnings checks exactly that -- ``assertIsNot(original_warnings,
	c_warnings)'' (CWarnTests.test_accelerated).  Grail's import machinery has
	no way to re-run a native module's import, so the helper used to answer
	the module already in sys.modules.

	None -- and the helper's old answer -- unless aName is a native module
	that has declared its instances independent (NativeModule class >>
	___hasFreshInstances___)."

	| cls |
	cls := Python @env0:at: aName @env0:asString @env0:asSymbol otherwise: nil.
	(cls @env0:isKindOf: Behavior) ifFalse: [^ None].
	(cls @env0:inheritsFrom: NativeModule) ifFalse: [^ None].
	cls ___hasFreshInstances___ ifFalse: [^ None].
	^ cls ___freshInstance___

]

{ #category : 'Grail-Function Support' }
grail >> _function_for_code: aCode [
	"grail._function_for_code(code) -- the function whose compiled body code
	describes, or None.

	CPython runs a code object; Grail has no bytecode, so the only way to run
	a def's code is to call a function compiled from that def.  Two kinds of
	def can be found from their code: a nested def whose code has been read
	(ExecBlockAttrs class >> ___recordFunction___:forCode: says which), and a
	module-level def (___moduleFunctionForCode___:).  A method's compiled
	body runs only with an instance of its class as ``self'', so a method is
	never answered: calling it with any other first argument would not be
	what CPython does.  A code object compile() made answers None -- it runs
	from its source text instead."

	| fn |
	(aCode @env0:isKindOf: PyCode) ifFalse: [^ None].
	fn := aCode @env0:___grailFunction___.
	fn == nil ifTrue: [fn := self ___moduleFunctionForCode___: aCode].
	fn == nil ifTrue: [^ None].
	^ fn

]

{ #category : 'Grail-Function Support' }
grail >> _hide_frame: aCode [
	"grail._hide_frame(code) -- leave the frames that run code out of
	tracebacks and of the live frame chain, for the rest of this session
	(BaseException class >> ___hideFrameCode___:).  For Grail's own Python
	standing in for C, which has no frame in CPython: _typing's lazy
	evaluation of a PEP 695 value (#2442).  Answers None."

	(aCode @env0:isKindOf: PyCode) ifTrue: [BaseException @env0:___hideFrameCode___: aCode].
	^ None

]

{ #category : 'Grail-Function Support' }
grail >> _is_command_line: aLine _: aNumber [
	"grail._is_command_line(line, n) -- is line the n-th line of the code given
	to ./grail -c?  traceback shows only those lines of a file <string>."

	^ importlib @env0:___isCommandLine___: aLine at: aNumber

]

{ #category : 'Grail-Import Support' }
grail >> _methods_named_by_type: aClass [
	"grail._methods_named_by_type(cls) -- cls stands in for one of CPython's
	BUILT-IN types under that type's name, so its methods are named after
	cls.__qualname__ as it reads NOW: ``array.append'', ``function.__call__'',
	``P._make'' for a namedtuple P.

	A Python def's __qualname__ is LEXICAL (#2331) -- the class it is written
	in, ``_array.append'' -- and renaming the class afterwards does not
	rename it, as in CPython.  But a class that emulates a built-in type is
	written under one name and renamed after it is built (``_array.__qualname__
	= 'array''', namedtuple's ``_NT''), and CPython's own methods there are
	descriptors named by the type.  CPython's namedtuple renames its functions
	one by one; a method attribute written here lives on a session-local
	handle and is lost with the session, while a deployed module's body does
	not run again -- so the rule is recorded on the CLASS, in its committed
	holder, where UnboundMethod >> __qualname__ reads it.  Not inherited: a
	subclass's own defs stay lexical."

	(aClass @env0:isKindOf: Behavior) ifFalse: [
		^ TypeError ___signal___: '_methods_named_by_type() expects a class'].
	aClass ___classHolderAttrStore___: #'___methodsNamedByType___' put: true.
	^ None

]

{ #category : 'Grail-Slots' }
grail >> _slot_delete: anObject _: aName [
	"grail._slot_delete(obj, name) -- empty the slot; AttributeError when it is
	empty already, in the words of CPython's member descriptor."

	| sym idx |
	sym := aName @env0:asSymbol.
	(self ___slotValue___: sym of: anObject) == nil
		ifTrue: [^ AttributeError ___signal___: aName].
	idx := anObject ___pySlotIndexFor___: sym.
	idx == 0 ifFalse: [anObject ___pySlotAt___: idx put: nil].
	(anObject @env0:dynamicInstVarAt: sym) == nil
		ifFalse: [anObject @env0:removeDynamicInstVar: sym].
	^ None

]

{ #category : 'Grail-Slots' }
grail >> _slot_read: anObject _: aName [
	"grail._slot_read(obj, name) -- what obj keeps in its slot, or
	AttributeError.  NOT ``obj.name'', which is whatever the class has under the
	name now: a property put over the slot, say, whose getter reads the slot."

	| value |
	value := self ___slotValue___: aName @env0:asSymbol of: anObject.
	value == nil ifTrue: [^ AttributeError @env0:___signalMissing___: aName on: anObject].
	^ value

]

{ #category : 'Grail-Slots' }
grail >> _slot_store: anObject _: aName _: aValue [
	"grail._slot_store(obj, name, value) -- fill the slot, past whatever the
	class has under the name now (_slot_read)."

	| sym idx |
	sym := aName @env0:asSymbol.
	idx := anObject ___pySlotIndexFor___: sym.
	idx == 0 ifTrue: [
		anObject ___pyStoreDynamic___: sym put: aValue.
		^ None].
	anObject ___pySlotAt___: idx put: aValue.
	"One home per name, as Object >> ___pyAttrStore___:put: keeps it."
	(anObject @env0:dynamicInstVarAt: sym) == nil
		ifFalse: [anObject @env0:removeDynamicInstVar: sym].
	^ None

]

{ #category : 'Grail-smalltalk_class' }
grail >> _smalltalk_class: args kw: kw [
	"grail.smalltalk_class(dictionary=''DictName'', class_name=''ClassName'')

	Decorator factory.  Decorates a Python class definition to install its
	env-1 methods onto an existing Smalltalk class instead of creating a new
	Python-style class.  Usage:

	    from grail import smalltalk_class

	    @smalltalk_class(dictionary=''Kernel'', class_name=''OrderedCollection'')
	    class OrderedCollection:
	        __slots__ = ()   # must match the class''s own instVarNames

	        def as_python_list(self):
	            ...

	The decorator:
	  1. Looks up the target class in the named dictionary.
	  2. Validates __slots__ against the target''s own instVarNames (name + order).
	  3. Compiles each env-1 method from the temporary class onto the target.
	  4. Returns the target Smalltalk class.

	__slots__ must be declared.  An empty tuple () is correct when the class
	declares no instance variables of its own (all instVars are inherited).

	Instance variable access via self.x works only when the target class has
	existing Smalltalk accessor methods named x / x:."

	| dictName className selfClass |
	kw @env0:isNil ifTrue: [
		TypeError ___signal___: 'grail.smalltalk_class() requires keyword arguments: dictionary, class_name'].
	dictName := kw @env0:at: 'dictionary' ifAbsent: [
		TypeError ___signal___: 'grail.smalltalk_class() requires keyword argument: dictionary'.].
	className := kw @env0:at: 'class_name' ifAbsent: [
		TypeError ___signal___: 'grail.smalltalk_class() requires keyword argument: class_name'.].
	selfClass := self @env0:class.
	^ [ :args2 :kw2 |
		| cls |
		cls := args2 @env0:at: 1.
		selfClass @env0:___applySmallTalkClass: cls dictionary: dictName name: className
	]

]

{ #category : 'Grail-smalltalk' }
grail >> _smalltalk: args kw: kw [
	"grail.smalltalk — marks a class method as a forwarder to a native
	(env-0) Smalltalk method.  RECOGNISED AT COMPILE TIME by FunctionDefAst
	(see isSmalltalkForwarder): a @smalltalk-decorated method inside a class
	body is rewritten so that calling it dispatches ``self @env0:<selector>''
	with the method''s arguments, mapping a nil result to None.  Usage:

	    from grail import smalltalk

	    class Widget:
	        @smalltalk
	        def size(self): ...              # -> self size          (env 0)

	        @smalltalk('at:put:')
	        def set(self, key, value): ...   # -> self at: key put: value (env 0)

	Bare ``@smalltalk'' derives the target selector from the method name and
	arity (name / name: / name:_: ...); ``@smalltalk('selector')'' names it
	explicitly (any unary / binary / keyword Smalltalk selector).

	This runtime method is only an IDENTITY decorator — it exists so the
	name imports (``from grail import smalltalk'') and so any module-level /
	CPython-compat use stays harmless.  Class-body methods never reach it:
	the rewrite happens at compile time.  Called bare (args = (func,)) it
	returns the function unchanged; called as a factory (args = ('sel',)) it
	returns an identity decorator."

	| first |
	first := (args @env0:isNil or: [args @env0:isEmpty])
		ifTrue: [nil]
		ifFalse: [args @env0:at: 1].
	(first isKindOf: CharacterCollection) ifTrue: [
		"Factory form @smalltalk('sel'): return an identity decorator."
		^ [:a2 :k2 | a2 @env0:at: 1]].
	"Bare form @smalltalk applied to the function: return it unchanged."
	^ first

]

{ #category : 'Grail-Function Support' }
grail >> _stamp_reused_function: aFunction _: aCode _: aGlobals _: aSpec [
	"grail._stamp_reused_function(function, code, globals, spec) -- make the
	function types.FunctionType built over a reused def body report code as
	its __code__, globals as its __globals__, spec as its signature, no
	closure, and keyword defaults of its own, as CPython's func_new would
	(ExecBlockAttrs class >> ___stampReusedFunction___:code:globals:spec:).
	Answers the function."

	(aFunction @env0:isKindOf: ExecBlock) ifFalse: [
		^ TypeError ___signal___: '_stamp_reused_function() expects a function'].
	(aCode @env0:isKindOf: PyCode) ifFalse: [
		^ TypeError ___signal___: '_stamp_reused_function() expects a code object'].
	^ ExecBlockAttrs
		@env0:___stampReusedFunction___: aFunction code: aCode globals: aGlobals
		spec: aSpec

]

{ #category : 'Grail-Import Support' }
grail >> _static_type: aClass [
	"grail._static_type(cls) -- cls stands in for one of CPython's STATIC
	types, whose __module__ is the type's alone: CPython derives it from the
	type's name, keeps no ``__module__'' in its dict, and so an instance has
	none (``int.numerator.__module__'' raises AttributeError).  A Python class
	statement always puts one in the class's namespace, where every instance
	reads it, so the stand-ins for getset_descriptor and the rest answered
	'_types' or 'builtins' -- and inspect.getmodule() named that module as
	theirs, which pydoc printed as ``... in module _types'' (test_pydoc
	test_help_output_pager).

	Recorded on the CLASS, in its committed holder, where an instance's read
	of __module__ asks it (Object >> ___grailStaticTypeInstance___), as
	_methods_named_by_type records its rule.  Not inherited: a subclass is a
	heap type, and its instances read its own __module__ as in CPython."

	(aClass @env0:isKindOf: Behavior) ifFalse: [
		^ TypeError ___signal___: '_static_type() expects a class'].
	aClass ___classHolderAttrStore___: #'___grailStaticType___' put: true.
	^ None

]

{ #category : 'Grail-Initialization' }
grail >> initialize [
	"Publish the Grail-internal base classes that Grail's own bundled
	Python needs to subclass.

	These live in the ``Python'' SymbolDictionary, which is currently also
	what a bare Python name resolves against -- so today they happen to be
	reachable as globals.  That is not CPython behaviour (``AbstractPyInt''
	is not a builtin), and the bundled stdlib should not depend on it.
	Reaching them through ``from grail import ...'' states the dependency,
	and is what lets bare-name resolution be narrowed to real builtins
	without breaking re/_constants.py, http/__init__.py and friends.

	The ``grail'' module is the right home: it already exists for exactly
	this -- Grail-specific APIs with no CPython counterpart.

	Only production classes belong here.  GrailForwarderTarget is a test
	fixture living in the PythonTests dictionary (and filed after this
	module), so tests/python/smalltalk_forwarder.py reaches it through the
	``gemstone'' module's named-global lookup instead."

	self @env0:at: #AbstractPyInt put: AbstractPyInt.
	self @env0:at: #NamedIntConstant put: NamedIntConstant.

]

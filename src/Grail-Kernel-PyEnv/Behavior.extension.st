Extension { #name : 'Behavior' }

{ #category : 'Grail-Calling' }
Behavior >> ___bindsUnboundCallOf___: anUnboundMethod [
	"type's __setattr__ and __delattr__ on a class have a path of their own:
	UnboundMethod >> ___callBoundOn___:positional:kw:.  So has any special method
	of type's that the metaclass overrides."

	^ anUnboundMethod ___isAttributeSlotOfObject___
		or: [anUnboundMethod ___isDefaultOverriddenFor___: self]

]

{ #category : 'Grail-Instance Creation' }
Behavior >> ___clsFirstTypeFor___: cls [
	"Object class >> ___clsFirstTypeFor___: answers for a class.  A Smalltalk
	metaclass, as EnumType is ``Enum class'', does not inherit it."

	^ nil

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___compileMethod: aSource category: aCategory [
	"Compile aSource as a method on the receiver, env-1, using the
	Grail compilation symbol list, wrapped in a CompileWarning
	handler that resumes (matches the module-body compile path —
	without this an upstream-shaped class body that shadows a
	method argument aborts the whole module load).  Returns the
	receiver.

	Installed on Behavior, not Class, so the class-side form
	``Foo class ___compileMethod: ...'' works too — ``Foo class''
	is a Metaclass3 instance, and Metaclass3's class chain
	(Metaclass3 < Module < Behavior) does NOT include Class.  Both
	Class and Metaclass3 inherit from Behavior, so a Behavior
	method covers ``Foo ___compileMethod:'' (instance side) and
	``Foo class ___compileMethod:'' (class side) uniformly.

	Hides the per-method boilerplate ClassDefAst codegen used to
	inline at every emit site:

	  [Foo @env0:compileMethod: '...'
	      dictionaries: (Python @env0:at: #importlib)
	          @env0:___compilationSymbolList___
	      category: '...' environmentId: 1
	  ] @env0:on: CompileWarning do: [:___ex___ | ___ex___ @env0:resume]

	becomes

	  Foo ___compileMethod: '...' category: '...'

	~250 chars per method → ~50.  Class-side compiles use ``Foo class
	___compileMethod: ...''."

	^ self ___compileMethod: aSource category: aCategory scope: nil

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___compileMethod: aSource category: aCategory globals: aScope [
	"___compileMethod:category:scope: for a method of a class an exec'd source
	defines, aScope being the exec's globals -- what ClassDefAst emits inside
	a doit.  The scope is noted against the receiver first
	(___grailRememberCompileScope___:), so that whatever compiles the method
	again can hand it back.

	A separate entry point because other callers pass a scope of their own
	for one compile -- a slot pair's ``___grailSlotPairOwner___'' -- and
	noting those replaced the exec's globals."

	self ___grailRememberCompileScope___: aScope.
	^ self ___compileMethod: aSource category: aCategory scope: aScope

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___compileMethod: aSource category: aCategory scope: aScopeOrNil [
	"As ___compileMethod:category:, with aScopeOrNil -- a SymbolDictionary --
	searched FIRST when the method's source resolves a name.

	That scope is a DOIT's.  ``exec'' runs its source with a SymbolDictionary
	of the exec'd names on the compiler's symbol list, but a class defined in
	that source compiles its METHODS here, at RUNTIME, against the user
	profile's symbol list -- which the doit's scope is not on.  So a method
	could not see a name from the very source it was written in:

	    exec('x = 12
	    class C:
	        def get(self): return x
	    got = C().get()')

	``get'' failed to compile at all.  The classdef survived only because the
	CompileError handler below installs a raising stub, which is why this
	surfaced as a NameError about a codegen gap rather than as a missing name.

	Nothing about it is specific to ``global'' -- any read of an exec-level
	name from a method body hit it.  ClassDefAst passes the scope when it is
	emitting inside a doit and nil otherwise, which is every other caller.

	Resolve the rest of the symbol list locally rather than calling
	``importlib ___compilationSymbolList___'' — Class.gs files in
	early during install (as SystemUser, before the Python /
	importlib globals exist), so the bare ``Python at: #importlib''
	would fail to compile here.  The user-profile symbol list is the
	same value importlib's helper would return."

	| dicts meth importlibClass |
	"The census's runtime rows (importlib ___irCensusText:kind:), keyed by
	method category: every class build compiles its text methods here.  The
	flag is read straight from SessionTemps so a census that is off costs one
	lookup, and importlib is found by name for the reason given above.

	``Grail-Class Methods'' holds two kinds of text: a translated def, which
	carries the ``<grailPython>'' pragma, and a template Grail fills in (a
	keyword forwarder, a skip body, an @smalltalk forwarder), which does not.
	The census needs them apart -- in a test corpus the templates outnumber the
	defs six hundred to one -- so the pragma names the kind.

	``Grail-Annotations'' likewise holds two: a class's ``__annotations__''
	accessor pair, a template, and its METHOD annotations table
	(``___methodAnnotationsTable___'' and its chunks), whose entries are
	translated Python.  The IR arm builds that table through IR
	(MethodAnnotationsTable), so a text one is counted on a row of its own."
	((SessionTemps @env0:current @env0:at: #'___grailIRCensusOn___' otherwise: false) @env0:== true)
		@env0:ifTrue: [ | kind |
			kind := 'rt:' @env0:, aCategory @env0:asString.
			(aCategory @env0:asString @env0:= 'Grail-Class Methods'
				@env0:and: [(aSource @env0:includesString: '<grailPython>') @env0:not])
					@env0:ifTrue: [kind := kind @env0:, ' (template)'].
			(aCategory @env0:asString @env0:= 'Grail-Annotations'
				@env0:and: [aSource @env0:beginsWith: '___methodAnnotationsTable'])
					@env0:ifTrue: [kind := kind @env0:, ' (method table)'].
			(System @env0:myUserProfile @env0:symbolList @env0:objectNamed: #importlib)
				@env0:___irCensusText: aSource kind: kind].
	dicts := self ___grailRuntimeCompileDictionaries___: aScopeOrNil.
	[[meth := self @env0:compileMethod: aSource
		dictionaries: dicts
		category: aCategory
		environmentId: 1.
	] @env0:on: CompileWarning do: [:ex | ex @env0:resume]]
		@env0:on: CompileError
		do: [:ex |
			"A RUNTIME classdef whose method can't compile (a Grail
			codegen gap, e.g. yield-in-lambda) must not abort the whole
			classdef -- that turned ONE bad method into a module-wide
			IMPORTERROR (test_collections' test_Generator).  Install a
			same-selector STUB that raises a catchable NameError when
			the method is actually CALLED; if even the stub won't
			compile, fall back to raising the NameError here (still
			catchable -- the pre-stub behavior)."
			| lfIdx endIdx pattern stubSrc |
			self ___traceCodegenGap___: aSource error: ex.
			lfIdx := aSource @env0:indexOf: Character @env0:lf.
			endIdx := lfIdx @env0:= 0
				ifTrue: [aSource @env0:size]
				ifFalse: [lfIdx @env0:- 1].
			pattern := aSource @env0:copyFrom: 1 to: endIdx.
			stubSrc := pattern @env0:, (Character @env0:lf @env0:asString) @env0:,
				'	(System @env0:myUserProfile @env0:symbolList @env0:objectNamed: #NameError)
		@env1:___signal___: ''Grail could not compile this method (codegen gap); see install/import log'''.
			[[self @env0:compileMethod: stubSrc
				dictionaries: dicts
				category: aCategory
				environmentId: 1.
			] @env0:on: CompileWarning do: [:wx | wx @env0:resume]]
				@env0:on: CompileError
				do: [:ex2 |
					(System @env0:myUserProfile @env0:symbolList @env0:objectNamed: #NameError)
						___signal___: ('method compile failed ['
							@env0:, (pattern @env0:copyFrom: 1 to: (pattern @env0:size @env0:min: 80)) @env0:asString
							@env0:, ']: '
							@env0:, (ex @env0:messageText @env0:ifNil: ['(no details)']))]].
	"The frame-size guard, for a method compiled from text at class-build time
	(P4.6d, importlib ___checkFrameLimitOf___:kind:label:); an IR-built one is
	checked where it is generated.  meth is the method only when the source
	compiled: a codegen-gap stub is small and is not checked."
	(meth @env0:isKindOf: GsNMethod) @env0:ifTrue: [
		importlibClass := System @env0:myUserProfile @env0:symbolList @env0:objectNamed: #importlib.
		importlibClass @env0:___checkFrameLimitOf___: meth kind: 'def'
			label: [importlibClass @env0:___frameLimitLabelForClass___: self method: meth]].
	^ self

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___compileSessionMethod: aSource category: aCategory [
	"As ___compileMethod:category:, but the method is a TRANSIENT session
	method: it overrides the receiver's own method of that selector in THIS
	session only, is never committed, and modifies no persistent object.

	This is what monkey-patching needs.  A patch is one program's change to a
	class, and CPython's patch dies with the process; here a persistent
	compile outlived the program, conflicted with any other session that
	patched the same class, and left every later session paying for the
	patch's dispatcher.  See ___installSessionMethod:as:."

	^ self ___compileSessionMethod: aSource category: aCategory scope: nil

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___compileSessionMethod: aSource category: aCategory scope: aScopeOrNil [
	"As ___compileSessionMethod:category:, with aScopeOrNil -- a
	SymbolDictionary -- searched first when the source resolves a name.  A
	name bound there compiles to that dictionary's ASSOCIATION, so a later
	``at:put:'' on it changes what the method reads without recompiling it:
	the fast path of a native-module patch holds its override that way.

	A compile error is signalled, not stubbed: every caller installs these
	speculatively and treats a failure as ``leave the original in place''."

	^ self ___compileSessionMethod: aSource category: aCategory scope: aScopeOrNil environmentId: 1

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___compileSessionMethod: aSource category: aCategory scope: aScopeOrNil environmentId: envId [
	"As ___compileSessionMethod:category:scope:, in environment envId -- 0 for
	a Smalltalk-level method such as BoundMethod's pin readers."

	| dicts meth |
	dicts := self ___grailRuntimeCompileDictionaries___: aScopeOrNil.
	meth := [self @env0:compileMethod: aSource
			dictionaries: dicts
			category: aCategory @env0:asSymbol
			intoMethodDict: GsMethodDictionary @env0:new
			"A scratch categories dictionary too: nil means the CLASS's own,
			and filing the selector there was a persistent write -- measured,
			the class's categories dictionary and a category's selector set,
			on every patch."
			intoCategories: GsMethodDictionary @env0:new
			intoPragmas: nil
			environmentId: envId]
		@env0:on: CompileWarning do: [:ex | ex @env0:resume].
	^ self ___installSessionMethod: meth as: meth @env0:selector environmentId: envId

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___dropSessionMethods___ [
	"Discard every session method on the receiver, when Grail installed all
	of them, and answer what was there (envId -> selector -> method) so a
	caller can put the rest back; nil when nothing could be dropped.

	THE REASON THIS EXISTS: once a class has a transient method dictionary
	for an environment, the kernel's own removeSelector:environmentId: fails
	for EVERY selector of that environment, patched or not -- it looks the
	selector up in the transient dictionary first, and that lookup is
	protected.  GsPackagePolicy's sessionMethodRemoveAllMethodsFor: runs in
	protected mode and discards the dictionaries outright, for each
	environment the policy manages this session.  It cannot be told which
	environment, so it is used only when every dictionary it would discard is
	one Grail created."

	| rec policy envs |
	rec := self ___sessionMethodRecord___: false.
	rec == nil ifTrue: [^ nil].
	policy := GsPackagePolicy @env0:current.
	envs := SessionTemps @env0:current
		@env0:at: policy @env0:sessionMethodEnvsGlobalName otherwise: nil.
	envs == nil ifTrue: [^ nil].
	"Every environment Grail installed in must be one the policy will clear,
	and every one it will clear must hold nothing but Grail's."
	((rec @env0:at: 2) @env0:keys @env0:detect: [:e | (envs @env0:includes: e) @env0:not] ifNone: [nil])
		== nil ifFalse: [^ nil].
	(envs @env0:detect: [:e |
		(self @env0:transientMethodDictForEnv: e) ~~ nil
			and: [((rec @env0:at: 1) @env0:includes: e) @env0:not]] ifNone: [nil])
		== nil ifFalse: [^ nil].
	policy @env0:sessionMethodRemoveAllMethodsFor: self.
	(SessionTemps @env0:current @env0:at: #'GrailSessionMethods') @env0:removeKey: self.
	^ rec @env0:at: 2

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___forgetSessionPatches___ [
	"A class being REBUILT starts with no patches, as a re-executed class
	statement does in CPython: drop its session methods (dispatchers, shadows,
	forwarders) and the records that say they are installed, for the class
	and its metaclass.  Without this the rebuilt class kept the old
	dispatcher, whose shadow is a copy of the old method."

	{ self. self @env0:class } @env0:do: [:c | | temps |
		c ___dropSessionMethods___.
		temps := SessionTemps @env0:current.
		#(#'GrailSelfSendDispatchers' #'GrailFastOverrideHolders') @env0:do: [:k |
			(temps @env0:at: k otherwise: nil) @env0:ifNotNil: [:reg |
				reg @env0:removeKey: c ifAbsent: []]]].
	^ self

]

{ #category : 'Grail-Reflection' }
Behavior >> ___grailAsTuple___: aCollection [
	"aCollection as a Python TUPLE.

	``cls.__bases__'' and ``cls.__mro__'' are tuples in CPython, and code
	compares them as such -- ``self.assertEqual(D.__bases__, (A, C, B))''
	fails against a plain Array however right its contents are, which is
	most of test_genericclass's TestMROEntry.  A Grail tuple is an Array
	SUBCLASS, so every Smalltalk reader (do:, at:, size, the MI registry)
	keeps working unchanged.

	Falls back to the collection itself while the tuple class does not yet
	exist: Class.gs loads early, and both accessors are reachable during
	that window."

	| t |
	t := Python @env0:at: #tuple otherwise: nil.
	t == nil ifTrue: [^ aCollection @env0:asArray].
	^ t @env0:withAll: (aCollection @env0:asArray)

]

{ #category : 'Grail-Attribute Access' }
Behavior >> ___grailBoxedBuiltinRead___: aSym family: family [
	"What reading aSym off this class answers when the name is the built-in's
	this class is a Python subclass of, and its instances BOX that built-in's
	value -- or nil, for the read to go on.  Only the boxed roots answer
	(AbstractPyInt class, AbstractPyFloat class, AbstractPyStr class); see
	___grailBoxedBuiltinRead___:family:of:over:.  Object >> ___pyAttrLoad___:
	asks every class whose read gets that far, so everything else pays one
	send."

	^ nil

]

{ #category : 'Grail-Attribute Access' }
Behavior >> ___grailBoxedBuiltinRead___: aSym family: family of: aType over: aRoot [
	"aType's own read of aSym -- ``int.bit_length'' -- when this class, a Python
	subclass of aType whose instances box their value under aRoot, has nothing
	nearer of the name; nil otherwise.

	CPython searches ``cls.__mro__'', which for ``class MyInt(int)'' is
	(MyInt, int, object): a name MyInt's own dict lacks is int's.  Grail's
	Smalltalk chain is not that MRO.  A class cannot be rooted at Integer,
	Float or a byte string -- GemStone seals them, and they have no room for
	a slot -- so ___subclass___ roots it at AbstractPyInt, AbstractPyFloat or
	AbstractPyStr, which keep the value in a slot and publish only part of the
	built-in's protocol.  The class read walked that chain, so most of int's
	and float's methods were not found at all (``MyInt.__add__'' and
	``MyInt.bit_length'' raised AttributeError, #3106), and on an enum mixin
	the enum metaclass's methods came first, which CPython reaches only after
	the MRO: ``StrEnum.__len__(m)'' and ``IntEnum.__bool__(m)'' raised
	TypeError (#2864, #3204).

	NEARER means a class below aRoot defines the name instance-side, or a
	class body there defines it class-side (a @classmethod or @staticmethod).
	Grail's own class-side methods -- the enum metaclass's, filed under
	'Grail-Enum Metaclass' -- stand for the metatype's, and do not count.
	aRoot's own methods do not count either: they are its boxed versions of
	aType's, and the handle aType's read answers runs them on a boxed receiver
	(UnboundMethod >> _resolutionRootFor:).

	aType has to own the name below the universal roots, and not as a protocol
	refusal: ``int.__iter__'' exists only to make ``iter(1)'' a TypeError, and
	an IntEnum's ``__iter__'' is the metaclass's.  That test comes first,
	being the cheap one, and it fails at once for a method only the class
	defines.

	``__init__'' is left to the read as it was.  CPython's int, float and str
	have none of their own -- theirs is object's -- but Grail's carry one,
	which ``int.__init__'' still reports as int's (#3230), so answering
	aType's read turned an IntEnum's or a StrEnum's correct object.__init__
	into that."

	| walker |
	(aSym @env0:asString @env0:= '__init__') ifTrue: [^ nil].
	((self ___ownChainOwnsAnyOf___: family orUnary: aSym from: aType)
		and: [(self ___isProtocolFallback___: aSym family: family in: aType) not])
			ifFalse: [^ nil].
	walker := self.
	[walker == aRoot or: [walker == nil]] whileFalse: [
		(self ___class___: walker owns: aSym family: family) ifTrue: [^ nil].
		((self ___class___: walker @env0:class owns: aSym family: family)
			and: [walker @env0:class ___grailOwnsPythonDef___: aSym family: family forwarders: false])
				ifTrue: [^ nil].
		walker := walker @env0:superClass].
	^ aType ___pyAttrLoad___: aSym

]

{ #category : 'Grail-Attribute Access' }
Behavior >> ___grailBoxedBuiltinType___ [
	"The built-in this class is a Python subclass of when its instances BOX
	that built-in's value -- int, float or str, the classes builtins binds
	(Integer, Float, Unicode7) -- or nil.  Answered by the boxed roots,
	AbstractPyInt, AbstractPyFloat and AbstractPyStr.  The class's own
	Smalltalk chain does not reach the built-in, so a read or a dir() of the
	class asks for it here (___grailBoxedBuiltinRead___:family:of:over:,
	Object >> __dir__)."

	^ nil

]

{ #category : 'Grail-Attribute Access' }
Behavior >> ___grailBuiltinTypeRead___: aSym [
	"The method handle ``tuple.__getitem__'' reads, remembered for the session,
	or nil when the ordinary read has to find it (#2809).

	That read walks the class and metaclass chains and costs 10 to 30
	microseconds, and it is how Python code reaches the base implementation:
	``dict.__setitem__(self, k, v)'', ``object.__new__(cls)''.  Its answer
	cannot change: a program may not store on a built-in type (``cannot set
	'x' attribute of immutable type 'dict'').  A class a program CAN store on
	is read every time.

	Only a method handle is kept.  It names its receiver and selector, so it
	runs whatever method an install puts there later.  A name that reads as
	anything else, or is missing, is kept as false, which says ``read it''.
	That mark goes in before the first read, which comes back here.

	A Python class's reads are remembered too, in PyKnownCall's table, which a
	store on any class empties."

	| temps byType reads known |
	temps := System @env0:__sessionStateAt: 29.
	temps == nil ifFalse: [
		reads := (temps @env0:at: 1) @env0:at: self @env0:class otherwise: nil.
		reads == nil ifFalse: [
			known := reads @env0:at: aSym otherwise: nil.
			known == #classAttribute ifTrue: [
				^ self ___classDescriptorGet___: (self @env0:perform: aSym env: 1)].
			known == nil ifFalse: [^ known == false ifTrue: [nil] ifFalse: [known]]]].
	temps := SessionTemps @env0:current.
	byType := temps @env0:at: #'GrailBuiltinTypeReads' otherwise: nil.
	byType == nil ifTrue: [
		byType := IdentityKeyValueDictionary @env0:new.
		temps @env0:at: #'GrailBuiltinTypeReads' put: byType].
	reads := byType @env0:at: self otherwise: nil.
	reads == nil ifTrue: [
		"A Python class, or one still being built: not kept here at all, since
		an entry would keep the class alive for the session."
		(self ___respondsTo___: #___dynInstVars___)
			ifTrue: [^ self ___grailPythonClassRead___: aSym].
		self @env0:isCommitted ifFalse: [^ nil].
		reads := ((self ___respondsTo___: #___pythonBuiltinTypeModule___)
			and: [self ___pythonBuiltinTypeModule___ @env0:= 'builtins'])
				ifTrue: [IdentityKeyValueDictionary @env0:new]
				ifFalse: [false].
		byType @env0:at: self put: reads].
	reads == false ifTrue: [^ nil].
	known := reads @env0:at: aSym otherwise: nil.
	known == nil ifFalse: [^ known == false ifTrue: [nil] ifFalse: [known]].
	(aSym @env0:isKindOf: Symbol) ifFalse: [^ nil].
	reads @env0:at: aSym put: false.
	known := self ___pyAttrLoad___: aSym.
	((known @env0:isKindOf: UnboundMethod) or: [known @env0:isKindOf: BoundMethod])
		ifTrue: [reads @env0:at: aSym put: known].
	^ known
]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailCallByReadSource___ [
	"The varargs __call__ of a class whose class-side __call__ may have no
	such form to forward to: call what the CLASS attribute reads as, which is
	bound and checks its arguments by name and count."

	^ '___call__: ___a1 kw: ___a2
	^ (self @env0:class @env1:___pyAttrLoad___: #''__call__'')
		@env1:value: ___a1 value: ___a2'

]

{ #category : 'Grail-Reflection' }
Behavior >> ___grailClassSideDefIsNearer___: aSym family: family [
	"Does a class-side def (@staticmethod / @classmethod) of this name sit at
	or below the nearest instance-side one on the receiver's chain?  Then a
	CLASS read of the name must answer the class-side def: in CPython the
	nearest class dict in the MRO wins, whichever decorator put it there.
	``S.find_class(a, b)'' for a @staticmethod over a base's ordinary
	find_class resolved to the BASE's method -- the instance-side search runs
	first and found it -- and raised a missing-argument TypeError.

	Only reached for a class carrying ___grailClassSideOverrides___, so the
	common read pays one cached respondsTo: and no search."

	^ (self ___grailNearestDefSide___: aSym family: family) == #class

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailCompileScope___ [
	"The scope the receiver's methods were compiled with, or nil: see
	___grailRememberCompileScope___:."

	^ (SessionTemps @env0:current @env0:at: #'GrailClassCompileScopes' otherwise: nil)
		@env0:ifNotNil: [:d | d @env0:at: self otherwise: nil]

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailCoverInheritedSpellings___ [
	"My class body is compiled.  Give every method it defines an entry point for
	each argument count under which a Python base still answers the name.

	CPython keeps one entry per name in a class's dict, so a subclass's ``def m''
	hides its base's whatever arguments either takes.  Grail spells a method's
	argument count in its selector, so an override replaced only the spellings
	it has itself:

	    class Base:                     m:
	        def m(self, a): ...
	    class Sub(Base):                m
	        def m(self): ...

	``Sub().m(1)'' sends ``m:'', found Base's and ran it, where CPython raises
	TypeError.  A *args override of a base with five parameters or more was
	ignored by the calls that fit it.  The entry point hands its arguments to
	the keyword form every def has, ``_m:kw:'', which counts them and names the
	method in the error.

	Only over a class written in PYTHON.  Grail's own code calls the methods of
	a list or a dict by selector where CPython's C code calls the C function, so
	it must go on finding them behind an override that takes fewer arguments."

	| properties |
	(self @env0:superclass
		@env0:whichClassIncludesSelector: #'___pyDefinedClass___' environmentId: 1) == nil
			ifTrue: [^ self].
	properties := (self @env0:class
			@env0:includesSelector: #'___grailOwnPropertyNames___' environmentId: 1)
		ifTrue: [self ___grailOwnPropertyNames___]
		ifFalse: [#()].
	self ___grailCoverInheritedSpellingsExcept___: properties.
	self @env0:class ___grailCoverInheritedSpellingsExcept___: #()

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailCoverInheritedSpellingsExcept___: propertyNames [
	"___grailCoverInheritedSpellings___ for one side of a class: the receiver is
	the class or its metaclass.  A property's getter is a method too, but what
	``o.p(1)'' calls is the property's value, so propertyNames are left out.
	So is __new__, which the allocator looks up by selector."

	| sup |
	sup := self @env0:superclass.
	(self @env0:methodDictForEnv: 1) @env0:keys @env0:asArray @env0:do: [:sel | | s name |
		s := sel @env0:asString.
		((s @env0:endsWith: ':kw:')
			and: [self ___grailIsDefCategory___:
				(self @env0:categoryOfSelector: sel environmentId: 1)]) ifTrue: [
			name := s @env0:copyFrom: 2 to: s @env0:size @env0:- 4.
			((name @env0:beginsWith: '___')
				or: [name @env0:= '__new__'
				or: [(propertyNames @env0:includes: name @env0:asSymbol)
				or: [(self ___grailIsMethodSpelling___: sel in: sup) not]]])
					ifFalse: [self ___grailCoverInheritedSpellingsOf___: name]]]

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailCoverInheritedSpellingsOf___: aName [
	"aName is a method of mine and of a Python base.  Compile the entry points
	___grailCoverInheritedSpellings___ speaks of.

	Filed as the fixed-arity forwarders ClassDefAst compiles for a def with
	optional arguments, which these are but for the base having been asked:
	super() runs the def itself for one, and a rebuilt class drops them.

	A selector nobody has ever compiled is no Symbol yet, and is not made one.
	Twenty arguments is further than any base in the standard library goes."

	| sup spelling |
	sup := self @env0:superclass.
	spelling := aName.
	0 @env0:to: 20 do: [:n | | sel |
		n @env0:> 0 ifTrue: [
			spelling := spelling @env0:, (n @env0:= 1 ifTrue: [':'] ifFalse: ['_:'])].
		sel := Symbol @env0:_existingWithAll: spelling.
		(sel ~~ nil
			and: [(self @env0:includesSelector: sel environmentId: 1) not
			and: [self ___grailIsMethodSpelling___: sel in: sup]]) ifTrue: [
				self ___compileMethod: (self ___grailForwarderToKeywordForm___: aName count: n)
					category: 'Grail-Fixed Arity Forwarders']]

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailDefiningModule___ [
	"The module instance the receiver's class statement ran in, when that
	statement stands in a def -- a function-local class records it on itself
	(___grailRecordDefiningModule___:, #2586) -- else nil.  The class's methods
	read their module's names on it: an IR method as a literal its generation
	binds (PyMethodIRBuilder >> ___definingModuleFor___:), a text one through
	the name ___grailRuntimeCompileDictionaries___: binds.

	In the class's own per-class holder, under a ``___''-prefixed key, which
	the attribute machinery hides from __dict__ and dir().  Read through the
	classInstVar rather than its accessor, which a class build compiles only
	after the methods (ClassDefAst >> ___emitHolderInitOn___:)."

	| cls idx holder |
	cls := self @env0:isMeta ifTrue: [self @env0:thisClass] ifFalse: [self].
	idx := cls @env0:class @env0:allInstVarNames @env0:indexOf: #'___dynInstVars___'.
	idx == 0 ifTrue: [^ nil].
	holder := cls @env0:instVarAt: idx.
	holder == nil ifTrue: [^ nil].
	^ holder @env0:dynamicInstVarAt: #'___grailDefiningModule___'

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailForwarderByReadSourceFor___: aSelector name: aName [
	"``m: a1 _: a2  ^ (self class ___pyAttrLoad___: #m) value: {a1. a2} value:
	nil'' -- an instance method that calls what the receiver's CLASS answers for
	aName, whatever its argument count.  The varargs spelling passes its two
	arrays on."

	| s head args read |
	s := aSelector @env0:asString.
	read := '	^ (self @env0:class @env1:___pyAttrLoad___: #''' @env0:, aName @env0:asString
		@env0:, ''') @env1:value: '.
	head := WriteStream @env0:on: String @env0:new.
	args := WriteStream @env0:on: String @env0:new.
	((s @env0:endsWith: ':kw:') and: [s @env0:beginsWith: '_'])
		ifTrue: [
			head @env0:nextPutAll: (s @env0:copyFrom: 1 to: s @env0:size @env0:- 3);
				@env0:nextPutAll: ' ___a1 kw: ___a2'.
			args @env0:nextPutAll: '___a1 value: ___a2']
		ifFalse: [ | n |
			n := s @env0:occurrencesOf: $:.
			head @env0:nextPutAll: aName @env0:asString.
			args @env0:nextPutAll: '{'.
			1 @env0:to: n do: [:i | | arg |
				arg := '___a' @env0:, i @env0:printString.
				head @env0:nextPutAll: (i @env0:= 1 ifTrue: [': '] ifFalse: [' _: ']);
					@env0:nextPutAll: arg.
				args @env0:nextPutAll: arg; @env0:nextPutAll: '. '].
			args @env0:nextPutAll: '} value: nil'].
	head @env0:lf; @env0:nextPutAll: '	<grailCallForwarder>'; @env0:lf;
		@env0:nextPutAll: read; @env0:nextPutAll: args @env0:contents.
	^ head @env0:contents

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailForwarderSourceTo___: aSelector [
	"``m:_: a1 _: a2  ^ self class m: a1 _: a2'' -- an instance method that
	resends aSelector, arguments unchanged, to the receiver's class.  Marked as
	a forwarder for Object >> ___grailIsCallForwarder___:or:in:."

	| kws head send lf open part |
	lf := String @env0:with: Character @env0:lf.
	open := ((lf @env0:, '	<grailCallForwarder>') @env0:, lf) @env0:, '	^ self @env0:class '.
	(aSelector @env0:includes: $:) ifFalse: [
		^ (aSelector @env0:asString @env0:, open) @env0:, aSelector @env0:asString].
	"Split at each colon by hand: every keyword ends in one, and ``_'' is a
	keyword of its own (``m:_:'')."
	kws := OrderedCollection @env0:new.
	part := WriteStream @env0:on: String @env0:new.
	aSelector @env0:asString @env0:do: [:ch |
		ch == $:
			ifTrue: [kws @env0:add: part @env0:contents. part := WriteStream @env0:on: String @env0:new]
			ifFalse: [part @env0:nextPut: ch]].
	head := WriteStream @env0:on: String @env0:new.
	send := WriteStream @env0:on: String @env0:new.
	kws @env0:doWithIndex: [:kw :i | | arg |
		arg := ((kw @env0:, ': ___a') @env0:, i @env0:printString) @env0:, ' '.
		head @env0:nextPutAll: arg.
		send @env0:nextPutAll: arg].
	^ (head @env0:contents @env0:, open) @env0:, send @env0:contents

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailForwarderToKeywordForm___: aName count: n [
	"``m: ___a1 _: ___a2  ^ self _m: {___a1. ___a2} kw: nil'' -- the entry point
	for a call of my method aName with n arguments."

	| head args |
	head := WriteStream @env0:on: String @env0:new.
	args := WriteStream @env0:on: String @env0:new.
	head @env0:nextPutAll: aName.
	1 @env0:to: n do: [:i | | arg |
		arg := '___a' @env0:, i @env0:printString.
		head @env0:nextPutAll: (i @env0:= 1 ifTrue: [': '] ifFalse: [' _: ']);
			@env0:nextPutAll: arg.
		args @env0:nextPutAll: arg; @env0:nextPutAll: '. '].
	head @env0:lf; @env0:nextPutAll: '	<grailCallForwarder>'; @env0:lf;
		@env0:nextPutAll: '	^ self _'; @env0:nextPutAll: aName; @env0:nextPutAll: ': {';
		@env0:nextPutAll: args @env0:contents; @env0:nextPutAll: '} kw: nil'.
	^ head @env0:contents

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailForwardMergedClassSide___: selectors [
	"A merge has copied selectors, a secondary base's class-side defs, onto the
	receiver's class side (importlib >> ___mergeSecondaryBases___:bases:
	resolved:).  One that shadows an ordinary def of the PRIMARY chain needs
	what the receiver's own would have: an instance-side entry point, and the
	marker that has a class read ask which side is nearer.

	``value:value:'' is no Python name: it is how Grail calls an object, and a
	class with class attributes answers it.  Read as a spelling of ``value'' it
	gave ``class A(Mixin, StopIteration)'' an instance-side ``value'', which hid
	StopIteration's attribute (#3846)."

	| names lf installed |
	names := IdentitySet @env0:new.
	selectors @env0:do: [:sel | | family |
		family := sel == #'value:value:'
			ifTrue: [#()]
			ifFalse: [importlib @env0:___pythonNameFamilyOf___: sel].
		(family @env0:size @env0:> 1
			and: [((family @env0:at: 1) @env0:asString @env0:beginsWith: '__') not])
				ifTrue: [names @env0:add: (family @env0:at: 1)]].
	installed := false.
	names @env0:do: [:name |
		(self ___grailForwardSpellingsOf___: name) ifTrue: [installed := true]].
	installed ifFalse: [^ self].
	lf := String @env0:with: Character @env0:lf.
	self @env0:class ___compileMethod: ('___grailClassSideOverrides___' @env0:, lf) @env0:, '	^ true'
		category: 'Grail-Class Side Forwarders'

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailForwardsDunder___: aName [
	"Is the dunder aName one CPython looks up on an object's TYPE and binds
	before it calls it, so that a @classmethod or @staticmethod spelling works
	on instances?  Not those that are about the class itself, which no
	instance is asked for, nor __get__, which slot_tp_descr_get calls
	UNBOUND: a classmethod __get__ is ``'classmethod' object is not
	callable''."

	^ (#('__new__' '__get__' '__init_subclass__' '__class_getitem__'
		'__subclasshook__' '__prepare__') @env0:includes: aName @env0:asString) not

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailForwardSpellingsOf___: aName [
	"The receiver's class side defines aName.  Give it an instance-side entry
	point for each spelling -- each argument count -- under which a Python base's
	ordinary def of that name, or a built-in's method, still answers; true when
	it has one.  ``@classmethod def strip(cls, data, xids)'' in a bytes
	subclass compiles to ``strip:_:'' and leaves bytes' ``strip'' and
	``strip:''.

	Grail spells a method's argument count in its selector, so ``@classmethod
	def m(cls)'' over ``def m(self, a)'' leaves ``m:'' to the base.  ``C().m(1)''
	ran the base's method where CPython raises TypeError, and with ``def m(cls,
	*args)'', compiled to ``_m:kw:'' alone, so did every call CPython allows.

	The entry point reads the name off the class and calls what it finds, which
	checks the arguments and names them in the error.  One the receiver has
	already, ___grailInstallClassSideForwarders___'s direct resend, stands."

	| sup installed |
	sup := self @env0:superclass.
	installed := false.
	(importlib @env0:___pythonNameFamilyOf___: aName) @env0:do: [:sel |
		(((self ___grailIsDefCategory___: (self ___grailSpellingCategory___: sel in: sup))
				or: [self ___grailIsBuiltinMethodOwner___: (self ___grailOwnerOf___: sel in: sup)])
			and: [(self @env0:includesSelector: sel environmentId: 1) not])
				ifTrue: [
					self ___compileMethod: (self ___grailForwarderByReadSourceFor___: sel name: aName)
						category: 'Grail-Class Side Forwarders'.
					installed := true]].
	^ installed

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailInheritsPythonInit___ [
	"Is the __init__ that instances of the receiver find a Python def, rather
	than a built-in's?  Every def of it answers ``___init__:kw:'', whatever its
	parameters, and in a chain the Python classes come before the built-in they
	extend.  One assigned to the class after it was made is in its holder."

	| owner |
	owner := self @env0:whichClassIncludesSelector: #'___init__:kw:' environmentId: 1.
	^ (owner ~~ nil and: [owner ___grailIsPythonClass___])
		or: [(self ___dynamicClassAttr___: #'__init__') ~~ nil]

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailInheritsPythonNew___ [
	"Is the __new__ that the receiver finds a Python one, its own or
	inherited, rather than a built-in's?  The three homes
	___allocateInstance___:kw: looks in: a def, a decorated def on the class
	side, and one assigned to the class."

	| owner |
	owner := self @env0:whichClassIncludesSelector: #'___new__:kw:' environmentId: 1.
	^ (owner ~~ nil and: [owner ___grailIsPythonClass___])
		or: [(self ___respondsTo___: #'___grailClassSideNew___')
		or: [(self ___dynamicClassAttr___: #'__new__') ~~ nil]]

]

{ #category : 'Grail-Reflection' }
Behavior >> ___grailInheritsStorageOf___: aBase [
	"Whether this class carries aBase's storage -- the test __base__ uses to
	pick the SOLID BASE out of a declared base list.

	Direct inheritance is not enough, because a scalar built-in is not in any
	subclass's chain: Grail substitutes AbstractPyInt for int, AbstractPyFloat
	for float and AbstractPyStr for str, since those kernel classes are sealed.
	So the substitute is what the chain holds and the declared base is what the
	caller named."

	| sub |
	(aBase @env0:isKindOf: Behavior) ifFalse: [^ false].
	sub := aBase.
	aBase @env0:== int ifTrue: [sub := AbstractPyInt].
	aBase @env0:== float ifTrue: [sub := AbstractPyFloat].
	aBase @env0:== str ifTrue: [
		"Either str substitute counts; see __base__ for why there are two."
		^ ((self @env0:== AbstractPyStr) @env0:or: [self @env0:inheritsFrom: AbstractPyStr])
			@env0:or: [(self @env0:== Unicode32) @env0:or: [self @env0:inheritsFrom: Unicode32]]].
	^ (self @env0:== sub) @env0:or: [self @env0:inheritsFrom: sub]

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailInstallClassSideForwarders___ [
	"Give each @staticmethod / @classmethod that shadows a Python BASE's
	ordinary method an instance-side entry point that forwards to it.

	Both decorators compile onto the METACLASS, a base's ``def m(self, ...)''
	onto the base's instance side, and a base's ``self.m(a, b)'' is a plain
	send of ``m:_:'' to an instance -- which finds the base's method and never
	sees the subclass's.  CPython looks ``m'' up on type(self) and finds the
	subclass's staticmethod first, so pickle's _Unpickler, whose load_global
	calls ``self.find_class(module, name)'', ignored a subclass's
	``@staticmethod def find_class(module, name)'' (test_pickle
	test_custom_find_class).  The forwarder is ``m:_: a _: b  ^ self class
	m: a _: b'': the class side receives the class, which a classmethod wants
	as cls and a staticmethod ignores.

	Only where a Python base below the universal roots defines the selector on
	its instance side, in a class-body category, or a BUILT-IN does
	(___grailIsBuiltinMethodOwner___:) -- or where ANY base, a root included,
	defines a DUNDER of that name.  An ordinary name a
	root answers is plumbing no Python code sends to an instance; a dunder is
	the Python protocol itself, and ``obj.__getstate__()'' or
	``obj.__reduce__()'' compiles to exactly that send.  So a
	``@classmethod def __getstate__(cls)'' was ignored for object's own, and
	an int subclass's ``@classmethod def __getnewargs__(cls)'' for int's:
	copy and pickle read the default state and rebuilt the wrong object
	(test_descr test_reduce_copying), and format(), hash() and
	sys.getsizeof() ignored a decorated __format__, __hash__ or __sizeof__.

	And where NO base defines the name, for a dunder CPython looks up on the
	type (___grailForwardsDunder___:).  Every reader of such a protocol asks
	whether an instance answers the selector, and nothing answers __call__,
	__add__ or __index__ by default, so ``@classmethod def __call__(cls, x)''
	left its instances ``not callable'' (pyasn1's encoder and decoder) and
	``@staticmethod def __add__(x)'' an unsupported operand.

	A base's own forwarder does not count -- it already sends to ``self
	class'', which is this class for this class's instances.  Such a dunder
	gets one of its own all the same: an instance call asks which class
	defines __call__ nearest (PythonInstance >> ___callSelectorBelow___:).

	THE BASE'S OTHER SPELLINGS of such a name are forwarded as well
	(___grailForwardSpellingsOf___:).  The argument count is part of a
	selector, so ``@classmethod def m(cls)'' over a base's ``def m(self, a)''
	compiles to ``m'' and leaves ``m:'' answering with the base's method.

	The varargs spelling ``___call__:kw:'' is forwarded like the others,
	although it begins as an internal name does: without it a base's ordinary
	__call__ of another arity answered the calls the fixed forms did not.

	__new__ is static by nature and never an instance method, in any arity:
	an instance-side ``__new__:_:'' is what the allocator reads as a
	class-body ``def __new__''.  A decorated one gets the class-side marker
	___grailClassSideNew___ instead, which sends the allocator to the class
	attribute (object class >> ___allocateInstance___:kw:).

	The forwarders are filed under their own category, and a class-side
	marker ___grailClassSideOverrides___ records that the class has any: a
	CLASS read of the name must still answer the class-side def
	(___grailClassSideDefIsNearer___:family:), which the forwarder, being an
	instance method nearer than the base's, would otherwise shadow."

	| meta sup installed md lf newDef names |
	meta := self @env0:class.
	sup := self @env0:superclass.
	sup == nil ifTrue: [^ self].
	md := meta @env0:methodDictForEnv: 1.
	md == nil ifTrue: [^ self].
	installed := false.
	newDef := false.
	names := IdentitySet @env0:new.
	md @env0:keys @env0:asArray
		@env0:do: [:sel | | owner name isDunder forwards |
			"The Python name: the first keyword, less the leading ``_'' of the
			varargs spelling ``_m:kw:''."
			name := (sel @env0:asString @env0:subStrings: ':') @env0:first.
			((sel @env0:asString @env0:endsWith: ':kw:') and: [name @env0:beginsWith: '_'])
				ifTrue: [name := name @env0:copyFrom: 2 to: name @env0:size].
			isDunder := name @env0:size @env0:> 4
				and: [(name @env0:beginsWith: '__')
				and: [(name @env0:endsWith: '__')
				and: [(name @env0:beginsWith: '___') not
				and: [(name @env0:endsWith: '___') not]]]].
			forwards := isDunder and: [self ___grailForwardsDunder___: name].
			((meta @env0:categoryOfSelector: sel environmentId: 1) @env0:= #'Grail-Class Methods'
				and: [name @env0:= '__new__']) ifTrue: [newDef := true].
			((meta @env0:categoryOfSelector: sel environmentId: 1) @env0:= #'Grail-Class Methods'
				and: [(name @env0:= '__new__') @env0:not
				and: [forwards or: [(sel @env0:asString @env0:beginsWith: '___') not]]])
				ifTrue: [ | ownerCat |
					names @env0:add: name @env0:asSymbol.
					owner := sup @env0:whichClassIncludesSelector: sel environmentId: 1.
					ownerCat := self ___grailSpellingCategory___: sel in: sup.
					(forwards or: [owner ~~ nil
						and: [ownerCat @env0:~= #'Grail-Class Side Forwarders'
						and: [isDunder
						or: [((self ___isPythonSourceMethodCategory___: ownerCat)
								and: [owner ~~ PythonInstance and: [owner ~~ Object]])
							or: [self ___grailIsBuiltinMethodOwner___: owner]]]]])
						ifTrue: [
							self ___compileMethod: (self ___grailForwarderSourceTo___: sel)
								category: 'Grail-Class Side Forwarders'.
							installed := true]]].
	names @env0:do: [:name |
		(self ___grailForwardSpellingsOf___: name) ifTrue: [installed := true]].
	(self ___grailNeedsCallByRead___) ifTrue: [
		self ___compileMethod: self ___grailCallByReadSource___
			category: 'Grail-Class Side Forwarders'.
		installed := true].
	"The same for __init__, which instantiation calls through
	``___init__:kw:'' whenever the class body has no instance-side def of it
	(ClassDefAst >> emitInstantiationMethodFor:initSelector:emitter:).
	Without it a ``@staticmethod def __init__(b)'' never ran: object's own
	__init__ answered and refused the argument."
	(self ___grailNeedsVarargsByRead___: '__init__') ifTrue: [
		self ___compileMethod: (self ___grailForwarderByReadSourceFor___: #'___init__:kw:'
				name: '__init__')
			category: 'Grail-Class Side Forwarders'.
		installed := true].
	lf := String @env0:with: Character @env0:lf.
	"A decorated __new__ needs no forwarder but does need the class READ to
	prefer it: ``Sub.__new__'' over a base's ordinary ``def __new__'' is the
	classmethod, and the allocator calls whatever that read answers."
	(installed or: [newDef]) ifTrue: [
		meta ___compileMethod: ('___grailClassSideOverrides___' @env0:, lf) @env0:, '	^ true'
			category: 'Grail-Class Side Forwarders'].
	newDef ifTrue: [
		meta ___compileMethod: ('___grailClassSideNew___' @env0:, lf) @env0:, '	^ true'
			category: 'Grail-Class Side Forwarders']

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailIsBuiltinMethodOwner___: aClass [
	"Is aClass, which owns a base's method, one of the classes a BUILT-IN type
	is made of -- bytes, str, list, dict, int, and the kernel classes they get
	their Python methods from -- rather than a universal root or a class
	written in Python?

	A built-in's methods are its Python protocol, as a Python base's defs are,
	so a @staticmethod or @classmethod of the same name in a subclass hides
	them as it hides a def, and needs the same forwarders and class-side
	marker (___grailInstallClassSideForwarders___).  Without them every read
	of the name answered the built-in's method, from the class and from an
	instance: zipfile's ``class _Extra(bytes)'' has ``@classmethod def
	strip(cls, data, xids)'', and ``_Extra.strip(data, (1,))'' ran
	bytes.strip, which refused the tuple (nine test_zipfile errors)."

	^ aClass ~~ nil
		and: [aClass ~~ PythonInstance
		and: [aClass ~~ Object
		and: [aClass ___grailIsPythonClass___ not]]]

]

{ #category : 'Grail-Reflection' }
Behavior >> ___grailIsDefCategory___: aCategory [
	"Is aCategory one a Python def is compiled under: its own, an alternative
	spelling of it, or the copy a multiple-inheritance merge made?  Not a
	class-side forwarder's, which only leads to a def."

	^ aCategory ~~ nil
		and: [aCategory @env0:= #'Grail-Class Methods'
		or: [aCategory @env0:= #'Grail-MI-Inherited'
		or: [aCategory @env0:= #'Grail-Fixed Arity Forwarders'
		or: [aCategory @env0:= #'Grail-Method Aliases']]]]

]

{ #category : 'Grail-Reflection' }
Behavior >> ___grailIsMethodSpelling___: aSelector in: aClass [
	"Does a Python def, or an entry point that leads to one, answer aSelector for
	aClass?  A property's setter does not, nor a method written in Smalltalk."

	| category |
	category := self ___grailSpellingCategory___: aSelector in: aClass.
	^ category @env0:= #'Grail-Class Side Forwarders'
		or: [self ___grailIsDefCategory___: category]

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailMergeForwarder___: aSelector [
	"The receiver merged a secondary base whose class-side def answers
	aSelector on that base's instances through a forwarder
	(___grailInstallClassSideForwarders___).  Give the receiver its own, which
	reaches the def the merge copies onto the receiver's class side."

	| name lf |
	name := (aSelector @env0:asString @env0:subStrings: ':') @env0:first.
	((aSelector @env0:asString @env0:endsWith: ':kw:') and: [name @env0:beginsWith: '_'])
		ifTrue: [name := name @env0:copyFrom: 2 to: name @env0:size].
	(self ___grailForwardsDunder___: name) ifFalse: [^ self].
	lf := String @env0:with: Character @env0:lf.
	self ___compileMethod: (aSelector == #'___call__:kw:'
			ifTrue: [self ___grailCallByReadSource___]
			ifFalse: [self ___grailForwarderSourceTo___: aSelector])
		category: 'Grail-Class Side Forwarders'.
	self @env0:class ___compileMethod: ('___grailClassSideOverrides___' @env0:, lf) @env0:, '	^ true'
		category: 'Grail-Class Side Forwarders'

]

{ #category : 'Grail-Python Metadata' }
Behavior >> ___grailMethodCodeTable___ [

	"The class's ___methodCodeTable___, built once a session for each compiling of
	it.  The accessor ClassDefAst emits answers a NEW dictionary of new code
	objects on every call, so ``f.__code__ is f.__code__'' was false and a
	frame's f_code was never its function's __code__ (test_sys test_getframe).
	Keyed by the accessor itself, so a class a re-import rebuilt is read afresh.

	STAMPED SEPARATELY (___grailStampClassCellFreevars___:owner:), once the
	class's ___methodClassCellNames___ exists, which can be after the table is
	first built: ClassDefAst compiles that list at the END of the class body,
	and a decorator in the body that reads a method's __qualname__ or __doc__
	-- functools.wraps copies both -- builds the table first.  Stamped only
	when built, such a table was memoized without the stamp, every method of
	the class reported no ``__class__'' free variable for the rest of the
	session, and dataclass(slots=True) found no cell to re-point
	(test_dataclasses' test_wrapped).  Until it is stamped the accessor stays
	in GrailUnstampedMethodCodeTables, so a class with no such list costs one
	set lookup and one selector lookup a call."

	| owner accessor temps memo unstamped table |

	owner := self @env0:class @env0:whichClassIncludesSelector: #'___methodCodeTable___' environmentId: 1.
	owner == nil ifTrue: [^ nil].
	accessor := owner @env0:compiledMethodAt: #'___methodCodeTable___' environmentId: 1 otherwise: nil.
	temps := SessionTemps @env0:current.
	memo := temps @env0:at: #'GrailMethodCodeTables'
		ifAbsentPut: [IdentityKeyValueDictionary @env0:new].
	unstamped := temps @env0:at: #'GrailUnstampedMethodCodeTables'
		ifAbsentPut: [IdentitySet @env0:new].
	table := memo @env0:at: accessor otherwise: nil.
	table == nil ifTrue: [
		table := self @env0:perform: #'___methodCodeTable___' env: 1.
		memo @env0:at: accessor put: table.
		unstamped @env0:add: accessor].
	((unstamped @env0:includes: accessor)
		and: [owner @env0:includesSelector: #'___methodClassCellNames___' environmentId: 1])
			ifTrue: [
				self ___grailStampClassCellFreevars___: table owner: owner.
				unstamped @env0:remove: accessor].
	^ table

]

{ #category : 'Grail-Reflection' }
Behavior >> ___grailNearestDefSide___: aSym family: family [
	"On which side is the receiver chain's NEAREST def of the Python name
	aSym: #class for a @staticmethod or @classmethod, #instance for an
	ordinary one, nil when no Python class on the chain defines the name?

	CPython keeps all three in one class dict and takes the nearest class that
	has the name.  Grail compiles the decorated ones onto the metaclass and an
	ordinary one onto the class, under a selector that spells its argument
	count, so a lookup that asks one side first, or one spelling, finds a def
	a nearer class has overridden: ``f = obj.m; f()'' ran a base's @staticmethod
	m over the ordinary ``def m'' of obj's own class.

	C lookups and no walk (___metaChainOwnsAnyOf___:from: says why the cached
	form, and why not methodDictForEnv:).  Each answers the nearest class for
	one spelling on one side; the nearest of those owners decides.  The
	instance side is asked first: a classmethod seldom has an ordinary def of
	its name beside it, and then the first one found class-side is the answer.
	That spares most ``obj.classmethod'' reads seven of the sixteen lookups.

	A class with the name on both sides holds a def and the forwarder for it
	(___grailInstallClassSideForwarders___), which is no def: the class side.
	Nor is a dispatcher over an inherited method (___grailOwnerOf___:in:)."

	| meta inst cls |
	1 @env0:to: 8 do: [:i | | sel owner |
		sel := i == 8 ifTrue: [aSym] ifFalse: [family @env0:at: i].
		sel == nil ifFalse: [
			owner := self ___grailOwnerOf___: sel in: self.
			(owner ~~ nil
				and: [(inst == nil or: [owner @env0:inheritsFrom: inst])
				and: [self ___grailIsDefCategory___:
					(owner @env0:categoryOfSelector: sel environmentId: 1)]])
						ifTrue: [inst := owner]]].
	meta := self @env0:class.
	1 @env0:to: 8 do: [:i | | sel owner |
		sel := i == 8 ifTrue: [aSym] ifFalse: [family @env0:at: i].
		sel == nil ifFalse: [
			owner := self ___grailOwnerOf___: sel in: meta.
			(owner ~~ nil
				and: [owner @env0:isMeta
				and: [(cls == nil or: [owner @env0:thisClass @env0:inheritsFrom: cls])
				and: [self ___grailIsDefCategory___:
					(owner @env0:categoryOfSelector: sel environmentId: 1)]]]) ifTrue: [
						inst == nil ifTrue: [^ #class].
						cls := owner @env0:thisClass]]].
	cls == nil ifTrue: [^ inst == nil ifTrue: [nil] ifFalse: [#instance]].
	^ (inst @env0:inheritsFrom: cls) ifTrue: [#instance] ifFalse: [#class]

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailNeedsCallByRead___ [
	"Does the receiver's class body define __call__ on the class side in fixed
	forms only?  A @staticmethod, and a @classmethod taking nothing but cls,
	have no ``___call__:kw:'', so a call of an instance with a keyword or a
	wrong count found no __call__ at all."

	^ self ___grailNeedsVarargsByRead___: '__call__'

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailNeedsVarargsByRead___: aName [
	"Does the receiver's class body define aName on the class side in fixed
	forms only -- a @staticmethod, or a @classmethod, with no default, star or
	keyword parameter -- so that the class side has no varargs
	``_<aName>:kw:'' for the instance side to forward?"

	| meta md sel |
	meta := self @env0:class.
	md := meta @env0:methodDictForEnv: 1.
	(md == nil
		or: [md @env0:includesKey: (('_' @env0:, aName @env0:asString) @env0:, ':kw:') @env0:asSymbol])
			ifTrue: [^ false].
	sel := aName @env0:asString.
	0 to: 6 do: [:n |
		n @env0:= 1 ifTrue: [sel := sel @env0:, ':'].
		n @env0:> 1 ifTrue: [sel := sel @env0:, '_:'].
		((md @env0:includesKey: sel @env0:asSymbol)
			and: [(meta @env0:categoryOfSelector: sel @env0:asSymbol environmentId: 1)
				@env0:= #'Grail-Class Methods'])
					ifTrue: [^ true]].
	^ false

]

{ #category : 'Grail-Attribute Access' }
Behavior >> ___grailOwnerOf___: aSelector in: aClass [
	"The class that defines what aClass answers aSelector with; nil when nothing
	does.

	whichClassIncludesSelector: says it, but for a self-send DISPATCHER.  A store
	of the name on a class or an object puts one on that class, over the method
	it inherits (Object class >>
	___grailInstallOneDispatcher___:definedIn:name:on:), and the method is
	still the base's.  Taken for the class's own it was nearer than whatever came
	between: with A's ``def m'', ``m = f'' in B(A) and an empty C(B), ``o.m = g''
	on one C made every other C run A's m.

	A dispatcher over the class's own def has the def's category, one over an
	inherited method none, and its original is beside it."

	| owner |
	owner := aClass @env0:whichClassIncludesSelector: aSelector environmentId: 1.
	[owner ~~ nil
		and: [(owner @env0:categoryOfSelector: aSelector environmentId: 1) == nil
		and: [(owner @env0:superclass) ~~ nil
		and: [owner @env0:includesSelector:
			('___grailOrig_' @env0:, aSelector @env0:asString) @env0:asSymbol
			environmentId: 1]]]] whileTrue: [
				owner := owner @env0:superclass
					@env0:whichClassIncludesSelector: aSelector environmentId: 1].
	^ owner

]

{ #category : 'Grail-Reflection' }
Behavior >> ___grailOwnsForwarder___: aSym family: family [
	"Does the receiver's own env-1 method dictionary hold a class-side
	forwarder for aSym, or for a spelling of it in family?"

	| md hit |
	md := self @env0:methodDictForEnv: 1.
	md == nil ifTrue: [^ false].
	hit := [:sel | (md @env0:includesKey: sel)
		and: [(self @env0:categoryOfSelector: sel environmentId: 1)
			@env0:= #'Grail-Class Side Forwarders']].
	(hit @env0:value: aSym) ifTrue: [^ true].
	family == nil ifTrue: [^ false].
	^ family @env0:anySatisfy: [:sel | sel ~~ nil and: [hit @env0:value: sel]]

]

{ #category : 'Grail-Reflection' }
Behavior >> ___grailOwnsPythonDef___: aSym family: family forwarders: includeForwarders [
	"Does the receiver's OWN env-1 method dictionary hold aSym, or a
	spelling of it in family, compiled from a class-body def?  The
	class-side forwarders count only when includeForwarders is true."

	| hit |
	"Not methodDictForEnv:, a copy on every call (___metaChainOwnsAnyOf___:from:)."
	hit := [:sel | (self @env0:includesSelector: sel environmentId: 1) and: [ | cat |
		cat := self @env0:categoryOfSelector: sel environmentId: 1.
		(cat @env0:= #'Grail-Class Side Forwarders')
			ifTrue: [includeForwarders]
			ifFalse: [self ___isPythonSourceMethodCategory___: cat]]].
	(hit @env0:value: aSym) ifTrue: [^ true].
	family == nil ifTrue: [^ false].
	^ family @env0:anySatisfy: [:sel | sel ~~ nil and: [hit @env0:value: sel]]

]

{ #category : 'Grail-Attribute Lookup' }
Behavior >> ___grailPythonClassRead___: aSym [
	"The handle a read of the method aSym off me, a Python class, answers, which
	PyKnownCall then remembers; or nil when the ordinary read has to find what
	the name is.

	The mark goes in first, for the full read comes back to
	___grailBuiltinTypeRead___:."

	| table known |
	(aSym @env0:isKindOf: Symbol) ifFalse: [^ nil].
	table := PyKnownCall @env0:markReadOf: self name: aSym.
	table == nil ifTrue: [^ nil].
	known := self ___pyAttrLoad___: aSym.
	known @env0:class == UnboundMethod ifTrue: [
		PyKnownCall @env0:noteRead: known of: self name: aSym in: table].
	known @env0:class == BoundMethod ifTrue: [
		PyKnownCall @env0:noteClassSideRead: known of: self name: aSym in: table].
	^ known

]

{ #category : 'Grail-Rebound Defaults' }
Behavior >> ___grailRebind___: aSelector code: aCode receiverOffset: anOffset value: aValue kw: isKw initial: anInitialBlock [
	"``f.__defaults__ = t'' or ``f.__kwdefaults__ = d'' that changes the SHAPE
	of a module-level function's or a method's defaults (#1714): None, another
	length, or keyword-only names added or removed.

	Whether a parameter has a default is compiled into the function's
	``_name:kw:'' prologue, so the store a same-shape write goes into
	(module class >> ___writeDefaults:entry:kw:into:) cannot carry it.  Instead
	the receiver -- the class that defines the function -- gets a SESSION
	``_name:kw:'' (___installSessionMethod:as:) that completes the arguments
	under the new defaults, or raises CPython's TypeError for one that no
	longer has a default, and then runs the original method unchanged
	(object >> ___grailReboundCall___:pos:kw:).  Every call that could need a
	default reaches it: a call with fewer arguments than parameters, or with
	keywords, is compiled to ``_name:kw:'', and so is the fallback of a
	fixed-arity send the class does not implement.  A call with every
	positional argument still runs the body directly; it needs no default.

	No call of any other function pays for this: there is no per-call check.
	And it is per session -- nothing persistent is written -- as an assignment
	lasts for the process in CPython.

	The record is { original method . positional parameter names (the
	receiver's dropped) . positional-only count . keyword-only names .
	positional defaults (a tuple, or nil) . keyword-only defaults (a dict, or
	nil) . qualname . receiver offset . has *args . the session method }.  A
	later write of either
	attribute, of any shape, updates it in place: the session method reads it
	on every call.  anInitialBlock answers { positional . keyword-only } as
	they were before the first rebind, for the attribute not being written.
	Answers false, and installs nothing, when the receiver does not itself
	define aSelector or aCode lacks the parameter layout."

	| rec sym orig dyn argc posonly kwonly varnames flags reg perClass src stem init |
	rec := self ___grailReboundRecordAt___: aSelector.
	rec == nil ifFalse: [
		rec @env0:at: (isKw ifTrue: [6] ifFalse: [5])
			put: (self ___grailReboundDefaultsValue___: aValue).
		^ true].
	sym := aSelector @env0:asSymbol.
	aCode == nil ifTrue: [^ false].
	(self @env0:includesSelector: sym environmentId: 1) ifFalse: [^ false].
	orig := self @env0:compiledMethodAt: sym environmentId: 1.
	dyn := [:k | [aCode @env0:dynamicInstVarAt: k]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil]].
	argc := dyn @env0:value: #'co_argcount'.
	varnames := dyn @env0:value: #'___varnames___'.
	(argc == nil or: [varnames == nil or: [argc @env0:< anOffset]]) ifTrue: [^ false].
	posonly := (((dyn @env0:value: #'co_posonlyargcount') ifNil: [0]) @env0:- anOffset) @env0:max: 0.
	kwonly := (dyn @env0:value: #'co_kwonlyargcount') ifNil: [0].
	(varnames @env0:size @env0:< (argc @env0:+ kwonly)) ifTrue: [^ false].
	flags := (dyn @env0:value: #'co_flags') ifNil: [0].
	init := anInitialBlock @env0:value.
	rec := Array @env0:new: 10.
	rec @env0:at: 1 put: orig.
	rec @env0:at: 2 put: (varnames @env0:copyFrom: anOffset @env0:+ 1 to: argc).
	rec @env0:at: 3 put: posonly.
	rec @env0:at: 4 put: (varnames @env0:copyFrom: argc @env0:+ 1 to: argc @env0:+ kwonly).
	rec @env0:at: 5 put: (self ___grailReboundDefaultsValue___: (init @env0:at: 1)).
	rec @env0:at: 6 put: (self ___grailReboundDefaultsValue___: (init @env0:at: 2)).
	rec @env0:at: 7 put: ((dyn @env0:value: #'co_qualname') ifNil: [sym @env0:asString]).
	rec @env0:at: 8 put: anOffset.
	rec @env0:at: 9 put: ((flags @env0:bitAnd: 4) @env0:~= 0).
	rec @env0:at: (isKw ifTrue: [6] ifFalse: [5])
		put: (self ___grailReboundDefaultsValue___: aValue).
	reg := SessionTemps @env0:current @env0:at: #'GrailReboundDefaults' otherwise: nil.
	reg == nil ifTrue: [
		reg := IdentityKeyValueDictionary @env0:new.
		SessionTemps @env0:current @env0:at: #'GrailReboundDefaults' put: reg].
	perClass := reg @env0:at: self otherwise: nil.
	perClass == nil ifTrue: [
		perClass := IdentityKeyValueDictionary @env0:new.
		reg @env0:at: self put: perClass].
	perClass @env0:at: sym put: rec.
	"``_name:kw:'' -> ``_name: ___rbPos___ kw: ___rbKw___''."
	stem := sym @env0:asString @env0:copyFrom: 1 to: sym @env0:size @env0:- 3.
	src := stem @env0:, ' ___rbPos___ kw: ___rbKw___
	^ self ___grailReboundCall___: #''' @env0:, sym @env0:asString
		@env0:, ''' pos: ___rbPos___ kw: ___rbKw___'.
	self ___compileSessionMethod: src category: 'Grail-Class Methods'
		scope: nil environmentId: 1.
	"The entry point now in effect, by which ___grailReboundRecordAt___: tells
	a live record from one a later compile has displaced."
	rec @env0:at: 10 put: (self @env0:compiledMethodAt: sym environmentId: 1).
	^ true

]

{ #category : 'Grail-Rebound Defaults' }
Behavior >> ___grailReboundDefaultsValue___: aValue [
	"A __defaults__ / __kwdefaults__ value as the record holds it: nil for
	None, otherwise the object itself -- the tuple, or the dict, whose later
	mutation a CPython call sees too."

	(aValue == nil or: [aValue == ExecBlock @env0:___pyNone___]) ifTrue: [^ nil].
	^ aValue

]

{ #category : 'Grail-Rebound Defaults' }
Behavior >> ___grailReboundRecordAt___: aSelector [
	"The rebound-defaults record for aSelector on EXACTLY the receiver, or nil
	-- see ___grailRebind___:code:receiverOffset:value:kw:initial:.  Exact,
	not inherited: a subclass that defines its own method of the same name has
	its own defaults, and must not be taken for the base's."

	| reg perClass sym rec current |
	reg := SessionTemps @env0:current @env0:at: #'GrailReboundDefaults' otherwise: nil.
	reg == nil ifTrue: [^ nil].
	perClass := reg @env0:at: self otherwise: nil.
	perClass == nil ifTrue: [^ nil].
	sym := aSelector @env0:asSymbol.
	rec := perClass @env0:at: sym otherwise: nil.
	rec == nil ifTrue: [^ nil].
	"STALE once the method is compiled again -- a re-import that rebuilds the
	class in place, or importlib.reload: the new compile displaces the session
	entry point, and the function is a new one with its own defaults, as in
	CPython.  The record is dropped, so the next write starts afresh."
	current := (self @env0:includesSelector: sym environmentId: 1)
		ifTrue: [self @env0:compiledMethodAt: sym environmentId: 1]
		ifFalse: [nil].
	current == (rec @env0:at: 10) ifTrue: [^ rec].
	perClass @env0:removeKey: sym.
	^ nil

]

{ #category : 'Grail-Rebound Defaults' }
Behavior >> ___grailReboundRecordFor___: aSelector [
	"The record of the nearest class in the receiver's chain that has one for
	aSelector, or nil.  This is the class whose session method is running:
	only a rebound class has one, and a class below it that defines the
	method itself never reaches it."

	| cls rec |
	cls := self.
	[cls == nil] whileFalse: [
		rec := cls ___grailReboundRecordAt___: aSelector.
		rec == nil ifFalse: [^ rec].
		cls := cls @env0:superclass].
	^ nil

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailRecordDefiningModule___: aModule [
	"Record aModule, the module instance a function-local class's statement
	runs in, on the class (#2586): the first thing its class build does once
	the class exists, before any method is installed, since every generation
	of a method reads it (___grailDefiningModule___).

	Into the per-class holder through the classInstVar, creating the holder
	when the class has none yet: its accessor is compiled later in the build,
	and the build's own holder initialisation keeps a holder that is already
	there (ClassDefAst >> ___emitHolderInitOn___:).

	The class then holds its module, as a nested def holds it through its
	block: committing the class (an instance of it, say) commits the module
	instance with its globals, exactly as committing a nested def of the same
	function does.  A module-level class records nothing (#1662)."

	| idx holder |
	idx := self @env0:class @env0:allInstVarNames @env0:indexOf: #'___dynInstVars___'.
	idx == 0 ifTrue: [^ self].
	holder := self @env0:instVarAt: idx.
	holder == nil ifTrue: [
		holder := GrailClassAttrHolder @env0:new.
		self @env0:instVarAt: idx put: holder].
	holder @env0:dynamicInstVarAt: #'___grailDefiningModule___' put: aModule.
	^ self

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailRememberCompileScope___: aScope [
	"Note that the receiver's methods were compiled with aScope -- an exec's
	globals -- searched first (___compileMethod:category:globals:), so that
	anything compiling one of them AGAIN can hand the same scope back:
	___grailCompileScope___.

	A name the source reads from those globals compiles to the scope's own
	ASSOCIATION.  Recompiled without the scope, the same name binds to
	whatever else answers to it on the symbol list -- for a module's name,
	the class Grail backs that module with -- so ``json.dumps(x)'' became a
	send to the class.  Grail recompiles a method's text to keep the original
	under a second selector (an instance attribute or ``del'' over a method,
	a varargs forward to that copy) and to give a class its second base's
	methods; every one of those copies lost the exec's globals, and pytest's
	unittest plugin makes the first on every test of a module it imported
	through exec.

	Kept for this session only, in SessionTemps: the scope is the exec's
	globals -- a module, or a dictionary of one run -- and a class built at
	run time is rebuilt by the next session's exec, which notes its own."

	((SessionTemps @env0:current @env0:at: #'GrailClassCompileScopes' otherwise: nil)
		@env0:ifNil: [SessionTemps @env0:current
			@env0:at: #'GrailClassCompileScopes' put: IdentityKeyValueDictionary @env0:new])
				@env0:at: self put: aScope

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailRuntimeCompileDictionaries___: aScopeOrNil [
	"The symbol list a method compiled at RUNTIME -- a class-body def, a
	session method, a re-bound UnboundMethod -- resolves names against: a copy
	of the user profile's, with aScopeOrNil (a doit's names, or a SymbolList
	of several scopes) first.

	The receiver is one of the names: ``___grailDefiningClass___'' is the class
	a method is written in, whose closure cells and defaults it reads
	(PyMethodIRBuilder class >> definingClassName); for a function-local class,
	``___grailDefiningModule___'' is the module instance it records.  A copy compiled for
	another class brings the original's in its scope, ahead of this one
	(importlib ___copyScopeFor___:in:).

	Plus the SESSION-LOCAL module classes (``__main__'', issue #851), ahead
	of the profile's entries.  importlib files a script's backing class there
	instead of in PythonModules, and a method of a class the script defines
	reaches that class BY NAME; the profile list holds PythonModules but not
	the session dictionary, so without it such a method failed to compile and
	was replaced by a NameError-raising stub.  Read straight from SessionTemps,
	not through importlib: Class.gs files in before importlib exists.  Only when
	present -- composing a list must not create it."

	| dicts temps ns stack own |
	dicts := System @env0:myUserProfile @env0:symbolList @env0:copy.
	"An app's module classes (docs/App_Namespaces_Design.md §3.3), for the
	same reason: the profile list holds PythonModules, not an app's
	dictionary.  The namespace is the one importlib >> ___grailNamespace___
	answers -- the module being loaded, else the session's app -- read the
	same way, straight from SessionTemps."
	temps := SessionTemps @env0:current.
	ns := temps @env0:at: #'GrailCurrentApp' otherwise: nil.
	ns == nil ifFalse: [
		stack := temps @env0:at: #'GrailNamespaceStack' otherwise: nil.
		(stack == nil or: [stack @env0:isEmpty]) ifFalse: [ns := stack @env0:last].
		ns == UserGlobals ifFalse: [
			(ns @env0:at: #'GrailModuleClasses' otherwise: nil)
				@env0:ifNotNil: [:d | dicts @env0:insertObject: d at: 1]]].
	(temps @env0:at: #'GrailSessionModuleClasses' otherwise: nil)
		@env0:ifNotNil: [:d | dicts @env0:insertObject: d at: 1].
	own := SymbolDictionary @env0:new.
	own @env0:at: #'___grailDefiningClass___'
		put: (self @env0:isMeta ifTrue: [self @env0:thisClass] ifFalse: [self]).
	"...and ``___grailDefiningModule___'', the module instance a function-local
	class's statement ran in, which its methods read their module's names on
	(___grailDefiningModule___, #2586).  Only when the class records one: a
	method that reads it and finds none fails to compile, as a method naming
	an unknown module class always did."
	self ___grailDefiningModule___ @env0:ifNotNil: [:m |
		own @env0:at: #'___grailDefiningModule___' put: m].
	dicts @env0:insertObject: own at: 1.
	aScopeOrNil == nil ifTrue: [^ dicts].
	(aScopeOrNil @env0:isKindOf: SymbolList) ifFalse: [
		dicts @env0:insertObject: aScopeOrNil at: 1.
		^ dicts].
	aScopeOrNil @env0:reverseDo: [:scope | dicts @env0:insertObject: scope at: 1].
	^ dicts

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailSpellingCategory___: aSelector in: aClass [
	"The category of the method that answers aSelector for aClass; nil when none
	does.

	A value a class binds over an inherited def, ``m = lambda self: ...'', puts
	a DISPATCHER over each of the def's spellings, with the original beside it
	as ``___grailOrig_<selector>'' (Object class >>
	___grailInstallOneDispatcher___:definedIn:name:on:).  The dispatcher has no
	category.  It stands for the def, so it answers the def's."

	| owner |
	owner := self ___grailOwnerOf___: aSelector in: aClass.
	^ owner == nil
		ifTrue: [nil]
		ifFalse: [owner @env0:categoryOfSelector: aSelector environmentId: 1]

]

{ #category : 'Grail-Python Metadata' }
Behavior >> ___grailStampClassCellFreevars___: aTable owner: aMetaclass [
	"Give each code object in aTable, aMetaclass's ___methodCodeTable___, whose
	def closes over the class cell -- uses ``__class__'' or a zero-argument
	``super()'', as ___methodClassCellNames___ lists -- CPython's
	``co_freevars'' of ('__class__',).  Answers aTable.

	``m.__closure__'' already reported that cell (UnboundMethod >>
	__closure__), at index 0, while co_freevars said the def closed over
	nothing, so the two disagreed about the closure's length.  CPython 3.14's
	dataclasses reads them together to re-point the cell of a slots=True
	class's methods at the new class, and with no name to find it updated
	nothing (#2428).

	MERGED into the names codegen stamped, in code-point order as CPython sorts
	co_freevars: a method of a class defined in a function also closes over
	that function's variables (CallAst class >> ___freeVariableNamesFor___:
	goes past the class body, #2665), so ``super(); return v'' is
	('__class__', 'v').  It used to be stamped only on a code with no free
	variable, and that def then lost its class cell.  Here rather than in the
	generated table: the table is built once a session (___grailMethodCodeTable___),
	so the code objects are this session's, and neither arm's codegen changes."

	| names |
	(aTable @env0:isKindOf: AbstractDictionary) ifFalse: [^ aTable].
	(aMetaclass @env0:includesSelector: #'___methodClassCellNames___' environmentId: 1)
		ifFalse: [^ aTable].
	names := [aMetaclass @env0:thisClass @env0:perform: #'___methodClassCellNames___' env: 1]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	names == nil ifTrue: [^ aTable].
	names @env0:do: [:each | | code |
		code := aTable @env0:at: each @env0:asString ifAbsent: [nil].
		(code @env0:isKindOf: PyCode) ifTrue: [ | free |
			free := [code @env0:dynamicInstVarAt: #'___freevars___']
				@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
			free == nil ifTrue: [free := #()].
			(free @env0:includes: '__class__') ifFalse: [
				code @env0:___setFreevars___: ((free @env0:asArray @env0:copyWith: '__class__')
					@env0:asSortedCollection: [:a :b |
						(a @env0:asString ___codePointCompare___: b @env0:asString) @env0:<= 0])
					@env0:asArray]]].
	^ aTable

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___grailSuperImplements___: aSelector [
	"True when a SUPERCLASS of the receiver implements aSelector in env 1.

	The gate on fixed-arity forwarders (§9.36).  A def carrying defaults
	compiles to ``_m:kw:'' only, so a base-class ``self.m(x)'' -- a fixed-arity
	send -- misses the override; the cure is a ``m:'' entry point delegating
	into the varargs body.  Emitting one for EVERY defaulted def is what does
	the damage: the extra spellings are indistinguishable from a property
	setter, and they win selector-by-arity lookups that must reach the varargs
	body.  Measured, that cost 114 SUnit errors and 22 CPython-suite
	regressions across three unrelated mechanisms.

	A forwarder is only ever NEEDED where a superclass already answers that
	exact fixed-arity selector -- that is the definition of the override case
	§9.35 describes.  Asking the question here, at class-creation time, is what
	makes the answer available at all: the base class is a runtime object, and
	codegen cannot see it.

	Starts at ``superclass'' deliberately.  The receiver's own ``_m:kw:'' is
	already compiled by this point, and a class does not override itself.

	A subclass of int or float is rooted at AbstractPyInt or AbstractPyFloat,
	which implement almost none of the builtin's methods: their
	doesNotUnderstand:args:envId: forwards to the wrapped value.  What that
	value's class implements is implemented here too, so ``def __pow__(self,
	other, mod=None)'' in ``class I(int)'' gets its ``__pow__:'' and ``I(2) **
	I(3)'' runs it (test_descr test_binary_operator_override).

	ClassDefAst also asks a METACLASS, for a @classmethod's forwarders: its
	superclass is the base's metaclass, so the first test is the whole answer
	there.  A metaclass is not a class -- ___builtinValueClass___ is a CLASS-side
	method no metaclass understands -- and the wrapped values' builtins have no
	class side to forward to, so it stops before that branch."

	| s valueClass |
	s := self @env0:superclass.
	s == nil ifTrue: [^ false].
	(s @env0:whichClassIncludesSelector: aSelector environmentId: 1) ~~ nil ifTrue: [^ true].
	self @env0:isMeta ifTrue: [^ false].
	valueClass := s @env0:___builtinValueClass___.
	^ valueClass ~~ nil
		and: [(valueClass @env0:whichClassIncludesSelector: aSelector environmentId: 1) ~~ nil]

]

{ #category : 'Grail-Reflection' }
Behavior >> ___grailTextSignature___ [
	"``cls.__text_signature__'': the signature a class's docstring opens with,
	as CPython's type getset reads it (_PyType_GetTextSignatureFromInternalDoc),
	or None.  The docstring has to begin with the class's own name, an open
	parenthesis, and run to the first ``)\n--\n\n''; a blank line before that
	means there is none.  ``A(x, y=2)\n--\n\nDoc.'' answers '(x, y=2)'.

	For ANY class, Python ones included: inspect.signature of a class with
	neither __new__ nor __init__ of its own reads the first base that has one,
	and resolves its names in that base's module (test_inspect
	test_base_class_have_text_signature).  Read as a value before the class's
	own namespace (Object >> ___pyAttrLoad___), because CPython's getset is a
	data descriptor on type: a class attribute of the name does not change
	what the class answers, only what its instances find.  Hence a private
	name: a class-body ``__text_signature__ = ...'' compiles to an accessor of
	that name on the class's metaclass, which would shadow a method called
	__text_signature__ here.

	Two departures, both of docstrings Grail does not have.  CPython reads the
	docstring the class was CREATED with, so reassigning __doc__ later changes
	nothing; this reads the current one.  And a built-in type's text lives in
	its C docstring, which Grail's built-ins do not carry (``list'' answers
	None here, '(iterable=(), /)' in CPython): inspect reads those from
	_grail_text_signatures instead."

	| doc name dot marker i last |
	doc := [self @env1:___pyAttrLoad___: #'__doc__']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	(doc @env0:isKindOf: CharacterCollection) ifFalse: [^ None].
	name := [self @env1:___pyAttrLoad___: #'__name__']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	(name @env0:isKindOf: CharacterCollection) ifFalse: [^ None].
	"Only the last component of a dotted name, as find_signature takes it."
	dot := 0.
	name @env0:size @env0:to: 1 by: -1 do: [:k |
		(dot == 0 and: [(name @env0:at: k) == $.]) ifTrue: [dot := k]].
	dot @env0:> 0 ifTrue: [name := name @env0:copyFrom: dot @env0:+ 1 to: name @env0:size].
	(doc @env0:size @env0:> name @env0:size
		and: [(doc @env0:at: name @env0:size @env0:+ 1) == $(
		and: [(doc @env0:copyFrom: 1 to: name @env0:size) @env0:= name]]) ifFalse: [^ None].
	marker := String @env0:withAll:
		{ $). Character @env0:lf. $-. $-. Character @env0:lf. Character @env0:lf }.
	last := doc @env0:size @env0:- marker @env0:size @env0:+ 1.
	i := name @env0:size @env0:+ 1.
	[i @env0:<= doc @env0:size] whileTrue: [
		((doc @env0:at: i) == $)
			and: [i @env0:<= last
			and: [(doc @env0:copyFrom: i to: i @env0:+ marker @env0:size @env0:- 1) @env0:= marker]])
				ifTrue: [^ doc @env0:copyFrom: name @env0:size @env0:+ 1 to: i].
		((doc @env0:at: i) == Character @env0:lf
			and: [i @env0:< doc @env0:size
			and: [(doc @env0:at: i @env0:+ 1) == Character @env0:lf]]) ifTrue: [^ None].
		i := i @env0:+ 1].
	^ None

]

{ #category : 'Grail-Reflection' }
Behavior >> ___grailTypeFlags___ [
	"``cls.__flags__'': the Py_TPFLAGS_* bits of CPython's type object that say
	something about a Grail class (Include/object.h).

	  Py_TPFLAGS_IMMUTABLETYPE  a built-in, whose attributes cannot be set
	  Py_TPFLAGS_HEAPTYPE       any other class
	  Py_TPFLAGS_BASETYPE       a class another can derive from
	  Py_TPFLAGS_READY          every class
	  and what abc._grail_type_flags adds: the sequence and mapping bits a
	  pattern tests, IS_ABSTRACT, MATCH_SELF and the *_SUBCLASS bits.

	The bits that describe CPython's memory layout and call machinery
	(HAVE_GC, MANAGED_DICT, INLINE_VALUES, HAVE_VECTORCALL, ...) are never set.

	A private name, read before the class's own namespace, for the reason
	___grailTextSignature___ gives."

	| flags abcModule |
	flags := 4096.
	"function, method and the descriptor types are classes of _types.py here,
	and immutable built-ins to a program."
	flags := flags @env0:bitOr:
		((self ___grailIsPythonClass___
			and: [((self ___pyAttrLoad___: #'__module__') @env0:= 'builtins') @env0:not])
				ifTrue: [512] ifFalse: [256]).
	"bool and typing.Union refuse a subclass on their own."
	((importlib @env0:___isFinalType___: self) or: [self == Boolean or: [self == PyUnionType]])
		ifFalse: [flags := flags @env0:bitOr: 1024].
	abcModule := (importlib @env0:___instance___) @env1:import_module: 'abc'.
	^ flags @env0:bitOr:
		((abcModule @env1:___pyAttrLoad___: #'_grail_type_flags')
			@env1:value: { self } value: nil)

]

{ #category : 'Grail-Reflection' }
Behavior >> ___grailVisibleSuperclass___: il [
	"The nearest Smalltalk superclass Python can see as a base -- the
	receiver's superclass, walked past every class __mro__ leaves out
	(importlib class >> ___isHiddenBase___:of:).  il is importlib, or nil
	before it exists, when this is the bare superclass.

	__mro__ has hidden those classes since ___visibleMroOf___:, but __bases__
	and __base__ still answered the raw superclass: ``int.__bases__'' was
	(Number,), ``tuple.__bases__'' (Array,), ``BaseException.__bases__'' the
	kernel Exception, and ``dict.__bases__'' / ``str.__bases__'' a kernel
	class that prints the same name -- fourteen of the builtins types, each
	disagreeing with its own __mro__.  inspect.getclasstree builds its tree
	from __bases__ alone."

	| s |
	s := self @env0:superclass.
	il == nil ifTrue: [^ s].
	[s ~~ nil and: [s ~~ Object
		and: [(il @env0:___isHiddenBase___: s of: self) and: [s ~~ PythonInstance]]]]
			whileTrue: [s := s @env0:superclass].
	^ s

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___installSessionMethod: aMethod as: aSelector [
	"Make aMethod answer aSelector on the receiver, for THIS session only.

	The kernel's own route, ``compileTransientMethod:dictionaries:
	environmentId:'', refuses every environment-1 method: it checks that the
	method overrides an existing one with a lookup that always asks
	environment 0.  That check sits in a protected method, which a session
	method may not override, and creating a class's transient method
	dictionary is itself protected.  GsPackagePolicy's lookup-cache update is
	the unprotected way in -- it is how the policy installs a user's session
	methods at login -- and it installs any compiled method under any key:
	measured, zero persistent objects modified, the override visible to
	whichClassIncludesSelector: and compiledMethodAt: (so the shadow checks
	in the dispatcher installer see it), surviving an abort, invisible to
	every other session.

	The key need not be the method's own selector: the dispatcher's
	``___grailOrig_'' shadow can be an existing method shared under the
	shadow key."

	^ self ___installSessionMethod: aMethod as: aSelector environmentId: 1

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___installSessionMethod: aMethod as: aSelector environmentId: envId [
	"___installSessionMethod:as: in environment envId."

	| rec |
	rec := self ___sessionMethodRecord___: true.
	"Whether Grail created this class's transient dictionary for envId -- only
	then may ___dropSessionMethods___ discard the whole dictionary."
	(self @env0:transientMethodDictForEnv: envId) == nil
		ifTrue: [(rec @env0:at: 1) @env0:add: envId].
	GsPackagePolicy @env0:current
		@env0:updateMethodLookupCacheForSelector: aSelector @env0:asSymbol
		method: aMethod
		in: self
		environmentId: envId.
	((rec @env0:at: 2) @env0:at: envId otherwise: nil) == nil ifTrue: [
		(rec @env0:at: 2) @env0:at: envId put: IdentityKeyValueDictionary @env0:new].
	((rec @env0:at: 2) @env0:at: envId) @env0:at: aSelector @env0:asSymbol put: aMethod.
	^ self

]

{ #category : 'Grail-Known Calls' }
Behavior >> ___pyMethodToCall___: aSym [
	"My attribute aSym, about to be called: the handle remembered for it
	(___grailPythonClassRead___:), or the full load's answer."

	| table reads known |
	table := System @env0:__sessionStateAt: 29.
	table == nil ifFalse: [
		reads := (table @env0:at: 1) @env0:at: self @env0:class otherwise: nil.
		reads == nil ifFalse: [
			known := reads @env0:at: aSym otherwise: nil.
			known @env0:class == UnboundMethod ifTrue: [^ known].
			known @env0:class == BoundMethod ifTrue: [^ known]]].
	^ self ___pyAttrLoad___: aSym

]


{ #category : 'Grail-Python Metadata' }
Behavior >> ___pythonClassDefines: aName [
	"Does a Python-defined class on the receiver's chain, at or below the
	built-in it rests on, define aName itself (instance or class side)?  A
	merged secondary base's methods are compiled into the subclass, so they
	count as its own.

	Asked of a built-in whose class-side ``__new__:'' family is a class-call
	CONSTRUCTOR rather than CPython's cls-first __new__ -- an exception
	(BaseException class, which had this first) and a module -- to tell
	whether ``Cls.__new__'' is still the built-in's own."

	| c family |
	family := importlib @env0:___pythonNameFamilyOf___: aName.
	c := self.
	[c ~~ nil and: [(c @env0:whichClassIncludesSelector: #'___pyDefinedClass___'
			environmentId: 1) ~~ nil]] whileTrue: [
		((c ___grailOwnsPythonDef___: aName family: family forwarders: true)
			or: [c @env0:class ___grailOwnsPythonDef___: aName family: family forwarders: true])
				ifTrue: [^ true].
		c := c @env0:superclass].
	^ false

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___removeSelector: aSelector environmentId: envId [
	"removeSelector:environmentId: that also works on a class carrying Grail's
	session methods (see ___dropSessionMethods___): drop them, remove the
	selector, then put back every session method but the one removed.  A
	selector that existed only as a session method is removed by the drop."

	| sym removed pmd |
	sym := aSelector @env0:asSymbol.
	removed := self ___dropSessionMethods___.
	^ [pmd := self @env0:persistentMethodDictForEnv: envId.
		((pmd ~~ nil and: [pmd @env0:includesKey: sym]) or: [removed == nil])
			ifTrue: [self @env0:removeSelector: sym environmentId: envId]]
		@env0:ensure: [
			removed @env0:ifNotNil: [:byEnv |
				byEnv @env0:keysAndValuesDo: [:e :sels |
					sels @env0:keysAndValuesDo: [:k :m |
						(e == envId and: [k == sym]) ifFalse: [
							self ___installSessionMethod: m as: k environmentId: e]]]]]

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___sessionMethodRecord___: create [
	"This session's record of the session methods Grail installed on the
	receiver: { envIds whose transient dictionary Grail created . envId ->
	(selector -> method) }, or nil.  Kept because a transient method
	dictionary cannot be READ outside protected mode -- its hash function is
	protected -- so this is the only way to know, and to restore, what is in
	it."

	| temps reg rec |
	temps := SessionTemps @env0:current.
	reg := temps @env0:at: #'GrailSessionMethods' otherwise: nil.
	reg == nil ifTrue: [
		create ifFalse: [^ nil].
		reg := IdentityKeyValueDictionary @env0:new.
		temps @env0:at: #'GrailSessionMethods' put: reg].
	rec := reg @env0:at: self otherwise: nil.
	(rec == nil and: [create]) ifTrue: [
		rec := { IdentitySet @env0:new. IdentityKeyValueDictionary @env0:new }.
		reg @env0:at: self put: rec].
	^ rec

]

{ #category : 'Grail-Class Compilation' }
Behavior >> ___traceCodegenGap___: aSource error: aCompileError [
	"Under GRAIL_CODEGEN_TRACE_DIR, append a runtime method that failed to
	compile -- its generated source and the compiler's complaint -- to
	<dir>/codegen_gaps.txt.

	The stub installed in its place says ``see install/import log'', but
	nothing was ever logged: the source exists only for this call, so a
	codegen gap in a class defined at run time (a class inside a function)
	could not be inspected at all.  Module-level classes are already in the
	trace dir's .tpz; this is the half that never reached it."

	| dir file |
	dir := System @env0:gemEnvironmentVariable: 'GRAIL_CODEGEN_TRACE_DIR'.
	(dir == nil or: [dir @env0:isEmpty]) ifTrue: [^ self].
	file := GsFile @env0:open: dir @env0:, '/codegen_gaps.txt' mode: 'a' onClient: false.
	file == nil ifTrue: [^ self].
	[file @env0:nextPutAll: '==== '; @env0:nextPutAll: self @env0:name @env0:asString;
		@env0:nextPutAll: (String @env0:with: Character @env0:lf);
		@env0:nextPutAll: (aCompileError @env0:messageText @env0:ifNil: ['(no details)']) @env0:asString;
		@env0:nextPutAll: (String @env0:with: Character @env0:lf);
		@env0:nextPutAll: aSource @env0:asString;
		@env0:nextPutAll: (String @env0:with: Character @env0:lf)]
		@env0:ensure: [file @env0:close]

]

{ #category : 'Grail-Reflection' }
Behavior >> __base__ [
	"Python ``cls.__base__'': the primary (first) base class.  Grail
	classes are single-inheritance Smalltalk classes, so this is the
	Smalltalk superclass; a class with no superclass (Object) reports
	Python None.  Read as a value — listed among the class-level dunders
	in Object>>___pyAttrLoad___:.  numpy._core._exceptions does
	``cls.__name__ = cls.__base__.__name__'' in a class decorator.

	Class.gs loads before the ``None'' global is declared, so the
	no-superclass case resolves None from the symbol list at run time
	(when it exists) rather than referencing the bare ``None'' symbol
	(which would be an undefined-symbol compile error here)."

	| s il entry |
	"A MULTI-BASE CLASS REPORTS ONE OF ITS DECLARED BASES, not the Smalltalk
	superclass that was chosen to carry its storage.  CPython's __base__ is the
	SOLID BASE -- the base whose instance layout the class uses -- and for
	``type('C', (B, int), {})'' that is int.

	__bases__ already reads the MI registry for exactly this reason; __base__
	did not, so it answered whatever ___selectStorageBase___ picked, which is
	an internal substitute.  The two disagreed about the same class."
	il := System @env0:myUserProfile @env0:symbolList @env0:objectNamed: #importlib.
	"A Smalltalk METACLASS: type for EnumType, as __bases__ answers."
	(il ~~ nil and: [self @env0:isMeta]) ifTrue: [
		^ (il @env0:___visibleMetaclassMro___: self) @env0:at: 2].
	il == nil ifFalse: [
		entry := il @env0:___miRegistry___ @env0:at: self otherwise: nil.
		entry == nil ifFalse: [
			| declared |
			declared := (entry @env0:at: 1) @env0:collect: [:b |
				b @env0:== PythonInstance @env0:ifTrue: [Object] @env0:ifFalse: [b]].
			declared @env0:isEmpty @env0:ifFalse: [
				^ declared
					@env0:detect: [:b | self ___grailInheritsStorageOf___: b]
					ifNone: [declared @env0:at: 1]]]].
	"A base Python has and the Smalltalk ancestry lacks: int for bool."
	self @env0:___pythonOnlyBase___ @env0:ifNotNil: [:base | ^ base].
	s := self ___grailVisibleSuperclass___: il.
	"A Python-defined class's Smalltalk superclass is ``PythonInstance'', which
	is Grail's implementation of the role CPython gives to ``object'' -- so that
	is the name to report.  See
	importlib class >> ___withoutImplementationRoots___:for:."
	s == PythonInstance ifTrue: [^ Object].
	"AND THE SCALAR SUBSTITUTES ARE INTERNAL TOO.  A Grail subclass of int is
	rooted at AbstractPyInt -- Integer is sealed and its instances have no room
	for instance variables -- so ``class D(int): pass'' reported a class whose
	__name__ prints ``int'' and which IS NOT int.  ``D.__base__ is int'' was
	False while its repr read ``<class 'int'>'', which is the worst way for a
	value to be wrong.  __mro__ and __bases__ already hide the general roots;
	these three are the ones __base__ can reach."
	s == AbstractPyInt ifTrue: [^ int].
	s == AbstractPyFloat ifTrue: [^ float].
	"str has TWO substitutes.  AbstractPyStr is the sealed-kernel stand-in, and
	___widenStrBase___ widens a str base to Unicode32 so a subclass can hold
	any code point -- so that is what a ``class E(str)'' is actually rooted at.
	Neither is a Python-visible type; both print as ``str''."
	((s @env0:== AbstractPyStr)
		@env0:or: [(s @env0:== Unicode32) @env0:or: [s @env0:== Unicode16]])
			ifTrue: [^ str].
	^ s == nil
		ifTrue: [System @env0:myUserProfile @env0:symbolList @env0:objectNamed: #'None']
		ifFalse: [s]

]

{ #category : 'Grail-Reflection' }
Behavior >> __bases__ [
	"Python ``cls.__bases__'': the direct base classes as a tuple.
	Single-inheritance approximation — the Smalltalk superclass as a
	1-element Array (empty when there is no superclass), mirroring how
	__mro__ answers a plain Array."

	| il s |
	"The bases object type() was GIVEN, when that was a tuple subclass (builtins
	>> type:_:_:kw:): CPython answers the very object.  Asked only of a class
	type() built, which a method-dictionary probe decides; every other class
	pays nothing more, which matters on deep recursions that read __bases__.
	The holder is asked for by RESPONDS-TO, not by the metaclass defining the
	accessor: a class built over a Python base inherits the accessor and still
	has a holder of its own, and the old test lost its bases object (#3436)."
	((self @env0:includesSelector: #'___pyTypeBuiltClass___' environmentId: 1)
		and: [self ___respondsTo___: #'___dynInstVars___']) ifTrue: [
		([(self @env0:perform: #'___dynInstVars___' env: 1)
				@env0:dynamicInstVarAt: #'___basesObject___']
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil])
				@env0:ifNotNil: [:given | ^ given]].
	"Multiple-inheritance classes report their TRUE declared bases."
	il := System @env0:myUserProfile @env0:symbolList @env0:objectNamed: #importlib.
	"A Smalltalk METACLASS -- EnumType, which is ``Enum class'' -- reports the
	next class of its Python ancestry, type, as __mro__ does
	(importlib class >> ___visibleMetaclassMro___:), not PythonInstance class."
	(il ~~ nil and: [self @env0:isMeta]) ifTrue: [
		^ self ___grailAsTuple___:
			(Array @env0:with: ((il @env0:___visibleMetaclassMro___: self) @env0:at: 2))].
	il == nil ifFalse: [
		| entry |
		entry := il @env0:___miRegistry___ @env0:at: self otherwise: nil.
		"The SAME ``PythonInstance'' -> ``object'' mapping the superclass path
		below applies, because the registry can hold that root too: a class
		built by ``type(name, (), ns)'' has its empty base list defaulted to
		{PythonInstance} before ___mergeSecondaryBases___ registers it, so
		``type('X', (), {}).__bases__'' reported (PythonInstance,) where
		CPython says (object,).  Mapping here rather than at registration
		keeps the registry holding what Grail actually built and confines the
		substitution to the Python-VISIBLE view, which is the same division
		importlib ___withoutImplementationRoots___:for: makes for __mro__."
		entry == nil ifFalse: [
			^ self ___grailAsTuple___: ((entry @env0:at: 1) @env0:collect: [:b |
				b == PythonInstance
					ifTrue: [Object]
					ifFalse: [(il @env0:___exposedBuiltinFor___: b) ifNil: [b]]])]].
	"A base Python has and the Smalltalk ancestry lacks: (int,) for bool."
	self @env0:___pythonOnlyBase___ @env0:ifNotNil: [:base |
		^ self ___grailAsTuple___: (Array @env0:with: base)].
	s := self ___grailVisibleSuperclass___: il.
	"A stand-in root reports as the builtin it stands for -- ``class Y(int)''
	sits on AbstractPyInt, and __bases__ is (int,).  See importlib >>
	___visibleMroOf___:."
	(il ~~ nil and: [s ~~ nil]) ifTrue: [
		(il @env0:___exposedBuiltinFor___: s) ifNotNil: [:ex |
			^ self ___grailAsTuple___: (Array @env0:with: ex)]].
	"``PythonInstance'' -> ``object'', for the reason __base__ gives above.
	Without it ``class Plain: pass'' reported __bases__ == (PythonInstance,)
	where CPython reports (object,), and inspect.getclasstree -- which builds
	its tree purely from __bases__ -- rooted every tree at PythonInstance."
	s == PythonInstance ifTrue: [^ self ___grailAsTuple___: (Array @env0:with: Object)].
	^ self ___grailAsTuple___:
		(s == nil ifTrue: [Array @env0:new] ifFalse: [Array @env0:with: s])

]

{ #category : 'Grail-Reflection' }
Behavior >> __mro__ [
	"Python ``cls.__mro__'': the method resolution order, as a tuple
	beginning with the receiver class and walking up the superclass
	chain.  Single inheritance is the simple chain — correct for the
	exception hierarchy, which is where flask consults
	``exc_class.__mro__'' during error-handler lookup
	(``for cls in exc_class.__mro__: handler_map.get(cls)'').

	The chain runs up through the GemStone-internal ancestors to
	Object; that's harmless for identity-keyed handler maps because
	those internal classes are never registered as handler keys.  It is
	NOT a full C3 linearization — multiple inheritance would need the
	merge — but no exception class uses MI, and the only consumers
	today walk the chain looking for an identity match.

	One internal ancestor IS hidden: ``PythonInstance'', the root every
	Python-defined class sits on, which stands in for CPython's ``object''
	rather than being a base CPython has.  See
	importlib class >> ___withoutImplementationRoots___:for:, which does the
	filtering for both this method and its fallback below.

	Read as a *value* (not wrapped as a BoundMethod) because
	``___pyAttrLoad___:'' lists ``__mro__'' among the class-level
	dunders that always resolve to their value."

	| il result c |
	"Single source of truth: importlib ___mroOf___: derives the C3 MRO,
	splicing an MI-registered ancestor's SECONDARY bases when a
	single-inheritance subclass would otherwise re-walk the raw Smalltalk
	superclass chain and drop them (``class E(int, Flag)'' is
	Integer-chained; a subclass of E must keep Flag/Enum -- Enum
	___grailIsFlagClass: reads __mro__, so auto() numbering and
	issubclass(sub, Flag) both hinge on it).  Fall back to the bare chain
	only before importlib exists (Class.gs loads early).

	The VISIBLE view (___visibleMroOf___:), not ___mroOf___: itself: the
	kernel classes a built-in is implemented on -- KeyValueDictionary and
	Collection above dict, the kernel Exception above BaseException -- are
	not bases Python has, while super() and isinstance still need them."
	il := System @env0:myUserProfile @env0:symbolList @env0:objectNamed: #importlib.
	"None while the class's FIRST mro() call runs, as CPython's tp_mro is NULL
	then (importlib >> ___mroPendingSet___)."
	(il ~~ nil and: [il @env0:___mroIsPending___: self]) ifTrue: [
		^ System @env0:myUserProfile @env0:symbolList @env0:objectNamed: #'None'].
	il == nil ifFalse: [^ self ___grailAsTuple___: (il @env0:___visibleMroOf___: self)].
	result := OrderedCollection @env0:new.
	c := self.
	[c == nil] whileFalse: [
		"Same PythonInstance elision importlib does, open-coded: this branch
		runs only before importlib exists, so it cannot call over there."
		((c @env0:== PythonInstance) @env0:and: [c @env0:~~ self])
			ifFalse: [result @env0:add: c].
		c := c @env0:superclass.
	].
	^ self ___grailAsTuple___: result

]

{ #category : 'Grail-Reflection' }
Behavior >> __subclasses__ [
	"Python ``cls.__subclasses__()'': the class's DIRECT subclasses, as a list.

	Answered as a real method, like ``mro'' and unlike ``__mro__'': CPython's is
	callable, and callers pass the result straight to len() or iterate it.

	The Python-visible subclasses only.  Grail presents some of a class's
	Smalltalk descendants to Python and hides the rest -- ``dict'' has PyDict
	beneath it, ``str'' has the Unicode variants -- so the answer has to be the
	set CPython would name, not the raw ``subclasses''.  functools already owns
	that computation for its ABC C3 walk (___pyDirectSubclassesOf___:, by name;
	this answers them in definition order, ___pyDirectSubclassesInOrderOf___:),
	including the part a plain Smalltalk walk gets WRONG: a multiple-inheritance class is
	chained under its primary base alone, so its secondary bases have to come out
	of importlib's MI registry or they never see it at all.  Delegated rather
	than reimplemented, so the two cannot drift.

	Resolved through the symbol list because Class.gs is filed long before
	functools.gs; a bare reference would not compile.  Before functools exists,
	the raw Smalltalk subclasses are the honest approximation -- nothing calls
	this that early, and answering an empty list would be a worse lie."

	| ft out lst |
	ft := System @env0:myUserProfile @env0:symbolList @env0:objectNamed: #functools.
	out := ft == nil
		ifTrue: [self @env0:subclasses @env0:asOrderedCollection]
		ifFalse: [ft @env0:___instance___ @env1:___pyDirectSubclassesInOrderOf___: self].
	lst := Python @env0:at: #list otherwise: nil.
	lst == nil ifTrue: [^ Array @env0:withAll: out].
	^ lst @env0:withAll: out

]

{ #category : 'Grail-Reflection' }
Behavior >> __type_params__ [
	"``cls.__type_params__'': the PEP 695 type parameters, as a tuple of
	typing.TypeVar -- and an EMPTY tuple for a class that declares none, which
	is what CPython gives every ordinary class.

	BUILT ON FIRST READ, from the NAMES ClassDefAst recorded at class creation.
	That laziness is the design and not an optimisation: materialising a
	TypeVar means importing typing, and typing defines its own generic classes
	(``SupportsAbs[T]'', ``SupportsRound[T]''), so doing it while a class is
	being defined re-enters typing's own import and breaks ForwardRef --
	deterministically, and far from here.  An earlier cut did it eagerly and
	had to be reverted for exactly that.

	An ASSIGNED value wins, because ``A.__type_params__ = whatever'' is legal
	and lands in the class-attribute holder, which ___pyAttrLoad___ reads
	before it reaches a method like this one.

	A name that cannot be turned into a TypeVar -- typing missing, or the
	import failing -- answers the empty tuple rather than raising: this is
	introspection, and a reader that cannot get the parameters is better served
	by ``none'' than by an exception from an attribute read."

	| names vars holder assigned result |
	holder := [self @env0:perform: #___dynInstVars___ env: 1]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	"AN ASSIGNED VALUE WINS.  ``A.__type_params__ = whatever'' is legal and
	lands in the holder; the class-level value-attribute branch that routes
	here runs BEFORE the holder is consulted, so the assignment has to be
	honoured from inside rather than around."
	assigned := [self @env1:___classAttrOverlayLookup___: self name: #'__type_params__']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	assigned @env0:isNil ifFalse: [^ assigned].
	holder @env0:isNil ifFalse: [
		assigned := [holder @env0:dynamicInstVarAt: #'__type_params__']
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
		assigned @env0:isNil ifFalse: [^ assigned]].
	names := holder @env0:isNil
		ifTrue: [nil]
		ifFalse: [[holder @env0:dynamicInstVarAt: #'___typeParamNames___']
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil]].
	(names @env0:isNil @env0:or: [names @env0:isEmpty])
		ifTrue: [^ tuple @env0:withAll: (Array @env0:new: 0)].
	"One builder for every shape, which also reads the ``*Ts'' / ``**P'' kind
	 prefix -- a TypeVarTuple or ParamSpec was built as a TypeVar here."
	vars := names @env0:collect: [:n | ExecBlock @env0:___pyTypeVarNamed___: n
		globals: (ExecBlock @env0:___pyGlobalsOfClass___: self)].
	"BUILT ONCE, then cached where the ``assigned'' branch above reads it.  A
	 class's type parameters are FIXED objects: ``(T,) = Gen.__type_params__''
	 followed by a second read must answer the same T, and everything that
	 resolves a forward reference through the class's type parameters depends
	 on it -- ForwardRef('T').evaluate(owner=Gen) is T (test_annotationlib
	 test_evaluate_with_type_params).  Building afresh on every read gave a new
	 TypeVar each time.  The laziness itself stays, for the import-cycle reason
	 above; only the result is kept."
	result := tuple @env0:withAll: (Array @env0:withAll: vars).
	[holder @env0:dynamicInstVarAt: #'__type_params__' put: result]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	^ result

]

{ #category : 'Grail-Reflection' }
Behavior >> mro [
	"Python ``cls.mro()'': the method resolution order as a LIST.

	The same linearization ``cls.__mro__'' answers -- this is the callable
	spelling of it, and CPython's differs only in returning a fresh list where
	__mro__ is a tuple.  A metaclass computing subclass relationships reaches for
	it (test_typechecks's ABC.__subclasscheck__ does ``any(c in candidates for c
	in sub.mro())''), and abc-style code generally prefers it because the list is
	safe to mutate.

	Answered as a real method rather than a value, so ``cls.mro'' wraps as a
	BoundMethod and ``cls.mro()'' calls it -- unlike __mro__, which
	___pyAttrLoad___: lists among the dunders that always read as their value.

	EXCEPT while a metaclass mro() is running for the class, where the call is
	``type.mro(cls)'' or ``super().mro()'' and wants C3 over the bases the class
	has now -- not the hook's previous answer, and not __mro__, which reads None
	during the first call (importlib >> ___mroForCall___:)."

	| lst il order |
	lst := Python @env0:at: #list otherwise: nil.
	il := Python @env0:at: #importlib otherwise: nil.
	order := il == nil ifTrue: [self __mro__] ifFalse: [il @env0:___mroForCall___: self].
	lst == nil ifTrue: [^ Array @env0:withAll: order].
	^ lst @env0:withAll: order

]

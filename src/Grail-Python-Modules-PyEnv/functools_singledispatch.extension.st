Extension { #name : 'functools_singledispatch' }

{ #category : 'Grail-Instance Creation' }
functools_singledispatch class >> ___on: aFunc [
	| inst |
	inst := self ___new___.
	inst @env0:dynamicInstVarAt: #default put: aFunc.
	inst @env0:dynamicInstVarAt: #registry put: IdentityKeyValueDictionary @env0:new.
	inst @env0:dynamicInstVarAt: #dispatchCache put: IdentityKeyValueDictionary @env0:new.
	inst @env0:dynamicInstVarAt: #abcCacheToken put: nil.
	^ inst

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch class >> ___resolveDottedName___: aString [
	"NOT CALLED any more: register() reads an annotation's VALUE, as CPython
	does (___inferRegisterType___:).  Kept because an incremental install cannot
	remove an env-1 method (rowan/needs-newer-rowan.txt); remove it with that."

	^ nil

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> ___annotationSourceStrings___: aFunc [
	"NOT CALLED any more: register() reads an annotation's VALUE, as CPython
	does (___inferRegisterType___:).  Kept because an incremental install cannot
	remove an env-1 method (rowan/needs-newer-rowan.txt); remove it with that."

	^ nil

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> ___annotationUnionMemberNames___: aText [
	"NOT CALLED any more: register() reads an annotation's VALUE, as CPython
	does (___inferRegisterType___:).  Kept because an incremental install cannot
	remove an env-1 method (rowan/needs-newer-rowan.txt); remove it with that."

	^ nil

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> ___annotationUnionMembers___: aText [
	"NOT CALLED any more: register() reads an annotation's VALUE, as CPython
	does (___inferRegisterType___:).  Kept because an incremental install cannot
	remove an env-1 method (rowan/needs-newer-rowan.txt); remove it with that."

	^ nil

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> ___annotationUnionOfClasses___: aText [
	"NOT CALLED any more: register() reads an annotation's VALUE, as CPython
	does (___inferRegisterType___:).  Kept because an incremental install cannot
	remove an env-1 method (rowan/needs-newer-rowan.txt); remove it with that."

	^ nil

]

{ #category : 'Grail-Python protocol' }
functools_singledispatch >> ___call__: positional kw: kwargs [
	"``f.__call__(x)'' is ``f(x)'', dispatched -- see UnboundMethod >>
	___call__:kw:."

	^ self value: positional value: kwargs

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> ___checkAbcCacheToken___ [
	"Drop the cache when abc.get_cache_token() has moved, i.e. when SOMETHING
	has been registered on an ABC since the last dispatch.  Such a
	registration never reaches this object, yet it can change what a cached
	class should dispatch to.

	Read straight off the already-imported abc module: dispatching must not
	trigger an import, and a session that has never imported abc cannot have
	registered anything on an ABC either, so a missing module means the token
	cannot have moved."

	| abcModule token seen |
	abcModule := ((System @env0:myUserProfile @env0:symbolList
		@env0:objectNamed: #importlib) @env1:modules)
			@env0:at: 'abc' otherwise: nil.
	abcModule == nil ifTrue: [^ self].
	"abc.get_cache_token(), the public spelling CPython's singledispatch uses.
	This read a module global, _abc_invalidation_counter, that only Grail's
	old stub abc kept; with CPython's abc the counter is ABCMeta's, the read
	answered nothing, and the cache was never dropped -- so a class registered
	on an ABC after its first dispatch kept dispatching the old way
	(test_functools test_mro_conflicts)."
	token := [(abcModule ___pyAttrLoad___: #'get_cache_token')
			___pyCallValue___: #() kw: nil]
		@env0:on: AbstractException
		do: [:ex | ex @env0:return: nil].
	token == nil ifTrue: [^ self].
	seen := self @env0:dynamicInstVarAt: #abcCacheToken.
	(seen @env0:= token) ifTrue: [^ self].
	self @env0:dynamicInstVarAt: #abcCacheToken put: token.
	self ___clearDispatchCache___

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> ___clearDispatchCache___ [
	"Every register() invalidates every cached decision: a newly registered
	class can be more specific than one already resolved and cached."

	self @env0:dynamicInstVarAt: #dispatchCache
		put: IdentityKeyValueDictionary @env0:new

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> ___dispatchFor___: anObject [
	"The implementation for a call whose dispatch argument is anObject --
	CPython's ``dispatch(args[0].__class__)''.  singledispatchmethod asks this
	too.

	The argument's PYTHON class, not ``anObject class''.  They differ for every
	callable: one Smalltalk class backs several CPython types (BoundMethod is
	``function'', ``method'' and ``builtin_function_or_method''), so an
	implementation registered for types.FunctionType was never found and the
	default ran.  They differ too for a class with a metaclass, and for an
	object that reports another __class__ (a weakref proxy, Mock(spec=C)).

	A C extension's object reports its C type, which is a proxy and not a class
	a registry can hold, so it keeps dispatching on its Smalltalk class."

	| cls |
	cls := anObject ___pyAttrLoad___: #'__class__'.
	(cls isKindOf: Behavior) ifFalse: [cls := anObject @env0:class].
	^ self dispatch: cls

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> ___dispatchName___ [
	"The wrapped function's name for error messages, falling back to a
	generic label if update_wrapper never ran (a wrapper built directly via
	___on:)."

	^ (self @env0:dynamicInstVarAt: #'__name__')
		@env0:ifNil: ['singledispatch function']

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> ___inferRegisterType___: aFunc [
	"The classes plain ``@g.register'' registers aFunc for, read from its first
	annotation as CPython reads it:

	    argname, cls = next(iter(get_type_hints(func, format=Format.FORWARDREF).items()))

	The annotation is EVALUATED, where aFunc was written.  This used to parse the
	annotation's source text and look the names up in the symbol list, which holds
	none of the program's own classes: ``x: MyClass'' was an unresolved forward
	reference, ``x: MyClass | None'' was registered under its own text and never
	matched, and a local class named ``int'' registered the built-in one.

	FORWARDREF because a later parameter may name something not defined yet;
	get_type_hints then answers a ForwardRef for it instead of raising."

	| importer annotationlib formats hints entry value classes reason |
	importer := builtins instance.
	(importer _getattr: { aFunc. '__annotate__'. None } kw: nil) == None ifTrue: [
		TypeError ___signal___: (self ___invalidRegisterMessage___: aFunc)].
	annotationlib := importer ___import__: { 'annotationlib' } kw: nil.
	formats := annotationlib ___pyAttrLoad___: #'Format'.
	hints := ((importer ___import__: { 'typing' } kw: nil) ___pyAttrLoad___: #'get_type_hints')
		___pyCallValue___: { aFunc }
		kw: ((PyDict @env0:new)
			@env0:at: 'format' put: (formats ___pyAttrLoad___: #'FORWARDREF');
			@env0:yourself).
	entry := hints items __iter__ __next__.
	value := entry @env0:at: 2.
	classes := self ___registrableClasses___: value.
	classes == nil ifFalse: [^ classes].
	reason := (value isKindOf: PyUnionType)
		ifTrue: [' not all arguments are classes.']
		ifFalse: [
			(value isKindOf: (annotationlib ___pyAttrLoad___: #'ForwardRef'))
				ifTrue: [' is an unresolved forward reference.']
				ifFalse: [' is not a class.']].
	TypeError ___signal___: ('Invalid annotation for '
		@env0:, (self ___safeRepr___: (entry @env0:at: 1)) @env0:, '. '
		@env0:, (self ___safeRepr___: value) @env0:, reason)

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> ___invalidRegisterMessage___: anOffender [
	"CPython names the OFFENDING argument and says what to do instead:

	    Invalid first argument to `register()`: 42. Use either
	    `@register(some_class)` or plain `@register` on an annotated function.

	Grail described the diagnosis instead (``no type annotation found''), which
	reads fine but is not what callers match on."

	^ ('Invalid first argument to `register()`: '
		@env0:, (self ___safeRepr___: anOffender)
		@env0:, '. Use either `@register(some_class)` or plain `@register` on an '
		@env0:, 'annotated function.') @env0:asString

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> ___joinWithBars___: names [
	"NOT CALLED any more: register() reads an annotation's VALUE, as CPython
	does (___inferRegisterType___:).  Kept because an incremental install cannot
	remove an env-1 method (rowan/needs-newer-rowan.txt); remove it with that."

	^ nil

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> ___registrableClasses___: anObject [
	"The classes register() takes anObject to mean, or nil when it is neither a
	class nor a union of classes -- CPython's _is_valid_dispatch_type.  A union is
	registered once per member; the union itself never goes into the registry."

	| members |
	(anObject isKindOf: Behavior) ifTrue: [^ { anObject }].
	(anObject isKindOf: PyUnionType) ifFalse: [^ nil].
	members := (anObject ___pyAttrLoad___: #'__args__') @env0:asArray.
	^ (members @env0:allSatisfy: [:each | each isKindOf: Behavior])
		ifTrue: [members]
		ifFalse: [nil]

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> ___registryKey___: aKey [
	"NOT CALLED any more: a builtin type's name is the class itself now.  While
	it was a BoundMethod this mapped a method's NAME to a class, so plain
	``@g.register'' over a module's ``def complex(x: A)'' registered nothing and
	answered a decorator.  Kept because an incremental install cannot remove an
	env-1 method (rowan/needs-newer-rowan.txt); remove it with that."

	^ nil

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> ___resolveAnnotationClass___: aName [
	"NOT CALLED any more: register() reads an annotation's VALUE, as CPython
	does (___inferRegisterType___:).  Kept because an incremental install cannot
	remove an env-1 method (rowan/needs-newer-rowan.txt); remove it with that."

	^ nil

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> ___safeRepr___: anObject [
	"repr(anObject) as a plain String, falling back to the class name when repr
	raises or answers something unusable -- an error message must not fail while
	being built, and the result is concatenated with String literals."

	^ [(anObject @env1:__repr__) @env0:asString]
		@env0:on: AbstractException
		do: [:ex | ex @env0:return: anObject @env0:class @env0:name @env0:asString]

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> _register: positional kw: kwargs [
	| arguments |
	arguments := TypeError @env0:___argumentsOf___: positional keywords: kwargs
		named: #('cls' 'func') positionalOnly: 0 required: 1 for: 'register'.
	^ self register: (arguments @env0:at: 1)
		_: ((arguments @env0:at: 2) @env0:ifNil: [None])

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> dispatch: cls [
	"The most specific registered implementation for cls, else the default.

	Resolved by _find_impl over the COMPOSED mro, as CPython does: an ABC
	registration is ordered by SPECIFICITY rather than by whichever matching
	key a hash walk happened to reach first, and two equally specific
	unrelated ABCs raise RuntimeError instead of one of them silently
	winning.

	There is deliberately NO exact-__mro__ fast path in front of this.  It
	would be wrong, not just redundant: a class on cls's own __mro__ can lose
	to a more specific registered ABC.  test_mro_conflicts pins it -- Sized
	is an explicit base of O, yet once Set (a subclass of both Sized and
	Container) is registered on O, Set wins.  The cache below is what pays
	for composing an mro instead of walking one."

	| reg key cache impl |
	reg := self @env0:dynamicInstVarAt: #registry.
	key := cls.
	"An ABC registration can invalidate a cached decision without touching
	this dispatcher -- ``c.Set.register(O)'' makes Set outrank the Sized entry
	already cached for O.  CPython re-checks abc.get_cache_token() on every
	dispatch for exactly that reason, and so does this."
	self ___checkAbcCacheToken___.
	cache := self @env0:dynamicInstVarAt: #dispatchCache.
	(cache @env0:includesKey: key) ifTrue: [^ cache @env0:at: key].
	impl := (functools @env0:___instance___) ___findImplFor___: key registry: reg.
	(impl == nil and: [key isKindOf: Behavior]) ifTrue: [
		"Nothing CPython would consider matched.  Fall back to the RAW
		Smalltalk chain, which holds classes CPython has no separate name for
		and _find_impl therefore cannot see: ``int'' normalizes to Integer as
		a registry key, but Integer reports the Python name ``int'' -- the
		same as its SmallInteger subclass -- so the composed mro collapses the
		two and a registration against Integer becomes unreachable.

		Ranked BELOW everything in the composed mro on purpose: these are
		Grail's own links, so they must not outrank a class CPython would
		have ordered.  This generalizes two widenings that used to be
		hand-coded here for str and int."
		(key __mro__) @env0:do: [:c |
			(impl == nil and: [reg @env0:includesKey: c])
				ifTrue: [impl := reg @env0:at: c]].
		"Two widenings the chain still cannot reach: isinstance(x, str) is
		true for EVERY CharacterCollection (str maps to Unicode7, but a plain
		String's chain never passes it), and int subclasses are AbstractPyInt
		siblings of Integer rather than descendants."
		((key == CharacterCollection)
			or: [key @env0:inheritsFrom: CharacterCollection]) ifTrue: [
			(reg @env0:includesKey: Unicode7)
				ifTrue: [impl := reg @env0:at: Unicode7]].
		(impl == nil
			and: [(key == AbstractPyInt)
				or: [key @env0:inheritsFrom: AbstractPyInt]]) ifTrue: [
			(reg @env0:includesKey: Integer)
				ifTrue: [impl := reg @env0:at: Integer]]].
	impl == nil ifTrue: [impl := self @env0:dynamicInstVarAt: #default].
	cache @env0:at: key put: impl.
	^ impl

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> register: clsOrFunc [
	"``@g.register(cls)'', or plain ``@g.register'' on an annotated function."

	^ self register: clsOrFunc _: None

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> register: cls _: aFunc [
	"CPython's ``register(cls, func=None)''.  Three uses, told apart as CPython
	does -- by whether cls is a class (or a union of classes), then by whether
	there is a func:

	    g.register(cls, func)     registers func
	    @g.register(cls)          answers the decorator that will
	    @g.register               cls is the function; its annotation names
	                              the classes"

	| classes function |
	classes := self ___registrableClasses___: cls.
	function := aFunc.
	aFunc == None
		ifTrue: [
			classes == nil ifFalse: [
				^ [:positional :keywords |
					self register: cls _: ((TypeError @env0:___argumentsOf___: positional
						keywords: keywords named: #('f') positionalOnly: 0 required: 1
						for: 'register') @env0:at: 1)]].
			classes := self ___inferRegisterType___: cls.
			function := cls]
		ifFalse: [
			classes == nil ifTrue: [
				TypeError ___signal___: ('Invalid first argument to `register()`. '
					@env0:, (self ___safeRepr___: cls)
					@env0:, ' is not a class or union type.')]].
	classes @env0:do: [:each |
		(self @env0:dynamicInstVarAt: #registry) @env0:at: each put: function].
	self ___clearDispatchCache___.
	^ function

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> registry [
	^ self @env0:dynamicInstVarAt: #registry

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatch >> value: positional value: keywords [
	"Calling the generic function: dispatch on args[0].__class__."

	| impl |
	positional @env0:isEmpty ifTrue: [
		"CPython names the FUNCTION, not the machinery:
		``f requires at least 1 positional argument''.  The name comes from
		the update_wrapper copy done in functools>>singledispatch:; read it
		straight out of the dynamic-instVar store rather than sending
		``__name__'', which is not a method on this class."
		TypeError ___signal___: (self ___dispatchName___)
			@env0:, ' requires at least 1 positional argument'].
	impl := self ___dispatchFor___: (positional @env0:at: 1).
	^ impl value: positional value: keywords

]

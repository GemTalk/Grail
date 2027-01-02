Extension { #name : 'ShimForeignSubclass' }

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass class >> ___grailClassGetitemDispatch___: index [
	"``C[index]'': a hook written in Python, the class's or its metaclass's,
	else the C base's __class_getitem__, with C as cls.  It answered C, and
	C[int].__origin__ was an AttributeError (frozenlist's FrozenList)."

	| answer hook |
	answer := super ___grailClassGetitemDispatch___: index.
	(answer ~~ self or: [self ___grailDefinesBelowForeignBase___: '__class_getitem__'])
		ifTrue: [^ answer].
	hook := [self ___pyAttrLoad___: #'__class_getitem__']
		@env0:on: AttributeError do: [:ex | ex @env0:return: nil].
	hook == nil ifTrue: [
		TypeError ___signal___: ('type ''' @env0:,
			(self ___pyAttrLoad___: #'__name__') @env0:asString @env0:, ''' is not subscriptable')].
	^ hook value: { index } value: nil

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass class >> ___grailDefinesBelowForeignBase___: aName [
	"Does a Python class between this one and the foreign base define aName
	in its own __dict__ -- or hold another base's, which __dict__ leaves out?
	``class C(np.float64, Mixin)'' runs Mixin's __init__, for float64 has none
	(importlib class >> ___mergeSecondaryBases___:bases:resolved:)."

	| c family |
	family := importlib @env0:___pythonNameFamilyOf___: aName @env0:asSymbol.
	c := self.
	[c @env0:notNil and: [c ~~ ShimForeignSubclass]] whileTrue: [
		((c ___pyAttrLoad___: #'__dict__') __contains__: aName) == true ifTrue: [^ true].
		(family @env0:anySatisfy: [:sel | c @env0:includesSelector: sel environmentId: 1])
			ifTrue: [^ true].
		c := c @env0:superclass].
	^ false

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass class >> ___grailMetaclassCall___: positional kw: kwargs [
	"``cls(...)'' -- type_call for a class whose base is a C type: its __new__
	(a Python one, or the base's tp_new through ``base.__new__'', which
	allocates through the class's subtype mirror: CPythonShim>>
	PyType_AllocForeignSubclass:type:basicSize:), then __init__ when the
	result is an instance: a Python one when a class below the base defines
	one, else the base's, its tp_init, as a CPython subtype inherits it
	(ShimForeignSubclass>>___grailForeignInit___:kw:).  Skipping the base's
	left ``class P(PCG64): pass'' unseeded and with no lock."

	| newFn obj base |
	"A C base with no tp_new cannot make instances, and no subtype of it can
	unless Python supplies a __new__: CPython's type_call refuses with the
	SUBTYPE's name, which it inherits a NULL tp_new along with."
	(self ___grailDefinesBelowForeignBase___: '__new__') ifFalse: [
		base := ShimForeignSubclass @env0:___foreignBaseOf: self.
		(base @env0:notNil and: [(CPythonShim @env0:current @env0:foreignTypeHasNew: base @env0:cPtr) not])
			ifTrue: [^ TypeError ___signal___:
				('cannot create ''' @env0:, (self ___pyAttrLoad___: #'__name__') @env0:asString @env0:, ''' instances')].
		"Nor can it take arguments when it has its __init__ from there too, and
		the base makes instances with object's tp_new and has no tp_init: that
		is object_new's ``S() takes no arguments''."
		(base @env0:notNil
			and: [(positional @env0:isEmpty @env0:not or: [kwargs ~~ nil and: [kwargs @env0:isEmpty @env0:not]])
			and: [(self ___grailDefinesBelowForeignBase___: '__init__') @env0:not
			and: [CPythonShim @env0:current @env0:foreignTypeTakesNoArguments: base @env0:cPtr]]])
			ifTrue: [^ TypeError ___signal___:
				((self ___pyAttrLoad___: #'__name__') @env0:asString @env0:, '() takes no arguments')]].
	newFn := self ___pyAttrLoad___: #'__new__'.
	obj := newFn value: ((Array @env0:with: self) @env0:, positional) value: kwargs.
	(obj @env0:isKindOf: self) ifTrue: [
		(self ___grailDefinesBelowForeignBase___: '__init__')
			ifTrue: [((obj ___pyAttrLoad___: #'__init__') value: positional value: kwargs)
				@env0:___checkInitResult___]
			ifFalse: [obj @env0:___grailForeignInit___: positional kw: kwargs]].
	^ obj

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass class >> ___grailOnlyForwards___: aSym from: aClass [
	"Is aSym an operator that I compile, to forward it to the C base, and that
	no Python class from aClass up to me defines?

	Not a method object has as well: every class answers __eq__, __repr__ or
	__init__, whatever its C base defines."

	| family |
	(aSym @env0:size @env0:> 4 and: [(aSym @env0:at: 1) == $_ and: [(aSym @env0:at: 2) == $_]])
		ifFalse: [^ false].
	family := importlib @env0:___pythonNameFamilyOf___: aSym @env0:asSymbol.
	^ (family @env0:anySatisfy: [:sel |
			ShimForeignSubclass @env0:includesSelector: sel environmentId: 1])
		and: [(#( #'__eq__' #'__ne__' #'__lt__' #'__le__' #'__gt__' #'__ge__' #'__hash__'
				#'__repr__' #'__str__' #'__init__') @env0:includesIdentical: aSym) not
		and: [(self ___methodDefinedFrom___: aClass upTo: ShimForeignSubclass name: aSym) not]]

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass class >> ___pyAttrLoad___: aSym [
	"A class attribute the Python classes do not define is the foreign base's:
	``memmap.sum'', and the ``__array_finalize__'' numpy reads off the TYPE and
	compares with ndarray's own.  ``__new__'' too, unless a Python class below
	the base defines it: object's would make an instance with no body.  And
	``__init__'', which object defines as well: ``Sub.__init__(self, seed)''
	ran object's, a no-op, where CPython runs the base's tp_init."

	| found v noFallback |
	noFallback := ShimForeignSubclass @env0:___grailNoFallbackFor: self name: aSym.
	((aSym == #'__new__' or: [aSym == #'__init__']) and: [noFallback not]) ifTrue: [
		(self ___grailDefinesBelowForeignBase___: aSym @env0:asString) ifFalse: [
			^ self @env0:___grailForeignBaseProxy___ ___pyAttrLoad___: aSym]].
	found := true.
	v := [super ___pyAttrLoad___: aSym]
		@env0:on: AttributeError do: [:ex | found := false. ex @env0:return: nil].
	(found and: [((v @env0:isKindOf: UnboundMethod)
			and: [self ___grailOnlyForwards___: aSym from: self]) not]) ifTrue: [^ v].
	(noFallback and: [found not]) ifTrue: [^ super ___pyAttrLoad___: aSym].
	"A forwarder of this class's is no attribute of the Python class's: the
	base's own is, or none (#4055)."
	v := noFallback
		ifTrue: [nil]
		ifFalse: [[self @env0:___grailForeignBaseProxy___ ___pyAttrLoad___: aSym]
			@env0:on: AttributeError do: [:ex | ex @env0:return: nil]].
	((v @env0:isKindOf: ShimForeignObject)
		and: [v @env0:typeName @env0:= 'builtin_function_or_method']) ifTrue: [
			^ (CPythonShim @env0:current) @env0:foreignRebind: v @env0:cPtr toClass: self].
	v == nil ifFalse: [^ v].
	^ AttributeError ___signal___: ('type object ''' @env0:,
		(self ___pyAttrLoad___: #'__name__') @env0:asString @env0:, ''' has no attribute '''
		@env0:, aSym @env0:asString @env0:, '''')

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass class >> __base__ [
	"See __bases__."

	((ShimForeignSubclass @env0:___foreignBases) @env0:includesKey: self) ifTrue: [
		^ ShimForeignSubclass @env0:___foreignBaseOf: self].
	^ super __base__

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass class >> __bases__ [
	"The foreign type for a class built directly on it, as CPython has it.  One
	with other bases beside it has them all recorded, where super looks."

	((importlib @env0:___miRegistry___) @env0:includesKey: self) ifTrue: [^ super __bases__].
	((ShimForeignSubclass @env0:___foreignBases) @env0:includesKey: self) ifTrue: [
		^ self ___grailAsTuple___:
			(Array @env0:with: (ShimForeignSubclass @env0:___foreignBaseOf: self))].
	^ super __bases__

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass class >> __mro__ [
	"The C type's own MRO takes this class's place in a subclass's, where every
	reader of an MRO has it (importlib class >> ___withForeignMro___:).  Kept
	because an installed Grail cannot drop an env-1 method."

	^ super __mro__

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> ___definesProtocolMethod___: aName selectors: selectorArray [
	"My own __enter__ and __exit__ stand for the C base's, so they count only
	where it has them."

	| sym |
	sym := aName @env0:asSymbol.
	^ (self ___dynamicClassAttr___: sym) @env0:notNil
		or: [(self ___methodDefinedFrom___: self @env0:class upTo: ShimForeignSubclass name: sym)
			or: [(self ___foreignBaseDunder___: sym) ~~ nil]]

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> ___foreignBaseDunder___: baseSym [
	"The C base's method baseSym, bound to the body, or nil."

	| found |
	found := self ___pyAttrForeignBaseLoad___: baseSym.
	(found == nil or: [found @env0:value == None]) ifTrue: [^ nil].
	^ found @env0:value

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> ___foreignIterates___ [
	"Does a Python class of mine, or the C base, iterate?"

	^ #( #'__iter__' #'__getitem__' ) @env0:anySatisfy: [:each |
		(self ___methodDefinedFrom___: self @env0:class upTo: ShimForeignSubclass name: each)
			or: [(self ___foreignBaseDunder___: each) ~~ nil]]

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> ___foreignNumberValue___ [
	"The float or complex the C half is, or nil."

	^ grailForeignBody @env0:isNil
		ifTrue: [nil]
		ifFalse: [self @env0:___grailBodyProxy___ ___foreignNumberValue___]

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> ___init__: positional kw: kwargs [
	<grailNotAnAttribute>
	"The C base's __init__, its tp_init, which a CPython subtype inherits
	(ShimForeignSubclass>>___grailForeignInit___:kw:): what ``self.__init__(
	seed)'' and ``super().__init__(seed)'' reach when no Python class between
	defines one.  object's answered both, a no-op, ahead of the base, so
	``super().__init__(seed)'' in a subclass of numpy.random.PCG64 left it
	unseeded and with no lock, and its first use failed with AttributeError
	__exit__.  A C type with no tp_init of its own (ndarray) has object's, as
	in CPython.

	The pragma keeps it out of a subclass's __dict__, where it would read as
	the subclass's own __init__, and ``Sub.__init__'' would answer it rather
	than the base's slot wrapper (ShimForeignSubclass class>>
	___pyAttrLoad___:)."

	^ (self @env0:___grailForeignInit___: positional kw: kwargs)
		@env0:ifNil: [super ___init__: positional kw: kwargs]

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> ___pyAttrForeignBaseLoad___: aSym [
	"What the Python classes and the instance do not define is the base type's,
	read off the body -- ndarray's ``shape'', ``sum'', ``T'' on a memmap --
	before __getattr__ and the AttributeError (object>>___pyAttrLoad___:).
	CPython's order differs only for a base DATA descriptor shadowed by an
	instance attribute of the same name."

	| found v |
	grailForeignBody @env0:isNil ifTrue: [^ nil].
	(ShimForeignSubclass @env0:___grailNoFallbackFor: self name: aSym) ifTrue: [^ nil].
	found := true.
	v := [self @env0:___grailBodyProxy___ ___pyAttrLoad___: aSym]
		@env0:on: AttributeError do: [:ex | found := false. ex @env0:return: nil].
	found ifFalse: [^ nil].
	^ aSym @env0:-> v

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> ___pyAttrLoad___: aSym [
	"An operator I forward to the C base is an attribute only where the base
	has it: hasattr(x, '__len__') was True for an instance of every Python
	class over a C type, and its __getattr__ was not asked (#4055)."

	| v |
	v := super ___pyAttrLoad___: aSym.
	((v @env0:isKindOf: BoundMethod)
		and: [v @env0:receiver == self
		and: [ShimForeignSubclass ___grailOnlyForwards___: aSym from: self @env0:class]])
			ifFalse: [^ v].
	(self ___pyAttrForeignBaseLoad___: aSym) @env0:ifNotNil: [:assoc | ^ assoc @env0:value].
	(self ___pyAttrHasGetattr___) ifTrue: [^ self ___pyAttrCallGetattr___: aSym @env0:asString].
	^ AttributeError @env0:___signalMissing___: aSym @env0:asString on: self

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> ___pyAttrStore___: aName put: aValue [
	"A DATA descriptor of the C base -- ndarray's ``shape'' (numpy's matrix
	sets ``self.shape'' in __array_finalize__), ``dtype'' -- is the base's to
	set, through the body; every other name is this half's own attribute, as
	it would be the instance dict's in CPython.  The base's descriptor names
	are fetched once per type (CPythonShim>>foreignDataDescriptorNames:), so an
	ordinary store needs no call into C."

	| shim body |
	body := grailForeignBody.
	body @env0:notNil ifTrue: [
		shim := CPythonShim @env0:current.
		((shim @env0:foreignDataDescriptorNames: (body @env0:int64At: 8))
				@env0:includes: aName @env0:asSymbol)
			ifTrue: [
				(shim @env0:foreignSetAttr: body @env0:memoryAddress
					name: aName @env0:asString value: aValue) == true ifTrue: [^ aValue]]].
	^ super ___pyAttrStore___: aName put: aValue

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> ___typeDunder___: baseSym [
	"A special method the Python classes do not define is the C base's, read
	off the body: ``class It(np.nditer)'' is a context manager too.  See
	ShimForeignObject >> ___typeDunder___:."

	(super ___typeDunder___: baseSym) @env0:ifNotNil: [:found | ^ found].
	(ShimForeignObject ___grailIsTableDunder___: baseSym) ifFalse: [^ nil].
	(self ___methodDefinedFrom___: self @env0:class upTo: ShimForeignSubclass name: baseSym)
		ifTrue: [^ nil].
	^ self ___foreignBaseDunder___: baseSym

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> ___typeDunderMayHold___: baseSym [
	"The C base may have it: see ___typeDunder___:."

	^ (ShimForeignObject ___grailIsTableDunder___: baseSym)
		or: [super ___typeDunderMayHold___: baseSym]

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> ___unboundSelfFor: aClass [
	"The receiver for ``float.__repr__(x)'' where x's class is a Python one
	over numpy.float64: the C half's value (ShimForeignObject >>
	___unboundSelfFor:)."

	| proxy v |
	grailForeignBody @env0:isNil ifTrue: [^ self].
	proxy := self @env0:___grailBodyProxy___.
	v := proxy ___unboundSelfFor: aClass.
	^ v == proxy ifTrue: [self] ifFalse: [v]

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __abs__ [
	^ self @env0:___grailBodyProxy___ __abs__

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __add__: other [
	^ self @env0:___grailBodyProxy___ __add__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __and__: other [
	^ self @env0:___grailBodyProxy___ __and__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __bool__ [
	^ self @env0:___grailBodyProxy___ __bool__

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __contains__: value [
	^ self @env0:___grailBodyProxy___ __contains__: value

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __delitem__: key [
	^ self @env0:___grailBodyProxy___ __delitem__: key

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __divmod__: other [
	^ self @env0:___grailBodyProxy___ __divmod__: other

]

{ #category : 'Grail-Context Manager' }
ShimForeignSubclass >> __enter__ [
	"The C base's, for ``super().__enter__()'' and a plain call."

	^ (self ___foreignBaseDunder___: #'__enter__')
		@env0:ifNil: [super __enter__]
		ifNotNil: [:method | method ___pyCallValue___: #() kw: nil]

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __eq__: other [
	^ self @env0:___grailBodyProxy___ __eq__: other

]

{ #category : 'Grail-Context Manager' }
ShimForeignSubclass >> __exit__: excType _: excValue _: excTb [
	"The C base's: see __enter__."

	^ (self ___foreignBaseDunder___: #'__exit__')
		@env0:ifNil: [super __exit__: excType _: excValue _: excTb]
		ifNotNil: [:method |
			method ___pyCallValue___: { excType. excValue. excTb } kw: nil]

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __float__ [
	^ self @env0:___grailBodyProxy___ __float__

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __floordiv__: other [
	^ self @env0:___grailBodyProxy___ __floordiv__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __format__: aSpec [
	^ self @env0:___grailBodyProxy___ __format__: aSpec

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __ge__: other [
	^ self @env0:___grailBodyProxy___ __ge__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __getitem__: key [
	^ self @env0:___grailBodyProxy___ __getitem__: key

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __gt__: other [
	^ self @env0:___grailBodyProxy___ __gt__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __hash__ [
	^ self @env0:___grailBodyProxy___ __hash__

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __iadd__: other [
	^ self @env0:___grailBodyProxy___ __iadd__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __iand__: other [
	^ self @env0:___grailBodyProxy___ __iand__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __ifloordiv__: other [
	^ self @env0:___grailBodyProxy___ __ifloordiv__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __ilshift__: other [
	^ self @env0:___grailBodyProxy___ __ilshift__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __imatmul__: other [
	^ self @env0:___grailBodyProxy___ __imatmul__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __imod__: other [
	^ self @env0:___grailBodyProxy___ __imod__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __imul__: other [
	^ self @env0:___grailBodyProxy___ __imul__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __index__ [
	^ self @env0:___grailBodyProxy___ __index__

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __init__ [
	<grailNotAnAttribute>
	"See ___init__:kw:."

	^ (self @env0:___grailForeignInit___: #() kw: nil) @env0:ifNil: [super __init__]

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __int__ [
	^ self @env0:___grailBodyProxy___ __int__

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __invert__ [
	^ self @env0:___grailBodyProxy___ __invert__

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __ior__: other [
	^ self @env0:___grailBodyProxy___ __ior__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __ipow__: other [
	^ self @env0:___grailBodyProxy___ __ipow__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __irshift__: other [
	^ self @env0:___grailBodyProxy___ __irshift__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __isub__: other [
	^ self @env0:___grailBodyProxy___ __isub__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __iter__ [
	^ self @env0:___grailBodyProxy___ __iter__

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __itruediv__: other [
	^ self @env0:___grailBodyProxy___ __itruediv__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __ixor__: other [
	^ self @env0:___grailBodyProxy___ __ixor__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __le__: other [
	^ self @env0:___grailBodyProxy___ __le__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __len__ [
	^ self @env0:___grailBodyProxy___ __len__

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __lshift__: other [
	^ self @env0:___grailBodyProxy___ __lshift__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __lt__: other [
	^ self @env0:___grailBodyProxy___ __lt__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __matmul__: other [
	^ self @env0:___grailBodyProxy___ __matmul__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __mod__: other [
	^ self @env0:___grailBodyProxy___ __mod__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __mul__: other [
	^ self @env0:___grailBodyProxy___ __mul__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __ne__: other [
	^ self @env0:___grailBodyProxy___ __ne__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __neg__ [
	^ self @env0:___grailBodyProxy___ __neg__

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __next__ [
	^ self @env0:___grailBodyProxy___ __next__

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __or__: other [
	^ self @env0:___grailBodyProxy___ __or__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __pos__ [
	^ self @env0:___grailBodyProxy___ __pos__

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __pow__: other [
	^ self @env0:___grailBodyProxy___ __pow__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __pow__: other _: modulus [
	^ self @env0:___grailBodyProxy___ __pow__: other _: modulus

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __radd__: other [
	^ self @env0:___grailBodyProxy___ __radd__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __rand__: other [
	^ self @env0:___grailBodyProxy___ __rand__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __rdivmod__: other [
	^ self @env0:___grailBodyProxy___ __rdivmod__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __repr__ [
	^ self @env0:___grailBodyProxy___ __repr__

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __rfloordiv__: other [
	^ self @env0:___grailBodyProxy___ __rfloordiv__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __rlshift__: other [
	^ self @env0:___grailBodyProxy___ __rlshift__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __rmatmul__: other [
	^ self @env0:___grailBodyProxy___ __rmatmul__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __rmod__: other [
	^ self @env0:___grailBodyProxy___ __rmod__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __rmul__: other [
	^ self @env0:___grailBodyProxy___ __rmul__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __ror__: other [
	^ self @env0:___grailBodyProxy___ __ror__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __rpow__: other [
	^ self @env0:___grailBodyProxy___ __rpow__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __rrshift__: other [
	^ self @env0:___grailBodyProxy___ __rrshift__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __rshift__: other [
	^ self @env0:___grailBodyProxy___ __rshift__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __rsub__: other [
	^ self @env0:___grailBodyProxy___ __rsub__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __rtruediv__: other [
	^ self @env0:___grailBodyProxy___ __rtruediv__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __rxor__: other [
	^ self @env0:___grailBodyProxy___ __rxor__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __setitem__: key _: value [
	^ self @env0:___grailBodyProxy___ __setitem__: key _: value

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __str__ [
	^ self @env0:___grailBodyProxy___ __str__

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __sub__: other [
	^ self @env0:___grailBodyProxy___ __sub__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __truediv__: other [
	^ self @env0:___grailBodyProxy___ __truediv__: other

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> __xor__: other [
	^ self @env0:___grailBodyProxy___ __xor__: other

]

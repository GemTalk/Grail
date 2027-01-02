Extension { #name : 'ShimForeignObject' }

{ #category : 'Grail-Python Protocol' }
ShimForeignObject class >> ___grailIsTableDunder___: aSym [
	"Is aSym a special method that a C type keeps in its method table, having
	no slot for it, so that a proxy compiles no method of that name?"

	^ #( #'__round__' #'__trunc__' #'__floor__' #'__ceil__' #'__complex__' #'__bytes__'
		#'__length_hint__' #'__sizeof__' #'__enter__' #'__exit__') @env0:includesIdentical: aSym

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___arrayDispatchParts [
	"{ dispatcher. implementation } when the receiver is one of numpy's
	public functions, else nil.  Asked of C once per proxy (proxies are
	canonical per pointer); false records a no."

	arrayDispatch == nil ifTrue: [
		arrayDispatch := false.
		(typeName @env0:= 'numpy._ArrayFunctionDispatcher') ifTrue: [
			((CPythonShim @env0:current) @env0:arrayDispatcherParts: cPtr)
				@env0:ifNotNil: [:parts | arrayDispatch := parts]]].
	^ arrayDispatch == false ifTrue: [nil] ifFalse: [arrayDispatch]

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___callArrayDispatch: parts args: args kwargs: kwargs [
	"A numpy public function, called the way its C type
	(arrayfunction_override.c, dispatcher_vectorcall) calls it, but from
	Grail: the dispatcher picks out the relevant arguments, and when none of
	them overrides __array_function__ -- none has one, or the one it has is
	ndarray's -- the implementation is called with the original arguments.
	Answers { result }, or nil to leave the call to C.

	Doing it in C cost two user-action re-entries (the dispatcher, then the
	implementation), so a numpy function written in Python that calls another
	-- np.linspace, which calls np.ndim -- needed three, and GemStone allowed
	two before 4.0.0.a8 (INT_MAX_USER_ACTION, error 2138; a8 allows 64).
	Here neither costs one.  A
	dispatcher also may be a generator, which C cannot iterate in a callback.

	Any override goes to C, which hands the call to that __array_function__.
	So does an error from the dispatcher: it runs again there and raises with
	the public function's name, as numpy words it.  The dispatcher is only
	argument plumbing, so running it twice changes nothing."

	| relevant shim |
	relevant := [((parts @env0:at: 1) value: args value: kwargs) @env0:___pyStarToArray___]
		@env0:on: Error @env0:, BaseException do: [:ex | ex @env0:return: nil].
	relevant == nil ifTrue: [^ nil].
	shim := CPythonShim @env0:current.
	relevant @env0:do: [:a | | p |
		p := a @env0:___foreignProxy___.
		p @env0:notNil
			ifTrue: [(shim @env0:arrayFunctionKind: p @env0:cPtr) == 2 ifTrue: [^ nil]]
			ifFalse: [
				(((builtins @env1:instance) @env1:hasattr: ((builtins @env1:instance) @env1:type: a)
					_: '__array_function__') @env1:___isTruthy___) ifTrue: [^ nil]]].
	^ Array @env0:with: ((parts @env0:at: 2) value: args value: kwargs)

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___defaultReduction___: aProtocol [
	"CPython's object.__reduce_ex__(aProtocol) for this C instance, as
	pickle.py computes it (_grail_c_reduce_ex)."

	| pickle |
	pickle := (Python @env0:at: #builtins) @env1:instance @env1:___import__: { 'pickle' } kw: nil.
	^ (pickle @env1:___pyAttrLoad___: #'_grail_c_reduce_ex')
		@env1:___pyCallValue___: { self. aProtocol } kw: nil

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___defaultRepr___ [
	"object.__repr__ of a C instance whose type has no tp_repr:
	``<_grail_demo.Plain object at 0x...>''.  A type prints itself as the
	proxy does."

	self ___isForeignType___ ifTrue: [^ self @env0:printString].
	^ ('<' @env0:, self ___pyTypeNameForError___ @env0:asString @env0:, ' object at 0x'
		@env0:, (self ___pyId___ @env0:printStringRadix: 16) @env0:asLowercase
		@env0:, '>') @env0:asUnicodeString

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___foreignIsSequence___ [
	"Whether this wheel object passes CPython's PySequence_Check: its type has
	sq_item and is not a dict subclass.  nil when C cannot say.

	Grail cannot answer it from the proxy, which compiles every operator
	dunder, __getitem__ included, whether the type's subscript is a
	sequence's or a mapping's or absent.  reversed() asks it (#2313)."

	^ (CPythonShim @env0:current) @env0:foreignSequenceCheck: cPtr

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___foreignIterates___ [
	"Does my C type iterate?  A proxy understands __iter__ whatever it is."

	^ (self ___foreignTypeAttr___: #'__iter__') ~~ nil
		or: [(self ___foreignTypeAttr___: #'__getitem__') ~~ nil]

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___foreignNumberValue___ [
	"The float or complex I am, for an instance of a C subtype of one
	(numpy.float64, numpy.complex128), or nil.  CPython's C code reads the
	value of such an instance as it reads a float's: json writes np.float64(1.5)
	as 1.5 (#2684)."

	| mro |
	(self ___grailForeignTypeCheck___: self subclass: true) @env0:notNil ifTrue: [^ nil].
	mro := (self ___pyAttrLoad___: #'__class__') ___pyAttrLoad___: #'__mro__'.
	(mro @env0:includesIdentical: float) ifTrue: [^ self __float__].
	(mro @env0:includesIdentical: complex) ifTrue: [
		^ complex
			__new__: (self ___pyAttrLoad___: #real) __float__
			_: (self ___pyAttrLoad___: #imag) __float__].
	^ nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> ___foreignOp: aDunder with: a with: b [
	"Python's operators on a wheel's own object are its C slots
	(CPythonShim>>foreignOp:name:with:with:).  These dunders are what Grail's
	operator protocol sends -- ``a + b'' is ``a ___binOpAdd___: b'', which tries
	__add__: and then the other operand's __radd__: -- so a slot answering
	NotImplemented (numpy's do, for an operand they do not know) lets the
	other operand try, as in CPython."

	^ (CPythonShim @env0:current) @env0:foreignOp: cPtr name: aDunder with: a with: b

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___foreignTypeAttr___: aSym [
	"The attribute aSym of this object's TYPE, unbound, or nil when the type
	has none: the lookup half of CPython's _PyObject_LookupSpecial, which is
	how reversed() finds __reversed__.  The caller calls it with the object.

	reversed_iterator class >> ___reversing___: asks this for __reversed__.
	A proxy compiles no __reversed__, so the selector test there never saw
	the one in a wheel class's method table -- rpds-py's List has a PyO3
	__reversed__ -- and built a reversed object over a sequence protocol the
	class does not have (#2300).

	The TYPE, not the object, because a C type crosses as a proxy too: its own
	__reversed__ is a method of its instances, not a protocol of the type.  A
	type's type is a Grail class (``type'') or, for a metatype such as numpy's
	_DTypeMeta, another proxy; only a proxy is asked of C."

	| type |
	type := [self ___pyAttrLoad___: #'__class__']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	(type @env0:isKindOf: ShimForeignObject) ifFalse: [^ nil].
	^ [(CPythonShim @env0:current) @env0:foreignGetAttr: type @env0:cPtr name: aSym @env0:asString]
		@env0:on: AttributeError do: [:ex | ex @env0:return: nil]

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___grailForeignTypeCheck___: aCandidate subclass: aBoolean [
	"isinstance(aCandidate, self) -- or issubclass(aCandidate, self) when
	aBoolean -- for a proxied C-extension TYPE, answered in C by
	PyObject_TypeCheck / PyType_IsSubtype.  A Grail object is never an instance
	(or subclass) of a PyO3 class, so only another proxy is passed through;
	everything else is asked as 0.  nil when the receiver is not a type."

	| ptr |
	ptr := aCandidate @env0:___foreignProxy___
		@env0:ifNil: [0] ifNotNil: [:p | p @env0:cPtr].
	"An instance of a Python subclass of a C type is its body, typed by the
	class's subtype mirror, whose tp_base chain reaches the C type."
	((ptr @env0:= 0) and: [aCandidate @env0:isKindOf: ShimForeignSubclass]) ifTrue: [
		aCandidate @env0:___grailForeignBody___ @env0:ifNotNil: [:body |
			ptr := body @env0:memoryAddress]].
	"A Grail class built on a foreign type (ShimForeignSubclass) is a subclass
	of every type its foreign base is."
	(aBoolean == true and: [(ptr @env0:= 0) and: [aCandidate @env0:isBehavior]]) ifTrue: [
		(ShimForeignSubclass @env0:___foreignBaseOf: aCandidate) @env0:ifNotNil: [:b |
			ptr := b @env0:cPtr]].
	^ [(CPythonShim @env0:current) @env0:foreignTypeCheck: ptr type: cPtr subclass: aBoolean]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil]

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___grailProvidesInstanceSlot___: aName [
	"Whether instances of this C type have a ``__dict__'' or a weak reference
	list, which a Python subclass then inherits rather than adds: numpy.ndarray
	has the second and not the first."

	| offset |
	offset := aName @env0:= '__dict__' ifTrue: [#'__dictoffset__'] ifFalse: [#'__weakrefoffset__'].
	self __mro__ @env0:do: [:c |
		((c @env0:isKindOf: ShimForeignObject)
			ifTrue: [((c ___pyAttrLoad___: offset) @env0:= 0) not]
			ifFalse: [c ___grailProvidesInstanceSlot___: aName]) ifTrue: [^ true]].
	^ false

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___hasIndexDunder___ [
	"Whether the C type has nb_index.  A proxy understands every operator
	selector, so Object's selector test answered true for every C object, and
	bytes(ffi.buffer(p, n)) took cffi's buffer for a count."

	^ [(CPythonShim @env0:current) @env0:foreignGetAttr: cPtr name: '__index__'.
		true]
		@env0:on: AbstractException do: [:ex | ex @env0:return: false]

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___isForeignType___ [
	"Is the C object a type?"

	^ (self ___grailForeignTypeCheck___: self subclass: true) @env0:notNil

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___pyAttrDelete___: aName [
	"``del proxy.attr'', in C, where ___pyAttrStore___:put: stores it.  A static
	type refuses, as it refuses a store."

	((CPythonShim @env0:current) @env0:foreignDeleteAttr: cPtr name: aName @env0:asString) == true
		ifTrue: [^ self].
	^ super ___pyAttrDelete___: aName

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___pyAttrLoad___: aSym [
	"Python ``proxy.attr`` load.  Asked of C FIRST (CPythonShim>>
	foreignGetAttr:name:), which knows the object: its type's dict, its own
	tp_getattro, its method table and its getset table.  That is how a
	validator's ``validate_python'' is found at all -- this used to answer only
	the names below and raise for everything else.

	Only when C has nothing do the captured-name answers apply: ``__name__''
	as the unqualified tail of the C tp_name (CPython's type.__name__ drops
	the module prefix) and ``__module__'' as the rest, which is what numpy's
	init reads off its DType types."

	| found value |
	found := true.
	value := [(CPythonShim @env0:current) @env0:foreignGetAttr: cPtr name: aSym @env0:asString]
		@env0:on: AttributeError do: [:ex | found := false. ex @env0:return: nil].
	found ifTrue: [^ value].
	(aSym == #'__name__' or: [aSym == #'__qualname__'])
		ifTrue: [^ self @env0:unqualifiedName].
	aSym == #'__module__' ifTrue: [^ self @env0:moduleName].
	"The C sq_concat, which has no dunder for C to answer: operator.concat
	reads it by this name (___sq_concat___:)."
	aSym == #'___sq_concat___'
		ifTrue: [^ BoundMethod receiver: self selector: #'___sq_concat___'].
	"type's methods of a C TYPE, which C leaves to the proxy rather than
	answer object's bound to object."
	((aSym == #mro or: [aSym == #'__subclasses__'])
		and: [(self ___grailForeignTypeCheck___: self subclass: true) @env0:notNil])
			ifTrue: [^ super ___pyAttrLoad___: aSym].
	"The rest of object's methods, which an instance of any C type inherits:
	__reduce_ex__ (copy and pickle ask for it), __dir__, __init__ and so on
	(#4128).  Bound to the instance, or to its type for the three that are
	the type's.  A type's own read is left to C."
	((aSym @env0:at: 1) @env0:== $_ and: [
		(#(#'__delattr__' #'__dir__' #'__eq__' #'__format__' #'__ge__'
			#'__getattribute__' #'__getstate__' #'__gt__' #'__hash__' #'__init__'
			#'__init_subclass__' #'__le__' #'__lt__' #'__ne__' #'__new__'
			#'__reduce__' #'__reduce_ex__' #'__repr__' #'__setattr__'
			#'__sizeof__' #'__str__' #'__subclasshook__') @env0:includesIdentical: aSym)
				and: [(self ___grailForeignTypeCheck___: self subclass: true) @env0:isNil]])
		ifTrue: [
			^ (#(#'__init_subclass__' #'__new__' #'__subclasshook__') @env0:includesIdentical: aSym)
				ifTrue: [self ___pyMetaclass___ ___pyAttrLoad___: aSym]
				ifFalse: [super ___pyAttrLoad___: aSym]].
	"``__hash__'' that C does not answer is object's: a PyO3 class inherits
	tp_hash, which no dict carries, and CPython's dataclasses reads
	``default.__class__.__hash__'' for every field (pydantic's defaults are
	pydantic_core objects).  Approximate in one direction: a foreign type that
	set tp_hash to PyObject_HashNotImplemented would read as hashable here."
	aSym == #'__hash__' ifTrue: [^ object ___pyAttrLoad___: #'__hash__'].
	"@env0:, -- this method compiles in env 1, where a String has no #, and
	the miss raised MessageNotUnderstood instead of the AttributeError.
	Inside a C extension's init that turned an ordinary hasattr-style probe
	(PyO3 asking a module for __all__) into an unwind across the user action."
	^ AttributeError ___signal___: (((((self ___grailForeignTypeCheck___: self subclass: true) @env0:isNil
		ifTrue: [''''] ifFalse: ['type object ''']) @env0:, typeName @env0:asString)
			@env0:, ((self ___grailForeignTypeCheck___: self subclass: true) @env0:isNil
				ifTrue: [''' object'] ifFalse: [''''])) @env0:, ' has no attribute ''')
			@env0:, aSym @env0:asString @env0:, ''''

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___pyAttrStore___: aName put: aValue [
	"Python ``proxy.attr = value'' (and setattr): stored in C, where
	___pyAttrLoad___: reads it back (CPythonShim>>foreignSetAttr:name:value:).
	numpy runs functools.wraps over each _ArrayFunctionDispatcher it makes,
	setting __name__, __doc__, __wrapped__ and the rest, and those live in the
	object's own instance dict.

	A store C refuses raises, as in CPython (a read-only member says
	``readonly attribute'').  So does one C has nowhere to put, with no
	descriptor of that name and no instance dict (#4133)."

	((CPythonShim @env0:current) @env0:foreignSetAttr: cPtr
		name: aName @env0:asString value: aValue) == true ifTrue: [^ aValue].
	^ super ___pyAttrStore___: aName put: aValue

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___pyCallValue___: positional kw: kwargs [
	"A call through a module global that a def's name was rebound to --
	CallAst's probe-then-branch path -- is the call above.  It fell to
	object's ``'ShimForeignObject' object is not callable'': numpy's
	``allclose'' calls ``isclose'', a def in the same module that
	@array_function_dispatch rebinds to a dispatcher."

	^ self value: positional value: kwargs

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___pyMetaclass___ [
	"type(proxy) -- the object's C type (Py_TYPE), as a proxy, not the Smalltalk
	class ShimForeignObject.  Proxies are canonical per pointer, so
	``type(PydanticUndefined) is PydanticUndefinedType'' holds, as in CPython.
	Falls back to the Smalltalk answer if C cannot say."

	^ [self ___pyAttrLoad___: #'__class__']
		@env0:on: AbstractException do: [:ex | ex @env0:return: super ___pyMetaclass___]

]

{ #category : 'Grail-Error Messages' }
ShimForeignObject >> ___pyTypeNameForError___ [
	"The name ``'X' object is ...'' errors print: CPython's
	Py_TYPE(o)->tp_name.  That is the C type's for a wheel's object --
	``'rpds.HashTrieMap' object is not reversible'' -- and its metatype's for
	a wheel's class, ``type'' or one such as numpy's _DTypeMeta.  Object's
	answer named the Smalltalk class, ``'ShimForeignObject' object ...''
	(#2313).  A type's proxy carries its own tp_name, so the name is the
	type(self) proxy's; a Grail class there, ``type'', names itself."

	| type |
	type := self ___pyMetaclass___.
	(type @env0:isKindOf: ShimForeignObject) ifTrue: [^ type @env0:typeName].
	((type @env0:isKindOf: Behavior) and: [type @env0:~~ ShimForeignObject])
		ifTrue: [^ type ___pyTpName___].
	^ super ___pyTypeNameForError___

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___respondsTo___: aSymbol [
	"The descriptor messages every proxy understands stand for slots that few C
	types fill, and a type without tp_descr_get is no descriptor.  Grail asks
	this of each value a class holds."

	(aSymbol == #'__get__:_:')
		ifTrue: [^ compareHash @env0:notNil and: [(compareHash @env0:bitAnd: 16) @env0:~= 0]].
	(aSymbol == #'__set__:_:' or: [aSymbol == #'__delete__:'])
		ifTrue: [^ compareHash @env0:notNil and: [(compareHash @env0:bitAnd: 32) @env0:~= 0]].
	^ super ___respondsTo___: aSymbol

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___sq_concat___: other [
	"The object's own C sq_concat applied to other, or None when its type has
	none.  operator.concat asks for it first, as CPython's PySequence_Concat
	does: numpy's raises TypeError (an array's + is elementwise, not
	concatenation), and other types fall back to +."

	| r |
	r := self ___foreignOp: '___sq_concat___' with: other with: nil.
	^ r == nil ifTrue: [None] ifFalse: [r]

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignObject >> ___standInForSoleBase___ [
	"Nothing for a C type, which ___subclass___:... builds on itself."

	(self ___grailForeignTypeCheck___: self subclass: true) @env0:isNil ifFalse: [^ nil].
	^ super ___standInForSoleBase___

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignObject >> ___subclass___: aSymbol instVarNames: ivarNames classInstVarNames: classIvarNames [
	"``class C(foreignType): ...'' -- C is built on ShimForeignSubclass and
	records its foreign base.  An object that is not a TYPE keeps object's
	answer, CPython's TypeError for a non-class base."

	| newCls |
	(self ___grailForeignTypeCheck___: self subclass: true) @env0:isNil ifTrue: [
		^ super ___subclass___: aSymbol instVarNames: ivarNames classInstVarNames: classIvarNames].
	newCls := ShimForeignSubclass @env1:___subclass___: aSymbol
		instVarNames: ivarNames classInstVarNames: classIvarNames.
	(ShimForeignSubclass @env0:___foreignBases) @env0:at: newCls put: self.
	^ newCls

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___typeAttrBound___: aValue [
	"What ___typeDunder___: answered, which C has bound already."

	^ aValue

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___typeDunder___: baseSym [
	"The special method baseSym of this object's C type, bound to it, or nil
	when the type has none.

	``with'', round(), math.trunc(), bytes() and the others ask this after
	they found no compiled method.  A proxy compiles the operators and the
	container protocol, whose slots it sends to C, and nothing for a name that
	lives in a method table, so np.nditer was no context manager and
	np.float64 had no __round__ (#4045, #2684).

	Looked up on the TYPE, as CPython's _PyObject_LookupSpecial does, and read
	off the object, where C binds it -- to the value, for a method numpy.float64
	has from float.  A C type is not an instance of itself: only its metatype's
	method would do for it, so a type has none here."

	| found |
	(ShimForeignObject ___grailIsTableDunder___: baseSym)
		ifFalse: [^ super ___typeDunder___: baseSym].
	(self ___grailForeignTypeCheck___: self subclass: true) @env0:notNil ifTrue: [^ nil].
	found := self ___foreignTypeAttr___: baseSym.
	(found == nil or: [found == None]) ifTrue: [^ nil].
	^ [self ___pyAttrLoad___: baseSym]
		@env0:on: AttributeError do: [:ex | ex @env0:return: nil]

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> ___typeDunderMayHold___: baseSym [
	"bytes() and math ask this before ___typeDunder___:, to spare a Python
	instance the walk.  Only C knows what its type holds."

	^ true

]

{ #category : 'Grail-Calling' }
ShimForeignObject >> ___unboundSelfFor: aClass [
	"The receiver as ``self'' for ``aClass.method(self, ...)'' (UnboundMethod>>
	value:value:).  An instance of a wheel's str subtype is a str, and str's
	methods read its characters, so a str method runs on its text.  Most are
	a ShimForeignStr, which has the characters; this is for one that is a proxy
	alone (CPythonShim>>foreignProxyForPointer:typeName:ops:value:).  Anything
	else is itself."

	| v |
	aClass @env0:isBehavior ifFalse: [^ self].
	"An instance of a float or complex subtype, for ``float.__repr__(x)''."
	((aClass @env0:isSubclassOf: Float) or: [aClass @env0:isSubclassOf: complex]) ifTrue: [
		v := self ___foreignNumberValue___.
		^ (v @env0:isKindOf: aClass) ifTrue: [v] ifFalse: [self]].
	(aClass @env0:isSubclassOf: CharacterCollection) ifFalse: [^ self].
	v := [(CPythonShim @env0:current) @env0:foreignStrValue: cPtr]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	^ v == nil ifTrue: [self] ifFalse: [v]

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __abs__ [
	^ self ___foreignOp: '__abs__' with: nil with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __add__: other [
	^ self ___foreignOp: '__add__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __and__: other [
	^ self ___foreignOp: '__and__' with: other with: nil

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> __bases__ [
	"``T.__bases__'' of a C type, for a sender that has a class and need not ask
	whose: functools walks the bases of every class it dispatches on, and a
	Python class built on a C type names the type there."

	^ self ___pyAttrLoad___: #'__bases__'

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __bool__ [
	"nb_bool, else the length, else true -- CPython's truth test.  An ndarray of more than one element raises, as it does in CPython."

	^ self ___foreignOp: '__bool__' with: nil with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __contains__: value [
	^ self ___foreignOp: '__contains__' with: value with: nil

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> __delete__: anInstance [
	^ self ___foreignOp: '__delete__' with: anInstance with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __delitem__: key [
	^ self ___foreignOp: '__delitem__' with: key with: nil

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> __dir__ [
	"dir() of a wheel's object, as CPython's type.__dir__ and object.__dir__
	build it: the names C finds -- a type's own and its C bases', or an
	instance's dict keys and its type's (CPythonShim>>foreignDirNames:) --
	then object's.  Grail's object.__dir__ listed the proxy's own Smalltalk
	methods instead, so dir() and inspect.getmembers missed every C method."

	| names cNames |
	names := Set @env0:new.
	cNames := [(CPythonShim @env0:current) @env0:foreignDirNames: cPtr]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	cNames @env0:notNil ifTrue: [
		cNames @env0:do: [:n | names @env0:add: n @env0:asString]].
	object __dir__ @env0:do: [:n | names @env0:add: n @env0:asString].
	"And those of a built-in in the C type's MRO: numpy.str_ is a str."
	([(self ___isForeignType___ ifTrue: [self] ifFalse: [self ___pyMetaclass___]) __mro__]
		@env0:on: AbstractException do: [:ex | ex @env0:return: #()]) @env0:do: [:c |
			((c @env0:isKindOf: Behavior) and: [c ~~ object]) ifTrue: [
				c __dir__ @env0:do: [:n | names @env0:add: n @env0:asString]]].
	^ OrderedCollection @env0:withAll: names

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __divmod__: other [
	^ self ___foreignOp: '__divmod__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __eq__: other [
	"No tp_richcompare: NotImplemented without asking C, so Grail's protocol
	falls back as CPython's does (identity for == and !=)."
	(compareHash @env0:notNil and: [(compareHash @env0:bitAnd: 1) @env0:= 0])
		ifTrue: [^ Python @env0:at: #NotImplemented].
	^ self ___foreignOp: '__eq__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __float__ [
	^ self ___foreignOp: '__float__' with: nil with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __floordiv__: other [
	^ self ___foreignOp: '__floordiv__' with: other with: nil

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> __format__: aSpec [
	"format(x, spec) of a wheel's object: its type's own __format__, found in
	C (numpy's scalars define one, which formats np.float64 as a float).
	format() sends this message, and object's answered for every C object:
	an f-string of np.float64(1.5) with a spec raised ``unsupported format
	string passed to ShimForeignObject.__format__''.  A type with none keeps
	object's.  A wheel's TYPE is formatted by object's too: the __format__ C
	finds on it is the one for its instances."

	| found fn |
	self ___isForeignType___ ifTrue: [^ super __format__: aSpec].
	found := true.
	fn := [(CPythonShim @env0:current) @env0:foreignGetAttr: cPtr name: '__format__']
		@env0:on: AttributeError do: [:ex | found := false. ex @env0:return: nil].
	found ifFalse: [^ super __format__: aSpec].
	^ fn value: (Array @env0:with: aSpec) value: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __ge__: other [
	"No tp_richcompare: NotImplemented without asking C, so Grail's protocol
	falls back as CPython's does (identity for == and !=)."
	(compareHash @env0:notNil and: [(compareHash @env0:bitAnd: 1) @env0:= 0])
		ifTrue: [^ Python @env0:at: #NotImplemented].
	^ self ___foreignOp: '__ge__' with: other with: nil

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> __get__: anInstance _: aClass [
	"tp_descr_get: what a class attribute that is a C descriptor answers, read
	through an instance, or off the class for None."

	^ self ___foreignOp: '__get__' with: anInstance with: aClass

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __getitem__: key [
	^ self ___foreignOp: '__getitem__' with: key with: nil

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> __getstate__ [
	"object.__getstate__ of a C instance: its instance dict, which C holds, or
	None."

	self ___isForeignType___ ifTrue: [^ super __getstate__].
	^ [(CPythonShim @env0:current) @env0:foreignGetAttr: cPtr name: '__dict__']
		@env0:on: AttributeError do: [:ex | ex @env0:return: None]

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __gt__: other [
	"No tp_richcompare: NotImplemented without asking C, so Grail's protocol
	falls back as CPython's does (identity for == and !=)."
	(compareHash @env0:notNil and: [(compareHash @env0:bitAnd: 1) @env0:= 0])
		ifTrue: [^ Python @env0:at: #NotImplemented].
	^ self ___foreignOp: '__gt__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __hash__ [
	"tp_hash; a type that compares without hashing (ndarray) is unhashable, and one that defines neither keeps object's identity hash."

	| bits h |
	bits := compareHash.
	"No tp_hash and not unhashable: object's identity hash, without asking C."
	(bits @env0:notNil and: [(bits @env0:bitAnd: 6) @env0:= 0]) ifTrue: [^ super __hash__].
	h := self ___foreignOp: '__hash__' with: nil with: nil.
	^ h @env0:isNil ifTrue: [super __hash__] ifFalse: [h]

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __iadd__: other [
	^ self ___foreignOp: '__iadd__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __iand__: other [
	^ self ___foreignOp: '__iand__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __ifloordiv__: other [
	^ self ___foreignOp: '__ifloordiv__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __ilshift__: other [
	^ self ___foreignOp: '__ilshift__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __imatmul__: other [
	^ self ___foreignOp: '__imatmul__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __imod__: other [
	^ self ___foreignOp: '__imod__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __imul__: other [
	^ self ___foreignOp: '__imul__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __index__ [
	^ self ___foreignOp: '__index__' with: nil with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __int__ [
	^ self ___foreignOp: '__int__' with: nil with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __invert__ [
	^ self ___foreignOp: '__invert__' with: nil with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __ior__: other [
	^ self ___foreignOp: '__ior__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __ipow__: other [
	^ self ___foreignOp: '__ipow__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __irshift__: other [
	^ self ___foreignOp: '__irshift__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __isub__: other [
	^ self ___foreignOp: '__isub__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __iter__ [
	^ self ___foreignOp: '__iter__' with: nil with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __itruediv__: other [
	^ self ___foreignOp: '__itruediv__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __ixor__: other [
	^ self ___foreignOp: '__ixor__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __le__: other [
	"No tp_richcompare: NotImplemented without asking C, so Grail's protocol
	falls back as CPython's does (identity for == and !=)."
	(compareHash @env0:notNil and: [(compareHash @env0:bitAnd: 1) @env0:= 0])
		ifTrue: [^ Python @env0:at: #NotImplemented].
	^ self ___foreignOp: '__le__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __len__ [
	^ self ___foreignOp: '__len__' with: nil with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __lshift__: other [
	^ self ___foreignOp: '__lshift__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __lt__: other [
	"No tp_richcompare: NotImplemented without asking C, so Grail's protocol
	falls back as CPython's does (identity for == and !=)."
	(compareHash @env0:notNil and: [(compareHash @env0:bitAnd: 1) @env0:= 0])
		ifTrue: [^ Python @env0:at: #NotImplemented].
	^ self ___foreignOp: '__lt__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __matmul__: other [
	^ self ___foreignOp: '__matmul__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __mod__: other [
	^ self ___foreignOp: '__mod__' with: other with: nil

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> __module__ [
	"``T.__module__'' of a C type -- see __name__."

	^ self ___pyAttrLoad___: #'__module__'

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> __mro__ [
	"``T.__mro__'' of a C type -- see __bases__."

	^ self ___pyAttrLoad___: #'__mro__'

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __mul__: other [
	^ self ___foreignOp: '__mul__' with: other with: nil

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> __name__ [
	"``T.__name__'' of a C type, for a sender that has a class and need not ask
	whose, as __bases__ is: an error message names an operand's type with
	``x __class__ __name__'', and a wheel's own str or bytes answers its C type
	for __class__."

	^ self ___pyAttrLoad___: #'__name__'

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __ne__: other [
	"No tp_richcompare: NotImplemented without asking C, so Grail's protocol
	falls back as CPython's does (identity for == and !=)."
	(compareHash @env0:notNil and: [(compareHash @env0:bitAnd: 1) @env0:= 0])
		ifTrue: [^ Python @env0:at: #NotImplemented].
	^ self ___foreignOp: '__ne__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __neg__ [
	^ self ___foreignOp: '__neg__' with: nil with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __next__ [
	^ self ___foreignOp: '__next__' with: nil with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __or__: other [
	^ self ___foreignOp: '__or__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __pos__ [
	^ self ___foreignOp: '__pos__' with: nil with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __pow__: other [
	^ self ___foreignOp: '__pow__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __pow__: other _: modulus [
	^ self ___foreignOp: '__pow__' with: other with: modulus

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> __qualname__ [
	"``T.__qualname__'' of a C type -- see __name__."

	^ self ___pyAttrLoad___: #'__qualname__'

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __radd__: other [
	^ self ___foreignOp: '__radd__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __rand__: other [
	^ self ___foreignOp: '__rand__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __rdivmod__: other [
	^ self ___foreignOp: '__rdivmod__' with: other with: nil

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> __reduce__ [
	"object.__reduce__ of a C instance, the protocol 0 form."

	self ___isForeignType___ ifTrue: [^ super __reduce__].
	^ self ___defaultReduction___: 0

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> __reduce_ex__: protocol [
	"object.__reduce_ex__ of a C instance: what its type's own __reduce__
	answers, as CPython's calls it, or else object's reduction."

	| proto fn |
	self ___isForeignType___ ifTrue: [^ super __reduce_ex__: protocol].
	proto := protocol ___asIndex___.
	fn := [(CPythonShim @env0:current) @env0:foreignGetAttr: cPtr name: '__reduce__']
		@env0:on: AttributeError do: [:ex | ex @env0:return: nil].
	fn == nil ifFalse: [^ fn value: #() value: nil].
	^ self ___defaultReduction___: proto

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> __repr__ [
	"repr() of a wheel's own object: its C tp_repr; see __str__."

	| r |
	r := (CPythonShim @env0:current) @env0:foreignStr: cPtr repr: true.
	r == nil ifTrue: [^ self ___defaultRepr___].
	^ r

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __rfloordiv__: other [
	^ self ___foreignOp: '__rfloordiv__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __rlshift__: other [
	^ self ___foreignOp: '__rlshift__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __rmatmul__: other [
	^ self ___foreignOp: '__rmatmul__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __rmod__: other [
	^ self ___foreignOp: '__rmod__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __rmul__: other [
	^ self ___foreignOp: '__rmul__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __ror__: other [
	^ self ___foreignOp: '__ror__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __rpow__: other [
	^ self ___foreignOp: '__rpow__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __rrshift__: other [
	^ self ___foreignOp: '__rrshift__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __rshift__: other [
	^ self ___foreignOp: '__rshift__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __rsub__: other [
	^ self ___foreignOp: '__rsub__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __rtruediv__: other [
	^ self ___foreignOp: '__rtruediv__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __rxor__: other [
	^ self ___foreignOp: '__rxor__' with: other with: nil

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> __set__: anInstance _: aValue [
	^ self ___foreignOp: '__set__' with: anInstance with: aValue

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __setitem__: key _: value [
	^ self ___foreignOp: '__setitem__' with: key with: value

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> __str__ [
	"str() of a wheel's own object is its C tp_str (CPythonShim>>
	foreignStr:repr:), as C's own PyObject_Str already answered it.  The proxy
	renders itself only when C has nothing -- a synthetic pointer, a type with
	no slot."

	| r |
	r := (CPythonShim @env0:current) @env0:foreignStr: cPtr repr: false.
	r == nil ifTrue: [^ self ___defaultRepr___].
	^ r

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __sub__: other [
	^ self ___foreignOp: '__sub__' with: other with: nil

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> __subclasses__ [
	"``T.__subclasses__()'' of a C type: the Python classes built directly on
	it (ShimForeignSubclass class>>___foreignBases), by name.  A C type
	deriving from it is not listed: nothing records one.  It answered
	object's subclasses, bound to object."

	| out |
	out := OrderedCollection @env0:new.
	(ShimForeignSubclass @env0:___foreignBases) @env0:keysAndValuesDo: [:cls :base |
		base == self ifTrue: [out @env0:add: cls]].
	^ list @env0:withAll: (out @env0:asSortedCollection: [:a :b | a @env0:name @env0:<= b @env0:name])

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __truediv__: other [
	^ self ___foreignOp: '__truediv__' with: other with: nil

]

{ #category : 'Grail-Python Operators' }
ShimForeignObject >> __xor__: other [
	^ self ___foreignOp: '__xor__' with: other with: nil

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> _grail_set_byte: anIndex _: aByte [
	"memoryview's write hook (MemoryView.gs, __setitem__): byte anIndex of
	this object's buffer, written in C.  A read-only buffer refuses, in
	PyObject_GetBuffer."

	(CPythonShim @env0:current) @env0:foreignBuffer: cPtr mode: 2 index: anIndex value: aByte.
	^ None

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> mro [
	"``T.mro()'' of a C type: its __mro__ as a list, as Behavior>>mro answers
	a class's.  Reached from ___pyAttrLoad___:, for a type only."

	^ list @env0:withAll: (self ___pyAttrLoad___: #'__mro__')

]

{ #category : 'Grail-Python Protocol' }
ShimForeignObject >> value: positional value: kwargs [
	"Calling a wheel's own object -- a type (SchemaValidator(schema)), a
	builtin function, a bound method answered by ___pyAttrLoad___: -- goes
	back to C: CPythonShim>>callForeign:args:kwargs:.  This used to fall
	through to object's, which raised ``'ShimForeignObject' object is not
	callable''.

	A numpy function (an _ArrayFunctionDispatcher) is the exception: Grail
	does its dispatching itself, ___callArrayDispatch:args:kwargs:."

	| args |
	args := positional ifNil: [#()].
	self ___arrayDispatchParts @env0:ifNotNil: [:parts |
		(self ___callArrayDispatch: parts args: args kwargs: kwargs)
			@env0:ifNotNil: [:boxed | ^ boxed @env0:at: 1]].
	^ (CPythonShim @env0:current) @env0:callForeign: cPtr args: args kwargs: kwargs

]

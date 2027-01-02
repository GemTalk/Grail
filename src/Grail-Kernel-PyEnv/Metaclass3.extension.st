Extension { #name : 'Metaclass3' }

{ #category : 'Grail-Python protocol' }
Metaclass3 >> ___grailClassGetitemDispatch___: index [
	"Class-side subscript.  PEP 560: if the class defines
	__class_getitem__, ``C[x]'' means ``C.__class_getitem__(x)'' with the
	CLASS bound as cls -- it is an implicit classmethod, so a subclass
	inherits the parent's and still sees its own cls.  That is what makes
	``D[int]'' answer ``D[int]'' rather than ``C[int]''.

	Three shapes have to be recognised, because Grail stores them
	differently:
	  (a) a plain ``def __class_getitem__(cls, item)'' in the class body,
	      which compiles to an env-1 INSTANCE method whose self-param is
	      cls -- invoked here through UnboundMethod with the class supplied
	      as the first positional, the same way ___allocateInstance___
	      invokes a class-body __new__;
	  (b) a @classmethod form or any other assigned value, which lands in
	      the class-attribute store;
	  (c) neither, which is the overwhelmingly common case.

	For (c) the answer stays the class itself unless the class was written
	entirely in Python (see (c) below).  CPython raises ``type 'C' is not
	subscriptable'' there, but Grail's permissive default is load-bearing
	for chains through a built-in: ``class Foo(list[V])'' has to compile to
	``class Foo(list)'', and annotations subscript classes constantly.  The
	tests that want a TypeError want it for a __class_getitem__ that exists
	and cannot be called -- wrong arity, or not callable at all -- and those
	come out of (a) and (b) naturally.

	Specific scalar metaclasses override this with a TypeError to mirror
	CPython's strictness (`int[X]` etc.)."

	| attr definer instDefiner objectMeta recordedMeta metaOwner baseOwner |
	"THE METATYPE COMES FIRST, ahead of every shape below.  CPython
	evaluates ``C[int]'' as ``type(C).__getitem__(C, int)'' whenever the
	metatype defines one, falling back to ``C.__class_getitem__(index)''
	only when it does not -- so a metaclass __getitem__ outranks the class's
	own hook, and applies to a class that has no hook at all
	(test_genericclass test_class_getitem_metaclass_first, where both are
	defined and the metaclass must win).

	Grail RECORDS a metaclass rather than building the class through one, so
	the consult happens here instead of falling out of the lookup.  ``An
	owner other than type's own'' is the test for a genuine override: every
	metaclass inherits the permissive default this method backs onto, so
	comparing against what ``type'' answers self-adjusts rather than naming
	a base class.  Run NON-virtually, because the receiver is the CLASS and
	a class is not a Smalltalk instance of its recorded metaclass."
	recordedMeta := self ___grailMetaclass___.
	(recordedMeta ~~ nil and: [recordedMeta @env0:isKindOf: Behavior]) ifTrue: [
		metaOwner := recordedMeta
			@env0:whichClassIncludesSelector: #'__getitem__:' environmentId: 1.
		baseOwner := type
			@env0:whichClassIncludesSelector: #'__getitem__:' environmentId: 1.
		(metaOwner ~~ nil and: [metaOwner ~~ baseOwner]) ifTrue: [
			^ self @env0:with: index performMethod:
				((metaOwner @env0:methodDictForEnv: 1)
					@env0:at: #'__getitem__:' otherwise: nil)]].
	"``type[int]'' is a types.GenericAlias, and type is the one class CPython
	subscripts WITHOUT a __class_getitem__: PyObject_GetItem special-cases it
	(Objects/abstract.c:185), so ``type.__class_getitem__'' does not exist
	and no subclass of type inherits it -- see (c).  Grail answered type
	itself unchanged."
	self == type ifTrue: [
		^ (Python @env0:at: #'PyGenericAlias') ___fromSubscript___: index origin: self].
	"(1) a class-body ASSIGNMENT (``__class_getitem__ = something'') becomes a
	unary accessor on the metaclass.  It shadows an inherited def, which is
	the ordinary nearest-wins rule, and it need not be callable at all --
	CPython raises TypeError when it is not, rather than silently ignoring it."
	(self @env0:class @env0:whichClassIncludesSelector: #'__class_getitem__' environmentId: 1) ~~ nil
		ifTrue: [
			attr := self @env0:perform: #'__class_getitem__' env: 1.
			"``__class_getitem__ = classmethod(f)'' assigns a DESCRIPTOR, and
			reading it off the class is supposed to BIND it -- the wrapper
			itself is not callable, in Grail or in CPython.  Unwrap to the
			function and supply the class, which is what __get__ would have
			produced.  A staticmethod unwraps the same way but takes no cls."
			(attr @env0:isKindOf: PyClassMethod) ifTrue: [
				^ (attr @env0:dynamicInstVarAt: #'__func__')
					@env1:value: { self. index } value: nil].
			(attr @env0:isKindOf: PyStaticMethod) ifTrue: [
				^ (attr @env0:dynamicInstVarAt: #'__func__')
					@env1:value: { index } value: nil].
			(((Python @env0:at: #builtins) @env0:___instance___)
				@env1:callable: attr) @env0:== true
				ifFalse: [
					^ TypeError ___signal___: ('''' @env0:, self @env0:name @env0:asString
						@env0:, ''' object is not subscriptable')].
			^ attr @env1:value: { self. index } value: nil].
	"(2) a class-body ``def'', which compiles instance-side -- under the plain
	selector for a fixed signature and the varargs one for
	``def __class_getitem__(*args, **kwargs)''.  UnboundMethod resolves
	between them, so both go through one call with the CLASS supplied first.

	(3) an explicit @classmethod, which lands metaclass-side under the
	one-argument selector.  EVERY class answers that one, because object
	defines the permissive default there -- so the definer has to be checked,
	and only a definer other than object's metaclass is a real override.

	The NEARER of the two wins, as any attribute lookup does.  Asking (2)
	first was wrong whenever a @classmethod overrides an inherited def: the
	classmethod also compiles an instance-side FORWARDER, ``^ self class
	__class_getitem__: x'', so an instance can call it -- and (2) found that
	forwarder and ran it with the CLASS as receiver, sending the hook to the
	metaclass: an uncatchable MessageNotUnderstood.  sqlalchemy's
	``cython.const'' -- ``class const(Generic[_T])'' with a @classmethod hook,
	subscripted at import -- is that shape."
	instDefiner := self @env0:whichClassIncludesSelector: #'__class_getitem__:' environmentId: 1.
	instDefiner == nil ifTrue: [
		instDefiner := self @env0:whichClassIncludesSelector: #'___class_getitem__:kw:' environmentId: 1].
	definer := self @env0:class @env0:whichClassIncludesSelector: #'__class_getitem__:' environmentId: 1.
	objectMeta := (Python @env0:at: #object) @env0:class.
	(definer ~~ nil and: [definer ~~ objectMeta
		and: [instDefiner == nil
			or: [definer @env0:thisClass == instDefiner
			or: [definer @env0:thisClass @env0:inheritsFrom: instDefiner]]]])
		ifTrue: [^ self @env0:perform: #'__class_getitem__:' env: 1 withArguments: { index }].
	instDefiner ~~ nil
		ifTrue: [
			^ (UnboundMethod definingClass: self selector: #'__class_getitem__')
				@env1:value: { self. index } value: nil].
	"(4) a runtime ``Cls.__class_getitem__ = fn'' lands in the attribute store."
	attr := self ___classChainAttrLookup___: #'__class_getitem__'.
	attr == nil ifTrue: [
		attr := self ___classAttrOverlayLookup___: self name: #'__class_getitem__'].
	"The chain lookup resolves a descriptor for a Behavior receiver; the
	overlay lookup answers the stored object raw, so resolve that one here
	and the two homes for the same assignment behave alike."
	(attr ~~ nil and: [self ___isValueDescriptor___: attr])
		ifTrue: [attr := self ___classDescriptorGet___: attr].
	attr ~~ nil ifTrue: [
		(((Python @env0:at: #builtins) @env0:___instance___)
			@env1:callable: attr) @env0:== true
			ifFalse: [
				^ TypeError ___signal___: ('''' @env0:, self @env0:name @env0:asString
					@env0:, ''' object is not subscriptable')].
		"CPython reads __class_getitem__ off the CLASS -- through the
		descriptor protocol, so a classmethod arrives BOUND and a
		staticmethod arrives UNWRAPPED -- and then calls it with the INDEX
		ALONE.  Measured on 3.14 across all four shapes a runtime assignment
		can take: classmethod gets (cls, item); staticmethod gets (item); a
		one-parameter function gets (item); and a two-parameter plain
		function is CPython's TypeError for a missing argument, because
		nothing binds a bare function read off a class.

		Passing ``{ self. index }'' here supplied the class a second time on
		top of whatever the read had already bound, which is
		``__class_getitem__() takes 2 positional arguments but 3 were
		given'' (test_genericclass test_class_getitem_patched, whose
		__init_subclass__ installs ``cls.__class_getitem__ =
		classmethod(...)'').  Branch (1) above keeps its own two-argument
		call: it unwraps the wrapper BY HAND, so nothing has bound the class
		yet at that point."
		^ attr @env1:value: { index } value: nil].
	"(c) no __class_getitem__ anywhere.  For a class written entirely in
	Python, and for object itself, that is CPython's TypeError -- ``Any[int]''
	(typing's Any is a plain class), ``class Q(Protocol[int])''.  A chain
	through a Grail BUILT-IN stays permissive: CPython gives most built-in
	types a __class_getitem__, and Grail's own classes do not all carry one,
	so ``class Foo(list[V])'' and the annotations that subscript them keep
	answering the class."
	"So is a METACLASS -- a subclass of type -- with no hook of its own:
	type's special case above is for type alone, so ``class M(type)'' then
	``M[int]'' is ``type 'M' is not subscriptable'' (test_genericalias
	test_type_subclass_generic)."
	(self == object
		or: [(self @env0:inheritsFrom: type)
		or: [(self @env0:inheritsFrom: PythonInstance)
			and: [self ___grailPurePythonChain___]]])
		ifTrue: [
			"...unless a base OFF the primary chain supplies the hook.  Grail
			merges a secondary base's instance methods but not its class-side
			ones, so ``class D(Deque[T])'' -- whose Generic arrives second --
			and UserDict, whose Collection gets __class_getitem__ from
			Iterable and Container, would refuse.  CPython reads the hook off
			the MRO; ask each class on it, binding cls to self."
			(self ___grailMroClassGetitem___: index) @env0:ifNotNil: [:r | ^ r @env0:at: 1].
			^ TypeError ___signal___: 'type ''' @env0:,
				([self @env1:___pyAttrLoad___: #'__name__']
					@env0:on: AbstractException do: [:ex | ex @env0:return: self @env0:name])
					@env0:asString @env0:, ''' is not subscriptable'].
	^ self

]

{ #category : 'Grail-Python protocol' }
Metaclass3 >> ___grailEnumPrepare___: positional kw: kwargs [
	"``EnumType.__prepare__(name, bases)'', the EnumDict an enum is built from.
	types.new_class and a class statement in Cython ask the metaclass for it
	(grpc's StatusCode); Grail's own class statement does not come here.
	Named apart from __prepare__: every class inherits this side."

	| args |
	args := positional @env0:ifNil: [#()].
	args @env0:size @env0:>= 2 ifFalse: [
		^ TypeError ___signal___: 'EnumType.__prepare__() missing '
			@env0:, (args @env0:isEmpty
				ifTrue: ['2 required positional arguments: ''cls'' and ''bases''']
				ifFalse: ['1 required positional argument: ''bases'''])].
	^ Enum ___grailNamespaceNamed: (args @env0:at: 1) bases: (args @env0:at: 2)

]

{ #category : 'Grail-Python protocol' }
Metaclass3 >> ___grailIsEnumType___ [
	"Am I enum.EnumType to Python?  type(Color) answers ``Enum class'', and the
	metaclass of a data-rooted enum is another object of the same name.  Every
	class inherits this side too, and the first test sends those away."

	^ self @env0:isMeta
		and: [self ___grailPythonMetaclassName___ @env0:= 'EnumType']

]

{ #category : 'Grail-Operators' }
Metaclass3 >> ___grailMetaclassOperatorHook___: baseSym [
	"The callable a metaclass written in Python defines for the operator
	baseSym -- a def, or a function stored as its attribute -- or nil: for a
	class with no such metaclass, and for one whose metaclass inherits the
	operator from type.  The caller passes the class as the first argument,
	the def's cls.  See Object >> ___metaclassCheckHook___:, the same search
	for __instancecheck__."

	| source |
	source := self ___grailMetaclassOperatorSource___: baseSym.
	source == nil ifTrue: [^ nil].
	(source @env0:isKindOf: Behavior) ifFalse: [^ source].
	^ UnboundMethod definingClass: self ___grailMetaclass___ selector: baseSym

]

{ #category : 'Grail-Operators' }
Metaclass3 >> ___grailMetaclassOperatorSource___: baseSym [
	"Where self's Python metaclass gets the operator baseSym: the function
	stored as its attribute, the class whose def it inherits, or nil (no
	such metaclass, or the operator is type's).  Identity answers whether
	two metaclasses share one -- ___grailMetaclassReflectedFirst___:selector:."

	| meta fn impl |
	meta := self ___grailMetaclass___.
	meta == nil ifTrue: [^ nil].
	fn := meta ___classChainAttrLookup___: baseSym.
	fn == nil ifTrue: [fn := meta ___classAttrDunder___: baseSym].
	fn == nil ifFalse: [^ fn].
	impl := meta @env0:whichClassIncludesSelector:
		(baseSym @env0:asString @env0:, ':') @env0:asSymbol environmentId: 1.
	impl == type ifTrue: [^ nil].
	^ impl

]

{ #category : 'Grail-Operators' }
Metaclass3 >> ___grailMetaclassReflectedFirst___: other selector: refBase [
	"CPython's priority rule for ``self OP other'' between two classes: when
	type(other) is a proper subtype of type(self) and has a reflected method
	type(self) does not share, that goes first.  So ``int | C'', C's
	metaclass defining __ror__, calls it rather than building the union.
	___reflectedArithFirst___:reflected: is the rule for other operands, and
	leaves classes out: their Smalltalk classes are metaclasses, which say
	nothing of their Python ones.  Its answers too: nil when the rule does
	not apply, ___grailReflectedDeclined___ when the method answered
	NotImplemented, else the result."

	| otherMeta myMeta source r |
	(other @env0:isKindOf: Behavior) ifFalse: [^ nil].
	otherMeta := other ___grailMetaclass___.
	otherMeta == nil ifTrue: [^ nil].
	myMeta := self ___grailMetaclass___.
	(myMeta == nil or: [otherMeta ~~ myMeta and: [otherMeta @env0:inheritsFrom: myMeta]])
		ifFalse: [^ nil].
	source := other ___grailMetaclassOperatorSource___: refBase.
	(source == nil or: [source == (self ___grailMetaclassOperatorSource___: refBase)])
		ifTrue: [^ nil].
	r := (other ___grailMetaclassOperatorHook___: refBase)
		___pyCallValue___: { other. self } kw: nil.
	r == NotImplemented ifTrue: [^ #'___grailReflectedDeclined___'].
	^ r

]

{ #category : 'Grail-Python protocol' }
Metaclass3 >> ___grailMroClassGetitem___: index [
	"The subscript a __class_getitem__ on a class of self's Python __mro__
	other than self and object answers, with cls bound to SELF, wrapped in a
	one-element Array -- or nil when none of them defines one.  The shapes
	are ___grailClassGetitemDispatch___:'s: a class-body def (instance side),
	an assigned value (a class-side accessor, usually
	``classmethod(GenericAlias)''), an explicit classmethod (class side)."

	| mro objectMeta |
	mro := [self @env1:___pyAttrLoad___: #'__mro__']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	mro == nil ifTrue: [^ nil].
	objectMeta := object @env0:class.
	mro @env0:do: [:b |
		((b ~~ self and: [b ~~ object]) and: [b @env0:isKindOf: Behavior]) ifTrue: [
			((b @env0:includesSelector: #'__class_getitem__:' environmentId: 1)
				or: [b @env0:includesSelector: #'___class_getitem__:kw:' environmentId: 1])
				ifTrue: [^ { (UnboundMethod definingClass: b selector: #'__class_getitem__')
					@env1:value: { self. index } value: nil }].
			(b @env0:class @env0:includesSelector: #'__class_getitem__' environmentId: 1)
				ifTrue: [ | attr |
					attr := b @env0:perform: #'__class_getitem__' env: 1.
					(attr @env0:isKindOf: PyClassMethod) ifTrue: [
						^ { (attr @env0:dynamicInstVarAt: #'__func__')
							@env1:value: { self. index } value: nil }].
					(attr @env0:isKindOf: PyStaticMethod) ifTrue: [
						^ { (attr @env0:dynamicInstVarAt: #'__func__')
							@env1:value: { index } value: nil }]].
			((b @env0:class @env0:includesSelector: #'__class_getitem__:' environmentId: 1)
				and: [b @env0:class ~~ objectMeta])
				ifTrue: [^ { (b @env0:class @env0:compiledMethodAt: #'__class_getitem__:'
						environmentId: 1) ifNotNil: [:m | self @env0:with: index performMethod: m] }]]].
	^ nil

]

{ #category : 'Grail-Error Messages' }
Metaclass3 >> ___pyTpName___ [
	"CPython's tp_name for a Smalltalk METACLASS that Python sees as a class:
	``EnumType'' for Enum class.  The error messages that name a class
	(Object >> ___pyClassNameForError___) ask for it, and the version every
	other class answers, Object class >> ___pyTpName___, is class-side, which
	a metaclass's chain never reaches.  So they fell back to the Smalltalk
	name: ``type object 'Enum class' has no attribute 'x''' (#3442).
	___grailPythonMetaclassName___ is what type(Color).__name__ and repr()
	already answer."

	^ self ___grailPythonMetaclassName___

]

{ #category : 'Grail-Python protocol' }
Metaclass3 >> __getitem__: index [
	"Class-side subscript.  The whole rule lives in
	___grailClassGetitemDispatch___:, which the built-in collections'
	class-side shortcuts also reach: those sit on the metaclass chain AHEAD
	of this method and would otherwise swallow the dispatch for their own
	subclasses (see dict class >> __getitem__:)."

	^ self ___grailClassGetitemDispatch___: index

]

{ #category : 'Grail-Operators' }
Metaclass3 >> __or__: other [
	"``SomeClass | OtherClass'' -- PEP 604 on a plain class.  A metaclass
	written in Python that defines __or__ answers first, as CPython's lookup
	on type(cls) finds it before type's; it reaches the union through
	``super().__or__(other)'', type >> __or__:."

	| hook |
	hook := self ___grailMetaclassOperatorHook___: #'__or__'.
	hook == nil ifFalse: [^ hook ___pyCallValue___: { self. other } kw: nil].
	(PyUnionType ___isTypeOperand___: other) ifFalse: [^ NotImplemented].
	^ PyUnionType ___of___: self with: other

]

{ #category : 'Grail-Operators' }
Metaclass3 >> __ror__: other [
	"``other | SomeClass'' reflected -- see __or__:."

	| hook |
	hook := self ___grailMetaclassOperatorHook___: #'__ror__'.
	hook == nil ifFalse: [^ hook ___pyCallValue___: { self. other } kw: nil].
	(PyUnionType ___isTypeOperand___: other) ifFalse: [^ NotImplemented].
	^ PyUnionType ___of___: other with: self

]

{ #category : 'Grail-Python protocol' }
Metaclass3 >> value: positional value: kwargs [
	"``EnumType(name, bases, namespace)'' builds an enum, as the metaclass's
	call does in CPython.  No other Smalltalk metaclass is a value Python can
	hold: type(x) answers ``type'' for them."

	| args n |
	self ___grailIsEnumType___ ifFalse: [^ super value: positional value: kwargs].
	args := positional @env0:ifNil: [#()].
	n := args @env0:size.
	n @env0:> 3 ifTrue: [
		^ TypeError ___signal___: 'EnumType.__new__() takes 4 positional arguments but '
			@env0:, (n @env0:+ 1) @env0:printString @env0:, ' were given'].
	n @env0:= 3 ifFalse: [
		^ TypeError ___signal___: 'EnumType.__new__() missing '
			@env0:, (#('3 required positional arguments: ''cls'', ''bases'', and ''classdict'''
				'2 required positional arguments: ''bases'' and ''classdict'''
				'1 required positional argument: ''classdict''') @env0:at: n @env0:+ 1)].
	^ (builtins @env1:instance)
		type: (args @env0:at: 1) _: (args @env0:at: 2) _: (args @env0:at: 3) kw: kwargs

]

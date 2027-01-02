Extension { #name : 'SuperBoundMethod' }

{ #category : 'Grail-Instance Creation' }
SuperBoundMethod class >> obj: anObj resolver: aResolver selector: aSym [

	| inst |
	inst := self @env0:new.
	inst @env0:_setObj: anObj resolver: aResolver selector: aSym.
	^ inst

]

{ #category : 'Grail-Python protocol' }
SuperBoundMethod >> ___call__: positional kw: kwargs [
	"``super().m.__call__(x)'' is ``super().m(x)'' -- see UnboundMethod >>
	___call__:kw:."

	^ self value: positional value: kwargs

]

{ #category : 'Grail-Reflection' }
SuperBoundMethod >> ___face___ [
	"The object CPython answers for this read, or nil when Grail has none to
	show: what the class that defines the name holds under it, bound as CPython's
	super binds it (Objects/typeobject.c, do_super_lookup).

	``super().m'' is an ordinary bound method in CPython.  This handle is only
	quick to make and to call, and had none of a method's attributes: no
	__func__, __name__, __code__ or __annotations__, type() named Grail's own
	class, and inspect.signature() answered ``()'' (#2617).  They are all asked
	of the face, made anew for each read: most handles are called and dropped.

	A property of an instance has none: its value was answered already
	(Super >> ___pyAttrLoadCompiled___:)."

	| pair method owner raw |
	pair := nil.
	0 @env0:to: 4 do: [:arity |
		pair @env0:isNil ifTrue: [
			pair := [resolver @env0:value: arity value: true]
				@env0:on: AbstractException do: [:ex |
					BaseException @env0:___passStackOverflow___: ex.
					ex @env0:return: nil]]].
	pair @env0:isNil ifTrue: [^ nil].
	method := pair @env0:at: 1.
	(method @env0:isKindOf: GsNMethod) ifFalse: [^ nil].
	owner := method @env0:inClass.
	owner @env0:isMeta ifTrue: [owner := owner @env0:thisClass].
	(owner @env0:whichClassIncludesSelector: #'___pyDefinedClass___' environmentId: 1) == nil
		ifTrue: [raw := UnboundMethod definingClass: owner selector: selector @env0:asSymbol]
		ifFalse: [
			raw := (owner ___classDict___) @env0:at: selector @env0:asString otherwise: nil.
			raw == nil ifTrue: [^ nil]].
	(raw @env0:isKindOf: PropertyDescriptor) ifTrue: [
		^ (obj @env0:isKindOf: Behavior) ifTrue: [raw] ifFalse: [nil]].
	(raw @env0:isKindOf: PyStaticMethod) ifTrue: [^ raw __get__: obj _: None].
	selector @env0:asSymbol == #'__new__' ifTrue: [^ raw].
	"A class reading its own base's method gets the function, as off the class;
	a metaclass's method is bound to the class."
	((obj @env0:isKindOf: Behavior) and: [obj __mro__ @env0:includesIdentical: owner]) ifTrue: [
		^ (raw @env0:isKindOf: PyClassMethod)
			ifTrue: [raw __get__: None _: obj]
			ifFalse: [raw]].
	^ obj ___typeAttrBound___: raw

]

{ #category : 'Grail-Attribute Access' }
SuperBoundMethod >> ___pyAttrLoad___: aSym [
	"What a method has beyond being called is the face's to answer
	(___face___).  The names here are this class's own, but for __get__ where
	CPython's object is a builtin, which has none."

	| face |
	aSym @env0:asSymbol == #'__get__' ifTrue: [
		face := self ___face___.
		((face @env0:isKindOf: MethodBinding) and: [face ___lacksDescriptorGet___])
			ifTrue: [^ face ___pyAttrLoad___: aSym]].
	(#('__get__' '__set__' '__call__' '__eq__' '__ne__' '__repr__' '__class__')
		@env0:includes: aSym @env0:asString) ifFalse: [
			face := self ___face___.
			face == nil ifFalse: [^ face ___pyAttrLoad___: aSym]].
	^ super ___pyAttrLoad___: aSym

]

{ #category : 'Grail-Printing' }
SuperBoundMethod >> ___reprName___ [
	"The __qualname__ of the function the resolver finds for some arity --
	``Owner.name'' for a def of Owner, named where it is WRITTEN (#2331), as
	CPython's bound method names its function -- or the attribute's name
	when it finds none."

	| name |

	name := selector @env0:asString.
	0 @env0:to: 4 do: [:arity | | pair method owner |
		pair := [resolver @env0:value: arity value: true]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
		(pair @env0:notNil and: [(pair @env0:at: 1) @env0:isKindOf: GsNMethod]) ifTrue: [
			method := pair @env0:at: 1.
			owner := method @env0:inClass.
			owner @env0:isMeta ifTrue: [owner := owner @env0:thisClass].
			^ [((UnboundMethod definingClass: owner selector: selector) __qualname__)
					@env0:asString]
				@env0:on: AbstractException do: [:ex |
					ex @env0:return: ([(owner @env1:__qualname__) @env0:asString @env0:, '.' @env0:, name]
						@env0:on: AbstractException do: [:ex2 | ex2 @env0:return: name])]]].
	^ name

]

{ #category : 'Grail-Attribute Access' }
SuperBoundMethod >> __class__ [
	"The type of what CPython answers: types.MethodType for a method, a function
	or a builtin otherwise (___face___)."

	| face |
	face := self ___face___.
	^ face == nil ifTrue: [self @env0:class] ifFalse: [face __class__]

]

{ #category : 'Grail-Attribute Access' }
SuperBoundMethod >> __delattr__: name [
	| face |
	face := self ___face___.
	^ face == nil ifTrue: [super __delattr__: name] ifFalse: [face __delattr__: name]

]

{ #category : 'Grail-Attribute Access' }
SuperBoundMethod >> __dir__ [
	| face |
	face := self ___face___.
	^ face == nil ifTrue: [super __dir__] ifFalse: [face __dir__]

]

{ #category : 'Grail-Comparison' }
SuperBoundMethod >> __eq__: other [
	"``super(C, e).__reduce__ == e.__reduce__''.

	CPython compares bound methods by (__func__, __self__), and a method reached
	through a super proxy is an ORDINARY bound method there -- so when nothing
	between C and object overrides the name, the two are the same object pair and
	compare equal.  test_super's test_special_methods asserts exactly that for
	__reduce__, __reduce_ex__ and __getstate__: a super object must not make the
	pickling protocol look different from the object's own.

	Grail hands back a SuperBoundMethod, which defined no equality at all, so the
	comparison fell to identity and was False for every name.

	Keyed on the receiver's IDENTITY and the selector, which is BoundMethod's own
	convention rather than a new one -- see BoundMethod >> __eq__, where the
	reasoning (a Symbol uniquely names the method reached on that receiver, and
	each attribute access mints a fresh handle) and its limitation are already
	written down.  The limitation is worth restating because a super proxy makes
	it easier to hit: resolution starts AFTER cls, so if a class between cls and
	the owner overrides the name, CPython compares the two __func__s and answers
	False where this answers True.  So a method written in Python is compared by
	its function instead (___face___, #2617): ``super().m == self.m'' is False
	where self's class overrides m."

	| face |
	((other @env0:isKindOf: BoundMethod) @env0:or: [(other @env0:isKindOf: MethodBinding)
		@env0:or: [other @env0:isKindOf: SuperBoundMethod]]) @env0:ifTrue: [
			face := self ___face___.
			((face @env0:isKindOf: MethodBinding)
				and: [face @env0:___nativeTypeName___ == nil]) ifTrue: [
					^ face __eq__: ((other @env0:isKindOf: SuperBoundMethod)
						ifTrue: [other ___face___]
						ifFalse: [other])]].
	(other @env0:isKindOf: BoundMethod) @env0:ifTrue: [
		^ (obj == (other @env0:receiver))
			@env0:and: [selector @env0:asSymbol == (other @env0:selector) @env0:asSymbol]].
	"An UNBOUND handle, which is what the CLASS form compares against.
	test_special_methods runs its whole body twice -- ``for e in E(), E'' -- and
	the second pass asks whether ``super(C, E).__reduce__ == E.__reduce__''.
	CPython answers True because both are the very same unbound descriptor
	(``<method '__reduce__' of 'object' objects>''): accessing the name on a
	CLASS does not bind, and neither does a super whose __self__ is that class.
	Grail spells the two differently -- SuperBoundMethod here, UnboundMethod
	there -- so the comparison has to bridge them.  Keyed the analogous way:
	super's obj IS the class, and the unbound handle is what reading the name
	off that class answers.  Usually that handle names obj as its
	definingClass; for a method obj inherits from ``object'' it is object's
	own handle (UnboundMethod class >> ___forClassRead___:selector:, which is
	what makes ``E.__reduce__ is object.__reduce__''), so the match goes
	through UnboundMethod's own equality, which compares the classes that OWN
	the method rather than the ones read through."
	(other @env0:isKindOf: UnboundMethod) @env0:ifTrue: [
		^ (obj @env0:isKindOf: Behavior)
			@env0:and: [(UnboundMethod definingClass: obj
				selector: selector @env0:asSymbol) @env1:__eq__: other]].
	(other @env0:isKindOf: SuperBoundMethod) @env0:ifTrue: [
		^ (obj == (other @env0:_obj))
			@env0:and: [selector @env0:asSymbol == (other @env0:_selector) @env0:asSymbol]].
	^ NotImplemented

]

{ #category : 'Grail-Descriptor Protocol' }
SuperBoundMethod >> __get__: anInstance [
	^ self __get__: anInstance _: None

]

{ #category : 'Grail-Descriptor Protocol' }
SuperBoundMethod >> __get__: anInstance _: anOwner [
	"``super(C, C).prop.__get__(inst, C)'' -- the parent's property GETTER run on
	inst.  A @property compiles to an accessor pair and no property object, so
	a read through super answers this handle, not the property; CPython code
	that reaches the descriptor this way (ssl.py's SSLContext does it for every
	property it overrides) needs the handle to answer the descriptor protocol.
	With no instance it answers itself, as a property read off a class does.

	A handle for a method or a function is asked as CPython's is: a method is
	bound already and answers itself (#2617)."

	| face |
	face := self ___face___.
	(face == nil or: [face @env0:isKindOf: PropertyDescriptor]) ifFalse: [
		^ (face ___pyAttrLoad___: #'__get__') value: { anInstance. anOwner } value: nil].
	anInstance == None ifTrue: [^ self].
	^ (SuperBoundMethod obj: anInstance resolver: resolver selector: selector)
		@env1:value: #() value: nil

]

{ #category : 'Grail-Comparison' }
SuperBoundMethod >> __hash__ [
	"Equal to the method it stands for, so with its hash."

	| face |
	face := self ___face___.
	^ face == nil ifTrue: [super __hash__] ifFalse: [face __hash__]

]

{ #category : 'Grail-Comparison' }
SuperBoundMethod >> __ne__: other [
	| same |
	same := self __eq__: other.
	^ same == NotImplemented ifTrue: [same] ifFalse: [same @env0:not]

]

{ #category : 'Grail-Printing' }
SuperBoundMethod >> __repr__ [
	"What super() answers is the parent's bound method, and CPython prints it
	so, named by the function super() finds (method_repr,
	Objects/classobject.c): ``<bound method Base.method of <Derived object at
	0x...>>''.  The class that defines it is the one the resolver's lookup
	finds; a lookup that finds none prints the attribute alone."

	^ ('<bound method ' @env0:, self ___reprName___ @env0:, ' of '
		@env0:, (obj @env1:__repr__) @env0:asString @env0:, '>') @env0:asUnicodeString

]

{ #category : 'Grail-Reflection' }
SuperBoundMethod >> __self__ [
	"The object the method is bound to: the receiver value:value: runs it on.
	That is super()'s object, or the object's type when the lookup found a
	CLASS-side method -- a @classmethod -- for an instance, since a classmethod
	binds the class (Objects/funcobject.c:1468-1469).  The lookup is asked at
	the arities value:value: can call, for the first that resolves.  Grail had
	no __self__ here, so ``super(D, D).m.__self__'' raised AttributeError
	(test_descr test_classmethods)."

	| pair |
	(obj @env0:isKindOf: Behavior) ifTrue: [^ obj].
	0 @env0:to: 4 do: [:nargs |
		pair := resolver @env0:value: nargs value: true.
		pair @env0:notNil ifTrue: [
			^ (pair @env0:at: 2) @env0:== true
				ifTrue: [obj ___pyMetaclass___]
				ifFalse: [obj]]].
	^ obj

]

{ #category : 'Grail-Descriptor Protocol' }
SuperBoundMethod >> __set__: anInstance _: aValue [
	"``super(C, C).prop.__set__(inst, v)'' -- the parent's property SETTER run on
	inst, which is how ssl.py's SSLContext delegates minimum_version,
	verify_mode and the rest to _ssl._SSLContext.  The one-argument call
	resolves to the setter half of the accessor pair (``prop:''), from the same
	point in the MRO the super() handle was made at.

	When the class it resolves to wrote an ``@prop.setter'', that def is run
	itself: ``prop:'' is then a generated method that SENDS it, and inst's own
	class may override it -- with the very setter making this call, which would
	recurse."

	| pair fset |
	pair := resolver @env0:value: 1 value: true.
	fset := pair == nil ifTrue: [nil] ifFalse: [
		UnboundMethod @env0:___propertySetterOf___: (pair @env0:at: 1) @env0:inClass name: selector].
	fset == nil ifFalse: [
		fset @env1:value: { anInstance. aValue } value: nil.
		^ None].
	object @env0:___grailStoringDo___: [
		(SuperBoundMethod obj: anInstance resolver: resolver selector: selector)
			@env1:value: { aValue } value: nil].
	^ None

]

{ #category : 'Grail-Attribute Access' }
SuperBoundMethod >> __setattr__: name _: value [
	"A store lands on what CPython answers, which refuses it for a method.  Kept
	here, it was lost with the handle."

	| face |
	face := self ___face___.
	^ face == nil ifTrue: [super __setattr__: name _: value]
		ifFalse: [face __setattr__: name _: value]

]

{ #category : 'Grail-Calling' }
SuperBoundMethod >> value: positional value: kwargs [
	"Resolve the parent method matching the actual call arity,
	then execute it with ``obj`` substituted as the receiver.

	Dispatch shape is determined by the *resolved method's selector*,
	not the call-site arity, so a varargs parent (e.g.
	``Signal.___init__:kw:`` resolved from ``super().__init__(doc)``)
	is invoked through ``with:with:performMethod:`` with (positional,
	kwargs) — even though the call site passed 1 positional arg.

	Uses ``performMethod:`` / ``with:[with:…]performMethod:`` (env-0
	primitives) so the parent method runs without re-dispatching
	through ``obj``'s class (which would re-fire the override).
	The 0..4-arg variants cover the same range Super >> DNU does."

	| nargs kwOk method resolvedSel recv pair args builtinType |
	"CPython forbids a member ``def __new__'' from delegating to
	``super().__new__'' while the enum is being built (test_bad_new_super): it
	must call the data type's __new__ directly.  Catch it here, BEFORE the
	parent-method walk resolves to whichever storage __new__ the MRO happens to
	expose (int/str/float differ, so guarding the individual constructors was
	incomplete).  ``obj'' is super()'s substituted receiver -- the enum class
	(cls) inside __new__; the guard no-ops unless it is mid-construction."
	selector == #'__new__' ifTrue: [Enum ___grailSuperNewGuard: obj].
	nargs := positional @env0:size.
	kwOk := kwargs == nil or: [kwargs @env0:isEmpty].
	"The resolver answers { method. cameFromTheClassSide } -- see Super >>
	_lookupMethodAndSideFirstOf:."
	pair := resolver @env0:value: nargs value: kwOk.
	"A THIRD pair shape: { hook. #assigned }.  The walk found an ASSIGNED
	__init_subclass__ -- @deprecated's classmethod wrapper in the dynamic
	store -- which is a Python object, not a GsNMethod, so none of the
	performMethod: paths below can run it.  Hand it to the same runner the
	class-creation path uses; obj here is the CLASS the hook is for.
	Checked before anything reads the pair as {method. side}: the second
	element is a Symbol, and the Boolean sends below would MNU on it."
	(pair @env0:notNil and: [(pair @env0:at: 2) @env0:== #assigned]) ifTrue: [
		^ obj ___grailRunAssignedInitSubclass___: (pair @env0:at: 1) kw: kwargs].
	method := pair @env0:isNil ifTrue: [nil] ifFalse: [pair @env0:at: 1].
	method ifNil: [
		AttributeError ___signal___:
			'super(): no parent method ''' @env0:, selector @env0:asString @env0:, ''''
	].
	"A STR SUBCLASS'S INSTANCE HOLDING A LONE SURROGATE is a PyStrSurrogate of
	the subclass's twin (PyStrSurrogate class >> ___twinFor___:), so str's own
	methods -- a kernel string class's, which the walk reaches past the
	subclass -- cannot run on it: they read characters it does not have.
	``super().__repr__()'' in email's Terminal took the session down.  Run the
	surrogate implementation of the same selector instead."
	((obj @env0:isKindOf: PyStrSurrogate)
		and: [(obj @env0:class @env0:___twinOf___) @env0:notNil
		and: [(PyStrSurrogate @env0:isSubclassOf: method @env0:inClass) @env0:not
		and: [method @env0:inClass ___grailIsPythonClass___ @env0:not]]]) ifTrue: [
			method := (PyStrSurrogate @env0:whichClassIncludesSelector: method @env0:selector
					environmentId: 1)
				@env0:ifNil: [^ obj @env0:___unsupported___: method @env0:selector @env0:asString]
				ifNotNil: [:owner | owner @env0:compiledMethodAt: method @env0:selector environmentId: 1]].
	"super() READS THE CLASS DICT, NEVER THE INSTANCE.  A store that shadows a
	method on some instance replaces the method with a SELF-SEND DISPATCHER
	(object class >> ___grailInstallSelfSendDispatchers___:), which consults the
	receiver's instance attribute first -- right for ``self.m()'', wrong here.
	The dispatcher goes on the class of whatever instance was patched, so once
	ANY _Unpickler had ``u.persistent_load = f'', a subclass's
	``super().persistent_load(pid)'' from inside its own override found the
	dispatcher, which called the override again, without end
	(test_pickle's test_unpickler_super_instance_attribute, then a session
	killed by the unwinding).  The original is kept under the shadow selector
	in the same class, so run that.  Gated on this session having installed a
	dispatcher at all, so an ordinary super() call pays one lookup."
	((SessionTemps @env0:current @env0:at: #'GrailSelfSendDispatcherInstalls' otherwise: 0) @env0:> 0)
		ifTrue: [ | shadow found |
			shadow := method @env0:inClass
				@env0:compiledMethodAt: ('___grailOrig_' @env0:, method @env0:selector @env0:asString) @env0:asSymbol
				environmentId: 1 otherwise: nil.
			shadow @env0:notNil ifTrue: [
				"Only the INSTANCE half of what the dispatcher honours is skipped.
				A CLASS attribute stored over the method -- what
				``mock.patch('mod.Base.m')'' does -- is in the class dict that
				CPython's super() reads, so it is called, bound to obj, exactly
				as the dispatcher would call it (test_htmlparser's
				test_base_class_methods_called patches ParserBase.__init__ and
				expects HTMLParser's ``super().__init__()'' to reach the mock)."
				"In MRO order from the class whose method this is, and no
				further than the first class that has the name: that method may be
				a copy of a secondary base's, which the chain does not reach."
				found := obj ___mroStoredAttr___: selector @env0:asSymbol
					of: ((obj @env0:isKindOf: Behavior) ifTrue: [obj] ifFalse: [obj @env0:class])
					from: method @env0:inClass @env0:thisClass.
				found @env0:notNil ifTrue: [
					"A @classmethod's dispatcher is on the metaclass, and what it
					finds is bound as a read off the class binds it."
					method @env0:inClass @env0:isMeta ifTrue: [
						^ (obj ___classChainValue___: found) value: positional value: kwargs].
					^ obj @env0:___grailCallOverride___: { true. found }
						name: selector @env0:asSymbol args: positional kw: kwargs].
				method := shadow]].
	"``super().__new__(cls, ...)'' REACHING A BUILT-IN EXCEPTION'S __new__.
	The class-side ``__new__:'' family the walk finds there is the class-call
	CONSTRUCTOR (receiver = the class, every argument a constructor argument),
	not CPython's cls-first __new__, so performing it put ``cls'' into args:
	a subclass's ``super().__new__(cls, m)'' built args (cls, m).  The
	explicit form takes the call's arguments exactly as written."
	(selector == #'__new__' and: [(pair @env0:at: 2) == true]) ifTrue: [
		| owner |
		owner := method @env0:inClass @env0:thisClass.
		(((owner == BaseException) or: [owner @env0:inheritsFrom: BaseException])
			and: [(owner @env0:whichClassIncludesSelector: #'___pyDefinedClass___'
				environmentId: 1) == nil])
					ifTrue: [^ owner ___excStaticNew: positional kw: kwargs].
		"...and a MODULE's, whose ``__new__:'' family takes the module's name
		(module class >> ___moduleStaticNew:kw:)."
		(((owner == module) or: [owner @env0:inheritsFrom: module])
			and: [(owner @env0:whichClassIncludesSelector: #'___pyDefinedClass___'
				environmentId: 1) == nil])
					ifTrue: [^ owner ___moduleStaticNew: positional kw: kwargs].
		"...and a type whose __new__ leaves its arguments to __init__, or reads
		them after cls (Object class >> ___clsFirstTypeFor___:).  The walk goes by
		the number of arguments, so it passes such a type for a superclass when the
		type has no spelling of that arity; the class being built still says which."
		nargs @env0:> 0 ifTrue: [ | cls type |
			cls := positional @env0:at: 1.
			type := owner ___clsFirstTypeFor___: cls.
			(type == nil and: [cls @env0:isKindOf: Behavior])
				ifTrue: [type := cls ___clsFirstTypeFor___: cls].
			type == nil ifFalse: [^ type ___newWithClsFirst___: positional kw: kwargs]].
		"...and ``super().__new__(cls)'' reaching a built-in VALUE type, whose
		``__new__:'' would convert the class (Object class >>
		___staticNewOf___:)."
		(nargs @env0:> 0 and: [(nargs == 1 and: [kwOk])
			or: [((positional @env0:at: 1) @env0:isKindOf: Behavior)
				and: [((positional @env0:at: 1) @env0:inheritsFrom: owner) @env0:not]]]) ifTrue: [
			builtinType := BoundMethod ___staticNewTypeOf___: (positional @env0:at: 1) under: owner.
			(builtinType ~~ nil and: [nargs == 1 and: [kwOk]]) ifTrue: [
				^ builtinType ___staticNewOf___: (positional @env0:at: 1)]]].
	"...or one whose __new__ is on its instance side (___new__:kw:), which would
	run on any class at all (#3893)."
	(selector == #'__new__' and: [(pair @env0:at: 2) ~~ true and: [nargs @env0:> 0]]) ifTrue: [
		| owner type |
		owner := method @env0:inClass.
		(owner @env0:whichClassIncludesSelector: #'___pyDefinedClass___' environmentId: 1) == nil
			ifTrue: [
				type := owner ___clsFirstTypeFor___: (positional @env0:at: 1).
				type == nil ifFalse: [^ type ___newWithClsFirst___: positional kw: kwargs]]].
	"A CLASS-SIDE parent method takes the CLASS as its receiver.  Grail compiles
	a Python @classmethod onto the metaclass, so when super() from an instance
	method reaches one -- ``def cm(cls): return super().cm()'' whose MRO
	successors are all @classmethods -- performing it with the instance would
	bind ``cls'' to the instance.  Substituting obj's class is what CPython's
	classmethod descriptor does when reached through super().

	Only when obj is not already a class: ``super(D, cls)'' inside __new__ has
	the right receiver to begin with.

	Decided by the LOOKUP, not re-derived here.  ``the method lives on a
	metaclass'' is not the same question and was wrong twice over: Grail
	resolves plenty of ordinary inherited methods through the class-side dict,
	and substituting the class for those ran KeyValueDictionary's __setitem__
	with the CLASS as receiver (180 SUnit errors, then 48 after a narrower but
	still-derived guess).  The lookup knows which dict it hit; it now says so."
	recv := ((pair @env0:at: 2) and: [(obj @env0:isKindOf: Behavior) @env0:not])
		ifTrue: [obj @env0:class]
		ifFalse: [obj].
	"int's and float's subclasses are built on AbstractPyInt and
	AbstractPyFloat, so the class is no heir of the type whose __new__ the MRO
	reached: ``class P(N, int)'', N's __new__ calling ``super().__new__(cls, v)''.
	Run on P, Integer's constructor sent ``self ___new__:kw:'' to a class that
	is no Integer, and made a P with no value (#3661).  __new__ is a
	staticmethod: it runs on its own type, with the class as an argument."
	(builtinType ~~ nil and: [(recv @env0:inheritsFrom: builtinType) @env0:not])
		ifTrue: [recv := builtinType].
	args := positional.
	"``__new__'' IS AN IMPLICIT STATICMETHOD, so ``super().__new__(cls, a, b)''
	writes the target class as an ordinary first positional -- and a class-body
	``def __new__(cls, a, b)'' compiles INSTANCE-side with ``cls'' as the
	Smalltalk RECEIVER.  An instance-side hit therefore wants that leading class
	taken back OFF the argument list and put where it belongs; leaving it on is
	what bound it twice, so the parent saw ``(cls, cls, a, b)''.

	The CLASS-side hit is deliberately untouched.  Grail's built-in __new__
	methods are written to CPython's own convention -- ``object class >>
	__new__: cls'', ``type class >> __new__: mcls _: name _: bases _: ns'' --
	and take the class as a real argument, which is exactly why the standard
	metaclass idiom ``super().__new__(mcls, name, bases, ns)'' works today and
	must keep working.  The two conventions are told apart by the SIDE the
	lookup hit, which Super >> _lookupMethodAndSideFirstOf:metaSelectors:
	searches with a matching pair of arity families; see there.

	The receiver is the class the CALL passed, not super()'s bound object.  They
	are the same object for every ``super().__new__(cls, ...)'' in the corpus,
	and when they are not -- ``super().__new__(OtherClass, ...)'' -- CPython
	constructs the class that was named."
	((selector @env0:asSymbol @env0:== #'__new__')
		@env0:and: [((pair @env0:at: 2) @env0:== false)
			@env0:and: [positional @env0:notNil
				@env0:and: [positional @env0:isEmpty @env0:not]]]) ifTrue: [
		recv := positional @env0:at: 1.
		args := positional @env0:copyFrom: 2 to: positional @env0:size.
		nargs := args @env0:size].
	"Varargs parent: dispatch as (positional, kwargs) via the 2-arg
	primitive, regardless of the call-site arity."
	resolvedSel := method @env0:selector.
	"super().__setattr__ and __delattr__ that reach type's are the store and the
	delete themselves: the metaclass's own, which started this, is not asked."
	((method @env0:inClass == Object and: [recv @env0:isKindOf: Behavior]) and: [kwOk]) ifTrue: [
		(resolvedSel == #'__setattr__:_:' and: [nargs @env0:= 2]) ifTrue: [
			^ recv ___grailTypeSetattr___: (args @env0:at: 1) value: (args @env0:at: 2)].
		(resolvedSel == #'__delattr__:' and: [nargs @env0:= 1]) ifTrue: [
			^ recv ___grailTypeDelattr___: (args @env0:at: 1)]].
	"Any other special method of type's asks the metaclass, which made this call."
	(method @env0:inClass ___grailIsPythonClass___ @env0:not
		and: [recv ___grailMetaclassDefaultNeeds___: selector @env0:asSymbol]) ifTrue: [
			^ recv ___grailMetaclassDefault___: selector @env0:asSymbol
				do: [self value: positional value: kwargs]].
	(resolvedSel @env0:asString @env0:endsWith: ':kw:') ifTrue: [
		"The keyword form of a def with fixed parameters is no body: it sends the
		name to recv, and recv's class has the override making this call."
		(method @env0:argsAndTemps @env0:first) == #'___pos___' ifTrue: [
			^ UnboundMethod @env0:new ___callKeywordForm___: method on: recv args: args kw: kwargs].
		^ recv @env0:with: args with: kwargs performMethod: method
	].
	"Fixed-arity parent: pick the primitive variant matching the
	call-site positional count."
	nargs @env0:= 0 ifTrue: [^ recv @env0:performMethod: method].
	nargs @env0:= 1 ifTrue: [
		^ recv @env0:with: (args @env0:at: 1) performMethod: method].
	nargs @env0:= 2 ifTrue: [
		^ recv
			@env0:with: (args @env0:at: 1)
			with: (args @env0:at: 2)
			performMethod: method].
	nargs @env0:= 3 ifTrue: [
		^ recv
			@env0:with: (args @env0:at: 1)
			with: (args @env0:at: 2)
			with: (args @env0:at: 3)
			performMethod: method].
	nargs @env0:= 4 ifTrue: [
		^ recv
			@env0:with: (args @env0:at: 1)
			with: (args @env0:at: 2)
			with: (args @env0:at: 3)
			with: (args @env0:at: 4)
			performMethod: method].
	"5+ args: no performMethod primitive variant.  A send of the name would
	find recv's own override, the method making this very call, and recurse."
	^ UnboundMethod @env0:new ___performMethod___: method on: recv args: args

]

Extension { #name : 'BoundMethod' }

{ #category : 'Grail-Attribute Access' }
BoundMethod class >> ___callableTypeNamed___: aTypeName [
	"The class _types gives CPython's type name (FunctionType, MethodType,
	BuiltinFunctionType and the descriptor types -- see
	___callableTypeAttributeFor___:), or nil when it cannot supply it: early in a
	session, or while its own body runs (importlib class >>
	___typesAttribute___:)."

	^ importlib ___typesAttribute___: (self @env0:___callableTypeAttributeFor___: aTypeName)

]

{ #category : 'Grail-Instance Creation' }
BoundMethod class >> ___clsFirstNewOf___: aType [
	"``X.__new__'' for a built-in type X that ___clsFirstTypeFor___: answered:
	every call reaches Object class >> ___newWithClsFirst___:kw:.  One handle
	per type and session, as CPython has one object: ``S.__new__ is
	list.__new__''."

	| cache |
	cache := SessionTemps @env0:current
		@env0:at: #'GrailClsFirstNew'
		ifAbsentPut: [IdentityKeyValueDictionary @env0:new].
	^ (cache @env0:at: aType otherwise: nil) @env0:ifNil: [ | handle |
		handle := self receiver: aType selector: #'__new__' everyCallTo: #'___newWithClsFirst___:kw:'.
		cache @env0:at: aType put: handle.
		handle]

]

{ #category : 'Grail-Instance Creation' }
BoundMethod class >> ___excNewOwnerFor___: aClass [
	"The class whose __new__ an exception class aClass reads: aClass or the
	nearest class above it that ___excNewOwners___ names, and BaseException
	for anything that reaches it.  Keyed by the class itself, not its name, so
	a Python ``class ValueError(Exception)'' elsewhere is no owner."

	| owners c |
	owners := self ___excNewOwners___.
	c := aClass.
	[c ~~ nil and: [c ~~ BaseException]] @env0:whileTrue: [
		((owners @env0:includes: c @env0:name)
			and: [(Python @env0:at: c @env0:name otherwise: nil) == c])
				ifTrue: [^ c].
		c := c @env0:superclass].
	^ BaseException

]

{ #category : 'Grail-Instance Creation' }
BoundMethod class >> ___excNewOwners___ [
	"The built-in exceptions whose __dict__ holds a __new__ of their own in
	CPython 3.14: ``[t.__name__ for t in vars(builtins).values() if
	isinstance(t, type) and issubclass(t, BaseException) and '__new__' in
	vars(t)]''.  The rest -- KeyError, AttributeError, the OSError subclasses,
	ImportError, NameError, SyntaxError, StopIteration, SystemExit,
	ExceptionGroup and their kin -- inherit their base's, as does every
	exception a module or a Python class statement makes."

	^ #(#ArithmeticError #AssertionError #BaseException #BaseExceptionGroup
		#BufferError #BytesWarning #DeprecationWarning #EOFError #EncodingWarning
		#Exception #FloatingPointError #FutureWarning #GeneratorExit
		#ImportWarning #IndexError #KeyboardInterrupt #LookupError #MemoryError
		#NotImplementedError #OSError #OverflowError #PendingDeprecationWarning
		#PythonFinalizationError #RecursionError #ReferenceError
		#ResourceWarning #RuntimeError #RuntimeWarning #StopAsyncIteration
		#SyntaxWarning #SystemError #TypeError #UnicodeDecodeError
		#UnicodeEncodeError #UnicodeError #UnicodeTranslateError
		#UnicodeWarning #UserWarning #ValueError #Warning #ZeroDivisionError)

]

{ #category : 'Grail-Instance Creation' }
BoundMethod class >> ___excStaticNewFor___: aClass [
	"``Exc.__new__'' for an exception class no Python code on whose chain
	defines __new__: the __new__ of the nearest built-in exception that has
	one of its own (___excNewOwners___), one object per session.

	CPython's ``KeyError.__new__'' IS ``LookupError.__new__'': KeyError's type
	leaves tp_new to its base, so its __dict__ has no __new__, and the read
	finds LookupError's.  Grail answered a new handle bound to the class read
	on every read, so ``ValueError.__new__ is ValueError.__new__'' was False
	and KeyError's named KeyError (#3118).  Sound to bind the owner instead,
	as ___forAttrRead___:selector: binds object: BaseException class >>
	___excStaticNew:kw: builds from its cls argument, never its receiver."

	| owner cache handle |
	owner := self ___excNewOwnerFor___: aClass.
	cache := SessionTemps @env0:current
		@env0:at: #'GrailExcStaticNew'
		ifAbsentPut: [IdentityKeyValueDictionary @env0:new].
	handle := cache @env0:at: owner otherwise: nil.
	handle == nil ifTrue: [
		handle := self @env0:new @env0:_setStaticExceptionNewOn: owner.
		cache @env0:at: owner put: handle].
	^ handle

]

{ #category : 'Grail-Instance Creation' }
BoundMethod class >> ___forAttrRead___: aReceiver selector: aSymbol [
	"receiver:selector:, as object >> ___pyAttrLoad___'s generic method wrap
	asks for it -- except for a CLASS reading an INHERITED ``__new__'', which
	answers object.__new__ itself.

	CPython's __new__ is a staticmethod, so ``A.__new__'' for a class that does
	not define one IS ``object.__new__'': the same object, compared with
	``is''.  PEP 702's @deprecated decides how to forward construction that
	way -- ``if original_new is not object.__new__'' -- and Grail's
	per-receiver handle took the other branch, calling ``A.__new__(A, 42)''
	where CPython raises ``A() takes no arguments'' (test_warnings
	DeprecatedTests.test_class).

	Sound because object's own __new__ implementations never consult their
	receiver: each allocates from its ``cls'' argument.  So the redirect is
	taken only when EVERY spelling of the __new__ family the class side can
	reach is object's -- a class, Python or built-in, that defines any
	__new__ of its own keeps a handle bound to itself, exactly as before."

	| objectMeta fromObject |
	(aSymbol == #'__new__' and: [aReceiver @env0:isKindOf: Behavior]) ifFalse: [
		"__class_getitem__ and __init_subclass__ are class methods without being
		decorated (type_new_classmethod): read from an instance they have its
		class bound (#4030)."
		(((aSymbol == #'__class_getitem__') or: [aSymbol == #'__init_subclass__'])
			and: [(aReceiver @env0:isKindOf: Behavior) not
			and: [aReceiver @env0:class ___grailIsPythonClass___]])
				ifTrue: [^ aReceiver @env0:class ___pyAttrLoad___: aSymbol].
		^ self receiver: aReceiver selector: aSymbol].
	aReceiver == object ifTrue: [^ self receiver: aReceiver selector: aSymbol].
	"A BUILT-IN EXCEPTION'S __new__ takes the class to build first, as every
	__new__ does in CPython; the class-side ``__new__:'' family it would
	otherwise bind is the class-call CONSTRUCTOR.  Unless Python code on the
	chain defines its own __new__, which is then what the read answers."
	(((aReceiver == BaseException) or: [aReceiver @env0:inheritsFrom: BaseException])
		and: [(aReceiver ___pythonClassDefines: #'__new__') not])
			ifTrue: [^ self ___excStaticNewFor___: aReceiver].
	"A MODULE CLASS'S __new__ likewise: its ``__new__:'' family is the class-call
	constructor, whose argument is the module's NAME, so ``M.__new__(M)'' named
	the module after the class.  module class >> ___moduleStaticNew:kw: takes
	cls first and only allocates."
	(((aReceiver == module) or: [aReceiver @env0:inheritsFrom: module])
		and: [(aReceiver ___pythonClassDefines: #'__new__') not])
			ifTrue: [^ self ___moduleStaticNew___].
	"io.TextIOWrapper's likewise: its ``__new__:'' family is the class-call
	constructor, whose argument is the BUFFER.  TextIOWrapper class >>
	___textStaticNew:kw: takes cls first and only allocates."
	(aReceiver == TextIOWrapper
		and: [(aReceiver ___pythonClassDefines: #'__new__') not])
			ifTrue: [^ self ___textIOStaticNew___].
	"list, set, dict, bytearray, weakref.ref, property and the rest of the types
	whose ``__new__:'' family is the constructor (Object class >>
	___clsFirstTypeFor___:)."
	((aReceiver ___pythonClassDefines: #'__new__') not) ifTrue: [ | type |
		type := aReceiver ___clsFirstTypeFor___: aReceiver.
		type == nil ifFalse: [^ self ___clsFirstNewOf___: type]].
	"A built-in CPython writes in Python with no __new__ reads object's, even
	when its native class side reaches a constructor (Object class >>
	___grailReadsObjectNew___)."
	(aReceiver ___grailReadsObjectNew___
		and: [(aReceiver ___pythonClassDefines: #'__new__') not])
			ifTrue: [^ self receiver: object selector: aSymbol].
	objectMeta := object @env0:class.
	fromObject := false.
	#(#'__new__' #'__new__:' #'__new__:_:' #'__new__:_:_:' #'__new__:_:_:_:'
	  #'__new__:_:_:_:_:' #'__new__:_:_:_:_:_:' #'___new__:kw:') @env0:do: [:sel |
		| owner |
		owner := aReceiver @env0:class
			@env0:whichClassIncludesSelector: sel environmentId: 1.
		owner == objectMeta
			ifTrue: [fromObject := true]
			ifFalse: [owner @env0:isNil ifFalse: [
				^ self receiver: aReceiver selector: aSymbol]]].
	"...and at least one of them must BE object's: a class reaching __new__
	some other way is not inheriting object's."
	fromObject ifFalse: [^ self receiver: aReceiver selector: aSymbol].
	^ self receiver: object selector: aSymbol

]

{ #category : 'Grail-Serialization' }
BoundMethod class >> ___getattrReductionOf___: anObject name: aName [
	"``(getattr, (anObject, aName))'' -- the reduction CPython gives a method
	descriptor, a slot wrapper, a method-wrapper, a builtin bound to an object
	or class, and a bound method (#3093).  copy and pickle both rebuild the
	method by reading the attribute again, so neither has to construct one.

	``getattr'' is read from the builtins MODULE INSTANCE, which answers the
	object Python code sees under that name and which pickle saves by
	reference as builtins.getattr (Enum >> ___grailReduceExByEnumName___: does the
	same)."

	^ tuple @env0:withAll: {
		builtins @env1:instance @env1:___pyAttrLoad___: #'getattr'.
		tuple @env0:withAll: { anObject. aName } }

]

{ #category : 'Grail-Dynamic Rebinding' }
BoundMethod class >> ___grailOriginalAt___: aShadowSelector in: aClass before: aGeneration [
	"The selector of the method that a handle stamped aGeneration, which predates
	the pin on aClass, was taken from.

	The shadow a self-send dispatcher falls through to -- unless the class has
	lost a method of the name since the handle was taken, by ``del'' or with the
	base it came from.  That one was set aside (importlib ___setAside___:of:)
	and the shadow, if there is one, is a later method's."

	| pinnedAt |
	pinnedAt := self ___grailPinnedAt___: aShadowSelector in: aClass.
	pinnedAt == nil ifTrue: [^ aShadowSelector].
	(aGeneration ~~ nil and: [aGeneration @env0:>= pinnedAt
		and: [aGeneration @env0:<= self ___grailPinGeneration___]])
			ifTrue: [^ aShadowSelector].
	^ ('___grailOrig_' @env0:, aShadowSelector @env0:asString) @env0:asSymbol

]

{ #category : 'Grail-Dynamic Rebinding' }
BoundMethod class >> ___grailPinDispatched___: aSelector in: aClass [
	"Record that aSelector has a ``___grailOrig_'' shadow on aClass, so a
	BoundMethod handed out before the change still reaches the original.

	PER CLASS: the generation is kept per (selector, class), and a reader
	compares a handle's stamp with the pin of the class whose shadow it would
	run.  One generation per selector let a pin on any class re-date every
	capture of that selector on every other (___pinnedSelectorFor___:receiver:).

	PER SESSION.  A pin goes with a shadow, and the shadows are transient
	session methods (Behavior >> ___compileSessionMethod:category:), so the
	pins must die with the session too.  They lived in two class variables,
	which ``never committed'' did not make true: assigning one wrote the
	class's variable association and its dictionary, three persistent objects
	on every patch (measured) that a committing session would have kept, and
	that two patching sessions conflicted on.

	The readers stay as cheap as a class-variable read, which is what the
	per-call path needs (a SessionTemps probe there was measured at 118% of a
	whole Python call): the first pin of a session installs session-method
	copies of them that read the pin holder's associations as literals
	(___grailSessionPinHolder___).  A session that never patches runs the
	persistent readers, whose class variables are now never set -- nothing is
	pinned, at the cost of one nil test."

	| holder gen pins byClass |
	PyKnownCall @env0:forgetAll.
	holder := self ___grailSessionPinHolder___.
	gen := (holder @env0:at: #'___grailSessionPinGeneration___') @env0:+ 1.
	holder @env0:at: #'___grailSessionPinGeneration___' put: gen.
	"The generation the pin happened at.  A BoundMethod stamped with an EARLIER
	one predates the change and redirects; one stamped later was looked up
	afterwards and must see the change."
	pins := holder @env0:at: #'___grailSessionPins___'.
	byClass := pins @env0:at: aSelector @env0:asSymbol otherwise: nil.
	byClass == nil ifTrue: [
		byClass := IdentityKeyValueDictionary @env0:new.
		pins @env0:at: aSelector @env0:asSymbol put: byClass].
	byClass @env0:at: aClass put: gen.
	"The handles ``Cls.m'' already answers stay: a dispatcher hides no method
	from a read off the class, and a later handle runs the same original
	(UnboundMethod >> ___grailPinnedMethodFor___:receiver:).  CPython's
	``Cls.m'' is one function before and after ``c.m = f'' (#3817)."
	^ aSelector

]

{ #category : 'Grail-Dynamic Rebinding' }
BoundMethod class >> ___grailPinGeneration___ [
	"The current pin generation, for stamping a handle at construction.  nil
	until something is pinned, which reads as ``older than every pin''."

	^ GrailPinGeneration

]

{ #category : 'Grail-Dynamic Rebinding' }
BoundMethod class >> ___grailPinnedAt___: aSelector [
	"The generation aSelector was most recently pinned at, on any class, or nil
	when it was never pinned."

	| pins latest |
	GrailPinnedSelectors == nil ifTrue: [^ nil].
	pins := GrailPinnedSelectors @env0:at: aSelector otherwise: nil.
	pins == nil ifTrue: [^ nil].
	pins @env0:do: [:g | (latest == nil or: [g @env0:> latest]) ifTrue: [latest := g]].
	^ latest

]

{ #category : 'Grail-Dynamic Rebinding' }
BoundMethod class >> ___grailPinnedAt___: aSelector in: aClass [
	"The generation aSelector was pinned at ON aClass -- the class owning its
	``___grailOrig_'' shadow -- or nil.  For UnboundMethod, which carries the
	same stamp and needs the same answer but cannot see this class's class
	variables."

	| pins |
	GrailPinnedSelectors == nil ifTrue: [^ nil].
	pins := GrailPinnedSelectors @env0:at: aSelector otherwise: nil.
	pins == nil ifTrue: [^ nil].
	^ pins @env0:at: aClass otherwise: nil

]

{ #category : 'Grail-Dynamic Rebinding' }
BoundMethod class >> ___grailPinSelector___: aSelector in: aClass [
	"___grailPinDispatched___:in:, for a method that is gone or replaced: also
	EVICT THE INTERNED UNBOUND HANDLES for this selector, aClass's and its
	subclasses'.  ``Cls.m'' is interned per (class, selector), so without this
	there is only ever ONE handle and the generation stamp cannot separate a
	capture taken before the change from a lookup made after it -- the
	pre-change object would simply be handed back, still carrying its old stamp,
	and a fresh ``Cls.m'' would wrongly resolve to the shadow."

	self ___grailPinDispatched___: aSelector in: aClass.
	UnboundMethod ___grailForgetInterned___: aSelector @env0:asSymbol in: aClass.
	^ aSelector

]

{ #category : 'Grail-Dynamic Rebinding' }
BoundMethod class >> ___grailSessionPinHolder___ [
	"This session's pins: a SymbolDictionary binding ___grailSessionPins___
	(selector -> the generation it was pinned at) and
	___grailSessionPinGeneration___.  Created by the session's first pin,
	which also installs the session-method readers that consult it -- each is
	its persistent twin with the class-variable names replaced, compiled
	against this holder so the names resolve to its associations."

	| temps holder |
	temps := SessionTemps @env0:current.
	holder := temps @env0:at: #'GrailPinHolder' otherwise: nil.
	holder == nil ifFalse: [^ holder].
	holder := SymbolDictionary @env0:new.
	holder @env0:at: #'___grailSessionPins___' put: IdentityKeyValueDictionary @env0:new.
	"THE FIRST GENERATION IS THE CLOCK, not 0.  A stamp outlives the session
	that made it: a handle a decorator captured while a module was being
	deployed is COMMITTED inside the wrapper, and a later session that binds
	the module replays the store -- dispatcher, shadow, pin -- under ITS OWN
	generations.  Counting from 0 in every session made that comparison
	meaningless: the deploy session had pinned hundreds of selectors before
	typing's ``@_tp_cache def __getitem_inner__'' captured its handle, the
	binding session's replayed pin came out lower, the capture read as a
	lookup made AFTER the pin and ran the dispatcher, whose override is the
	wrapper holding that capture -- a stack overflow on the first
	``Callable[[], bytes]'' (werkzeug's ClosingIterator) in every session
	after a fresh deploy.  Milliseconds shifted 20 bits leave a million pins
	per millisecond before one session's counter reaches the next one's
	start, and stay a SmallInteger for decades; so a stamp from any earlier
	session is below every pin of this one, and redirects.  The readers
	treat a stamp ABOVE this session's current generation (one committed by
	a session that started later) as foreign too."
	holder @env0:at: #'___grailSessionPinGeneration___'
		put: (System @env0:_timeMs @env0:- 1767225600000) @env0:* 1048576.
	temps @env0:at: #'GrailPinHolder' put: holder.
	{ { self @env0:class. #'___grailPinGeneration___'. 1 }.
	  { self @env0:class. #'___grailPinnedAt___:'. 1 }.
	  { self @env0:class. #'___grailPinnedAt___:in:'. 1 }.
	  { self. #'___pinnedSelectorFor___:receiver:'. 1 }.
	  { self. #'_setReceiver:selector:'. 0 } } @env0:do: [:each | | cls sel env src |
		cls := each @env0:at: 1.
		sel := each @env0:at: 2.
		env := each @env0:at: 3.
		src := cls @env0:sourceCodeAt: sel environmentId: env.
		src := (src @env0:copyReplaceAll: 'GrailPinnedSelectors' with: '___grailSessionPins___')
			@env0:copyReplaceAll: 'GrailPinGeneration' with: '___grailSessionPinGeneration___'.
		cls ___compileSessionMethod: src
			category: (cls @env0:categoryOfSelector: sel environmentId: env)
			scope: holder
			environmentId: env].
	^ holder

]

{ #category : 'Grail-Dynamic Rebinding' }
BoundMethod class >> ___grailShadowHolder___: aShadowSelector from: aClass [
	"The first class from aClass up whose OWN env-1 dictionary holds
	aShadowSelector -- a ``___grailOrig_'' shadow -- or the shadow's own shadow, a
	method set aside (importlib ___setAside___:of:); or nil.

	The pins and the dispatcher are recorded against that class.
	whichClassIncludesSelector: answered it while every shadow was compiled
	or generated for the class holding it; since P2.3b an IR shadow is the
	DEFINER's method shared under the shadow key, on a subclass too, and that
	primitive answers a method's inClass.  Asked only for a pinned selector.

	nil when a class with a method of its own comes first: what that class
	answers is not what was pinned above it.  ``f = o.m'', where o's class
	overrides m, ran the BASE's m once the base's had been patched."

	| c original |
	original := (aShadowSelector @env0:asString @env0:copyFrom: 14
		to: aShadowSelector @env0:size) @env0:asSymbol.
	c := aClass.
	[c ~~ nil] whileTrue: [
		(c @env0:includesSelector: aShadowSelector environmentId: 1) ifTrue: [^ c].
		((self ___grailPinnedAt___: aShadowSelector in: c) ~~ nil
			and: [c @env0:includesSelector:
				('___grailOrig_' @env0:, aShadowSelector @env0:asString) @env0:asSymbol
				environmentId: 1]) ifTrue: [^ c].
		(c @env0:includesSelector: original environmentId: 1) ifTrue: [^ nil].
		c := c @env0:superclass].
	^ nil

]

{ #category : 'Grail-Instance creation' }
BoundMethod class >> ___internedFor___: aReceiver selector: aSymbol [
	"The session-cached handle for (aReceiver, aSymbol), minting it on first
	ask.  Keyed by receiver IDENTITY, in SessionTemps: each session mints its
	own handles, including for a DEPLOYED (committed, shared) module instance,
	so answering a function attribute never writes a COMMITTED module (issue
	#851; module >> ___mayCacheFunctionHandles___).

	A MODULE's miss first takes the handle its build recorded, if there is
	one (importlib >> ___recordedFunctionHandleOf___:selector:): that handle
	is committed, and it is the one any module built against this one holds,
	so ``os.path.exists is genericpath.exists'' holds in every session, not
	only the one that built them (#3033).  The record is only peeked, so the
	miss still writes nothing but SessionTemps.

	A @staticmethod that a class inherits reads as its definer's handle, which is
	kept under the definer alone: the class may be given other bases."

	| tbl per inst |
	tbl := SessionTemps @env0:current
		@env0:at: #'GrailBoundMethodCache'
		ifAbsentPut: [IdentityKeyValueDictionary @env0:new].
	per := tbl @env0:at: aReceiver ifAbsentPut: [KeyValueDictionary @env0:new].
	inst := per @env0:at: aSymbol otherwise: nil.
	inst == nil ifFalse: [^ inst].
	(aReceiver @env0:isKindOf: Behavior)
		ifTrue: [
			inst := self ___staticHandleOf___: aReceiver selector: aSymbol.
			inst == nil ifFalse: [^ inst]]
		ifFalse: [inst := importlib @env0:___recordedFunctionHandleOf___: aReceiver selector: aSymbol].
	inst == nil ifTrue: [
		inst := self @env0:new.
		inst @env0:_setReceiver: aReceiver selector: aSymbol.
		(aSymbol == #'__new__' and: [self ___isStaticNewType___: aReceiver])
			ifTrue: [inst @env0:_setStaticNew].
		(aSymbol == #'__new__' and: [aReceiver == object])
			ifTrue: [inst @env0:_setObjectNew]].
	per @env0:at: aSymbol put: inst.
	^ inst

]

{ #category : 'Grail-Instance creation' }
BoundMethod class >> ___internsReceiver___: aReceiver [
	"Is aReceiver one of the identity-stable kinds -- a module instance or a
	class?  Those are the receivers whose attribute reads CPython answers with
	one object per name."

	| mcls |
	(aReceiver @env0:isKindOf: Behavior) ifTrue: [^ true].
	mcls := Python @env0:at: #module otherwise: nil.
	^ mcls @env0:notNil and: [aReceiver @env0:isKindOf: mcls]

]

{ #category : 'Grail-Instance creation' }
BoundMethod class >> ___internTypeSingleton: aReceiver [
	"Return the session-cached canonical ``type'' BoundMethod for the builtins
	instance ``aReceiver'', minting it once per session (module instances are
	session-local, so re-mint when the cached receiver no longer matches)."

	| st cached |
	st := SessionTemps @env0:current.
	cached := st @env0:at: #'GrailTypeBuiltin' otherwise: nil.
	(cached @env0:notNil and: [cached @env0:receiver == aReceiver]) ifTrue: [^ cached].
	cached := self @env0:new.
	cached @env0:_setReceiver: aReceiver selector: #'type'.
	st @env0:at: #'GrailTypeBuiltin' put: cached.
	^ cached

]

{ #category : 'Grail-Instance Creation' }
BoundMethod class >> ___isStaticNewType___: aClass [
	"Is aClass one of the built-in value types whose class-side ``__new__:'' is
	the class-call CONSTRUCTOR, so that ``X.__new__(cls)'' with nothing but the
	class needs an entry of its own (Object class >> ___staticNewOf___:)?"

	^ aClass == Unicode7 or: [aClass == ByteArray or: [aClass == bytearray
		or: [aClass == Integer or: [aClass == Float or: [aClass == complex
		or: [aClass == OrderedCollection or: [aClass == tuple
		or: [aClass == PyDict or: [aClass == set or: [aClass == frozenset]]]]]]]]]]

]

{ #category : 'Grail-Instance Creation' }
BoundMethod class >> ___moduleStaticNew___ [
	"``ModuleType.__new__'', as every module class reads it when no Python class
	on its chain defines its own: bound to ``module'', every call reaching module
	class >> ___moduleStaticNew:kw:, cls first.  One handle per session, because
	CPython's is one object -- ``M.__new__ is ModuleType.__new__'' holds there, and
	``MT.__new__ is MT.__new__'' held here before this handle replaced the
	interned (receiver, selector) one."

	| st h |
	st := SessionTemps @env0:current.
	h := st @env0:at: #'GrailModuleStaticNew' otherwise: nil.
	h == nil ifTrue: [
		h := self receiver: module selector: #'__new__' everyCallTo: #'___moduleStaticNew:kw:'.
		st @env0:at: #'GrailModuleStaticNew' put: h].
	^ h

]

{ #category : 'Grail-Instance Creation' }
BoundMethod class >> ___mutableNewTypeOf___: aClass [
	"list, set, dict or bytearray when aClass is one of them or a Python subtype
	of one, else nil.  Their __new__ ignores every argument after cls."

	| type |
	(aClass @env0:isKindOf: Behavior) ifFalse: [^ nil].
	type := (self ___isStaticNewType___: aClass)
		ifTrue: [aClass]
		ifFalse: [(importlib @env0:___visibleMroOf___: aClass)
			@env0:detect: [:each | self ___isStaticNewType___: each] ifNone: [nil]].
	^ (type == OrderedCollection or: [type == set or: [type == PyDict or: [type == bytearray]]])
		ifTrue: [type] ifFalse: [nil]

]

{ #category : 'Grail-Printing' }
BoundMethod class >> ___nativeMethodRepr___: aKind name: aName receiver: aReceiver [
	"CPython's repr of a NATIVE method bound to an instance or a class, by its
	type aKind: ``<method-wrapper '__lt__' of int object at 0x...>'' for a
	slot, and ``<built-in method add of set object at 0x...>'' for the rest.
	The type named is the receiver's (Py_TYPE, so ``of type object'' or ``of
	EnumType object'' for a class), read by the attribute protocol, which
	every metaclass answers; the address is the receiver's, as CPython prints
	it.  BoundMethod >> __repr__ and MethodBinding >> __repr__ both print this
	form.  A C extension's type is named by its tp_name, ``numpy.int64''."

	| type |
	type := builtins @env1:instance @env1:type: aReceiver.
	^ ((aKind @env0:= 'method-wrapper'
			ifTrue: ['<method-wrapper ''' @env0:, aName @env0:asString @env0:, '''']
			ifFalse: ['<built-in method ' @env0:, aName @env0:asString])
		@env0:, ' of ' @env0:, ((type @env0:isKindOf: ShimForeignObject)
			ifTrue: [type @env0:typeName]
			ifFalse: [type @env1:___pyAttrLoad___: #'__name__']) @env0:asString
		@env0:, ' object at 0x'
		@env0:, (aReceiver ___pyId___ @env0:printStringRadix: 16) @env0:asLowercase
		@env0:, '>') @env0:asUnicodeString

]

{ #category : 'Grail-Instance Creation' }
BoundMethod class >> ___new__: positional kw: kwargs [
	positional @env0:isEmpty ifTrue: [^ self __new__].
	^ TypeError ___signal___: 'function() argument ''code'' must be code, not '
		@env0:, (positional @env0:size @env0:> 1
			ifTrue: [(positional @env0:at: 2) ___pyTypeNameForError___]
			ifFalse: ['nothing'])

]

{ #category : 'Grail-Instance Creation' }
BoundMethod class >> ___staticHandleOf___: aClass selector: aSymbol [
	"The handle of the @staticmethod aSymbol that aClass inherits: its
	definer's own, for ``S.s is B.s'' (#3817).  nil when aClass defines it, or it
	is a @classmethod, which binds to the class it is read from."

	| definer names |
	(aClass @env0:isMeta or: [(aClass @env0:whichClassIncludesSelector: #'___pyDefinedClass___'
			environmentId: 1) == nil]) ifTrue: [^ nil].
	"By who holds the method, not by who defined one: a ``del'' leaves the
	definer's tables as they were."
	definer := UnboundMethod definerOf: aClass @env0:class
		family: (importlib @env0:___pythonNameFamilyOf___: aSymbol) selector: aSymbol.
	definer @env0:isMeta ifFalse: [^ nil].
	definer := definer @env0:thisClass.
	definer == aClass ifTrue: [^ nil].
	names := importlib @env0:___ownMethodTable___: #'___staticMethodNames___' of: definer.
	^ (names ~~ nil and: [names @env0:includes: aSymbol])
		ifTrue: [self ___internedFor___: definer selector: aSymbol]
		ifFalse: [nil]

]

{ #category : 'Grail-Instance creation' }
BoundMethod class >> ___staticNewTypeOf___: aClass under: anOwner [
	"The built-in value type (___isStaticNewType___:) aClass is a Python
	subtype of, when anOwner -- the class whose ``__new__'' super() found --
	is that type, the kernel class it inherits its constructor from, or the
	class its subclasses are built on.  nil otherwise."

	| type |
	(aClass @env0:isKindOf: Behavior) ifFalse: [^ nil].
	type := (importlib @env0:___visibleMroOf___: aClass)
		@env0:detect: [:each | self ___isStaticNewType___: each] ifNone: [nil].
	type == nil ifTrue: [^ nil].
	^ (type == anOwner or: [(type @env0:inheritsFrom: anOwner)
			or: [anOwner == AbstractPyFloat or: [anOwner == AbstractPyInt]]])
		ifTrue: [type] ifFalse: [nil]

]

{ #category : 'Grail-Instance Creation' }
BoundMethod class >> ___textIOStaticNew___ [
	"``io.TextIOWrapper.__new__'', bound to TextIOWrapper, every call reaching
	TextIOWrapper class >> ___textStaticNew:kw:, cls first.  One handle per
	session, as ___moduleStaticNew___ is."

	| st h |
	st := SessionTemps @env0:current.
	h := st @env0:at: #'GrailTextIOStaticNew' otherwise: nil.
	h == nil ifTrue: [
		h := self receiver: TextIOWrapper selector: #'__new__' everyCallTo: #'___textStaticNew:kw:'.
		st @env0:at: #'GrailTextIOStaticNew' put: h].
	^ h

]

{ #category : 'Grail-Reflection' }
BoundMethod class >> __module__ [
	"'builtins', the module of every type this class stands for: function,
	method, builtin_function_or_method and method-wrapper.

	Class-side for the reason MethodBinding class >> __module__ is: reading
	__module__ on the CLASS found the instance-side BoundMethod >> __module__
	and wrapped it as an UnboundMethod, so no module string came back.
	UnboundMethod >> ___isBuiltinTypeMethod___ asks for exactly that string, and
	without it every method BoundMethod implements read as a Python def's: a
	function's or a bound method's own slots -- ``f.__call__'', ``f.__get__'',
	``sorted.__call__'', ``C().m.__repr__'' -- were type ``method'' and
	inspect.ismethod answered True for them, where CPython's are
	method-wrappers (#2633)."

	^ 'builtins'

]

{ #category : 'Grail-Instance Creation' }
BoundMethod class >> __new__ [
	"``f.__new__()'' -- a function's type is ``function'', whose __new__ needs
	a code object and globals.  typing's TypedDict and NamedTuple are
	functions, and test_typing calls ``TypedDict.__new__()'' expecting
	CPython's TypeError; the inherited object.__new__ allocated from nil
	instead.  Python code cannot build a Grail function this way, so every
	arity refuses; Grail's own code makes BoundMethods with Smalltalk #new."

	^ TypeError ___signal___: 'function.__new__(): not enough arguments'

]

{ #category : 'Grail-Instance Creation' }
BoundMethod class >> __new__: cls [
	^ TypeError ___signal___: 'function() missing required argument ''code'' (pos 1)'

]

{ #category : 'Grail-Instance Creation' }
BoundMethod class >> receiver: aReceiver selector: aSymbol [
	"Create a BoundMethod that, when called, will send `aSymbol` to
	`aReceiver` with the call''s arguments. Precomputes arity-resolved
	selectors for fast dispatch.

	The Python ``type'' builtin, referenced as a value, must be an
	identity-stable singleton so ``type is type'' and ``type(cls) is type''
	hold (the latter is what ``builtins>>type:'' returns for a class).  A
	module instance is session-local, so intern the (builtins-instance, #type)
	BoundMethod in SessionTemps.  The guard is a single identity compare on the
	hot path; the lookup + intern only run for the #type selector."

	| inst |
	"A MODULE or CLASS receiver is interned per (receiver, selector), so
	``min is min'' and ``builtins.len is builtins.len'' hold.  CPython's
	builtins are single objects living in the builtins module, and callers
	compare them with ``is'': functools' test_subclass_optimization asserts
	``partial(partial(min, 2), 1).func is min'', and pickle can only save a
	callable by reference if the name resolves back to the same object.

	An INSTANCE receiver is deliberately NOT interned.  CPython creates a fresh
	bound method per attribute read, so ``obj.meth is obj.meth'' is False there
	too -- caching would be the wrong answer as well as unbounded, since the key
	would retain every receiver ever asked for a method.  Modules and classes
	are finite and long-lived, so interning those is bounded.

	This generalises what used to be a special case for ``type'' alone (needed
	so ``type is type'' held); the singleton helper now routes through here."

	(self ___internsReceiver___: aReceiver) ifTrue: [
		^ self ___internedFor___: aReceiver selector: aSymbol].
	inst := self @env0:new.
	inst @env0:_setReceiver: aReceiver selector: aSymbol.
	^ inst

]

{ #category : 'Grail-Instance Creation' }
BoundMethod class >> receiver: aReceiver selector: aSymbol definingClass: aClass [
	"As receiver:selector:, but also record the defining class so a
	receiver-LESS (unbound) reference can still invoke its method
	staticmethod-style when the popped receiver does not implement the
	selector.  Emitted by NameAst for a class-body plain-def sibling referenced
	as a value; see BoundMethod>>definingClass and value:value:."

	| inst |
	inst := self @env0:new.
	inst @env0:_setReceiver: aReceiver selector: aSymbol.
	inst @env0:_setDefiningClass: aClass.
	^ inst

]

{ #category : 'Grail-Instance Creation' }
BoundMethod class >> receiver: aReceiver selector: aSymbol everyCallTo: aVarargsSelector [
	"A callable that reads as aSymbol bound to aReceiver and sends every call,
	whatever its arguments, to aVarargsSelector -- for a built-in whose
	argument checks are its own, when aReceiver also answers a fixed-arity
	selector of the same name that is not the call (sys's ``excepthook''
	accessor beside sys.excepthook)."

	^ self @env0:new @env0:_setReceiver: aReceiver selector: aSymbol everyCallTo: aVarargsSelector

]

{ #category : 'Grail-Annotations' }
BoundMethod >> ___annotationsCacheName___ [
	"The name this function's compiled annotations are cached under, beside
	___annotationsCacheOwner___ (BoundMethod class >>
	___annotationsCacheFor___:create:)."

	^ selector @env0:asString

]

{ #category : 'Grail-Annotations' }
BoundMethod >> ___annotationsCacheOwner___ [
	"What a function with NOTHING annotated is cached under, with its name: the
	module of a module function, the class a method is read through, or nil for
	a handle bound to nothing -- the places ___compiledAnnotations___ reads."

	receiver == nil ifTrue: [^ definingClass].
	(receiver @env0:isKindOf: module) ifTrue: [^ receiver].
	^ self ___metadataClass___

]

{ #category : 'Grail-Annotations' }
BoundMethod >> ___annotationsCacheToken___ [
	"The annotate object this function's compiled annotations come from, or nil
	(or None) when nothing is annotated -- what __annotate__ answers when nothing
	was assigned, and what ___compiledAnnotations___ calls.  Its identity keys
	the session's cache of the dict (BoundMethod class >>
	___annotationsCacheFor___:create:)."

	(receiver == nil and: [definingClass @env0:notNil]) ifTrue: [
		^ self ___internedAnnotateForClass___: definingClass name: selector @env0:asString].
	receiver == nil ifTrue: [^ nil].
	(receiver @env0:isKindOf: module) ifTrue: [
		^ receiver @env0:___functionAnnotateFor___: selector @env0:asString].
	^ self ___internedAnnotateForClass___: self ___metadataClass___
		name: selector @env0:asString

]

{ #category : 'Grail-Printing' }
BoundMethod >> ___boundMethodReprName___ [
	"The name a bound method's repr prints, read from its function as
	method_repr reads it (Objects/classobject.c): its __qualname__, else its
	__name__, else ``?'', each only when it is a str.  A function names the
	class that defines it; any other callable types.MethodType bound names
	itself, or nothing."

	| function |

	function := [self __func__] @env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	function @env0:isNil ifTrue: [
		^ [self __qualname__ @env0:asString] @env0:on: AbstractException do: [:ex | ex @env0:return: '?']].
	#(#'__qualname__' #'__name__') @env0:do: [:attribute | | name |
		name := [function @env1:___pyAttrLoad___: attribute]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
		(name @env0:notNil and: [name @env0:___isPyStr___]) ifTrue: [^ name @env0:asString]].
	^ '?'

]

{ #category : 'Grail-Python protocol' }
BoundMethod >> ___call__: positional kw: keywords [
	"``f.__call__(*args, **kw)'' for every arity but one, and with keywords:
	the call itself, as __call__: is."

	^ self ___pyCallValue___: positional kw: keywords

]

{ #category : 'Grail-Calling' }
BoundMethod >> ___callDeferringClassChange___: aReceiver positional: positional kw: kwargs [
	"UNUSED: nothing defers a class change since ___pyObjectSetClassOf:to:
	makes a refused one from a forked process (#2878).  Kept because a
	-PyEnv method cannot be removed yet (rowan/needs-newer-rowan.txt).

	``o.__setattr__('__class__', C)'', called with the class change it makes
	held back until the call returns (Object class >>
	___pyClassChangeOf:deferredDuring:).  Inside, o is self, and GemStone's
	changeClassTo: refuses an object that is self on the stack; here o is an
	argument.  It stored an attribute named __class__ (#2878)."

	^ object
		___pyClassChangeOf: aReceiver
		deferredDuring: [self value: positional value: kwargs]

]

{ #category : 'Grail-Python Names' }
BoundMethod >> ___classReceiverOwner___ [
	"The class that implements this method, bound to a CLASS receiver, or nil:
	a def on the receiver's PYTHON metaclass, which Grail's attribute load
	prefers to the kernel chain (``K.mm'', ``ABC.register''); else the nearest
	implementor on the class side (``Object class >> __init_subclass__'',
	``Behavior >> mro''); else the nearest on its metaclass's
	(``type >> __instancecheck__:'')."

	| onMeta |
	onMeta := (UnboundMethod
		definingClass: (builtins @env1:instance @env1:type: receiver)
		selector: selector) ___nearestImplementor___.
	(onMeta @env0:notNil and: [(UnboundMethod definingClass: onMeta selector: selector)
		___isPythonClass___: onMeta]) ifTrue: [^ onMeta].
	^ (UnboundMethod definingClass: receiver @env0:class selector: selector)
		___nearestImplementor___ @env0:ifNil: [onMeta]

]

{ #category : 'Grail-Private' }
BoundMethod >> ___classSideArityMessageFor___: aReceiver given: nGiven [
	"CPython's TypeError text for calling this class-side Python def --
	a @classmethod or @staticmethod -- with nGiven positional arguments it
	cannot take, or nil when that cannot be said exactly.

	Such a def, when its parameters are all plain and required, compiles to a
	single fixed-arity method and NO keyword forwarder, so the generated arity
	check that gives every other def CPython's message never runs, and the call
	reached value:value:'s generic ``takes a different number of arguments''
	(#1484).  The facts are all recorded: the signature table names the
	parameters (bound-shaped, so without cls; a parameterless staticmethod has
	no entry), ___staticMethodNames___ says which kind it is, and the
	fixed-arity method's class gives the qualified name.

	    C.cm() takes 2 positional arguments but 3 were given     (cls counted)
	    C.sm() takes 1 positional argument but 2 were given
	    C.cm() missing 1 required positional argument: 'a'

	nil -- leaving the generic message -- for anything else: no signature (a
	Smalltalk-native method), a parameter that is not plain positional, or no
	fixed-arity method of that arity on the class side."

	| cls sig names sel owner qname off accepted given |
	cls := (aReceiver @env0:isKindOf: Behavior)
		ifTrue: [aReceiver]
		ifFalse: [aReceiver @env0:class].
	sig := self ___methodSignatureForClass___: cls name: selector @env0:asString.
	"The table holds only defs that declare a parameter, and a classmethod
	always declares cls -- so a recorded @staticmethod with no entry is one
	with no parameters at all.  Anything else without an entry is not a
	Python def this can describe."
	sig == nil ifTrue: [
		(self ___isStaticMethodOnClass___: cls name: selector @env0:asString)
			ifFalse: [^ nil].
		sig := #()].
	(sig @env0:allSatisfy: [:p | (p @env0:at: 2) @env0:<= 1]) ifFalse: [^ nil].
	names := sig @env0:collect: [:p | (p @env0:at: 1) @env0:asString].
	nGiven @env0:= names @env0:size ifTrue: [^ nil].
	sel := self @env0:_selectorForArgCount: names @env0:size.
	sel == nil ifTrue: [^ nil].
	owner := cls @env0:class @env0:whichClassIncludesSelector: sel environmentId: 1.
	(owner == nil or: [owner @env0:isMeta @env0:not]) ifTrue: [^ nil].
	"The function's own __qualname__, as CPython words it: LEXICAL, so a class
	renamed in its body or after it still names the def where it is written
	(#2331).  The class's current name is the fallback."
	qname := [(self __qualname__) @env0:asString]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	(qname @env0:isKindOf: CharacterCollection) ifFalse: [
		qname := (owner @env0:thisClass @env1:__qualname__) @env0:asString
			@env0:, '.' @env0:, selector @env0:asString].
	nGiven @env0:< names @env0:size ifTrue: [
		^ BaseException ___missingArgumentsText___:
				(names @env0:copyFrom: nGiven @env0:+ 1 to: names @env0:size)
			kind: 'positional'
			qualifiedName: qname].
	off := (self ___isStaticMethodOnClass___: cls name: selector @env0:asString)
		ifTrue: [0]
		ifFalse: [1].
	accepted := names @env0:size @env0:+ off.
	given := nGiven @env0:+ off.
	^ qname @env0:, '() takes ' @env0:, accepted @env0:printString
		@env0:, ' positional argument' @env0:, ((accepted @env0:= 1) ifTrue: [''] ifFalse: ['s'])
		@env0:, ' but ' @env0:, given @env0:printString
		@env0:, ((given @env0:= 1) ifTrue: [' was given'] ifFalse: [' were given'])

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___compiledAnnotations___ [
	"The annotations the def was compiled with.  Module-level functions store
	theirs on the module instance keyed by name; methods store theirs on the
	defining class, so walk the superclass chain to report the annotations from
	where an inherited method was defined.  An unbound handle (receiver nil) or
	an unannotated / unknown callable reports an empty dict, matching CPython's
	``always has one''."

	| cls |
	"A class-body sibling reference is receiver-less but carries its
	 definingClass, exactly as __annotate__ resolves it.  Answering {} for it
	 was wrong only while the class body RUNS -- the one time that handle is
	 read -- so ``get_annotations(one)'' inside the body saw nothing
	 (test_annotationlib's GH-143831 test)."
	(receiver == nil and: [definingClass @env0:notNil]) ifTrue: [
		^ self ___methodAnnotationsForClass___: definingClass name: selector @env0:asString].
	receiver == nil ifTrue: [^ KeyValueDictionary @env0:new].
	(receiver isKindOf: module)
		ifTrue: [^ receiver @env0:___functionAnnotationsFor___: selector @env0:asString].
	cls := self ___metadataClass___.
	^ self ___methodAnnotationsForClass___: cls name: selector @env0:asString

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___functionQualnameOver___: aClass [
	"The bound function's own __qualname__ -- which names the class that defines
	it -- when aClass is one a class statement made and the function answers a
	qualified name, or nil.  A built-in's function lives on a Smalltalk class
	with no Python name, so only a Python class's is asked."

	| qualname |

	(aClass @env0:includesSelector: #'___pyDefinedClass___' environmentId: 1) ifFalse: [^ nil].
	qualname := [self __func__ @env1:__qualname__]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	((qualname @env0:isKindOf: CharacterCollection) and: [qualname @env0:includes: $.])
		ifFalse: [^ nil].
	^ qualname @env0:asUnicodeString

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___grailRebindDefaults___: value kw: isKw [
	"A module-level function's defaults written in a shape its compiled
	prologue cannot carry: rebind its calls in this session (Behavior >>
	___grailRebind___:code:receiverOffset:value:kw:initial:, #1714).  The
	caller still stores the value as an attribute, which is what the read
	answers.  False when the function cannot be rebound."

	| code |
	code := [self __code__] @env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	^ receiver @env0:class ___grailRebind___: selVarargs code: code receiverOffset: 0
		value: value kw: isKw
		initial: [{ self __defaults__ . self __kwdefaults__ }]

]

{ #category : 'Grail-Private' }
BoundMethod >> ___instanceSideArityMessageFor___: aReceiver given: nGiven [
	"CPython's TypeError text for calling this INSTANCE-bound Python def with
	nGiven positional arguments when it takes fewer, or nil when that cannot be
	said exactly.

	The instance-side twin of ___classSideArityMessageFor___:given:, for the one
	shape that reaches value:value:'s fallback from an instance: a def that
	declares no parameter at all (``def h()'').  It compiles to the unary ``h''
	and no keyword forwarder -- every def with a parameter gets one, and its
	generated arity check answers -- so ``C().h(1)'' found no ``h:'' and said
	``h() takes a different number of arguments (1 given)''.  CPython calls the
	function with the instance first, so the instance is counted as given:

	    C.h() takes 0 positional arguments but 2 were given

	The accepted count is the def's own co_argcount, which counts a receiver
	parameter when there is one, so the text is right for any Python def that
	gets here; one with no code object (a Smalltalk-native method) answers
	nil and keeps the generic message.  A MODULE's def is called with no
	receiver, so nothing is added to its count: ``__getattr__() takes 0
	positional arguments but 1 was given''."

	| code argc qname given |
	(aReceiver @env0:isKindOf: Behavior) ifTrue: [^ nil].
	code := [self __code__] @env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	code == nil ifTrue: [^ nil].
	argc := [code @env1:___pyAttrLoad___: #'co_argcount']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	qname := [code @env1:___pyAttrLoad___: #'co_qualname']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	((argc @env0:isKindOf: SmallInteger) and: [qname @env0:isKindOf: CharacterCollection])
		ifFalse: [^ nil].
	"A module's function is called with no receiver: ``m.f(1)'' gives f one."
	given := (aReceiver @env0:isKindOf: module)
		ifTrue: [nGiven]
		ifFalse: [nGiven @env0:+ 1].
	given @env0:> argc ifFalse: [^ nil].
	^ qname @env0:asString @env0:, '() takes ' @env0:, argc @env0:printString
		@env0:, ' positional argument' @env0:, ((argc @env0:= 1) ifTrue: [''] ifFalse: ['s'])
		@env0:, ' but ' @env0:, given @env0:printString
		@env0:, ((given @env0:= 1) ifTrue: [' was given'] ifFalse: [' were given'])

]

{ #category : 'Grail-Private' }
BoundMethod >> ___instanceSideDefinerIn___: aClass [
	"The nearest class from aClass up whose INSTANCE side defines this
	method's name in any arity, or nil.  Non-nil means this handle is an
	instance method read through a class -- ``object.__setattr__'' -- rather
	than a classmethod, which lives on the metaclass only."

	| family c |
	family := importlib @env0:___pythonNameFamilyOf___: selector.
	c := aClass.
	[c == nil] @env0:whileFalse: [ | md |
		md := c @env0:methodDictForEnv: 1.
		md @env0:notNil ifTrue: [
			(md @env0:includesKey: selector) ifTrue: [^ c].
			family @env0:notNil ifTrue: [
				family @env0:do: [:sel |
					(sel @env0:notNil and: [md @env0:includesKey: sel]) ifTrue: [^ c]]]].
		c := c @env0:superclass].
	^ nil

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___internedAnnotateForClass___: aClass name: aName [
	"The class's annotate function for aName, MEMOIZED per (class, name).

	ClassDefAst builds the ___methodAnnotationsTable___ blocks when the table
	method RUNS, so an un-memoized read answers a different object every time --
	and functools' check_wrapper asserts the wrapper and the wrapped share the
	VERY SAME object for every name in WRAPPER_ASSIGNMENTS.  Memoizing gives a
	method's __annotate__ the identity stability a nested def gets from its
	def-time stamp.

	Session-local, like every other Grail handle cache: these are transient and
	must not be committed."

	| store perClass fn |
	store := SessionTemps @env0:current
		@env0:at: #'GrailMethodAnnotateCache'
		ifAbsentPut: [IdentityKeyValueDictionary @env0:new].
	perClass := store @env0:at: aClass ifAbsentPut: [KeyValueDictionary @env0:new].
	fn := perClass @env0:at: aName otherwise: nil.
	fn == nil ifFalse: [^ fn].
	fn := self ___rawAnnotateForClass___: aClass name: aName.
	"None for a method with nothing annotated, as for a function -- see
	__annotate__.  A singleton, so it needs no memo entry."
	fn == nil ifTrue: [^ None].
	perClass @env0:at: aName put: fn.
	^ fn

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___isBuiltinCallable___ [
	"True when type() of this object is a builtin_function_or_method
	(``len'', ``'x'.join'', ``dict.fromkeys'', ``math.sqrt'') or a
	method-wrapper (``'x'.__add__'', ``f.__call__''), not a function or a
	method.  Grail's one class stands for all four; ___pyTypeNameForError___
	draws the line.

	CPython's two built-in types lack what the other two have: __annotate__
	and __annotations__ (___lacksAnnotations___), and __get__ (#3105).  A def
	stored on a class binds and a bound method re-binds to itself, while a
	builtin stored on a class is read back unbound, and enum takes it for a
	member.  The env-1 __get__:_: serves the function and the method; for a
	builtin, ___pyAttrLoad___: refuses the attribute and __dir__ leaves it
	out, which is how Python code reaches it: hasattr, getattr and
	``b.__get__(x)'' all read through the attribute.  The Smalltalk descriptor
	paths that ask ___respondsTo___: are unchanged.  Those three ask
	___lacksDescriptorGet___, which leaves out a class's own slot wrapper."

	| kind |
	kind := self ___pyTypeNameForError___.
	^ (kind @env0:= 'builtin_function_or_method') @env0:or: [kind @env0:= 'method-wrapper']

]

{ #category : 'Grail-Python Names' }
BoundMethod >> ___isBuiltinTypesClassMethod___ [
	"Bound to a CLASS, is this one of a built-in type's own methods --
	``C.__init_subclass__'', ``C.mro'', ``dict.fromkeys'' -- which CPython
	binds to the class as a builtin_function_or_method, printing
	``<built-in method mro of type object at 0x...>'' and qualified by the
	class it is read from (``C.mro'')?

	Not a Python def, and not a method of a Smalltalk class standing in for a
	class CPython writes in Python or in another module (EnumType's, or
	datetime's): those keep the bound-method form.  Their names are Python
	names already; these were Smalltalk ones -- ``<bound method Object
	class.__init_subclass__ of ...>'', ``Behavior.mro''."

	| owner |
	(self ___pyTypeNameForError___ @env0:= 'builtin_function_or_method') ifFalse: [^ false].
	owner := self ___classReceiverOwner___.
	^ owner @env0:notNil
		and: [(UnboundMethod definingClass: owner selector: selector) ___isNativeOwner___: owner]

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___isClassOwnSlotWrapper___ [
	"True when this is a metaclass's method bound to a class, for a slot the
	class's own instances have: CPython answers the class's own
	wrapper_descriptor there.  A class reads an attribute from its own MRO
	before its metaclass's, so ``object.__setattr__'' and ``int.__setattr__''
	are object's slot wrapper and ``type.__or__'' is type's, descriptors with
	a __get__; Grail binds the metaclass's __setattr__ or __or__ to the class
	and reports a builtin_function_or_method.  ``bound_setattr =
	object.__setattr__.__get__(self)'' is how a frozen class stores (#1418).

	The slot is the class's own when its instances have a method of that name
	or, for type and its subclasses, whose instances are classes, when it is a
	slot at all.  ``object.__subclasshook__'' is no slot, and str's instances
	have no __or__, so CPython binds type's to str: both are builtins."

	| name |
	(receiver @env0:isKindOf: Behavior) ifFalse: [^ false].
	name := selector @env0:asSymbol.
	((UnboundMethod @env0:___slotWrapperNames___) @env0:includes: name) ifFalse: [^ false].
	(receiver == type or: [receiver @env0:inheritsFrom: type]) ifTrue: [^ true].
	^ ((importlib @env0:___pythonNameFamilyOf___: name)
		@env0:detect: [:sel |
			(receiver @env0:whichClassIncludesSelector: sel @env0:asSymbol environmentId: 1)
				@env0:notNil]
		ifNone: [nil]) @env0:notNil

]

{ #category : 'Grail-Attribute Protocol' }
BoundMethod >> ___isMetaclassDef___ [
	"Am I a def that the Python metaclass of my receiver, a class, was written
	with?  An attribute read records that metaclass as my definingClass."

	| owner |
	(definingClass ~~ nil
		and: [(receiver @env0:isKindOf: Behavior)
		and: [definingClass ~~ receiver
		and: [definingClass == receiver ___grailMetaclass___]]]) ifFalse: [^ false].
	owner := self ___classReceiverOwner___.
	^ owner ~~ nil
		and: [(definingClass == owner or: [definingClass @env0:inheritsFrom: owner])
		and: [(UnboundMethod definingClass: owner selector: selector)
			___isPythonClass___: owner]]

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___isPythonBoundMethod___ [
	"True when this BoundMethod is what Python calls a BOUND METHOD -- a
	function reached through an INSTANCE -- rather than a plain function.

	The distinction matters because Grail uses one class for both.  A
	module-level ``def f'' is a BoundMethod on the MODULE, and in Python that
	is a FUNCTION: writable, with a __dict__.  ``obj.method'' is a BoundMethod
	on an instance, and in Python that has no attribute storage at all.
	Treating the two alike rejects every ``f.attr = v'' in the corpus, which is
	exactly what a first attempt here did."

	^ (receiver @env0:isKindOf: module) @env0:not
		@env0:and: [(receiver @env0:isKindOf: Behavior) @env0:not]

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___isStaticMethodOnClass___: aClass name: aName [
	"Whether the method aName means on aClass was defined @staticmethod: the
	class that defines it lists it in the ___staticMethodNames___ table
	ClassDefAst compiles.  Only that class is asked.  Any ancestor's listing used
	to do, so an instance method overriding a static one was called static, and
	its argument counts left ``self'' out.

	aName is the name as the class binds it, so a private one is mangled."

	| definer names |
	definer := importlib @env0:___methodDefiner___: aName from: aClass.
	definer == nil ifTrue: [^ false].
	names := importlib @env0:___ownMethodTable___: #'___staticMethodNames___' of: definer.
	^ names ~~ nil and: [names @env0:includes: aName @env0:asSymbol]

]

{ #category : 'Grail-Private' }
BoundMethod >> ___kwBoundArgsFor___: aReceiver args: posArgs kw: kwargs [
	"{fixedSelector. arguments} for calling aReceiver's fixed-arity method of
	this name with posArgs and kwargs bound to its parameters BY NAME, or nil
	when that cannot be done exactly -- no fixed-arity method of the total
	arity, no recorded signature, or a parameter that is not plain
	positional-or-keyword.  A simple-positional def has no defaults (one with
	defaults compiles varargs), so every parameter is required.

	The names come from the class's ___methodSignatureTable___ (what
	inspect.signature reads), not from the compiled method: the text arm
	compiles a parameter ``token'' as ``_token'' and the IR arm as ``token'',
	and the table holds the Python spelling for both.  Binding errors are
	CPython's TypeErrors."

	| n sel owner pyClass sig names args fname |
	n := posArgs @env0:size @env0:+ kwargs @env0:size.
	sel := self @env0:_selectorForArgCount: n.
	sel == nil ifTrue: [^ nil].
	owner := aReceiver @env0:class @env0:whichClassIncludesSelector: sel environmentId: 1.
	owner == nil ifTrue: [^ nil].
	pyClass := owner @env0:isMeta ifTrue: [owner @env0:thisClass] ifFalse: [owner].
	sig := self ___methodSignatureForClass___: pyClass name: selector @env0:asString.
	(sig == nil or: [sig @env0:size @env0:~= n]) ifTrue: [^ nil].
	(sig @env0:allSatisfy: [:p | (p @env0:at: 2) @env0:= 1]) ifFalse: [^ nil].
	names := sig @env0:collect: [:p | (p @env0:at: 1) @env0:asString].
	fname := selector @env0:asString @env0:, '()'.
	"Every keyword must name a parameter the positionals left unfilled."
	kwargs @env0:keysDo: [:k | | i |
		i := names @env0:indexOf: k @env0:asString.
		i @env0:= 0 ifTrue: [
			^ TypeError ___signal___: fname @env0:, ' got an unexpected keyword argument '''
				@env0:, k @env0:asString @env0:, ''''].
		i @env0:<= posArgs @env0:size ifTrue: [
			^ TypeError ___signal___: fname @env0:, ' got multiple values for argument '''
				@env0:, k @env0:asString @env0:, '''']].
	args := Array @env0:new: n.
	1 @env0:to: n do: [:i |
		args @env0:at: i put: (i @env0:<= posArgs @env0:size
			ifTrue: [posArgs @env0:at: i]
			ifFalse: [kwargs @env0:at: (names @env0:at: i)])].
	^ { sel. args }

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___lacksAnnotations___ [
	"A built-in callable -- ``len'', ``[].append'', ``(1).__add__'' -- has neither
	__annotate__ nor __annotations__ in CPython; only a function does."

	^ self ___isBuiltinCallable___

]

{ #category : 'Grail-Private' }
BoundMethod >> ___lacksAttribute___: aName [
	"True when CPython's object for this callable has no attribute aName,
	though this class answers it for the others it stands for:

	  * __get__ for a builtin or a method-wrapper (___lacksDescriptorGet___,
	    #3105);
	  * __self__ for a Python function.  CPython's function is bound to
	    nothing; Grail's module-level def answers its module and a
	    staticmethod's function its class, so pydoc took one for bound and
	    stripped the first parameter from its text signature
	    (test_pydoc test_overridden_text_signature), and code that asks
	    ``hasattr(f, '__self__')'' to find a bound method found every
	    function (#2635);
	  * __func__ for anything but a Python method: a function, a builtin
	    and a method-wrapper have none.  Except a callable bound to a class
	    that Grail prints as a bound method rather than a built-in one
	    (___isBuiltinTypesClassMethod___): a Smalltalk class's method standing
	    in for one CPython writes in Python, which Grail's type name calls a
	    builtin -- ``Color.__len__'' is EnumType's def in enum.py, a bound
	    method there, and inspect and pydoc reach its function through
	    __func__ for its module;
	  * __dict__ for a builtin or a method-wrapper (___lacksDict___, #3623).

	It is a question about the TYPE.  A function has a __dict__, and a name
	stored there is answered (___loadLackedAttribute___:).  Otherwise
	___pyAttrLoad___: refuses each and __dir__ leaves it out.  Smalltalk
	callers send __self__ and __func__ directly and are unaffected."

	| sym kind |
	sym := aName @env0:asSymbol.
	sym == #'__get__' ifTrue: [^ self ___lacksDescriptorGet___].
	sym == #'__self__' ifTrue: [^ self ___pyTypeNameForError___ @env0:= 'function'].
	sym == #'__dict__' ifTrue: [^ self ___lacksDict___].
	sym == #'__func__' ifFalse: [^ false].
	kind := self ___pyTypeNameForError___.
	kind @env0:= 'method' ifTrue: [^ false].
	^ (kind @env0:= 'builtin_function_or_method'
		and: [(receiver @env0:isKindOf: Class)
		and: [self ___isBuiltinTypesClassMethod___ @env0:not]]) @env0:not

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___lacksDescriptorGet___ [
	"True when CPython's object for this callable has no __get__ (#3105): a
	builtin or a method-wrapper (___isBuiltinCallable___), but not a class's
	own slot wrapper that Grail reads as a builtin (___isClassOwnSlotWrapper___).
	___pyAttrLoad___: refuses the attribute, __dir__ leaves it out, and enum
	takes the value for a member."

	^ self ___isBuiltinCallable___ and: [self ___isClassOwnSlotWrapper___ @env0:not]

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___lacksDict___ [
	"Has CPython's object for this callable no __dict__, and so no room for an
	attribute?  True of a built-in function or method and of a method-wrapper;
	a function has one, and a method answers its function's (#3623).

	By the type type() names, with three exceptions: the ``type'' built-in,
	which is a class; a callable bound to a class that prints as a bound method
	(___isBuiltinTypesClassMethod___); and the functions CPython writes in
	Python and Grail does not (BoundMethod class >>
	___nativeFunctionsWithADict___)."

	| kind names |
	kind := self ___pyTypeNameForError___.
	kind @env0:= 'method-wrapper' ifTrue: [^ true].
	kind @env0:= 'builtin_function_or_method' ifFalse: [^ false].
	(receiver @env0:isKindOf: Class) ifTrue: [^ self ___isBuiltinTypesClassMethod___].
	(receiver @env0:isKindOf: module) ifFalse: [^ true].
	(selector @env0:== #'type' and: [receiver @env0:isKindOf: builtins]) ifTrue: [^ false].
	names := (BoundMethod @env0:___nativeFunctionsWithADict___)
		@env0:at: receiver @env0:class @env0:name otherwise: nil.
	^ names @env0:isNil or: [(names @env0:includes: selector) @env0:not]

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___loadLackedAttribute___: aSym [
	"___pyAttrLoad___:'s answer for a name that CPython's type for this
	callable does not define (___lacksAttribute___:).  A function has a
	__dict__, so ``f.__self__ = 1'' stores the name there and a read answers
	it, as in CPython; otherwise the name is missing.

	Out of line because ___pyAttrLoad___: is in every Python recursion, and
	its frame's width sets how deep one can go."

	(self @env0:dynamicInstanceVariables @env0:includesIdentical: aSym @env0:asSymbol)
		ifTrue: [^ self @env0:dynamicInstVarAt: aSym @env0:asSymbol].
	^ AttributeError @env0:___signalAttr___: aSym @env0:asSymbol on: self
		message: '''' @env0:, self ___pyTypeNameForError___
			@env0:, ''' object has no attribute ''' @env0:, aSym @env0:asString @env0:, ''''

]

{ #category : 'Grail-Attribute Protocol' }
BoundMethod >> ___metaclassFunction___ [
	"The function I bind, when ___isMetaclassDef___."

	^ UnboundMethod ___forClassReadMethod___: definingClass
		family: ((UnboundMethod definingClass: definingClass selector: selector)
			___selectorFamilyFor___: selector string: selector @env0:asString)
		selector: selector

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___metadataClass___ [
	"The class a search for this handle's per-method tables starts at, or nil for
	a handle bound to nothing.  A module function's are on its module's class.  A
	class-body sibling reference has no receiver yet, and carries its class.

	A ``del C.m'' removes the method and leaves C's tables, so C().m, which runs
	the inherited method, was described as the one deleted.  After one, the
	search starts where the method now is.  A handle taken before the ``del''
	still runs the deleted method and is still described by it.  Asked only for a
	name something in this session has replaced or deleted."

	| cls family since definer builtin |
	receiver == nil ifTrue: [^ definingClass].
	(receiver @env0:isKindOf: module) ifTrue: [^ receiver @env0:class].
	cls := (receiver @env0:isKindOf: Class)
		ifTrue: [receiver]
		ifFalse: [receiver @env0:class].
	"No stamp: taken when this session had replaced and deleted nothing, which is
	nearly every handle."
	pinGeneration == nil ifTrue: [^ cls].
	family := importlib @env0:___pythonNameFamilyOf___: selector.
	since := nil.
	family @env0:do: [:each |
		(BoundMethod ___grailPinnedAt___: each) ifNotNil: [:at |
			(since == nil or: [at @env0:> since]) ifTrue: [since := at]]].
	"A stamp above the current generation is another session's, and older."
	(since == nil or: [pinGeneration @env0:< since
			or: [pinGeneration @env0:> BoundMethod ___grailPinGeneration___]])
		ifTrue: [^ cls].
	receiver == cls
		ifTrue: [
			definer := UnboundMethod definerOf: cls @env0:class family: family selector: selector.
			definer := definer @env0:isMeta ifTrue: [definer @env0:thisClass] ifFalse: [cls]]
		ifFalse: [definer := UnboundMethod definerOf: cls family: family selector: selector].
	"A built-in type's method is compiled on a class Python has no name for --
	dict's ``pop'' on KeyValueDictionary -- and its docstring is filed under the
	type: start at the nearest class that no class statement made."
	builtin := [:each | (each @env0:whichClassIncludesSelector: #'___pyDefinedClass___'
		environmentId: 1) @env0:isNil].
	(builtin @env0:value: definer) ifFalse: [^ definer].
	^ (importlib @env0:___methodLookupChainFor___: cls)
		@env0:detect: builtin ifNone: [definer]

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___methodAnnotationsForClass___: aClass name: aName [
	"The annotations of the method aName means on aClass: what its entry in
	``___methodAnnotationsTable___'', a PEP 649 annotate FUNCTION, answers for
	Format.VALUE.  An empty dict when it has none."

	| annotate |
	annotate := self ___rawAnnotateForClass___: aClass name: aName.
	annotate == nil ifTrue: [^ KeyValueDictionary @env0:new].
	^ annotate @env0:value: { 1 } value: nil

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___methodCodeForClass___: aClass name: aName [
	"The PyCode of the method aName means on aClass, from
	___methodCodeTable___, or nil."

	^ self ___methodTableEntryForClass___: aClass table: #'___methodCodeTable___' name: aName

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___methodDefaultKeysForClass___: aClass name: aName [
	"``{ class. keys }'' for the method aName means on aClass: the class whose
	body defines it, which is where its default values are stored, and its
	___methodDefaultKeysTable___ entry.  nil when it has no defaults."

	^ importlib @env0:___methodTable___: #'___methodDefaultKeysTable___'
		entryFor: aName from: aClass

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___methodDocForClass___: aClass name: aName [
	"The docstring of the method aName means on aClass, from
	___methodDocTable___, or nil.  ClassDefAst records an undocumented def as
	nil, so an override without a docstring answers None rather than its base's
	(#1650)."

	| found |
	aClass == nil ifTrue: [^ nil].
	found := importlib @env0:___methodTable___: #'___methodDocTable___'
		entryFor: aName from: aClass.
	found == nil ifFalse: [^ found @env0:at: 2].
	"No class statement documents it: a builtin type's method -- ``'a'.split'' --
	has CPython's docstring in a generated table instead."
	^ aClass ___builtinMethodDocstringFor: aName

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___methodLookupChainFor___: aClass [
	"The classes a search for a method's metadata visits, nearest first: see
	importlib >> ___methodLookupChainFor___:, which this delegates to."

	^ importlib @env0:___methodLookupChainFor___: aClass

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___methodSignatureForClass___: aClass name: aName [
	"The parameter spec of the method aName means on aClass, from
	___methodSignatureTable___, or nil."

	^ self ___methodTableEntryForClass___: aClass table: #'___methodSignatureTable___' name: aName

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___methodTableEntryForClass___: aClass table: aTableSelector name: aName [
	"What the class-side table aTableSelector records for the method aName means
	on aClass, or nil (importlib >> ___methodTable___:entryFor:from:)."

	^ (importlib @env0:___methodTable___: aTableSelector entryFor: aName from: aClass)
		ifNotNil: [:found | found @env0:at: 2]

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___moduleOfClass___: aClass [
	"aClass's Python __module__, falling back to the Smalltalk class name when
	it has none (a kernel class reached as a receiver)."

	^ [(aClass __module__) @env0:asString @env0:asUnicodeString]
		@env0:on: AbstractException
		do: [:ex | ex @env0:return: aClass @env0:name @env0:asString]

]

{ #category : 'Grail-Private' }
BoundMethod >> ___noParameterKeywordMessageFor___: kwargs [
	"CPython's TypeError text for calling this Python def with the keywords
	kwargs when it declares no parameter at all, or nil when it declares one
	or is not a Python def.

	Such a def compiles to a unary method with no ``_name:kw:'' forwarder
	(every def with a parameter gets one, and its generated check answers),
	so a call with keywords fell to value:value:'s fallback and was refused
	the way a native method is, or counted: ``f0(x=1)'' said ``f0() takes no
	keyword arguments'', and ``f0(1, x=1)'' and ``C().h(x=1)'' said ``takes 0
	positional arguments''.  CPython binds the keywords first, in call order
	(initialize_locals), and a def with no parameter binds none, so the first
	keyword is unexpected: ``f0() got an unexpected keyword argument 'x'''.

	A Smalltalk-native method has no code object and answers nil, keeping
	``list.clear() takes no keyword arguments''."

	| code argc kwonly flags qname first |
	code := [self __code__] @env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	code == nil ifTrue: [^ nil].
	argc := [code @env1:___pyAttrLoad___: #'co_argcount']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	kwonly := [code @env1:___pyAttrLoad___: #'co_kwonlyargcount']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	flags := [code @env1:___pyAttrLoad___: #'co_flags']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	qname := [code @env1:___pyAttrLoad___: #'co_qualname']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	((argc @env0:isKindOf: SmallInteger) and: [(kwonly @env0:isKindOf: SmallInteger)
		and: [(flags @env0:isKindOf: SmallInteger)
		and: [qname @env0:isKindOf: CharacterCollection]]]) ifFalse: [^ nil].
	"No positional or keyword-only parameter, and neither *args nor **kwargs
	(CO_VARARGS 4, CO_VARKEYWORDS 8)."
	(argc @env0:= 0 and: [kwonly @env0:= 0 and: [(flags @env0:bitAnd: 12) @env0:= 0]])
		ifFalse: [^ nil].
	kwargs @env0:keysDo: [:k | first == nil ifTrue: [first := k]].
	^ qname @env0:asString @env0:, '() got an unexpected keyword argument '''
		@env0:, first @env0:asString @env0:, ''''

]

{ #category : 'Grail-Calling' }
BoundMethod >> ___pinnedSelectorFor___: aSelector receiver: actualReceiver [
	"During a builtins override, a BoundMethod must keep meaning the
	PRISTINE builtin.  ``old_len = builtins.len'' hands out a wrapper that
	dispatches BY SELECTOR; once ``builtins.len = lru_cache(4)(len)''
	installs a forwarder under ``len:'', a call through old_len would
	re-enter the forwarder, whose slot value WRAPS old_len -- infinite
	recursion where CPython's captured value simply stays the original
	function object (test_functools test_lru_reentrancy_with_len).  The
	override sync therefore recompiles each original under a
	``___grailOrig_''-prefixed selector, and this redirects when the receiver is
	the builtins singleton and the selector is in the pinned set.

	THE SAME PROBLEM EXISTS AWAY FROM BUILTINS, and the second half below is that
	case generalised -- see it for what pins outside builtins, why a generation
	is needed to tell a capture from a later lookup, and why the gate is a class
	variable.  A program that pins nothing pays one identity compare and one
	class-variable read."

	| pinned shadow pinnedAt cls owner pins |
	"Its class first: fetching the singleton was a third of what a call through a
	handle cost, and every such call asks this twice."
	(actualReceiver @env0:class == builtins
		and: [actualReceiver == (builtins @env0:___instance___)]) ifTrue: [
		pinned := SessionTemps @env0:current
			@env0:at: #GrailBuiltinPinnedSelectors otherwise: nil.
		pinned == nil ifTrue: [^ aSelector].
		(pinned @env0:includes: aSelector) ifFalse: [^ aSelector].
		^ ('___grailOrig_' @env0:, aSelector @env0:asString) @env0:asSymbol].
	"THE SAME PROBLEM AWAY FROM BUILTINS.  A captured ``obj.m'' has to keep
	meaning the function it was captured from, and Grail's BoundMethod holds a
	receiver and a SELECTOR: anything that later changes what that selector
	resolves to changes what the capture calls.  ``del D.m'' is the case visible
	today -- CPython's captured bound method still runs D's function, Grail's
	re-send falls through to the inherited one.

	GATED ON A CLASS VARIABLE, and that is the whole reason this can exist on the
	per-call path at all.  A SessionTemps probe here was measured at 118% of a
	full Python call -- more than the call it guards -- while a class-variable
	read is a literal fetch and does not register.  Nil until something is
	actually pinned, which for almost every program is forever.

	GrailPinnedSelectors is deliberately UNCOMMITTED state: pinning happens
	alongside compiling a shadow method onto a class, and neither should outlive
	the session that did it."
	GrailPinnedSelectors == nil ifTrue: [^ aSelector].
	pins := GrailPinnedSelectors @env0:at: aSelector otherwise: nil.
	pins == nil ifTrue: [^ aSelector].
	"A selector pinned on ONE class must not redirect a same-named send to an
	unrelated one; the shadow existing is the proof that this receiver is the
	one that was pinned.  Only pinned selectors pay for the check."
	shadow := ('___grailOrig_' @env0:, aSelector @env0:asString) @env0:asSymbol.
	cls := actualReceiver @env0:class.
	"The class that HOLDS the shadow, which is the class the pin was recorded
	against -- not the shadow method's inClass, which for an IR shadow shared
	from the definer onto a subclass is the definer (P2.3b)."
	owner := BoundMethod ___grailShadowHolder___: shadow from: cls.
	owner == nil ifTrue: [^ aSelector].
	"THE GENERATION OF THE SHADOW'S OWN PIN, not the selector's latest.  A pin
	was per SELECTOR, so pinning ``__iter__'' on one class re-dated every
	capture of ``__iter__'' everywhere: asyncio's ``Future.__iter__ =
	__await__'' made pydantic's captured ``Interval.__iter__'' predate a pin,
	and it ran the shadow its base class had -- annotated_types'
	``def __iter__(self): ...'', answering None (FastAPI's
	test_multi_body_errors)."
	pinnedAt := pins @env0:at: owner otherwise: nil.
	pinnedAt == nil ifTrue: [^ aSelector].
	"A CAPTURE OLDER THAN THE PIN REDIRECTS, whatever the change was."
	(pinGeneration ~~ nil and: [pinGeneration @env0:>= pinnedAt
		and: [pinGeneration @env0:<= GrailPinGeneration]])
			ifFalse: [^ BoundMethod ___grailOriginalAt___: shadow in: owner before: pinGeneration].
	"A LATER LOOKUP SEES A CHANGE TO THE CLASS, but not a store on an instance
	(#1226).  The two leave different marks.  ``del D.m'' removes D's method and
	sets it aside (importlib ___setAside___:of:), so the selector now resolves
	ABOVE that class, and a fresh ``d.m'' must find that inherited method.  A self-send dispatcher
	(object class >> ___grailInstallOneDispatcher___:definedIn:name:) sits on
	the SAME class as its shadow -- and no lookup answers a handle on it when an
	override exists, because a lookup that finds an instance or class override
	answers the override itself.  So a handle that resolves to a dispatcher was
	looked up when nothing overrode the name, and is the class's function: it
	runs the original, like CPython's bound method holding its function.  Sent
	to the dispatcher instead it ran whatever the instance stored LATER, so a
	wrapper calling its saved ``obj.m'' called itself.

	No shadow beside it, and the method is no dispatcher: the owner's own was
	deleted and a second base's has taken its place (importlib
	___remergeName___:into:without:)."
	((cls @env0:whichClassIncludesSelector: aSelector environmentId: 1) == owner
		and: [owner @env0:includesSelector: shadow environmentId: 1])
			ifTrue: [^ shadow].
	^ aSelector

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___predatesAPinOfItsName___ [
	"Was this handle taken before something in this session replaced or
	deleted a method of its name?  Then it still runs, and is described by,
	the method it was taken from (___metadataClass___), which need not be the
	one a read off the class finds now.  The test ___metadataClass___ makes,
	from the same stamps: no pin of the name means no."

	| since |
	since := nil.
	(importlib @env0:___pythonNameFamilyOf___: selector) @env0:do: [:each |
		(BoundMethod ___grailPinnedAt___: each) ifNotNil: [:at |
			(since == nil or: [at @env0:> since]) ifTrue: [since := at]]].
	since == nil ifTrue: [^ false].
	pinGeneration == nil ifTrue: [^ true].
	"A stamp above the current generation is another session's, and older."
	^ pinGeneration @env0:< since
		or: [pinGeneration @env0:> BoundMethod ___grailPinGeneration___]

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___pyAttrLoad___: aSym [
	"A METHOD forwards what it does not have to its function, as CPython's
	method_getattro does: ``C.cm.__func__.flag = True'' then ``C.cm.flag''.
	typing.no_type_check marks a classmethod exactly that way, and the read
	came back AttributeError.  Only when the method itself misses, and only
	for a method that HAS a separate function -- a classmethod or staticmethod
	read through its class, or a Python bound method; a module-level function
	is its own __func__.  When the function misses too the method's own error
	stands.

	A builtin and a method-wrapper have no __get__, a function no __self__,
	and only a method has __func__ (___lacksAttribute___:), though the class
	answers all three: ``hasattr(len, '__get__')'' and ``hasattr(f,
	'__self__')'' are False in CPython (#3105, #2635)."

	| fn val |
	((aSym @env0:size @env0:between: 7 and: 8) @env0:and: [self ___lacksAttribute___: aSym])
		ifTrue: [^ self ___loadLackedAttribute___: aSym].
	^ [super ___pyAttrLoad___: aSym]
		@env0:on: AttributeError
		do: [:ex |
			((receiver @env0:isKindOf: Behavior) or: [self ___isPythonBoundMethod___])
				ifTrue: [
					fn := [self __func__] @env0:on: AbstractException do: [:e |
						BaseException @env0:___passStackOverflow___: e.
						e @env0:return: nil].
					(fn @env0:notNil and: [fn ~~ self]) ifTrue: [
						val := [fn @env1:___pyAttrLoad___: aSym]
							@env0:on: AttributeError
							do: [:e2 | e2 @env0:return: #'___grailMiss___'].
						val == #'___grailMiss___' ifFalse: [^ val]]].
			ex @env0:pass]

]

{ #category : 'Grail-Callable' }
BoundMethod >> ___pyCallValue___: positional kw: kwargs [
	"Forward the Python ``f(args, **kw)'' call to the bound receiver/
	selector via the standard ``value:value:'' entry point.  Overrides
	the default Object>>___pyCallValue___:kw: which raises TypeError —
	BoundMethod IS the canonical callable wrapper."

	^ self value: positional value: kwargs

]

{ #category : 'Grail-Printing' }
BoundMethod >> ___pyTypeNameForError___ [
	"The CPython type name for ``'X' object has no attribute ...'' and the other
	messages that name a type: 'builtin_function_or_method', 'function' or
	'method' -- never 'BoundMethod', which is a Grail class leaking into a
	Python message (test_pickle's test_find_class compares the text).

	The same split __repr__ below makes, by RECEIVER: a native module's or the
	builtins' callable, and a method bound to a builtin-typed object or class,
	are builtins; a Python module's def and a @staticmethod are functions; the
	rest are bound methods."

	(receiver @env0:isKindOf: module) ifTrue: [
		^ self ___receiverIsBuiltinModule___
			ifTrue: ['builtin_function_or_method']
			ifFalse: ['function']].
	(receiver @env0:isKindOf: Class) ifTrue: [
		(self ___isStaticMethodOnClass___: receiver name: selector)
			ifTrue: [^ 'function'].
		"By the METHOD, not the class: a Python class reaches the kernel's own
		``Object class >> __init_subclass__'' when it defines none, and CPython
		calls that a builtin however the class was written.  A def compiled from
		Python has a code object (__code__ reads the same table), and only one
		does -- a @classmethod, or the implicit one a class-defined
		__init_subclass__ is.  A def on a PYTHON METACLASS is a method too
		(``K.mm'' for ``class Meta(type): def mm(cls)'', ``ABC.register''), and
		its code is recorded on the metaclass, not on the class it is read
		from."
		(self ___methodCodeForClass___: receiver name: selector @env0:asString) == nil
			ifFalse: [^ 'method'].
		^ (self ___classReceiverOwner___ @env0:ifNotNil: [:owner |
				(UnboundMethod definingClass: owner selector: selector) ___isPythonClass___: owner]) == true
			ifTrue: ['method']
			ifFalse: ['builtin_function_or_method']].
	^ self @env0:___instanceCallableTypeName___

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___rawAnnotateForClass___: aClass name: aName [
	"The annotate FUNCTION of the method aName means on aClass, where
	___methodAnnotationsForClass___:name: answers the dict it computes, or nil."

	^ self ___methodTableEntryForClass___: aClass
		table: #'___methodAnnotationsTable___' name: aName

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___rawDefaults___ [
	"``{ posValues . kwPairs }'' for this function, or nil when none is known."

	| cls entry |
	receiver == nil ifTrue: [^ nil].
	(receiver isKindOf: module) ifTrue: [
		^ receiver @env0:___functionDefaultsFor___: selector @env0:asString].
	cls := self ___metadataClass___.
	entry := self ___methodDefaultKeysForClass___: cls name: selector @env0:asString.
	entry == nil ifTrue: [^ nil].
	^ ExecBlock @env0:___pyDefaultsFromKeys___: (entry @env0:at: 2) on: (entry @env0:at: 1)

]

{ #category : 'Grail-Printing' }
BoundMethod >> ___receiverIsBuiltinModule___ [
	"Is the receiver a module whose functions are BUILTINS in CPython -- one
	written in Smalltalk (NativeModule), or a C extension's, which
	CPythonShim >> loadDynamicModule: marks with a class-side
	___shimModuleName___?  A C extension's functions read as Python
	``function''s, so numpy's add_newdoc took every one of its own C functions
	for pure Python and warned 30 times at import."

	(receiver @env0:isKindOf: NativeModule) ifTrue: [^ true].
	^ receiver @env0:class @env0:class @env0:includesSelector: #'___shimModuleName___'

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___receiverQualname___ [
	"The class receiver's own __qualname__, for prefixing a class-side method.
	Falls back to the Smalltalk class name when the class carries no Python
	qualname."

	^ [(receiver __qualname__) @env0:asString]
		@env0:on: AbstractException
		do: [:ex | ex @env0:return: receiver @env0:name @env0:asString]

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___receiverTypeName___ [
	"The QUALIFIED Python name of this method's receiver's type, or nil when it
	cannot be determined.

	``___pyMetaclass___'' is the same route ``builtins >> type:'' takes, so this
	answers the PYTHON class (``str'', ``list'') rather than the Smalltalk one
	(``CharacterCollection'', ``Array'') -- which is the whole reason it is used
	in preference to the method's defining class.

	__qualname__ rather than __name__: for a top-level class the two are the same
	string, and for a nested one only the qualname carries the path CPython
	reports (``fn.<locals>.InFunc.m'', not ``InFunc.m'').

	Answers nil rather than guessing, and __qualname__ then keeps the bare name,
	which is the pre-existing behaviour."

	| cls |
	cls := [receiver @env1:___pyMetaclass___]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	cls isNil ifTrue: [^ nil].
	^ [(cls @env1:___pyAttrLoad___: #'__qualname__') @env0:asString]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil]

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___shimFunctionAttr___: aName [
	"aName read off the C function object of a C extension's module function
	(CPythonShim>>___functionObjectFor:), as an Association, or nil for any
	other BoundMethod.  The shim's builtin_function_or_method answers
	``__doc__'' and ``__text_signature__'' from its ml_doc as CPython splits
	it, and numpy's add_docstring writes the signature into it."

	| shim view |
	(receiver @env0:class @env0:class @env0:includesSelector: #'___shimModuleName___')
		ifFalse: [^ nil].
	shim := CPythonShim @env0:current.
	view := shim @env0:___functionObjectFor: self.
	view @env0:isNil ifTrue: [^ nil].
	^ aName @env0:-> (shim @env0:foreignGetAttr: view @env0:memoryAddress name: aName)

]

{ #category : 'Grail-Printing' }
BoundMethod >> ___slotDefinerName___ [
	"The name of the built-in type that defines this method-wrapper's slot, or
	nil: the first type on ``type(receiver).__mro__'' whose own methods include
	it in CPython.  A method-wrapper is named by that type rather than the
	receiver's (#3104): ``f.__eq__'' is ``object.__eq__'', while ``len.__eq__''
	is ``builtin_function_or_method.__eq__'' because that type defines one.

	Grail cannot read that off its Smalltalk classes: BoundMethod implements
	__eq__ for functions and methods alike, where CPython's function inherits
	object's.  The text-signature table records each built-in type's own
	methods, a key ``type.name'' for every one, so the first of the
	receiver's types with a key there is the definer.  inspect's
	_signature_builtins_table_key walks it the same way."

	| table name mro |
	table := [(importlib ___runtimeModule___: '_grail_text_signatures')
			@env1:___pyAttrLoad___: #'TEXT_SIGNATURES']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	table == nil ifTrue: [^ nil].
	name := self __name__ @env0:asString.
	mro := [(builtins @env1:instance @env1:type: receiver) @env1:___pyAttrLoad___: #'__mro__']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	mro == nil ifTrue: [^ nil].
	mro @env0:do: [:klass | | tn |
		tn := [(klass @env1:___pyAttrLoad___: #'__name__') @env0:asString]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
		(tn @env0:notNil
			and: [(table @env1:__contains__: (tn @env0:, '.' @env0:, name) @env0:asUnicodeString) == true
			and: [([(klass @env1:___pyAttrLoad___: #'__module__') @env0:asString]
					@env0:on: AbstractException do: [:ex | ex @env0:return: nil]) @env0:= 'builtins']])
			ifTrue: [^ tn]].
	^ nil

]

{ #category : 'Grail-Class Compilation' }
BoundMethod >> ___subclass___: aSymbol instVarNames: ivarNames classInstVarNames: classIvarNames [
	"``class M(type)`` uses the canonical `type` singleton (a BoundMethod) as
	its base.  Grail doesn't model metaclasses, but CPython allows subclassing
	`type` and the class definition must SUCCEED -- create M as a plain
	subclass of object (metaclass semantics are ignored, exactly as Grail
	already ignores `metaclass=`/ABCMeta).  Any OTHER BoundMethod base is a
	genuine error (subclassing a module function, e.g. functools.cached_property
	-- see object>>___subclass___)."

	| bcls |
	bcls := Python @env0:at: #builtins otherwise: nil.
	(bcls @env0:notNil
		and: [self @env0:selector == #'type'
		and: [self @env0:receiver @env0:isKindOf: bcls]]) ifTrue: [
			^ object @env1:___subclass___: aSymbol
				instVarNames: ivarNames classInstVarNames: classIvarNames].
	"Any other BoundMethod base DEFERS to object>>___subclass___ rather than
	raising here.  This used to raise unconditionally, on the reasoning that
	subclassing a module function is a mistake.  Usually it is -- and sometimes
	the function is CARRYING a ``__mro_entries__'' that says what to subclass
	instead:

		class Point(typing.NamedTuple):
			x: int

	``typing.NamedTuple'' and ``typing.TypedDict'' are both plain FUNCTIONS in
	CPython 3.14, each with the hook assigned onto it, and under Grail a
	module-level def is a BoundMethod -- so this override intercepted the base
	before object>>___subclass___ could look, and every such class definition
	died with ``cannot subclass a non-class base (BoundMethod)''.  Deferring
	costs nothing when there is no hook: object>>___subclass___ ends in exactly
	this message, naming the same class."
	^ super @env1:___subclass___: aSymbol
		instVarNames: ivarNames classInstVarNames: classIvarNames

]

{ #category : 'Grail-Private' }
BoundMethod >> ___unaryDefShadows___: fixedClass in: rcvrClass [
	"Does a PARAMETERLESS Python def of this method's name, on a class more
	derived than fixedClass, shadow the inherited protocol method fixedClass
	answered for the called arity?  CPython looks the name up once, so the most
	derived definition is THE attribute whatever its signature, and calling it
	with the wrong count is that def's TypeError.

	Asked only when fixedClass is a protocol home -- object, ``module'', or one
	of module's ancestors -- whose methods are Grail's implementation of
	object's protocol rather than anything a Python class wrote.  The def must
	be Python's own: a module's top-level def (category 'Grail-Methods') or a
	method of a Python class.  A Smalltalk method of another arity (set's
	``__init__:_:'') is an implementation detail, not a shadowing def."

	| owner |
	(fixedClass == Object or: [fixedClass == module or: [module @env0:inheritsFrom: fixedClass]])
		ifFalse: [^ false].
	owner := rcvrClass @env0:whichClassIncludesSelector: sel0 environmentId: 1.
	(owner == nil or: [owner == fixedClass or: [(owner @env0:inheritsFrom: fixedClass) @env0:not]])
		ifTrue: [^ false].
	(owner @env0:categoryOfSelector: sel0 environmentId: 1) == #'Grail-Methods'
		ifTrue: [^ true].
	^ [owner ___grailIsPythonClass___ ___isTruthy___]
		@env0:on: AbstractException do: [:ex | ex @env0:return: false]

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> ___writeDefaultsThrough___: name value: value [
	"``f.__defaults__ = t'' / ``f.__kwdefaults__ = d'' on a MODULE-LEVEL
	function, written into the memo its calls bind from, so the assignment
	changes what the next call does.  Answers false for any other name or
	receiver, and for a shape the memo cannot carry (module class >>
	___writeDefaults:entry:kw:into:); the caller then stores the value as an
	attribute, as before.

	Before, every such write took that attribute route: the read answered the
	new value and the call went on binding the def-time one -- a default that
	reads back but is not in effect (#1228).  A closure already wrote through
	(ExecBlockAttrs >> ___writeDefaultsFor___:value:).  When this one takes
	effect, any attribute an earlier, uncarried write left behind is dropped,
	so the read is computed from the memo again."

	| sym isKw cls |
	sym := name @env0:asSymbol.
	isKw := sym == #'__kwdefaults__'.
	(isKw or: [sym == #'__defaults__']) ifFalse: [^ false].
	(receiver @env0:isKindOf: module) ifFalse: [^ false].
	"A module body's assignment is part of what importing it means: recorded,
	so a session binding the module replays it (#1717)."
	receiver @env0:___recordDefaultsAssignment___: selector @env0:asString value: value kw: isKw.
	"Once REBOUND, every later write goes to the rebound record, whatever its
	shape: the session entry point binds from there, not from the memo."
	cls := receiver @env0:class.
	(cls ___grailReboundRecordAt___: selVarargs) == nil ifFalse: [
		self ___grailRebindDefaults___: value kw: isKw.
		^ false].
	(receiver @env0:___writeFunctionDefaults___: selector @env0:asString
		value: value kw: isKw) ifFalse: [
			self ___grailRebindDefaults___: value kw: isKw.
			^ false].
	[self @env0:removeDynamicInstVar: sym]
		@env0:on: Error do: [:ex | ex @env0:return: nil].
	^ true

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __annotate__ [
	"PEP 649: the DEFERRED annotations computation.  functools.update_wrapper
	copies this -- ``__annotate__'' is in WRAPPER_ASSIGNMENTS and
	``__annotations__'' is not, in CPython 3.14 and here -- so a wrapper only
	inherits annotations if the wrapped object can produce one.

	Without it, a method or module-level function had __annotations__ but no
	__annotate__, so update_wrapper (correctly) found nothing to copy and the
	wrapper kept its own empty one: ``@contextlib.contextmanager'' over an
	annotated function reported {} where CPython reports the wrapped
	function's annotations.  In CPython every annotated function has
	__annotate__, which is why copying just that name suffices there.

	None when nothing is annotated, as CPython's function.__annotate__ answers.
	It used to be ABSENT -- an AttributeError -- because update_wrapper copies
	that None onto the wrapper and the wrapper's __annotations__ reader then
	CALLED it, four uncatchable errors across TestWraps and TestUpdateWrapper.
	Every reader now takes None as ``no annotations'' (ExecBlock >>
	__annotations__, BoundMethod class >> ___annotationsOf___:ifNotAssigned:),
	so the attribute can be what CPython has: ``f.__annotate__ = 42'' is then
	refused, not stored, and test_type_annotations test_manual_annotate reads
	None before it assigns."

	| cls fn |
	"An assigned __annotate__ wins -- see __annotations__."
	((self @env0:dynamicInstVarAt: #'__annotate__') @env0:ifNotNil: [:v | ^ v]).
	self ___lacksAnnotations___ ifTrue: [
		^ AttributeError ___signal___: '''' @env0:, self ___pyTypeNameForError___
			@env0:, ''' object has no attribute ''__annotate__'''].
	"A class-body sibling reference is emitted receiver-less but WITH its
	definingClass (NameAst: ``BoundMethod receiver: nil selector: #m
	definingClass: C''), and that is the handle a class-body decorator chain
	captures.  Resolving through it is what lets ``@functools.wraps(func.__func__)''
	inside such a decorator copy the annotations -- value:value: already takes
	the same fallback for calls."
	(receiver == nil and: [definingClass @env0:notNil]) ifTrue: [
		^ self ___internedAnnotateForClass___: definingClass
			name: selector @env0:asString].
	receiver == nil ifTrue: [^ None].
	(receiver isKindOf: module) ifTrue: [
		fn := receiver @env0:___functionAnnotateFor___: selector @env0:asString.
		^ fn == nil ifTrue: [None] ifFalse: [fn]].
	cls := self ___metadataClass___.
	^ self ___internedAnnotateForClass___: cls name: selector @env0:asString

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __annotations__ [
	"Python's ``func.__annotations__'' -- the parameter/return annotation dict.
	What an ASSIGNMENT left answers first -- an assigned __annotations__, or what
	an assigned __annotate__ computes: typing's _make_nmtuple writes
	``nm_tpl.__new__.__annotate__ = annotate'' on a class's interned handle, and
	get_type_hints of a NamedTuple's __new__ reads it (test_typing
	test_get_type_hints_classes).  Otherwise the compiled annotations
	(___compiledAnnotations___).  A built-in callable has none
	(___lacksAnnotations___)."

	^ BoundMethod @env0:___annotationsOf___: self ifNotAssigned: [
		self ___lacksAnnotations___ ifTrue: [
			^ AttributeError ___signal___: '''' @env0:, self ___pyTypeNameForError___
				@env0:, ''' object has no attribute ''__annotations__'''].
		"The same dict on every read this session (#2922)."
		BoundMethod @env0:___sessionAnnotationsOf___: self
			compute: [self ___compiledAnnotations___]]

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __builtins__ [
	"``func.__builtins__'' -- the builtins namespace this callable resolves its
	free names against.  CPython reads it off the function's globals: the value
	is ``func.__globals__['__builtins__']'' when that key is present, and the
	builtins the function inherited when it is not.

	THE SAME OBJECT the defining module's bare ``__builtins__'' answers, because
	both come from the one memoised ``PyModuleDict on:'' view of the builtins
	module.  test_funcattrs checks this with assertIs, against the module-level
	name, so equality would not do.

	GOES THROUGH __globals__ rather than straight to the builtins module, so a
	module that binds its own ``__builtins__'' (a sandbox) is reported for the
	functions defined in it -- which is the whole point of the attribute.  Only
	when the module namespace cannot be identified, or holds no such key, does
	this fall back to the real builtins namespace; that fallback is CPython's
	inheritance rule, not a guess.

	No AttributeError branch, unlike __globals__ beside it: CPython gives every
	function a __builtins__, and a function whose module has gone from
	sys.modules still resolves ``len''.  The fallback is therefore the answer,
	not a consolation."

	| view |
	view := [self __globals__] @env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	view isNil ifFalse: [
		| found |
		found := [view @env0:at: #'__builtins__' otherwise: nil]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
		found isNil ifFalse: [^ found]].
	^ (Python @env0:at: #'PyModuleDict') @env0:___forModuleNamed___: 'builtins'

]

{ #category : 'Grail-Callable' }
BoundMethod >> __call__: anArgument [
	"``m.__call__(x)'' is ``m(x)'' -- see ExecBlock >> __call__:.  This took x
	for the positional ARRAY, so ``m.__call__([1, 2])'' called m(1, 2)."

	^ self ___pyCallValue___: { anArgument } kw: nil

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __class__ [
	"``type(m)'' and ``m.__class__'' (object >> ___pyMetaclass___ asks this):
	the CPython type this callable stands for -- types.FunctionType,
	types.MethodType or types.BuiltinFunctionType, named 'function', 'method'
	and 'builtin_function_or_method' -- split by ___pyTypeNameForError___ as
	the error messages and __repr__ already split it (issue #1436).

	One Smalltalk class backs all three, so its own name was what type()
	reported for every one: ``type(C().m)'', ``type(len)'' and a module-level
	def all answered ``<class 'BoundMethod'>'', and ``type(m) is
	types.MethodType'' was False for a real bound method.

	The types are _types.py's, the classes Python code already compares
	against, rather than three more Smalltalk classes the module would have to
	re-export.  Before types is importable -- early in a session, or while its
	own body runs -- the answer is the Smalltalk class, as it always was."

	^ (BoundMethod ___callableTypeNamed___: self ___pyTypeNameForError___)
		ifNil: [self @env0:class]

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __closure__ [
	"``method.__closure__'' -- the tuple of cells the underlying function closes
	over, or None.

	The bound twin of UnboundMethod >> __closure__, and needed for the same
	reads: a @staticmethod or @classmethod reached off its class is a BoundMethod
	in Grail, not an UnboundMethod, so without this ``C.s.__closure__'' raised
	while the identical plain-method read answered.

	Resolves the owning class exactly as __code__ does -- including the
	receiver-less ``definingClass'' case of a class-body sibling reference -- and
	then defers to the same per-method record, so the two handles cannot give
	different answers for one method.

	None rather than AttributeError for a method that closes over nothing: that
	is what CPython answers, and unlike __code__ it is not used as a
	``is this a function'' probe."

	| cls |
	cls := self ___metadataClass___.
	cls == nil ifTrue: [^ ExecBlock @env0:___pyNone___].
	^ (UnboundMethod @env1:definingClass: cls selector: selector) @env1:__closure__

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __code__ [
	"``method.__code__'' -- the PyCode ClassDefAst compiled into the defining
	class's class-side ___methodCodeTable___ (a class-body def becomes a
	Smalltalk method and so cannot carry the def-time ``___pyCode___:'' stamp a
	nested def's ExecBlock does), or the module class's table for a top-level
	def.

	Resolves the owning class exactly as __doc__ does, including the
	receiver-less ``definingClass'' case (a class-body sibling reference), and
	walks the superclass chain so an inherited method reports the code object
	from where it was DEFINED.

	AttributeError when there is none -- matching CPython, where only functions
	and methods have __code__, and matching ExecBlock >> __code__ for the block
	case.  Notably NOT None: ``hasattr(x, '__code__')'' is how inspect and
	functools.wraps decide whether something is a function at all, so answering
	a value would make every BoundMethod look like one."

	| cls code |
	cls := self ___metadataClass___.
	code := cls == nil
		ifTrue: [nil]
		ifFalse: [self ___methodCodeForClass___: cls name: selector @env0:asString].
	code == nil ifTrue: [
		^ AttributeError @env0:___signalAttr___: #'__code__' on: self
			message: '''' @env0:, self ___pyTypeNameForError___
				@env0:, ''' object has no attribute ''__code__'''].
	^ code

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __defaults__ [
	"``func.__defaults__'' -- the positional default VALUES, or None.  A module
	function's come from the def-time block its module recorded
	(module >> ___setFunctionDefaults___:block:); a method's from the class-body
	default store, through its defining class's ___methodDefaultKeysTable___.
	Either way they are the objects a call binds.  inspect.signature reads
	them, which is how FastAPI finds ``Depends(...)'' on a parameter."

	^ ExecBlock @env0:___pyDefaultsTuple___:
		(self ___rawDefaults___ ifNotNil: [:r | r @env0:at: 1])

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __delattr__: name [
	"The other half of the same rule -- there is nothing to delete on a bound
	method, and test_funcattrs checks both directions for each attribute.
	Nor on a built-in function (___lacksDict___, #3623)."

	((name @env0:asString @env0:= '__module__')
		or: [(name @env0:asString @env0:= '__class__')
		or: [self ___lacksDict___ @env0:not]]) ifFalse: [
			^ BoundMethod @env0:___refuseAttribute___: name of: self ___pyTypeNameForError___].
	self ___isPythonBoundMethod___ ifFalse: [
		((BoundMethod @env0:___readOnlyFunctionAttrNames___) @env0:includes: name @env0:asSymbol)
			ifTrue: [
				AttributeError ___signal___:
					('attribute ''' @env0:, name @env0:asString
						@env0:, ''' of ''function'' objects is not writable')].
		"``del f.__defaults__'' sets None in CPython, and so stops a call
		binding them -- the write a None assignment makes (#1714)."
		((name @env0:asSymbol == #'__defaults__') or: [name @env0:asSymbol == #'__kwdefaults__'])
			ifTrue: [^ self __setattr__: name _: ExecBlock @env0:___pyNone___].
		"``del f.__annotate__'' is refused; ``del f.__annotations__'' is legal and
		never raises (function___annotate___set_impl and its sibling)."
		name @env0:asSymbol == #'__annotate__' ifTrue: [
			TypeError ___signal___: '__annotate__ cannot be deleted'].
		name @env0:asSymbol == #'__annotations__' ifTrue: [
			BoundMethod @env0:___deleteAnnotationsOf___: self.
			^ ExecBlock @env0:___pyNone___].
		"A function's delete miss carries its name and the function, as CPython's
		does (Objects/object.c:1920); the inherited delete leaves them unset, which
		is right for a plain instance, whose CPython miss carries neither."
		^ [super @env1:__delattr__: name]
			@env0:on: AttributeError
			do: [:ex |
				AttributeError @env0:___stampContextOn___: ex name: name obj: self.
				ex @env0:pass]].
	name @env0:asSymbol == #'__class__' ifTrue: [
		TypeError ___signal___: 'can''t delete __class__ attribute'].
	((BoundMethod @env0:___methodDescriptorNames___) @env0:includes: name @env0:asSymbol)
		ifTrue: [
			BoundMethod @env0:___signalUnwritable___: name].
	^ AttributeError ___signal___:
		('''method'' object has no attribute ''' @env0:, name @env0:asString
			@env0:, ''' and no __dict__ for setting new attributes')

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __dict__ [
	"The ``type'' builtin's namespace as a read-only mappingproxy, so
	``type(type.__dict__)'' yields the mappingproxy type (test_dict
	test_views_mapping).  Grail models ``type'' as a BoundMethod, not a real
	metaclass object, so the proxy wraps an empty dict -- only its TYPE is
	consulted here.

	A PYTHON BOUND METHOD answers its FUNCTION's __dict__, which is CPython's
	rule: the method has no storage of its own and ``m.__dict__'' is a view onto
	``m.__func__.__dict__''.  It is the same mapping object, not a copy, so an
	attribute set on the function is visible through every instance -- the shape
	functools' decorators and test_funcattrs both read through.  This used to be
	a flat AttributeError, so that write was simply invisible from the method.

	A BoundMethod that is NOT a Python bound method (a module-level def, a
	class-side handle) is a FUNCTION and keeps its own storage: ``f.x = 1''
	lands in this handle's dynamic instVars (object >> __setattr__:_:), and the
	module answers the same handle on every read.  Its __dict__ is the LIVE
	view of that storage, the one an instance's __dict__ is -- so
	``f.__dict__['y'] = 2'' and ``f.y'' agree, and functools.update_wrapper's
	``wrapper.__dict__.update(...)'' writes through.  It raised AttributeError,
	which pytest hits for every collected test: Function.__init__ does
	``self.keywords.update(self.obj.__dict__)'' (#1460).

	A BUILT-IN FUNCTION OR METHOD has none (___lacksDict___, #3623): it
	answered an empty mapping, so hasattr(len, '__dict__') was True.

	A bound method with nowhere to delegate still raises."

	| bcls view |
	bcls := Python @env0:at: #builtins otherwise: nil.
	(bcls @env0:notNil
		and: [selector @env0:== #'type'
		and: [receiver @env0:isKindOf: bcls]]) ifTrue: [
			^ mappingproxy ___on: (dict ___new___)].
	self ___lacksDict___ ifTrue: [
		^ AttributeError ___signal___: '''' @env0:, self ___pyTypeNameForError___
			@env0:, ''' object has no attribute ''__dict__'''].
	self ___isPythonBoundMethod___ ifTrue: [^ self __func__ __dict__].
	view := System @env0:myUserProfile @env0:symbolList @env0:objectNamed: #PyInstanceDict.
	view @env0:notNil ifTrue: [^ view @env0:on: self].
	^ AttributeError ___signal___: 'BoundMethod object has no attribute ''__dict__'''

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __dir__ [
	"Object's listing, less what CPython's type for this callable lacks:
	``__get__'' and ``__dict__'' for a builtin or a method-wrapper,
	``__self__'' for a function, ``__func__'' for all but a method
	(___lacksAttribute___:) --
	unless the function stores the name itself, in its __dict__."

	^ super __dir__ @env0:reject: [:n |
		(n @env0:isKindOf: CharacterCollection)
			@env0:and: [(#('__get__' '__self__' '__func__' '__dict__') @env0:includes: n @env0:asString)
			@env0:and: [(self ___lacksAttribute___: n)
			@env0:and: [(self @env0:dynamicInstanceVariables
				@env0:includesIdentical: n @env0:asSymbol) @env0:not]]]]

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __doc__ [
	"``method.__doc__''.  A method's docstring lives on its DEFINING class, in
	the class-side ___methodDocTable___ ClassDefAst compiles, because a
	class-body def becomes a Smalltalk method and cannot carry the def-time
	``___pyNamed___:doc:'' stamp a nested def does.

	None when there is none -- NOT Object's own __doc__, which is what an
	undocumented method used to report (``The base class of the class
	hierarchy...''), because the read fell through to the inherited default.

	Walks the superclass chain, so an inherited method reports the docstring
	from where it was defined, exactly as __annotations__ and
	__signature_spec__ do.

	A PYTHON BOUND METHOD asks its FUNCTION, so that ``F.a.__doc__ = docstr''
	is visible as ``fi.a.__doc__'' -- CPython has one docstring per function
	and the method merely reports it.  The function's own read ends at the very
	same class table when nothing was assigned, so this only ADDS the assigned
	case; it does not reroute the ordinary one."

	| cls doc |
	"Receiver-less but with a definingClass: a class-body sibling reference (see
	__annotate__ and value:value: for the same fallback).  Without this, a
	decorator chain that captures such a handle and copies from it -- ``@wraps
	(func.__func__)'' -- produced a wrapper whose __doc__ was None."
	self ___isPythonBoundMethod___ ifTrue: [
		^ self __func__ ___pyAttrLoad___: #'__doc__'].
	"A C extension's function: its ml_doc, without the signature line."
	(self ___shimFunctionAttr___: '__doc__') @env0:ifNotNil: [:assoc | ^ assoc @env0:value].
	cls := self ___metadataClass___.
	cls == nil ifTrue: [^ ExecBlock @env0:___pyNone___].
	doc := self ___methodDocForClass___: cls name: selector @env0:asString.
	^ doc ifNil: [ExecBlock @env0:___pyNone___]

]

{ #category : 'Grail-Comparison' }
BoundMethod >> __eq__: other [
	"CPython bound-method equality: equal iff same receiver (__self__) and
	same underlying method (__func__).  Grail keys on the receiver's
	IDENTITY and the selector (a Symbol uniquely names the method reached
	on that receiver), so ``c.m == c.m'' is True and method references
	compare by value even though each attribute access mints a fresh
	handle.  Only Python-level __eq__/__hash__ are defined (not Smalltalk
	=/hash), so Grail-internal collections that key BoundMethods by
	identity are unaffected.

	A MethodBinding (``C.m.__get__(c)'') is the same method spelled the
	other way, and it decides (#3122): ``c.m == C.m.__get__(c)'' has to
	agree with ``C.m.__get__(c) == c.m''."

	(other isKindOf: MethodBinding) ifTrue: [^ other __eq__: self].
	"Anything else decides for itself: types.MethodType(f, obj) is a method
	too, and its __eq__ compares with this one."
	(other isKindOf: BoundMethod) ifFalse: [^ NotImplemented].
	^ (receiver == (other @env0:receiver))
		and: [selector == (other @env0:selector)]

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __func__ [
	"Python's bound-method ``m.__func__'' -- the underlying function.

	A CLASS receiver is a class-side method, which is what @classmethod /
	@staticmethod produce in Grail, and CPython's ``classmethod.__func__'' is the
	PLAIN function: it takes cls as its FIRST argument.  Answering the bound
	handle made a caller that re-invokes it supply the class twice --
	``wrapped(cls, arg)'' arrived as two arguments at a method wanting one, and
	raised ``takes a different number of arguments''.  An UnboundMethod is Grail's
	stand-in for a function that takes its receiver first, so that is the honest
	answer here.

	AN INSTANCE receiver answers the same handle ``Cls.method'' does, which is
	the one object Grail has that plays the part of the function: interned per
	(defining class, selector), so ``fi.a.__func__ is F.a'' holds as it does in
	CPython, and re-invocable with the receiver first.  It used to answer
	SELF, and that made the bound method its own function -- so every rule that
	distinguishes the two collapsed.  ``fi.a.__func__.__dict__ = d'' was an
	AttributeError from the METHOD (which correctly has no __dict__) rather than
	a write to the function, and test_funcattrs' ``__func__ of a method is the
	function'' compared a BoundMethod against an UnboundMethod.

	A MODULE receiver still answers self: a module-level ``def'' is a BoundMethod
	on the module and in Python that IS the function, so there is nothing else to
	point at."

	(receiver isKindOf: Behavior) ifTrue: [
		"``definingClass == receiver'' marks the IMPLICIT-CLASSMETHOD bind --
		a class-defined __init_subclass__ read through its class (PEP 487
		makes the hook a classmethod without the decorator).  That method is
		INSTANCE-side on the class, so its function is an UnboundMethod on the
		class ITSELF: resolving it on the metaclass instead climbed to the
		kernel's ``Object class.__init_subclass__'', which both misnamed the
		function and made types.MethodType classify a Python-level hook as a
		builtin -- sending @deprecated down its builtin branch."
		definingClass == receiver ifTrue: [
			^ UnboundMethod definingClass: receiver selector: selector].
		"A def of the receiver's Python metaclass: the function a read off the
		metaclass answers, ``K.mm.__func__ is Meta.mm'' (#3115)."
		self ___isMetaclassDef___ ifTrue: [^ self ___metaclassFunction___].
		"Otherwise definingClass is the METACLASS, not the class: Grail
		compiles a @classmethod / @staticmethod onto the metaclass, so an
		UnboundMethod on the class itself cannot resolve the selector (``type
		object 'X' has no method ...'').  The receiver supplied at call time
		is the class, which is an instance of that metaclass.

		The metaclass that DEFINES it, not the receiver's: for an inherited
		classmethod CPython's ``C.g.__func__ is B.g.__func__'' holds -- one
		function, in B's dict.  Interned on C's metaclass it was a second
		handle, and pydantic, which recognises BaseModel's own
		__get_pydantic_core_schema__ by exactly that identity, took every
		model for one overriding it and warned PydanticDeprecatedSince211 on
		each schema build."
		^ UnboundMethod
			definingClass: (UnboundMethod
				definerOf: receiver @env0:class
				family: (importlib @env0:___pythonNameFamilyOf___: selector)
				selector: selector)
			selector: selector].
	"From the class that still has the method, if a ``del'' removed the
	receiver's own.

	The handle a read OFF THE CLASS answers (___forClassReadMethod___:family:
	selector:), interned under the class that DEFINES the method.  Interned
	under the receiver's own class, an INHERITED method's function was a
	second handle, equal to ``Base.meth'' but not it, so the identity test
	code uses to ask whether a subclass overrode a method always said yes:
	importlib.abc's SourceLoader asks ``self.path_stats.__func__ is
	SourceLoader.path_stats'', and its two stat defaults then called each
	other until RecursionError.

	Except for a handle taken before a method of its name was replaced or
	deleted: it still runs the method it was taken from, and its function is
	that one, which a read off the class can no longer find.  After ``m =
	D().m; del D.m'', ``m.__func__'' is D's deleted function, not the base's."
	self ___isPythonBoundMethod___ ifTrue: [ | cls |
		cls := self ___metadataClass___.
		self ___predatesAPinOfItsName___ ifTrue: [
			^ UnboundMethod definingClass: cls selector: selector].
		^ UnboundMethod ___forClassReadMethod___: cls
			family: ((UnboundMethod definingClass: cls selector: selector)
				___selectorFamilyFor___: selector string: selector @env0:asString)
			selector: selector].
	^ self

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __get__: obj [
	"One-argument form of the descriptor protocol."

	^ self __get__: obj _: None

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __get__: obj _: objtype [
	"Python's function descriptor protocol ``f.__get__(obj, objtype)'' —
	bind the function to obj, returning a method handle whose calls
	dispatch to obj.  Accessed through the class (obj is None), a
	function returns itself.

	weakref.WeakMethod.__call__ depends on this
	(``self._func.__get__(obj, self._cls)'') to re-bind the saved
	function to the still-alive instance — exercised by Django's signal
	dispatch once Signal.connect receives its true receiver argument
	(see the NameAst LEGB guard).

	WHAT obj IS BOUND TO DEPENDS ON WHICH PYTHON OBJECT THIS IS (#1418).  It
	used to answer ``BoundMethod receiver: obj selector: selector'' for every
	one, which RE-SENDS the selector to obj -- right only when obj's class
	resolves that name to this very method:

	  * ``object.__setattr__.__get__(obj)'' is a slot wrapper bound to obj, and
	    runs object's implementation.  Re-sent, it ran obj's own override, so a
	    class that freezes itself with ``__setattr__'' and initialises through
	    the bound form -- attrs' Attribute.__init__ does exactly that -- raised
	    on its own __init__.  The class-read instance method goes through
	    UnboundMethod, whose binding is non-virtual.
	  * a FUNCTION (a module-level def, or a staticmethod read through its
	    class) binds obj as its first argument; re-sent, ``g.__get__(c)()''
	    looked for a method ``g'' on c.
	  * a METHOD -- bound to an instance, or a classmethod bound to its class
	    -- is already bound, and CPython's method.__get__ answers it unchanged."

	| definer |
	"A FUNCTION with no instance and no owner is wrap_descr_get's refusal
	(Objects/typeobject.c:9716), as UnboundMethod >> __get__:_: refuses it for a
	method read off its class."
	obj == None ifTrue: [
		((objtype == None or: [objtype == nil]) and: [receiver @env0:isKindOf: module])
			ifTrue: [^ TypeError ___signal___: UnboundMethod ___getOfNoneForNoneMessage].
		^ self].
	"A module function bound to ITS OWN MODULE is itself.  CPython functions
	 have no __self__.  Grail's answered the module to Python code until #2635,
	 so code that took them for bound methods round-tripped them: Django's
	 Signal.connect wrapped ``reset_queries'' in a weakref.WeakMethod, whose
	 call is ``__func__.__get__(__self__)'', and binding the module as an
	 argument there made every request's signal raise ``takes 0 positional
	 arguments''.  Python reads now raise, but Smalltalk callers that send
	 __self__ still get the module."
	(receiver @env0:isKindOf: module) ifTrue: [
		obj == receiver ifTrue: [^ self].
		^ MethodBinding instance: obj callable: self].
	(receiver @env0:isKindOf: Behavior) ifFalse: [^ self].
	(self ___isStaticMethodOnClass___: receiver name: selector) ifTrue: [
		^ MethodBinding instance: obj callable: self].
	"An implicit classmethod (a class-defined __init_subclass__) is compiled
	 instance-side on its class, so the definer test below would take it for
	 an instance method; it is bound to the class already."
	definingClass == receiver ifTrue: [^ self].
	definer := self ___instanceSideDefinerIn___: receiver.
	definer == nil ifTrue: [^ self].
	(obj @env0:isKindOf: definer) ifFalse: [
		^ TypeError ___signal___: 'descriptor ''' @env0:, selector @env0:asString
			@env0:, ''' for ''' @env0:, (definer ___pyTypeNameForError___) @env0:asString
			@env0:, ''' objects doesn''t apply to a '''
			@env0:, (obj ___pyTypeNameForError___) @env0:asString @env0:, ''' object'].
	^ (UnboundMethod definingClass: definer selector: selector) __get__: obj _: objtype

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __getattr__: name [
	"A miss on a BOUND METHOD is retried on its FUNCTION.  That is CPython's
	method_getattro: the method type is consulted first, and anything it does
	not define defers wholly to __func__.  ``fi.a.known_attr'' must find what
	``F.a.known_attr = 7'' wrote, because a method HAS no storage of its own --
	the function is the only place the value could be.

	Before this the read stopped at the method and raised, so an attribute set
	on the function was reachable only through the class handle.  A decorator
	that tags the function and an instance that reads the tag are the two ends
	of one idiom, and they disagreed.

	The function's own AttributeError is allowed through unaltered when it does
	not have the name either.  That is CPython, where the miss is reported
	against the FUNCTION -- ``'function' object has no attribute 'x''' from
	``fi.a.x'' -- because the function is where the lookup actually ended.

	A built-in method has no function: ``[].append.x'' is a miss of the
	'builtin_function_or_method', which Grail's handle stands for."

	| kind |
	self ___isPythonBoundMethod___ ifFalse: [
		"A CLASSMETHOD bound to its class is a method object too, and CPython
		defers its miss to __func__ the same way, so the miss names a
		'function' -- see ___pyTypeNameForError___, which is 'method' for it."
		((receiver @env0:isKindOf: Class)
			and: [self ___pyTypeNameForError___ @env0:= 'method']) ifTrue: [
				^ [super @env1:__getattr__: name]
					@env0:on: AttributeError do: [:ex |
						ex @env0:return: (AttributeError ___signal___:
							'''function'' object has no attribute '''
								@env0:, name @env0:asString @env0:, '''')]].
		^ super @env1:__getattr__: name].
	kind := self ___pyTypeNameForError___.
	(kind @env0:= 'method' or: [kind @env0:= 'function']) ifTrue: [
		^ self __func__ ___pyAttrLoad___: name @env0:asSymbol].
	^ [self __func__ ___pyAttrLoad___: name @env0:asSymbol]
		@env0:on: AttributeError do: [:ex |
			ex @env0:return: (AttributeError @env0:___signalAttr___: name @env0:asSymbol on: self
				message: '''' @env0:, kind @env0:, ''' object has no attribute '''
					@env0:, name @env0:asString @env0:, '''')]

]

{ #category : 'Grail-Protocol Refusal' }
BoundMethod >> __getitem__: item [
	<grailProtocolRefusal>
	"``len[int]'' raises CPython's catchable TypeError: no function or method
	subscripts.  A refusal, so ``hasattr(len, '__getitem__')'' is False (#1632)
	and duck-typed code does not take a function for a sequence.

	This used to answer self, a pass-through for PEP 585 subscripts written
	while ``type'' was itself a BoundMethod (``t.cast(type['Response'], r)'').
	``type'' is a class now, and of the names CPython subscripts, ``weakref.ref''
	was the last one Grail made a function; it is the class too."

	^ TypeError ___signal___: ('''' @env0:, (self @env0:___pyDnuTypeName___)
		@env0:, ''' object is not subscriptable')

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __globals__ [
	"``func.__globals__'' -- the live namespace of the module this callable was
	defined in.

	THE VIEW, NOT A COPY.  ``PyModuleDict on:'' memoises one view per module per
	session, so this answers the identical object as ``globals()'' in that module
	and as ``mod.__dict__''.  test_funcattrs checks it with assertIs, and it has
	to: a copy would stop tracking the module the moment either side changed, and
	the whole use of __globals__ -- resolving a free name the way the defining
	module would -- depends on it staying live.

	Resolved from ``__module__'' rather than captured, because BoundMethod holds
	no module reference of its own: for a module-level def the receiver IS the
	module, for a class-side method it is a class, and for a bound method it is
	an instance whose class knows its module.  ``__module__'' just above already
	reconciles all three, so going through the name means this and
	ExecBlockAttrs >> ___globalsFor___: reach the same view by one route rather
	than two that can drift.

	AttributeError, not None, when the module cannot be identified.  Every real
	function has globals, so a None would invite ``f.__globals__.get(...)'' to
	fail with a TypeError a long way from the cause; the AttributeError states
	what is actually true, which is that this callable cannot say where it was
	defined.  It is also what the attribute did before it existed at all, so
	nothing that already probes with hasattr changes behaviour."

	| view cls |
	"A method of a class made by exec() answers the namespace that class was
	made in (UnboundMethod >> __globals__ says why)."
	cls := (receiver @env0:isKindOf: Behavior)
		ifTrue: [receiver]
		ifFalse: [(receiver @env0:isKindOf: module) ifTrue: [nil] ifFalse: [receiver @env0:class]].
	cls @env0:notNil ifTrue: [
		([cls @env1:___dynamicClassAttr___: #'___grailDoitGlobals___']
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil])
			@env0:ifNotNil: [:g | ^ ((Python @env0:at: #builtins) @env0:___instance___) ___doitGlobalsCurrent___: g]].
	view := (Python @env0:at: #'PyModuleDict')
		@env0:___forModuleNamed___: ([self __module__]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil]).
	view isNil ifTrue: [
		^ AttributeError @env0:___signalMissing___: '__globals__' on: self].
	^ view

]

{ #category : 'Grail-Comparison' }
BoundMethod >> __hash__ [
	"Consistent with __eq__ (receiver identity + selector)."

	^ (receiver @env0:identityHash) @env0:bitXor: (selector @env0:hash)

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __kwdefaults__ [
	"``func.__kwdefaults__'' -- see __defaults__."

	^ ExecBlock @env0:___pyKwDefaultsDict___:
		(self ___rawDefaults___ ifNotNil: [:r | r @env0:at: 2])

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __module__ [
	"Python's ``func.__module__''.  For a module-level function the receiver
	IS the defining module, whose ``__name__'' is the dotted Python module
	name (``operator'') -- returning the receiver's CLASS name gave the
	capitalised Smalltalk class (``Operator''), which broke test___all__'s
	``value.__module__ in ('operator', '_operator')'' check and would give a
	bad module in pickle global refs.  Non-module receivers (bound instance
	methods) keep the class-name best-effort."

	| kind |
	(receiver isKindOf: module) ifTrue: [
		^ receiver @env1:___pyAttrLoad___: #'__name__'].
	"A NATIVE method bound to anything but a module is no function in CPython,
	and what it answers follows its type, which ___pyTypeNameForError___ reports
	as type() does: a builtin_function_or_method -- ``'x'.join'', ``[].append'',
	``dict.fromkeys'', ``object().__reduce_ex__'' -- answers None, and a
	method-wrapper -- ``'x'.__add__'', ``C().__init__'' -- has no __module__ at
	all.  Both used to answer the receiver's class's module, which for a kernel
	class was its SMALLTALK name (``'x'.join.__module__'' was 'Unicode7',
	``[].append'''s 'OrderedCollection'), and pydoc printed that name."
	selector == nil ifFalse: [
		kind := self ___pyTypeNameForError___.
		kind @env0:= 'builtin_function_or_method' ifTrue: [^ None].
		kind @env0:= 'method-wrapper' ifTrue: [
			^ AttributeError @env0:___signalMissing___: '__module__' on: self]].
	"A CLASS receiver is a class-side method (@staticmethod / @classmethod).
	``receiver class name'' answered the METACLASS -- ``Host class'' -- which is
	not a module at all, so pickle looked for a module by that name, failed, and
	fell back to '__main__'.  The defining class knows its module; ask it."
	(receiver @env0:isKindOf: Behavior) ifTrue: [
		^ self ___moduleOfClass___: receiver].
	"An instance receiver: the module that defined its class."
	^ self ___moduleOfClass___: receiver @env0:class

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __name__ [
	"Python's ``func.__name__'' — bind to the selector name so
	decorators that inspect ``view_func.__name__'' (Flask's
	``@app.route'', any functools.wraps consumer) get a sensible
	identifier matching the Python ``def'' name.  Falls back to the
	receiver class name for an unbound class-method handle."

	selector == nil ifTrue: [^ receiver @env0:class @env0:name @env0:asString].
	"A private method reports the name it was WRITTEN with (``__m'', not the
	 binding ``_C__m'') -- see UnboundMethod class >> ___pyDisplayNameOf___:forClass:.
	 A module function is never mangled, so its receiver is not consulted."
	(receiver @env0:isKindOf: module) ifFalse: [
		(UnboundMethod @env0:___pyDisplayNameOf___: selector forClass: receiver)
			ifNotNil: [:raw | ^ raw]].
	^ selector @env0:asString

]

{ #category : 'Grail-Comparison' }
BoundMethod >> __ne__: other [
	| equal |
	equal := self __eq__: other.
	^ equal == NotImplemented ifTrue: [equal] ifFalse: [equal @env0:not]

]

{ #category : 'Grail-Operators' }
BoundMethod >> __or__: other [
	"``str | bytes''.  A builtin referenced as a value is a BoundMethod in Grail,
	so the union operator has to live here too or the commonest spelling of a
	union -- builtins on both sides -- would still raise."

	(PyUnionType ___isTypeOperand___: other) ifFalse: [^ NotImplemented].
	^ PyUnionType ___of___: self with: other

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __qualname__ [
	"Python's ``func.__qualname__''.

	A CLASS receiver is a class-side method -- a @staticmethod or @classmethod --
	and CPython qualifies it as ``Cls.name''.  Answering the bare name left it
	unresolvable: pickle saves a callable by reference by walking its qualname
	from the module, and ``cached_staticmeth'' is not a module attribute while
	``Host.cached_staticmeth'' is.

	A MODULE receiver is a module-level function, whose qualname is its bare name
	in CPython too, so it keeps that.

	Any OTHER receiver is a bound instance method, and CPython qualifies it with
	the class that DEFINES it: ``[].append.__qualname__'' is ``list.append'' and
	``C().meth.__qualname__'' is ``C.meth''.  This answered the bare name, which
	broke the same by-reference lookup the class case above was fixed for --
	``append'' names nothing reachable from a module.

	Qualified with ``type(receiver)'', which is NOT quite CPython's rule and is
	the best available here.  CPython uses the DEFINING class, so for an
	inherited method -- ``class D(C): pass'' -- it reports ``C.meth'' where this
	answers ``D.meth''.

	The prefix is that class's __qualname__, not its __name__, so a method of a
	NESTED class carries the nesting too: ``fn.<locals>.InFunc.m''.  Nothing is
	lost for a builtin, whose qualname IS its Python name.

	Asking the Smalltalk defining class instead was tried and is worse: it has
	no Python-visible name, so a string method rendered
	``CharacterCollection.lower'' and ``Unicode7.lower'' -- leaking Grail
	internals, which is more misleading than a plausible-but-wrong Python class.
	``type(receiver)'' goes through the same route ``type()'' does, so every
	builtin answers its Python name (list.append, dict.keys, int.bit_length,
	str.lower) and only the inherited case differs."

	| n owner fq |
	n := self __name__ @env0:asString.
	(receiver @env0:isKindOf: Behavior) ifTrue: [
		"The DEFINING class, which the function knows: an inherited classmethod
		or ``__init_subclass__'' read through a subclass is ``Base.cm'' in
		CPython, not ``Sub.cm'' -- typing names the hook that way in its
		not-called-super() note (test_typing
		test_generic_init_subclass_not_called_error).  The receiver's name is
		the fallback when the function cannot say."
		"A built-in type's own method is qualified by the class it is bound to,
		as CPython's builtin method is by its __self__: ``C.__init_subclass__'',
		not the Smalltalk ``Object class.__init_subclass__''."
		self ___isBuiltinTypesClassMethod___ ifTrue: [
			^ ((self ___receiverQualname___) @env0:, '.' @env0:, n) @env0:asUnicodeString].
		"Python classes only: a built-in's function is implemented on a Smalltalk
		class with no Python name -- str.lower would read
		CharacterCollection.lower."
		fq := self ___functionQualnameOver___: ((receiver @env0:isMeta)
			ifTrue: [receiver @env0:thisClass]
			ifFalse: [receiver]).
		fq @env0:isNil ifFalse: [^ fq].
		^ ((self ___receiverQualname___) @env0:, '.' @env0:, n) @env0:asUnicodeString].
	(receiver @env0:isKindOf: module) ifTrue: [^ self __name__].
	"An instance's method is named by the class that DEFINES it too, when a
	class statement made that class: ``Derived().method'' of an inherited
	``Base.method'' is ``Base.method'' in CPython, whose bound method answers
	its function's __qualname__ (test_descr test_bound_method_repr).  Only a
	Python method's: a builtin bound to an instance of a Python class is named
	by the instance's type, as CPython's builtin method is by its __self__'s
	type -- ``d.__format__'' is ``D.__format__'' and ``S(':').join'' is
	``S.join'', where the function's own name is ``object.__format__'' and
	``str.join'' (#3104)."
	(self ___pyTypeNameForError___ @env0:= 'method') ifTrue: [
		fq := self ___functionQualnameOver___: (receiver @env0:class).
		fq @env0:isNil ifFalse: [^ fq]].
	"A METHOD-WRAPPER is named by the type that defines its slot, which for an
	inherited slot is not the receiver's: ``f.__eq__'' is ``object.__eq__''
	(#3104).  A builtin method bound to an object keeps its receiver's type,
	inherited or not: ``f.__format__'' is ``function.__format__''."
	(self ___pyTypeNameForError___ @env0:= 'method-wrapper') ifTrue: [
		self ___slotDefinerName___ @env0:ifNotNil: [:definer |
			^ (definer @env0:, '.' @env0:, n) @env0:asUnicodeString]].
	owner := self ___receiverTypeName___.
	owner isNil ifTrue: [^ self __name__].
	^ (owner @env0:, '.' @env0:, n) @env0:asUnicodeString

]

{ #category : 'Grail-Serialization' }
BoundMethod >> __reduce__ [
	"CPython's reduction for what this BoundMethod reports itself as (#3093):

	  * a bound method, a builtin bound to an object or a class, and a
	    method-wrapper: ``(getattr, (__self__, __name__))'' --
	    ``'x'.join.__reduce__()'' is ``(getattr, ('x', 'join'))'';
	  * a builtin bound to its MODULE (``len'', ``math.sqrt''): its name, a
	    string, which pickle reads as a global and copy as ``atomic'';
	  * a function, which in Grail is a BoundMethod on its module or, for a
	    @staticmethod, on its class: NotImplemented, as before.  CPython
	    refuses to reduce a function, and pickle.py's _grail_reduce saves one
	    by reference instead.

	Grail answered NotImplemented for all of them.  copy.copy then built a
	blank instance of the reported type for a method-wrapper, and
	``copy.copy('x'.__add__)'' was a broken object."

	| kind |
	kind := self ___pyTypeNameForError___.
	kind @env0:= 'function' ifTrue: [^ NotImplemented].
	(receiver @env0:isKindOf: module) ifTrue: [
		^ kind @env0:= 'builtin_function_or_method'
			ifTrue: [self __name__]
			ifFalse: [NotImplemented]].
	^ BoundMethod ___getattrReductionOf___: receiver name: self __name__

]

{ #category : 'Grail-Printing' }
BoundMethod >> __repr__ [
	"CPython prints a callable WITH ITS NAME.  Grail printed
	``<BoundMethod object at 0x...>'' for every one of them -- no name, and a
	type label that is not a CPython type at all.  __name__ and __qualname__
	were already right, so the information was there; nothing read it.

	ONE SMALLTALK CLASS BACKS THREE CPYTHON FORMS, split here by the RECEIVER,
	exactly as __qualname__ above splits the same three:

	  * a MODULE receiver is a module-level def -- ``<function name at 0x...>'',
	    or ``<built-in function name>'' when that module is builtins, which is
	    how Grail carries hash / len / the rest, or a native or C-extension
	    module (___receiverIsBuiltinModule___);
	  * an INSTANCE receiver is a bound method -- ``<bound method Cls.name of
	    <the receiver''''s own repr>>'' -- except that a receiver of a BUILTIN
	    type takes CPython''''s ``<built-in method append of list object at
	    0x...>'' instead;
	  * a CLASS receiver is a @classmethod or a @staticmethod.  Those are ONE
	    THING at runtime -- ClassDefAst compiles both onto the metaclass -- so
	    the COMPILER''''s record separates them: ___staticMethodNames___ names
	    the @staticmethods, and one of those is bound to nothing and takes the
	    function form, ``<function Cls.name at 0x...>'', exactly as CPython
	    prints it.  Without that table this answered the classmethod form for
	    both, which was the one shape of nine that stayed wrong.

	The receiver''''s repr goes through the Python protocol rather than
	printString, so a receiver with its own __repr__ is honoured -- and it is
	NOT guarded, because CPython does not guard it either: a hostile __repr__
	propagates rather than being swallowed into a placeholder, which would hide
	the caller''''s own exception.  Only the NAME reads are guarded, the way
	object >> __repr__ guards its own."

	| q addr |
	q := [(self __qualname__) @env0:asString]
		@env0:on: AbstractException do: [:ex |
			BaseException @env0:___passStackOverflow___: ex.
			ex @env0:return: (self __name__) @env0:asString].
	addr := (self ___pyId___ @env0:printStringRadix: 16) @env0:asLowercase.
	(receiver @env0:isKindOf: module) ifTrue: [ | mn |
		mn := [(receiver @env1:__name__) @env0:asString]
			@env0:on: AbstractException do: [:ex |
				BaseException @env0:___passStackOverflow___: ex.
				ex @env0:return: nil].
		((mn @env0:= 'builtins') or: [self ___receiverIsBuiltinModule___]) ifTrue: [
			^ ('<built-in function ' @env0:, (self __name__) @env0:asString
				@env0:, '>') @env0:asUnicodeString].
		^ ('<function ' @env0:, q @env0:, ' at 0x' @env0:, addr @env0:, '>')
			@env0:asUnicodeString].
	"A CLASS receiver is @classmethod or @staticmethod.  They are ONE THING at
	runtime, so the compiler''''s record is what tells them apart: a
	@staticmethod is bound to nothing and takes the FUNCTION form."
	(receiver @env0:isKindOf: Class) ifTrue: [
		(self ___isStaticMethodOnClass___: receiver name: selector)
			ifTrue: [
				^ ('<function ' @env0:, q @env0:, ' at 0x' @env0:, addr @env0:, '>')
					@env0:asUnicodeString].
		"A built-in type's own method bound to the class: ``<built-in method
		__init_subclass__ of type object at 0x...>'' (#3094)."
		self ___isBuiltinTypesClassMethod___ ifTrue: [
			^ BoundMethod ___nativeMethodRepr___: 'builtin_function_or_method'
				name: self __name__ receiver: receiver]].
	"A NATIVE method bound to an instance, by the method rather than by the
	receiver's class (___instanceCallableTypeName___): CPython's ``<built-in
	method add of set object at 0x...>'', or for a slot ``<method-wrapper
	'__lt__' of int object at 0x...>''."
	(receiver @env0:isKindOf: Class) @env0:not ifTrue: [ | kind |
		kind := self @env0:___instanceCallableTypeName___.
		kind @env0:= 'method' ifFalse: [
			^ BoundMethod ___nativeMethodRepr___: kind name: self __name__ receiver: receiver]].
	^ ('<bound method ' @env0:, self ___boundMethodReprName___ @env0:, ' of ' @env0:,
		(receiver @env1:__repr__) @env0:asString
		@env0:, '>') @env0:asUnicodeString

]

{ #category : 'Grail-Operators' }
BoundMethod >> __ror__: other [
	(PyUnionType ___isTypeOperand___: other) ifFalse: [^ NotImplemented].
	^ PyUnionType ___of___: other with: self

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __self__ [
	"Python's bound-method ``m.__self__'' — the receiver the method is
	bound to."

	^ receiver

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __setattr__: name _: value [
	"A BOUND METHOD has no __dict__: CPython gives method objects no attribute
	storage, so every assignment is an AttributeError -- the read-only
	descriptors (__self__, __func__) and an arbitrary name alike.  Attributes
	belong on the underlying FUNCTION, and ``m.x = 1'' is a mistake worth
	reporting rather than a write to silently keep.

	Grail accepted all of them into dynamic instVars that nothing read back
	through the method: the write looked like it worked and the value was
	simply lost.  test_funcattrs asserts the error directly (``setting
	attributes on methods should raise error'').

	A BoundMethod that is NOT a Python bound method -- a module-level function,
	or a @staticmethod carried on the class -- keeps the ordinary store; see
	___isPythonBoundMethod___ for why one class covers both."

	"A built-in function or method has nowhere to keep one (#3623).  Its
	__module__ is the exception, a member CPython lets a program set, and
	__class__ is refused below as every callable's is."
	((name @env0:asString @env0:= '__module__')
		or: [(name @env0:asString @env0:= '__class__')
		or: [self ___lacksDict___ @env0:not]]) ifFalse: [
			^ BoundMethod @env0:___refuseAttribute___: name of: self ___pyTypeNameForError___].
	"A module-level ``def'' is a BoundMethod on the module, and in Python it is
	a FUNCTION -- so it takes the FUNCTION rules rather than none at all.
	``f.__name__ = 7'' has to be the same TypeError here as it is for a
	closure, which is where those rules live (ExecBlock)."
	self ___isPythonBoundMethod___ ifFalse: [
		BoundMethod @env0:___checkFunctionAttrWritable___: name writing: value.
		(self ___writeDefaultsThrough___: name value: value)
			ifTrue: [^ ExecBlock @env0:___pyNone___].
		"The PEP 649 pair: the setters' side effects, not a plain store (see
		BoundMethod class >> ___setAnnotate___:of:)."
		(name @env0:asSymbol == #'__annotate__') ifTrue: [
			BoundMethod @env0:___setAnnotate___: value of: self.
			^ ExecBlock @env0:___pyNone___].
		(name @env0:asSymbol == #'__annotations__') ifTrue: [
			BoundMethod @env0:___setAnnotations___: value of: self.
			^ ExecBlock @env0:___pyNone___].
		^ super @env1:__setattr__: name _: value].
	"``__class__'' is the one name that is a TYPE error rather than an attribute
	one, and the difference is not cosmetic: CPython's method type defines no
	__setattr__, so the store reaches object.__setattr__, which FINDS the
	__class__ slot descriptor and rejects the value -- a setter that exists and
	refuses, not a missing attribute.  test_funcattrs asserts TypeError for it
	and AttributeError for everything else in the same breath."
	name @env0:asSymbol == #'__class__' ifTrue: [
		TypeError ___signal___:
			'__class__ assignment only supported for mutable types or ModuleType subclasses'].
	"The three names the method TYPE exposes as descriptors get CPython's
	descriptor message rather than the no-__dict__ one: the attribute is
	there and has no setter, which is a different complaint from a name the
	object has never heard of."
	((BoundMethod @env0:___methodDescriptorNames___) @env0:includes: name @env0:asSymbol)
		ifTrue: [
			BoundMethod @env0:___signalUnwritable___: name].
	^ AttributeError ___signal___:
		('''method'' object has no attribute ''' @env0:, name @env0:asString
			@env0:, ''' and no __dict__ for setting new attributes')

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __signature_spec__ [
	"The def-time parameter spec inspect.signature reads.  A method's lives on
	its DEFINING class (a class-side ___methodSignatureTable___ compiled by
	ClassDefAst), because a method compiles to a Smalltalk method rather than a
	block and cannot carry the def-time cascade a nested def does.

	Walk the superclass chain so an inherited method reports the signature from
	where it was defined, exactly as __annotations__ does.  None when nothing is
	found -- signature() then falls back to its text-signature route."

	| cls spec |
	receiver == nil ifTrue: [^ ExecBlock @env0:___pyNone___].
	"A module function: the def-time table first (a Python def in that module),
	then the class-side walk -- which is how a module implemented in SMALLTALK
	declares signatures for its own functions, since no FunctionDefAst ran for
	them (functools.cmp_to_key)."
	(receiver isKindOf: module) ifTrue: [
		^ ((receiver @env0:___functionSignatureFor___: selector @env0:asString)
			ifNil: [self ___methodSignatureForClass___: receiver @env0:class
				name: selector @env0:asString])
			ifNil: [ExecBlock @env0:___pyNone___]].
	cls := self ___metadataClass___.
	spec := self ___methodSignatureForClass___: cls name: selector @env0:asString.
	"Already BOUND-shaped: ClassDefAst omits ``self''/``cls'' when it builds the
	table, because that is what a bound access reports and a @staticmethod has no
	receiver parameter to omit.  A method wrapped by a descriptor such as
	singledispatchmethod reports through ``__wrapped__'' and the raw def's own
	spec instead, which is why test_method_signatures still sees ``self''."
	^ spec ifNil: [ExecBlock @env0:___pyNone___]

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __text_signature__ [
	"A C function's signature as its docstring declares it -- what
	inspect.signature reads for a builtin.  Only a C extension's function has
	one here; for anything else the attribute is missing, as it is for a
	Python function."

	(self ___shimFunctionAttr___: '__text_signature__') @env0:ifNotNil: [:assoc |
		^ assoc @env0:value].
	^ AttributeError @env0:___signalMissing___: '__text_signature__' on: self

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> __type_params__ [
	"PEP 695: ``f.__type_params__'' for a module-level function or a bound
	method.  Such a def compiles to a Smalltalk method, which cannot carry the
	``___pyTypeParams___:'' cascade a closure does, so the parameter names ride
	the owning class's class-side ___methodTypeParamsTable___ -- the module
	class's for a top-level def -- found the way __code__ finds its PyCode.  The
	empty tuple for a def that declares none, as in CPython.

	Used to be absent altogether, an AttributeError on a module-level def: the
	XFAIL tests/python/type_params.py pinned."

	| found |
	found := importlib @env0:___methodTable___: #'___methodTypeParamsTable___'
		entryFor: selector from: self ___metadataClass___.
	found == nil ifTrue: [found := { nil. nil }].
	^ ExecBlock @env0:___pyTypeParamsForClass___: (found @env0:at: 1)
		name: selector table: (found @env0:at: 2)

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> cache_clear [
	"``@functools.cache`` / ``@lru_cache`` on a METHOD does not yet give a
	working cache wrapper -- class-body method decorators ARE applied now,
	but the lru_cache-on-a-method shape still does not bind correctly (see
	test.test_functools TestLRUC.test_lru_method), so ``self.cached_method``
	can still be a plain BoundMethod.  Callers that invoke
	``self.cached_method.cache_clear()'' (django.apps.registry.
	clear_cache) must still find the selector — Grail never caches, so
	this is a no-op.  Returns None (CPython's cache_clear return)."

	^ None

]

{ #category : 'Grail-Attribute Access' }
BoundMethod >> cache_info [
	"Companion to cache_clear — a zeroed CacheInfo-shaped tuple."

	^ tuple @env0:withAll: #(0 0 nil 0)

]

{ #category : 'Grail-Calling' }
BoundMethod >> value: positional value: kwargs [
	"Forward an indirect call to the underlying receiver/selector.

	Dispatch order (using precomputed selectors — no per-call string building):
	  1. No kwargs and positional count is 0..3: use the precomputed
	     fixed-arity selector (sel0/sel1/sel2/sel3) if the receiver has it.
	  2. Otherwise fall back to the precomputed varargs `_name:kw:`.
	  3. If neither exists, raise via the receiver''s normal DNU path.

	Unbound form (receiver isNil): the BoundMethod represents a bare
	class-body function reference (``class C: def f(self): ...; pair =
	(f,)'') where the eventual call must supply the receiver as the
	first positional arg.  Pop positional[1] as the receiver and
	dispatch with the remaining args.  Matches CPython's unbound-
	function semantics: ``C.__dict__['f'](instance, ...)''."

	| actualReceiver actualArgs nargs fixedSel rcvrClass fixedClass varargsClass
	  pinnedVarargs arityMsg |
	"A module's function, or a @classmethod or @staticmethod of a Python class,
	called before with this many arguments: what that call
	came to (PyKnownCall class >> rememberHandle:count:selector:home:).  No temp of its
	own, for a recursion may go through here."
	actualArgs := System @env0:__sessionStateAt: 29.
	(actualArgs ~~ nil
		and: [(actualArgs := actualArgs @env0:at: 2) ~~ nil
		and: [(actualArgs := actualArgs @env0:at: self otherwise: nil) ~~ nil
		and: [(kwargs == nil or: [kwargs @env0:isEmpty])
		and: [positional @env0:class == Array
		and: [(nargs := positional @env0:size) @env0:< 4
		and: [(fixedSel := actualArgs @env0:at: nargs @env0:+ 1) ~~ nil
		and: [(receiver @env0:class @env0:whichClassIncludesSelector: fixedSel environmentId: 1)
			== (actualArgs @env0:at: nargs @env0:+ 5)]]]]]]]) ifTrue: [
				^ fixedSel == selVarargs
					ifTrue: [receiver @env0:perform: fixedSel env: 1 withArguments: { positional. kwargs }]
					ifFalse: [receiver @env0:perform: fixedSel env: 1 withArguments: positional]].
	receiver @env0:isNil
		ifTrue: [
			actualReceiver := positional @env0:at: 1.
			actualArgs := positional @env0:size @env0:> 1
				ifTrue: [positional @env0:copyFrom: 2 to: positional @env0:size]
				ifFalse: [Array @env0:new].
		]
		ifFalse: [
			actualReceiver := receiver.
			actualArgs := positional.
		].
		"perform:env:withArguments: (primitive 2015, used below) needs an EXACT
		Array; a Python tuple is an Array SUBCLASS and is rejected (it surfaces as
		a spurious selector-not-understood). Normal calls pass a plain-Array arg
		list; when positional is itself a tuple -- e.g. threading
		start_new_thread(fn, ()) re-invokes the target with the () args tuple --
		coerce to an exact Array."
		(actualArgs @env0:class == Array)
			@env0:ifFalse: [actualArgs := Array @env0:withAll: actualArgs].
	"AN EXPLICIT ``C.__init_subclass__()''.  The read binds the implicit
	classmethod to C (definingClass == receiver), and CPython resolves it from
	C ITSELF: a hook C defines, or one a base supplies, runs with cls = C.  The
	fixed-arity lookup below finds ``object class >> __init_subclass__'', the
	class-side no-op, first -- so the call did nothing, and typing's
	NamedTupleMeta, which ends ``nm_tpl.__init_subclass__()'' to give a generic
	NamedTuple its __parameters__, built one without.  A hook compiled
	instance-side below object wins; the automatic PEP 487 call
	(___grailInitSubclass___) is unaffected, as it starts at the superclass."
	(selector == #'__init_subclass__' and: [definingClass == actualReceiver
		and: [actualReceiver @env0:isKindOf: Behavior]]) ifTrue: [ | owner |
			owner := actualReceiver @env0:whichClassIncludesSelector:
				#'___init_subclass__:kw:' environmentId: 1.
			(owner @env0:notNil and: [owner ~~ object]) ifTrue: [
				^ (UnboundMethod definingClass: actualReceiver selector: selector)
					value: (Array @env0:with: actualReceiver) @env0:, actualArgs
					value: kwargs]].
	"RESOLVED BEFORE THE LOOKUPS, not at the perform.  A pinned selector's
	original survives under a ``___grailOrig_'' shadow and the plain one may be
	GONE -- ``del D.add'' removes every arity variant -- so asking whether the
	receiver understands the plain selector answered no and the call raised a
	TypeError about the argument count instead of redirecting.  It only appeared
	to work for a method whose name the receiver still inherited.
	___pinnedSelectorFor___ answers the argument unchanged when nothing is
	pinned, so the common path is one class-variable read."
	pinnedVarargs := self ___pinnedSelectorFor___: selVarargs
		receiver: actualReceiver.
	(kwargs == nil or: [kwargs @env0:isEmpty]) ifTrue: [
		nargs := actualArgs @env0:size.
		fixedSel := self @env0:_selectorForArgCount: nargs.
		fixedSel ifNotNil: [
			fixedSel := self ___pinnedSelectorFor___: fixedSel
				receiver: actualReceiver].
		fixedSel ifNotNil: [
			rcvrClass := actualReceiver @env0:class.
			fixedClass := rcvrClass @env0:whichClassIncludesSelector: fixedSel environmentId: 1.
			fixedClass @env0:notNil ifTrue: [
				"Most-derived definition wins.  A Python override whose
				signature took defaults / *args compiles to the varargs
				`_name:kw:` form; when it lives on a MORE-derived class than
				an inherited fixed-arity selector, it must beat that inherited
				method — otherwise a built-in superclass's fixed-arity method
				(e.g. dict>>get:) shadows the subclass's override (e.g.
				MultiDict>>get).  Same-class or less-derived varargs defers to
				the fixed-arity fast path."
				varargsClass := rcvrClass @env0:whichClassIncludesSelector: pinnedVarargs environmentId: 1.
				(varargsClass @env0:notNil and: [varargsClass @env0:inheritsFrom: fixedClass])
					ifFalse: [
						"The same rule for a def that takes NO parameter: it compiles to
						the bare unary selector and gets no ``_name:kw:'' forwarder, so
						the check above cannot see it, and an inherited PROTOCOL method of
						the called arity ran instead.  A module's ``def __getattr__():''
						lost to object's ``__getattr__:'', so ``m.nope'' (PEP 562) and
						``m.__getattr__('x')'' answered AttributeError where CPython
						raises TypeError (test_module test_module_getattr_errors).  Only
						protocol homes -- object, module and module's ancestors -- are
						asked, and that identity test comes first, so an ordinary call
						pays no method lookup: a responds-to that MISSES, the usual
						answer, re-walks the chain uncached."
						(nargs @env0:> 0
							and: [sel0 @env0:notNil
							and: [self ___unaryDefShadows___: fixedClass in: rcvrClass]]) ifTrue: [
								^ TypeError ___signal___: ((self ___instanceSideArityMessageFor___: actualReceiver
										given: nargs)
									@env0:ifNil: [selector @env0:asString @env0:, '() takes 0 positional arguments but '
										@env0:, nargs @env0:printString
										@env0:, ((nargs @env0:= 1) ifTrue: [' was given'] ifFalse: [' were given'])])].
						(fixedSel == (self @env0:_selectorForArgCount: nargs)
							and: [(receiver @env0:isKindOf: module)
							or: [(receiver @env0:isKindOf: Behavior)
							and: [receiver @env0:inheritsFrom: PythonInstance]]]) ifTrue: [
								PyKnownCall @env0:rememberHandle: self count: nargs
									selector: fixedSel home: fixedClass].
						^ actualReceiver
							perform: fixedSel
							env: 1 withArguments: actualArgs].
			].
		].
	].
	"No fixed-arity form matched and no varargs form exists: raise
	CPython's catchable TypeError (``assertRaises(TypeError,
	math.acos)`` calls a 1-arg module function with 0 args -- the
	blind varargs perform was an uncatchable MNU)."
	((actualReceiver @env0:class @env0:whichClassIncludesSelector: pinnedVarargs environmentId: 1) == nil)
		ifTrue: [
			"Unbound reference whose selector is NOT on the popped receiver's
			class, but IS on a recorded definingClass: invoke it staticmethod-
			style (positional[1] bound to the method's first param, not popped as
			a receiver) -- CPython's `Cls.__dict__['gnv'](name, ...)` semantics.
			Only a class-body plain-def-sibling reference carries definingClass,
			so ordinary BoundMethods (definingClass nil) still raise below."
			(receiver @env0:isNil and: [definingClass @env0:notNil]) ifTrue: [
				^ (UnboundMethod definingClass: definingClass selector: selector)
					value: positional value: kwargs].
			"A BOUND reference whose method lives on a recorded definingClass the
			receiver is not a Smalltalk instance of.  That is what a metaclass
			method reached through its class is: ``Integer.__subclasscheck__''
			for ``class Integer(metaclass=ABC)'' has to run ABC's method with
			Integer as its cls parameter, and Integer is not an instance of ABC
			-- Grail records a metaclass rather than building the class through
			one.  Prepend the receiver and dispatch non-virtually, which is
			exactly what the receiver-less branch above does one slot later.

			Without this the perform below sent __subclasscheck__: to the class
			and died with an uncatchable MessageNotUnderstood on a Metaclass3."
			(receiver @env0:notNil and: [definingClass @env0:notNil]) ifTrue: [
				^ (UnboundMethod definingClass: definingClass selector: selector)
					value: (Array @env0:with: receiver) @env0:, actualArgs
					value: kwargs].
			"A fixed-arity method called with KEYWORDS and no ``_name:kw:''
			companion to bind them -- a class-side one: @classmethod and
			@staticmethod defs get none (instance methods and module functions
			do).  anyio's ``backend_class.run_sync_from_thread(func, args,
			token=...)'' raised here.  Bind the keywords by the compiled
			method's own argument names instead.  Done HERE, on the path that
			was a TypeError, rather than by compiling class-side companions:
			those are found by the instance attribute probe of the metaclass,
			so a base's classmethod outranked a subclass's instance method of
			the same name."
			(kwargs ~~ nil and: [kwargs @env0:isEmpty @env0:not]) ifTrue: [ | bound |
				bound := self ___kwBoundArgsFor___: actualReceiver args: actualArgs kw: kwargs.
				bound == nil ifFalse: [
					^ actualReceiver
						perform: (bound @env0:at: 1)
						env: 1 withArguments: (bound @env0:at: 2)]].
			"A Python def that declares no parameter at all -- the one def with
			no ``_name:kw:'' forwarder -- refuses a keyword as CPython does,
			before it counts the positional arguments."
			(kwargs ~~ nil and: [kwargs @env0:isEmpty @env0:not]) ifTrue: [
				arityMsg := self ___noParameterKeywordMessageFor___: kwargs.
				arityMsg == nil ifFalse: [^ TypeError ___signal___: arityMsg]].
			"A class-side Python def called with the wrong count: CPython's
			message, from its recorded signature (#1484).  Only the cases
			nothing above can describe -- a Smalltalk-native method has no
			signature to read and keeps the generic one below."
			arityMsg := self ___classSideArityMessageFor___: actualReceiver
				given: actualArgs @env0:size.
			arityMsg == nil ifTrue: [
				arityMsg := self ___instanceSideArityMessageFor___: actualReceiver
					given: actualArgs @env0:size].
			arityMsg == nil ifFalse: [^ TypeError ___signal___: arityMsg].
			"A native method with no ``_name:kw:'' entry takes no keyword, and
			CPython says so before it counts (Objects/descrobject.c:267-290,
			method_check_args):
			``[].append(x=1)'' is ``list.append() takes no keyword arguments''."
			(kwargs ~~ nil and: [kwargs @env0:isEmpty @env0:not]) ifTrue: [
				^ TypeError ___signal___: self __qualname__ @env0:asString
					@env0:, '() takes no keyword arguments'].
			TypeError ___signal___: (selector @env0:asString
				@env0:, '() takes a different number of arguments ('
				@env0:, actualArgs @env0:size @env0:printString
				@env0:, ' given)')].
	((kwargs == nil or: [kwargs @env0:isEmpty])
		and: [pinnedVarargs == selVarargs
		and: [(receiver @env0:isKindOf: module)
		or: [(receiver @env0:isKindOf: Behavior)
		and: [receiver @env0:inheritsFrom: PythonInstance]]]]) ifTrue: [
			PyKnownCall @env0:rememberHandle: self count: actualArgs @env0:size selector: selVarargs
				home: (receiver @env0:class @env0:whichClassIncludesSelector: selVarargs environmentId: 1)].
	^ actualReceiver
		perform: pinnedVarargs
		env: 1 withArguments: { actualArgs. kwargs }

]

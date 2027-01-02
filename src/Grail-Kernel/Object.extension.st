Extension { #name : 'Object' }

{ #category : 'Grail-Comparison' }
Object class >> ___builtinValueClass___ [
	"nil: this class is not the root of a builtin's Python subclasses.
	AbstractPyInt, AbstractPyFloat and AbstractPyStr answer the kernel class of
	their builtin's values -- see Object >> ___reflectedFirst___ (#1495)."

	^ nil

]

{ #category : 'Grail-Attribute Access' }
Object class >> ___directCallParse___: aSelector [
	"The Python attribute pyName a direct-call selector spells, as
	{ nameSymbol. isDunder. isKeywordForm. the ``_name:kw:'' selector }, or
	#'___noRecover___' when the selector is not a Python call shape: a bare
	pyName or ``name:'' / ``name:_:'' / ... (every keyword after the first is
	``_''), or the keyword form ``_name:kw:'', whose arguments are the
	positional ones and the keywords; never a ``___''-prefixed Grail protocol
	pyName, so never a dunder's keyword form, which Grail's own protocols probe
	for.  Called once per selector
	-- ___directCallRecover___:args: memoises the answer per session, because
	this string work measured ~900 ns and the whole recovery is on the path of
	every call to a stored callable."

	| s colonIdx pyName parts |
	s := aSelector @env0:asString.
	s @env0:isEmpty ifTrue: [^ #'___noRecover___'].
	colonIdx := s @env0:indexOf: $:.
	pyName := colonIdx @env0:= 0 ifTrue: [s] ifFalse: [s @env0:copyFrom: 1 to: colonIdx @env0:- 1].
	pyName @env0:isEmpty ifTrue: [^ #'___noRecover___'].
	(pyName @env0:size @env0:>= 3 and: [(pyName @env0:copyFrom: 1 to: 3) @env0:= '___'])
		ifTrue: [^ #'___noRecover___'].
	colonIdx @env0:= 0 ifFalse: [
		"``subStrings:'' keeps a trailing EMPTY part (``foo:'' -> ('foo' ''),
		``foo:_:'' -> ('foo' '_' '')), so an empty part is accepted too."
		parts := s @env0:subStrings: $:.
		((parts @env0:at: 2) @env0:= 'kw' and: [pyName @env0:size @env0:> 1 and: [(pyName @env0:at: 1) == $_]])
			ifTrue: [^ { (pyName @env0:copyFrom: 2 to: pyName @env0:size) @env0:asSymbol. false. true.
				aSelector @env0:asSymbol }].
		2 @env0:to: parts @env0:size do: [:i | | part |
			part := parts @env0:at: i.
			(part @env0:isEmpty or: [part @env0:= '_']) ifFalse: [^ #'___noRecover___']]].
	^ { pyName @env0:asSymbol.
		pyName @env0:size @env0:> 4
			and: [(pyName @env0:copyFrom: 1 to: 2) @env0:= '__'
			and: [(pyName @env0:copyFrom: pyName @env0:size @env0:- 1 to: pyName @env0:size) @env0:= '__']].
		false.
		(('_' @env0:, pyName) @env0:, ':kw:') @env0:asSymbol }

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailAttributeHidesMethod___: aName [
	"Does an attribute aName on one of my instances hide a METHOD, mine or an
	ancestor's?  In any of the selectors a def can compile to."

	| sym |
	sym := aName asSymbol.
	^ ((Array with: sym) , (self @env1:___selectorFamilyFor___: sym string: aName asString))
		anySatisfy: [:sel | (self whichClassIncludesSelector: sel environmentId: 1) ~~ nil]

]

{ #category : 'Grail-Slots' }
Object class >> ___grailAttributesSetByType___ [
	"The attributes of this BUILT-IN type whose assignment the type decides for
	itself, in an override of __setattr__:_: or ___pyAttrStore___:put: -- an
	exception's ``args'', which CPython's setter turns into a tuple.  A Python
	subclass that assigns one through ``self'' must get there too, so it never
	gets a slot (___grailDataDescriptorTakes___:in:).  The ones that are only
	refused are in ___grailReadonlyAttributes___ and
	___grailUnwritableAttributes___."

	^ #()

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailClassAttrSetterDiverts___ [
	"Asked on entry by every SYNTHESIZED setter whose selector a Python call can
	also spell -- the class-side class-attribute accessor ``attr:'' ('Grail-Class
	Attrs') and the instance-side @property / @cached_property setters
	('Grail-Property-ReadOnly' / 'Grail-Property-Setter' /
	'Grail-CachedProperty-Setter'), all emitted by ClassDefAst: true when the
	send that reached it is a Python CALL rather than a store -- no Grail store
	(___grailPerformClassAttrSetter___:on:with:) is in progress.  The setter then
	answers ``(self ___pyAttrLoad___: #attr) value: {arg} value: nil'', which is
	what ``Cls.attr(x)'' / ``obj.prop(x)'' means in Python, instead of storing the
	argument or raising ``no setter''.  A user-written @x.setter compiles under
	a selector of its own, which only the generated ``x:'' sends (ClassDefAst >>
	___propertySetterStubSourceFor___:).

	ANSWERING FALSE TAKES THE MARK.  It says that THIS send is a store, and a
	user's setter body runs inside it: left set, the mark made a call in that
	body, ``self.other(x)'', a store into ``other''.
	NOT gated on GRAIL_DIRECT_CALLS: the call reaches the setter from code
	compiled with the flag on, which runs in sessions started with it off too
	(the deployed stdlib, after a default install).  There it stored the
	argument over the attribute.  Every Grail store is marked, whatever the
	flag, so an unmarked send is a call."

	| temps |
	temps := SessionTemps @env0:current.
	(temps @env0:at: #'GrailClassAttrStoring' otherwise: nil) == nil ifTrue: [^ true].
	temps @env0:removeKey: #'GrailClassAttrStoring' ifAbsent: [].
	^ false

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailClassAttrStoring___ [
	"True while ___grailPerformClassAttrSetter___:on:with: is storing through a
	class-side accessor setter -- which is how every Grail store reaches one.
	A PROTOCOL DUNDER's setter asks it (ClassDefAst >> ___isProtocolDunderAttr___:):
	an unmarked send of ``__eq__:'' to a class is ``C == x'', not a store."

	^ (SessionTemps @env0:current @env0:at: #'GrailClassAttrStoring' otherwise: nil) == true

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailClassBodyStoreShadows___: aValue name: aName [
	"GRAIL_DIRECT_CALLS: does a class-body store of aValue under aName shadow a
	compiled method -- i.e. is it worth installing self-send dispatchers for?
	False for the common decorator that answers the very function it was
	handed: ``@abstractmethod'', ``@functools.wraps''-free markers and every
	decorator that sets an attribute and returns its argument store a Bound /
	UnboundMethod for aName's OWN selector, and a dispatcher would only re-send
	to the method it shadows -- at ~0.8 ms of compiles per install, on every
	such def in every stdlib class.

	NOT gated on the flag, for any name.  The flag decides how an ordinary
	``obj.m()'' call compiles, but this runs when the CLASS is created, and the
	calls that will reach it may have been compiled either way: a class created
	in a session started with GRAIL_DIRECT_CALLS=0 is still called by the
	deployed stdlib, compiled with the install's value, where ``o.m(x)'' is the
	direct send that only a dispatcher routes to the stored wrapper.  A DUNDER
	was shadowed whatever the flag said even before: repr(), len(), ``a + b''
	send the compiled selector (CPython looks special methods up on the TYPE,
	which is the same thing), so with the flag off a decorated ``__repr__'' was
	stored and never run -- reprlib.recursive_repr's wrapper sat on the class
	while repr() recursed through the raw method (test_reprlib's
	test_recursive_repr, a hard stack overflow rather than a RecursionError)."

	| sel base fn |
	(self ___grailDescriptorNameKeepsItsMethod___: aName) ifTrue: [^ false].
	(self ___grailStoredValueIsAProperty___: aValue) ifTrue: [^ false].
	"Descriptors stored by a class body (functools.singledispatchmethod, a
	user __get__ class) shadow the compiled method too -- ___grailCallOverride___
	binds them through __get__."
	fn := aValue.
	(object @env0:___grailIsBindingDescriptor___: aValue) ifTrue: [
		"A staticmethod / classmethod wrapper around aName's OWN def (Grail wraps
		every enum _generate_next_value_ that way, and ``m = staticmethod(m)'' is
		the pre-decorator idiom) is the same no-op store as the bare def: look
		through __func__ and let the selector test below decide."
		fn := [aValue @env1:___pyAttrLoad___: #'__func__']
			@env0:on: AbstractException do: [:e | e @env0:return: nil].
		((fn @env0:isKindOf: BoundMethod) or: [fn @env0:isKindOf: UnboundMethod]) ifFalse: [^ true]].
	(fn == aValue and: [(object @env0:___grailIsPatchableCallable___: aValue) not]) ifTrue: [^ false].
	((fn @env0:isKindOf: BoundMethod) or: [fn @env0:isKindOf: UnboundMethod]) ifTrue: [
		sel := fn @env0:selector.
		sel == nil ifTrue: [^ true].
		base := sel @env0:asString.
		(base @env0:indexOf: $:) @env0:> 0 ifTrue: [base := base @env0:copyFrom: 1 to: (base @env0:indexOf: $:) @env0:- 1].
		((base @env0:at: 1) == $_ and: [sel @env0:asString @env0:endsWith: ':kw:'])
			ifTrue: [base := base @env0:copyFrom: 2 to: base @env0:size].
		base @env0:= aName @env0:asString ifTrue: [^ false]].
	^ true

]

{ #category : 'Grail-Attribute Access' }
Object class >> ___grailClassesBelow___ [
	"This class and every class below it on the superclass chain that a Python
	class statement or type() made, in no particular order: the canonical ones,
	imported in this session or not, and the ones this session made.

	What ___grailSlotSubtree___ answers, but without its parents-first order and
	without __subclasses__, whose search for Smalltalk-defined subclasses is
	nearly all of the 4 ms that takes.  Those have no accessor pairs."

	| il found queue |
	il := Python at: #'importlib'.
	found := IdentitySet with: self.
	il ___grailSessionNamespacesDo___: [:ns |
		il ___canonicalClassRegistry___ valuesDo: [:each |
			((each isKindOf: Behavior) and: [each inheritsFrom: self]) ifTrue: [found add: each]]].
	queue := OrderedCollection withAll: found.
	[queue isEmpty] whileFalse: [
		(il ___registeredSubclassesOf___: queue removeFirst) do: [:each |
			((found includes: each) or: [(each inheritsFrom: self) not]) ifFalse: [
				found add: each.
				queue add: each]]].
	^ found

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailClassSideSelectorsForPythonName___: aSymbol [
	"___grailCompiledSelectorsForPythonName___: for a @classmethod or
	@staticmethod: the selectors it compiled to on this class's metaclass, or on
	the nearest one above that has it, as { selector. definingMetaclass } pairs.

	``cls.make(x)'' inside another classmethod is a direct send of make: to the
	class, so it ran the compiled method whatever C.make had been assigned, while
	the attribute read cls.make answered the assigned value.

	Only Python classes' own defs: a built-in's class-side methods are Grail's.
	Not a dunder, nor an enum's _sunder_ hook: the runtime performs the compiled
	method of those itself, some on a receiver that is not of this class (see
	___grailClassBodyStoreShadows___:name:)."

	| pyName found seen walker |
	pyName := aSymbol @env0:asString.
	((pyName @env0:at: 1) == $_ and: [pyName @env0:last == $_]) ifTrue: [^ #()].
	found := OrderedCollection @env0:new.
	seen := IdentitySet @env0:new.
	walker := self.
	[walker ~~ nil and: [walker @env1:___grailIsPythonClass___]] @env0:whileTrue: [ | meta |
		meta := walker @env0:class.
		(self ___grailSelectorsOf___: meta spelling: pyName) @env0:do: [:sel |
			((seen @env0:includes: sel) not
				and: [self @env1:___isPythonSourceMethodCategory___:
					(object @env0:___grailDefCategoryOf___: sel on: meta)]) ifTrue: [
						seen @env0:add: sel.
						found @env0:add: { sel. meta }]].
		walker := walker @env0:superclass].
	^ found @env0:asArray

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailCommittedSelfSendOverrides___ [
	"The committed record of (class -> Python names) whose stores needed a
	self-send dispatcher, or nil before any did.  Read-only: a read never
	creates it (a creation is a write).

	WHY IT IS COMMITTED when the dispatchers are not.  A dispatcher is a
	SESSION method, which is right for a patch -- but an override stored on an
	object that is then committed is DATA, and every later session that uses
	the object needs the dispatcher too.  Measured before this record existed:
	commit ``g.word = f'', and a later session's ``g.word()'' answered the
	override while ``g.greet()'' -- ``self.word()'' -- ran the original.  The
	same holds for a class-body store over a method in a deployed module,
	whose body never re-runs.  So the NAME is recorded -- noted at the store
	and written by the session's next commit (___grailRecordSelfSendOverride___:,
	GrailCommitCoordinator), so a session that never commits writes nothing --
	and each session re-installs the recorded dispatchers
	(___grailInstallRecordedSelfSendOverrides___).
	Reduced-conflict throughout, so two sessions recording different names
	merge; a name already recorded is not written again."

	^ UserGlobals @env0:at: #'GrailCommittedSelfSendOverrides' otherwise: nil

]

{ #category : 'Grail-Attribute Access' }
Object class >> ___grailCompileDataDescriptorNames___: names [
	"Compile this class's own ___grailDataDescriptorNamed___:, true for each of
	names and otherwise what the superclass answers, so that a descriptor a base
	is given later is seen from here too."

	| src lf |
	lf := Character lf asString.
	src := '___grailDataDescriptorNamed___: aSym' , lf.
	names do: [:n |
		src := src , '	aSym == #''' , (n asString copyReplaceAll: '''' with: '''''')
			, ''' ifTrue: [^ true].' , lf].
	src := src , '	^ aSym @env0:isSymbol
		ifTrue: [super ___grailDataDescriptorNamed___: aSym]
		ifFalse: [self ___grailDataDescriptorNamed___: aSym @env0:asSymbol]'.
	^ self ___grailCompileWithStores___: src on: self class category: 'Grail-Data Descriptors'

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailCompiledSelectorsForPythonName___: aSymbol [
	"Every env-1 selector, on this class or inherited, that the Python def
	``aSymbol'' compiled to -- as { selector. definingClass } pairs.

	A def compiles to TWO selectors: the calling-convention ``_spam:kw:'' that
	every keyword or defaulted call reaches, and (when the signature allows it)
	a fixed-arity ``spam'' / ``spam:'' / ``spam:_:'' that a simple positional
	self-send reaches directly.  Both have to be intercepted or the fix would
	depend on how the call happens to be written -- which is exactly the
	inconsistency this whole mechanism exists to remove.
	___grailSelectorMatchesPythonName___:name: is what decides, and says why the
	obvious first-keyword test is wrong.

	INHERITED ONES COUNT.  A ``c.m = f'' on an instance whose class inherits m
	must still be seen by ``self.m()'', and the dispatcher then goes on the
	INSTANCE'S OWN class, overriding the inherited method there.  Putting it
	there rather than on the defining class is what keeps ``super().m()''
	correct: super deliberately starts past the receiver's own class, so it
	reaches the untouched original.

	ALL THREE DEF CATEGORIES, via ___isPythonSourceMethodCategory___:, so that
	member accessors, enum members, slot tables and Grail's own runtime methods
	are never wrapped while every spelling of a def is.  Scoping to
	``Grail-Class Methods'' alone -- which this did -- silently skipped the
	FIXED-ARITY FORWARDERS, and those are not an exotic case: a def that
	compiled as varargs because it has a default argument reaches ``m:'' only
	through a forwarder (ClassDefAst 9.36), so ``def m(self, x, flag=False)''
	kept ignoring its own patch through the very call shape this exists for.
	``Grail-Method Aliases'' -- a class-body ``wrapped = m'' -- is the same
	argument.

	So does the stand-in for a FUNCTION that type() stored in a class it built
	(___grailInstallAttrFunctionForwarder___:value:), @dataclass(slots=True)'s
	among them: it fetches the class's function and knows of no instance.  It
	shares 'Grail-Protocol Forwarders' with the special methods' stand-ins,
	which an instance does not override (___grailTypeAnswersFor___:), hence the
	test of the name.

	A MERGED COPY COUNTS AS WHAT IT IS A COPY OF.  A class with several bases
	runs its own copy of a secondary base's def, filed as 'Grail-MI-Inherited'
	whatever the original was, so its category is the original's
	(___grailDefCategoryOf___:on:).

	@classmethod and @staticmethod compile onto the METACLASS, which this does
	not walk: ___grailClassSideSelectorsForPythonName___: does."

	| found pyName sym setterSym seen walker special |
	pyName := aSymbol @env0:asString.
	sym := pyName @env0:asSymbol.
	setterSym := (pyName @env0:, ':') @env0:asSymbol.
	special := pyName @env0:beginsWith: '__'.
	found := OrderedCollection @env0:new.
	seen := IdentitySet @env0:new.
	"UP THE CHAIN, nearest first.  ``selectorsForEnvironment:'' answers a class's
	OWN selectors, and the commonest patch target is a method the receiver's
	class INHERITS -- a TestCase subclass patching a helper defined on its base,
	or here a plain ``class W(Widget): pass''.  Own-only found nothing for those
	and installed nothing at all, silently.  Nearest wins, so a subclass that
	overrides the method contributes its own version and the base's copy of the
	same selector is skipped."
	walker := self.
	[walker ~~ nil] @env0:whileTrue: [
		"A PROPERTY's methods are not call shapes of a def: attribute reads and
		stores perform them, and a call of the property's value loads it first.  A
		dispatcher over the getter CALLED what
		``C.p = f'' had stored when p was read, and went on doing so once the
		property was back (``'int' object is not callable'')."
		((walker @env0:includesSelector: sym environmentId: 1)
			and: [(walker @env1:___grailWriterOf___: sym)
				@env0:___grailOwnsProperty___: sym setter: setterSym]) ifTrue: [
				seen @env0:add: sym; add: setterSym;
					add: ('_' @env0:, pyName @env0:, ':kw:') @env0:asSymbol].
		(self ___grailSelectorsOf___: walker spelling: pyName) @env0:do: [:sel |
			(seen @env0:includes: sel) ifFalse: [
				| category |
				category := object @env0:___grailDefCategoryOf___: sel on: walker.
				((self @env1:___isPythonSourceMethodCategory___: category)
					or: [(special not and: [category == #'Grail-Protocol Forwarders'])
					or: [(object @env0:___grailModuleFunctionIsPatchable___: sel on: walker)
					or: [object @env0:___grailKernelSelectorIsPatchable___: sel on: walker for: self]]])
					ifTrue: [
						seen @env0:add: sel.
						found @env0:add: { sel. walker }]]].
		walker := walker @env0:superclass].
	^ found @env0:asArray

]

{ #category : 'Grail-Slots' }
Object class >> ___grailCompileForwardingPair___: aName [
	"Compile, on this class, the accessor pair for aName that has no storage of
	its own: ``self.p'' and ``self.p = v'', which the methods of this class and
	its ancestors spell as ``self ___pyattr_p___'' and ``self ___pyattr_p___: v'',
	take the attribute protocol, and so reach a property's getter and setter."

	(self ___grailForwardingPairSources___: aName) do: [:src |
		[self @env1:___compileMethod: src category: 'Grail-Inferred Slots']
			on: AbstractException do: [:ex | ex return: nil]].
	^ self

]

{ #category : 'Grail-Attribute Access' }
Object class >> ___grailCompileWithStores___: aSource on: aSide category: aCategory [
	"Compile aSource on aSide -- this class or its metaclass -- for as long as
	what a store on this class leaves there: a session method when the store is
	session state (Object >> ___classAttrOverlayApplies___:), else a method of the
	class."

	^ (self @env1:___classAttrOverlayApplies___: self)
		ifTrue: [aSide @env1:___compileSessionMethod: aSource category: aCategory]
		ifFalse: [aSide @env1:___compileMethod: aSource category: aCategory]

]

{ #category : 'Grail-Slots' }
Object class >> ___grailDataDescriptorTakes___: aSym in: anMro [
	"Does ``obj.<aSym> = v'', on an instance of mine, go to a DATA DESCRIPTOR
	instead of the instance's own storage?  anMro is my linearization.

	The first class there that holds the name decides, as in CPython
	(Objects/typeobject.c _PyType_Lookup, Objects/object.c
	_PyObject_GenericSetAttrWithDict).  A property, or any other value with a
	__set__ or a __delete__, takes the store; a method, a plain value or a
	descriptor with only a __get__ leaves it to the instance.  A name in
	__slots__ is a descriptor as well, but its accessor pair IS its store, so it
	answers false."

	| attr |
	attr := aSym asString.
	anMro do: [:cls | (cls isKindOf: Behavior) ifTrue: [ | stored |
		stored := cls @env1:___nearestStoredClassAttrFrom___: cls through: cls name: aSym.
		stored == nil ifFalse: [^ cls @env1:___isDataDescriptorValue___: stored].
		((cls class includesSelector: #'___grailOwnPropertyNames___' environmentId: 1)
			and: [cls @env1:___grailOwnPropertyNames___ includes: aSym]) ifTrue: [^ true].
		((cls class includesSelector: #'___pyDeclaredSlotNames___' environmentId: 1)
			and: [cls @env1:___pyDeclaredSlotNames___ includes: aSym]) ifTrue: [^ false].
		((cls includesSelector: #'___pyDefinedClass___' environmentId: 1) not
			and: [(cls ___grailAttributesSetByType___ includes: attr)
				or: [(cls ___grailReadonlyAttributes___ includes: attr)
				or: [cls ___grailUnwritableAttributes___ includes: attr]]]) ifTrue: [^ true].
		(self @env1:___compilesPythonDef___: cls name: aSym) ifTrue: [^ false]]].
	^ false

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailDeclaresProperty___: aSym [
	"Does my own class body declare aSym a @property, by the list ClassDefAst
	records (___grailOwnPropertyNames___)?  A private name is in the list as
	written, not as compiled: ___grailWritesPropertySetter___: is the full
	answer, and takes ten times as long."

	^ (self @env0:class @env0:includesSelector: #'___grailOwnPropertyNames___' environmentId: 1)
		and: [(self @env1:___grailOwnPropertyNames___) @env0:includesIdentical: aSym]

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailDefCategoryOf___: aSelector on: aClass [
	"The category aClass's own env-1 method aSelector is filed under -- or, for
	a copy merged in from a secondary base ('Grail-MI-Inherited'), the category
	of the method it was copied from, on the first class after aClass in its MRO
	that has one; nil when none has any longer.  Not a session method, which has
	no category: it is the dispatcher over the one a class there inherits, put
	there by the store that is asking about this copy."

	| category mro |
	category := aClass @env0:categoryOfSelector: aSelector environmentId: 1.
	category == #'Grail-MI-Inherited' ifFalse: [^ category].
	mro := aClass @env0:isMeta
		ifTrue: [(importlib @env0:___mroOf___: aClass @env0:thisClass)
			@env0:collect: [:each | each @env0:class]]
		ifFalse: [importlib @env0:___mroOf___: aClass].
	mro @env0:do: [:each |
		(each ~~ aClass
			and: [(each @env0:isKindOf: Behavior)
			and: [each @env0:includesSelector: aSelector environmentId: 1]]) ifTrue: [
				category := each @env0:categoryOfSelector: aSelector environmentId: 1.
				(category == #'Grail-MI-Inherited' or: [category == nil]) ifFalse: [^ category]]].
	^ nil

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailDescriptorNameKeepsItsMethod___: aName [
	"Is aName one whose compiled method the runtime itself runs, so that a
	classmethod, staticmethod or other descriptor stored over it gets no
	dispatcher?"

	| str |
	str := aName @env0:asString.
	"__init_subclass__ is run ON THE CLASS through performMethod: (PEP 487's
	implicit classmethod) and has its own DNU dispatch; a dispatcher's
	fall-through ``self ___grailOrig___init_subclass__:'' would be a virtual
	send on the class -- ``a Metaclass does not understand''."
	(str @env0:= '__init_subclass__') ifTrue: [^ true].
	"Never for a SUNDER name (``_generate_next_value_'', ``_missing_'',
	``_value_''): those are enum-protocol hooks that PyEnumTypes performs on a
	FOREIGN receiver (``name'' is the member's name string) through
	with:with:with:performMethod: -- a dispatcher's fall-through is a self-send,
	so on that receiver it is ``a String class does not understand
	#___grailOrig__generate_next_value_:_:_:'' (every test_enum test after the
	first such class, 107 errors on the 9th cut)."
	^ str @env0:size @env0:> 2
		and: [(str @env0:at: 1) == $_
		and: [(str @env0:at: 2) ~~ $_
		and: [str @env0:last == $_]]]

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailDivertCallsToGetattribute___ [
	"Put a self-send dispatcher over every method an instance of this class can
	be sent, because the class, or one it inherits from, defines
	__getattribute__ in Python.

	``o.m(x)'' compiles to the send ``o m: x'', which runs the method and reads
	no attribute, so the class's __getattribute__ never saw the name (#3290).
	Asking at the call would cost every call in the system.  The dispatchers
	that make a send honour ``o.m = f'' stand in the right place already, and
	pay only where they are installed; in such a class they ask
	__getattribute__ instead of looking for a store
	(object >> ___grailGetattributeOverrideFor___:).

	Up the chain to the first class already done, whose dispatchers this one
	inherits, or to object, whose methods are all dunders to Python.

	NOT A NATIVE METHOD WITH NO ARGUMENT (dict.keys).  Grail's own code sends
	those to walk an object, where CPython goes to the C function and asks
	nobody.  Python's ``o.keys()'' reads the attribute and calls it, so only
	``self.keys()'' inside the class still misses.  Nor any other native name
	with a leading underscore, nor a module class, for the reasons in
	___grailKernelSelectorIsPatchable___:on:for:."

	| names walker |
	((self @env0:inheritsFrom: module) or: [self == module]) ifTrue: [^ self].
	names := IdentitySet @env0:new.
	walker := self.
	[walker == nil or: [walker == Object
		or: [walker ~~ self and: [walker ___grailHasGetattributeProbe___]]]] @env0:whileFalse: [
			(self ___grailSelectorsByPythonNameOf___: walker) @env0:keysAndValuesDo: [:pyName :sels |
				((self ___grailString___: pyName startsWith: '__') not
					and: [sels @env0:anySatisfy: [:sel |
						(self @env1:___isPythonSourceMethodCategory___:
								(self ___grailDefCategoryOf___: sel on: walker))
							or: [(pyName @env0:at: 1) ~~ $_
								and: [(sel @env0:asString @env0:includes: $:)
								and: [self ___grailKernelSelectorIsPatchable___: sel on: walker for: self]]]]])
					ifTrue: [names @env0:add: pyName @env0:asSymbol]].
			walker := walker @env0:superclass].
	names @env0:do: [:each | self ___grailInstallSelfSendDispatchers___: each].
	^ self

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailFastOverrideHolderFor___: aSymbol [
	"The fast-path holder for the Python name aSymbol on this class, or nil
	when this class takes the full override probe.

	A holder is a SymbolDictionary binding ___grailFastOverride___ to the
	current override (nil for none).  The dispatcher compiles against it, so
	it reads the override as a literal association; NativeModule >>
	dynamicInstVarAt:put: updates it on every store, so a re-patch or an
	unpatch needs no recompile.  One holder per (class, name), shared by
	every selector spelling of the name.

	Only a NATIVE module qualifies: it has one instance, and Python cannot
	store on its class, so its instance attribute is the only override there
	is.  The holder starts at the value the store that triggered this install
	has already written -- instance stores install after storing."

	| temps reg byName holder |
	(NativeModule ~~ nil and: [self @env0:inheritsFrom: NativeModule]) ifFalse: [^ nil].
	temps := SessionTemps @env0:current.
	reg := temps @env0:at: #'GrailFastOverrideHolders' otherwise: nil.
	reg == nil ifTrue: [
		reg := IdentityKeyValueDictionary @env0:new.
		temps @env0:at: #'GrailFastOverrideHolders' put: reg].
	byName := reg @env0:at: self otherwise: nil.
	byName == nil ifTrue: [
		byName := IdentityKeyValueDictionary @env0:new.
		reg @env0:at: self put: byName].
	holder := byName @env0:at: aSymbol @env0:asSymbol otherwise: nil.
	holder == nil ifTrue: [
		holder := SymbolDictionary @env0:new.
		holder @env0:at: #'___grailFastOverride___'
			put: ((self @env1:instance) @env0:dynamicInstVarAt: aSymbol @env0:asSymbol).
		byName @env0:at: aSymbol @env0:asSymbol put: holder].
	^ holder

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailFirstKeyword___: aSelectorString [
	"aSelectorString up to (not including) its first colon -- all of it for a
	unary selector."

	| idx |
	idx := aSelectorString @env0:indexOf: $:.
	idx @env0:= 0 ifTrue: [^ aSelectorString].
	^ aSelectorString @env0:copyFrom: 1 to: idx @env0:- 1

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailFlushPendingSelfSendOverrides___ [
	"Write every pair this session noted into the committed record, just
	before a commit (GrailCommitCoordinator >> commit:, and the Python-visible
	commit in System.gs).  The pending set is kept: it is emptied only once a
	commit has succeeded (___grailForgetPendingSelfSendOverrides___), so a
	commit that fails on a conflict and is then aborted writes the pairs again
	on the next attempt.  Writing a pair twice is a no-op."

	| pending |
	pending := SessionTemps @env0:current
		@env0:at: #'GrailPendingSelfSendOverrides' otherwise: nil.
	pending == nil ifTrue: [^ self].
	pending @env0:keysAndValuesDo: [:cls :names |
		names @env0:do: [:sym | cls ___grailWriteSelfSendOverride___: sym]].
	^ self

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailForgetPendingSelfSendOverrides___ [
	"A commit carried the pending pairs; drop them."

	SessionTemps @env0:current
		@env0:removeKey: #'GrailPendingSelfSendOverrides' otherwise: nil.
	^ self

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailForgetSelfSendNameConsidered___: aSymbol [
	"I have just been given a method for aSymbol that I lacked when a store of
	the name was considered (___grailSelfSendNameConsidered___:), so the next
	store has to look again."

	| reg |
	reg := SessionTemps current at: self ___grailSelfSendDispatcherKey___ otherwise: nil.
	reg == nil ifTrue: [^ self].
	(reg at: self otherwise: nil) ifNotNil: [:names | names remove: aSymbol ifAbsent: []].
	^ self

]

{ #category : 'Grail-Slots' }
Object class >> ___grailForwardingCandidates___: inferredNames [
	"The attributes whose accessor pair on this class may have to forward to a
	data descriptor (___grailNamesDataDescriptorsTake___:): the ones its methods
	assign through ``self''; the ones whose pair it already has, on a rebuild,
	since the edit may have made one a property here or in an ancestor; and the
	ones its body bound to a value where an ancestor has a pair, as in
	``p = property(...)'' below a class whose methods assign self.p."

	| names meta holder overAPair |
	names := IdentitySet withAll: (inferredNames collect: [:n | n asSymbol]).
	names addAll: self ___grailOwnAccessorPairNames___.
	overAPair := [:n | | getter |
		getter := Symbol _existingWithAll: '___pyattr_' , n , '___'.
		(getter ~~ nil and: [(self whichClassIncludesSelector: getter environmentId: 1) ~~ nil])
			ifTrue: [names add: n]].
	meta := self class.
	(meta selectorsForEnvironment: 1) do: [:sel |
		(sel numArgs = 0
			and: [(meta categoryOfSelector: sel environmentId: 1) = #'Grail-Class Attrs'])
				ifTrue: [overAPair value: sel]].
	holder := [self @env1:___dynInstVars___] on: AbstractException do: [:ex | ex return: nil].
	holder == nil ifFalse: [holder dynamicInstanceVariables do: overAPair].
	^ names asArray

]

{ #category : 'Grail-Attribute Access' }
Object class >> ___grailForwardingPairSources___: aName [
	"The source of the accessor pair for aName that has no storage of its own:
	its getter, then its setter."

	| n getter lf |
	n := aName asString.
	getter := '___pyattr_' , n , '___'.
	lf := Character lf asString.
	^ { getter , lf , '	^ self ___pyAttrLoad___: #''' , n , ''''.
	  getter , ': ___1' , lf , '	self __setattr__: ''' , n , ''' _: ___1' }

]

{ #category : 'Grail-Slots' }
Object class >> ___grailForwardMergedDataDescriptors___ [
	"Put right the slots of a class with several bases, once
	___mergeSecondaryBases___:bases:resolved: has recorded its MRO.

	Its accessor pairs are compiled while the first base is the only one it has
	(___grailInstallInferredSlots___:declared:properties:indexed:), so an
	attribute that a LATER base holds as a property had a slot, and
	``self.p = v'' stored there past the setter.  So did one the first base's
	methods assign, of a class where a later base has the property."

	| mro seen walker |
	mro := (Python at: #importlib) ___mroOf___: self.
	seen := IdentitySet new.
	walker := self.
	[walker == nil or: [walker == Object]] whileFalse: [
		walker ___grailOwnAccessorPairNames___ do: [:attr |
			(seen includes: attr) ifFalse: [
				seen add: attr.
				(self ___grailDataDescriptorTakes___: attr in: mro)
					ifTrue: [self ___grailCompileForwardingPair___: attr]]].
		walker := walker superclass].
	^ self

]

{ #category : 'Grail-Attribute Access' }
Object class >> ___grailForwardRawPairs___: aSym [
	"This class has been given a data descriptor for aSym after it was built.
	``self.<aSym>'' in a method is a send of an accessor pair, and the pair of a
	class whose methods assign the attribute reads and writes its position in the
	object.  Give this class, and every class below it with such a pair of its
	own, one that takes the attribute protocol instead
	(___grailForwardingPairSources___:), which finds the descriptor.

	NOT a pair over a named instVar, which a __slots__ name of a class derived
	from a kernel one has (``class S(Exception): __slots__ = 'x''').  Its setter
	is the one way to store there (Object >> ___pySlotAt___:put:), and the slot's
	own descriptor, which what replaced it may well call, stores by it."

	| getter sources slot |
	getter := Symbol _existingWithAll: '___pyattr_' , aSym asString , '___'.
	getter == nil ifTrue: [^ self].
	sources := self ___grailForwardingPairSources___: aSym.
	slot := '___slot_' , aSym asString , '___'.
	self ___grailClassesBelow___ do: [:cls | | owner |
		owner := cls == self
			ifTrue: [cls whichClassIncludesSelector: getter environmentId: 1]
			ifFalse: [(cls includesSelector: getter environmentId: 1) ifTrue: [cls] ifFalse: [nil]].
		(owner == nil
			or: [(owner compiledMethodAt: getter environmentId: 1) sourceString = (sources at: 1)
			or: [cls allInstVarNames anySatisfy: [:n | n asString = slot]]]) ifFalse: [
				sources do: [:src |
					cls ___grailCompileWithStores___: src on: cls category: 'Grail-Inferred Slots']]].
	^ self

]

{ #category : 'Grail-Attribute Access' }
Object class >> ___grailHasDescriptorGet___: aValue [
	"Does aValue's type have a __get__, in any of the shapes Object >>
	___descriptorGet___: calls?"

	^ (aValue @env1:___respondsTo___: #'__get__:_:')
		or: [(aValue @env1:___respondsTo___: #'___get__:kw:')
		or: [(aValue @env1:___typeDunder___: #'__get__') notNil]]

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailHasGetattributeProbe___ [
	"Do my instances' dispatchers ask __getattribute__ (or a base's do)?"

	| owner |
	owner := self @env0:whichClassIncludesSelector: #'___grailSelfSendOverrideFor___:' environmentId: 0.
	^ owner ~~ nil and: [(owner @env0:categoryOfSelector: #'___grailSelfSendOverrideFor___:' environmentId: 0)
		== #'Grail-Getattribute Probe']

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailHasPythonDefNamed___: aName [
	"Does this class, or a class above it, compile a Python DEF named aName, in
	a class that does not declare aName a @property?  Such a def is what
	``self.k(...)'' in its class is compiled to send directly: ``self k'',
	``self k: x'', or ``self _k: {...} kw: nil'' for a def with defaults or
	``*args''.  Asked when a VALUE takes the name
	(___grailValueTakesADefsCalls___:name:).

	A class that declares the property is passed over, not the end of the walk:
	a property's own accessors are what reads perform, so no dispatcher goes
	over them for a value, and the value-over-property stores take care of it.

	Every def compiles its calling-convention selector ``_k:kw:''
	(CallAst >> varargsSelectorForName:), on the class for an instance method
	and on the metaclass for a @classmethod or @staticmethod, so that one
	selector is the test, and one that was never interned answers at once,
	without making it a Symbol: this is asked for every class-body constant.
	Python classes only, whose methods are the only ones dispatchers go over;
	and never a dunder, which the runtime sends itself
	(___grailDescriptorNameKeepsItsMethod___:)."

	| pyName sym vaSel walker |
	vaSel := Symbol @env0:_existingWithAll: '_' @env0:, aName @env0:, ':kw:'.
	vaSel == nil ifTrue: [^ false].
	"A name that some OTHER class defs (``x'', ``name'') is interned, and the
	walk below costs about a microsecond for it.  The method dictionaries'
	own lookup says no in a few dozen nanoseconds, which matters because an
	instance store of any value that is not callable asks this
	(___grailInstanceValueTakesADefsCalls___:).  So the string tests come
	after it."
	((self @env0:whichClassIncludesSelector: vaSel environmentId: 1) == nil
		and: [(self @env0:class @env0:whichClassIncludesSelector: vaSel environmentId: 1) == nil])
			ifTrue: [^ false].
	pyName := aName @env0:asString.
	((pyName @env0:beginsWith: '__') and: [pyName @env0:endsWith: '__']) ifTrue: [^ false].
	sym := pyName @env0:asSymbol.
	walker := self.
	[walker ~~ nil and: [walker @env1:___grailIsPythonClass___]] @env0:whileTrue: [
		((walker @env0:___grailDeclaresProperty___: sym) not
			and: [(walker @env0:includesSelector: vaSel environmentId: 1)
				or: [walker @env0:class @env0:includesSelector: vaSel environmentId: 1]])
			ifTrue: [^ true].
		walker := walker @env0:superclass].
	^ false

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailInstallGetattributeProbe___ [
	"Make the dispatchers on this class ask its __getattribute__.  A SESSION
	method, as they are, and installed with them, so a later session that
	installs a committed class's dispatchers again gets it too.

	Not for __getattribute__ and __getattr__ themselves.  An attribute read runs
	those two, found on the type and never asked for, as CPython's
	slot_tp_getattr_hook finds them; a read to find the one to run would need it
	again, and that did not end (#3932).  Their dispatchers look where every
	other class's do."

	self ___grailHasGetattributeProbe___ ifTrue: [^ self].
	self @env1:___compileSessionMethod: '___grailSelfSendOverrideFor___: aSymbol
	"Installed by object class >> ___grailInstallGetattributeProbe___."
	(aSymbol == #''__getattribute__'' or: [aSymbol == #''__getattr__''])
		ifTrue: [^ super ___grailSelfSendOverrideFor___: aSymbol].
	^ self @env1:___grailGetattributeOverrideFor___: aSymbol'
		category: 'Grail-Getattribute Probe' scope: nil environmentId: 0.
	^ self

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailInstallOneDispatcher___: aSelector definedIn: definingClass name: aSymbol on: target [
	"Compile the shadow copy and the dispatcher for one selector, on target: this
	class, or its metaclass for a @classmethod or @staticmethod, which Grail
	compiles there (___grailClassSideSelectorsForPythonName___:).

	THE SHADOW IS ``___grailOrig_'', the same name and the same mechanism
	``del D.m'' uses (___pyAttrDelete___, and BoundMethod >>
	___pinnedSelectorFor___:receiver:), and the selector is PINNED here for the
	same reason it is pinned there: a BoundMethod holds a receiver and a
	SELECTOR, so a capture made before the patch would otherwise re-send into
	the dispatcher this is installing.

	That is not a hypothetical.  ``mock.patch.object(obj, 'm', wraps=obj.m)''
	captures ``obj.m'' and then stores a Mock that calls it -- an unbounded
	recursion through the dispatcher, where CPython's captured bound method
	holds the FUNCTION and simply runs the original.  Pinning makes the capture
	resolve to the shadow, which IS the original, so the re-entrance cannot
	happen at all.  The generation stamped on each BoundMethod is what keeps a
	capture made AFTER the patch seeing the patch."

	| orig shadowSel keywords nargs ws argNames fast classSide kwPart |
	orig := definingClass @env0:compiledMethodAt: aSelector environmentId: 1.
	orig == nil ifTrue: [^ self].
	"NOT OVER THE CLASS'S OWN DATA ACCESSOR.  A class body that binds the name
	compiles a class-side accessor pair for it (``m'', ``m:'', Grail-Class
	Attrs), and that setter is a store and a call at once: a Grail store marks
	the session, and anything else diverts to calling the value
	(___grailClassAttrSetterDiverts___).  A dispatcher in front of it took the
	body's next store for a call.  Over a base's @classmethod ``m(cls, p)'',
	``class C(B): m = f; m = g'' left f, and ``m = 1; m = 2'' raised TypeError
	while C was built."
	((target @env0:includesSelector: aSelector environmentId: 1)
		and: [(target @env0:categoryOfSelector: aSelector environmentId: 1) == #'Grail-Class Attrs'])
			ifTrue: [^ self].
	"A Grail-generated method's SELECTOR PATTERN is the first token of its
	source, so prefixing the whole source renames the first keyword and leaves
	the argument names, the body and every other keyword untouched.  The copy
	goes through importlib's copier: a TEXT method is recompiled from its
	source, prefixed; an IR-built method (GRAIL_IR_CODEGEN) has PYTHON for its
	sourceString and is generated from its IR under the shadow selector
	instead -- prefixing its source compiled nothing, the fall-through DNU'd,
	and a metaclass storing the body's defs recursed here."
	shadowSel := ('___grailOrig_' @env0:, aSelector @env0:asString) @env0:asSymbol.
	"NEVER OVERWRITE A SHADOW THIS CLASS ALREADY OWNS.  What answers to the
	selector NOW, after an earlier install, is the DISPATCHER -- shadowing that
	would make the dispatcher's own fall-through send reach itself.  An
	existing shadow is already the pristine original, which is exactly what
	is wanted.

	OWNED means in THIS class's own method dictionary (includesSelector:,
	which sees a session method too), not ``whichClassIncludesSelector:
	answers self'': that primitive answers a method's inClass, and an IR
	shadow is the DEFINER's method shared under the shadow key, on the
	definer or on a subclass alike (importlib ___copySessionMethod___:...,
	P2.3b)."
	(target @env0:includesSelector: shadowSel environmentId: 1)
		ifFalse: [
			importlib @env0:___copySessionMethod___: aSelector from: definingClass to: target
				prefix: '___grailOrig_'].
	"NO SHADOW, NO DISPATCHER.  The copier compiles nothing for a method whose
	source is not Grail-generated text (a kernel .gs method); a dispatcher
	whose fall-through has nowhere to go is the
	MNU the 9th cut showed on every later enum class.  Leave the original in
	place instead -- the store is still visible through the loader.  Owned
	in this class's own dictionary, as above: a shadow shared from the
	definer answers the definer to whichClassIncludesSelector:."
	(target @env0:includesSelector: shadowSel environmentId: 1)
		ifFalse: [^ self].
	BoundMethod @env1:___grailPinDispatched___: aSelector in: target.
	"A VARARGS def ``_m: pos kw: kw'' ends in the forward ``^ self m: a b'' to its
	fixed-arity twin.  In the shadow that forward must reach the twin's SHADOW,
	not the dispatcher now answering to ``m:'' -- otherwise a decorator that
	captured the function before the store (test.support.subTests, any wrapper
	stored at class-build time) runs wrapper -> pinned shadow -> forward ->
	dispatcher -> wrapper without end.  The forward is the source's last
	``^ self <name>'' token; an IR-built shadow has Python for its source, so
	the marker is absent there and nothing is rewritten."
	((aSelector @env0:asString @env0:endsWith: ':kw:')
		and: [(aSelector @env0:asString @env0:at: 1) == $_]) ifTrue: [
		| sh src |
		sh := target @env0:compiledMethodAt: shadowSel environmentId: 1 otherwise: nil.
		src := sh @env0:isNil ifTrue: [nil] ifFalse: [sh @env0:sourceString].
		src @env0:isNil ifFalse: [
			src := self ___grailKeywordForm___: src @env0:asString
				forwarding: aSymbol @env0:asString under: '___grailOrig_'].
		src @env0:isNil ifFalse: [
			"With the original's scope: a method from exec'd source reads the
			exec's globals through it (Behavior >> ___grailRememberCompileScope___:)."
			target @env1:___compileSessionMethod: src category: 'Grail-Dynamic Rebinding Originals'
				scope: (importlib @env0:___copyScopeFor___: sh in: definingClass)]].
	keywords := aSelector @env0:asString @env0:subStrings: $:.
	nargs := aSelector @env0:asString @env0:occurrencesOf: $:.
	argNames := Array @env0:new: nargs.
	1 to: nargs do: [:i | argNames @env0:at: i put: '___a' @env0:, i @env0:printString @env0:, '___'].
	ws := WriteStream @env0:on: String @env0:new.
	nargs @env0:= 0
		ifTrue: [ws nextPutAll: aSelector @env0:asString]
		ifFalse: [
			1 to: nargs do: [:i |
				i @env0:> 1 ifTrue: [ws nextPut: $ ].
				ws nextPutAll: (keywords @env0:at: i); nextPutAll: ': ';
					nextPutAll: (argNames @env0:at: i)]].
	"Standing in for a CALL FORWARDER it is marked as one: ``m'' and ``m:'' are
	two argument counts of one function, and as two plain methods they read as
	a property's getter and setter (___grailIsCallForwarder___:or:in:)."
	(self @env1:___grailForwardsCall___: aSelector in: definingClass) ifTrue: [
		ws nextPutAll: '
	<grailCallForwarder>'].
	"THE FAST PATH, for a NATIVE module (NativeModule): it has exactly one
	instance, and Python cannot store on its class (``type(builtins)'' is
	``module''), so an override there is the instance attribute and nothing
	else.  The dispatcher reads it straight from a literal -- an association
	in a per-(class, name) holder that NativeModule >> dynamicInstVarAt:put:
	keeps current -- instead of walking the instance and every class in the
	chain on each call.  Everywhere else the full probe stays, because an
	instance attribute on ONE object must not reach its siblings."
	classSide := target ~~ self.
	fast := classSide ifTrue: [nil] ifFalse: [self @env0:___grailFastOverrideHolderFor___: aSymbol].
	ws nextPutAll: '
	| ___ov___ |
	___ov___ := '.
	fast == nil
		ifTrue: [
			ws nextPutAll: (classSide
				ifTrue: ['self @env0:___grailClassSideOverrideFor___: #''']
				ifFalse: [(object @env0:___grailIsSpecialName___: aSymbol)
					ifTrue: ['self @env0:___grailTypeOverrideFor___: #''']
					ifFalse: ['self @env0:___grailSelfSendOverrideFor___: #''']]).
			ws nextPutAll: aSymbol @env0:asString.
			ws nextPutAll: '''']
		ifFalse: [ws nextPutAll: '___grailFastOverride___'].
	ws nextPutAll: '.
	___ov___ == nil ifTrue: [^ self '.
	nargs @env0:= 0
		ifTrue: [ws nextPutAll: shadowSel @env0:asString]
		ifFalse: [
			| skw |
			skw := shadowSel @env0:asString @env0:subStrings: $:.
			1 to: nargs do: [:i |
				i @env0:> 1 ifTrue: [ws nextPut: $ ].
				ws nextPutAll: (skw @env0:at: i); nextPutAll: ': ';
					nextPutAll: (argNames @env0:at: i)]].
	ws nextPutAll: '].
	^ '.
	classSide
		ifTrue: [ws nextPutAll: '(self @env1:___classChainValue___: (___ov___ @env0:at: 2)) @env1:value: ']
		ifFalse: [
			ws nextPutAll: 'self @env0:___grailCallOverride___: '.
			ws nextPutAll: (fast == nil ifTrue: ['___ov___'] ifFalse: ['{ false. ___ov___ }']).
			ws nextPutAll: ' name: #'''.
			ws nextPutAll: aSymbol @env0:asString.
			ws nextPutAll: ''' args: '].
	kwPart := classSide ifTrue: [' value: '] ifFalse: [' kw: '].
	"The varargs selector already HAS the positional array and the keyword dict
	as its two arguments; every other shape passes its arguments positionally."
	(aSelector @env0:asString @env0:endsWith: ':kw:')
		ifTrue: [
			ws nextPutAll: (argNames @env0:at: 1); nextPutAll: kwPart;
				nextPutAll: (argNames @env0:at: 2)]
		ifFalse: [
			ws nextPut: ${; nextPut: $ .
			1 to: nargs do: [:i |
				ws nextPutAll: (argNames @env0:at: i); nextPutAll: '. '].
			ws nextPutAll: '}'; nextPutAll: kwPart; nextPutAll: 'nil'].
	"A SESSION method (Behavior >> ___compileSessionMethod:category:scope:):
	the patch that asked for it is this session's, so the dispatcher is too.
	Nothing is committed, no other session pays for it, and two sessions
	patching one class cannot conflict."
	target @env1:___compileSessionMethod: ws contents category: 'Grail-Class Methods' scope: fast.
	"Per-session tally of installs, so a fixture or a suite run can report how
	often a callable store actually shadowed a compiled method."
	SessionTemps @env0:current @env0:at: #'GrailSelfSendDispatcherInstalls'
		put: (SessionTemps @env0:current @env0:at: #'GrailSelfSendDispatcherInstalls' otherwise: 0) @env0:+ 1.
	^ self

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailInstallRecordedSelfSendOverrides___ [
	"Once per session: install the session dispatchers for every recorded
	(class, name), so an override committed in an earlier session reaches this
	session's self-sends.  Called from the two points every Python execution
	passes before it can reach a committed object -- importlib's per-session
	registry check and the session's first native-module singleton.  A class
	the record names but a later install replaced is skipped: it is not the
	class any live code runs."

	| temps reg |
	temps := SessionTemps @env0:current.
	(temps @env0:at: #'GrailRecordedDispatchersInstalled' otherwise: nil) == true
		ifTrue: [^ self].
	"A record from before the last install names classes that install
	replaced, and importlib's generation check is about to wipe it: not yet
	current, so not yet done -- the check calls back once it has decided."
	(UserGlobals @env0:at: #'GrailCanonicalDeployGeneration' otherwise: nil)
		= (UserGlobals @env0:at: #'GrailRuntimeGeneration' otherwise: 0)
			ifFalse: [^ self].
	temps @env0:at: #'GrailRecordedDispatchersInstalled' put: true.
	reg := self ___grailCommittedSelfSendOverrides___.
	reg == nil ifTrue: [^ self].
	"A TypeError too: the shadow of an IR method whose class cannot be rebuilt
	from its source (changed or gone since the override was committed) is
	refused (importlib ___irCopyRefused___:site:onto:, P2.3b).  That costs
	the override its dispatcher, as a raise at the store does, and must not
	cost the session its first Python execution."
	"Each class's selectors are listed and taken apart once for the whole of it
	(___grailSelectorsOf___:spelling:).  Done again for every name, that was four
	fifths of a new session's start when the record held 2,500 names (#2454)."
	temps @env0:at: #'GrailSelectorsByPythonName' put: IdentityKeyValueDictionary @env0:new.
	[reg @env0:keysAndValuesDo: [:cls :names |
		names @env0:asIdentitySet @env0:do: [:sym |
			[cls ___grailInstallSelfSendDispatchers___: sym]
				@env0:on: Error, TypeError do: [:e | e @env0:return: nil]]]]
		@env0:ensure: [temps @env0:removeKey: #'GrailSelectorsByPythonName' ifAbsent: []].
	^ self

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailInstallSelfSendDispatchers___: aSymbol [
	"Make ``self.<aSymbol>(...)'' inside this class's own methods honour an
	override, by replacing the compiled method the self-send resolves to.

	WHY THE CALL SITE CANNOT DO IT.  ``self.m(x)'' compiles to a plain Smalltalk
	send, which is the single hottest shape in the system; a guard there costs
	47% of a full Python call, measured, on EVERY intra-object call in the
	corpus whether anything is ever patched or not.  Replacing the method the
	send resolves to moves the whole cost to patch time: unpatched code compiles
	and runs byte-identically.

	HOW.  The original is recompiled under a shadow selector -- its source is
	prefixed with ``___grailOrig_'', which renames the first keyword and nothing
	else, because a Grail-generated method's pattern is its first token.  A
	dispatcher then takes the original selector, probes for an override and
	falls through to the shadow when there is none.  The shadow is a real
	method, so the fall-through is an ordinary send with no registry to keep in
	step and no way to loop.

	ANSWERS FALSE when there is nothing to do -- no compiled method of that name,
	or this class has already been asked about it.

	NOTED BEFORE THE SCAN, and for both answers.  Before, so a store triggered
	from inside the compile cannot start a second install of the same name; for
	both, so a name that is not a method is scanned once rather than on every
	store (see ___grailSelfSendNameConsidered___:).

	ONE HANDLER, and it is at the CALL SITE in ___pyAttrStore___ rather than
	around each selector here -- two nested ones made a genuine breakage in this
	machinery invisible.  It still is quiet: because the name is noted before
	the scan, a raise anywhere below disables the override for that name for the
	rest of the session.  That is the deliberate trade -- the alternative is
	un-noting so a later store retries, which turns a permanently broken case
	into a chain-wide selector scan on every store -- but it does mean the SUnit
	suite, not this method, is what tells you the mechanism has stopped
	working."

	| sym pairs classPairs |
	sym := aSymbol @env0:asSymbol.
	(self ___grailSelfSendNameConsidered___: sym) ifTrue: [^ false].
	self ___grailNoteSelfSendNameConsidered___: sym.
	pairs := self ___grailCompiledSelectorsForPythonName___: sym.
	classPairs := self ___grailClassSideSelectorsForPythonName___: sym.
	(pairs @env0:isEmpty and: [classPairs @env0:isEmpty]) ifTrue: [^ false].
	(pairs @env0:isEmpty not and: [self ___grailTakesOverAttributeReads___])
		ifTrue: [self ___grailInstallGetattributeProbe___].
	pairs @env0:do: [:each |
		self ___grailInstallOneDispatcher___: (each @env0:at: 1)
			definedIn: (each @env0:at: 2) name: sym on: self].
	classPairs @env0:do: [:each |
		self ___grailInstallOneDispatcher___: (each @env0:at: 1)
			definedIn: (each @env0:at: 2) name: sym on: self @env0:class].
	"This class has selectors it did not have, so an index of it is out of date."
	(SessionTemps @env0:current @env0:at: #'GrailSelectorsByPythonName' otherwise: nil)
		@env0:ifNotNil: [:index |
			index @env0:removeKey: self ifAbsent: [].
			index @env0:removeKey: self @env0:class ifAbsent: []].
	(self @env0:inheritsFrom: NativeModule) ifTrue: [
		self ___grailRelinkNativeShadows___: pairs].
	self ___grailRecordSelfSendOverride___: sym.
	^ true

]

{ #category : 'Grail-Attribute Access' }
Object class >> ___grailInstancesHaveNoDict___ [
	"True for a built-in type whose instances CPython gives no __dict__, so an
	attribute nothing on the type claims cannot be stored on one: object
	itself, and the containers that say so themselves.  Only the exact class
	answers: a Python subclass of one has a __dict__.  GemStone hangs a
	dynamic instVar on any object that is not special or invariant, which is
	how ``object().foo = 12'' and ``[].foo = 1'' were stored (test_descr
	test_object_class)."

	^ self == Object

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailInstanceValueTakesADefsCalls___: aName [
	"Does a value that is NOT callable, stored on one of my instances under
	aName, stand over a Python def of that name, so that the def's calls have
	to find it?

	``o.b = 3'', ``self.b = None'' in a method, or ``o.__dict__['b'] = 'x''',
	over ``def b(self, p)'': CPython's ``o.b(7)'' and ``self.b(7)'' find the
	instance's own attribute first and call it, so they raise ``TypeError:
	'int' object is not callable''.  Grail compiles both to the send
	``o b: 7'', which ran the def.

	Every such value counts, unlike a store on the class
	(___grailValueTakesADefsCalls___:name:): an instance attribute is never
	bound, so a classmethod or a property held by the instance is called as it
	is, and is no more callable than 3.  Callables and classes have already
	gone their own way (Object >> ___grailNoteInstanceOverride___:value:).

	CHEAP FOR A NAME NO DEF HAS.  This is asked for every non-callable stored
	through ___pyAttrStore___:put: -- ``o.x = 1'' outside a method, setattr, a
	``__dict__'' store -- and ___grailHasPythonDefNamed___: answers it in a
	symbol-table probe and two method lookups when no class of mine defs the
	name (about 0.2 us, against about 2 us for the store).  Never a dunder,
	which the runtime sends itself.

	A SUNDER name counts, as it does for a callable stored on an instance.  A
	store on a CLASS leaves those alone because enum performs its hooks there
	on a foreign receiver (___grailDescriptorNameKeepsItsMethod___:), but an
	instance's own attribute is never what such a hook is."

	^ self ___grailHasPythonDefNamed___: aName

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailIsBindingDescriptor___: aValue [
	"A Python-level descriptor: not a function / block / method wrapper / bound
	method / class, and its class answers __get__ in env 1 (fixed or varargs
	spelling).

	A bound method (MethodBinding, ``A.m.__get__(a)'') has a __get__ since
	#3160, but it answers the method itself, so there is nothing to bind.  It
	stays out, so that the class-store tests and importlib's forwarders take it
	for the callable value they did before it had one."

	| cls |
	aValue == nil ifTrue: [^ false].
	((aValue @env0:isKindOf: ExecBlock) or: [(aValue @env0:isKindOf: BoundMethod)
		or: [(aValue @env0:isKindOf: UnboundMethod) or: [(aValue @env0:isKindOf: MethodBinding)
		or: [aValue @env0:isKindOf: Behavior]]]])
			ifTrue: [^ false].
	cls := aValue @env0:class.
	^ ((cls @env0:whichClassIncludesSelector: #'__get__:_:' environmentId: 1) ~~ nil)
		or: [(cls @env0:whichClassIncludesSelector: #'___get__:kw:' environmentId: 1) ~~ nil]

]

{ #category : 'Grail-Attribute Access' }
Object class >> ___grailIsDataDescriptor___: aValue [
	"Is aValue, bound as a class attribute, a data descriptor (Object >>
	___isDataDescriptorValue___:)?  Asked of every value a class binds, so
	whatever cannot be one is turned away first: only a property and an instance
	of a Python class can."

	(aValue isKindOf: AbstractPropertyDescriptor) ifTrue: [^ true].
	(aValue isKindOf: PythonInstance) ifFalse: [
		(aValue == nil or: [aValue isSpecial
			or: [(aValue isKindOf: Behavior)
			or: [aValue class @env1:___grailIsPythonClass___ not]]]) ifTrue: [^ false]].
	^ aValue @env1:___isDataDescriptorValue___: aValue

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailIsModuleDataAccessor___: aSelector on: ownerClass [
	"Is aSelector a native module's DATA ACCESSOR -- the unary method that
	answers a value attribute (sys.path, math.pi, enum.Enum) -- rather
	than one of its functions?

	A store of a FUNCTION over such a name must not put a call dispatcher on
	the accessor.  The dispatcher answers ``override(*no args*)'', which is
	right for ``os.getcwd = fake'' and wrong for a value: after ``sys.excepthook
	= hook'' Smalltalk's ``sys excepthook'' RAN the hook and answered None, and
	so did every accessor once a function had been assigned to it (issue
	#1954; excepthook itself is no accessor now, but the call sys.excepthook(),
	#3537).  The accessor reads what Python stored itself
	(module >> ___dataGlobalAt___:), so it needs no dispatcher.

	The call forms of the same name are untouched: ``excepthook:_:_:'' still
	takes a dispatcher, so ``sys excepthook: t _: v _: tb'' still reaches the
	assigned hook.

	By CATEGORY, as Object >> ___pyAttrLoad___: tells a module's value from its
	0-argument function, but as an explicit list of the VALUE categories rather
	than its ``not a function category'': a unary function filed somewhere
	unlisted keeps the patching it has today.  A value filed somewhere unlisted
	is the mistake to avoid: ``del warnings.defaultaction'' put a dispatcher on
	that accessor, which then CALLED the 'default' it stores (#3567).
	ModuleAttrReassignTestCase>>testEveryValueAccessorIsListed compares this
	list with what the attribute read takes for a value."

	(aSelector @env0:numArgs @env0:= 0) ifFalse: [^ false].
	^ #('Grail-Accessors' 'Grail-Constants' 'Grail-Mathematical Constants'
		'Grail-Module accessors' 'Grail-Type Accessors' 'Grail-Path Module'
		'Grail-Metadata' 'Grail-Internal API' 'Grail-Public' 'Grail-Private'
		'Grail-Introspection') @env0:includes:
			((ownerClass @env0:categoryOfSelector: aSelector environmentId: 1)
				@env0:ifNil: ['']) @env0:asString

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailIsPatchableCallable___: aValue [
	"Is this stored value worth checking for a method it might shadow?

	The whole mechanism exists for monkey-patching -- assigning a function, a
	lambda, a bound method or a Mock over a name the class compiles as a method.
	Everything else is an ordinary data attribute, and this runs on EVERY
	``___pyAttrStore___'', so what it costs for ``self.count = 0'' is what it
	costs the corpus.

	WHAT IT COSTS, stated rather than asserted.  A function, bound method or
	unbound method answers on one ``isKindOf:''; a class is rejected on a
	second.  Everything else -- every integer, string, list and dict a program
	ever stores -- reaches the __call__ probe and pays up to three method-
	dictionary lookups.  That is the price of admitting Mocks, which are
	ordinary Python instances carrying __call__ and are precisely the shape
	``mock.patch.object'' installs.

	The probe is ``whichClassIncludesSelector:environmentId:'' and not
	``___respondsTo___:'' deliberately: the latter expands each name into its
	seven-selector family and can raise, so it needed an exception handler
	around the whole test.  A dictionary lookup answers the same question here,
	cannot raise, and does not need one."

	| cls |
	aValue == nil ifTrue: [^ false].
	(aValue @env0:isKindOf: ExecBlock) ifTrue: [^ true].
	(aValue @env0:isKindOf: BoundMethod) ifTrue: [^ true].
	(aValue @env0:isKindOf: UnboundMethod) ifTrue: [^ true].
	"A CLASS stored over a name is not the shape this serves, and
	``self.cls = SomeClass'' is common enough that scanning selectors for it
	would be a real cost for no benefit."
	(aValue @env0:isKindOf: Behavior) ifTrue: [^ false].
	cls := aValue @env0:class.
	((cls @env0:whichClassIncludesSelector: #'___call__:kw:' environmentId: 1)
		~~ nil) ifTrue: [^ true].
	((cls @env0:whichClassIncludesSelector: #'__call__:' environmentId: 1)
		~~ nil) ifTrue: [^ true].
	^ (cls @env0:whichClassIncludesSelector: #'__call__' environmentId: 1) ~~ nil

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailKernelSelectorIsPatchable___: aSelector on: ownerClass for: installingClass [
	"GRAIL_DIRECT_CALLS: may a store over the Python name that aSelector spells
	shadow this INHERITED KERNEL method too?  ``Cls.__reduce_ex__ = f'' then
	``member.__reduce_ex__(p)'' compiles to a direct send that lands on
	object>>__reduce_ex__: -- a Grail runtime method, not a class-body def, so
	the Python-source category filter skipped it and nothing shadowed it; the
	legacy load-then-call had found the stored f.  Yes when the owner is not
	a Python-defined class (those are covered by the category rule), and the
	selector is not one with a DNU protocol of its own: the binary-operator
	dunders (___tryBinaryDunderDNU___'s reflected fallback), the item dunders
	(their catchable TypeErrors), the call protocol, and Grail's ``___'' names.
	Whatever the flag says: the store runs in this session, but the direct
	sends it must shadow may have been compiled with the flag on in another
	(the deployed stdlib, after a default install)."

	| s |
	(ownerClass @env0:inheritsFrom: PythonInstance) ifTrue: [^ false].
	ownerClass == PythonInstance ifTrue: [^ false].
	"Never onto a MODULE class: ``builtins.len = f'' would put a dispatcher on
	builtins>>len:, whose override probe then finds the module's own lazily
	cached BoundMethod for len and re-sends -- 217 RecursionErrors in the
	first suite run with this rule.  Module attributes are read through the
	module's own protocol, not through direct sends to its defs."
	((installingClass @env0:inheritsFrom: module) or: [installingClass == module]) ifTrue: [^ false].
	s := aSelector @env0:asString.
	(s @env0:size @env0:>= 3 and: [(s @env0:copyFrom: 1 to: 3) @env0:= '___']) ifTrue: [^ false].
	"No DUNDER family at all: an explicit dunder call keeps load-then-call
	(CallAst exclusion 8), so the only env-1 sends of a dunder are Grail's own
	protocol code, which already consults the class dict where CPython does
	(Enum.___grailFindDataRepr: walks the ___dynInstVars___ holder for the
	@dataclass __repr__; a dispatcher over object>>__repr__ on the data mixin
	made the member print the mixin's full repr instead)."
	"Nor a SUNDER family (``_generate_next_value_'', ``_missing_''): those are
	enum-protocol hooks Grail's own machinery (PyEnumTypes) resolves by class
	walk and performs itself; a class-body def of one is stored AND compiled,
	and the 9th cut's shadow of the kernel implementation compiled on a class
	the later perform never reaches (107 test_enum errors: ``String class does
	not understand #___grailOrig__generate_next_value_:_:_:'')."
	(s @env0:size @env0:> 2
		and: [(s @env0:at: 1) == $_
		and: [(s @env0:at: 2) ~~ $_
		and: [(s @env0:indexOf: $:) @env0:= 0
			ifTrue: [(s @env0:at: s @env0:size) == $_]
			ifFalse: [(s @env0:at: (s @env0:indexOf: $:) - 1) == $_]]]])
				ifTrue: [^ false].
	(s @env0:size @env0:> 4
		and: [(s @env0:copyFrom: 1 to: 2) @env0:= '__'
		and: [(s @env0:indexOf: $:) @env0:= 0
			ifTrue: [(s @env0:copyFrom: s @env0:size - 1 to: s @env0:size) @env0:= '__']
			ifFalse: [(s @env0:copyFrom: (s @env0:indexOf: $:) - 2 to: (s @env0:indexOf: $:) - 1) @env0:= '__']]])
				ifTrue: [^ false].
	(#(#'__add__:' #'__and__:' #'__divmod__:' #'__floordiv__:' #'__lshift__:' #'__matmul__:' #'__mod__:'
		#'__mul__:' #'__or__:' #'__pow__:' #'__radd__:' #'__rand__:' #'__rfloordiv__:'
		#'__rdivmod__:' #'__rlshift__:' #'__rmatmul__:' #'__rmod__:' #'__rmul__:' #'__ror__:' #'__rpow__:'
		#'__rrshift__:' #'__rshift__:' #'__rsub__:' #'__rtruediv__:' #'__rxor__:' #'__sub__:'
		#'__truediv__:' #'__xor__:'
		#'__getitem__:' #'__setitem__:_:' #'__delitem__:' #'__contains__:'
		#'value:value:' #'__call__:' #'__init__' #'__new__' #'__new__:')
			@env0:includes: aSelector) ifTrue: [^ false].
	^ true

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailKeywordForm___: aSource forwarding: aName under: aPrefix [
	"aSource, a def's keyword form ``_m: pos kw: kw'', with the send it ends in,
	``^ self m: a b'', going to aPrefix , aName instead; nil when there is no such
	send.  One that holds the def's body has none, nor has an IR-built one, whose
	source is Python."

	| marker index last next |
	marker := '^ self ' , aName.
	last := 0.
	index := aSource findString: marker startingAt: 1.
	[index > 0] whileTrue: [
		last := index.
		index := aSource findString: marker startingAt: index + 1].
	last = 0 ifTrue: [^ nil].
	next := last + marker size.
	(next > aSource size or: [(aSource at: next) isAlphaNumeric not]) ifFalse: [^ nil].
	^ (aSource copyFrom: 1 to: last + 6) , aPrefix , (aSource copyFrom: last + 7 to: aSource size)

]

{ #category : 'Grail-Attribute Access' }
Object class >> ___grailMarkDataDescriptors___ [
	"Record which names this class holds a data descriptor for, when it has just
	been built or its bases have changed (___grailDataDescriptorNamed___:).

	The record is a class-side method, so a subclass inherits it.  It does not
	reach a class through a SECONDARY base, whose metaclass is off the chain, so
	the names of every class in the MRO that the chain misses are included."

	| names reachers |
	names := self ___grailOwnDataDescriptorNames___.
	reachers := SessionTemps current at: #'GrailOffChainReachers' otherwise: nil.
	(reachers ~~ nil and: [reachers includes: self]) ifTrue: [
		((Python at: #'importlib') ___mroOf___: self) do: [:each |
			((each isKindOf: Behavior)
				and: [(self == each or: [self inheritsFrom: each]) not
				and: [each class includesSelector: #'___grailDataDescriptorNamed___:' environmentId: 1]])
					ifTrue: [names addAll: each ___grailOwnDataDescriptorNames___]]].
	names isEmpty ifFalse: [self ___grailCompileDataDescriptorNames___: names].
	^ self

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailModuleFunctionIsPatchable___: aSelector on: ownerClass [
	"GRAIL_DIRECT_CALLS: is aSelector a top-level ``def'' of a .py MODULE, so
	that a runtime store ``mod.f = g'' must shadow it?

	With the flag on, ``x.f(a)'' on a receiver the compiler cannot see is a
	module -- a module held in a global or an attribute: _py_warnings' ``_wm'',
	test_warnings' ``self.module'' -- compiles to the direct send ``x f: a'', and
	a module's top-level def IS a method of its class.  The send ran the
	compiled def and ignored an attribute stored over it, where the
	load-then-call found the store: catch_warnings(record=True) sets
	``_showwarnmsg_impl = log.append'' on the module, _py_warnings then called
	``_wm._showwarnmsg_impl(msg)'', and every warning was printed instead of
	recorded (52 test_warnings failures).

	Top-level defs are filed under 'Grail-Methods' (importlib), not a class-body
	category, so the ordinary rule never saw them.  NativeModule classes stay
	out: their methods are Smalltalk, and ``builtins.len = f'' over builtins>>len:
	was the 217-RecursionError case that kept modules out of
	___grailKernelSelectorIsPatchable___:on:for:.  A module's own cached
	BoundMethod for f, read back by the dispatcher's override probe, is not an
	override (___grailSelfSendOverrideFor___:)."

	(ownerClass @env0:inheritsFrom: module) ifFalse: [^ false].
	"A NativeModule's functions are Smalltalk methods, but ``json.dumps = f''
	(``mock.patch('starlette.responses.json.dumps')'') must reach the direct
	send ``json dumps: x'' as surely as a .py module's, and with or without
	GRAIL_DIRECT_CALLS, since a call to a NativeModule function compiles to
	that send either way.  It reached none of them, so patching any
	Grail-implemented module -- json, math, time, os -- was invisible to every
	other module (FastAPI's test_dump_json_fast_path).
	The selectors offered are only those spelling the Python name (dumps: and
	_dumps:kw:), and a capture taken before the patch -- ``wraps=json.dumps''
	-- reaches the shadow through the pin, not the dispatcher.

	EXCEPT builtins, whose ``builtins.len = f'' was the 217-RecursionError
	case: it has an override mechanism of its own (the pinned builtins
	forwarders), which this must not stack a dispatcher on."
	(ownerClass @env0:inheritsFrom: NativeModule) ifTrue: [
		(self ___grailIsModuleDataAccessor___: aSelector on: ownerClass) ifTrue: [^ false].
		^ (ownerClass == builtins or: [ownerClass @env0:inheritsFrom: builtins]) @env0:not].
	"A .py module's def, whatever GRAIL_DIRECT_CALLS says in this session: the
	sends this store must reach may have been compiled with the flag on
	elsewhere (the deployed stdlib, after a default install)."
	^ ((ownerClass @env0:categoryOfSelector: aSelector environmentId: 1) @env0:ifNil: ['']) @env0:asString @env0:= 'Grail-Methods'

]

{ #category : 'Grail-Slots' }
Object class >> ___grailNamesDataDescriptorsTake___: names [
	"Those of names that a property or another data descriptor, mine or an
	ancestor's, takes (___grailDataDescriptorTakes___:in:)."

	| mro |
	names isEmpty ifTrue: [^ #()].
	mro := (Python at: #importlib) ___mroOf___: self.
	^ names select: [:n | self ___grailDataDescriptorTakes___: n asSymbol in: mro]

]

{ #category : 'Grail-Attribute Access' }
Object class >> ___grailNoteDataDescriptorStore___: aName [
	"A data descriptor is about to be stored on this class as aName, after the
	class was built.  Instances made before it keep their own value under the
	name, and from now on the descriptor is what a read finds: record the name
	here, and on each class that has this one in its MRO without reaching it by
	the superclass chain, then see to the accessor pairs the store takes over."

	| sym byClass reachers |
	sym := aName asString asSymbol.
	byClass := SessionTemps current at: #'GrailMroReachers' otherwise: nil.
	reachers := byClass == nil ifTrue: [nil] ifFalse: [byClass at: self otherwise: nil].
	(Array with: self) , (reachers == nil ifTrue: [#()] ifFalse: [(reachers at: 1) asArray]) do: [:cls |
		(cls @env1:___grailDataDescriptorNamed___: sym) ifFalse: [
			cls ___grailCompileDataDescriptorNames___: (cls ___grailOwnDataDescriptorNames___
				add: sym; yourself)].
		cls ___grailForwardRawPairs___: sym].
	^ self

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailNoteOverridingStores___ [
	"Make ``self.m = f'', in a method of mine or of an ancestor, an override of
	the METHOD m that I have too.

	A method's ``self.x = v'' is the send ``self ___pyattr_x___: v'', whose setter
	writes the instance's slot and tells nobody.  Over a method that is not
	enough: ``self.m()'' went on running the method, though ``obj.m()'' ran f.
	Such a name's setter stores as it did and then tells
	___grailNoteInstanceOverride___:value: (___grailOverrideNoteFor___:); every
	other attribute's keeps the bare store.

	Sent when my body has run and my other bases' methods are merged in, since
	the method can come from any of them, and the setter from an ancestor that
	has no such method.  Two setters of an ancestor's get there already: one that
	forwards to __setattr__, and the one of an indexed slot, which for an
	instance of mine stores through ___pyAttrStore___:put: (the owner guard,
	___grailCompileIndexedPair___:position:forwardGetter:forwardSetter:)."

	| seen scope walker |
	seen := IdentitySet new.
	scope := SymbolDictionary new.
	scope at: #'___grailSlotPairOwner___' put: self.
	walker := self.
	[walker ~~ nil and: [walker @env1:___grailIsPythonClass___]] whileTrue: [
		walker ___grailOwnAccessorPairNames___ do: [:name |
			(seen includes: name) ifFalse: [
				| note source |
				seen add: name.
				note := self ___grailOverrideNoteFor___: name.
				note isEmpty ifFalse: [
					source := (walker compiledMethodAt: ('___pyattr_' , name , '___:') asSymbol
						environmentId: 1) sourceString.
					((source includesString: '___grailNoteInstanceOverride___:')
						or: [(source includesString: '__setattr__:')
						or: [walker ~~ self and: [source includesString: '___grailSlotPairOwner___']]]) ifFalse: [
							[self @env1:___compileMethod: source , note
								category: 'Grail-Inferred Slots' scope: scope]
								on: AbstractException do: [:ex |
									(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
									ex return: nil]]]]].
		walker := walker superclass].
	^ self

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailNoteSelfSendNameConsidered___: aSymbol [
	"Record that this class has been asked about aSymbol -- whether or not a
	dispatcher was installed for it."

	| st reg inner |
	st := SessionTemps @env0:current.
	reg := st @env0:at: self ___grailSelfSendDispatcherKey___ otherwise: nil.
	reg == nil ifTrue: [
		reg := IdentityKeyValueDictionary @env0:new.
		st @env0:at: self ___grailSelfSendDispatcherKey___ put: reg].
	inner := reg @env0:at: self otherwise: nil.
	inner == nil ifTrue: [
		inner := IdentitySet @env0:new.
		reg @env0:at: self put: inner].
	inner @env0:add: aSymbol @env0:asSymbol.
	^ self

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailOverrideNoteFor___: aName [
	"The statement that ends the setter of the attribute aName, when the
	attribute hides a method of mine; '' when it hides none.  The setter's
	argument is ___1."

	(self ___grailAttributeHidesMethod___: aName) ifFalse: [^ ''].
	^ '.
	self @env0:___grailNoteInstanceOverride___: #''' , aName asString , ''' value: ___1'

]

{ #category : 'Grail-Slots' }
Object class >> ___grailOwnAccessorPairNames___ [
	"The attributes whose accessor pair (``___pyattr_x___'' and
	``___pyattr_x___:'') this class itself holds, as
	___grailInstallInferredSlots___:declared:properties:indexed: compiles them.
	Empty for a class being built for the first time."

	| names |
	names := OrderedCollection new.
	(self selectorsForEnvironment: 1) do: [:sel |
		(sel last == $: and: [(sel beginsWith: '___pyattr_')
			and: [(self categoryOfSelector: sel environmentId: 1) = #'Grail-Inferred Slots']])
				ifTrue: [names add: (sel copyFrom: 11 to: sel size - 4) asSymbol]].
	^ names asArray

]

{ #category : 'Grail-Attribute Access' }
Object class >> ___grailOwnDataDescriptorNames___ [
	"The names this class's own dict binds to a data descriptor, an IdentitySet:
	its body's @property defs, and, of the values in the three homes of a class
	attribute -- assigned in its body, in its holder, stored on it in this
	session -- those that are one."

	| names note meta ov holder |
	names := IdentitySet new.
	note := [:sym :value |
		(Object ___grailIsDataDescriptor___: value) ifTrue: [names add: sym]].
	meta := self class.
	(meta includesSelector: #'___grailOwnPropertyNames___' environmentId: 1)
		ifTrue: [names addAll: self @env1:___grailOwnPropertyNames___].
	(meta methodDictForEnv: 1) keys do: [:sel |
		(sel numArgs = 0
			and: [(meta categoryOfSelector: sel environmentId: 1) = #'Grail-Class Attrs'
			and: [(sel asString beginsWith: '___') not]]) ifTrue: [
				note value: sel value: (self @env1:___ownBodyAttr___: sel of: self)]].
	holder := [self @env1:___dynInstVars___] on: AbstractException do: [:ex | ex return: nil].
	holder == nil ifFalse: [
		holder dynamicInstanceVariables do: [:sym | note value: sym value: (holder dynamicInstVarAt: sym)]].
	ov := SessionTemps current at: #'GrailClassAttrOverlay' otherwise: nil.
	ov == nil ifFalse: [
		(ov at: self otherwise: nil) ifNotNil: [:inner | inner keysAndValuesDo: note]].
	^ names

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailOwnsProperty___: aSym setter: setterSym [
	"Did my own class body compile a @property aSym, setterSym being ``p:''?
	Either question alone misses some: the list of names has a private one as it
	was written, and ``@Base.p.getter'' then ``@p.setter'' compile no ``p:''."

	^ (self ___grailDeclaresProperty___: aSym)
		or: [self ___grailWritesPropertySetter___: setterSym]

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailPerformClassAttrSetter___: setterSym on: aClass with: aValue [
	"Store aValue through aClass's class-side accessor SETTER (``attr:'', category
	'Grail-Class Attrs'), marking the session so the setter knows this is a
	STORE.  Under GRAIL_DIRECT_CALLS the same selector is also what a Python call
	``Cls.attr(x)'' compiles to when the compiler could not tell that the receiver
	is a class, and the generated setter (ClassDefAst) then diverts to the call
	semantics unless this marker is set -- see ___grailClassAttrSetterDiverts___.
	Marked whatever the flag says: the setter asks whatever it says too.

	The pair is gone once the body has deleted the name through its mapping,
	``del locals()['b']'', which the compiler cannot see; the store then binds
	the name as a conditional one does (#2392)."

	(aClass @env1:___respondsTo___: setterSym) ifFalse: [
		^ aClass @env1:___classBodyDefinitionalStore___: (setterSym asString copyFrom: 1 to: setterSym size - 1) asSymbol
			put: aValue].
	^ self ___grailStoringDo___: [aClass @env0:perform: setterSym env: 1 withArguments: { aValue }]

]

{ #category : 'Grail-Attribute Access' }
Object class >> ___grailReadonlyAttributes___ [
	"The attributes of this type that cannot be set or deleted, which CPython
	declares as READONLY members: either is ``readonly attribute''
	(Python/structmember.c:159-163, PyMember_SetOne).  See Object >>
	___refuseReadonlyAttribute___:."

	^ #()

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailRecordSelfSendOverride___: aSymbol [
	"Note that this class needed a dispatcher for aSymbol (see
	___grailCommittedSelfSendOverrides___).  Not for a native module: its
	instance state is session state and is never committed.

	NOTED NOW, WRITTEN AT COMMIT (#1466).  Writing the record here made a
	store on a throwaway local -- ``obj.m = wrapper'' on an object nobody
	commits -- dirty the session: ``needsCommit'' turned true, and a refusal
	to start a transaction while dirty, or a later unrelated commit, took
	the entry along.  The record only matters to a session that commits, so
	the pair waits in session state and GrailCommitCoordinator writes it as
	part of the commit, whichever route the commit takes.  When some other
	commit coordinator owns the session, the record is written here as it
	always was, rather than risk losing it."

	| pending names |
	(NativeModule ~~ nil and: [self @env0:inheritsFrom: NativeModule]) ifTrue: [^ self].
	(self ___grailSelfSendOverrideIsRecorded___: aSymbol) ifTrue: [^ self].
	GrailCommitCoordinator @env0:ensureInstalled
		ifFalse: [^ self ___grailWriteSelfSendOverride___: aSymbol].
	pending := SessionTemps @env0:current
		@env0:at: #'GrailPendingSelfSendOverrides' otherwise: nil.
	pending == nil ifTrue: [
		pending := IdentityKeyValueDictionary @env0:new.
		SessionTemps @env0:current @env0:at: #'GrailPendingSelfSendOverrides' put: pending].
	names := pending @env0:at: self otherwise: nil.
	names == nil ifTrue: [
		names := IdentitySet @env0:new.
		pending @env0:at: self put: names].
	names @env0:add: aSymbol @env0:asSymbol.
	^ self

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailRelinkNativeShadows___: pairs [
	"Point a NativeModule's shadows at each other.  Its functions are
	hand-written Smalltalk, so the copier SHARES each one under its shadow key
	rather than recompiling it -- and ``dumps: obj'' forwards with ``self
	_dumps: ... kw: nil'', which then reached _dumps:kw:'s DISPATCHER.  With an
	override that wraps the original -- ``mock.patch('json.dumps',
	wraps=json.dumps)'' -- the captured original ran the shadow, the shadow
	forwarded into the dispatcher, the dispatcher called the mock, and so on
	to RecursionError.  So each shadow is recompiled from its own source with
	its sends to the sibling selectors renamed to THEIR shadows, as the
	installer already does for a generated varargs forward: an original only
	ever calls originals.  A shadow that cannot be recompiled is left shared."

	| shadowOf |
	shadowOf := pairs @env0:collect: [:each | | sel |
		sel := (each @env0:at: 1) @env0:asString.
		sel -> ('___grailOrig_' @env0:, sel)].
	pairs @env0:do: [:each | | sel shadowSel meth src |
		sel := each @env0:at: 1.
		shadowSel := ('___grailOrig_' @env0:, sel @env0:asString) @env0:asSymbol.
		meth := self @env0:compiledMethodAt: shadowSel environmentId: 1 otherwise: nil.
		src := meth @env0:ifNotNil: [:m | m @env0:sourceString].
		"The copier recompiled a text source already prefixed; a shared method's
		source still opens with the original pattern."
		(src @env0:notNil and: [(self ___grailString___: src @env0:asString startsWith: '___grailOrig_') @env0:not])
			ifTrue: [src := '___grailOrig_' @env0:, src @env0:asString].
		(src @env0:notNil and: [self ___grailString___: src @env0:asString
				startsWith: (self ___grailFirstKeyword___: shadowSel @env0:asString)])
			ifTrue: [
				src := src @env0:asString.
				shadowOf @env0:do: [:assoc | | other kw |
					other := assoc key.
					other @env0:= sel @env0:asString ifFalse: [
						kw := (other @env0:includes: $:)
							ifTrue: [(self ___grailFirstKeyword___: other) @env0:, ':']
							ifFalse: [other].
						src := src @env0:copyReplaceAll: 'self ' @env0:, kw
							with: 'self ___grailOrig_' @env0:, kw]].
				[self @env1:___compileSessionMethod: src
					category: 'Grail-Dynamic Rebinding Originals']
					@env0:on: AbstractException do: [:ex | ex @env0:return: nil]]]

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailRuntimeStoreShadows___: aValue name: aName [
	"Does ``C.<aName> = aValue'', run after C's class statement, take the place
	of the methods compiled under that name, so that dispatchers go over them?

	A function or other callable does, and so does a classmethod, a staticmethod
	or any other descriptor, although it is not itself callable: on a class from
	an imported module, ``C.make = classmethod(f)'' was seen by a read of C.make
	and ignored by cls.make(x).

	A class body asks ___grailClassBodyStoreShadows___:name:, which lets a
	classmethod around a function of the same name pass: there it is the def the
	statement has just compiled.  Here it can be another class's."

	(self ___grailStoredValueIsAProperty___: aValue) ifTrue: [^ false].
	(self ___grailIsPatchableCallable___: aValue) ifTrue: [^ true].
	^ (self ___grailIsBindingDescriptor___: aValue)
		and: [(self ___grailDescriptorNameKeepsItsMethod___: aName) not]

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailSelectorMatchesPythonName___: aSelector name: pyName [
	"Is aSelector one of the env-1 selectors the Python def ``pyName'' compiles
	to?

	A def has at most two spellings.  The FIXED-ARITY one is ``spam'',
	``spam:'', ``spam:_:'' -- the name, then one ``_'' keyword per extra
	argument (FunctionDefAst >> fixedAritySelectorFor:).  The
	CALLING-CONVENTION one is ``_spam:kw:'' (CallAst >> varargsSelectorForName:),
	which every keyword or defaulted call reaches.

	MATCHING ON THE FIRST KEYWORD ALONE IS NOT ENOUGH, and the case it gets
	wrong is an ordinary one.  For pyName ``_tag'' the selector ``_tag:kw:''
	has ``_tag'' as its first keyword -- but that selector is the
	calling-convention spelling of the def ``tag'', not of ``_tag''.  A class
	carrying both ``tag'' and ``_tag'' is unremarkable, and the loose test made
	a patch of one reach the other.  Requiring every keyword AFTER the first to
	be ``_'' separates them: ``_tag:kw:'' ends in ``kw'', so only the explicit
	varargs spelling above accepts it."

	| s keywords pyStr |
	s := aSelector @env0:asString.
	"A STRING, whichever the caller passed.  ``'f' = #f'' is false in GemStone,
	so a Symbol pyName matched nothing, and the dispatcher's guard against the
	receiver's own bound method -- which passes one -- never fired: storing
	``obj.f = saved'' back after a patch recursed (#1226)."
	pyStr := pyName @env0:asString.
	(s @env0:= ('_' @env0:, pyStr @env0:, ':kw:')) ifTrue: [^ true].
	keywords := s @env0:subStrings: $:.
	keywords @env0:isEmpty ifTrue: [^ false].
	((keywords @env0:at: 1) @env0:= pyStr) ifFalse: [^ false].
	"A colonless selector answers one part; a fixed-arity one answers the name
	followed by an ``_'' per extra argument -- AND A TRAILING EMPTY ONE, because
	``subStrings:'' does not drop it: ``k4:_:_:_:'' answers
	('k4' '_' '_' '_' ''), and ``k4:'' answers ('k4' '').  Rejecting the empty
	part rejected every keyword selector there is, leaving only zero-argument
	methods intercepted -- which no check here could see until one of them took
	arguments through the fixed-arity spelling."
	2 to: keywords @env0:size do: [:i |
		| part |
		part := keywords @env0:at: i.
		(part @env0:isEmpty or: [part @env0:= '_']) ifFalse: [^ false]].
	^ true

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailSelectorsByPythonNameOf___: aClass [
	"aClass's own env-1 selectors, by the Python name each spells:
	___grailSelectorMatchesPythonName___:name: turned round, so that one pass
	serves every name."

	| index |
	index := KeyValueDictionary @env0:new.
	(aClass @env0:selectorsForEnvironment: 1) @env0:do: [:sel |
		| s size colon plain i pyName |
		s := sel @env0:asString.
		size := s @env0:size.
		colon := s @env0:indexOf: $:.
		pyName := nil.
		colon @env0:= 0
			ifTrue: [pyName := s]
			ifFalse: [
				"``spam:_:_:'': the name, then only ``_'' keywords."
				plain := true.
				i := colon @env0:+ 1.
				[plain and: [i @env0:<= size]] @env0:whileTrue: [
					plain := (s @env0:at: i) == $_
						and: [i @env0:< size and: [(s @env0:at: i @env0:+ 1) == $:]].
					i := i @env0:+ 2].
				plain
					ifTrue: [pyName := s @env0:copyFrom: 1 to: colon @env0:- 1]
					ifFalse: [
						"``_spam:kw:'', the calling-convention spelling of ``spam''."
						((s @env0:at: 1) == $_
							and: [colon @env0:> 2
							and: [colon @env0:= (size @env0:- 3)
							and: [(s @env0:copyFrom: colon to: size) @env0:= ':kw:']]])
								ifTrue: [pyName := s @env0:copyFrom: 2 to: colon @env0:- 1]]].
		pyName == nil ifFalse: [
			(index @env0:at: pyName otherwise: nil)
				@env0:ifNil: [index @env0:at: pyName put: (OrderedCollection @env0:with: sel)]
				ifNotNil: [:sels | sels @env0:add: sel]]].
	^ index

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailSelectorsOf___: aClass spelling: pyName [
	"aClass's own env-1 selectors that the Python def pyName compiles to
	(___grailSelectorMatchesPythonName___:name:).

	While the recorded dispatchers are being installed, from an index of the
	class kept for the rest of them: a few names recur for hundreds of classes
	with the same superclasses.  A single store looks through the class's
	selectors, which costs less than an index used once."

	| indexes index |
	indexes := SessionTemps @env0:current @env0:at: #'GrailSelectorsByPythonName' otherwise: nil.
	indexes == nil ifTrue: [
		^ (aClass @env0:selectorsForEnvironment: 1) @env0:select: [:sel |
			self ___grailSelectorMatchesPythonName___: sel name: pyName]].
	index := indexes @env0:at: aClass otherwise: nil.
	index == nil ifTrue: [
		index := self ___grailSelectorsByPythonNameOf___: aClass.
		indexes @env0:at: aClass put: index].
	^ index @env0:at: pyName otherwise: #()

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailSelfSendDispatcherKey___ [
	"Where the per-class record of installed dispatchers lives.

	SessionTemps, not the class, and deliberately: the dispatchers themselves
	are TRANSIENT session methods (Behavior >> ___compileSessionMethod:category:),
	so the record has to live and die with them.  Nothing here is committed,
	and a session that ends takes its patches with it."

	^ #'GrailSelfSendDispatchers'

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailSelfSendNameConsidered___: aSymbol [
	"Has this class already been asked about this Python name?

	TRUE FOR BOTH ANSWERS, and the negative one is the expensive half to repeat.
	Recording only successful installs -- which this did -- left every
	``self.callback = fn'' and ``self._hook = lambda ...'' paying a full
	superclass-chain selector enumeration on EVERY store, forever, because a
	name with no compiled method never got recorded.  Stores over a name that
	is not a method are the overwhelming majority, so that was the common case
	and not the rare one.

	It also stops a re-patch wrapping the wrapper: a second install would take
	the DISPATCHER as the original and recurse forever."

	| reg inner |
	reg := SessionTemps @env0:current
		@env0:at: self ___grailSelfSendDispatcherKey___ otherwise: nil.
	reg == nil ifTrue: [^ false].
	inner := reg @env0:at: self otherwise: nil.
	inner == nil ifTrue: [^ false].
	^ inner @env0:includes: aSymbol @env0:asSymbol

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailSelfSendOverrideIsRecorded___: aSymbol [
	"Whether the committed record already names this class and aSymbol.  A
	read: it never creates the record."

	| reg names |
	reg := self ___grailCommittedSelfSendOverrides___.
	reg == nil ifTrue: [^ false].
	names := reg @env0:at: self otherwise: nil.
	^ names ~~ nil and: [names @env0:includes: aSymbol @env0:asSymbol]

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailStoredClassAttrIn___: aClass named: aSymbol overlay: ov [
	"A class attribute STORED on aClass -- session overlay first, then the
	committed ___dynInstVars___ holder -- or nil.

	Two of the three homes a class attribute can have; the third, an accessor
	pair compiled onto the metaclass, is a CLASS BODY definition rather than a
	runtime store and so is never an override of a method defined in the same
	body.  Guarded throughout: this runs on the call path of every patched
	method, and a class that refuses to answer must cost the probe, not the
	call.

	THE OVERLAY IS PASSED IN, not read here, because the caller walks the
	superclass chain and this used to do its own ``SessionTemps current
	at:otherwise:'' per class -- the probe measured at 118% of a whole Python
	call, paid once per ancestor on every call to a patched method.  One read
	at the top of the walk answers for the whole chain: the overlay is a single
	session-wide dictionary and cannot change during it."

	| inner holder owner |
	ov == nil ifFalse: [
		inner := ov @env0:at: aClass otherwise: nil.
		inner == nil ifFalse: [
			| v |
			v := inner @env0:at: aSymbol otherwise: nil.
			v == nil ifFalse: [^ v]]].
	holder := [aClass @env0:perform: #___dynInstVars___ env: 1]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	holder == nil ifFalse: [
		| hv |
		hv := [holder @env0:dynamicInstVarAt: aSymbol]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
		hv == nil ifFalse: [^ hv]].
	"The THIRD home, for GRAIL_DIRECT_CALLS: a class-body name assigned
	unconditionally has a CLASS-SIDE accessor pair ('Grail-Class Attrs') and its
	definitional store writes the slot through the setter, not the holder --
	``def m'' followed by ``m = other'' in the same body.  Read the getter when
	the pair exists; the category test keeps compiled methods and Grail's own
	class-side machinery out.

	aClass's OWN pair: an inherited one is the attribute of the class that has
	it, which the caller's walk asks in its turn.  Found from here, a base's
	``m = None'' came before the ``def m'' of the class that was asked."
	owner := aClass @env0:class.
	((owner @env0:includesSelector: aSymbol environmentId: 1)
		and: [(owner @env0:categoryOfSelector: aSymbol environmentId: 1) @env0:= #'Grail-Class Attrs'])
		ifTrue: [
			^ [aClass @env0:perform: aSymbol env: 1]
				@env0:on: AbstractException do: [:ex | ex @env0:return: nil]].
	^ nil

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailStoredValueIsAProperty___: aValue [
	"Is aValue a ``property'' (or enum.property)?  Storing one on a class never
	installs self-send dispatchers.

	A property lives on ACCESSOR selectors -- its getter ``p'' and setter
	``p:'', its own or inherited from a base's property -- and the attribute
	protocol PERFORMS those selectors for every read and store of the
	attribute.  A dispatcher over them took each read and store for a CALL of
	the bound value: under GRAIL_DIRECT_CALLS ``ctx.maximum_version = v'' in
	ssl.py (SSLContext's property over _SSLContext's) raised 'TLSVersion'
	object is not callable and test_ssl could not import, and reading an
	``@typing.override @property'' raised 'str' object is not callable.

	Reads and stores resolve the right property without a dispatcher -- they
	always have with the flag off.  What a dispatcher would add is only a
	direct CALL of the property's value (``obj.p(x)''), which CallAst keeps on
	load-then-call for the class's own properties (___directCallSelector___,
	exclusion 10)."

	^ aValue @env0:isKindOf: AbstractPropertyDescriptor

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailStoringDo___: aBlock [
	"Run aBlock, whose one send of a generated setter is a STORE: mark the
	session so that setter does not take it for a call
	(___grailClassAttrSetterDiverts___).  For a store that runs the setter as a
	method rather than by selector; any other goes through
	___grailPerformClassAttrSetter___:on:with:."

	| temps |
	temps := SessionTemps @env0:current.
	temps @env0:at: #'GrailClassAttrStoring' put: true.
	^ aBlock @env0:ensure: [temps @env0:removeKey: #'GrailClassAttrStoring' ifAbsent: []]

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailString___: aString startsWith: aPrefix [
	"Whether aString opens with aPrefix."

	^ aString @env0:size @env0:>= aPrefix @env0:size
		and: [(aString @env0:copyFrom: 1 to: aPrefix @env0:size) @env0:= aPrefix]

]

{ #category : 'Grail-Instantiation' }
Object class >> ___grailTakesNoArguments___ [
	"True for a class whose constructor takes no arguments: object itself --
	not a subclass, which has a constructor of its own -- and the singletons'
	types, which say so themselves.  Their one-argument ``__new__:'' is
	object's, which is ``object.__new__(cls)'': its argument is the class to
	make, so ``object(5)'' sent new to 5, an uncatchable MessageNotUnderstood.
	CallAst declines its call-site fast path for such a class, and Object
	class >> value:value: refuses."

	^ self == Object
]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailTakesOverAttributeReads___ [
	"Does this class, or one it inherits from, define __getattribute__ in
	Python?  Then that class has a ___pyAttrLoad___: of its own, compiled by
	___grailBeginClassBuild___ for a def and by
	___grailInstallAssignedGetattributeHookAsSessionMethods: for a value.  The
	other classes with one are Grail's own (Behavior, module), written in
	Smalltalk."

	| owner |
	owner := self @env0:whichClassIncludesSelector: #'___pyAttrLoad___:' environmentId: 1.
	(owner == nil or: [owner == Object]) ifTrue: [^ false].
	(owner @env0:categoryOfSelector: #'___pyAttrLoad___:' environmentId: 1)
		== #'Grail-Assigned Getattribute' ifTrue: [^ true].
	^ (owner @env0:includesSelector: #'__getattribute__:' environmentId: 1)
		and: [self @env1:___isPythonSourceMethodCategory___:
			(self ___grailDefCategoryOf___: #'__getattribute__:' on: owner)]

]

{ #category : 'Grail-Attribute Access' }
Object class >> ___grailUnwritableAttributes___ [
	"The attributes of this type that cannot be set or deleted, which CPython
	declares as getters with no setter: either is ``attribute 'x' of 'T'
	objects is not writable'', T naming the type that declares it
	(Objects/descrobject.c:248-258, getset_set), which
	___grailUnwritableOwnerName___ answers."

	^ #()

]

{ #category : 'Grail-Attribute Access' }
Object class >> ___grailUnwritableOwnerName___ [
	"The Python name of the type that declares ___grailUnwritableAttributes___."

	^ 'object'

]

{ #category : 'Grail-Attribute Access' }
Object class >> ___grailUnwritableOwnerNameFor___: aName [
	"The Python name of the type that declares aName, one of
	___grailUnwritableAttributes___: ___grailUnwritableOwnerName___, unless
	this type inherits the getter from a base CPython names instead."

	^ self ___grailUnwritableOwnerName___

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailValueTakesADefsCalls___: aValue name: aName [
	"Is aValue, stored on this class under aName, a value that is neither a
	callable nor a descriptor, over a Python def of that name -- so that
	self-send dispatchers have to go over the def?

	``def b(self, p)'' then ``b = 3'' in one class body, ``C.b = 3'' after the
	class statement, or ``b = list'' in a subclass of a class with that def.
	CPython's ``o.b(7)'' and ``self.b(7)'' read the attribute and call what
	they find, so they raise ``TypeError: 'int' object is not callable'' (or
	call list).  Grail compiles ``self.b(7)'' to the send ``self b: 7'', which
	ran the def, and so did ``o.b(7)'' where the def's arity matched.

	The callables and descriptors have their own tests
	(___grailClassBodyStoreShadows___:name:, ___grailRuntimeStoreShadows___:name:),
	and ___grailIsPatchableCallable___: keeps every other value away from them
	because an INSTANCE store asks it too, and ``self.count = 0'' must cost
	nothing.  This is asked only for a store on a class, and answers false at
	the first test for a name that no def has (___grailHasPythonDefNamed___:)."

	(self ___grailIsPatchableCallable___: aValue) ifTrue: [^ false].
	(self ___grailIsBindingDescriptor___: aValue) ifTrue: [^ false].
	(self ___grailStoredValueIsAProperty___: aValue) ifTrue: [^ false].
	(self ___grailDescriptorNameKeepsItsMethod___: aName) ifTrue: [^ false].
	^ self ___grailHasPythonDefNamed___: aName

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailWriteSelfSendOverride___: aSymbol [
	"Add this class and aSymbol to the committed record, creating it on first
	use.  Reduced-conflict throughout, so two sessions recording different
	names merge; a name already recorded is not written again."

	| reg names |
	reg := self ___grailCommittedSelfSendOverrides___.
	names := reg == nil ifTrue: [nil] ifFalse: [reg @env0:at: self otherwise: nil].
	(names ~~ nil and: [names @env0:includes: aSymbol @env0:asSymbol]) ifTrue: [^ self].
	reg == nil ifTrue: [
		reg := RcKeyValueDictionary @env0:new.
		UserGlobals @env0:at: #'GrailCommittedSelfSendOverrides' put: reg].
	names == nil ifTrue: [
		names := RcIdentityBag @env0:new.
		reg @env0:at: self put: names].
	names @env0:add: aSymbol @env0:asSymbol.
	^ self

]

{ #category : 'Grail-Self-Send Overrides' }
Object class >> ___grailWritesPropertySetter___: setterSym [
	"Does my own class body declare a @property whose setter is setterSym,
	``p:''?  ClassDefAst compiles a setter for every property, read-only ones
	included, under a category of its own, where the getter is an ordinary def.
	One merged in from a secondary base is that base's (___grailWriterOf___:)."

	^ (self @env0:includesSelector: setterSym environmentId: 1)
		and: [#(#'Grail-Property-ReadOnly' #'Grail-Property-Setter') @env0:includesIdentical:
			(self @env0:categoryOfSelector: setterSym environmentId: 1)]

]

{ #category : 'Grail-Bridge' }
Object class >> ___new___: arg [
	"Convenience method: self perform: #__new__: env: 1 withArguments: {arg}"
	^ self @env1:__new__: arg

]

{ #category : 'Grail-Bridge' }
Object class >> ___new___: arg1 _: arg2 [
	"Convenience method: self perform: #__new__:_: env: 1 withArguments: {arg1. arg2}"
	^ self @env1:__new__: arg1 _: arg2

]

{ #category : 'Grail-Bridge' }
Object class >> ___new___: arg1 _: arg2 _: arg3 [
	"Convenience method: self perform: #__new__:_:_: env: 1 withArguments: {arg1. arg2. arg3}"
	^ self @env1:__new__: arg1 _: arg2 _: arg3

]

{ #category : 'Grail-Attribute Room' }
Object >> ___attributesBlockGrowthBy___: count [
	"Whether adding count elements could take the receiver over the size at
	which an object no longer fits in one page while it has two or more
	dynamic instVars -- the attributes of an instance of a list, dict or
	bytearray subclass.  The VM does that step wrongly (#4084): add: and size:
	signal error 2484, which no Python except clause sees, and addAll: and
	insertAll:at: damage the object, so that a later scavenge crashes the gem.

	A page holds 2034 slots, or 8 bytes for each.  One dynamic instVar takes
	two slots.  An object already past the limit grows correctly, and so does
	one with a single dynamic instVar."

	| perSlot used variables |
	perSlot := self class isBytes ifTrue: [8] ifFalse: [1].
	used := self _basicSize.
	used > (2034 * perSlot) ifTrue: [^ false].
	variables := self dynamicInstanceVariables size.
	variables < 2 ifTrue: [^ false].
	^ used + count + (self class instSize + (2 * variables) + 8 * perSlot) > (2034 * perSlot)

]

{ #category : 'Grail-Instantiation' }
Object >> ___checkInitResult___ [
	"Sent to what an __init__ answered, by every path that instantiates a
	Python class.  CPython's slot_tp_init refuses anything but None, naming
	the type of what came back (Objects/typeobject.c:10552-10566), and so
	``return self'' is refused too.  None answers itself (NoneType), as does
	the nil of a dispatch that found no __init__ (UndefinedObject)."

	^ TypeError @env1:___signal___:
		'__init__() should return None, not ''' , self ___pyDnuTypeName___ , ''''

]

{ #category : 'Grail-Attribute Access' }
Object >> ___copyWrappedAttributesOf___: aCallable [
	"CPython's functools_wraps, which classmethod and staticmethod run on the
	callable they are made with (Objects/funcobject.c:1393-1423): its
	__module__, __name__, __qualname__ and __doc__, each one it has, become
	the receiver's own attributes, so they are in its __dict__.  One the
	receiver already holds is kept: Grail copies when the __dict__ is first
	read (PyClassMethod >> __dict__), and a store since then wins."

	#(#'__module__' #'__name__' #'__qualname__' #'__doc__') do: [:name |
		| value |
		(self dynamicInstVarAt: name) isNil ifTrue: [
			value := [aCallable @env1:___pyAttrLoad___: name]
				on: AttributeError
				do: [:ex | ex return: #'___absent___'].
			value == #'___absent___' ifFalse: [self dynamicInstVarAt: name put: value]]]

]

{ #category : 'Grail-Attribute Access' }
Object >> ___directCallRecover___: aSelector args: anArray [
	"GRAIL_DIRECT_CALLS: finish a Python attribute CALL whose direct keyword send
	missed.  Under the flag CallAst compiles ``recv.foo(a, b)'' to the plain
	env-1 send ``recv foo: a _: b'' (see CallAst>>___directCallSelector___), so
	a receiver with no such method arrives here, from the
	doesNotUnderstand:args:envId: hooks on object and PythonInstance.

	Python's semantics for the same expression is LOAD then CALL, so that is
	what the miss does: load ``foo'' through ___pyAttrLoad___: -- which is
	where instance attributes holding callables, __getattr__, properties, class
	attributes that are classes, bound and unbound methods, module attributes
	and inferred-slot accessors all resolve -- and invoke the result through
	the universal call protocol ``value: args value: nil'' (a BoundMethod checks
	arity and raises TypeError; a class constructs; a block activates; a
	non-callable reaches object>>value:value: and its ``not callable'' TypeError).

	A MISSING attribute raises the loader's AttributeError (``'X' object has no
	attribute 'foo''', carrying name and obj so ``Did you mean'' works) --
	EXCEPT for a dunder name.  Grail's own machinery soft-misses dunders
	(``[x __len__] on: MessageNotUnderstood'' in truthiness, len(), dict(),
	random, statistics, ...) and the hooks turn some into CPython's TypeErrors
	(item and unary-operand dunders); a missing dunder therefore answers
	#'___noRecover___' and the hook continues into those tails exactly as it
	did before the flag existed.

	Only Python-shaped selectors are recovered -- ___directCallParse___: says
	which, and its answer is memoised per selector in session-state slot 26
	(the string work is ~900 ns, the memo lookup ~80).  Answers #'___noRecover___' for
	everything it declines, so the caller falls through."

	| memo entry attr |
	"Session-state slot 26 holds the per-session selector -> parse memo; a
	primitive read (16 ns) where ``SessionTemps current'' alone was 74."
	memo := System @env0:__sessionStateAt: 26.
	memo == nil ifTrue: [
		memo := IdentityKeyValueDictionary @env0:new.
		System @env0:__sessionStateAt: 26 put: memo].
	entry := memo @env0:at: aSelector otherwise: nil.
	entry == nil ifTrue: [
		entry := object @env0:___directCallParse___: aSelector.
		memo @env0:at: aSelector put: entry].
	entry == #'___noRecover___' ifTrue: [^ entry].
	(entry @env0:at: 2) ifTrue: [
		"A DUNDER on a CLASS receiver is Grail's own protocol probing the
		class (``bool(dict)'' sends __bool__ / __len__ to the class object and
		expects the MNU its soft-miss handler catches); the loader would answer
		the instance method as an UnboundMethod and calling it raises a
		different TypeError.  Decline, so the hook's tails run as before.
		Only the ARGUMENT-LESS probe shape is Grail's own: a dunder call on a
		class WITH arguments (``Base.__init__(self, a)'', ``dict.__setitem__(self,
		k, v)'', ``tuple.__getitem__(self, i)'') is Python's explicit unbound
		call and the UnboundMethod the loader answers is exactly right for it."
		((self @env0:isKindOf: Behavior) and: [anArray @env0:size = 0])
			ifTrue: [^ #'___noRecover___'].
		"Ask the TYPE before loading.  A dunder that reaches this hook is never
		a Python call -- CallAst keeps explicit dunder calls on load-then-call
		(___directCallSelector___, exclusion 8) -- so it is one of Grail's soft
		probes, and a probe that misses must stay cheap.  Loading raised and
		caught an AttributeError per miss, and that raise captures the frame's
		locals for ``Did you mean'' by walking out to the innermost Python
		frame: under pure-Python pickle every ``if self.current_frame:'' on a
		BytesIO paid it, and a dump ran 3.5x slower with the flag on (test_pickle
		went past the suite budget).  CPython looks special methods up on the
		type, not the instance, so a dunder the class carries neither as a
		compiled method (else there would have been no miss) nor as a class
		attribute is absent for this purpose."
		(self @env1:___classAttrDunder___: (entry @env0:at: 1)) == nil
			ifTrue: [^ #'___noRecover___'].
		attr := [self @env1:___pyAttrLoad___: (entry @env0:at: 1)]
			@env0:on: AttributeError do: [:ex | ex @env0:return: nil].
		"A dunder bound to a NON-callable (``__bool__ = None'', CPython's way of
		blocking a protocol) is the same protocol answer: the truthiness code's
		own TypeError text is the right one, not ``'NoneType' object is not
		callable''.  Only a callable value is a call to make."
		(attr == nil
			or: [((object @env0:___grailIsPatchableCallable___: attr)
				or: [attr @env0:isKindOf: Behavior]) not]) ifTrue: [^ #'___noRecover___']]
	ifFalse: [
		"A def with defaults or ``*args'' has no method for the count called with,
		so its calls arrive here each time."
		attr := self @env1:___pyMethodToCall___: (entry @env0:at: 1)].
	"``self.m()'' of a def that takes defaults is the send ``self _m: {} kw: nil''."
	(entry @env0:at: 3) ifTrue: [
		^ attr @env1:value: (anArray @env0:at: 1) value: (anArray @env0:at: 2)].
	"anArray is handed straight through: BoundMethod coerces to an exact Array
	itself when it must perform, and a block or class takes any collection."
	^ attr @env1:value: anArray value: nil

]

{ #category : 'Grail-Attribute Access' }
Object >> ___directCallRecoverPast___: aValue selector: aSelector args: anArray [
	"GRAIL_DIRECT_CALLS, for an instance of an int, float or str SUBCLASS (rooted
	at AbstractPyInt / AbstractPyFloat / AbstractPyStr), whose
	doesNotUnderstand:args:envId: hands an unknown env-1 send to the wrapped
	value aValue.  That forward is how the builtin's own methods answer, so it
	stays first for every selector aValue's class implements.  A selector it
	does NOT implement could only end in a MessageNotUnderstood there -- which
	Python's ``except'' cannot catch -- so for those this is a Python call that
	missed, and it is recovered as PythonInstance's hook recovers one: load the
	attribute and call it (object>>___directCallRecover___:args:).

	Two calls took that path and died with the flag on:

	    MyInt(5).from_bytes(b'\x02', 'big')   a classmethod through an instance
	    Tagged(5).bit_length(True)            def bit_length(self, flag=False)

	The second is an override whose one-argument entry point was never
	compiled, because nothing above it answers ``bit_length:''
	(Behavior>>___grailSuperImplements___:); the loader finds the def.

	Answers #'___noRecover___' when aValue answers the selector, so the caller
	forwards as it always did.  Whatever the flag says in this session: the
	send may have been compiled with it on elsewhere (the deployed stdlib,
	after a default install), and with the recovery off it died uncaught.

	A class that defines __getattribute__ in Python is asked for the builtin's
	own methods too (#3290): their call is recovered like any other, by a load,
	which its hook answers.  A dunder send is Grail's, and is declined there."

	((aValue @env0:class @env0:whichClassIncludesSelector: aSelector environmentId: 1) == nil
		or: [self @env0:class ___grailTakesOverAttributeReads___])
			ifFalse: [^ #'___noRecover___'].
	^ self @env0:___directCallRecover___: aSelector args: anArray

]

{ #category : 'Grail-Testing' }
Object >> ___foreignBufferProxy___ [
	"The proxy of the C object whose buffer I export, or nil."

	^ self ___foreignProxy___

]

{ #category : 'Grail-Testing' }
Object >> ___foreignProxy___ [
	"The ShimForeignObject that asks C about the receiver, when the receiver
	stands for a C extension's own object; nil for everything else.

	Ask this of a value rather than isKindOf: ShimForeignObject: a C type's
	own str or bytes is a ShimForeignStr or ShimForeignBytes, a real string
	over a proxy."

	^ nil

]

{ #category : 'Grail-Self-Send Overrides' }
Object >> ___grailCallOverride___: anOverride name: aSymbol args: posArgs kw: kwOrNil [
	"Invoke what ___grailSelfSendOverrideFor___ found.  An instance attribute
	is called as it is: CPython does not pass the instance to it.  A class-level
	override is what ``type(obj).__dict__['m']'' holds, and ___typeAttrBound___:
	decides what becomes of it, as for any value found on a type: a function
	binds self, a descriptor (functools.singledispatchmethod, a user __get__
	class) is asked, and anything else -- a Mock, an object with __call__, a
	builtin function, a method already bound -- is called with the arguments
	alone.  This used to prepend self to all of the last group, so under
	``mock.patch.object(C, 'm')'' a method's own ``self.m(x)'' was recorded as
	``call(self, x)''.

	Nothing is marked, recorded or unwound here.  A ``wraps='' mock re-enters the
	method it wrapped, and what stops that becoming a loop is the selector PIN
	taken when the dispatcher was installed: the capture resolves to the
	``___grailOrig_'' shadow instead of back to this dispatcher.  See
	___grailInstallOneDispatcher___:definedIn:name:."

	| fn |
	fn := anOverride @env0:at: 2.
	(anOverride @env0:at: 1) ifTrue: [fn := self @env1:___typeAttrBound___: fn].
	^ fn @env1:value: posArgs @env0:asArray value: kwOrNil

]

{ #category : 'Grail-Method Defaults' }
Object >> ___grailClassDefault___: aSymbol [
	"This object's stored class-body default for one parameter, or nil when there
	is none -- the signal for the caller to fall back to the inline expression.
	The form a method compiled before ___grailClassDefault___:of: sends.
	Sent to ``self'' from inside the method, which is a Smalltalk pseudo-variable
	and so cannot be shadowed by a Python local; see ___grailClassDefaultPut___:.

	When the receiver is not an instance of the method's class -- UnboundMethod
	ran the method on a foreign or special first argument -- the walk from it
	misses, and the class UnboundMethod >> ___run:withDefaultOwner: recorded is
	tried instead (#1426)."

	| owner |
	^ (module @env0:___classDefaultOwnedBy: self at: aSymbol) ifNil: [
		owner := SessionTemps current at: #'GrailDefaultOwner' otherwise: nil.
		owner isNil
			ifTrue: [nil]
			ifFalse: [module @env0:___classDefaultOwnedBy: owner at: aSymbol]]

]

{ #category : 'Grail-Method Defaults' }
Object >> ___grailClassDefault___: aSymbol of: aClass [
	"The default aSymbol of a parameter of a method written in aClass's body, or
	nil when there is none -- the signal for the caller to evaluate the
	expression.  aClass's own and no other class's: a default belongs to the
	function, as a closure does (Object >> ___classCell___:of:).

	___grailClassDefault___: looks from the RECEIVER's class up, and the key
	names the defining class, which is not enough to tell two classes of one
	name apart: a class statement that ran twice, or a subclass named as its
	base is, gave the base's method the subclass's default."

	^ module ___classDefaultOf: aClass at: aSymbol

]

{ #category : 'Grail-Method Defaults' }
Object >> ___grailClassDefault___: aSymbol orClassBodyName: aName [
	"___grailClassDefault___:, and when no default was stored, the CLASS
	attribute aName -- for a default that is a bare PRIVATE class-body name
	(``def pop(self, key, default=__marker)'', which reads
	``_MutableMapping__marker'').

	The store is session-local and filled while the class body runs, and a
	DEPLOYED (canonical) class's body does not run again in a later session:
	the miss then fell back to the inline expression, which resolves the name
	as a module GLOBAL -- and a mangled private name never is one.  So
	collections.abc's MutableMapping.pop(key) raised ``NameError: name
	'_MutableMapping__marker' is not defined'' in every session after
	run_tests.sh's framework deploy (every Flask/Starlette request path).  The
	class still holds the attribute; reading it there is what the class-body
	scope the default was written in means.  nil when neither answers, so the
	caller still evaluates the expression and raises CPython's NameError."

	| v cls |
	v := self ___grailClassDefault___: aSymbol.
	v isNil ifFalse: [^ v].
	cls := (self isKindOf: Behavior) ifTrue: [self] ifFalse: [self class].
	^ [cls @env1:___pyAttrLoad___: aName]
		on: AbstractException do: [:e | e return: nil]

]

{ #category : 'Grail-Method Defaults' }
Object >> ___grailClassDefault___: aSymbol orClassBodyName: aName of: aClass [
	"___grailClassDefault___:of:, and when no default was stored, the attribute
	aName of aClass, whose body the default was written in -- as
	___grailClassDefault___:orClassBodyName: explains."

	^ (module ___classDefaultOf: aClass at: aSymbol) ifNil: [
		[aClass @env1:___pyAttrLoad___: aName]
			on: AbstractException do: [:ex |
				(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
				ex return: nil]]

]

{ #category : 'Grail-Method Defaults' }
Object >> ___grailClassDefaultPut___: aSymbol compute: aBlock [
	"Store this CLASS's def-time value for one parameter default, evaluating it
	once.  Receiver is the class; forwards to module's side table.

	EXISTS ONLY TO BE A SAFE RECEIVER.  The generated code used to send
	``module ___classDefaultFor: ...'' with ``module'' spelled as a bare global,
	and a bare global in emitted code is whatever that scope binds -- ``module'' is
	an ordinary Python identifier, and jinja2's template runtime binds it, so the
	send went to nil and every Flask/Jinja2 test raised
	``UndefinedObject does not understand #___classDefaultOwnedBy:at:'' (27 errors).
	A class temp and ``self'' cannot be shadowed that way; the triple-underscore
	name cannot collide with a Python attribute either."

	^ module @env0:___classDefaultFor: self at: aSymbol compute: aBlock

]

{ #category : 'Grail-Self-Send Overrides' }
Object >> ___grailClassSideOverrideFor___: aSymbol [
	"What was stored over the @classmethod or @staticmethod aSymbol, for the
	receiver, a class: { true. value }, or nil when the first class in its MRO
	that has the name has it as a def.  Asked by a dispatcher on a metaclass,
	which binds the value as a read off the class does
	(object >> ___classChainValue___:)."

	| v |
	v := self @env1:___mroStoredAttr___: aSymbol of: self from: self.
	^ v == nil ifTrue: [nil] ifFalse: [{ true. v }]

]

{ #category : 'Grail-Attribute Access' }
Object >> ___grailDataDescriptorRead___: aSym stored: aValue [
	"What ``obj.<aSym>'' reads when this object holds aValue for the name and a
	class of its MRO has been given a data descriptor for it
	(___grailDataDescriptorNamed___:).  Nil when a @property has the name, which
	the caller's own branch for one reads.

	The first class of the MRO with the name decides (Objects/object.c
	_PyObject_GenericGetAttrWithDict).  A data descriptor there is asked, and
	what the object holds is never looked at; one with no __get__ has nothing to
	ask, and any other kind of value leaves the name to the object.  A name in
	__slots__ is a data descriptor too, and aValue is what it reads."

	((Python at: #'importlib') ___mroOf___: self class) do: [:cls |
		(cls isKindOf: Behavior) ifTrue: [ | stored |
			stored := (self @env1:___ownHolderValue___: aSym of: cls)
				ifNil: [self @env1:___ownBodyAttr___: aSym of: cls].
			stored == nil ifFalse: [
				^ ((Object ___grailIsDataDescriptor___: stored)
					and: [Object ___grailHasDescriptorGet___: stored])
						ifTrue: [self @env1:___descriptorGet___: stored]
						ifFalse: [aValue]].
			"``del C.p'' removes the property's methods; the list still has the name."
			((cls ___grailDeclaresProperty___: aSym)
				and: [cls includesSelector: aSym environmentId: 1]) ifTrue: [^ nil].
			((cls class includesSelector: #'___pyDeclaredSlotNames___' environmentId: 1)
				and: [cls @env1:___pyDeclaredSlotNames___ includes: aSym]) ifTrue: [^ aValue].
			(self @env1:___compilesPythonDef___: cls name: aSym) ifTrue: [^ aValue]]].
	^ aValue

]

{ #category : 'Grail-Attribute Access' }
Object >> ___grailDataDescriptorStored___: aSym [
	"The data descriptor that a store of aSym on this object must reach, or nil:
	the store's half of ___grailDataDescriptorRead___:stored:, asked the same
	way, of the MRO.

	The first class of the MRO with the name decides.  A data descriptor there
	takes the store; anything else it holds leaves the store to the object, and
	so do a @property, a name in __slots__ and a def, which the store path
	answers for itself.  Object >> ___instanceDataDescriptorFor___: asks this
	only when the superclass chain held nothing and the class's record says
	some class of its MRO has a data descriptor of the name: a class merged in
	as a SECONDARY base, or merged into one, is off the chain.  mock's AsyncMock
	(AsyncMockMixin, AsyncMagicMixin, Mock) is rooted at AsyncMagicMixin, and
	``side_effect = property(...)'' is NonCallableMock's, merged into Mock: the
	read found it and the store wrote an instance attribute beside it."

	((Python at: #'importlib') ___mroOf___: self class) do: [:cls |
		(cls isKindOf: Behavior) ifTrue: [ | stored |
			stored := (self @env1:___ownHolderValue___: aSym of: cls)
				ifNil: [self @env1:___ownBodyAttr___: aSym of: cls].
			stored == nil ifFalse: [
				^ (self @env1:___isDataDescriptorValue___: stored)
					ifTrue: [stored]
					ifFalse: [nil]].
			((cls ___grailDeclaresProperty___: aSym)
				and: [cls includesSelector: aSym environmentId: 1]) ifTrue: [^ nil].
			((cls class includesSelector: #'___pyDeclaredSlotNames___' environmentId: 1)
				and: [cls @env1:___pyDeclaredSlotNames___ includes: aSym]) ifTrue: [^ nil].
			(self @env1:___compilesPythonDef___: cls name: aSym) ifTrue: [^ nil]]].
	^ nil

]

{ #category : 'Grail-Self-Send Overrides' }
Object >> ___grailIsSpecialName___: aSymbol [
	"Is aSymbol a special method, which the syntax that uses it looks up on the
	type and not on the instance?"

	(#( #'__eq__' #'__ne__' #'__lt__' #'__le__' #'__gt__' #'__ge__' #'__hash__'
		#'__add__' #'__sub__' #'__mul__' #'__matmul__' #'__truediv__' #'__floordiv__'
		#'__mod__' #'__divmod__' #'__pow__' #'__lshift__' #'__rshift__' #'__and__'
		#'__xor__' #'__or__'
		#'__radd__' #'__rsub__' #'__rmul__' #'__rmatmul__' #'__rtruediv__' #'__rfloordiv__'
		#'__rmod__' #'__rdivmod__' #'__rpow__' #'__rlshift__' #'__rrshift__' #'__rand__'
		#'__rxor__' #'__ror__'
		#'__iadd__' #'__isub__' #'__imul__' #'__imatmul__' #'__itruediv__' #'__ifloordiv__'
		#'__imod__' #'__ipow__' #'__ilshift__' #'__irshift__' #'__iand__' #'__ixor__' #'__ior__'
		#'__getattr__' #'__getattribute__' #'__setattr__' #'__delattr__' #'__dir__' #'__sizeof__'
		#'__get__' #'__set__' #'__delete__' #'__del__')
			includesIdentical: aSymbol) ifTrue: [^ true].
	^ (self @env1:___typeDunderBaseOf___: aSymbol) ~~ nil

]

{ #category : 'Grail-Self-Send Overrides' }
Object >> ___grailNoteInstanceOverride___: aSymbol value: aValue [
	"aValue has just become this object's own attribute aSymbol, by whichever
	route: ``obj.m = f'', ``self.m = f'' in a method, ``obj.__dict__['m'] = f''.

	AN INSTANCE ATTRIBUTE THAT SHADOWS A METHOD has to be visible to that
	object's own ``self.<name>(...)'' calls, and a self-send is a plain
	Smalltalk send that consults nothing.  Replace the compiled method it
	resolves to -- on THIS object's class, which is also what keeps
	``super().<name>()'' correct -- so the cost lands here, once, instead of on
	every intra-object call in the corpus.  A callable is the shape that
	monkey-patching stores.

	A VALUE THAT IS NOT CALLABLE counts only over a Python def of its name:
	after ``self.b = None'' over ``def b'', CPython's ``self.b(7)'' raises
	TypeError, and Grail's send ran the def.  The test answers at once for a
	name that no def has, so an ordinary ``self.x = 1'' stays out of the probe
	(___grailInstanceValueTakesADefsCalls___:).  Not on a module, whose own
	functions the runtime calls by sends of its own.

	A CLASS is a callable too -- ``parser.optionxform = str'' is how configparser
	is told to keep the case of its keys -- but ``self.kind = SomeClass'' is
	ordinary data, so one counts only where a method has the name.  Not on a
	module, where a class is just another global.

	NOT a special method, nor a name that a property or another data descriptor
	of the type answers for: what the instance holds under either is not what
	the send must run (___grailTypeAnswersFor___:)."

	(aValue isKindOf: Behavior)
		ifTrue: [
			((self isKindOf: module)
				or: [(self class ___grailAttributeHidesMethod___: aSymbol) not]) ifTrue: [^ self]]
		ifFalse: [
			((object ___grailIsPatchableCallable___: aValue)
				or: [(self class ___grailInstanceValueTakesADefsCalls___: aSymbol)
					and: [(self isKindOf: module) not]]) ifFalse: [^ self]].
	(self class ___grailSelfSendNameConsidered___: aSymbol) ifTrue: [^ self].
	[(self ___grailTypeAnswersFor___: aSymbol) ifFalse: [
		self class ___grailInstallSelfSendDispatchers___: aSymbol]]
			on: AbstractException do: [:ex |
				(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
				ex return: nil]

]

{ #category : 'Grail-Self-Send Overrides' }
Object >> ___grailSelfSendOverrideFor___: aSymbol [
	"The override a self-send to aSymbol should run instead of this class's
	compiled method, as { bindSelf. callable }, or nil when there is none.

	TWO HOMES, IN CPYTHON'S ORDER.  An INSTANCE attribute wins, and is a plain
	function that gets NO self -- ``c.m = f'' then ``c.m()'' calls ``f()''.
	A CLASS attribute is a function found on the type, so it binds: ``C.m = f''
	then ``c.m()'' calls ``f(c)''.  ``bindSelf'' is which.

	NEVER ___pyAttrLoad___.  That would find this class's own compiled method
	when nothing is overridden, and calling it would re-enter the dispatcher
	that asked -- a hang, not a wrong answer.  Both probes here read STORED
	attributes only and cannot see a method.

	NO RE-ENTRANCE GUARD, and there was one.  ``patch.object(obj, ''m'',
	wraps=obj.m)'' used to recurse here -- the captured ``obj.m'' re-sends by
	selector and landed back on the running dispatcher -- and the first fix was
	to decline while a call for the same receiver and name was in flight.  That
	was wrong twice over: it read a SessionTemps registry on the FIRST LINE of
	every patched call, a probe measured at 118% of a whole Python call, and it
	silently ran the ORIGINAL for a genuinely recursive override, where CPython
	re-enters the override.  Pinning the selector at install time removes the
	re-entrance itself, so nothing has to be declined."

	| sym v idx |
	sym := aSymbol @env0:asSymbol.
	"The attribute's slot, when its class gives it one (``self.m = f'' in a
	method of the class), else the dynamic instVar -- where the attribute load
	looks, in its order."
	idx := self @env1:___pySlotIndexFor___: sym.
	v := idx == 0 ifTrue: [nil] ifFalse: [self @env1:___pySlotAt___: idx].
	v == nil ifTrue: [v := self @env0:dynamicInstVarAt: sym].
	"The receiver's OWN bound method for this very def is not an override.  A
	module caches one under each function's name (a bare ``f'' read hands it
	out), and an instance can be given its own (``c.m = c.m'', or a patch
	undone by restoring the captured attribute).  Calling it would re-send
	the selector into this dispatcher; skipping it runs the compiled def,
	which is what calling it means."
	((v @env0:isKindOf: BoundMethod)
		and: [(v @env0:receiver) == self
		and: [v @env0:selector ~~ nil
		and: [object @env0:___grailSelectorMatchesPythonName___: v @env0:selector name: sym]]])
			ifTrue: [v := nil].
	v == nil ifFalse: [^ { false. v }].
	^ self @env0:___grailTypeOverrideFor___: sym

]

{ #category : 'Grail-Self-Send Overrides' }
Object >> ___grailTypeAnswersFor___: aSymbol [
	"Does CPython find aSymbol on my TYPE, whatever my own __dict__ holds under
	that name?

	A SPECIAL METHOD is looked up there by the syntax that uses it (#1481):
	len(o), -o, o == p and o + 1 send #__len__, #__neg__, #__eq__: and
	#__add__:, and an instance's own ``o.__eq__ = f'' must not reach them.

	A DATA DESCRIPTOR of the type comes before the instance's __dict__
	(Objects/object.c, _PyObject_GenericGetAttrWithDict).  ``self.__dict__['p']
	= v'' in the setter of a property p is the usual way to store its value,
	and ``self.p'' must go on running the getter."

	(self ___grailIsSpecialName___: aSymbol) ifTrue: [^ true].
	^ self class ___grailDataDescriptorTakes___: aSymbol
		in: ((Python at: #importlib) ___mroOf___: self class)

]

{ #category : 'Grail-Self-Send Overrides' }
Object >> ___grailTypeOverrideFor___: sym [
	"The override my TYPE holds for sym, a Symbol, as object >>
	___grailSelfSendOverrideFor___: answers it, or nil when a compiled method
	is nearer.

	The dispatchers of a SPECIAL method ask this one (object >>
	___grailIsSpecialName___:): CPython looks such a name up on the type and
	never asks the instance or __getattribute__.  They asked the other, so
	once a class was ASSIGNED a __len__ over a def, len(o) called an
	instance's own o.__len__; and in a class with a __getattribute__ it asked
	that, which called itself when the name was __getattribute__ (#3932)."

	| v cls ov start dispatched |
	start := cls := self @env0:class.
	"WITH A SECONDARY BASE the chain is not the MRO.  The dispatcher may stand
	over a copy of that base's method, and the store it must find is on the
	base itself, which the chain does not reach."
	(self @env1:___reachesOffChain___: cls) ifTrue: [
		v := self @env1:___mroStoredAttr___: sym of: cls from: cls.
		^ v == nil ifTrue: [nil] ifFalse: [{ true. v }]].
	"One overlay read for the whole chain -- see ___grailStoredClassAttrIn___."
	ov := SessionTemps @env0:current
		@env0:at: #'GrailClassAttrOverlay' otherwise: nil.
	[cls ~~ nil] @env0:whileTrue: [
		v := object @env0:___grailStoredClassAttrIn___: cls named: sym overlay: ov.
		v == nil ifFalse: [
			"A NEARER CLASS'S OWN DEF WINS over what an ancestor was assigned:
			with ``A.m = f'' and a def m in its subclass B, the dispatcher that
			``b.m = g'' puts on B must still run B's m for every other B.

			The dispatcher that is running is on the first class that was given
			one, or above it, and stands over the nearest def from there: often
			a def that class only inherits.  So look at every class from that one
			on.  Those below it have no def, or it would have been run instead of
			the dispatcher, and asking each of them too makes the whole test cost
			three times what a patched call does."
			dispatched := false.
			[start == cls] @env0:whileFalse: [
				((dispatched := dispatched @env0:or: [
						start @env0:___grailSelfSendNameConsidered___: sym])
					and: [self @env1:___compilesPythonDef___: start name: sym]) ifTrue: [^ nil].
				start := start @env0:superclass].
			^ { true. v }].
		cls := cls @env0:superclass].
	^ nil

]

{ #category : 'Grail-Testing' }
Object >> ___isExactPyStr___ [
	"Is the receiver a Python ``str'' EXACTLY -- of type ``str'' itself, rather
	than an instance of a str SUBCLASS?

	It exists for the REFLECTED-OPERAND rule.  CPython gives the right-hand
	operand's dunder first refusal when its type is a SUBCLASS of the left
	operand's: ``'a' == X('a')'' with ``class X(str)'' runs ``X.__eq__'' first,
	and a user override there must win.  So str's binary dunders may settle a
	comparison directly against an EXACT str, and must punt (NotImplemented, or
	the binop fallback) for a subclass instance so the override gets its turn.

	Answering true is therefore a PROMISE that the receiver cannot carry a
	user-written __eq__ / __lt__ / __radd__.  PyStrSurrogate makes that promise
	-- ``type('\ud800') is str'' -- and AbstractPyStr, which exists precisely
	to BE a str subclass, does not."

	^ false

]

{ #category : 'Grail-Python Support' }
Object >> ___isGrailUnboundDef___ [
	"Is this the marker a module slot holds for a top-level def whose statement
	has not run yet (GrailUnboundDef, #2166)?  A SEND, not a class test: a
	module global read asks it on every slot hit, and in env-1 code
	``x @env0:class == GrailUnboundDef'' is two real sends, which measured
	22 ns a hit against 4 ns for this."

	^ false

]

{ #category : 'Grail-Python Support' }
Object >> ___isHandleOf___: aSymbol in: aModule [
	"Am I the handle that reading aModule's own def aSymbol as a value stores in
	its slot, so that a call of the name may be the direct send it is while the
	slot is empty?  BoundMethod says."

	^ false

]

{ #category : 'Grail-Testing' }
Object >> ___isPyStr___ [
	"Is the receiver a Python ``str''?  False here; CharacterCollection and
	AbstractPyStr answer true.

	Defined in env 0, as its two overrides are, because the callers are
	Smalltalk guards.  Two consequences worth stating, both of which cost a
	broken suite to learn:

	  * Split the definitions across environments and the predicate answers
	    ``false'' for every string, since an env-1 lookup finds only this
	    one.  All three must live in env 0.
	  * From env-1 code, send it as ``@env0:___isPyStr___''.  A bare send
	    is an env-1 send and raises doesNotUnderstand.

	The point of asking this way rather than ``isKindOf: CharacterCollection''
	is that Grail's str is NOT one Smalltalk class and never was -- it is
	Unicode7 / Unicode16 / Unicode32 / String / Symbol, plus AbstractPyStr
	for StrEnum and ``class X(str)'', plus PyStrSurrogate for a str holding
	code points GemStone has no Character for.  A ``isKindOf:
	CharacterCollection'' test silently answers false for the last two, and
	the failure mode is a wrong answer rather than an error: the value is
	quietly treated as not-a-string and takes some other branch.

	Prefer this at every site that means ``is this a Python string''.  A site
	that genuinely means ``is this a Smalltalk CharacterCollection I am about
	to index or concatenate'' should keep isKindOf: and say so."

	^ false

]

{ #category : 'Grail-Protocol' }
Object >> ___isStarIterable___ [
	"Can the receiver be the operand of a ``*'' -- a type with __iter__, or a
	sequence with __getitem__, as CPython asks (Python/ceval.c:3395)?  The
	probe iter() itself makes (builtins >> ___pyIter___:)."

	^ (self @env1:___hasProtocolForCall___: '__iter__')
		or: [self @env1:___hasProtocolForCall___: '__getitem__']

]

{ #category : 'Grail-Transient Attrs' }
Object >> ___isTransientAttr___: aSymbol [
	"Is aSymbol one of the receiver's class-level __transient__ names (own or
	inherited)?  Asked only by the overrides ___grailInstallTransientAttrs___
	compiles, so only instances of such a class pay for it."

	^ (self class @env1:___pyTransientAttrs___) includesIdentical: aSymbol

]

{ #category : 'Grail-Iterator Protocol' }
Object >> ___nextOrDrained___ [
	"The next item of this iterator, for a loop: the step of a ``for'', a
	comprehension, list(), join() and the like.  Signals PythonLoopDrained when
	__next__ raises StopIteration.  So the loop catches that class around as
	much code as it likes, and a StopIteration from its body, its target or the
	function it calls is never taken for the end of the iterator.

	A native iterator overrides this and ends without a StopIteration at all.
	Every signal of one captures the whole call stack, which made a loop cost
	time in proportion to the depth of the calls around it (#3644).

	In environment 0 because the traceback walk takes an environment-1 block
	for part of a Python frame."

	"What an __iter__ answered, and no iterator at all: a TypeError, as
	CPython's PyObject_GetIter has it, and not a Smalltalk error, which ended
	the program."
	(self _respondsTo: #'__next__' flags: 16r10001) ifFalse: [
		^ TypeError @env1:___signal___: 'iter() returned non-iterator of type '''
			, self @env1:___pyTypeNameForError___ , ''''].
	^ [self @env1:__next__] on: StopIteration do: [:ex |
		PythonLoopDrained ___signal___]

]

{ #category : 'Grail-Testing' }
Object >> ___nonStringResultOf___: aDunder [
	"CPython's ``<dunder> returned non-string (type <T>)'' TypeError, naming
	the receiver's PYTHON type."

	| typeName |
	typeName := [(self @env1:__class__) @env1:__name__ asString]
		on: AbstractException do: [:ex | ex return: self class name asString].
	^ TypeError @env1:___signal___: aDunder , ' returned non-string (type ' , typeName , ')'

]

{ #category : 'Grail-Attribute Access' }
Object >> ___pyattrRecover___: aSelector args: anArray [
	"The doesNotUnderstand hooks' FIRST test (object, PythonInstance, module and
	the kernel-wrapper hooks that used to forward a miss to the wrapped value):
	an attribute-accessor send ``___pyattr_x___'' / ``___pyattr_x___:'' (#965's
	inferred-slot pair, #stage-3's read accessors) reaching a receiver whose
	class has no such accessor -- a kernel receiver (``e.args'', ``x.real''), a
	module or class reached dynamically, a method compiled for one class
	running on another (a class-body borrow, an MI copy).  Answers the read
	through ___pyAttrLoad___: and the 1-arg store through ___pyAttrStore___:put:,
	or #'___noRecover___' for any other selector.

	Cost is the point: this runs on EVERY env-1 miss, and the flag-on miss
	path for an uninferred receiver is DNU + this + the loader.  So: five
	Character compares on the Symbol itself (no asString copy), then the
	attribute name from a per-session memo (session-state slot 28,
	IdentityKeyValueDictionary selector -> Symbol) so the copy + intern happens
	once per selector.  Not flag-gated: the selectors only exist under the
	flags, and a spelled-out test is cheaper than a flag read."

	| sz name memo |
	sz := aSelector size.
	(sz > 13
		and: [(aSelector at: 4) == $p
		and: [(aSelector at: 5) == $y
		and: [(aSelector at: 10) == $_
		and: [(aSelector at: 1) == $_
		and: [(aSelector at: 6) == $a]]]]]) ifFalse: [^ #'___noRecover___'].
	memo := System __sessionStateAt: 28.
	memo == nil ifTrue: [
		memo := IdentityKeyValueDictionary new.
		System __sessionStateAt: 28 put: memo].
	name := memo at: aSelector otherwise: nil.
	name == nil ifTrue: [
		((aSelector copyFrom: 1 to: 10) = '___pyattr_') ifFalse: [^ #'___noRecover___'].
		name := ((aSelector at: sz) == $:)
			ifTrue: [(aSelector copyFrom: 11 to: sz - 4) asSymbol]
			ifFalse: [(aSelector copyFrom: 11 to: sz - 3) asSymbol].
		memo at: aSelector put: name].
	((aSelector at: sz) == $:) ifTrue: [
		anArray size = 1 ifFalse: [^ #'___noRecover___'].
		"A __setattr__ written in Python is asked, as the setter would ask it."
		(self class whichClassIncludesSelector: #'__setattr__:_:' environmentId: 1)
			@env1:___grailIsPythonClass___ ifTrue: [
				self @env1:__setattr__: name asString _: (anArray at: 1).
				^ anArray at: 1].
		^ self @env1:___pyAttrStore___: name put: (anArray at: 1)].
	"The flag-off loader's order: the receiver's dynamic-instVar storage first
	(a stored value, a module global), the full loader on absent.  Only while
	the receiver's ___pyAttrLoad___: is object's own -- a class whose body
	defines __getattribute__ gets its own override at class build, and every
	read must reach it.  A special object (SmallInteger, nil) answers nil to the
	probe and falls through.  A name the class has a data descriptor for is the
	loader's as well (___grailDataDescriptorNamed___:)."
	((self class whichClassIncludesSelector: #'___pyAttrLoad___:' environmentId: 1) == Object)
		ifTrue: [ | v |
			v := self dynamicInstVarAt: name.
			(v == nil or: [self class @env1:___grailDataDescriptorNamed___: name]) ifFalse: [^ v]].
	^ self @env1:___pyAttrLoad___: name

]

{ #category : 'Grail-Attribute Access' }
Object >> ___pyClassNameForError___ [
	"The PYTHON name of a CLASS receiver for an error message -- ``int'', not
	``Integer''.

	The sibling ___pyDnuTypeName___ answers the type of an INSTANCE and is no
	use here: for a class receiver it answers 'type', which is correct for
	``iter(list)'' (``'type' object is not iterable'') and wrong for the two
	messages that name the class ITSELF:

	    type object 'int' has no attribute 'nosuchattr'
	    cannot set 'foo' attribute of immutable type 'int'

	Both used ``self name asString'', the SMALLTALK class name, so they read
	'Integer', 'Unicode7' and 'Float' -- names no Python programmer has seen.
	The classes whose two names happen to coincide (NoneType, frozenset,
	tuple) hid it, which is why it survived: whether the message was right
	depended on which built-in you picked.

	``__name__'' is the same source CPython prints from and Grail already
	answers it correctly for every built-in, so this is DERIVED rather than a
	second table to keep in step.  Wrapped, and falling back to the Smalltalk
	name, because it runs on the error path: a receiver carrying no env-1
	__name__ must still get its exception rather than a nested failure."

	"tp_name rather than __name__ itself: a type CPython implements in C names
	its module there -- ``type object 'collections.deque' has no attribute''."
	^ [self @env1:___pyTpName___]
		on: Error do: [:ex |
			BaseException ___passStackOverflow___: ex.
			ex return: self @env0:name @env0:asString]

]

{ #category : 'Grail-Accessors' }
Object >> ___pyCodePoints___ [
	"The Unicode CODE POINTS of this Python str, one Integer per Python
	character -- nil when the receiver is not a str.

	This is the accessor that spans Grail's str representations.  A str is a
	CharacterCollection (Unicode7/16/32, String, Symbol), or an AbstractPyStr
	wrapping one, or a PyStrSurrogate holding code points no GemStone
	Character can represent.  Code points are the one view all three can
	answer, so a scanning loop written against THIS works for every str --
	where the usual ``(s at: j) codePoint'' works for only two of the three
	and raises on the last.

	Sits beside ___isPyStr___ in env 0 for the same reason: the callers are
	Smalltalk guards, and splitting the definitions across environments would
	make an env-1 lookup find only this one and answer nil for every string.
	From env-1 code, send it as ``@env0:___pyCodePoints___''."

	^ nil

]

{ #category : 'Grail-Attribute Access' }
Object >> ___pyDnuTypeName___ [
	"The PYTHON type name to put in a TypeError raised from the DNU handler.

	``self class name asString'' -- what these messages used before -- leaks
	the Smalltalk class that happens to back a built-in, so ``x[0] = 1'' on a
	float read ``'SmallDouble' object does not support item assignment'' and
	on an int ``'SmallInteger' ...''.  ``type(x).__name__'' is the same source
	CPython prints from and Grail already answers it correctly for every
	built-in (int / float / bool / complex / NoneType / object / set /
	frozenset / ellipsis / generator / str / bytes / range / list / tuple /
	dict / slice) as well as for user classes, so this is DERIVED, not a
	second table to keep in step with the first.

	env 0, because the DNU handler is compiled in env 0.  Wrapped, because it
	runs on the error path: a receiver whose class carries no env-1 __name__
	must still get its TypeError, not a nested failure."

	^ [self @env1:___pyTypeNameForError___]
		on: Error do: [:ex |
			BaseException ___passStackOverflow___: ex.
			ex return: self class name asString]

]

{ #category : 'Grail-Attribute Access' }
Object >> ___pyItemDeletionMessage___ [
	"CPython's refusal for ``del x[i]'', which has TWO wordings and picks
	between them by C slot rather than by anything visible from Python:
	PyObject_DelItem sends an integer key to PySequence_DelItem whenever the
	type has a tp_as_sequence table at all (``doesn't support item
	deletion''), and only falls through to ``does not support item deletion''
	for a type with no sequence table -- int, float, bool, complex, NoneType,
	object, type, ellipsis, generator.  ``tuple'', ``str'', ``bytes'',
	``range'', ``set'', ``frozenset'' and EVERY Python-defined class take the
	first wording (CPython allocates a sequence table for every heap type).

	Read here as: a PythonInstance (Grail's heap type), or a built-in that
	REALLY owns __getitem__ or __contains__.  Ownership, via
	___hasProtocolForCall___:, because the raising fallbacks answer a plain
	probe for everything.  Derived from the receiver rather than enumerated,
	so a type added later gets the right wording without editing a list.

	Residual: the three places Grail deliberately gives an object a
	__getitem__ CPython does not (a module, a class through Metaclass3, a
	BoundMethod) take the ``doesn't'' wording where CPython says ``does
	not''.  That follows from the divergence, not from this rule."

	| seqLike |
	seqLike := (self isKindOf: PythonInstance)
		or: [[(self @env1:___hasProtocolForCall___: '__getitem__')
			or: [self @env1:___hasProtocolForCall___: '__contains__']]
				on: Error do: [:ex | ex return: false]].
	^ '''', self ___pyDnuTypeName___,
		(seqLike
			ifTrue: [''' object doesn''t support item deletion']
			ifFalse: [''' object does not support item deletion'])

]

{ #category : 'Grail-Callable' }
Object >> ___pyNamed___: aString [
	"No-op fallback for the nested-def name stamp emitted by
	FunctionDefAst (``<block> @env0:___pyNamed___: 'name''').  ExecBlock
	overrides this to record ``__name__'' in its side-table; for any
	other value a nested def can evaluate to (e.g. a generator wrapper)
	the name simply isn't recorded.  Always returns self so the stamp is
	transparent in the assignment / decorator pipeline."

	^ self

]

{ #category : 'Grail-Accessors' }
Object >> ___pyPlainStr___ [
	"This Python str as a CharacterCollection the GemStone kernel can index,
	search and concatenate -- nil when no CharacterCollection can hold its
	code points (it contains a lone surrogate), and nil when the receiver is
	not a str at all.

	The companion to ___pyCodePoints___, and the cheaper question.  Most
	string code wants to hand its argument straight to a kernel primitive
	(findString:startingAt:, beginsWith:, copyReplaceAll:with:), and those
	raise an UNCATCHABLE ArgumentTypeError on anything else -- which no Python
	``except'' can see -- so the call site has to ask FIRST.  A nil answer for
	a str is not an error condition: it is the information that a needle
	holding a surrogate can never occur in a surrogate-free haystack, which is
	usually the whole answer the caller needed."

	^ nil

]

{ #category : 'Grail-Protocol' }
Object >> ___pyStarArgumentsFor___: aCallee [
	"The receiver -- the operand of a ``*'' in a CALL's arguments -- as an
	Array, or CPython's refusal of a non-iterable there, which names the
	callee as _PyObject_FunctionStr does (Python/ceval.c:3393-3410):
	``f() argument after * must be an iterable, not int''.  A display's ``*''
	says ``Value after *'' instead (___pyStarToArray___).  aCallee is nil when
	the call site cannot hand it over, and the message then starts at
	``argument''.  A list or tuple takes the fast path first, as in
	___pyStarToArray___: the probe costs a splat call a third of its time."

	self ___splatsDirectly___ ifTrue: [^ self asArray].
	self ___isStarIterable___ ifFalse: [
		^ TypeError @env1:___signal___: (TypeError
			___notIterableArgumentAfterStarMessageFor: self
			prefix: (self @env1:___pyFunctionStrPrefix___: aCallee))].
	^ (list @env1:__new__: self) asArray

]

{ #category : 'Grail-Iteration' }
Object >> ___pyStarToArray___ [
	"Materialize the receiver — the source of a ``*''-unpack in a tuple /
	list literal or in call arguments — into a Smalltalk Array.  ``list''
	(OrderedCollection) and ``tuple'' (Array) are already
	SequenceableCollections and convert directly; any OTHER Python
	iterable (an iterator such as ``reversed(x)'' or ``dict.keys()'' ->
	list_iterator, a generator, map, range, …) is materialized through
	``list''s __iter__/__next__ constructor.  Replaces a bare ``asArray''
	in the splat codegen, which a Python iterator does not understand —
	the crash flask's ``preprocess_request'' hit via
	``(None, *reversed(request.blueprints))''.

	A str is a SequenceableCollection too, but its asArray is an Array of
	Smalltalk Characters -- ``(*'ab',)'' answered two Character objects, where
	iterating a str yields one-character strs.  It takes the iteration path."

	self ___splatsDirectly___ ifTrue: [^ self asArray].
	"CPython's own message for a splat of a non-iterable -- ``[*42]'' and
	``partial(f, *42)'' both say ``Value after * must be an iterable, not
	int'' -- rather than list()'s ``'int' object is not iterable''.  Decided
	by the protocol probe iter() itself uses (builtins>>___pyIter___:), so the
	same objects count as iterable here as there."
	self ___isStarIterable___ ifFalse: [
		^ TypeError @env1:___signal___: (TypeError ___notIterableAfterStarMessageFor: self)].
	^ (list @env1:__new__: self) asArray

]

{ #category : 'Grail-Reflection' }
Object >> ___pythonOnlyBase___ [

	"A base Python gives this class that its Smalltalk ancestry does not have,
	or nil.  Only bool has one -- see Boolean class >> ___pythonOnlyBase___.
	Instance-side so that every class reaches it through Class and Behavior,
	and so does a metaclass, which a metaclass's own __mro__ walks."

	^ nil

]

{ #category : 'Grail-Python Support' }
Object >> ___reboundGlobalAt___: aSymbol [
	"What a program has bound the name of my own def aSymbol to -- I am a module
	-- or nil while the name still means the def: my slot is empty, or holds the
	handle a read of the def as a value left there.  Each call of a module's own
	function asks this (CallAst >> ___emitIRModuleSelfSendOn___:varargs:).

	It asked for the slot alone, and took the handle for a rebound name: one
	``g = f'' made every later call of f cost 8 times as much and take 6 times
	the stack (#3933).  The test is here and not at the call, where it made a
	call-heavy def 60% larger."

	| value |
	value := self dynamicInstVarAt: aSymbol.
	value == nil ifTrue: [^ nil].
	^ (value ___isHandleOf___: aSymbol in: self) ifTrue: [nil] ifFalse: [value]

]

{ #category : 'Grail-Attribute Access' }
Object >> ___refuseReadonlyAttribute___: aName [
	"Refuse a store or a delete of one of the receiver's read-only attributes,
	in CPython's words for it, or answer the receiver.

	Grail keeps the state of several builtins in attributes of the same names
	-- a complex's real and imag, a slice's start, stop and step, a
	classmethod's __func__ -- so an ordinary store rewrote the value itself:
	after ``c = 1j; c.imag = 5'', c was 5j (test_descr test_properties)."

	| name |
	name := aName @env0:asString.
	(self @env0:class ___grailReadonlyAttributes___ includes: name)
		ifTrue: [^ AttributeError @env1:___signal___: 'readonly attribute'].
	(self @env0:class ___grailUnwritableAttributes___ includes: name) ifTrue: [
		^ AttributeError @env1:___signal___: 'attribute ''' , name , ''' of '''
			, (self @env0:class ___grailUnwritableOwnerNameFor___: name) , ''' objects is not writable'].
	^ self

]

{ #category : 'Grail-Testing' }
Object >> ___reprResult___ [
	"Sent to what a __repr__ answered, at every site that takes a repr:
	CPython's PyObject_Repr refuses anything but a str (a subclass is fine)
	with this TypeError.  Grail handed the value on, so ``repr(x)'' could be
	an int, and a list holding such an x failed with a Smalltalk
	doesNotUnderstand: instead.

	A UNARY send to the RESULT, deliberately.  Several of the sites are
	container reprs on the recursive-repr path (test_xml_etree's
	test_recursive_repr, test_reprlib, test_copy), where a wider frame moves
	the VM's stack trip and can surface its re-trip defect -- a str.__mod__
	temp once did.  ``x __repr__ @env0:___reprResult___'' adds no temp and
	pushes nothing before the recursive call.

	Env 0 beside ___isPyStr___, for the same reason: the overrides on
	CharacterCollection and AbstractPyStr must be found by the same lookup."

	^ self ___nonStringResultOf___: '__repr__'

]

{ #category : 'Grail-Python Support' }
Object >> ___resolvedGlobal___ [
	"What a read of a module function's slot answers, given what the slot held
	(NameAst >> ___emitModuleFunctionReadWith___: and its twins): the value
	itself -- unless it is a GrailUnboundDef, a top-level def whose statement
	has not run (#2166), which answers the builtin of that name or raises
	NameError."

	^ self

]

{ #category : 'Grail-Transient Attrs' }
Object >> ___runInstanceSessionInitOnce___ [
	"Run the receiver's ``__session_init__'' if it is committed, its class
	defines one, and it has not run for this object in this session.  Marked
	BEFORE the call, so a hook that reads an attribute it has not yet set
	gets AttributeError rather than recursing.  Answers whether it ran."

	| done |
	self isCommitted ifFalse: [^ false].
	(self class whichClassIncludesSelector: #'__session_init__' environmentId: 1) isNil
		ifTrue: [^ false].
	done := SessionTemps current at: #'GrailTransientInitDone' otherwise: nil.
	done isNil ifTrue: [
		done := IdentitySet new.
		SessionTemps current at: #'GrailTransientInitDone' put: done].
	(done includes: self) ifTrue: [^ false].
	done add: self.
	self perform: #'__session_init__' env: 1.
	^ true

]

{ #category : 'Grail-Session-Local Attrs' }
Object >> ___sessionLocalAttrAt___: aSymbol put: aValue [
	"Store __session_local__ attribute aSymbol of this COMMITTED object
	(docs/Persistent_Modules_and_Classes.md D15) for the routed override
	(object class >> ___grailCompileRoutedAttrAccessors___), which has
	already sent an object not in the repository to its own storage.  While
	a module body other than __main__ runs, the store is the object's: what
	a body makes commits with it (§4).  Then this session's value, if any, is
	dropped and the answer is false, and the override stores.  Otherwise the
	store is this session's and the answer is true.  nil unbinds: the name is
	marked deleted for this session, with the session's own dictionary as
	the mark, which no Python value can be."

	| d |
	(Python at: #'importlib') ___aModuleBodyIsBuilding___ ifTrue: [
		d := self ___sessionLocalAttrsCreate: false.
		d isNil ifFalse: [d removeKey: aSymbol ifAbsent: []].
		^ false].
	d := self ___sessionLocalAttrsCreate: true.
	(aValue == nil or: [aValue == _remoteNil]) ifTrue: [
		d at: aSymbol put: d.
		^ true].
	d at: aSymbol put: aValue.
	"A plain list, dict or set the session stores stands for the object's
	own container, as a copy the read rule makes does, so a module body that
	later changes the object's finds its change in this one too."
	(self ___sessionLocalCopies___: aValue) ifTrue: [
		self ___sessionLocalRegister___: aValue name: aSymbol
			base: (self ___sessionLocalStoredAt___: aSymbol)].
	^ true

]

{ #category : 'Grail-Session-Local Attrs' }
Object >> ___sessionLocalAttrNamesOver___: storedNames [
	"The bound __session_local__ and other dynamic names this session sees,
	given the names the object itself stores: the stored ones less those this
	session deleted, then those only this session bound."

	| d out |
	d := self isCommitted ifTrue: [self ___sessionLocalAttrsCreate: false] ifFalse: [nil].
	d isNil ifTrue: [^ storedNames asArray].
	out := OrderedCollection new.
	storedNames do: [:n | (d at: n otherwise: nil) == d ifFalse: [out add: n]].
	d keysAndValuesDo: [:k :v |
		(v ~~ d and: [(out includesIdentical: k) not]) ifTrue: [out add: k]].
	^ out asArray

]

{ #category : 'Grail-Session-Local Attrs' }
Object >> ___sessionLocalAttrRemove___: aSymbol [
	"Delete __session_local__ attribute aSymbol of this COMMITTED object: from
	the object itself while a module body runs (answer false, and the override
	removes it), otherwise for this session only (answer true), so the object
	keeps its value for every other session."

	^ self ___sessionLocalAttrAt___: aSymbol put: nil

]

{ #category : 'Grail-Session-Local Attrs' }
Object >> ___sessionLocalAttrsCreate: aBoolean [
	"This object's __session_local__ values for THIS SESSION, name -> value
	(a deleted name maps to the dictionary itself), or nil when it has none
	and aBoolean is false.  SessionTemps, keyed by the object: never
	committed, untouched by an abort, empty in a new session.  Only a
	committed object ever gets an entry, so the registry never keeps alive an
	object the session made and dropped."

	| reg d |
	reg := SessionTemps current at: #'GrailSessionLocalAttrs' otherwise: nil.
	reg isNil ifTrue: [
		aBoolean ifFalse: [^ nil].
		reg := IdentityKeyValueDictionary new.
		SessionTemps current at: #'GrailSessionLocalAttrs' put: reg].
	d := reg at: self otherwise: nil.
	(d isNil and: [aBoolean]) ifTrue: [
		d := SymbolKeyValueDictionary new.
		reg at: self put: d].
	^ d

]

{ #category : 'Grail-Session-Local Attrs' }
Object >> ___sessionLocalCopies___: aValue [
	"Is aValue a plain list, dict or set -- a container a session copies
	before it mutates one a committed object holds?  Exactly those classes:
	an instance of a subclass, or any other object, is shared as it is."

	| c n |
	aValue isSpecial ifTrue: [^ false].
	c := aValue class.
	c == OrderedCollection ifTrue: [^ true].
	"By name first: a routed read of a committed object's value asks, and two
	dictionary lookups per read were most of its cost."
	n := c name.
	n == #'set' ifTrue: [^ c == (Python at: #'set')].
	n == #'PyDict' ifTrue: [^ c == (Python at: #'PyDict')].
	^ false

]

{ #category : 'Grail-Session-Local Attrs' }
Object >> ___sessionLocalRegister___: aContainer name: aSymbol base: aBase [
	"Record that aContainer, this session's value of __session_local__
	attribute aSymbol of this committed object, stands for aBase, the
	container the object itself holds.  Only for a base of aContainer's own
	kind: there is nothing else to replay a body's change onto.
	SessionTemps #GrailSessionLocalBases, keyed by aContainer, holds
	{object. name. base. snapshot-or-nil} -- read by importlib class >>
	___sessionLocalBuildBegins___ and ___sessionLocalBuildEnds___."

	| temps reg |
	(aBase == nil or: [aBase == aContainer or: [aBase class ~~ aContainer class]])
		ifTrue: [^ self].
	temps := SessionTemps current.
	reg := temps at: #'GrailSessionLocalBases' otherwise: nil.
	reg isNil ifTrue: [
		reg := IdentityKeyValueDictionary new.
		temps at: #'GrailSessionLocalBases' put: reg].
	reg at: aContainer put: { self. aSymbol. aBase. nil }

]

{ #category : 'Grail-Session-Local Attrs' }
Object >> ___sessionLocalStoredAt___: aSymbol [
	"What this object itself holds in dynamic instVar aSymbol, past every
	override of dynamicInstVarAt: -- a routed one answers the session's value
	or takes a copy, and a subclass's reaches its base's through ``super''.
	The kernel's method, performed on the receiver."

	^ self with: aSymbol performMethod:
		(Object compiledMethodAt: #'dynamicInstVarAt:' environmentId: 0 otherwise: nil)

]

{ #category : 'Grail-Session-Local Attrs' }
Object >> ___sessionLocalStoredValue___: aValue at: aSymbol [
	"What a read of __session_local__ attribute aSymbol of this COMMITTED
	object answers when this session has no value of its own: aValue, the
	object's.  A plain list, dict or set read outside any module body is
	copied into the session first, so mutating it in place --
	``self.handlers.append(h)'' -- changes this session's copy and is not a
	write; later reads answer that copy.  A module body reads and mutates the
	object's own, which commits with what the body made: a copy this session
	already took is set aside while a body runs, and given what the body did
	to the object's when it ends (importlib class >>
	___sessionLocalBuildBegins___).  An inherited name passes a base class's
	override on the way here (its ``super''), and the copy that one took is
	the one answered."

	| d v |
	(aValue == nil or: [(self ___sessionLocalCopies___: aValue) not]) ifTrue: [^ aValue].
	(Python at: #'importlib') ___aModuleBodyIsBuilding___ ifTrue: [^ aValue].
	d := self ___sessionLocalAttrsCreate: true.
	v := d at: aSymbol otherwise: nil.
	(v == nil or: [v == d]) ifFalse: [^ v].
	v := aValue @env1:copy.
	d at: aSymbol put: v.
	self ___sessionLocalRegister___: v name: aSymbol base: aValue.
	^ v

]

{ #category : 'Grail-Session-Local Attrs' }
Object >> ___sessionLocalValueAt___: aSymbol [
	"This session's own value of __session_local__ attribute aSymbol of this
	committed object: nil when it has none, and _remoteNil when it deleted
	the name -- no Python value is _remoteNil.  The routed read answers it,
	or else the object's own through ___sessionLocalStoredValue___:at:."

	| reg d v |
	reg := SessionTemps current at: #'GrailSessionLocalAttrs' otherwise: nil.
	reg == nil ifTrue: [^ nil].
	d := reg at: self otherwise: nil.
	d == nil ifTrue: [^ nil].
	v := d at: aSymbol otherwise: nil.
	v == d ifTrue: [^ _remoteNil].
	^ v

]

{ #category : 'Grail-Iteration' }
Object >> ___splatsDirectly___ [
	"Is the receiver an Array as far as a ``*'' is concerned -- a list or a
	tuple, whose own asArray is its items?  A str is a SequenceableCollection
	too, but its asArray is an Array of Smalltalk Characters, and a class
	that defines __iter__ in Python iterates as that says."

	^ (self isKindOf: SequenceableCollection)
		and: [(self isKindOf: CharacterCollection) not
		and: [(self @env1:___iterIsPythonDefined___) not]]

]

{ #category : 'Grail-Attribute Room' }
Object >> ___storeAttributes___: names values: values [
	"Store dynamic instVars that ___withoutAttributesDo___: took off.  They are
	stored while the receiver is larger than a page, and an object that got
	them then keeps the form with room for them when it returns to its own
	size.  _basicSize: because bytearray refuses a size: while exported, and
	the receiver ends with the size it had; a string's counts characters in one
	direction and bytes in the other, so a string uses size:."

	| isString own room |
	isString := self isKindOf: CharacterCollection.
	own := isString ifTrue: [self size] ifFalse: [self _basicSize].
	room := self class isBytes ifTrue: [17000] ifFalse: [2100].
	own < room ifTrue: [
		isString ifTrue: [self size: room] ifFalse: [self _basicSize: room]].
	1 to: names size do: [:i | self dynamicInstVarAt: (names at: i) put: (values at: i)].
	own < room ifTrue: [
		isString ifTrue: [self size: own] ifFalse: [self _basicSize: own]]

]

{ #category : 'Grail-Attribute Room' }
Object >> ___storeWithRoom___: aSymbol put: aValue [
	"Store one more dynamic instVar after the VM refused it with ``size would
	exceed max small object size''.  It goes in with the others while the
	receiver is larger than a page: an object whose variables just fit takes
	the small form again when it returns to its own size, and would refuse the
	same one."

	| names values |
	names := self dynamicInstanceVariables.
	values := names collect: [:each | self dynamicInstVarAt: each].
	names do: [:each | self dynamicInstVarAt: each put: _remoteNil].
	self ___storeAttributes___: (names copyWith: aSymbol)
		values: (values copyWith: aValue)

]

{ #category : 'Grail-Testing' }
Object >> ___strResult___ [
	"Sent to what a __str__ answered, at every site that takes str(x):
	CPython's PyObject_Str refuses anything but a str (a subclass is fine).
	Grail handed the value on, so ``str(x)'' could be an int, and ``%s'' and
	str.format rendered a None as its Smalltalk printString, 'aNoneType'.
	The same unary-on-the-result shape as ___reprResult___, for the same
	reason.

	The message names __str__ even when the value came from a __repr__ that
	object.__str__ fell back to: CPython's object.__str__ calls the repr
	SLOT, so the only check is PyObject_Str's."

	^ self ___nonStringResultOf___: '__str__'

]

{ #category : 'Grail-Transient Attrs' }
Object >> ___transientAttrAt___: aSymbol [
	"The session value of transient attribute aSymbol, or nil (unset).  The
	first miss on a COMMITTED object in a session runs its class's
	``__session_init__'' once (D5 for an instance), then reads again: a
	committed object faulted into a new session rebuilds its session tier on
	first use."

	| d v |
	d := self ___transientAttrsCreate: false.
	d isNil ifFalse: [
		v := d at: aSymbol otherwise: nil.
		v isNil ifFalse: [^ v]].
	self ___runInstanceSessionInitOnce___ ifFalse: [^ nil].
	d := self ___transientAttrsCreate: false.
	^ d isNil ifTrue: [nil] ifFalse: [d at: aSymbol otherwise: nil]

]

{ #category : 'Grail-Transient Attrs' }
Object >> ___transientAttrAt___: aSymbol put: aValue [
	"Store (or, for nil, unbind) transient attribute aSymbol for this session."

	| d |
	(aValue == nil or: [aValue == _remoteNil])
		ifTrue: [
			d := self ___transientAttrsCreate: false.
			d isNil ifFalse: [d removeKey: aSymbol ifAbsent: []]]
		ifFalse: [(self ___transientAttrsCreate: true) at: aSymbol put: aValue].
	^ aValue

]

{ #category : 'Grail-Transient Attrs' }
Object >> ___transientAttrPairs___ [
	"The bound transient attributes as a flat name/value Array, the shape
	dynamicInstVarPairs answers."

	| d out |
	d := self ___transientAttrsCreate: false.
	d isNil ifTrue: [^ #()].
	out := OrderedCollection new.
	d keysAndValuesDo: [:k :v | out add: k; add: v].
	^ out asArray

]

{ #category : 'Grail-Transient Attrs' }
Object >> ___transientAttrsCreate: aBoolean [
	"This object's class-level ``__transient__'' attributes, name -> value,
	for THIS SESSION (docs/App_Namespaces_Design.md §6.3), or nil when it has
	none and aBoolean is false.  SessionTemps, keyed by the object and held
	STRONGLY for the session's life: a DbTransient slot would revert to nil
	mid-session once nothing else held the object, and a live socket must not
	vanish.  Never committed, untouched by an abort, empty in a new session."

	| reg d |
	reg := SessionTemps current at: #'GrailTransientAttrs' otherwise: nil.
	reg isNil ifTrue: [
		aBoolean ifFalse: [^ nil].
		reg := IdentityKeyValueDictionary new.
		SessionTemps current at: #'GrailTransientAttrs' put: reg].
	d := reg at: self otherwise: nil.
	(d isNil and: [aBoolean]) ifTrue: [
		d := SymbolKeyValueDictionary new.
		reg at: self put: d].
	^ d

]

{ #category : 'Grail-Attribute Access' }
Object >> ___tryBinaryDunderDNU___: aSelector args: anArray [
	"When aSelector is a missing BINARY-OPERATOR dunder, run the Python
	protocol tail (reflected dunder on the operand, else catchable
	TypeError) and return its result; otherwise return the
	#___noBinOp___ sentinel.  Called from BOTH doesNotUnderstand:
	overrides -- Object's (env-1 miss on any receiver) and
	PythonInstance's (which would otherwise misread ``__sub__: other''
	as an attribute-setter and silently store the operand).  Handled at
	dispatch-failure time rather than as object-level default methods,
	which would shadow DNU-based magic like IntEnum member arithmetic."

	| binOp vaSel |
	binOp := nil.
	aSelector == #'__add__:' ifTrue: [binOp := { '+'. #'__radd__:' }].
	aSelector == #'__sub__:' ifTrue: [binOp := { '-'. #'__rsub__:' }].
	aSelector == #'__mul__:' ifTrue: [binOp := { '*'. #'__rmul__:' }].
	aSelector == #'__truediv__:' ifTrue: [binOp := { '/'. #'__rtruediv__:' }].
	aSelector == #'__floordiv__:' ifTrue: [binOp := { '//'. #'__rfloordiv__:' }].
	aSelector == #'__divmod__:' ifTrue: [binOp := { 'divmod()'. #'__rdivmod__:' }].
	aSelector == #'__mod__:' ifTrue: [binOp := { '%'. #'__rmod__:' }].
	aSelector == #'__pow__:' ifTrue: [binOp := { '**'. #'__rpow__:' }].
	aSelector == #'__lshift__:' ifTrue: [binOp := { '<<'. #'__rlshift__:' }].
	aSelector == #'__rshift__:' ifTrue: [binOp := { '>>'. #'__rrshift__:' }].
	aSelector == #'__and__:' ifTrue: [binOp := { '&'. #'__rand__:' }].
	aSelector == #'__or__:' ifTrue: [binOp := { '|'. #'__ror__:' }].
	aSelector == #'__xor__:' ifTrue: [binOp := { '^'. #'__rxor__:' }].
	aSelector == #'__matmul__:' ifTrue: [binOp := { '@'. #'__rmatmul__:' }].
	binOp == nil ifTrue: [^ #'___noBinOp___'].
	"A dunder compiled VARARGS-ONLY (``def __pow__(a, b, modulo=None)``
	in vendored fractions.py) has no fixed ``__pow__:`` selector, so the
	send landed here -- dispatch the ``___pow__:kw:`` form before
	running the fallback protocol."
	vaSel := ('_' , (aSelector asString copyFrom: 1
		to: aSelector asString size - 1) , ':kw:') asSymbol.
	(self @env1:___respondsTo___: vaSel)
		ifTrue: [^ self perform: vaSel env: 1
			withArguments: { anArray. nil }].
	^ self @env1:___binOpFallback___: (anArray at: 1)
		op: (binOp at: 1) reflected: (binOp at: 2)

]

{ #category : 'Grail-Attribute Access' }
Object >> ___tryClassMethodDNU___: aSelector args: anArray [
	"@classmethod reached through an INSTANCE.

	Codegen emits a direct instance-side send for ``self.cm(args)'',
	but ClassDefAst compiles @classmethod/@staticmethod defs onto the
	METACLASS (category ``Grail-Class Methods'').  Forward with the
	class as the receiver, matching Python's classmethod-via-instance
	binding.

	PythonInstance carries its own copy of this probe because there it
	must run BEFORE that class's attribute-setter interpretation (a
	1-arg ``cm:'' would otherwise be stored as an instance attribute).
	This one serves every OTHER receiver -- in particular subclasses of
	kernel classes (str/bytes/tuple/list/dict), which are NOT
	PythonInstances and so never reach that copy.  markupsafe's
	``Markup.__add__'' calling ``self.escape(value)'' is the motivating
	case.

	Both the plain selector and the varargs form (``_cm:kw:'', emitted
	when the def has *args/**kwargs or defaults) are probed.  The
	category gate keeps synthesized class-attribute accessors
	(``Grail-Class Attrs'') and ordinary Smalltalk class-side methods
	out.  Answers #'___noClassMethod___' when nothing matches."

	| meta owner s |
	meta := self class class.
	owner := meta whichClassIncludesSelector: aSelector environmentId: 1.
	(owner notNil and: [
		(owner categoryOfSelector: aSelector environmentId: 1)
			= #'Grail-Class Methods']) ifTrue: [
		^ self class perform: aSelector env: 1
			withArguments: anArray asArray].
	s := aSelector asString.
	(s size > 0 and: [s last = $:]) ifTrue: [
		| colonIdx baseName varargsSel |
		colonIdx := s indexOf: $:.
		baseName := s copyFrom: 1 to: colonIdx - 1.
		varargsSel := ('_' , baseName , ':kw:') asSymbol.
		owner := meta whichClassIncludesSelector: varargsSel environmentId: 1.
		(owner notNil and: [
			(owner categoryOfSelector: varargsSel environmentId: 1)
				= #'Grail-Class Methods']) ifTrue: [
			| wrapped |
			wrapped := Array new: 2.
			wrapped at: 1 put: anArray asArray.
			wrapped at: 2 put: nil.
			^ self class perform: varargsSel env: 1 withArguments: wrapped]].
	^ #'___noClassMethod___'

]

{ #category : 'Grail-Attribute Access' }
Object >> ___tryMetaclassMethodDNU___: aSelector args: anArray [
	"A metaclass method reached by a DIRECT SEND rather than an attribute load.

	``ABCMeta.__instancecheck__'' ends in ``return cls.__subclasscheck__(...)'',
	and inside a method ``cls'' IS the receiver, so codegen takes the self-send
	fast path and emits a plain ``__subclasscheck__:'' send.  That dispatches on
	the USING class, where the sibling metaclass method is not -- Grail records a
	metaclass rather than making the class an instance of it, so the two live in
	unrelated chains.  ___pyAttrLoad___'s metaclass consult never runs, because
	no attribute was loaded.

	Catching it here rather than teaching the fast path to sit this one out keeps
	the cost where it belongs: on the miss, which is the only case that needs it.
	Answers #'___noMetaMethod___' when nothing matches, so a genuine unknown send
	still raises MNU.

	Only a Behavior receiver qualifies.  An INSTANCE of a class whose metaclass
	defines the selector must not reach it -- in Python a metaclass method is not
	part of the instance protocol."

	| s base handle isVarargs |
	(self isKindOf: Behavior) ifFalse: [^ #'___noMetaMethod___'].
	self @env1:___grailMetaclass___ == nil ifTrue: [^ #'___noMetaMethod___'].
	s := aSelector asString.
	base := (s includesValue: $:)
		ifTrue: [s copyFrom: 1 to: (s indexOf: $:) - 1]
		ifFalse: [s].
	"The varargs form arrives as ``_name:kw:'' carrying {positional. kwargs}
	rather than the arguments themselves; its Python name drops the leading
	underscore this convention added."
	isVarargs := (s endsWith: ':kw:')
		and: [base size > 1 and: [(base at: 1) == $_]].
	isVarargs ifTrue: [base := base copyFrom: 2 to: base size].
	"A special method first as the metaclass has it: a value with no handle -- a
	staticmethod, a partial, None -- and where the handle below would be
	object's default."
	(isVarargs not and: [Object @env1:___grailIsProtocolDunderName___: base]) ifTrue: [
			(self @env1:___grailMetaclassSpecial___: base asSymbol with: anArray asArray)
				ifNotNil: [:answer | ^ answer value]].
	handle := self @env1:___metaclassMethodFor___: base asSymbol.
	handle == nil ifTrue: [^ #'___noMetaMethod___'].
	isVarargs ifTrue: [
		^ handle @env1:value: (anArray at: 1) value: (anArray at: 2)].
	^ handle @env1:value: anArray asArray value: nil

]

{ #category : 'Grail-Attribute Access' }
Object >> ___unaryOperandErrorMessage___: aSelector [
	"CPython's refusal for a unary operator applied to a type that has no
	such dunder; nil when aSelector is not one of the four.

	TWO WORDINGS, and the difference is not cosmetic: three of them name
	the OPERATOR GLYPH and abs() names the FUNCTION, because that is what
	the reader typed.

	    -x       bad operand type for unary -: 'X'
	    abs(x)   bad operand type for abs(): 'X'

	The type name comes from ___pyDnuTypeName___ rather than ``self class
	name asString'', which is what the caller used to build and which
	LEAKED THE SMALLTALK CLASS: ``-'ab''' read ``bad operand type for
	unary -: 'Unicode7''', a list read 'OrderedCollection', a dict
	'PyDict' and object() 'Object'.  Four of nine receiver kinds named a
	class no Python programmer has heard of -- the exact bug
	___pyDnuTypeName___ was written for, in a message that had not been
	converted."

	| glyph |
	glyph := nil.
	aSelector == #'__neg__' ifTrue: [glyph := '-'].
	aSelector == #'__pos__' ifTrue: [glyph := '+'].
	aSelector == #'__invert__' ifTrue: [glyph := '~'].
	glyph == nil ifFalse: [
		^ 'bad operand type for unary ' , glyph , ': ''' ,
			self ___pyDnuTypeName___ , ''''].
	aSelector == #'__abs__' ifTrue: [
		^ 'bad operand type for abs(): ''' , self ___pyDnuTypeName___ , ''''].
	^ nil

]

{ #category : 'Grail-Attribute Access' }
Object >> ___valueField___: aName [
	"The field aName (#'___year___') of a date, datetime, time or timedelta.
	CPython keeps these in C fields, out of Python's reach; under
	``_year'' a subclass that stored self._year changed the value (#3952).  On
	Object, as the fields are: an enum with a date mixin holds them too.

	An object committed by an earlier Grail holds them as _year, and keeps
	them.  It is one with none of the fields its constructor always stores: a
	nil alone does not say so, as tzinfo is nil for a naive time, and storing
	nil stores nothing."

	| value |
	(value := self dynamicInstVarAt: aName) == nil ifFalse: [^ value].
	^ self ___valueFieldsHaveOldNames___
		ifTrue: [
			| s |
			s := aName asString.
			self dynamicInstVarAt: ('_' , (s copyFrom: 4 to: s size - 3)) asSymbol]
		ifFalse: [nil]

]

{ #category : 'Grail-Attribute Access' }
Object >> ___valueFieldNames___: names [
	"The names of this object's fields, for ___pyHiddenStateNames___: names, and
	the ones an earlier Grail gave them in an object that it committed."

	self ___valueFieldsHaveOldNames___ ifFalse: [^ names].
	^ names , (names collect: [:each | | s |
		s := each asString.
		('_' , (s copyFrom: 4 to: s size - 3)) asSymbol])

]

{ #category : 'Grail-Attribute Access' }
Object >> ___valueFieldsHaveOldNames___ [
	"Whether the fields are under the names an earlier Grail gave them, or are
	absent: see ___valueField___:."

	^ (self dynamicInstVarAt: #'___hour___') == nil
		and: [(self dynamicInstVarAt: #'___year___') == nil
		and: [(self dynamicInstVarAt: #'___days___') == nil]]

]

{ #category : 'Grail-Attribute Room' }
Object >> ___withoutAttributesDo___: growBlock [
	"Evaluate growBlock, which makes the receiver larger, with the receiver's
	dynamic instVars taken off, and put them back after.  For a growth that
	___attributesBlockGrowthBy___: answers true for."

	| names values |
	names := self dynamicInstanceVariables.
	values := names collect: [:each | self dynamicInstVarAt: each].
	names do: [:each | self dynamicInstVarAt: each put: _remoteNil].
	^ growBlock ensure: [self ___storeAttributes___: names values: values]

]

{ #category : 'Grail-Attribute Access' }
Object >> doesNotUnderstand: aSelector args: anArray envId: envId [
	"Bound-method-via-attribute-load fallback.

	In Python, ``obj.method`` (without calling) yields a bound method
	that can be stored, passed around, or later invoked.  When ``attr``
	names a method that takes arguments (e.g. OrderedCollection >>
	append:), a bare unary send has no matching selector.  Rather than
	emit an explicit BoundMethod wrapper at every attribute load (most of
	which DO refer to instVar/property values), intercept at DNU time and
	synthesize the BoundMethod when the send fails AND the class has a
	same-named callable selector (``attr:``, ``attr:_:`` etc.).
	All other unknown sends fall through to super.

	WHAT ACTUALLY ARRIVES HERE IS NARROWER THAN THAT SUGGESTS, and the
	difference cost a real defect (see the 0-arg branch below).  This
	comment used to say ``our codegen emits attribute reads as `obj attr`
	(a unary message send)'', which has not been true for some time:
	AttributeAst >> ___emitSmalltalkOn___ emits ``value
	@env1:___pyAttrLoad___: #attr'', and THAT helper probes every arity
	variant -- the varargs ``_attr:kw:'' included -- and makes its own
	BoundMethod.  A plain ``k.zero'' answers a bound method even though a
	real 0-arg ``zero'' exists, which a bare send would have called.

	So a bare send reaching this DNU is a CALL, not a method read: an
	operator, or an explicit ``k.m()''.  Reason about new branches here
	from that, not from the sentence above."

	| s has cls binOp clsMeth metaMeth varargsSel |
	envId = 1 ifFalse: [
     ^ MessageNotUnderstood new
         receiver: self selector: aSelector args: anArray envId: envId ; 
         signal ].
	[:rec | rec == #'___noRecover___' ifFalse: [^ rec]] value: (self ___pyattrRecover___: aSelector args: anArray).
	s := aSelector asString.
	cls := self class.
	"Whether the class's OWN env-1 methods hold a selector.  Asked of the class,
	not of ``cls methodDictForEnv: 1'': that builds a merged COPY of the whole
	method dictionary, and this handler runs on every env-1 miss -- every
	``if x:'' on an object without __bool__ took it, and in an ElementTree
	parse the copies were a fifth of the time (#1214).  A String probe also
	interns nothing: includesSelector: looks the Symbol up, never creates it."
	has := [:sel | cls includesSelector: sel environmentId: 1].
	"A missing BINARY-OPERATOR dunder takes the Python protocol tail:
	reflected dunder on the operand, else catchable TypeError.  Handled
	HERE at dispatch-failure time (not as object-level default methods,
	which would shadow DNU-based magic like IntEnum member arithmetic --
	``Color.RED + 1'' resolves through this very handler's
	BoundMethod/varargs machinery)."
	binOp := self ___tryBinaryDunderDNU___: aSelector args: anArray.
	binOp == #'___noBinOp___' ifFalse: [^ binOp].
	"A SELF-SEND TO A METHOD THE CLASS HOLDS AS AN ATTRIBUTE.  A class a
	metaclass BUILT -- typing's NamedTupleMeta returns the class
	collections.namedtuple made, and setattr()s the body's methods onto it --
	holds them as class attributes, not compiled methods.  Those methods were
	compiled on the class statement's own class, so a sibling call inside one
	(jinja2's ``Token.test_any'' calls ``self.test(expr)'') is a plain
	Smalltalk self-send, and the namedtuple class does not understand it.
	CPython finds the function in the class's __dict__; so does this, by
	loading the attribute (which binds it) and calling that.

	A CLASS receiver takes the same route, looking in its OWN dict rather than
	its metaclass's: a @classmethod moved that way calls its siblings as
	``cls.three(x, 2, 3)'', a send to the namedtuple class, whose metaclass
	compiled nothing of the sort -- an uncatchable MessageNotUnderstood
	(#1455; pytest's ParameterSet is a NamedTuple whose classmethods call each
	other).  The compiled-name test below still asks ``cls'', which for a
	class is its metaclass, where a class's own @classmethods live.

	A class also takes the ZERO-argument form, ``cls.zero()'', which an
	instance does not: unary sends to instances are how Grail's own code
	probes for an optional protocol, and a held attribute answering one would
	change what the probe sees.  Names starting ``__'' -- dunders and Grail's
	``___'' internals -- stay out for a class too."
	(((s @env0:indexOf: $:) @env0:> 0)
		or: [(self isKindOf: Behavior)
			and: [s @env0:size @env0:< 2 or: [(s @env0:copyFrom: 1 to: 2) @env0:~= '__']]]) ifTrue: [
		| varargs pyName held |
		varargs := (s @env0:size @env0:> 4) and: [(s @env0:endsWith: ':kw:')
			and: [(s @env0:at: 1) == $_]].
		pyName := varargs
			ifTrue: [s @env0:copyFrom: 2 to: s @env0:size @env0:- 4]
			ifFalse: [(s @env0:indexOf: $:) @env0:= 0
				ifTrue: [s]
				ifFalse: [s @env0:copyFrom: 1 to: (s @env0:indexOf: $:) @env0:- 1]].
		"Only for a name the class does NOT compile in any arity.  A class that
		defines ``register'' and was sent the wrong arity of it must still get
		the ordinary refusal: the attribute read finds its own method, whose
		varargs forwarder performs the missing fixed selector again -- which
		recursed argparse to the stack limit."
		held := ((importlib @env0:___pythonNameFamilyOf___: aSelector)
				@env0:anySatisfy: [:sel |
					(cls @env0:whichClassIncludesSelector: sel environmentId: 1) @env0:notNil])
			ifTrue: [nil]
			ifFalse: [[ | root |
					root := (self isKindOf: Behavior) ifTrue: [self] ifFalse: [cls].
					"BOTH HOMES of a class attribute.  A runtime store on a
					CANONICAL class -- every class of an imported module, which
					is what typing.NamedTuple's setattr() runs against -- lands
					in the session overlay, not the committed holder
					___classChainAttrLookup___: reads.  Only a __main__ class
					kept it in the holder, so this branch worked in a script and
					not in the module that imported it (#1455)."
					(root @env1:___classChainAttrLookup___: pyName @env0:asSymbol)
						@env0:ifNil: [self @env1:___classAttrOverlayLookup___: root
							name: pyName @env0:asSymbol]]
				@env0:on: AbstractException do: [:ex |
					BaseException @env0:___passStackOverflow___: ex.
					ex @env0:return: nil]].
		held @env0:notNil ifTrue: [ | fn |
			fn := self @env1:___pyAttrLoad___: pyName @env0:asSymbol.
			^ varargs
				ifTrue: [fn @env1:value: (anArray @env0:at: 1) value: (anArray @env0:at: 2)]
				ifFalse: [fn @env1:value: anArray value: nil]]].
	"A METACLASS METHOD reached as a DIRECT SEND on the class.  Inside a compiled
	method body ``cls.__subclasscheck__(c)'' emits the send __subclasscheck__:
	rather than an attribute load, so the metaclass consult in ___pyAttrLoad___:
	never runs -- and the class's own Smalltalk metaclass, a Metaclass3, does not
	understand it.  That is how a metaclass calling its own sibling hook died
	(test_typechecks's ABC.__instancecheck__ calls cls.__subclasscheck__).

	Invoked with the class prepended as the cls parameter, and dispatched off
	the recorded metaclass because the class is not a Smalltalk instance of it."
	(self isKindOf: Behavior) ifTrue: [ | meta base tbl |
		"The table is read DIRECTLY: this runs in the DNU path for EVERY class
		that fails a send, including kernel classes whose metaclass chain does
		not reach object, where the env-1 ___grailMetaclass___ send is itself a
		MessageNotUnderstood."
		tbl := SessionTemps @env0:current
			@env0:at: #'GrailClassMetaclass' otherwise: nil.
		meta := tbl == nil ifTrue: [nil] ifFalse: [tbl @env0:at: self otherwise: nil].
		(meta @env0:notNil
			and: [(meta @env0:whichClassIncludesSelector: aSelector environmentId: 1)
				@env0:notNil]) ifTrue: [
			base := (s @env0:includes: $:)
				ifTrue: [s @env0:copyFrom: 1 to: (s @env0:indexOf: $:) @env0:- 1]
				ifFalse: [s].
			"What meta inherits here may be object's default, and the special
			method it has a value: a staticmethod, a partial, None."
			(Object @env1:___grailIsProtocolDunderName___: base) ifTrue: [
				(self @env1:___grailMetaclassSpecial___: base @env0:asSymbol with: anArray @env0:asArray)
					@env0:ifNotNil: [:answer | ^ answer @env0:value]].
			"This method compiles in env 0, so the UnboundMethod protocol -- which
			is env 1 -- needs explicit annotations."
			^ (UnboundMethod @env1:definingClass: meta selector: base @env0:asSymbol)
				@env1:value: (Array @env0:with: self) @env0:, anArray value: nil]].
	"__init_subclass__ is an IMPLICIT CLASSMETHOD (PEP 487): its method
	compiles INSTANCE-side and running it against a CLASS receiver is the
	established convention -- the class-creation runner performMethod:s it
	exactly that way.  But a fixed-arity hook (``def __init_subclass__(cls,
	x)'') gets a varargs forwarder that re-dispatches to its fixed selector
	with a VIRTUAL self-send, and when self is a class the lookup runs the
	METACLASS chain and arrives here: ``a Metaclass3 does not understand
	#__init_subclass__:'', uncatchable, at every ``class C(Base, x=1)'' whose
	hook declares a required parameter.  Finish the dispatch the way it was
	started -- non-virtually, against the class's own instance side.  Scoped
	to the one selector family whose instance-side methods legitimately take
	class receivers; anything else keeps failing exactly as before."
	(self isKindOf: Behavior) ifTrue: [ | iscBase iscOwner iscMeth |
		iscBase := (s @env0:includes: $:)
			ifTrue: [s @env0:copyFrom: 1 to: (s @env0:indexOf: $:) @env0:- 1]
			ifFalse: [s].
		iscBase @env0:= '__init_subclass__' ifTrue: [
			iscOwner := self @env0:whichClassIncludesSelector: aSelector
				environmentId: 1.
			iscOwner == nil ifFalse: [
				iscMeth := iscOwner @env0:compiledMethodAt: aSelector
					environmentId: 1.
				iscMeth == nil ifFalse: [
					anArray @env0:size @env0:= 0 ifTrue: [
						^ self @env0:performMethod: iscMeth].
					anArray @env0:size @env0:= 1 ifTrue: [
						^ self @env0:with: (anArray @env0:at: 1)
							performMethod: iscMeth].
					anArray @env0:size @env0:= 2 ifTrue: [
						^ self @env0:with: (anArray @env0:at: 1)
							with: (anArray @env0:at: 2) performMethod: iscMeth].
					anArray @env0:size @env0:= 3 ifTrue: [
						^ self @env0:with: (anArray @env0:at: 1)
							with: (anArray @env0:at: 2)
							with: (anArray @env0:at: 3) performMethod: iscMeth].
					anArray @env0:size @env0:= 4 ifTrue: [
						^ self @env0:with: (anArray @env0:at: 1)
							with: (anArray @env0:at: 2)
							with: (anArray @env0:at: 3)
							with: (anArray @env0:at: 4) performMethod: iscMeth]]]]].
	"A missing ITEM dunder -- ``x in y'', ``y[i]'', ``y[i] = v'', ``del y[i]''
	-- raises CPython's catchable TypeError instead of an UNCATCHABLE env-1
	MessageNotUnderstood that no Python ``except'' can see.

	``__getitem__:'' was for a long time deliberately left OUT of this list,
	on the ground that ``__len__ / __iter__ / __getitem__ double as soft-miss
	PROBES all over Grail's own machinery''.  Two things have since made that
	true of __len__ and __iter__ only.  (1) __iter__ acquired a REAL
	object-level fallback of its own (``object >> __iter__'' below), so the
	no-blanket rule already does not describe it.  (2) Every ownership probe
	Grail has -- ___protocolOwnedBy___:name:, ___matchDefinesOwnSelector___:,
	___hasProtocolForCall___: -- was written to look BELOW the raising
	fallback level precisely so a fallback __getitem__: cannot be mistaken
	for a real one; their comments already describe the blanket as if it
	existed.  What stood in its place was a hard-coded list of types someone
	had to remember to extend: int (Int.gs), NoneType (NoneType.gs) and
	PythonInstance each grew a private copy, while float, bool, complex,
	object, set, frozenset and ellipsis were never given one and killed the
	process on ``x[0]''.

	A DNU INTERCEPT rather than a real ``object >> __getitem__:'': method
	lookup is left untouched.  ``whichClassIncludesSelector:'' keeps answering
	nil, nothing that probes for ownership has to learn a new exclusion, and
	``hasattr(x, '__getitem__')'' still answers False for the receivers this
	covers -- object(), a set, a frozenset -- where a real object-level method
	would have made it True for every object alive, which is not what CPython
	reports.  (float / bool / int / str already answer True for an unrelated
	reason: an instance attribute load reaches the CLASS-side __getitem__:
	Subscript.gs installs on Float / Boolean / Integer / CharacterCollection.
	That leak predates this and is untouched by it.)  The intercept fires only
	where dispatch has ALREADY failed.

	__len__ is still NOT intercepted -- truthiness checks on user instances
	and PyDateTime formatting soft-miss it -- so len(None)-style calls remain
	a documented residual.  PythonInstance is excluded throughout because it
	carries real methods for all four selectors, so an intercept here could
	never fire for one.  (The exclusion was originally written because that
	class's own DNU read an unknown one-argument keyword send as an attribute
	STORE.  It raises AttributeError now -- see PythonInstance >>
	doesNotUnderstand:args:envId: -- so only the first reason still applies.)"
	(self isKindOf: PythonInstance) ifFalse: [
		aSelector == #'__contains__:' ifTrue: [
			TypeError @env1:___signal___: ('argument of type ''',
				self ___pyDnuTypeName___,
				''' is not iterable')].
		aSelector == #'__getitem__:' ifTrue: [
			TypeError @env1:___signal___: ('''',
				self ___pyDnuTypeName___,
				''' object is not subscriptable')].
		aSelector == #'__setitem__:_:' ifTrue: [
			TypeError @env1:___signal___: ('''',
				self ___pyDnuTypeName___,
				''' object does not support item assignment')].
		aSelector == #'__delitem__:' ifTrue: [
			TypeError @env1:___signal___: self ___pyItemDeletionMessage___]].
	"Missing UNARY operator dunders (``~None'', ``-None'', ``+None'',
	``abs(None)'') raise CPython's catchable TypeError.

	A kernel-backed receiver can be refused HERE, before any resolution is
	attempted, because it has no Python class body that could still supply
	the dunder.  A PythonInstance can not, so it is refused at the END of
	the 0-arg path instead, once the varargs, classmethod and metaclass
	probes have all missed -- see the matching send down there.  Nor can a
	class with a metaclass, whose dunder may be a value the metaclass holds.  Splitting
	it that way is what lets both kinds reach the same TypeError without
	this early exit shadowing a method a user class really does define."
	((self isKindOf: PythonInstance)
		or: [(self isKindOf: Behavior) and: [self @env1:___grailMetaclass___ ~~ nil]]) ifFalse: [
		(self ___unaryOperandErrorMessage___: aSelector) ifNotNil: [:___um |
			TypeError @env1:___signal___: ___um]].
	"GRAIL_DIRECT_CALLS: a direct ``recv foo: a'' / ``recv foo'' that missed is a
	Python CALL -- load the attribute and call it; a missing name raises the
	loader's AttributeError, a missing dunder declines and the tails below run
	as before the flag existed (see ___directCallRecover___:args:).  Placed
	after the two Behavior-only branches, which serve direct sends codegen
	already emitted before this flag, and before every remaining probe, so a
	stored callable on a kernel-backed or foreign receiver pays the memoised
	name lookup, the load and the call.  Not gated on the flag: code compiled
	with it on runs in sessions started with it off too (the deployed stdlib,
	after a default install), where ``f.cb(1)'' on a function died uncaught."
	[:rec | rec == #'___noRecover___' ifFalse: [^ rec]]
		value: (self ___directCallRecover___: aSelector args: anArray).
	(s size > 0 and: [s last = $:]) ifTrue: [
		"Keyword selector like `name:_:_:` — the corresponding Python
		function may have been compiled as varargs (`_name:kw:`) because
		it has *args/**kwargs or defaults.  Extract the base name from
		the selector (everything up to the first colon), look for the
		varargs form on this class, and dispatch with positional={anArray}
		and kwargs=nil."
		| colonIdx baseName varargsSel |
		colonIdx := s indexOf: $:.
		baseName := s copyFrom: 1 to: colonIdx - 1.
		varargsSel := ('_' , baseName , ':kw:') asSymbol.
		(has value: varargsSel) ifTrue: [
			| wrapped |
			wrapped := Array new: 2.
			wrapped at: 1 put: anArray.
			wrapped at: 2 put: nil.
			^ self perform: varargsSel env: 1 withArguments: wrapped
		].
		"@classmethod through an instance -- see ___tryClassMethodDNU___:."
		clsMeth := self ___tryClassMethodDNU___: aSelector args: anArray.
		clsMeth == #'___noClassMethod___' ifFalse: [^ clsMeth].
		"A sibling method on a recorded ``metaclass='' -- see
		___tryMetaclassMethodDNU___:args:."
		metaMeth := self ___tryMetaclassMethodDNU___: aSelector args: anArray.
		metaMeth == #'___noMetaMethod___' ifFalse: [^ metaMeth].
		^ MessageNotUnderstood new
        receiver: cls selector: aSelector args: anArray envId: envId ;
        signal
	].
	"Unary selector with 0 args — return BoundMethod if class has any
	same-named callable form (for `f = obj.method` patterns)."
	anArray size = 0 ifFalse: [
     ^ MessageNotUnderstood new
        receiver: cls selector: aSelector args: anArray envId: envId ; 
        signal ].
	"A 0-arg send whose only same-named method is the VARARGS form is a
	CALL, not a method read.  ``def __neg__(self, context=None)'' compiles
	to ___neg__:kw: with no 0-arg __neg__, so ``-x'' -- which UnaryOpAst
	emits as the bare send ``x __neg__'' -- landed here and got the bound
	method back as the VALUE of the expression: ``-Decimal(45)'' answered
	<BoundMethod object at 0x...> rather than Decimal('-45'), silently and
	with no error to point at.

	Reading a method as an attribute does NOT come through here.  ``k.zero''
	is served by the attribute path, which probes every arity variant
	INCLUDING the varargs one and makes its own BoundMethod; that is why
	``k.zero'' answers a bound method even though a real 0-arg ``zero''
	exists, which a bare send would have called.  So the reads this branch
	was written for were already someone else's job, and what actually
	reached it was operators.

	The fixed-arity spellings below keep answering a BoundMethod: a class
	with only ``foo:'' cannot satisfy a 0-arg call at all, so there is no
	call to prefer."
	varargsSel := ('_' , s , ':kw:') asSymbol.
	(has value: varargsSel) ifTrue: [
		| wrapped |
		wrapped := Array new: 2.
		wrapped at: 1 put: anArray.
		wrapped at: 2 put: nil.
		^ self perform: varargsSel env: 1 withArguments: wrapped].
	((has value: s , ':')
		or: [(has value: s , ':_:')
			or: [has value: s , ':_:_:']])
		ifTrue: [^ BoundMethod @env1:receiver: self selector: aSelector].
	"A 0-arg @classmethod called through an instance (``self.cm()'').
	Grail resolves the ``obj.m'' / ``obj.m()'' ambiguity in favour of
	CALLING for 0-arg instance methods, so do the same here."
	clsMeth := self ___tryClassMethodDNU___: aSelector args: anArray.
	clsMeth == #'___noClassMethod___' ifFalse: [^ clsMeth].
	"A 0-arg sibling method on a recorded ``metaclass='' -- see
	___tryMetaclassMethodDNU___:args:."
	metaMeth := self ___tryMetaclassMethodDNU___: aSelector args: anArray.
	metaMeth == #'___noMetaMethod___' ifFalse: [^ metaMeth].
	"A unary operator on a receiver that has no such dunder in ANY shape --
	every probe above has now missed, so nothing can still supply it.

	Without this a PythonInstance fell straight to the MNU below, and a
	Smalltalk MessageNotUnderstood is NOT catchable from Python: ``try: -obj
	except TypeError:'' did not handle it, it ABORTED the enclosing module.
	An error a program cannot catch is worse than a wrong message, which is
	why this is not merely about matching CPython's wording.

	The early exit above already refused kernel-backed receivers, so what
	arrives here is the user-defined classes it deliberately skipped."
	(self ___unaryOperandErrorMessage___: aSelector) ifNotNil: [:___um |
		TypeError @env1:___signal___: ___um].
  ^ MessageNotUnderstood new
      receiver: cls selector: aSelector args: anArray envId: envId ;
      signal

]

{ #category : 'Grail-Phase A Dynamic InstVars' }
Object >> dynamicInstVarAt: aSymbol ifAbsent: absentBlock [
	"Return the value of aSymbol's dynamic instance variable.  If no
	such instance variable exists, evaluate absentBlock and return
	its value.

	Treats Smalltalk ``nil'' as equivalent to ``absent'': Python's
	``None'' is a distinct NoneType singleton, never Smalltalk nil,
	so a nil read from dynamic-instVar storage can only mean ``slot
	does not exist''.  The nil-as-absent convention is enforced by
	Grail's own runtime helpers; Python user code can't violate it
	because the bridge never wraps Smalltalk nil into a Python-
	visible value.

	Used by Phase A NameAst codegen to raise NameError when a
	module-scope read names a binding that ``del'' removed (or that
	was never created).

	``self.x'' compiles to this too, with ___pyAttrLoad___: in the block.  A
	class that was given a data descriptor for the name reads that first
	(___grailDataDescriptorNamed___:), so the object's own value is no answer
	and the block is what finds one."

	| val |
	val := self dynamicInstVarAt: aSymbol.
	(val == nil or: [self class @env1:___grailDataDescriptorNamed___: aSymbol])
		ifTrue: [^ absentBlock value].
	^ val

]

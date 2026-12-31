Class {
	#name : 'NameError',
	#superclass : 'Exception',
	#category : 'Grail-Exceptions'
}

{ #category : 'Grail-Name Errors' }
NameError class >> ___deleteDoitGlobal___: aName scope: aScope [
	"``global x; del x'' in code an exec() compiled: the twin of
	___storeDoitGlobal___:value:scope:, emptying the exec's scope slot and
	taking the name out of its globals dict.  CPython's DELETE_GLOBAL pops the
	dict and raises NameError when it held no such name -- builtins do not
	count (Python/bytecodes.c:1683-1695).

	The dict goes FIRST, because it can be a view of this very scope: a
	module's dict handed to exec() reads and writes the exec's scope while it
	runs (builtins >> ___lendModuleDict___:to:).  Emptying the slot first left
	that view nothing to delete, and its __delitem__ raised KeyError for a
	name it had just reported holding (#2378).  For any other dict the order
	makes no difference."

	(self ___unbindDoitGlobal___: aName scope: aScope)
		ifFalse: [^ self ___signalUndefined___: aName]

]

{ #category : 'Grail-Python Attrs' }
NameError class >> ___pythonValueAttrs___ [
	"The keyword attributes are VALUES -- ``e.name'' is a string or None, never
	a callable -- so a load performs the accessor instead of wrapping it as a
	BoundMethod.  Without this ``ImportError('m').path'' read as a bound method,
	and so did the ``name'' of every ModuleNotFoundError the importer raised."

	^ super ___pythonValueAttrs___
		add: #'name';
		yourself

]

{ #category : 'Grail-Name Errors' }
NameError class >> ___requireBuildClass___ [
	"Refuse a class statement whose builtins namespace has no
	``__build_class__''.

	CPython's LOAD_BUILD_CLASS looks the name up in the code's builtins and
	raises NameError with the bare text ``__build_class__ not found'' -- not
	the usual ``name '...' is not defined'', which is why this does not go
	through ___signalUndefined___:.

	Emitted by ClassDefAst only inside a doit under a ``__builtins__''
	override, so an ordinary class definition never reaches it."

	| b inst |
	b := System @env0:myUserProfile @env0:symbolList @env0:objectNamed: #builtins.
	b == nil ifTrue: [^ nil].
	inst := [b @env0:___instance___] @env0:on: Error do: [:ex | nil].
	inst == nil ifTrue: [^ nil].
	(inst @env1:___grailBuiltinsOverride___) @env0:isNil ifTrue: [^ nil].
	^ inst
		@env1:___lookUpInBuiltinsOverride___: '__build_class__'
		ifAbsent: [ | instance |
			instance := self @env1:___new___.
			instance @env1:___args___: { '__build_class__ not found' }.
			instance @env1:___signal___: '__build_class__ not found']

]

{ #category : 'Grail-Name Errors' }
NameError class >> ___resolveBuiltinOrSignal___: aName [
	"Last chance for a bare name the compiler could not bind -- the BUILTINS
	half of CPython's LOAD_GLOBAL, which searches the module's globals and
	then builtins before raising.  Answers the value if either has one, and
	raises exactly as ___signalUndefined___: does otherwise.

	IT USED TO SEE ONLY INJECTED NAMES, and that made ONE ``global''
	statement poison a builtin for a WHOLE MODULE:

	    def shadow():
	        global all            # anywhere in the module
	        all = lambda x: 'x'

	    def plain_read():
	        return all([1, 1])    # never mentions global -- NameError

	``global all'' promotes ``all'' to a module-scope name, exactly as
	CPython does, so every read of it in the module compiles to a module
	attribute load rather than a builtin reference -- including reads in
	functions that never declared it, and in lambdas.  CPython survives that
	because the global MISS falls back to builtins; Grail's fallback knew
	only about ``builtins.__dict__[name] = value'' injections, so it did not
	find ``all'' and every such read raised NameError.  Reading a name you
	intend to shadow BEFORE assigning it is the ordinary save-and-restore
	idiom, so this was a live trap, not a test artifact (test_builtin
	test_all, test_any, test_callable, test_general_eval).

	``builtins.__dict__[name] = value'' is a real Python idiom, and gettext is
	its canonical user -- ``gettext.install()'' publishes the translation
	function as ``_'' so that ``_('msg')'' works everywhere afterwards.  Grail
	resolved names entirely at COMPILE time, so a name that did not exist yet
	compiled to an unconditional raise and no later injection could be seen.
	The gap was general, not about ``_'': any injected name failed the same
	way.

	Called ONLY where the old code raised unconditionally, which is what makes
	it safe: a name that resolves today never reaches here, so no working
	lookup changes and nothing is added to the hot path.  A miss still raises
	the same NameError, with the same message and the same ``name'' attribute.

	Note the ``_'' spelling.  PythonParser renames ``_'' to ___unused___ (a
	bare underscore is not a valid Smalltalk identifier), so compiled code
	reads the renamed name; gettext's install() publishes BOTH spellings, and
	this resolver simply answers whichever it is asked for."

	| b inst v sym |
	sym := aName @env0:asSymbol.
	b := System @env0:myUserProfile @env0:symbolList @env0:objectNamed: #builtins.
	b == nil ifTrue: [^ self ___signalUndefined___: aName].
	inst := [b @env0:___instance___] @env0:on: Error do: [:ex | nil].
	inst == nil ifTrue: [^ self ___signalUndefined___: aName].
	"A RUNNING exec()/eval() MAY HAVE BEEN HANDED A LIVE LOCALS MAPPING, one
	Grail could not copy into the doit's scope -- so the name misses the scope
	and arrives here.  It is a LOCAL, so it is looked up before builtins and
	before the override, exactly where the scope copy would have put it."
	(inst @env1:___grailLiveLocals___) @env0:isNil ifFalse: [
		| found |
		found := inst
			@env1:___lookUpInLiveLocals___: aName
			ifAbsent: [#'___grailLiveLocalsMiss___'].
		(found @env0:== #'___grailLiveLocalsMiss___') ifFalse: [^ found]].
	"AND THE GLOBALS MAPPING MAY BE LIVE TOO, for the same reason and one
	argument over.  After the locals, before builtins -- that is the order a
	seeded scope would have produced."
	(inst @env1:___grailLiveGlobals___) @env0:isNil ifFalse: [
		| found |
		found := inst
			@env1:___lookUpInLiveGlobals___: aName
			ifAbsent: [#'___grailLiveLocalsMiss___'].
		(found @env0:== #'___grailLiveLocalsMiss___') ifFalse: [^ found]].
	"A RUNNING exec()/eval() MAY HAVE REPLACED BUILTINS ENTIRELY.  CPython
	takes a piece of code's builtins namespace from its globals, so
	``exec(src, {'__builtins__': {}})'' runs source with none, and
	``{'__builtins__': m}'' runs it with m's.  That is an exclusive choice,
	not an extra place to look: falling through to the real builtins after
	the override missed would hand back exactly the name the caller took
	away, which is the whole point of passing an empty one."
	(inst @env1:___grailBuiltinsOverride___) @env0:isNil ifFalse: [
		^ inst
			@env1:___lookUpInBuiltinsOverride___: aName
			ifAbsent: [self ___signalUndefined___: aName]].
	"INJECTED names first, and UNGATED: anything at all may be written into
	builtins at run time, so the curated list below must not police this arm."
	v := inst @env0:dynamicInstVarAt: sym ifAbsent: [nil].
	v == nil ifFalse: [^ v].
	"The module's own dunders.  CPython's builtins namespace holds them, so a
	lookup that falls through to builtins finds them: ``eval('__name__', {})''
	is 'builtins' (#1527).  They live in the module's SLOTS, where builtins >>
	initialize binds them and the module accessors read them, so neither the
	arm above nor the gated one below sees them -- ___builtinNamespaceNames___
	leaves them out on purpose, because in MODULE code they are the module's
	own and never fall through to here.  (__spec__ is a dynamic instVar and
	the arm above already answers it.)"
	((#(#'__name__' #'__doc__' #'__package__' #'__loader__') @env0:includes: sym)
		and: [inst @env0:includesKey: sym])
			ifTrue: [^ inst @env0:at: sym].
	"Then the REAL builtins, through the same chain codegen resolves them
	with (NameAst >> emitBuiltinFirstClassRead:on:) -- ___globalAt___: wraps
	a builtins METHOD as a BoundMethod and caches the wrap, so ``all is all''
	stays true, and answers a builtins CLASS (TypeError, int) directly.

	GATED on ___builtinNamespaceNames___ for the reason NameAst >>
	isResolvableSymbol: is: the builtins class is also Grail's implementation
	namespace, so an ungated probe resolves names CPython would not -- an
	undefined ``instance'' or ``new'' would come back as a BoundMethod
	instead of raising.  The curated list is exactly CPython's builtins
	namespace."
	(b @env0:___builtinNamespaceNames___ @env0:includes: sym) ifTrue: [
		^ inst @env1:___globalAt___: sym
			otherwise: [self ___signalUndefined___: aName]].
	^ self ___signalUndefined___: aName

]

{ #category : 'Grail-Name Errors' }
NameError class >> ___resolveDoitGlobal___: aName scope: aScope [
	"A free name read by code an exec() compiled -- top level or inside a def
	it defines -- that had no slot in the exec's scope when it was compiled
	(NameAst >> emitDoitEnclosingScopeLoad:on:).  CPython's LOAD_GLOBAL reads
	the GLOBALS DICT as the code runs, and a function an exec defines runs
	long after the exec returned, so ``g['y'] = 2'' made afterwards, or a later
	exec's ``me = g()'', must be visible to it.

	The exec's globals dict hangs off its scope (builtins >> ___execScopeFor___:).
	Which of the two is current depends on whether that exec is still RUNNING:
	while it is, its own bindings are in the scope and reach the dict only when
	it finishes; once it is over, the dict is the truth and may have been
	written since.  Builtins last, through the ordinary resolver, which also
	answers the live mappings and the __builtins__ override of a running exec."

	| inst d sym v found |
	sym := NameAst doitScopeNameFor: aName asSymbol.
	inst := [(System myUserProfile symbolList objectNamed: #builtins) ___instance___]
		on: Error do: [:ex | ex return: nil].
	d := [aScope dynamicInstVarAt: #'___grailExecGlobals___']
		on: AbstractException do: [:ex | ex return: nil].
	(inst notNil and: [(inst @env1:___grailDoitScope___) == aScope]) ifTrue: [
		v := aScope at: sym ifAbsent: [nil].
		v == nil ifFalse: [^ v]].
	"A module's globals() view is asked whether it HOLDS the name first: its
	 reads go through the module's attribute lookup, which reaches the module
	 object's own attributes as well -- ``globals()['__class__']'' was the
	 module's class, while ``'__class__' in globals()'' was False and CPython
	 raises KeyError -- and ``exec(src, globals(), {})'' then read __class__
	 from it (test_super test_various___class___pathologies).  Any other
	 mapping is asked directly, so a dict subclass's __missing__ answers, as
	 LOAD_GLOBAL's PyMapping_GetOptionalItem lets it."
	(d ~~ nil and: [(d isKindOf: PyModuleDict) not
		or: [(d @env1:__contains__: aName asString) == true]]) ifTrue: [
			found := [d @env1:__getitem__: aName asString]
				on: KeyError do: [:ex | ex return: #'___grailExecGlobalsMiss___'].
			found == #'___grailExecGlobalsMiss___' ifFalse: [^ found]].
	v := aScope at: sym ifAbsent: [nil].
	v == nil ifFalse: [^ v].
	^ self ___resolveBuiltinOrSignal___: aName

]

{ #category : 'Grail-Name Errors' }
NameError class >> ___resolveDoitGlobalPastLocals___: aName scope: aScope [
	"A free name read in a def, lambda, generator expression or class body of
	source exec() or eval() ran with SEPARATE locals, when only those locals
	bind it (NameAst >> ___readsPastDoitLocals___, #3617): CPython's
	LOAD_GLOBAL, so the globals mapping as it is now and then the builtins.

	aScope holds the locals laid over the globals, so it is not asked, and nor
	is a locals mapping that is read live."

	| view found inst live |
	view := aScope at: #'___pyGlobalsView___' otherwise: nil.
	view isNil ifTrue: [view := aScope dynamicInstVarAt: #'___grailExecGlobals___'].
	view isNil ifTrue: [view := aScope dynamicInstVarAt: #'___grailGlobalsBesideLiveLocals___'].
	"A module's view is asked first, as in ___resolveDoitGlobal___:scope:."
	(view notNil and: [(view isKindOf: PyModuleDict) not
		or: [(view @env1:__contains__: aName asString) == true]]) ifTrue: [
			found := [view @env1:__getitem__: aName asString]
				on: KeyError do: [:ex | ex return: #'___grailExecGlobalsMiss___'].
			found == #'___grailExecGlobalsMiss___' ifFalse: [^ found]].
	inst := (System myUserProfile symbolList objectNamed: #builtins) ___instance___.
	live := inst @env1:___grailLiveLocals___.
	live isNil ifTrue: [^ self ___resolveBuiltinOrSignal___: aName].
	^ [inst @env1:___grailLiveLocals___: nil.
		self ___resolveBuiltinOrSignal___: aName]
			ensure: [inst @env1:___grailLiveLocals___: live]

]

{ #category : 'Grail-Name Errors' }
NameError class >> ___resolveDoitName___: aName [
	"A free name read by the top-level code of an exec()/eval() that was handed
	a LIVE mapping (NameAst >> ___readsDoitLiveMapping___), resolved in
	CPython's LOAD_NAME order as the code runs: the locals mapping, then the
	doit's own scope (the seeded plain-dict globals, and anything the source
	has bound), then the globals mapping if that is live too, then builtins.

	A separate entry from ___resolveBuiltinOrSignal___: because that one is
	also reached from ordinary MODULE code, which must never see an exec()'s
	scope just because it was called from inside one."

	| b inst scope v found liveLocals liveGlobals |
	b := System myUserProfile symbolList objectNamed: #builtins.
	b == nil ifTrue: [^ self ___signalUndefined___: aName].
	inst := [b ___instance___] on: Error do: [:ex | nil].
	inst == nil ifTrue: [^ self ___signalUndefined___: aName].
	liveLocals := inst @env1:___grailLiveLocals___.
	liveLocals isNil ifFalse: [
		found := inst
			@env1:___lookUpInLiveLocals___: aName
			ifAbsent: [#'___grailLiveLocalsMiss___'].
		found == #'___grailLiveLocalsMiss___' ifFalse: [^ found]].
	scope := inst @env1:___grailDoitScope___.
	(scope isKindOf: SymbolDictionary) ifTrue: [
		v := scope at: (NameAst doitScopeNameFor: aName asSymbol) ifAbsent: [nil].
		v == nil ifFalse: [^ v]].
	liveGlobals := inst @env1:___grailLiveGlobals___.
	(liveGlobals notNil and: [liveGlobals ~~ liveLocals]) ifTrue: [
		found := inst
			@env1:___lookUpInLiveGlobals___: aName
			ifAbsent: [#'___grailLiveLocalsMiss___'].
		found == #'___grailLiveLocalsMiss___' ifFalse: [^ found]].
	"Builtins last, exactly as ___resolveBuiltinOrSignal___: finishes -- with
	the live mappings masked, so it does not ask them a second time (a
	mapping's __missing__ may have side effects, or answer differently)."
	^ [inst @env1:___grailLiveLocals___: nil.
		inst @env1:___grailLiveGlobals___: nil.
		self ___resolveBuiltinOrSignal___: aName]
			ensure: [
				inst @env1:___grailLiveLocals___: liveLocals.
				inst @env1:___grailLiveGlobals___: liveGlobals]

]

{ #category : 'Grail-Name Errors' }
NameError class >> ___signal___: aMessage name: aName [
	"Raise NameError with aMessage, carrying CPython's ``name'' attribute.

	``name'' is what traceback.py needs to say anything helpful: it is the
	misspelling to match candidates against, and it is also tested directly
	against sys.stdlib_module_names to produce
	``Did you forget to import 'io'?''.  Without it neither is computable.

	Stored as a dynamic instVar under its own Python name, the idiom __notes__
	uses -- ___pyAttrLoad___ probes dynamic instVars before the method chain, so
	``e.name'' answers the value rather than a BoundMethod."

	| instance |
	instance := self @env1:___new___.
	instance @env1:___args___: { aMessage }.
	instance @env0:dynamicInstVarAt: #'name' put: aName @env0:asString.
	^ instance @env1:___signal___: aMessage

]

{ #category : 'Grail-Name Errors' }
NameError class >> ___signalUnboundFree___: aName [
	"Raise NameError for a FREE variable read while its enclosing scope's cell is
	empty -- the closure ran before the enclosing function assigned the name, or
	after it deleted it.  CPython's error for that read is a NameError, where a
	local read is UnboundLocalError (#1712)."

	^ self
		___signal___: 'cannot access free variable ''' @env0:, aName @env0:asString
			@env0:, ''' where it is not associated with a value in enclosing scope'
		name: aName

]

{ #category : 'Grail-Name Errors' }
NameError class >> ___signalUndefined___: aName [
	"Raise NameError for an unbound name.  The parser has a spelling of its own
	for ``_'', which code an exec() compiled looks up under."

	| spelled |
	spelled := (NameAst ___isUnderscoreBinding___: aName) ifTrue: ['_'] ifFalse: [aName asString].
	^ self
		___signal___: 'name ''' @env0:, spelled @env0:, ''' is not defined'
		name: spelled

]

{ #category : 'Grail-Name Errors' }
NameError class >> ___storeDoitGlobal___: aName value: aValue scope: aScope [
	"``global x; x = v'' in code an exec() compiled: the exec's scope, as before,
	and its globals DICT as well.  CPython's STORE_GLOBAL writes the dict the
	exec was handed, and a function the exec defines can run long after the exec
	returned -- ``def f(): global X; X = 2'' called then left ``ns['X']'' as it
	was, the scope reaching the dict only through a later exec's reflect-back
	(test_type_params test_name_non_collision_13).  While the exec still runs,
	its own reflect-back carries the same value over, so writing now changes
	nothing there.  Answers aValue, as an assignment does."

	| globals |
	globals := aScope dynamicInstVarAt: #'___grailExecGlobals___'.
	"A dict exec() ran in stores into the scope itself."
	globals class == PyExecGlobals ifTrue: [^ globals at: aName asString put: aValue].
	aScope at: (NameAst doitScopeNameFor: aName asSymbol) put: aValue.
	globals == nil ifFalse: [globals @env1:__setitem__: aName asString _: aValue].
	^ aValue

]

{ #category : 'Grail-Name Errors' }
NameError class >> ___unbindDoitGlobal___: aName scope: aScope [
	"Unbind the global aName as ___deleteDoitGlobal___:scope: says, and answer
	whether it was bound."

	| slot globals inGlobals |
	slot := NameAst doitScopeNameFor: aName asSymbol.
	globals := [aScope dynamicInstVarAt: #'___grailExecGlobals___']
		on: AbstractException do: [:ex | ex return: nil].
	inGlobals := globals notNil and: [(globals @env1:__contains__: aName asString) == true].
	((aScope at: slot ifAbsent: [nil]) isNil and: [inGlobals not]) ifTrue: [^ false].
	inGlobals ifTrue: [globals @env1:__delitem__: aName asString].
	aScope at: slot put: nil.
	^ true

]

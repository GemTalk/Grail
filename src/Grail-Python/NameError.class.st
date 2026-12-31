Class {
	#name : 'NameError',
	#superclass : 'Exception',
	#category : 'Grail-Exceptions'
}

{ #category : 'Grail-Name Errors' }
NameError class >> ___deleteDoitGlobal___: aName scope: aScope [
	"``global x; del x'' in code an exec() compiled, the twin of
	___storeDoitGlobal___:value:scope:.  CPython's DELETE_GLOBAL pops the
	dict and raises NameError when it held no such name -- builtins do not
	count (Python/bytecodes.c:1683-1695)."

	(self ___unbindDoitGlobal___: aName scope: aScope)
		ifFalse: [^ self ___signalUndefined___: aName]

]

{ #category : 'Grail-Name Errors' }
NameError class >> ___doitGlobalAt___: aName scope: aScope [
	"The global of the exec() or eval() whose scope aScope is, or nil.

	The mapping hangs off the scope (PyExecNamespace, builtins >>
	___freshExecScopeOver___:).  A scope with none -- a REPL's, an embedder's -- is
	its own globals.

	A module's globals() view answers for what the module holds, not for the module
	object's attributes: ``exec(src, globals(), {})'' read __class__ from it
	(test_super test_various___class___pathologies).  A dict subclass is asked as
	Python asks it, so its __missing__ answers, as LOAD_GLOBAL's
	PyMapping_GetOptionalItem lets it."

	| globals key |
	globals := aScope dynamicInstVarAt: #'___grailExecGlobals___'.
	globals == nil ifTrue: [
		^ aScope at: (NameAst doitScopeNameFor: aName asSymbol) otherwise: nil].
	key := aName asString.
	(globals class == PyDict or: [globals class == PyExecGlobals])
		ifTrue: [^ globals at: key otherwise: nil].
	(globals isKindOf: PyModuleDict) ifTrue: [^ globals ___heldValueAt___: key].
	^ [globals @env1:__getitem__: key] on: KeyError do: [:ex | ex return: nil]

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
	"A global read by code that exec() or eval() compiled, for a name that has no
	slot in aScope, the scope it was compiled against, or an empty one (NameAst >>
	emitDoitEnclosingScopeLoad:on:).  CPython's LOAD_GLOBAL: the globals mapping as
	it is now, then the builtins."

	^ (self ___doitGlobalAt___: aName scope: aScope)
		ifNil: [self ___resolveBuiltinOrSignal___: aName]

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
	"``global x; x = v'' in code an exec() compiled.  CPython's STORE_GLOBAL writes
	the dict the exec was handed, there and then, and a function the exec defines
	can run long after the exec returned (test_type_params
	test_name_non_collision_13).  A dict or module that is a view of aScope
	changes the slot as well (PyExecNamespace).  A dict subclass's own __setitem__
	is not called, as in CPython.  Answers aValue, as an assignment does."

	| globals |
	globals := aScope dynamicInstVarAt: #'___grailExecGlobals___'.
	globals == nil
		ifTrue: [aScope at: (NameAst doitScopeNameFor: aName asSymbol) put: aValue]
		ifFalse: [
			(globals isKindOf: PyDict)
				ifTrue: [globals at: aName asString put: aValue]
				ifFalse: [globals @env1:__setitem__: aName asString _: aValue]].
	^ aValue

]

{ #category : 'Grail-Name Errors' }
NameError class >> ___unbindDoitGlobal___: aName scope: aScope [
	"Unbind the global aName as ___deleteDoitGlobal___:scope: says, and answer
	whether it was bound."

	| slot globals |
	globals := aScope dynamicInstVarAt: #'___grailExecGlobals___'.
	globals == nil ifTrue: [
		slot := NameAst doitScopeNameFor: aName asSymbol.
		(aScope at: slot otherwise: nil) == nil ifTrue: [^ false].
		aScope at: slot put: nil.
		^ true].
	(globals isKindOf: PyDict) ifTrue: [
		| found |
		found := true.
		globals removeKey: aName asString ifAbsent: [found := false].
		^ found].
	(globals @env1:__contains__: aName asString) == true ifFalse: [^ false].
	globals @env1:__delitem__: aName asString.
	^ true

]

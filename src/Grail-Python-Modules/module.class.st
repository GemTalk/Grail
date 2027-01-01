"Python module type — root class for all Python modules in Grail.

Concrete modules (sys, math, builtins, importlib, ...) are direct
subclasses of this class. Each module is a singleton; the class-side
`instance` method returns its sole instance.

Storage:
  * `module` inherits from `SymbolDictionary`. Module-level Python
    globals are stored as entries in the instance's dictionary slot
    and resolved through Smalltalk symbol-list lookup at compile time.
    The compile pipeline in `importlib loadModuleFromPath:` depends on
    this for variable resolution.
  * Module-level Python globals are GemStone dynamic instVars, which cap
    at 255 per object.  The 256th and later go to an unbounded holder in
    one of them, and that module's class gets readers that look there
    (see ___storeNewGlobal___:put:).  A module made by hand, which is an
    instance of this class itself, changes to PyManyNamesModule instead.
  * In contrast, builtins (abs, len, type, ...) are dispatched via
    real env-1 methods on the `builtins` class — see
    docs/Rewrite_Dispatch_Model.md. The dictionary-style storage here
    is only used for module-level user globals, not for builtins.

Inheritance:
  * `builtins` is the leaf subclass for the Python builtins module,
    holding all builtin methods (`abs:`, `len:`, `_print:kw:`, etc.).
    Other Python modules also subclass `module` directly. The
    inheritance is a Smalltalk implementation detail, not a Python
    type-theoretic claim — `type(math)` and `type(builtins)` should
    both report as `<class 'module'>`.

User-defined Python modules are compiled to real Smalltalk classes
with explicit instance variables for the module's globals; the
dictionary-style storage here is only used for the legacy built-in
module singletons.

"
Class {
	#name : 'module',
	#superclass : 'SymbolDictionary',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Singleton' }
module class >> ___adoptInstance___: anInstance [
	"Register an already-created instance as the singleton.  Called by
	importlib's ``loadModuleFromPath:'' BEFORE running the module body's
	``initialize'' — without this, any code in the body that resolves a
	module-scope name (e.g. ``self _Foo''  in
	``isinstance(item, _Foo)'' from a method body) goes through
	``self class ___instance___'' which then sees a nil classInstVar
	and mints a SECOND instance, runs initialize on it, and ends up
	with two parallel copies of every class the module defines.
	The xfail regression
	``FlaskScaffoldingTestCase >> testModuleSingletonReturnsSameClass''
	flips to green when this hook is wired."

	self ___sessionInstances___ at: self put: anInstance

]

{ #category : 'Grail-Module Defaults' }
module class >> ___classDefaultFor: anOwner at: aSymbol compute: aBlock [
	"Evaluate a CLASS-BODY method's default argument ONCE, in the class body, and
	keep it on the defining class so every call that omits the argument gets the
	SAME object -- which is what CPython does, because a default lives on the
	function rather than being part of the call.

	WHAT THIS REPLACES.  A class-body def compiles to a Smalltalk METHOD, so it has
	no def-time wrapper block to hold a default the way a nested def does, and
	codegen emitted the default EXPRESSION INLINE in the binding.  Measured for
	``class C: def acc(self, item, bucket=[])'': CPython answers [1, 2] over two
	calls and Grail answered [2], the two lists were not identical objects, and a
	side-effecting default fired once per call instead of once per def -- three
	calls, three evaluations, where CPython evaluates at def time and never again.

	OWNED BY THE DEFINING CLASS, not by the receiver's class.  The lookup below
	walks outward from whatever object the method is running on, and the key is
	qualified with the DEFINING class's name, so only one class in the chain can
	answer it.  Without that qualification a parent's method invoked through
	super() on a child that also defines the same parameter would find the CHILD's
	default object and mutate the wrong list -- reachable, and silent.

	OFF the class's attributes, in the same session-local side table the module
	defaults use, so it never appears in vars(), dir() or the class's own attribute
	overlay.  A record on the class restores it in a session that did not run the
	class body (___recordClassDefaultOf:at:value:block:).  Keyed
	by the class OBJECT, so re-importing a module builds a fresh class and
	therefore fresh defaults -- CPython re-executes the def and gets new objects
	too."

	| tbl inner v |
	anOwner isNil ifTrue: [^ aBlock value].
	tbl := module ___moduleDefaultsTable___.
	inner := tbl at: anOwner otherwise: nil.
	inner isNil ifTrue: [
		inner := IdentityKeyValueDictionary new.
		tbl at: anOwner put: inner].
	"OVERWRITE, never memoise.  This send IS the def-time evaluation -- it is emitted
	in the class body, so it runs exactly when CPython evaluates the default, and
	CPython re-executing a def REPLACES __defaults__ rather than keeping the first
	value.  ``at:ifAbsent:'' here was a real defect, not a micro-optimisation: the
	comment above assumed re-importing a module builds a fresh class and therefore
	fresh defaults, and for a CANONICAL (deployed, committed) module that is false --
	the class object survives while the module's globals are re-created.  So
	dataclasses.py's ``def __init__(self, default=MISSING, ...)'' kept MISSING from
	the FIRST execution while the module global became a NEW MISSING, so
	``f.default is MISSING'' -- an identity test dataclasses relies on -- went false.
	The visible symptom was three steps away: a REQUIRED dataclass field stopped
	being required, because _process_class read the stale sentinel as a real default
	and synthesised __init__ with it (``Config()'' bound name=MISSING instead of
	raising TypeError).  DataclassesTestCase>>testDefaults, in shard 0 only, because
	it needs the module executed twice in one session."
	v := aBlock value.
	inner at: aSymbol put: v.
	self ___recordClassDefaultOf: anOwner at: aSymbol value: v block: aBlock.
	^ v

]

{ #category : 'Grail-Module Defaults' }
module class >> ___classDefaultOf: aClass at: aSymbol [
	"aClass's own stored default for aSymbol, or nil (Object >>
	___grailClassDefault___:of:).  A session that did not run the class body
	finds nothing in its table the first time, and takes the value from the
	class's record (#3701)."

	| inner |
	inner := module ___moduleDefaultsTable___ at: aClass otherwise: nil.
	inner ifNotNil: [
		(inner at: aSymbol otherwise: nil) ifNotNil: [:v | ^ v]].
	^ self ___restoreClassDefaultOf: aClass at: aSymbol

]

{ #category : 'Grail-Module Defaults' }
module class >> ___classDefaultOwnedBy: aReceiver at: aSymbol [
	"The stored class-body default for aSymbol, found by walking outward from the
	object the method is running on.  Answers nil when there is none, which is the
	signal for the caller to fall back to evaluating the expression -- so a shape
	this does not reach degrades to the old behaviour rather than to an error.

	Starts at aReceiver's class for an instance and at aReceiver itself when the
	receiver IS a class (a classmethod's), then follows superclasses.  aSymbol
	carries the defining class's name, so one class in the chain answers unless
	two have that name; a method's own code asks ___classDefaultOf:at: instead."

	| start cls |
	aReceiver isNil ifTrue: [^ nil].
	start := (aReceiver isKindOf: Behavior)
		ifTrue: [aReceiver]
		ifFalse: [aReceiver class].
	cls := start.
	[cls notNil] whileTrue: [
		| found |
		"nil rather than a marker: a stored default is never Smalltalk nil.
		 Python's None is a distinct object here, so a parameter whose default
		 IS None still answers a real value."
		found := self ___classDefaultOf: cls at: aSymbol.
		found isNil ifFalse: [^ found].
		cls := [cls superclass] on: Error do: [:e | e return: nil]].
	^ nil

]

{ #category : 'Grail-Module Defaults' }
module class >> ___classDefaultRecordOf: aClass [
	"The defaults recorded on aClass (___recordClassDefaultOf:at:value:block:),
	key -> value or block, or nil when it has none."

	| idx holder |
	(aClass isKindOf: Behavior) ifFalse: [^ nil].
	idx := aClass class allInstVarNames indexOf: #'___dynInstVars___'.
	idx == 0 ifTrue: [^ nil].
	holder := aClass instVarAt: idx.
	holder == nil ifTrue: [^ nil].
	^ holder dynamicInstVarAt: #'___grailMethodDefaults___'

]

{ #category : 'Grail-Session Globals' }
module class >> ___forgetSessionGlobalsOf___: aName [
	"Drop this session's own values for the module named aName.  Called when
	that module's body starts to run again (a rebuild in place, a reload), so
	the new definitions are not hidden behind the old session's changes."

	| reg doomed |
	"...and its DELETIONS (module >> ___markGlobalDeleted___:).  A body that runs
	again re-creates what it defines, as CPython's reload re-executes the body
	over the namespace; a tombstone left from before would keep hiding a def
	the new body no longer deletes."
	#(#'GrailSessionModuleGlobals' #'GrailDeletedGlobals') do: [:key |
		reg := SessionTemps current at: key otherwise: nil.
		reg == nil ifFalse: [
			doomed := OrderedCollection new.
			reg keysDo: [:m |
				((m at: #'__name__' otherwise: nil) ifNotNil: [:n | n asString = aName asString])
					== true ifTrue: [doomed add: m]].
			doomed do: [:m | reg removeKey: m ifAbsent: []]]]

]

{ #category : 'Grail-Annotations' }
module class >> ___functionAnnotationsTable___ [
	"Session-local map  module-instance -> (function-name-string ->
	annotations dict).  Held in SessionTemps so it is never committed
	(module instances are already session-local) and keyed by identity,
	so it holds no persistent references and -- unlike a dynamic instVar
	on the module -- contributes nothing to the module's globals() /
	__dict__ enumeration."

	| st tbl |
	st := SessionTemps current.
	tbl := st at: #GrailModuleFunctionAnnotations otherwise: nil.
	tbl isNil ifTrue: [
		tbl := IdentityKeyValueDictionary new.
		st at: #GrailModuleFunctionAnnotations put: tbl].
	^ tbl

]

{ #category : 'Grail-Signatures' }
module class >> ___functionDefaultKeysTable___ [
	"Session-local module-instance -> (function-name -> key entry); see
	___setFunctionDefaults___:keys:block:."

	| st tbl |
	st := SessionTemps current.
	tbl := st at: #GrailModuleFunctionDefaultKeys otherwise: nil.
	tbl isNil ifTrue: [
		tbl := IdentityKeyValueDictionary new.
		st at: #GrailModuleFunctionDefaultKeys put: tbl].
	^ tbl

]

{ #category : 'Grail-Signatures' }
module class >> ___functionDefaultsTable___ [
	"Session-local module-instance -> (function-name -> defaults block); see
	___functionSignatureTable___.

	Its OWN SessionTemps key.  It shared #GrailModuleFunctionDefaults with
	___moduleDefaultsTable___, so the two kept one inner dictionary per module,
	and whichever table touched a module first chose its kind.  When the memo
	came first, that was an IDENTITY dictionary, and a later ``at: aName
	asString'' (a fresh String every time) could never find the block it had
	stored."

	| st tbl |
	st := SessionTemps current.
	tbl := st at: #GrailModuleFunctionDefaultBlocks otherwise: nil.
	tbl isNil ifTrue: [
		tbl := IdentityKeyValueDictionary new.
		st at: #GrailModuleFunctionDefaultBlocks put: tbl].
	^ tbl

]

{ #category : 'Grail-Signatures' }
module class >> ___functionSignatureTable___ [
	"Session-local  module-instance -> (function-name -> spec).  Held in
	SessionTemps and keyed by identity, for the same reasons as
	___functionAnnotationsTable___: module instances are session-local, so this
	must never be committed."

	| st tbl |
	st := SessionTemps current.
	tbl := st at: #GrailModuleFunctionSignatures otherwise: nil.
	tbl isNil ifTrue: [
		tbl := IdentityKeyValueDictionary new.
		st at: #GrailModuleFunctionSignatures put: tbl].
	^ tbl

]

{ #category : 'Grail-Session Globals' }
module class >> ___installSessionGlobalReaders___ [
	"Make this module class's global reads and listings consult the session's
	own values (module >> ___sessionGlobals___), in THIS session only.

	Installed on the first session-local store to one of its modules, as
	transient session methods (Behavior >> ___compileSessionMethod:...):
	never committed, invisible to other sessions, and absent from every
	module this session has not changed, whose reads stay the primitive.
	That is the point.  A persistent override on ``module'' made every global
	read in every module a Smalltalk send, and the RecursionError conversion
	runs in a reserve of about 343 frames: BaseExceptionTestCase
	test_recursion_raises_recursion_error failed with any version of it, and
	passed or failed with the size of the override's frame.  A module this
	session patched pays one send per global read.

	Not over a class's own persistent override of these selectors (a
	module-level ``__transient__'', D12): a session method would shadow it.
	The store funnel checks for that first (___globalStoreIsSessionLocal___)."

	| temps done |
	temps := SessionTemps current.
	done := temps at: #'GrailSessionGlobalReaders' otherwise: nil.
	done == nil ifTrue: [
		done := IdentitySet new.
		temps at: #'GrailSessionGlobalReaders' put: done].
	(done includes: self) ifTrue: [^ self].
	self @env1:___compileSessionMethod: 'dynamicInstVarAt: aSymbol
	"A module global as this session sees it: its own value or deletion first
	(module >> ___sessionGlobals___), then the module''s.  Installed by
	module class >> ___installSessionGlobalReaders___."
	| reg rec v |
	reg := SessionTemps current at: #''GrailSessionModuleGlobals'' otherwise: nil.
	reg == nil ifFalse: [
		rec := reg at: self otherwise: nil.
		rec == nil ifFalse: [
			v := (rec at: 1) at: aSymbol otherwise: nil.
			v == nil ifFalse: [^ v].
			((rec at: 2) includes: aSymbol) ifTrue: [^ nil]]].
	v := super dynamicInstVarAt: aSymbol.
	v == nil ifFalse: [^ v].
	^ self ___spilledGlobalAt___: aSymbol'
		category: 'Grail-Session Globals' scope: nil environmentId: 0.
	self @env1:___compileSessionMethod: 'dynamicInstanceVariables
	"The module''s global names as this session sees them: the stored ones
	less those this session deleted, then the ones only this session set."
	| names rec |
	names := self ___storedGlobalNames___.
	rec := self ___sessionGlobals___.
	rec == nil ifTrue: [^ names].
	names := names reject: [:n | (rec at: 2) includes: n].
	(rec at: 1) keysDo: [:k | (names includes: k) ifFalse: [names := names copyWith: k]].
	^ names'
		category: 'Grail-Session Globals' scope: nil environmentId: 0.
	done add: self

]

{ #category : 'Grail-Spilled Globals' }
module class >> ___installSpilledGlobalReaders___ [
	"Make reads and listings of this module class's globals see the spill
	(module >> ___storeNewGlobal___:put:), by overriding the three readers ON
	THIS CLASS ONLY.  Reads stay the bare primitive in every module that never
	spills: a persistent override on ``module'' would make every global read in
	every module a Smalltalk send, and the RecursionError conversion runs in a
	reserve of about 343 frames (module class >> ___installSessionGlobalReaders___).

	Persistent, not session methods: the spill commits with the module, and so
	must the readers that find it.  Never over a class's own readers: the
	``__transient__'' ones (importlib class >> ___installTransientGlobals___:on:)
	and this session's (___installSessionGlobalReaders___) already look in the
	spill."

	| d |
	self == module ifTrue: [^ self].
	d := self persistentMethodDictForEnv: 0.
	{ #'dynamicInstVarAt:' -> 'dynamicInstVarAt: aSymbol
	"A module global, from the spill when the module''s own instVars lack it.
	Installed by module class >> ___installSpilledGlobalReaders___."
	| v |
	v := super dynamicInstVarAt: aSymbol.
	v == nil ifFalse: [^ v].
	^ self ___spilledGlobalAt___: aSymbol'.
	  #'dynamicInstanceVariables' -> 'dynamicInstanceVariables
	^ self ___storedGlobalNames___'.
	  #'dynamicInstVarPairs' -> 'dynamicInstVarPairs
	^ self ___storedGlobalPairs___' } do: [:each |
		"Without a change stamp: a stamp files the class in the user's committed
		session-method package, so a session-local script that spilled dirtied
		its session, and a commit made its class persistent (#1970)."
		(d ~~ nil and: [d includesKey: each key]) ifFalse: [
			importlib ___compileUnstamped___: each value on: self category: 'Grail-Spilled Globals']]

]

{ #category : 'Grail-Convenience Methods' }
module class >> ___instance___ [
	"env-0 entry point for the singleton accessor (callable from C/GciPerform)."
	^ self @env1:instance

]

{ #category : 'Grail-Module Defaults' }
module class >> ___isImmutableDefault: aValue [
	"May a default be recorded as its VALUE?  Yes for one Python cannot change:
	None, a bool, a number, a str, bytes, a class, or a tuple of those.  Any
	other object is made or looked up again by the def's own expression in each
	session, as it is when the class body runs: a list a call appends to must
	not become shared, committed state."

	(aValue == None or: [aValue == true or: [aValue == false]]) ifTrue: [^ true].
	((aValue isKindOf: Number) or: [aValue isKindOf: CharacterCollection]) ifTrue: [^ true].
	aValue class == bytes ifTrue: [^ true].
	aValue class == tuple ifTrue: [
		^ aValue allSatisfy: [:each | self ___isImmutableDefault: each]].
	^ (aValue isKindOf: Behavior) and: [aValue isMeta not]

]

{ #category : 'Grail-Module Defaults' }
module class >> ___moduleDefaultsTable___ [
	"Session-local map  module-instance -> (default-id-symbol -> cached value).
	Same rationale as ___functionAnnotationsTable___: held in SessionTemps so it
	is never committed (module instances are already session-local) and keyed by
	identity, so -- unlike a dynamic instVar on the module -- it contributes
	NOTHING to the module's globals() / vars() / dir() enumeration."

	| st tbl |
	st := SessionTemps current.
	tbl := st at: #GrailModuleFunctionDefaults otherwise: nil.
	tbl isNil ifTrue: [
		tbl := IdentityKeyValueDictionary new.
		st at: #GrailModuleFunctionDefaults put: tbl].
	^ tbl

]

{ #category : 'Grail-Shadowed Builtins' }
module class >> ___noteGlobalsHideBuiltins___: isSessionLocal [
	"From now on a global of my instance may hide a builtin that my code takes a
	name for: ___pyShadows___ answers true, on both sides, so that code tests it at
	each use of a builtin's name (AbstractNode >> ___shadowsFlagSource___, #3802).

	A method, because it is the cheapest thing to ask: a send that answers nil in
	every other module, about 4 ns against 50 for looking the name up.  It lasts as
	long as the global does.  A global of this session's own
	(module >> ___globalStoreIsSessionLocal___) gets a session method, and one that
	commits with the module a method that commits with it."

	{ self. self class } do: [:side |
		isSessionLocal
			ifTrue: [side @env1:___compileSessionMethod: '___pyShadows___
	^ true' category: 'Grail-Shadowed Builtins' scope: nil environmentId: 0]
			ifFalse: [importlib ___compileUnstamped___: '___pyShadows___
	^ true' on: side category: 'Grail-Shadowed Builtins']]

]

{ #category : 'Grail-Shadowed Builtins' }
module class >> ___ownBuiltinNames___ [
	"The builtins' names that my source binds as globals, such as ``open'' in
	gzip.py.  The compiler sees those, so no use of one goes to the builtin.  The
	build of a module compiles this (importlib class >>
	___compileOwnBuiltinNames___:on:).  nil for a module no Python source made."

	^ nil

]

{ #category : 'Grail-Shadowed Builtins' }
module class >> ___pyShadows___ [
	"Not nil when a global of my instance may hide a builtin
	(___noteGlobalsHideBuiltins___:)."

	^ nil

]

{ #category : 'Grail-Module Defaults' }
module class >> ___recordClassDefaultOf: aClass at: aSymbol value: aValue block: aBlock [
	"Keep, on aClass, what a session that never runs its class body needs to
	answer the default aSymbol names.

	The value itself lives in a session table (___classDefaultFor:at:compute:).
	A session that binds a deployed module does not run the class body, so it
	found nothing there, and each call evaluated the expression again from
	inside the method: a class-body name raised NameError, ``bucket=[]'' was a
	new list per call, and __defaults__ answered None (#3701).

	An immutable value is recorded as it is, so that a name the body binds
	again later, or deletes, does not change it.  For any other, the def's
	block is: the first use in a session evaluates it, in the class body's own
	scope, and every later use gets that one object.

	In the class's holder, under a ``___'' name the attribute machinery hides,
	beside ___grailDefiningModule___: it commits with the class and goes with
	it.  Written only when it changes, so a class body that runs again writes
	nothing (#1862)."

	| idx holder rec new |
	(aClass isKindOf: Behavior) ifFalse: [^ self].
	idx := aClass class allInstVarNames indexOf: #'___dynInstVars___'.
	idx == 0 ifTrue: [^ self].
	holder := aClass instVarAt: idx.
	holder == nil ifTrue: [^ self].
	new := (self ___isImmutableDefault: aValue) ifTrue: [aValue] ifFalse: [aBlock].
	rec := holder dynamicInstVarAt: #'___grailMethodDefaults___'.
	rec == nil ifTrue: [
		rec := IdentityKeyValueDictionary new.
		holder dynamicInstVarAt: #'___grailMethodDefaults___' put: rec].
	(importlib ___sameBodyRecord___: (rec at: aSymbol otherwise: nil) as: new)
		ifFalse: [rec at: aSymbol put: new]

]

{ #category : 'Grail-Module Defaults' }
module class >> ___restoreClassDefaultOf: aClass at: aSymbol [
	"The default aSymbol as aClass's record gives it, stored in this session's
	table for the next use, or nil when there is no record -- or when the
	expression can no longer be evaluated, which sends the caller to its own
	copy and so to CPython's NameError."

	| rec v inner |
	rec := self ___classDefaultRecordOf: aClass.
	rec == nil ifTrue: [^ nil].
	v := rec at: aSymbol otherwise: nil.
	v == nil ifTrue: [^ nil].
	(v isKindOf: ExecBlock) ifTrue: [
		v := [v value] on: Exception do: [:ex | ex return: nil].
		v == nil ifTrue: [^ nil]].
	inner := module ___moduleDefaultsTable___ at: aClass otherwise: nil.
	inner == nil ifTrue: [
		inner := IdentityKeyValueDictionary new.
		module ___moduleDefaultsTable___ at: aClass put: inner].
	inner at: aSymbol put: v.
	^ v

]

{ #category : 'Grail-Singleton' }
module class >> ___sessionInstances___ [
	"The per-SESSION module-singleton registry (module class -> module
	instance), stored in SessionTemps.  Module classes are committed
	(PythonModules), so the old ``instance'' classInstVar made every
	module singleton -- and with it every module-level Python global --
	part of the committed graph: multi-user commit conflicts, stale
	state across sessions, and (before the dbTransient weakref split)
	attempts to commit ephemerons held in module globals.  Module state
	is session state; a value that should genuinely be shared belongs
	in an RC* collection committed explicitly by the application.
	The old ``instance'' classInstVar has been removed entirely (the
	extent is rebuilt, so no migration is needed)."

	| reg |
	reg := SessionTemps current at: #GrailModuleInstances otherwise: nil.
	reg isNil ifTrue: [
		reg := IdentityKeyValueDictionary new.
		SessionTemps current at: #GrailModuleInstances put: reg].
	^ reg

]

{ #category : 'Grail-Singleton' }
module class >> ___standsForAModule___ [
	"Is this the class of one Python module, which an import may find by the
	class's name (importlib class >> lookupModule:)?  A class that serves many
	modules, or is only a base for others, answers false."

	^ self ~~ module

]

{ #category : 'Grail-Signatures' }
module class >> ___storeClassDefaultOwnedBy: aReceiver at: aSymbol put: aValue [
	"Replace the stored class-body default for aSymbol, found by the walk
	___classDefaultOwnedBy:at: reads it with.  False when no class in the
	chain stores it."

	| tbl cls |
	aReceiver isNil ifTrue: [^ false].
	tbl := module ___moduleDefaultsTable___.
	cls := (aReceiver isKindOf: Behavior)
		ifTrue: [aReceiver]
		ifFalse: [aReceiver class].
	[cls notNil] whileTrue: [
		(self ___classDefaultOf: cls at: aSymbol) isNil ifFalse: [
			(tbl at: cls) at: aSymbol put: aValue.
			^ true].
		cls := [cls superclass] on: Error do: [:e | e return: nil]].
	^ false

]

{ #category : 'Grail-Session Globals' }
module class >> ___withPersistentGlobalStores___: aBlock [
	"Evaluate aBlock with stores to module globals going to the modules
	themselves, wherever they would otherwise go to this session's overlay.
	For the import machinery's own stores, which are part of building a
	module: binding a submodule on its parent package
	(importlib class >> ___bind:onParent:as:) has to commit with the
	deployment, or a later session binding the package finds no
	``xml.etree''."

	| temps prior |
	temps := SessionTemps current.
	prior := temps at: #'GrailPersistentGlobalStores' otherwise: nil.
	temps at: #'GrailPersistentGlobalStores' put: true.
	^ aBlock ensure: [
		prior == nil
			ifTrue: [temps removeKey: #'GrailPersistentGlobalStores' ifAbsent: []]
			ifFalse: [temps at: #'GrailPersistentGlobalStores' put: prior]]

]

{ #category : 'Grail-Signatures' }
module class >> ___writeDefaults: aValue entry: anEntry kw: isKw into: aStoreBlock [
	"Write an assigned __defaults__ tuple (isKw false) or __kwdefaults__ dict
	(isKw true) into the default stores anEntry names, through aStoreBlock
	(``[:key :value | ... true]'', false when the key has no store).  Answers
	true when every value was written.

	ONLY THE DEF'S OWN SHAPE.  Every default is a store a call reads by key,
	and whether a parameter HAS a default is compiled into the call path.  So
	a tuple of the declared length and a dict with exactly the declared
	keyword-only names can be written; None, another length, or a dict that
	adds or drops a name cannot.  For those the caller rebinds the function's
	calls instead (Behavior >> ___grailRebind___:code:receiverOffset:value:kw:
	initial:, #1714); a nested def keeps the limit FunctionDefaultsTestCase
	documents.  Validated against that shape BEFORE anything is written, so a
	refused write changes nothing."

	| keys n |
	(aValue isNil or: [aValue == ExecBlock ___pyNone___]) ifTrue: [^ false].
	isKw ifFalse: [
		keys := anEntry at: 1.
		keys isEmpty ifTrue: [^ false].
		(aValue isKindOf: SequenceableCollection) ifFalse: [^ false].
		aValue size = keys size ifFalse: [^ false].
		1 to: keys size do: [:i |
			(aStoreBlock value: (keys at: i) value: (aValue at: i)) ifFalse: [^ false]].
		^ true].
	keys := anEntry at: 2.
	n := keys size // 2.
	n = 0 ifTrue: [^ false].
	(aValue @env1:__len__) = n ifFalse: [^ false].
	1 to: keys size by: 2 do: [:i |
		(aValue @env1:__contains__: (keys at: i) asString) ifFalse: [^ false]].
	1 to: keys size by: 2 do: [:i |
		(aStoreBlock value: (keys at: i + 1)
			value: (aValue @env1:__getitem__: (keys at: i) asString)) ifFalse: [^ false]].
	^ true

]

{ #category : 'Grail-Def Binding' }
module >> ___bindModuleDef___: aSymbol [
	"A top-level ``def'' statement has run: its name is bound from here on
	(#2166).  Removes the GrailUnboundDef the body's first act stored in the
	slot (___markDefsUnbound___:), so the slot is absent again and a bare call
	or read reaches the def's method, exactly as before the marker existed.

	In a module built FRESH (not committed) the statement rebinds the name
	whatever holds the slot, as CPython's does.  The marker was stored before
	the first statement, so anything else there was stored by the body since:
	an assignment or an import the def's own clear already covers
	(FunctionDefAst >> ___rebindsAnEarlierModuleBinding___), or a store no
	static scan can see -- a function's ``global'' store, ``globals()[...]'',
	setattr from another module -- which left the old value shadowing the
	def's method for good.

	A marker is also what a DELETE of the def leaves in a module built fresh
	(___unbindDeletedDef___:), so a def statement after ``del f'' binds the
	name again the same way.

	In a COMMITTED module re-running its body (___markDefsUnbound___: stores no
	marker there) only a marker is removed -- one its first, fresh run's
	``del'' committed, in a deployed module now rebuilt in place, whose
	re-run is a write anyway; an app's top file never gets one
	(___mayMarkDeletedDef___).  Nothing else is: its slots
	hold the last run's values, a function handle cached among them, and
	clearing the slot for every def of such a module was tried and reverted
	(docs/Issues.md, ``A top-level def cannot rebind a decorated name'').  So
	such a run writes nothing here."

	| current |
	current := self dynamicInstVarAt: aSymbol.
	current == nil ifTrue: [^ self].
	(current ___isGrailUnboundDef___ or: [self isCommitted not])
		ifTrue: [self dynamicInstVarAt: aSymbol put: _remoteNil]

]

{ #category : 'Grail-Session Globals' }
module >> ___bodyIsRunning___ [
	| stack name |
	stack := SessionTemps current at: #'GrailInitializingModules' otherwise: nil.
	(stack == nil or: [stack isEmpty]) ifTrue: [^ false].
	name := self at: #'__name__' otherwise: nil.
	name == nil ifTrue: [^ false].
	name := name asString.
	^ stack anySatisfy: [:each | each asString = name]

]

{ #category : 'Grail-Self-Send Overrides' }
module >> ___callDeletedFunction___: aSymbol args: posArgs kw: kwOrNil [
	"A send of a selector of my function aSymbol, which ``del m.f'' has removed
	(___divertDeletedCalls___:); sent by a dispatcher through
	___grailCallOverride___:name:args:kw:, two frames up.

	From PYTHON, ``m.f()'' is a read of the name and then a call, so do both:
	the read raises CPython's AttributeError, or asks the module's own
	__getattr__.  A bare ``f()'' in the module's own code is a read of the
	global: the builtin of that name, or NameError.

	From Grail's RUNTIME it is not a Python lookup.  open() sends ``fspath:'' to
	os where CPython's calls PyOS_FSPath, and goes on working after ``del
	os.fspath'': run the function.

	So does a send that finds the name bound again, by a route that did not go
	through the dispatcher's own record of the override."

	| level contents caller frameSelf |
	level := 1.
	contents := GsProcess _frameContentsAt: level.
	[contents ~~ nil and: [(contents at: 1) homeMethod selector ~~ #'___grailCallOverride___:name:args:kw:']]
		whileTrue: [
			level := level + 1.
			contents := GsProcess _frameContentsAt: level].
	contents == nil ifTrue: [^ (self @env1:___pyAttrLoad___: aSymbol) @env1:value: posArgs value: kwOrNil].
	"The super send in my own ___grailCallOverride___ is not made for a deleted
	name, so the next frame is the dispatcher's."
	contents := GsProcess _frameContentsAt: level + 1.
	caller := GsProcess _frameContentsAt: level + 2.
	((self @env1:___bindsGlobal___: aSymbol) not
		and: [caller ~~ nil and: [BaseException ___isGeneratedPythonMethod___: (caller at: 1)]])
		ifFalse: [
			| sel |
			sel := (contents at: 1) homeMethod selector asString.
			^ self perform: ('___grailOrig_' , sel) asSymbol env: 1
				withArguments: ((sel endsWith: ':kw:')
					ifTrue: [{ posArgs. kwOrNil }]
					ifFalse: [posArgs asArray])].
	frameSelf := (caller atOrNil: 8) ifNil: [caller atOrNil: 10].
	^ (frameSelf == self
		ifTrue: [self @env1:___moduleAttrLoad___: aSymbol]
		ifFalse: [self @env1:___pyAttrLoad___: aSymbol]) @env1:value: posArgs value: kwOrNil

]

{ #category : 'Grail-Shadowed Builtins' }
module >> ___calleeNamed___: aSymbol else: aBuiltinReceiver [
	"What a call of the builtin aSymbol is sent to: aBuiltinReceiver, unless a
	global has the name now."

	| value |
	value := self dynamicInstVarAt: aSymbol.
	value == nil ifTrue: [^ aBuiltinReceiver].
	^ PyShadowCallee on: value

]

{ #category : 'Grail-Signatures' }
module >> ___defaultsSnapshotOf___: aValue kw: isKw [
	"aValue, assigned to a function's __defaults__ (isKw false) or
	__kwdefaults__ (isKw true), as plain data a commit can carry -- None, a
	tuple itself, a dict as its flat name/value pairs -- or nil when it is not
	the attribute's type or not plain data (importlib
	___isReplayableClassAttrValue___:depth:)."

	| pairs |
	aValue == ExecBlock ___pyNone___ ifTrue: [^ aValue].
	isKw ifFalse: [
		^ ((aValue isKindOf: tuple)
			and: [importlib ___isReplayableClassAttrValue___: aValue depth: 0])
				ifTrue: [aValue]
				ifFalse: [nil]].
	(aValue isKindOf: (Python at: #PyDict)) ifFalse: [^ nil].
	pairs := OrderedCollection new.
	aValue keysAndValuesDo: [:name :value |
		((name isKindOf: CharacterCollection)
			and: [importlib ___isReplayableClassAttrValue___: value depth: 0])
				ifFalse: [^ nil].
		pairs add: name asString; add: value].
	^ pairs asArray

]

{ #category : 'Grail-Spilled Globals' }
module >> ___deleteLeavesMethod___: aSymbol [
	"Would a delete of aSymbol from my namespace leave a METHOD that answers it
	again: one of my own top-level defs, or what a native module implements in
	Smalltalk?  Not builtins, which keeps its own forwarders (builtins >>
	___syncBuiltinOverride___:)."

	(self ___isOwnTopLevelDef___: aSymbol) ifTrue: [^ true].
	^ (self isKindOf: NativeModule)
		and: [(self @env1:___isBuiltinsModule___) not
		and: [self @env1:___hasMethodBackedGlobal___: aSymbol]]

]

{ #category : 'Grail-Self-Send Overrides' }
module >> ___divertCallsOfDef___: aSymbol [
	"Put the self-send dispatchers over my top-level def aSymbol, so that a send
	of its selector, which is what ``mod.f(x)'' compiles to, calls what the name
	is bound to.  Once a class and name; a failure leaves the def as it was."

	(self class ___grailSelfSendNameConsidered___: aSymbol) ifTrue: [^ self].
	[(self ___grailTypeAnswersFor___: aSymbol) ifFalse: [
		self class ___grailInstallSelfSendDispatchers___: aSymbol]]
			on: AbstractException do: [:ex |
				(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
				ex return: nil]

]

{ #category : 'Grail-Self-Send Overrides' }
module >> ___divertDeletedCalls___: aSymbol [
	"``del m.f'' has just removed the function aSymbol.  Its METHOD is still
	there, and ``m.f()'' compiles to a send of it, which went on running it
	though a read of the name already raised (#3567).

	The answer an assignment has: f's selectors get the self-send dispatchers
	``m.f = g'' installs (Object >> ___grailNoteInstanceOverride___:value:), and
	what they find is a GrailUnboundDef, which ___grailCallOverride___ takes for
	the absence it is.  A native module's dispatcher reads the override from its
	fast-path holder (object class >> ___grailFastOverrideHolderFor___:), so the
	marker goes there; any other's asks ___grailSelfSendOverrideFor___:.  A
	function taken before the delete is pinned to the original and still runs.

	Not builtins, which keeps its own forwarders (builtins >>
	___syncBuiltinOverride___:)."

	| holder |
	(self @env1:___isBuiltinsModule___) ifTrue: [^ self].
	[self class ___grailInstallSelfSendDispatchers___: aSymbol]
		on: AbstractException do: [:ex |
			(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
			ex return: nil].
	holder := self class ___grailFastOverrideHolderFor___: aSymbol.
	holder == nil ifFalse: [
		holder at: #'___grailFastOverride___' put: (GrailUnboundDef named: aSymbol)]

]

{ #category : 'Grail-Self-Send Overrides' }
module >> ___divertReboundDefs___: someNames [
	"Sent as the module body begins, with the top-level defs whose names the
	module's own code goes on to bind again or delete (ModuleAst >>
	___reboundDefNames___): ``f = deco(f)'', or ``global f; f = g'' in a
	function.  Such a store writes f's slot, which an attribute read and a bare
	call in this module ask first, but ``mod.f(x)'' in another module is a send
	of f's selector and ran the def (#4044).

	Before any of those statements has run, and not at each store: there are as
	many kinds of store as there are statements that bind a name.  Until one has,
	the dispatchers find an empty slot and run the def."

	someNames do: [:each | self ___divertCallsOfDef___: each]

]

{ #category : 'Grail-Namespace' }
module >> ___execNamespace___ [
	"The PyExecNamespace of a module made by hand that exec() ran in, or nil
	(PyExecModule)."

	^ super dynamicInstVarAt: #'___grailNamespace___'

]

{ #category : 'Grail-Namespace' }
module >> ___execNamespaceFollowsClass___ [
	"This module's class has changed.  A module that is a view of an exec()'s scope
	(PyExecModule) and is made a types.ModuleType again stays one.  Any other class
	has no readers for it, so the module takes over what the scope holds and stands
	alone."

	| ns |
	ns := self ___execNamespace___.
	(ns == nil or: [self class == PyExecModule]) ifTrue: [^ self].
	(self class == module or: [self class == PyManyNamesModule])
		ifTrue: [^ PyExecModule ___adopt___: self].
	ns sync.
	super dynamicInstVarAt: #'___grailNamespace___' put: _remoteNil

]

{ #category : 'Grail-Phase A Dynamic InstVars' }
module >> ___finalIsBound___: aSymbol [
	"Does a module-level ``name: Final = ...'' find its name already bound in
	PERSISTENT globals, so that it keeps that value and skips its initializer
	(AnnAssignAst >> printSmalltalkOn:, docs/App_Namespaces_Design.md §5.4)?
	Only when this module instance is committed -- an app's top file, a
	deployed module rebuilt in place -- since only then do the globals outlive
	the run.  A session-local __main__ starts empty every run, as CPython's
	does, and evaluates every Final as written."

	^ self isCommitted and: [(self dynamicInstVarAt: aSymbol) notNil]

]

{ #category : 'Grail-Signatures' }
module >> ___forgetDefaultsAssignmentsTo___: aName [
	"A def statement starts aName's defaults afresh, so an assignment the body
	made to an EARLIER function of that name is not replayed onto this one
	(___replayDefaultsAssignments___).  Only while the body runs, as every
	write to the record."

	self ___bodyIsRunning___ ifFalse: [^ self].
	#(#assignedDefaults #assignedKwdefaults) do: [:aKind |
		(self ___recordedFunctionMetaOfKind___: aKind) removeKey: aName asString ifAbsent: []]

]

{ #category : 'Grail-Annotations' }
module >> ___functionAnnotateFor___: aName [
	"The stored ``__annotate__'' block for a module-level function, or nil
	when the function carried no annotations."

	| tbl inner |
	tbl := module ___functionAnnotationsTable___.
	inner := tbl at: self otherwise: nil.
	inner isNil ifTrue: [^ self ___recordedFunctionMeta___: #annotations name: aName].
	^ (inner at: aName asString otherwise: nil)
		ifNil: [self ___recordedFunctionMeta___: #annotations name: aName]

]

{ #category : 'Grail-Annotations' }
module >> ___functionAnnotationsFor___: aName [
	"The __annotations__ dict for a module-level function -- its
	``__annotate__'' called with Format.VALUE -- or an empty dict when the
	function carried no annotations."

	| annotate |
	annotate := self ___functionAnnotateFor___: aName.
	annotate isNil ifTrue: [^ KeyValueDictionary new].
	^ annotate value: { 1 } value: nil

]

{ #category : 'Grail-Signatures' }
module >> ___functionDefaultKeysFor___: aName [
	"The memo keys a module-level function's defaults are held under (see
	___setFunctionDefaults___:keys:block:), or nil: this session's table, then
	the committed record, as ___functionSignatureFor___: reads.  A session that
	BINDS the deployed module never ran the def statements that fill the
	table (#1717)."

	| inner |
	inner := module ___functionDefaultKeysTable___ at: self otherwise: nil.
	^ (inner ifNotNil: [:keys | keys at: aName asString otherwise: nil])
		ifNil: [self ___recordedFunctionMeta___: #defaultKeys name: aName]

]

{ #category : 'Grail-Signatures' }
module >> ___functionDefaultsBlockFor___: aName [
	"The block answering a module-level function's defaults (see
	___setFunctionDefaults___:block:), or nil: this session's table, then the
	committed record, as ___functionDefaultKeysFor___: (#1717)."

	| inner |
	inner := module ___functionDefaultsTable___ at: self otherwise: nil.
	^ (inner ifNotNil: [:blocks | blocks at: aName asString otherwise: nil])
		ifNil: [self ___recordedFunctionMeta___: #defaults name: aName]

]

{ #category : 'Grail-Signatures' }
module >> ___functionDefaultsFor___: aName [
	"``{ posValues . kwPairs }'' for a module-level function, or nil."

	^ (self ___functionDefaultsBlockFor___: aName) ifNotNil: [:block | block value]

]

{ #category : 'Grail-Signatures' }
module >> ___functionSignatureFor___: aName [
	"The stored parameter spec for a module-level function, or nil."

	| tbl inner |
	tbl := module ___functionSignatureTable___.
	inner := tbl at: self otherwise: nil.
	inner isNil ifTrue: [^ self ___recordedFunctionMeta___: #signatures name: aName].
	^ (inner at: aName asString otherwise: nil)
		ifNil: [self ___recordedFunctionMeta___: #signatures name: aName]

]

{ #category : 'Grail-Shadowed Builtins' }
module >> ___globalNamed___: aSymbol [
	"The global that hides the builtin aSymbol, or nil."

	^ self dynamicInstVarAt: aSymbol

]

{ #category : 'Grail-Session Globals' }
module >> ___globalsAreSessionLocal___ [
	"Do this module's globals become session state once its body has run?
	True for Grail's own sources -- everything under grailDir/src/python/:
	the stdlib, gemdb, durable and the vendored frameworks -- so that a
	program patching ``durable._registry'' or calling ``csv.field_size_limit''
	changes them for itself, as in CPython, and not for every later session
	of the user.  A user's own modules keep persistent globals.

	Asked afresh on each store, never remembered per module: a session
	registry keyed by the module would hold every module the session ever
	stored into, and a fresh import (test.support's import_fresh_module) must
	be collectable once dropped.  Only the src/python/ prefix is remembered."

	| file gd memo |
	"The module's own __file__, never this session's: a program cannot move a
	module into or out of the stdlib by assigning one."
	file := super dynamicInstVarAt: #'__file__'.
	(file isKindOf: CharacterCollection) ifFalse: [^ false].
	gd := importlib grailDir.
	gd == nil ifTrue: [^ false].
	"{grailDir. its src/python/ prefix}, rebuilt if grailDir changes."
	memo := SessionTemps current at: #'GrailSharedSourcePrefix' otherwise: nil.
	(memo == nil or: [(memo at: 1) ~~ gd]) ifTrue: [
		memo := Array with: gd with: gd asString , '/src/python/'.
		SessionTemps current at: #'GrailSharedSourcePrefix' put: memo].
	^ file asString beginsWith: (memo at: 2)

]

{ #category : 'Grail-Session Globals' }
module >> ___globalStoreIsSessionLocal___ [
	"Does a store to one of this module's globals belong to this session
	only?  docs/Persistent_Modules_and_Classes.md §4: what a module's body
	produces is the module and commits with it; everything later is the
	session's own.  So a store is session-local when the module's body is not
	running and its globals are session state once it has
	(___globalsAreSessionLocal___).  A function the body calls is part of the
	body; the same function called afterwards is not.  The body test comes
	first because it is cheaper and settles every store a module body makes."

	self ___bodyIsRunning___ ifTrue: [^ false].
	(SessionTemps current at: #'GrailPersistentGlobalStores' otherwise: nil) == true
		ifTrue: [^ false].
	self ___globalsAreSessionLocal___ ifFalse: [^ false].
	"A class with its own persistent readers (D12's __transient__ overrides)
	cannot take the session readers, so its stores stay where they were.  Its
	store override is the mark: the spill's readers
	(___installSpilledGlobalReaders___) override no store."
	^ ((self class persistentMethodDictForEnv: 0) ifNil: [true] ifNotNil: [:d |
		(d includesKey: #'dynamicInstVarAt:put:') not])

]

{ #category : 'Grail-Self-Send Overrides' }
module >> ___grailCallOverride___: anOverride name: aSymbol args: posArgs kw: kwOrNil [
	"A deleted function's calls: ___callDeletedFunction___:args:kw:."

	(anOverride at: 2) ___isGrailUnboundDef___ ifTrue: [
		^ self ___callDeletedFunction___: aSymbol args: posArgs kw: kwOrNil].
	^ super ___grailCallOverride___: anOverride name: aSymbol args: posArgs kw: kwOrNil

]

{ #category : 'Grail-Self-Send Overrides' }
module >> ___grailSelfSendOverrideFor___: aSymbol [
	"...and a name ``del m.f'' removed is overridden by its absence
	(___divertDeletedCalls___:)."

	| found |
	found := super ___grailSelfSendOverrideFor___: aSymbol.
	(found == nil and: [self @env1:___isDeletedGlobal___: aSymbol asSymbol])
		ifTrue: [^ { false. GrailUnboundDef named: aSymbol asSymbol }].
	^ found

]

{ #category : 'Grail-Self-Send Overrides' }
module >> ___grailTypeOverrideFor___: aSymbol [
	"None for a module built from a file: no Python code can store on its class,
	as type(m) is ``module'', and a def of its own comes before anything ``module''
	holds.  Looking took 7 us of a call of any function that has dispatchers, and
	os.path's do (#4044).

	A Python subclass of ModuleType is asked as any other class is."

	(self class categoryOfSelector: #initialize environmentId: 1) == #'Grail-Module Body'
		ifTrue: [^ nil].
	^ super ___grailTypeOverrideFor___: aSymbol

]

{ #category : 'Grail-Spilled Globals' }
module >> ___isBareModule___ [
	"Is this a module made by hand, which has no class of its own?"

	^ self class == module

]

{ #category : 'Grail-Annotations' }
module >> ___isInitializing___ [
	"Is this module still being imported, its body running -- CPython's
	_PyModuleSpec_IsInitializing, the truth of ``__spec__._initializing''?  An
	import cycle reads a module that way, mid-body.  Only an import's first load
	sets it (importlib class >> ___setInitializing___:to:): a reload, a
	__main__ and a module with no spec are not initializing.  Any object can be
	a __spec__, so a failed read of it answers false."

	| spec |
	spec := self ___specOrNil___.
	(spec isNil or: [spec == ExecBlock ___pyNone___]) ifTrue: [^ false].
	"A spec no import has touched has no such attribute, and a miss costs more
	than this probe."
	(spec class == ModuleSpec and: [(spec dynamicInstVarAt: #'_initializing') isNil])
		ifTrue: [^ false].
	^ [(spec @env1:___pyAttrLoad___: #'_initializing') @env1:___isTruthy___]
		on: AbstractException do: [:ex |
			((ex isKindOf: AlmostOutOfStackError) or: [ex isKindOf: Notification])
				ifTrue: [ex pass].
			ex return: false]

]

{ #category : 'Grail-Def Binding' }
module >> ___isOwnTopLevelDef___: aSymbol [
	"Is aSymbol one of this module's own top-level Python defs -- a method its
	generated class compiled from the body, which answers the name whenever
	the slot is empty -- rather than a slot binding, a method every module
	inherits, or an attribute a Smalltalk-written module (sys) defines?  A def
	with parameters has a varargs entry point ``_name:kw:'' beside its
	fixed-arity one; a def with none has only ``name''.  Both are filed in
	Grail-Methods.  Asked by a delete (___unbindDeletedDef___:), never by a
	read or a call.

	The varargs selector is looked up, not interned: ``asSymbol'' would add a
	symbol to the shared symbol table for every data global a program
	deletes, and costs about 0.5 us a time where the lookup costs 0.14."

	| cls sel |
	cls := self class.
	cls == module ifTrue: [^ false].
	sel := Symbol _existingWithAll: '_' , aSymbol , ':kw:'.
	(sel notNil and: [cls includesSelector: sel environmentId: 1]) ifFalse: [
		(cls includesSelector: aSymbol environmentId: 1) ifFalse: [^ false].
		sel := aSymbol].
	^ (cls categoryOfSelector: sel environmentId: 1) == #'Grail-Methods'

]

{ #category : 'Grail-Phase A Dynamic InstVars' }
module >> ___isSameImmutable___: a as: b [
	"Are a and b equal values of an IMMUTABLE Python type -- str, an int, or
	a tuple of such -- so that keeping a in place of b is invisible to Python?
	``pair = (1, 2)'' builds a new tuple on every run where CPython folds it
	into one code constant; a re-run keeping the committed one is what CPython
	would show.  Only the exact same class, so 1 and 1.0 (equal, not the same
	value) are never confused, and only types Python cannot mutate: a list or a
	dict is a different object however equal."

	a == nil ifTrue: [^ false].
	a class == b class ifFalse: [^ false].
	"By CODEPOINT, as Python compares strings -- never the kernel's ``='',
	which under Unicode comparison mode is an ICU collation: 'e' followed by a
	combining acute equals the precomposed letter, and an Arabic-Indic digit
	equals its ASCII twin.  Skipping on that made ``x = '1\u0662'; x =
	'\u06612''' leave x holding the FIRST string, and every module-level
	``for s in [...]'' over such strings yield its first element again."
	(a isKindOf: CharacterCollection) ifTrue: [
		^ a size = b size and: [(a @env1:___codePointCompare___: b) = 0]].
	"Integers only: 0.0 = -0.0 holds, and Python tells them apart.  A float
	small enough to be a SmallDouble is immediate, so identity covers it."
	(a isKindOf: Integer) ifTrue: [^ a = b].
	a class == tuple ifTrue: [
		a size = b size ifFalse: [^ false].
		1 to: a size do: [:i | | x y |
			x := a at: i.
			y := b at: i.
			(x == y or: [self ___isSameImmutable___: x as: y]) ifFalse: [^ false]].
		^ true].
	^ false

]

{ #category : 'Grail-Annotations' }
module >> ___keepsAnnotationRecord___ [
	"Does a re-run of the same body over this module keep the record of which
	annotations ran?  Only over committed globals, where starting it afresh is
	a write on every run even when the run executes the same annotations; the
	body adds only an annotation the record lacks, so such a re-run writes
	nothing (AbstractNode >> ___emitRecordingExecutionOf___:on:).  The record
	then also holds one that ran in an earlier run but not in this one, which
	is how every global of an earlier run stays bound there too."

	^ self isCommitted
		and: [(self dynamicInstVarAt: #'__conditional_annotations__') notNil]

]

{ #category : 'Grail-Def Binding' }
module >> ___markDefsUnbound___: someNames [
	"The module body's first act (ModuleBodySeam >> installDispatcher, ModuleAst
	>> ___emitUnboundDefMarksOn___:): every TOP-LEVEL def name in someNames is
	not bound until its def statement runs (#2166), so its slot gets a
	GrailUnboundDef, which a call resolves as a builtin or a NameError and
	every reader treats as absent.  Each def statement removes its own
	(___bindModuleDef___:).

	Only a slot that is EMPTY: a value already there is a binding, and stays.

	Not over a COMMITTED module.  One re-running its body -- an app's
	``__main__'' (docs/App_Namespaces_Design.md §5.2), a deployed module
	rebuilt in place -- runs over the globals its last run left, where every
	name that run bound is bound from the first line, the defs' as much as
	the rest; and storing a marker there would write the committed module on a
	run that otherwise changes nothing.

	Not when the markers could push the module past the 255 dynamic instVars
	GemStone allows an object, either: that would spill globals into a holder
	(___storeNewGlobal___:put:) that the module would never otherwise need,
	and a spilled module reads every global through a Smalltalk send.  Such a
	module keeps the early binding; the census counts it (#'mh:unboundDefsSkipped')."

	| room |
	self isCommitted ifTrue: [^ self].
	room := 240 - super dynamicInstanceVariables size.
	someNames size > room ifTrue: [
		(SessionTemps current at: #'GrailUnboundDefsSkipped'
			ifAbsentPut: [OrderedCollection new])
				add: (self at: #'__name__' otherwise: nil).
		^ self].
	someNames do: [:each |
		(self dynamicInstVarAt: each) == nil
			ifTrue: [self dynamicInstVarAt: each put: (GrailUnboundDef named: each)]].
	^ self

]

{ #category : 'Grail-Def Binding' }
module >> ___mayMarkDeletedDef___ [
	"May deleting one of this module's top-level defs store a GrailUnboundDef in
	its slot (___unbindDeletedDef___:)?  Only where that store writes nothing
	committed, now or on a later run of the body.

	* Not over a COMMITTED module: a deployed one, a user's module once
	  committed, an app's top file on a re-run.  Every session shares it, and
	  a runtime ``del'' -- ``global f; del f'' in a function, ``del m.f'' --
	  must not change it for all of them.  The session-local tombstone serves
	  there.
	* Not in an app's ``__main__'' (docs/App_Namespaces_Design.md §5.2), even
	  on its first run, while it is still uncommitted.  Its instance is the
	  app's persistent globals and will be committed, and every later run
	  re-runs the body over it: the def statement removing the committed
	  marker (___bindModuleDef___:) would then be a write, and an unchanged
	  re-run must write nothing (#1862; runAppMainTest.gs's funcs.py deletes
	  a def).  An app's top file therefore keeps the committed modules'
	  behaviour.

	A module built FRESH may: a script's session-local ``__main__'', any
	import, and the body a deploy runs, whose marker then commits with the
	module, as the deleted-def record already does (importlib
	___recordBodyDeletedDef___:of:)."

	self isCommitted ifTrue: [^ false].
	(self at: #'__name__' otherwise: '') asString = '__main__' ifFalse: [^ true].
	^ importlib ___isSessionLocalModule___: '__main__'

]

{ #category : 'Grail-Annotations' }
module >> ___missingAttrMessage___: aName moduleName: modName [
	"CPython's message for a read of aName this module, named modName, does not
	have (_Py_module_getattro_impl).  A module in the running program's own
	directory may be there under another module's name: one with a standard
	library module's name is said to be, and any other while its import is
	running (#3582).  Else while its import is running it is partially
	initialized, and the message names its file when the spec gives one
	(#3506).  Else a submodule whose body is still running is not on its package
	yet, and the message says that (#3507)."

	| nm attr origin hint miss |
	nm := modName asString.
	attr := aName asString.
	miss := 'module ''' , nm , ''' has no attribute ''' , attr , ''''.
	origin := self ___specFileOrigin___.
	hint := importlib ___shadowingHintFor___: nm origin: origin
		initializing: [self ___isInitializing___].
	hint isNil ifFalse: [^ miss , hint].
	self ___isInitializing___ ifTrue: [
		^ 'partially initialized module ''' , nm , ''''
			, (origin isNil ifTrue: [''] ifFalse: [' from ''' , origin , ''''])
			, ' has no attribute ''' , attr , ''' (most likely due to a circular import)'].
	^ (importlib ___isLoadingSubmodule___: nm , '.' , attr)
		ifTrue: ['cannot access submodule ''' , attr , ''' of module ''' , nm
			, ''' (most likely due to a circular import)']
		ifFalse: [miss]

]

{ #category : 'Grail-Module Defaults' }
module >> ___moduleDefaultAt: aSymbol compute: aBlock [
	"Evaluate a module-level function's default argument ONCE and cache it in a
	session-local side table (keyed by this module instance + aSymbol), so a
	MUTABLE default (``def f(x=[])``) is SHARED across calls -- CPython evaluates
	defaults at def-time, but a Grail module function compiles to a method whose
	body would otherwise re-run the default expression on every call (test_iter's
	``def spam(state=[0])`` counter idiom).  The def statement fills it
	(___setFunctionDefaults___:keys:block:, #1451).  In a session that binds
	the module no def statement ran: there the recorded value answers, and
	aBlock computes one where none could be recorded.
	aSymbol is a compile-time-unique
	``___default_<fn>__<param>___'' name, so distinct functions/params never
	collide.  Stored OFF the module (see ___moduleDefaultsTable___) so it never
	leaks into globals()/vars()/dir().  Filed at env-0 (like the other
	dynamic-instVar helpers) and reached from the generated env-1 method body via
	``@env0:___moduleDefaultAt:compute:''."

	| tbl inner v |
	tbl := module ___moduleDefaultsTable___.
	inner := tbl at: self otherwise: nil.
	inner isNil ifTrue: [
		inner := IdentityKeyValueDictionary new.
		tbl at: self put: inner].
	v := inner at: aSymbol otherwise: nil.
	v == nil ifFalse: [^ v].
	"A key with NO entry is one no def statement has run for in this session;
	a def statement evaluating its defaults leaves nil there, and must not
	read what an earlier def recorded."
	(inner includesKey: aSymbol) ifFalse: [
		v := self ___recordedFunctionMeta___: #defaultValues name: aSymbol].
	v == nil ifTrue: [v := aBlock value].
	inner at: aSymbol put: v.
	^ v

]

{ #category : 'Grail-Module Defaults' }
module >> ___moduleDefaultAt: aSymbol of: aName compute: aBlock [
	"What a call to the module-level function aName binds for an omitted
	parameter: the value memoised under aSymbol (___moduleDefaultAt:compute:).

	A session that BINDS the module has not run the def statement, so its
	first call finds nothing.  It runs the def statement's recorded block
	then, which computes every default of aName at MODULE scope and memoises
	it.  aBlock, the same expression written inside the function's method, is
	the last resort: there a default naming a builtin class the def also binds
	(``def f(x, str=str)'') reads the method's own empty temp and answered nil.
	json.encoder's _make_iterencode takes ``str=str'', so in a text-compiled
	deployment its first call raised ``isinstance() arg 2 must be a type''.

	When the block raises -- one default may name a global since deleted -- the
	other parameters still have their own expression."

	| inner block |
	inner := module ___moduleDefaultsTable___ at: self otherwise: nil.
	inner ifNotNil: [
		(inner at: aSymbol otherwise: nil) ifNotNil: [:v | ^ v]].
	block := self ___functionDefaultsBlockFor___: aName.
	block ifNotNil: [
		[block value] on: Exception do: [:ex | ex return: nil]].
	^ self ___moduleDefaultAt: aSymbol compute: aBlock

]

{ #category : 'Grail-Shadowed Builtins' }
module >> ___noteNewGlobal___: aSymbol session: isSessionLocal [
	"A global that was not there is being stored.  If it has a builtin's name, and
	my source does not bind it, my code has to look for it from now on."

	| own |
	((builtins ___builtinNamespaceNames___) includes: aSymbol) ifFalse: [^ self].
	self ___pyShadows___ == nil ifFalse: [^ self].
	own := self class ___ownBuiltinNames___.
	(own == nil or: [own includesIdentical: aSymbol]) ifTrue: [^ self].
	self class ___noteGlobalsHideBuiltins___: isSessionLocal

]

{ #category : 'Grail-Session Globals' }
module >> ___noteRebuildBound___: aSymbol [
	"A store into this module while a rebuild in place is noting its body's
	stores (importlib class >> ___trackRebuildStoresOf___:): the name is one
	this build bound, which the rebuild must not drop as a leftover of the
	previous build (#2779).  A store made by a function the body calls counts,
	as it does everywhere else (___bodyIsRunning___)."

	| d set |
	d := SessionTemps current at: #'GrailRebuildBound' otherwise: nil.
	d == nil ifTrue: [^ self].
	set := d at: self otherwise: nil.
	set == nil ifFalse: [set add: aSymbol].
	^ self

]

{ #category : 'Grail-Namespace' }
module >> ___ownGlobalAt___: aName [
	"For PyExecNamespace: the global this module itself holds, or nil."

	| v |
	v := super dynamicInstVarAt: aName asSymbol.
	v == nil ifFalse: [^ v].
	^ self ___spilledGlobalAt___: aName asSymbol

]

{ #category : 'Grail-Namespace' }
module >> ___ownGlobalAt___: aName put: aValue [
	"For PyExecNamespace: hold the global in this module itself."

	| current |
	current := super dynamicInstVarAt: aName asSymbol.
	^ current == nil
		ifTrue: [self ___storeNewGlobal___: aName asSymbol put: aValue]
		ifFalse: [super dynamicInstVarAt: aName asSymbol put: aValue]

]

{ #category : 'Grail-Namespace' }
module >> ___ownGlobalRemove___: aName [
	"For PyExecNamespace: forget the global this module itself holds."

	self ___spilledGlobalRemove___: aName asSymbol.
	super dynamicInstVarAt: aName asSymbol put: _remoteNil

]

{ #category : 'Grail-Shadowed Builtins' }
module >> ___pyShadows___ [
	"Not nil when one of my globals may hide a builtin
	(module class >> ___noteGlobalsHideBuiltins___:)."

	^ nil

]

{ #category : 'Grail-Signatures' }
module >> ___recordDefaultsAssignment___: aName value: aValue kw: isKw [
	"Record, COMMITTED, a ``__defaults__'' (isKw false) or ``__kwdefaults__''
	(isKw true) assignment this module's body made to its function aName.  A
	session that BINDS the module does not run the body, so the assignment
	never happened there: a same-shape one left the call binding the def-time
	value, and a shape-changing one left it without the session entry point
	#1714 installs (#1717).  ___replayDefaultsAssignments___ redoes it.

	Plain data only (___defaultsSnapshotOf___:kw:), as importlib's record of a
	body's class-attribute stores, since the record commits with the
	deployment.  Anything else stays as before: in effect for the session
	that ran the body, gone on bind."

	| snapshot |
	snapshot := self ___defaultsSnapshotOf___: aValue kw: isKw.
	snapshot isNil ifTrue: [^ self].
	self
		___recordFunctionMeta___: (isKw ifTrue: [#assignedKwdefaults] ifFalse: [#assignedDefaults])
		name: aName
		value: snapshot

]

{ #category : 'Grail-Signatures' }
module >> ___recordDefaultValue: aValue at: aSymbol [
	"Record a module-level def's default (___recordFunctionMeta___:name:value:)
	under its memo key when it is a value that cannot change; any other default
	is made again from the def's block in each session that binds the module,
	and takes away what an earlier def of the same name recorded."

	(module ___isImmutableDefault: aValue) ifTrue: [
		^ self ___recordFunctionMeta___: #defaultValues name: aSymbol value: aValue].
	self ___bodyIsRunning___ ifTrue: [
		(self ___recordedFunctionMetaOfKind___: #defaultValues)
			removeKey: aSymbol asString ifAbsent: []]

]

{ #category : 'Grail-Signatures' }
module >> ___recordedFunctionMeta___: aKind name: aName [
	"The committed record of ___recordFunctionMeta___:name:value:, or nil."

	^ (self ___recordedFunctionMetaOfKind___: aKind) at: aName asString otherwise: nil

]

{ #category : 'Grail-Signatures' }
module >> ___recordedFunctionMetaOfKind___: aKind [
	"The record of ___recordFunctionMeta___:name:value: for aKind, as function
	name -> value: the dictionary itself, or an empty one when there is none.
	Committed, or while this module's body runs the one that run is building
	(importlib >> ___bodyRecord___:of:)."

	| nm rec |
	nm := self at: #'__name__' otherwise: nil.
	nm isNil ifTrue: [^ KeyValueDictionary new].
	rec := importlib ___bodyRecord___: #'GrailCanonicalFunctionMeta' of: nm asString.
	rec isNil ifTrue: [^ KeyValueDictionary new].
	^ (rec at: aKind otherwise: nil) ifNil: [KeyValueDictionary new]

]

{ #category : 'Grail-Signatures' }
module >> ___recordFunctionMeta___: aKind name: aName value: aValue [
	"Record, COMMITTED, what this module's body declared for its top-level
	function aName: its signature spec (aKind #signatures), its
	``__annotate__'' block (#annotations), or its defaults block, the memo
	keys behind it and the values that cannot change (#defaults, #defaultKeys,
	#defaultValues, the last by memo key).

	The session tables above hold them for the session that ran the body.  A
	session that BINDS the deployed module does not run it, so it had neither:
	``inspect.signature(m.f)'' answered ``()'' and ``m.f.__annotations__'' {}
	(test_traceback's test_signatures failed locally once run_tests.sh had
	deployed traceback).  This is docs/Persistent_Modules_and_Classes.md §4.3's
	rule: what the build writes and is not on the class needs a committed
	record.  Same shape as importlib >> ___recordBodyClassAttr___:name:value:
	-- an RcKeyValueDictionary keyed by the module's name, in the module's
	namespace, superseded when the body runs again
	(importlib >> ___beginBodyRecordsOf___:): the run records into a fresh
	set, committed when the body is done only if it differs, so an unchanged
	re-run writes nothing (#1862).

	Only from the module's own body, and never for a session-local module
	(``__main__''), which nothing binds.  A spec is strings and integers --
	defaults are kept as source text -- memo keys are symbols, and an annotate
	or defaults block is code over the module, so all commit with the
	deployment."

	| nm rec kind |
	self ___bodyIsRunning___ ifFalse: [^ self].
	nm := self at: #'__name__' otherwise: nil.
	nm isNil ifTrue: [^ self].
	nm := nm asString.
	(importlib ___isSessionLocalModule___: nm) ifTrue: [^ self].
	rec := importlib ___bodyRecord___: #'GrailCanonicalFunctionMeta' of: nm.
	rec isNil ifTrue: [
		rec := KeyValueDictionary new.
		importlib ___bodyRecord___: #'GrailCanonicalFunctionMeta' of: nm put: rec].
	kind := rec at: aKind otherwise: nil.
	kind isNil ifTrue: [
		kind := KeyValueDictionary new.
		rec at: aKind put: kind].
	kind at: aName asString put: aValue

]

{ #category : 'Grail-Signatures' }
module >> ___replayDefaultsAssignment___: aName snapshot: aSnapshot kw: isKw [
	"Redo one recorded assignment through the write a Python assignment takes
	(BoundMethod >> ___writeDefaultsThrough___:value:): a same-shape value
	reaches the memo a call binds from, any other shape rebinds the
	function's calls in this session."

	| value |
	value := (isKw and: [aSnapshot isKindOf: Array])
		ifTrue: [ExecBlock ___pyKwDefaultsDict___: aSnapshot]
		ifFalse: [aSnapshot].
	(self @env1:___functionHandleFor___: aName asSymbol)
		@env1:___writeDefaultsThrough___: (isKw ifTrue: ['__kwdefaults__'] ifFalse: ['__defaults__'])
		value: value

]

{ #category : 'Grail-Signatures' }
module >> ___replayDefaultsAssignments___ [
	"Redo, in a session that BOUND this module, the __defaults__ and
	__kwdefaults__ assignments its body made
	(___recordDefaultsAssignment___:value:kw:, #1717)."

	#( #( #assignedDefaults false ) #( #assignedKwdefaults true ) ) do: [:kindAndKw |
		(self ___recordedFunctionMetaOfKind___: (kindAndKw at: 1)) keysAndValuesDo: [:aName :snapshot |
			self ___replayDefaultsAssignment___: aName snapshot: snapshot kw: (kindAndKw at: 2)]]

]

{ #category : 'Grail-Session Globals' }
module >> ___sessionGlobalAt___: aSymbol put: aValue [
	"Store aValue as this session's own value of the global aSymbol.  nil and
	_remoteNil delete, as they do for the primitive: the name is hidden from
	this session even when the committed module still holds it."

	| rec |
	rec := self ___sessionGlobalsCreate___.
	(aValue == nil or: [aValue == _remoteNil])
		ifTrue: [
			(rec at: 1) removeKey: aSymbol ifAbsent: [].
			(rec at: 2) add: aSymbol]
		ifFalse: [
			self ___noteNewGlobal___: aSymbol session: true.
			(rec at: 1) at: aSymbol put: aValue.
			(rec at: 2) remove: aSymbol ifAbsent: []].
	^ aValue

]

{ #category : 'Grail-Session Globals' }
module >> ___sessionGlobals___ [
	"This session's own values for this module's globals, or nil when it has
	none: an Array of the values (name -> value) and the names this session
	deleted.  See ___globalStoreIsSessionLocal___ for which stores land here,
	and docs/Persistent_Modules_and_Classes.md D14.

	Held in SessionTemps and keyed by the module instance, like the class
	overlay (D3): it is never committed, an abort leaves it alone, and a new
	session starts without it."

	| reg |
	reg := SessionTemps current at: #'GrailSessionModuleGlobals' otherwise: nil.
	reg == nil ifTrue: [^ nil].
	^ reg at: self otherwise: nil

]

{ #category : 'Grail-Session Globals' }
module >> ___sessionGlobalsCreate___ [
	| reg rec |
	reg := SessionTemps current at: #'GrailSessionModuleGlobals' otherwise: nil.
	reg == nil ifTrue: [
		reg := IdentityKeyValueDictionary new.
		SessionTemps current at: #'GrailSessionModuleGlobals' put: reg].
	rec := reg at: self otherwise: nil.
	rec == nil ifTrue: [
		rec := Array with: IdentityKeyValueDictionary new with: IdentitySet new.
		reg at: self put: rec.
		self class ___installSessionGlobalReaders___].
	^ rec

]

{ #category : 'Grail-Session Globals' }
module >> ___sessionGlobalsFollowClass___ [
	"Keep the globals this session set on this module visible after its class
	has changed (``m.__class__ = C'').  Where a store goes depends on the
	class (___globalStoreIsSessionLocal___): a Python subclass of module
	takes a stdlib module's stores into the session's overlay, with readers
	installed on that class only, and module itself never does.  So
	importlib.util.LazyLoader, which runs exec_module while the module's
	class is _LazyModule and then sets it back to module, left every global
	the load bound in an overlay that module does not read: textwrap kept 7
	names of its 17 (#3464).

	A class that takes overlay stores gets the readers.  Any other class
	gets the values in the module itself, which is where its own stores go.
	They are written with the primitive, under the module's own store
	(module >> dynamicInstVarAt:put:), because that store would tell Rowan
	the deployed module of this name was edited.  A COMMITTED module keeps
	its overlay: written into the module, the values would reach every
	later session."

	| rec |
	self ___execNamespaceFollowsClass___.
	"The class it has now may lack the readers a module with a spill needs."
	(super dynamicInstVarAt: #'___grailSpilledGlobals___') == nil
		ifFalse: [self ___takeSpilledGlobalReaders___].
	rec := self ___sessionGlobals___.
	rec == nil ifTrue: [^ self].
	((self class persistentMethodDictForEnv: 0) ifNil: [true] ifNotNil: [:d |
		(d includesKey: #'dynamicInstVarAt:put:') not])
			ifTrue: [
				self class ___installSessionGlobalReaders___.
				^ self].
	self isCommitted ifTrue: [^ self].
	(SessionTemps current at: #'GrailSessionModuleGlobals') removeKey: self.
	(rec at: 1) keysAndValuesDo: [:k :v |
		(super dynamicInstVarAt: k) == nil
			ifTrue: [self ___storeNewGlobal___: k put: v]
			ifFalse: [super dynamicInstVarAt: k put: v]].
	(rec at: 2) do: [:k |
		self ___spilledGlobalRemove___: k.
		super dynamicInstVarAt: k put: nil].
	^ self

]

{ #category : 'Grail-Namespace' }
module >> ___setExecNamespace___: aNamespace [
	"Keep aNamespace in a dynamic instVar.  When all 255 are taken, the globals
	stored last make way for it, and for a holder if there is none yet: they go
	to the front of the holder, so the names stay in first-store order."

	| old h moved |
	[^ super dynamicInstVarAt: #'___grailNamespace___' put: aNamespace]
		on: ImproperOperation
		do: [:ex |
			ex number == 2484 ifFalse: [ex pass].
			ex return: nil].
	old := super dynamicInstVarAt: #'___grailSpilledGlobals___'.
	moved := super dynamicInstanceVariables reject: [:n | n == #'___grailSpilledGlobals___'].
	moved := moved copyFrom: moved size - (old == nil ifTrue: [1] ifFalse: [0]) to: moved size.
	h := GrailClassAttrHolder new.
	moved do: [:n |
		h dynamicInstVarAt: n put: (super dynamicInstVarAt: n).
		super dynamicInstVarAt: n put: _remoteNil].
	old == nil ifFalse: [ | pairs |
		pairs := old dynamicInstVarPairs.
		1 to: pairs size by: 2 do: [:i |
			h dynamicInstVarAt: (pairs at: i) put: (pairs at: i + 1)]].
	super dynamicInstVarAt: #'___grailSpilledGlobals___' put: h.
	^ super dynamicInstVarAt: #'___grailNamespace___' put: aNamespace

]

{ #category : 'Grail-Annotations' }
module >> ___setFunctionAnnotations___: aName annotate: aBlock [
	"Record a module-level function's PEP 649 ``__annotate__''.
	FunctionDefAst emits a call to this at module-body eval time for every
	annotated top-level def.  Keyed by the plain Python name -- exactly
	the selector a lazily-wrapped module-function BoundMethod carries --
	so BoundMethod >> __annotations__ can find it.

	The BLOCK is stored, not the dict it computes: at module-body eval
	time the annotation expressions may well name things not yet bound."

	| tbl inner |
	tbl := module ___functionAnnotationsTable___.
	inner := tbl at: self otherwise: nil.
	inner isNil ifTrue: [
		inner := KeyValueDictionary new.
		tbl at: self put: inner].
	inner at: aName asString put: aBlock.
	self ___recordFunctionMeta___: #annotations name: aName value: aBlock.
	^ self

]

{ #category : 'Grail-Signatures' }
module >> ___setFunctionDefaults___: aName block: aBlock [
	"Record how to answer a module-level function's ``__defaults__'' and
	``__kwdefaults__'': aBlock answers ``{ { posValue ... } . { name . value ...
	} }''.  FunctionDefAst emits it at the def statement, beside the signature
	spec, and builds each value through the SAME module-keyed memo the
	function's method binds from (___moduleDefaultAt:compute:) -- so
	``f.__defaults__'' and inspect.signature report the very objects a call
	receives, whichever of the two evaluates the default first.

	A block over the memo, not the values, so that a session which BINDS the
	module, and so never runs the def statement, still answers them: there the
	first call or the first read computes them.  Where the def statement runs,
	___setFunctionDefaults___:keys:block: evaluates the block at once (#1451).
	Session-local, as the signature table is: module instances are."

	| tbl inner |
	tbl := module ___functionDefaultsTable___.
	inner := tbl at: self otherwise: nil.
	inner isNil ifTrue: [
		inner := KeyValueDictionary new.
		tbl at: self put: inner].
	inner at: aName asString put: aBlock.
	self ___recordFunctionMeta___: #defaults name: aName value: aBlock.
	^ self

]

{ #category : 'Grail-Signatures' }
module >> ___setFunctionDefaults___: aName keys: anEntry block: aBlock [
	"___setFunctionDefaults___:block:, plus the memo KEYS each default is held
	under: ``#( #( posKey ... ) #( 'kwName' kwKey ... ) )'', the shape a
	method's ___methodDefaultKeysTable___ entry has.  They are what lets
	``f.__defaults__ = t'' write through to what a call binds
	(___writeFunctionDefaults___:value:kw:).

	THIS SEND IS THE DEF STATEMENT, so it FORGETS the values memoised under
	those keys (___moduleDefaultAt:compute:) and evaluates the defaults again:
	CPython evaluates them once, at the def, and again each time the def is
	re-executed.  The memo is
	keyed by the module INSTANCE, and a canonical (deployed) module is rebuilt
	INTO its instance -- an install's redeploy, a lazy bind, a reload -- while
	its globals are created anew.  So dataclasses.py's ``def field(*,
	default=MISSING, default_factory=MISSING, ...)'', once called before
	dataclasses was rebuilt in the same session, kept the FIRST MISSING while
	the global became a new one, and every ``field(default_factory=list)''
	raised ``cannot specify both default and default_factory'': werkzeug.routing
	in GemDB's redeploy (GemTalk/Grail#1884).  ___grailClassDefault___ had the
	same defect for class-body defaults and overwrites for the same reason."

	| tbl inner memo values |
	tbl := module ___functionDefaultKeysTable___.
	inner := tbl at: self otherwise: nil.
	inner isNil ifTrue: [
		inner := KeyValueDictionary new.
		tbl at: self put: inner].
	inner at: aName asString put: anEntry.
	memo := module ___moduleDefaultsTable___ at: self otherwise: nil.
	memo isNil ifTrue: [
		memo := IdentityKeyValueDictionary new.
		module ___moduleDefaultsTable___ at: self put: memo].
	"nil, not removed: see ___moduleDefaultAt:compute:."
	(anEntry at: 1) do: [:key | memo at: key put: nil].
	2 to: (anEntry at: 2) size by: 2 do: [:i |
		memo at: ((anEntry at: 2) at: i) put: nil].
	self ___recordFunctionMeta___: #defaultKeys name: aName value: anEntry.
	self ___setFunctionDefaults___: aName block: aBlock.
	"Evaluate them now, at the def statement, as CPython does (#1451): the
	block builds each value through the memo, so this fills it, and the
	function's first call finds the values instead of computing them from the
	globals as they are by then."
	values := aBlock value.
	"...and record the immutable ones for the sessions that bind the module.
	Evaluating the block there reads the globals as the whole body left them:
	after ``N = 1; def f(x=N): ...; N = 2'' a later session's f() bound 2, and
	after ``del N'' it raised NameError (#3701)."
	(anEntry at: 1) doWithIndex: [:key :i |
		self ___recordDefaultValue: ((values at: 1) at: i) at: key].
	2 to: (anEntry at: 2) size by: 2 do: [:i |
		self ___recordDefaultValue: ((values at: 2) at: i) at: ((anEntry at: 2) at: i)].
	^ self

]

{ #category : 'Grail-Signatures' }
module >> ___setFunctionSignature___: aName spec: aSpec [
	"Record a module-level function's inspect.signature parameter spec.
	Keyed by the plain Python name -- the selector a lazily-wrapped
	module-function BoundMethod carries -- so BoundMethod >>
	__signature_spec__ can find it.  Same table shape as the annotations
	one; a module-level def compiles to a METHOD on the module class, so it
	cannot carry the def-time cascade a nested def does."

	| tbl inner |
	tbl := module ___functionSignatureTable___.
	inner := tbl at: self otherwise: nil.
	inner isNil ifTrue: [
		inner := KeyValueDictionary new.
		tbl at: self put: inner].
	inner at: aName asString put: aSpec.
	self ___recordFunctionMeta___: #signatures name: aName value: aSpec.
	self ___forgetDefaultsAssignmentsTo___: aName.
	^ self

]

{ #category : 'Grail-Annotations' }
module >> ___specFileOrigin___ [
	"The file this module's __spec__ says it came from, or nil: CPython's
	_PyModuleSpec_GetFileOrigin, for the import errors.  Only an origin that is
	a location counts (``has_location''), and only a str.  Any object can be a
	__spec__, so a failed read of it answers nil."

	| spec origin |
	spec := self ___specOrNil___.
	(spec isNil or: [spec == ExecBlock ___pyNone___]) ifTrue: [^ nil].
	origin := [(spec @env1:___pyAttrLoad___: #'has_location') @env1:___isTruthy___
			ifTrue: [spec @env1:___pyAttrLoad___: #'origin']
			ifFalse: [nil]]
		on: AbstractException do: [:ex |
			((ex isKindOf: AlmostOutOfStackError) or: [ex isKindOf: Notification])
				ifTrue: [ex pass].
			ex return: nil].
	^ (origin isKindOf: CharacterCollection) ifTrue: [origin asString] ifFalse: [nil]

]

{ #category : 'Grail-Annotations' }
module >> ___specOrNil___ [
	"This module's __spec__ from either place module >> __spec__: stores one: the
	dynamic instVar an import fills, or the dictionary, for a module that had
	none -- one made by types.ModuleType, or whose spec was deleted."

	^ (self dynamicInstVarAt: #'__spec__')
		ifNil: [self at: #'__spec__' otherwise: nil]

]

{ #category : 'Grail-Spilled Globals' }
module >> ___spilledGlobalAt___: aSymbol [
	"The value of a global past the dynamic-instVar ceiling, or nil."

	| h |
	h := super dynamicInstVarAt: #'___grailSpilledGlobals___'.
	h == nil ifTrue: [^ nil].
	^ h dynamicInstVarAt: aSymbol

]

{ #category : 'Grail-Spilled Globals' }
module >> ___spilledGlobalRemove___: aSymbol [
	| h |
	h := super dynamicInstVarAt: #'___grailSpilledGlobals___'.
	h == nil ifFalse: [h removeDynamicInstVar: aSymbol]

]

{ #category : 'Grail-Spilled Globals' }
module >> ___spillGlobal___: aSymbol put: aValue [
	"Start this module's spill: the store of aSymbol has just been refused for
	want of a 256th dynamic instVar.  The holder needs a slot of its own, so the
	most recently stored global moves into it with aSymbol.  The kernel keeps
	dynamic instVars in first-store order, so the names still read back in the
	order they were stored.

	The readers go in first: from then on every read of this module's globals
	looks in the holder when the instVar is absent."

	| last lastVal h |
	self ___takeSpilledGlobalReaders___.
	"Not the namespace of an exec()'s scope, which is no global (PyExecModule)."
	last := (super dynamicInstanceVariables
		reject: [:n | n == #'___grailNamespace___']) last.
	lastVal := super dynamicInstVarAt: last.
	h := GrailClassAttrHolder new.
	h dynamicInstVarAt: last put: lastVal.
	h dynamicInstVarAt: aSymbol put: aValue.
	super dynamicInstVarAt: last put: _remoteNil.
	super dynamicInstVarAt: #'___grailSpilledGlobals___' put: h.
	^ aValue

]

{ #category : 'Grail-Phase A Dynamic InstVars' }
module >> ___storeAnnotate___: aBlock [
	"Store the module's PEP 649 ``__annotate__'' (ModuleAst >>
	___emitModuleAnnotationsOn___:) -- unless it already holds a closure of
	the SAME compiled block over the same module.  The emitted block captures
	nothing but the module and takes its arguments, so two such closures
	compute the same annotations; but each run makes a new one, which on an
	app's re-run over committed globals is a write that changes nothing
	(docs/App_Namespaces_Design.md §5.2).  After an edit the module body is
	recompiled, the block's method differs, and the store goes through.

	The record of which annotations ran, ``__conditional_annotations__'', which
	the block reads, starts empty with the run, as CPython's does -- except
	where the committed closure is kept (___keepsAnnotationRecord___)."

	| current keepsCurrent |
	current := super dynamicInstVarAt: #'__annotate__'.
	keepsCurrent := (current isKindOf: ExecBlock)
		and: [current method == aBlock method
		and: [current selfValue == aBlock selfValue]].
	(keepsCurrent and: [self ___keepsAnnotationRecord___]) ifFalse: [
		self dynamicInstVarAt: #'__conditional_annotations__' put: set new].
	keepsCurrent ifTrue: [^ current].
	^ self dynamicInstVarAt: #'__annotate__' put: aBlock

]

{ #category : 'Grail-Self-Send Overrides' }
module >> ___storeDecoratedDef___: aSymbol value: aValue [
	"``@deco def f'' at module level: store what the decorators answered in
	f's slot, and make a SEND of f's selector find it too.

	The def's method stays on the module class under f's own selector -- the
	function the first decorator was given reads it there -- and the slot
	shadows it for an attribute read and for a bare ``f(...)'' in this
	module, both of which probe the slot first.  A send does not.  With
	direct calls, ``mod.f(x)'' from another module compiles to the send
	``mod f: x'', which ran the undecorated def: a @contextmanager helper
	answered a bare generator, and every wrapper was skipped (#2870).

	So f's selectors get the self-send dispatchers that ``mod.f = g'' from
	outside already installs (Object >> ___grailNoteInstanceOverride___:value:):
	they call what the slot holds, and the def moves to a ``___grailOrig_''
	shadow, which the function the decorators wrapped still reaches.  Unlike
	that hook, every value counts, not only a callable one: whatever the
	decorators answered is what ``mod.f(x)'' calls, so a non-callable raises
	CPython's TypeError there too.  The guard is the hook's: a name is
	considered once per class, and a failure leaves the def as it was."

	self dynamicInstVarAt: aSymbol put: aValue.
	self ___divertCallsOfDef___: aSymbol.
	^ aValue

]

{ #category : 'Grail-Spilled Globals' }
module >> ___storedGlobalNames___ [
	"The names of the globals the module itself holds: its dynamic instVars,
	then the spill's, without the spill holder's own slot."

	| names h |
	names := super dynamicInstanceVariables.
	h := super dynamicInstVarAt: #'___grailSpilledGlobals___'.
	h == nil ifTrue: [^ names].
	^ (names reject: [:n | n == #'___grailSpilledGlobals___']) , h dynamicInstanceVariables

]

{ #category : 'Grail-Spilled Globals' }
module >> ___storedGlobalPairs___ [
	"dynamicInstVarPairs over the module's own globals and its spill: a flat
	Array alternating name and value."

	| pairs h out |
	pairs := super dynamicInstVarPairs.
	h := super dynamicInstVarAt: #'___grailSpilledGlobals___'.
	h == nil ifTrue: [^ pairs].
	out := OrderedCollection new.
	1 to: pairs size by: 2 do: [:i |
		(pairs at: i) == #'___grailSpilledGlobals___' ifFalse: [
			out add: (pairs at: i); add: (pairs at: i + 1)]].
	out addAll: h dynamicInstVarPairs.
	^ out asArray

]

{ #category : 'Grail-Spilled Globals' }
module >> ___storeNewGlobal___: aSymbol put: aValue [
	"Store a global the module's own dynamic instVars do not hold: a new name,
	or one already in the spill.

	GemStone caps dynamic instVars at 255 per object (ImproperOperation 2484),
	and CPython has no limit on a module's globals.  3.14.8's test_typing goes
	past it at runtime, and pydantic.v1 did at import.  So the 256th name and
	every one after it goes to an unbounded, insertion-ordered holder instead
	(___spillGlobal___:put:), as class attributes already do
	(GrailClassAttrHolder).  Once a holder exists every new name goes there, so
	the module's names stay in first-store order: the dynamic instVars first,
	then the holder's."

	| h cur |
	self ___noteNewGlobal___: aSymbol session: false.
	h := super dynamicInstVarAt: #'___grailSpilledGlobals___'.
	h == nil ifFalse: [
		cur := h dynamicInstVarAt: aSymbol.
		(cur ~~ nil and: [cur == aValue or: [self ___isSameImmutable___: cur as: aValue]])
			ifTrue: [^ aValue].
		"A rebuild can have removed the readers (importlib class >>
		___installTransientGlobals___:on:); the holder is no use without them."
		self class ___installSpilledGlobalReaders___.
		^ h dynamicInstVarAt: aSymbol put: aValue].
	^ [super dynamicInstVarAt: aSymbol put: aValue]
		on: ImproperOperation
		do: [:ex |
			ex number == 2484 ifFalse: [ex pass].
			ex return: (self ___spillGlobal___: aSymbol put: aValue)]

]

{ #category : 'Grail-Spilled Globals' }
module >> ___takeSpilledGlobalReaders___ [
	"Give this module the readers that look in the spill: its class gets them,
	or, for an instance of ``module'' itself, it changes to the class that has
	them."

	self class == module
		ifTrue: [PyManyNamesModule ___adopt___: self]
		ifFalse: [self class ___installSpilledGlobalReaders___]

]

{ #category : 'Grail-Transient Globals' }
module >> ___transientGlobals___ [
	"This module's ``__transient__'' globals, name -> value, for THIS SESSION
	(SessionTemps, keyed by the module's class): what the overrides
	importlib class >> ___installTransientGlobals___:on: compiles read and
	write instead of the module's own storage.  An abort leaves SessionTemps
	alone, so a transient global survives one; a new session starts without
	them."

	| reg d |
	reg := SessionTemps current at: #'GrailTransientGlobals' otherwise: nil.
	reg isNil ifTrue: [
		reg := IdentityKeyValueDictionary new.
		SessionTemps current at: #'GrailTransientGlobals' put: reg].
	d := reg at: self class otherwise: nil.
	d isNil ifTrue: [
		d := IdentityKeyValueDictionary new.
		reg at: self class put: d].
	^ d

]

{ #category : 'Grail-Def Binding' }
module >> ___unbindDeletedDef___: aSymbol [
	"A delete has just emptied aSymbol's slot -- ``del f'' in the body or in a
	function that declares it global, ``del globals()['f']'',
	``globals().pop('f')'', ``delattr(m, 'f')'' -- and when aSymbol is one of
	this module's own top-level defs (___isOwnTopLevelDef___:), its METHOD
	still answers it: an empty slot means ``that method'' to a read and to the
	compiled bare call.  So the def came back.  ``del f; f()'' ran it (#2362),
	``global f; del f'' did nothing at all (#2390), and ``f = 1; del f'' above
	``def f'' called the def before its statement had run (#2411).

	Where ___mayMarkDeletedDef___ allows it, the slot gets the marker a def
	whose statement has not run holds (GrailUnboundDef, #2166).  Every reader
	already treats it as absent, and the bare call finds it in the slot and
	resolves the builtin of that name or raises NameError, as CPython does; the
	call's fast path reads the slot anyway, so it costs nothing there.  A
	later ``def f'' removes it (___bindModuleDef___:), and any store replaces
	it.  A handle taken before the delete still calls the method: it holds the
	module and the selector, as CPython's function object outlives its name.

	Elsewhere -- a COMMITTED module, or an app's ``__main__'' -- the marker
	would be committed state, so the name is tombstoned instead, session-
	locally, as ``del m.f'' does (___markGlobalDeleted___:).  Reads, globals()
	and dir() then treat it as gone, while a compiled bare call still reaches
	the method: #2362's divergence, kept there on purpose, because a runtime
	``del'' must not change a module every session shares.  Not while such a
	module's BODY runs, though (an app's top file, a deployed module rebuilt
	in place): that run binds its defs from the first line, and a tombstone
	would outlive a later def statement of the name, which clears the slot
	and nothing else.  There the delete does what it did before.

	Answers whether the name is now unbound."

	(self ___isOwnTopLevelDef___: aSymbol) ifFalse: [^ false].
	self ___mayMarkDeletedDef___ ifTrue: [
		self dynamicInstVarAt: aSymbol put: (GrailUnboundDef named: aSymbol).
		^ true].
	self ___bodyIsRunning___ ifTrue: [^ false].
	(self dynamicInstVarAt: aSymbol) == nil
		ifFalse: [self removeDynamicInstVar: aSymbol].
	self @env1:___markGlobalDeleted___: aSymbol.
	^ true

]

{ #category : 'Grail-Spilled Globals' }
module >> ___unbindDeletedName___: aSymbol [
	"``del vars(m)['f']'' and ``vars(m).pop('f')'' have removed aSymbol from my
	stores: make the method that is left stop answering it, for a read and for a
	call, as ``del m.f'' does (module >> ___pyAttrDelete___:).  Answers whether
	there was one and the name is now unbound."

	(self ___deleteLeavesMethod___: aSymbol) ifFalse: [^ false].
	(self ___isOwnTopLevelDef___: aSymbol)
		ifTrue: [(self ___unbindDeletedDef___: aSymbol) ifFalse: [^ false]]
		ifFalse: [
			"The read that got pop() its answer can have cached the handle here."
			(self dynamicInstVarAt: aSymbol) == nil
				ifFalse: [self removeDynamicInstVar: aSymbol].
			self @env1:___markGlobalDeleted___: aSymbol].
	self ___divertDeletedCalls___: aSymbol.
	^ true

]

{ #category : 'Grail-Attribute Access' }
module >> ___undecoratedDef___: aSymbol [
	"The function a decorated top-level ``def'' gives its decorators: the method
	the def compiled to, whatever its name is bound to now.  The name is not
	bound to it: that waits for what the decorators answer (#3788,
	___storeDecoratedDef___:value:).  So this is not a read of the name, which
	would find an earlier value or the marker of an unbound def.

	The handle is the one a read of an undecorated def answers
	(env 1, ___functionHandleFor___:), but it is not stored in the slot."

	^ BoundMethod @env1:receiver: self selector: aSymbol

]

{ #category : 'Grail-Signatures' }
module >> ___writeFunctionDefaults___: aName value: aValue kw: isKw [
	"``f.__defaults__ = aValue'' (isKw false) or ``f.__kwdefaults__ = aValue''
	(isKw true) for a module-level function, written into the memo a call
	binds from.  Answers true when it took effect, false when the shape cannot
	be carried -- see module class >> ___writeDefaults:entry:kw:into:."

	| entry memo |
	entry := self ___functionDefaultKeysFor___: aName.
	entry isNil ifTrue: [^ false].
	memo := module ___moduleDefaultsTable___ at: self otherwise: nil.
	memo isNil ifTrue: [
		memo := IdentityKeyValueDictionary new.
		module ___moduleDefaultsTable___ at: self put: memo].
	^ module ___writeDefaults: aValue entry: entry kw: isKw
		into: [:key :v | memo at: key put: v. true]

]

{ #category : 'Grail-Attribute Access' }
module >> cantPerform: aSymbol withArguments: anArray env: envId [
	"Fall back to attribute lookup for unrecognized messages.  Phase A
	parallels doesNotUnderstand:args:envId: — check dynamic-instVar
	storage first, then the SymbolDictionary slot."

	| val |
	val := self dynamicInstVarAt: aSymbol.
	val == nil ifFalse: [^ val].
	(self includesKey: aSymbol) ifTrue: [^ self at: aSymbol].
	^ super cantPerform: aSymbol withArguments: anArray env: envId

]

{ #category : 'Grail-Attribute Access' }
module >> doesNotUnderstand: aSelector args: anArray envId: envId [
	"Fall back to attribute lookup for unrecognized messages.  Phase A:
	check dynamic-instVar storage first (canonical home for module
	globals), then lazy-wrap a top-level def as a BoundMethod (no
	pre-store at def time), then the SymbolDictionary slot (legacy /
	dunder metadata).  These paths enable ``mod.name'' /
	``mod @env1:name'' from Smalltalk to read a stored value via a
	bare unary send.  If no probe matches AND the message is unary
	with no args (an attribute-style read), return nil — matches the
	pre-Phase-A behavior where bare-annotation slots (``x: int''
	with no value) yielded nil rather than MNU."

	| val s sym1 sym2 sym3 symVA cls acc |
	"The module's own call of a def that has dispatchers, in a session that could
	not install them: the def is under its plain selector (CallAst >>
	___moduleSelfSendPrefix___)."
	s := aSelector asString.
	(envId == 1 and: [s size > 13 and: [(s copyFrom: 1 to: 13) = '___grailOrig_']]) ifTrue: [
		^ self perform: (s copyFrom: 14 to: s size) asSymbol env: 1
			withArguments: (anArray ifNil: [#()])].
	"GRAIL_ATTR_ACCESSORS (stage 3).  A ``___pyattr_x___'' send is a Python READ
	of x reaching this module through a receiver codegen could not resolve
	(``self.module.x''): answer it through the loader -- the tail of this hook
	would otherwise answer NIL for an unknown unary selector.  And a bare
	unary selector is then a CALL (reads have their own spelling now): load the
	attribute and call it, instead of this hook's old read protocol answering
	the value (the class instead of the instance for
	``wmod.catch_warnings()'').  That part used to need GRAIL_DIRECT_CALLS on
	in the session as well; it no longer asks, because the call may have been
	compiled with the flag on elsewhere (the deployed stdlib, after a default
	install).  Slot 27 is the accessors flag (16 ns)."
	[:rec | rec == #'___noRecover___' ifFalse: [^ rec]] value: (self ___pyattrRecover___: aSelector args: anArray).
	acc := System __sessionStateAt: 27.
	acc == nil ifTrue: [acc := importlib ___attrAccessorsEnabled___].
	"``m.g(1)'' where g has a default: no method takes just this many arguments,
	and the def's own ``_g:kw:'' does.  Not when the name is no longer the def's.
	The selector's parts are ___directCallRecover___:args:'s note of them; slot 27
	is the accessors flag, without which a bare name is a read: see below."
	(envId == 1 and: [anArray class == Array
		and: [anArray notEmpty or: [acc == true]]]) ifTrue: [
		val := System __sessionStateAt: 26.
		val == nil ifTrue: [
			val := IdentityKeyValueDictionary new.
			System __sessionStateAt: 26 put: val].
		s := val at: aSelector otherwise: nil.
		s == nil ifTrue: [
			s := object ___directCallParse___: aSelector.
			val at: aSelector put: s].
		(s ~~ #'___noRecover___'
			and: [((s at: 2) or: [s at: 3]) not
			and: [(self class whichClassIncludesSelector: (s at: 4) environmentId: 1) == self class
			and: [(self ___reboundGlobalAt___: (s at: 1)) == nil
			and: [(self @env1:___isDeletedGlobal___: (s at: 1)) not]]]])
				ifTrue: [^ self perform: (s at: 4) env: 1 withArguments: { anArray. nil }]].
	acc == true ifTrue: [
		s := aSelector asString.
		((anArray isNil or: [anArray isEmpty])
			and: [(s size >= 3 and: [(s copyFrom: 1 to: 3) = '___']) not]) ifTrue: [
			^ (self @env1:___pyAttrLoad___: aSelector) @env1:___pyCallValue___: #() kw: nil]].
	val := self dynamicInstVarAt: aSelector.
	val == nil ifFalse: [^ val].
	"Lazy-wrap top-level def: probe the module class's env-1 method
	dict for a same-named fixed-arity or varargs selector.  When
	found, return a BoundMethod so first-class function reads
	(``f = mod.foo'') see a callable handle even though we no
	longer pre-store one at def time."
	(anArray isNil or: [anArray isEmpty]) ifTrue: [
		cls := self class.
		s := aSelector asString.
		symVA := ('_' , s , ':kw:') asSymbol.
		((cls whichClassIncludesSelector: symVA environmentId: 1) notNil) ifTrue: [
			^ BoundMethod @env1:receiver: self selector: aSelector
		].
		sym1 := (s , ':') asSymbol.
		sym2 := (s , ':_:') asSymbol.
		sym3 := (s , ':_:_:') asSymbol.
		(((cls whichClassIncludesSelector: sym1 environmentId: 1) notNil)
			or: [(cls whichClassIncludesSelector: sym2 environmentId: 1) notNil
			or: [(cls whichClassIncludesSelector: sym3 environmentId: 1) notNil]]) ifTrue: [
			^ BoundMethod @env1:receiver: self selector: aSelector
		].
	].
	(self includesKey: aSelector) ifTrue: [^ self at: aSelector].
	"``_name:kw:'' is the varargs CALL form codegen emits for
	``module.name(...)''.  It is a compile-time fast path aimed at a module
	that IMPLEMENTS the selector, and the name it was compiled against is not
	always the module the name resolves to at run time -- test.test_warnings
	swaps sys.modules to drive two warnings implementations through the same
	code, so unittest's ``warnings.catch_warnings(record=True)'' can land on
	the vendored _py_warnings, where catch_warnings is a CLASS attribute and no
	such selector exists.
	Fall back to what Python does: read the attribute and call it.  Only for
	the two-argument shape the fast path emits, and only when the attribute is
	actually there, so a genuine typo still reaches the DNU below."
	(anArray notNil and: [anArray size = 2]) ifTrue: [
		| sel base attr |
		sel := aSelector asString.
		((sel at: 1) == $_ and: [sel endsWith: ':kw:']) ifTrue: [
			base := sel copyFrom: 2 to: sel size - 4.
			attr := [self @env1:___pyAttrLoad___: base asSymbol]
				on: AbstractException do: [:ex |
					BaseException ___passStackOverflow___: ex.
					ex return: nil].
			attr notNil ifTrue: [
				^ attr @env1:value: (anArray at: 1) value: (anArray at: 2)]]].
	"The SAME fallback for the plain ``name:'' shape, which the block above does
	not reach: it matches only the two-argument ``_name:kw:'' varargs form, and a
	hand-written Smalltalk send such as ``typing TypeVar: 'T''' is a
	single-keyword send with one argument.

	The case this exists for is a module attribute that is a CLASS rather than a
	def.  Codegen compiles a module-level ``def name'' into a real selector, so
	``mod name: x'' finds a method; a module-level ``class Name'' compiles to no
	selector at all, so the identical spelling is a MessageNotUnderstood.  That
	asymmetry is invisible until something turns a module function into a class,
	which is exactly what making ``typing.TypeVar'' a class did -- and the caller
	that broke, ExecBlock >> ___pyTypeVarNamed___:, guards the send and falls back
	to a plain STRING, so the failure was silent: every PEP 695 type parameter
	quietly became its own name instead of a TypeVar.

	Fall back to what Python does: read the attribute and call it.  Positional
	arguments only, since a single-keyword selector carries no kwargs, and only
	when the attribute actually resolves -- so a genuine typo still reaches the
	DNU below rather than being turned into a call on nil.  Reached only after
	every other probe has missed, which is what keeps it off the path of the
	compiled sends that make up the ordinary case."
	(anArray notNil and: [anArray notEmpty]) ifTrue: [
		| sel |
		sel := aSelector asString.
		((sel occurrencesOf: $:) = anArray size
			and: [(sel at: 1) ~~ $_]) ifTrue: [
			| attr |
			attr := [self @env1:___pyAttrLoad___:
					(sel copyFrom: 1 to: (sel indexOf: $:) - 1) asSymbol]
				on: AbstractException do: [:ex |
					BaseException ___passStackOverflow___: ex.
					ex return: nil].
			attr notNil ifTrue: [
				^ attr @env1:___pyCallValue___: anArray asArray kw: nil]]].
	"...but not a protocol DUNDER the module lacks.  ``-mod'' sends __neg__ and
	``abs(mod)'' __abs__, both unary, so this tail answered a raw Smalltalk nil
	that reached Python as ``<UndefinedObject object>'' where CPython raises
	TypeError.  Object's handler raises the operation's own TypeError."
	((anArray isNil or: [anArray isEmpty])
		and: [(object @env1:___grailIsProtocolDunderName___: aSelector) not])
			ifTrue: [^ nil].
	^ super doesNotUnderstand: aSelector args: anArray envId: envId

]

{ #category : 'Grail-Phase A Dynamic InstVars' }
module >> dynamicInstVarAt: aSymbol put: aValue [
	"A module global, stored -- in this session's overlay when the store is
	the session's own (___globalStoreIsSessionLocal___), otherwise in the
	module itself.

	In the module, the store is skipped when the global ALREADY holds aValue,
	or an equal value Python cannot tell from it.
	Storing the identical object back into a COMMITTED module still writes it
	(measured on gs40: needsCommit goes true), so a module whose body re-runs
	over its committed instance -- an app's ``__main__'', re-run with its
	globals intact (docs/App_Namespaces_Design.md §5.2), or a deployed module
	rebuilt in place -- would otherwise dirty the session with ``import
	gemdb'', every class statement and every constant, changing nothing.
	Every module-scope store the codegen emits, and a ``global'' store from a
	function, comes through here.  nil and _remoteNil are never skipped: they
	are the primitive's absent and remove markers, not values.

	A store that reaches the module itself, and changes it, makes the
	deployed module differ from its file, which Rowan is told
	(importlib class >> ___noteEditOf___:global:value:removed:)."

	| current |
	self ___globalStoreIsSessionLocal___
		ifTrue: [^ self ___sessionGlobalAt___: aSymbol put: aValue].
	"A rebuild in place notes what its body binds (#2779).  Only a COMMITTED
	module is ever rebuilt in place, so every other store -- a script's
	``__main__'', a module this session built -- pays one primitive test, and
	a committed one a failed lookup when no rebuild is running."
	(self isCommitted
		and: [(SessionTemps current at: #'GrailRebuildBound' otherwise: nil) ~~ nil])
			ifTrue: [self ___noteRebuildBound___: aSymbol].
	(aValue == nil or: [aValue == _remoteNil]) ifTrue: [
		self ___spilledGlobalRemove___: aSymbol.
		importlib ___noteEditOf___: self global: aSymbol value: nil removed: true.
		^ super dynamicInstVarAt: aSymbol put: aValue].
	current := super dynamicInstVarAt: aSymbol.
	current == nil ifTrue: [
		importlib ___noteEditOf___: self global: aSymbol value: aValue removed: false.
		^ self ___storeNewGlobal___: aSymbol put: aValue].
	(current == aValue or: [self ___isSameImmutable___: current as: aValue]) ifTrue: [^ aValue].
	importlib ___noteEditOf___: self global: aSymbol value: aValue removed: false.
	^ super dynamicInstVarAt: aSymbol put: aValue

]

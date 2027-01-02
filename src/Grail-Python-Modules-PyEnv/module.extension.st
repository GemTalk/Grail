Extension { #name : 'module' }

{ #category : 'Grail-Python Metadata' }
module class >> ___bindingOrder___ [
	"The names the module's source binds, in order, where the class of a compiled
	module has a table of them (ModuleAst >> ___bindingOrder___)."

	^ nil

]

{ #category : 'Grail-Singleton' }
module class >> ___importlibOrNil___ [
	"importlib, or nil when this user's Python dictionary has none.  Resolved
	late: this file compiles before importlib exists, possibly as a different
	user."

	| pyDict |
	pyDict := System @env0:myUserProfile @env0:symbolList @env0:objectNamed: #'Python'.
	pyDict == nil ifTrue: [^ nil].
	^ pyDict @env0:at: #'importlib' otherwise: nil

]

{ #category : 'Grail-Singleton' }
module class >> ___initializesOnFirstTouch___ [
	"Does an instance that ``instance'' mints run initialize?  When the class
	HAS one (a Python module's compiled body, a Smalltalk module's
	'Grail-Initialization' hook), unless the class is COMMITTED and the
	initialize is a compiled Python body ('Grail-Module Body').

	A committed module class is reached here by committed code: a method of
	one of its classes reads a global, in a session holding no instance of the
	module.  By then the committed instance has been looked for -- in the
	registries the session reads, then by the class's own record (importlib
	class >> ___canonicalInstanceForModuleClass___:) -- and none applies.
	Running the body would execute the whole module as a side effect of that
	read, in the caller's session and transaction.  For another session's
	script that hung the caller on its breakpoint() and committed the
	caller's work (#1662, ___isAnotherSessionsScript___, the first case of this
	rule); for an app's module called from outside the app it re-ran the
	module and left the session with something to commit (#2853); for a
	module a deploy un-registered it rebuilt committed classes (#2768).
	CPython never runs a module to call a method, so the globals stay unbound
	instead: builtins and the module's own functions still resolve, and a
	name only its body bound raises NameError.  That includes a module
	forgotten (gemdb.modules.forget) while committed objects still use its
	classes.

	A class not committed is this session's own build, and a Smalltalk hook
	only sets up session state: both keep the first touch.  Under
	GRAIL_ATTR_ACCESSORS + GRAIL_DIRECT_CALLS a bare unary send a module does
	not implement is a Python CALL, so initialize is never sent to a class
	without one."

	(self @env0:whichClassIncludesSelector: #initialize environmentId: 1) @env0:isNil
		ifTrue: [^ false].
	self @env0:isCommitted ifFalse: [^ true].
	^ ((self @env0:categoryOfSelector: #initialize environmentId: 1) @env0:= #'Grail-Module Body') @env0:not

]

{ #category : 'Grail-Singleton' }
module class >> ___isAnotherSessionsScript___ [
	"Is this the module class of a script that ANOTHER session ran as __main__?

	A script's __main__ is session-local (importlib ___isSessionLocalModule___:):
	its class is filed in that session's own dictionary, never in PythonModules,
	and its instance is never committed.  The class still is, with any class the
	script defines whose instance the script commits, because that class's
	methods read their globals through it.  So calling such a method from
	another session minted a fresh __main__ and ran the WHOLE script in the
	caller: a breakpoint() in it hung the call, its gemdb.commit() committed
	the caller's work, and its class statements, re-run outside the script's
	own session, left the class's methods broken, committed by that same
	commit (#1662).  CPython never runs a module to call a method, so the
	globals stay unbound instead: builtins and the script's own functions
	still resolve, and a name only its body bound raises NameError.

	By name: a script is always __main__, and only a script is meant here.
	___initializesOnFirstTouch___ now applies the rule to every committed
	module class, which covers this case; this stays as the narrower
	question."

	| implib |
	self @env0:name == #'__main__' ifFalse: [^ false].
	self @env0:isCommitted ifFalse: [^ false].
	((self @env0:categoryOfSelector: #initialize environmentId: 1) @env0:= #'Grail-Module Body')
		ifFalse: [^ false].
	implib := self ___importlibOrNil___.
	implib == nil ifTrue: [^ false].
	^ (implib @env0:___grailFiledModuleClass___: self under: self @env0:name) @env0:not

]

{ #category : 'Grail-Initialization' }
module class >> ___moduleStaticNew: positional kw: kwargs [
	"CPython's ``ModuleType.__new__(cls, *args, **kwargs)'' -- __new__ called
	EXPLICITLY, with the class to build first: ``M.__new__(M)'', and
	``super().__new__(cls)'' in a module subclass's own __new__.

	The class-side ``__new__:'' family below cannot serve that call: it is the
	class-call CONSTRUCTOR, whose argument is the module's NAME, so
	``ModuleType.__new__(ModuleType)'' made a module named <class 'module'>.
	CPython's __new__ only allocates: the module it answers has an EMPTY
	__dict__ and no __name__ -- its repr is <module '?'> -- and every argument
	after cls is ignored, since __init__ is what reads the name.  test_descr's
	test_uninitialized_modules builds exactly that.

	Reached through the __new__ a module class READ answers (BoundMethod class
	>> ___forAttrRead___:selector:) and the one super() resolves to
	(SuperBoundMethod >> value:value:), as BaseException class >>
	___excStaticNew:kw: is for exceptions.  The messages name ``module'',
	which owns the __new__ whatever class it was read from, as CPython's do."

	| cls |
	(positional @env0:isNil or: [positional @env0:isEmpty]) ifTrue: [
		^ TypeError ___signal___: 'module.__new__(): not enough arguments'].
	cls := positional @env0:at: 1.
	(cls @env0:isKindOf: Behavior) ifFalse: [
		^ TypeError ___signal___: 'module.__new__(X): X is not a type object ('
			@env0:, (bytes ___pyTypeNameOf___: cls) @env0:, ')'].
	((cls == module) or: [cls @env0:inheritsFrom: module]) ifFalse: [
		| n |
		n := (cls ___pyAttrLoad___: #'__name__') @env0:asString.
		^ TypeError ___signal___: 'module.__new__(' @env0:, n
			@env0:, '): ' @env0:, n @env0:, ' is not a subtype of module'].
	^ cls @env0:new

]

{ #category : 'Grail-Initialization' }
module class >> __new__ [
	"``types.ModuleType()'' with no arguments -- a TypeError in CPython,
	which requires the name.  The zero-argument call does NOT reach
	_new:kw:; the generic class-call dispatches it straight to this
	selector, so it has to be refused here or it falls through to object's
	allocator and yields a nameless module."

	^ TypeError ___signal___:
		'module() missing required argument ''name'' (pos 1)'

]

{ #category : 'Grail-Initialization' }
module class >> __new__: aName [
	"CPython's ``types.ModuleType(name)'' -- allocate a fresh, empty module.

	``module'' otherwise inherits KeyValueDictionary's class-side
	``__new__:'', which reads its argument as an iterable of (key, value)
	PAIRS.  A module's argument is its NAME, so that raised ValueError
	(``dictionary update sequence element #0 has length 1; 2 is required'')
	before __init__: ever ran.

	This sets the name itself rather than leaving it to __init__:.  Grail's
	class-call dispatch names selectors BY ARITY -- ``module('x')'' resolves
	straight to ``__new__:'' and no separate __init__ send follows -- which
	is the same shape dict's ``__new__: source'' already has.  (__init__: is
	still defined, for a Python subclass reaching the base through
	``super().__init__(name)''.)

	Deliberately ``new'' and not the singleton ``instance'': a module built
	here is a plain namespace object and must NOT be registered as its
	class's singleton, or types.ModuleType('x') would hand out -- and
	overwrite -- the shared instance every other importer sees."

	| inst |
	inst := self @env0:new.
	inst ___initName___: aName doc: None.
	^ inst

]

{ #category : 'Grail-Initialization' }
module class >> __new__: aName _: aDoc [
	"Two-argument form: ``types.ModuleType(name, doc)''."

	| inst |
	inst := self @env0:new.
	inst ___initName___: aName doc: aDoc.
	^ inst

]

{ #category : 'Grail-Initialization' }
module class >> _new: positional kw: keywords [
	"The class-call varargs entry, used whenever KEYWORDS are present --
	``types.ModuleType(name='x')''.  A fourth distinct route into building
	a module, alongside class-side __new__:/__new__:_: (positional, chosen
	by arity) and instance-side ___initFrom___:kw: (a subclass with no
	__init__ of its own).  Each one had to be covered separately; missing
	this one turned ``ModuleType(name='x')'' into an ArgumentTypeError from
	SymbolAssociation, because dict's version stores the keywords AS
	ENTRIES and a SymbolDictionary demands Symbol keys.

	CPython's signature is ``module(name, doc=None)'', verified against
	3.14 -- see the notes on ___initFrom___:kw:, which enforces the same
	contract on the instance side."

	"NOT ``name'' for the temp: this is a CLASSMETHOD, so self is the class
	 and GemStone's Class instVar ``name'' is already in scope -- CompileError
	 1030, ``variable has already been declared''."
	| inst modName doc |
	(positional @env0:size @env0:> 2) ifTrue: [
		^ TypeError ___signal___: ('module() takes at most 2 arguments ('
			@env0:, positional @env0:size @env0:printString @env0:, ' given)')].
	modName := positional @env0:isEmpty
		ifTrue: [nil]
		ifFalse: [positional @env0:at: 1].
	doc := (positional @env0:size @env0:>= 2)
		ifTrue: [positional @env0:at: 2]
		ifFalse: [None].
	keywords @env0:ifNotNil: [
		keywords @env0:keysAndValuesDo: [:k :v |
			(k @env0:asString @env0:= 'name') ifTrue: [modName := v].
			(k @env0:asString @env0:= 'doc') ifTrue: [doc := v]]].
	modName == nil ifTrue: [
		^ TypeError ___signal___:
			'module() missing required argument ''name'' (pos 1)'].
	inst := self @env0:new.
	inst ___initName___: modName doc: doc.
	^ inst

]

{ #category : 'Grail-Singleton' }
module class >> clearInstance [
	"Clear the singleton instance (useful for testing)."
	self @env0:___sessionInstances___ @env0:removeKey: self ifAbsent: []

]

{ #category : 'Grail-Singleton' }
module class >> instance [
	"Return the singleton instance of this module subclass, creating it
	on first access.  SESSION-LOCAL (SessionTemps) -- see
	___sessionInstances___.  Initialization runs in env 1 so subclasses
	can install Python-side state."

	| reg inst |
	reg := self @env0:___sessionInstances___.
	inst := reg @env0:at: self otherwise: nil.
	inst == nil ifTrue: [
		"Canonical modules (docs/Persistent_Modules_and_Classes.md
		par.10.4): committed code resolves dependency module globals
		through THIS lazy path without any import having run in the
		session.  Consult the committed canonical registry before
		minting -- a fresh mint re-runs the module body and re-mints
		its singletons, breaking identity checks against committed
		state.  The helper looks in the registries the session reads,
		then in the record kept under the class itself, which also finds
		an un-registered module and another app's (#2768, #2853); it
		answers nil when no committed instance applies.  importlib is
		resolved late (this file compiles before importlib exists,
		possibly as a different user).  The HIT path above does none of
		this: it is one SessionTemps probe, and stays that."
		| implib |
		implib := self ___importlibOrNil___.
		implib == nil ifFalse: [
			inst := implib @env0:___canonicalInstanceForModuleClass___: self.
			"The helper already adopted inst as this class's session
			singleton (before running its __session_init__), so just
			answer it."
			inst == nil ifFalse: [^ inst]]].
	inst == nil ifTrue: [
		inst := self @env0:new.
		reg @env0:at: self put: inst.
		"See ___initializesOnFirstTouch___: a committed Python module's body
		never runs here."
		self ___initializesOnFirstTouch___ ifTrue: [inst initialize]
	].
	^ inst

]

{ #category : 'Grail-Singleton' }
module class >> new [
	"Modules are singletons; use `instance` instead of `new`."
	TypeError ___signal___:
		('Use #''instance'' instead of #''new'' for '
			@env0:, (self @env0:name @env0:asString @env0:, ' module'))

]

{ #category : 'Grail-Attribute Access' }
module >> ___assignedGlobalAt___: aSym otherwise: aBlock [
	"The value a Python assignment stored over aSym, else ``aBlock value'': for a
	data accessor that COMPUTES its value rather than reading a dictionary entry
	(datetime >> date, gemstone >> needs_commit, copyreg >> dispatch_table, ...).

	``m.x = v'' stores a dynamic instVar, which Python's read probes before the
	method (___globalAt___:otherwise:), so Python read back what it wrote while
	the accessor, performed from Smalltalk, kept computing its own value (issue
	#1973).  CPython has no second reader: an assignment to a module attribute
	is what every reader of the attribute sees -- as an assignment shadows a
	module __getattr__.

	Unlike ___dataGlobalAt___:otherwise: no entry is consulted: such a name has
	none, and a computed value must not be answered from a stale one."

	| val |
	val := self @env0:dynamicInstVarAt: aSym.
	val == nil ifFalse: [^ val].
	^ aBlock @env0:value

]

{ #category : 'Grail-Attribute Access' }
module >> ___bindsGlobal___: aSym [
	"Does a bare-name read of aSym find it in this module, before builtins?
	___globalAt___:otherwise:'s answer, without its side effect: that read
	MINTS a function's handle and caches it in the slot
	(___functionHandleFor___:), so a delete asking it wrote the slot and
	then removed it -- and a committed module re-running its body was left
	dirty by ``def gone(): ...; del gone'' (runAppMainTest.gs, funcs.py).
	A slot binds; a deleted name does not, whatever method backs it; a
	method or a varargs def of the module class does, and so does a
	dictionary entry.  A def whose statement has not run does not
	(GrailUnboundDef): ``del f'' above ``def f'' is CPython's NameError."

	| val |
	val := self @env0:dynamicInstVarAt: aSym.
	val == nil ifFalse: [^ val @env0:___isGrailUnboundDef___ @env0:not].
	(self ___isDeletedGlobal___: aSym) ifTrue: [^ false].
	^ (self @env0:class @env0:whichClassIncludesSelector: aSym environmentId: 1) notNil
		or: [(self @env0:class
				@env0:whichClassIncludesSelector: ('_' @env0:, aSym @env0:asString @env0:, ':kw:') @env0:asSymbol
				environmentId: 1) notNil
			or: [self @env0:includesKey: aSym]]

]

{ #category : 'Grail-Attribute Access' }
module >> ___classDataDescriptorRead___: aSym setter: aSetter [
	"What a DATA DESCRIPTOR (a property, or anything with __set__ / __delete__)
	the class of this module declares as aSym answers for this module, or nil
	when the class declares none.  Asked by object >> ___pyAttrLoad___: of
	every module that reaches its module branch, before the namespace; only a
	PYTHON subclass of module can declare one: CPython looks the name up on the type first, and a data
	descriptor found there wins over the module's __dict__.  test_descr's
	test_dir declares ``__dict__ = property(getdict)'' on a module subclass and
	expects the property's value; Grail answered the namespace.

	Four homes, as for an ordinary instance (___instanceDataDescriptorFor___:
	and the @property branch of ___pyAttrLoad___:):

	  * the session overlay a runtime ``M.x = descr'' lands in when M is
	    canonical;
	  * the metaclass ACCESSOR PAIR a class-body ``x = descr'' compiles to.  The
	    pair needs its ``x:'' setter (aSetter) too, which is what a class body
	    emits: a getter alone may be Behavior's own -- ``__dict__'' there builds
	    the CLASS's namespace, which would be both slow and the wrong object;
	  * a ``@property def x'', which is no stored object at all: ClassDefAst
	    compiles x as an instance-side getter and lists it in the declaring
	    class's ___grailOwnPropertyNames___.  It also gets a varargs forwarder,
	    which the module read took for a module FUNCTION and answered as one;
	  * the ___dynInstVars___ holders up to ``module''."

	| cls meta raw owner walker holder |
	cls := self @env0:class.
	"Only a PYTHON class declares one: a built-in module's class and the class
	importlib compiles a .py into never do, and they are the hot path."
	cls ___grailIsPythonClass___ ifFalse: [^ nil].
	raw := self ___classAttrOverlayLookup___: cls name: aSym.
	(self ___isDataDescriptorValue___: raw) ifTrue: [^ self ___descriptorGet___: raw].
	meta := cls @env0:class.
	((meta @env0:whichClassIncludesSelector: aSym environmentId: 1) @env0:notNil
		and: [(meta @env0:whichClassIncludesSelector: aSetter environmentId: 1) @env0:notNil])
			ifTrue: [
				raw := cls @env0:perform: aSym env: 1.
				(self ___isDataDescriptorValue___: raw) ifTrue: [^ self ___descriptorGet___: raw]].
	owner := cls @env0:whichClassIncludesSelector: aSym environmentId: 1.
	(owner @env0:notNil
		and: [(owner @env0:class @env0:includesSelector: #'___grailOwnPropertyNames___'
				environmentId: 1)
			and: [(owner ___grailOwnPropertyNames___) @env0:includes: aSym]])
				ifTrue: [^ self @env0:perform: aSym env: 1].
	walker := cls.
	[walker == nil or: [walker == module]] @env0:whileFalse: [
		(walker ___respondsTo___: #___dynInstVars___) ifTrue: [
			holder := walker @env0:perform: #___dynInstVars___ env: 1.
			holder == nil ifFalse: [
				raw := holder @env0:dynamicInstVarAt: aSym.
				(self ___isDataDescriptorValue___: raw) ifTrue: [^ self ___descriptorGet___: raw]]].
		walker := walker @env0:superClass].
	^ nil

]

{ #category : 'Grail-Attribute Access' }
module >> ___clearWrappedGlobal___: aSym [
	"Drop the cached BoundMethod a lazy wrap left in the dynamic slot, so a
	delete is not undone by the wrap the last read stored there."

	(self @env0:dynamicInstVarAt: aSym) @env0:isNil ifFalse: [
		self @env0:removeDynamicInstVar: aSym]

]

{ #category : 'Grail-Attribute Access' }
module >> ___dataGlobalAt___: aSym [
	"The value Python reads for a data attribute this module keeps as a
	DICTIONARY ENTRY, for a Smalltalk accessor to answer -- raising the entry's
	own KeyNotFound when Python would find nothing either.  See
	___dataGlobalAt___:otherwise:."

	^ self ___dataGlobalAt___: aSym otherwise: [self @env0:at: aSym]

]

{ #category : 'Grail-Attribute Access' }
module >> ___dataGlobalAt___: aSym otherwise: aBlock [
	"A module written in Smalltalk (sys above all) keeps its data attributes as
	dictionary entries behind one-line accessors, but a PYTHON assignment
	``sys.argv = new'' stores a dynamic instVar, which Python's read probes
	first (___globalAt___:otherwise:) and which therefore SHADOWS the entry.
	An accessor that read the entry alone answered the value Python had
	replaced -- or, after ``del sys.argv'' (which removes the entry), raised
	KeyNotFound while Python read the new list back fine (issue #1933).

	So read what Python reads: the instVar when there is one, else the entry.
	A tombstone needs no check here: ``del'' removes both stores, and an
	assignment, which is the only way back, clears it.

	None is nil, so an instVar holding None reads as absent and the entry
	answers -- as it does for Python's own read, which makes the same probe."

	| val |
	val := self @env0:dynamicInstVarAt: aSym.
	val == nil ifFalse: [^ val].
	^ self @env0:at: aSym ifAbsent: aBlock

]

{ #category : 'Grail-Attribute Access' }
module >> ___dataGlobalAt___: aSym put: aValue [
	"Store a data attribute from SMALLTALK so that Python reads it too: into the
	entry, dropping any instVar a Python assignment left SHADOWING it.  Writing
	the entry alone was invisible to Python under such a shadow, so a program
	that had assigned sys.argv kept its own argv when importlib installed the
	next program's (sys class >> ___setArgv___:).  Like a Python store, it
	revives a name ``del'' removed.  See ___dataGlobalAt___:otherwise:."

	self ___unmarkGlobalDeleted___: aSym.
	(self @env0:dynamicInstVarAt: aSym) == nil
		ifFalse: [self @env0:removeDynamicInstVar: aSym].
	^ self @env0:at: aSym put: aValue

]

{ #category : 'Grail-Annotations' }
module >> ___deleteAnnotations___ [
	"``del mod.__annotations__'', as module_set_annotations has it for a delete:
	the dict goes, and so does __annotate__, which then reads None -- an
	AttributeError when there was no dict, so a second del raises."

	(self @env0:dynamicInstVarAt: #'__annotations__') == nil ifTrue: [
		^ AttributeError ___signal___: '__annotations__'].
	self @env0:removeDynamicInstVar: #'__annotations__'.
	self ___removeAnnotationGlobal___: #'__annotate__'.
	^ None

]

{ #category : 'Grail-Attribute Access' }
module >> ___deletedGlobals___ [
	"The names ``del m.x'' has removed from this module although a class
	METHOD still answers them -- a set, or nil when nothing was deleted.

	Held in SessionTemps, keyed by module identity, because a Grail module is
	a PERSISTENT object: unfiling the method or recording the deletion on the
	module itself would outlive the program that did it, while CPython's del
	touches one process's module and nothing else."

	| reg |
	reg := SessionTemps @env0:current @env0:at: #'GrailDeletedGlobals' otherwise: nil.
	reg @env0:isNil ifTrue: [^ nil].
	^ reg @env0:at: self otherwise: nil

]

{ #category : 'Grail-Attribute Access' }
module >> ___deleteGlobal___: aSym [
	"``del name'' at this module's scope, or in a function that declares the
	name global: CPython's DELETE_NAME and DELETE_GLOBAL, which raise NameError
	when the module binds no such name -- its builtins do not count
	(Python/bytecodes.c:1536-1553, 1683-1695)."

	(self ___bindsGlobal___: aSym) ifFalse: [^ NameError @env0:___signalUndefined___: aSym].
	self @env0:___globalStoreIsSessionLocal___ ifFalse: [
		importlib @env0:___noteEditOf___: self global: aSym value: nil removed: true].
	self @env0:removeDynamicInstVar: aSym.
	"...and when the name is one of the module's own top-level defs, its METHOD
	still answers it once the slot is empty, so the def would come back: for a
	bare call after ``del f'' (#2362), for ``global f; del f'' in a function,
	which did nothing at all (#2390), and for a call above ``def f'' after
	``f = ...; del f'' (#2411).  ___unbindDeletedDef___: makes it unbound."
	self @env0:___unbindDeletedDef___: aSym

]

{ #category : 'Grail-Attribute Access' }
module >> ___deleteOwnDef___: aSym [
	"``del name'' in this module's own body, for the one top-level def the body
	gives that name (DeleteAst >> ___deletesOwnTopLevelDef___:).  The def is a
	METHOD of the module's generated class and the def statement stored
	nothing, so the slot removal every other delete does found nothing to
	remove: the name stayed in globals(), dir() and vars().

	NOT unfiled: a function handle is a BoundMethod holding the module and the
	SELECTOR, so a handle the body took before the del -- typing's
	``copyreg.pickle(ParamSpecArgs, _pickle_psargs)'' -- would stop working,
	where CPython's function object outlives its name.

	In a module built FRESH -- a script, an import, a deploy's body run --
	___deleteGlobal___: stores a GrailUnboundDef in the slot
	(module >> ___unbindDeletedDef___:), so a compiled bare CALL of the name
	raises NameError, or calls the builtin of that name, as CPython's does
	(#2362).  In a COMMITTED module re-running its body -- an app's
	``__main__'' under gemdb (on its first run too), a deployed module
	rebuilt in place -- no marker is stored, because a run there must not
	write the shared module for a delete; such a module keeps one
	divergence: the bare call still reaches the method, the same send a
	handle makes.

	The name is also TOMBSTONED, like ``del m.x'' (___markGlobalDeleted___:),
	in every module, so every read through ___globalAt___:otherwise: and every
	enumeration treats it as gone wherever the marker is not stored.

	The tombstone is session-local, and a DEPLOYED module runs its body once,
	at deploy; so the deletion is also recorded, committed, for every session
	that binds the module (importlib >> ___recordBodyDeletedDef___:of:).
	Deleting it again is a NameError, as any unbound name's is
	(___deleteGlobal___:)."

	self ___deleteGlobal___: aSym.
	self ___markGlobalDeleted___: aSym.
	importlib @env0:___recordBodyDeletedDef___: aSym of: self

]

{ #category : 'Grail-Attribute Access' }
module >> ___functionHandleFor___: aSym [
	"The BoundMethod an attribute read of the module function aSym answers --
	the ONE place both resolution chains (object >> ___pyAttrLoad___: for
	``m.f'', ___globalAt___:otherwise: for a bare-name read) mint it.  Cached
	in the slot, so it has the stable identity CPython gives module functions,
	only when that store writes nothing committed; otherwise BoundMethod's
	per-session intern is the answer (___mayCacheFunctionHandles___).

	Also the miss path of a METHOD's read of a same-module function (NameAst
	>> ___emitIRModuleFunctionReadOn___:), so on a deployed module it runs on
	every such call whose handle the body never cached: the intern is asked
	directly there, a module being a receiver it always interns
	(BoundMethod class >> ___internsReceiver___:)."

	| fn |
	self ___mayCacheFunctionHandles___ ifFalse: [
		^ BoundMethod ___internedFor___: self selector: aSym].
	fn := BoundMethod receiver: self selector: aSym.
	self @env0:dynamicInstVarAt: aSym put: fn.
	^ fn

]

{ #category : 'Grail-Attribute Access' }
module >> ___globalAt___: aSym otherwise: aBlock [
	"Resolve a module-global binding; evaluate aBlock when absent.  The
	single resolution chain behind bare-name reads (___moduleAttrLoad___:,
	which raises NameError) and the globals() live view (PyModuleDict,
	which raises KeyError / returns a default).  Probes dynamic-instVar
	storage first (canonical home for user globals and rebound names); if
	absent, lazy-wraps a class method as a BoundMethod (handles top-level
	defs without pre-storing a handle at def time, which would block
	rebinding detection in CallAst's bare-call dispatch); finally falls
	back to the legacy SymbolDictionary slot (built-in module data
	attributes)."

	| val s sym1 sym2 sym3 symVA cls owner |
	"A DELETED name stays deleted, even when a METHOD would answer it.  A
	module keeps its globals in three places -- dynamic instVars, dictionary
	entries and lazily-wrapped class methods -- and only the first two can be
	removed.  ``del sys.stdout'' therefore answered None and left stdout
	exactly where it was, because sys is written in Smalltalk and its stdout
	is a method; the caller was told the delete worked.  A tombstone is the
	only way a method-backed name can be made absent without unfiling a method
	every session shares."
	val := self @env0:dynamicInstVarAt: aSym.
	"A top-level def whose statement has not run (#2166) is not bound: its slot
	holds a GrailUnboundDef, and the read goes where an unbound name's goes --
	the builtin of that name, or NameError, for a bare name; KeyError for
	globals().  One send (___isGrailUnboundDef___), on a slot HIT only."
	val == nil ifFalse: [
		val @env0:___isGrailUnboundDef___ ifTrue: [^ aBlock @env0:value].
		^ val].
	"A DELETED name stays deleted, even when a METHOD would answer it.  A
	module keeps its globals in three places -- dynamic instVars, dictionary
	entries and lazily-wrapped class methods -- and only the first two can be
	removed.  ``del sys.stdout'' therefore answered None and left stdout
	exactly where it was, because sys is written in Smalltalk and its stdout
	is a method; the caller was told the delete worked.  A tombstone is the
	only way a method-backed name can be made absent without unfiling a method
	every session shares.

	CHECKED AFTER the dynamic-instVar probe, not before, and that ordering is
	what makes a later assignment revive the name: ``m.x = v'' stores a
	dynamic instVar, which is found above and never reaches the tombstone.  No
	store hook is needed, and none can be forgotten."
	(self ___isDeletedGlobal___: aSym) ifTrue: [^ aBlock @env0:value].
	"``__annotations__'' is no global until something READS it as an attribute:
	CPython's module type computes it from __annotate__ and only then caches it
	in the namespace, so before that a bare name -- in module code or in a
	function -- is a NameError (test_grammar test_var_annot_in_module).  The
	accessor below serves ``mod.__annotations__'', which ___pyAttrLoad___:
	still performs, and the dict it caches is the dynamic instVar found above;
	so is the one a ``from __future__ import annotations'' module stores."
	aSym == #'__annotations__' ifTrue: [^ aBlock @env0:value].
	"``__annotate__'' likewise (#2923): the module type's getset answers None
	for a module that stores none -- a PEP 563 module, or one with no
	annotations -- but that None is no namespace entry, so
	``vars(mod).get('__annotate__', d)'' is d and a bare name is a NameError,
	as in CPython.  The accessor below answered it, so the name read as bound to
	None.  A PEP 649 module's own annotate function is the dynamic instVar found
	above; ``mod.__annotate__'' still reaches the accessor through
	___pyAttrLoad___:."
	aSym == #'__annotate__' ifTrue: [^ aBlock @env0:value].
	"``__class__'' is an ATTRIBUTE of every module object -- ``m.__class__''
	is the module type -- and never a GLOBAL: ``def f(): return __class__'' at
	module level is a NameError in CPython, and so is ``globals()
	['__class__']''.  The unary probe below found the env-1 ``__class__''
	every object answers and handed the module's type back as the global's
	value.  A module that BINDS the name stores a dynamic instVar, found at the
	top, so only the inherited accessor is excluded."
	aSym == #'__class__' ifTrue: [^ aBlock @env0:value].
	cls := self @env0:class.
	s := aSym @env0:asString.
	"Value-attribute accessors (the ``__name__'' / ``__doc__'' / …
	dunders — getter+setter pairs) must be PERFORMED to yield their
	value BEFORE the fixed-arity probes below.  Otherwise the ``sym1''
	(``<name>:'') probe matches the paired SETTER and wraps it as a
	BoundMethod, shadowing the real value — so a bare module-scope
	``__name__'' read returned a BoundMethod instead of the module's
	name string.  Discriminate by category: ``Grail-Accessors'' is a
	value attribute, and so is every other unary method of a module's own
	class that the attribute read performs (___readAnswersValueOf___:in:);
	top-level Python defs live in ``Grail-Methods'' and are still wrapped
	(as first-class functions) by the unary branch further down."
	owner := cls @env0:whichClassIncludesSelector: aSym environmentId: 1.
	(owner notNil and: [self ___readAnswersValueOf___: aSym in: owner])
		ifTrue: [^ self @env0:perform: aSym env: 1].
	"Lazy-wrap a top-level def as BoundMethod.  The def itself
	compiled as a real env-1 method on the module class; this is
	the first read that turns it into a first-class function value."
	symVA := ('_' @env0:, s @env0:, ':kw:') @env0:asSymbol.
	"Module functions are first-class attributes with STABLE identity in
	CPython (g.dispatch(int) is g_int), and callers may compare with
	``is'' -- but caching the handle in the slot must not WRITE A COMMITTED
	MODULE (issue #851).  See ___functionHandleFor___: and
	___mayCacheFunctionHandles___."
	((cls @env0:whichClassIncludesSelector: symVA environmentId: 1) notNil) ifTrue: [
		^ self ___functionHandleFor___: aSym
	].
	"Try the fast-path fixed-arity selectors first (1..3 args), then
	walk to higher arities until we either find one or exhaust the
	candidate range.  Without the > 3 check, a top-level def with
	four or more simple-positional params (e.g. flask.cli's
	``def run_command(info, host, port, reload, debugger, ...)'' —
	9 args) wasn't picked up, leaving the module read to fall
	through to the NameError branch even though the method exists.
	Cap at 16 args — beyond that we'd hit the varargs form anyway."
	sym1 := (s @env0:, ':') @env0:asSymbol.
	sym2 := (s @env0:, ':_:') @env0:asSymbol.
	sym3 := (s @env0:, ':_:_:') @env0:asSymbol.
	(((cls @env0:whichClassIncludesSelector: sym1 environmentId: 1) notNil)
		or: [(cls @env0:whichClassIncludesSelector: sym2 environmentId: 1) notNil
		or: [(cls @env0:whichClassIncludesSelector: sym3 environmentId: 1) notNil]]) ifTrue: [
		^ self ___functionHandleFor___: aSym
	].
	"Higher-arity fixed selectors (4..16 args).  Selector shape is
	``name:'' followed by ``_:'' repeated (arity - 1) times."
	4 to: 16 do: [:arity |
		| candidate |
		candidate := s @env0:asString @env0:, ':'.
		2 to: arity do: [:_ | candidate := candidate @env0:, '_:'].
		(cls @env0:whichClassIncludesSelector: candidate @env0:asSymbol environmentId: 1) notNil ifTrue: [
			^ self ___functionHandleFor___: aSym
		].
	].
	"Unary class method.  Two sub-cases:
	  * Defined on the ``module'' superclass — a dunder accessor like
	    ``__name__'' that reads from the SymbolDictionary slot.  Perform
	    directly to return the stored value.
	  * Defined on a subclass — a 0-arg top-level def (Python
	    ``def foo(): ...'' compiles to a unary Smalltalk selector).
	    Wrap as BoundMethod so the bare name is a first-class function
	    reference, NOT an auto-invocation.  Without this branch a
	    generator-function reference like ``func = _my_cm_impl''
	    would auto-call the generator and lose the function handle."
	owner := cls @env0:whichClassIncludesSelector: aSym environmentId: 1.
	"Through ___functionHandleFor___: like every other arity, so a 0-arg
	function's handle is cached as theirs are: a fresh BoundMethod per read gave
	it no stable identity, and an attribute set on it in the module body
	(``f.tag = ...'') was gone in every session that bound the deployed module."
	owner notNil ifTrue: [
		owner == module
			ifTrue: [^ self @env0:perform: aSym env: 1]
			ifFalse: [^ self ___functionHandleFor___: aSym]
	].
	"Legacy SymbolDictionary fallback for built-in modules that
	store some attrs in the dict slot."
	(self @env0:includesKey: aSym) ifTrue: [^ self @env0:at: aSym].
	"``__builtins__'' -- the builtins namespace every module resolves free
	names against.  CPython's import machinery writes it into each module's
	globals, so a bare ``__builtins__'' resolves and ``mod.__dict__
	['__builtins__']'' reads; for an imported (non-__main__) module the value
	is the builtins module's DICT, not the module (test_funcattrs
	test___builtins__ picks between the two on __name__).

	A FALLBACK, NOT THE PRIMARY MECHANISM.  importlib class >>
	___stampBuiltinsOn___: writes the name into each module's namespace at
	registration, so it is normally a real entry and dir()/vars()/iteration see
	it as in CPython.  This branch covers what the stamp cannot reach: the
	bootstrap modules that register BEFORE the builtins module exists (a
	one-time sweep catches those up, but this makes the read correct even
	before it runs) and the launcher's own script module, which is created
	outside the import machinery.  Answering here means a read never depends on
	the stamp having run.  The cost is one memoised PyModuleDict lookup on a
	miss, and a miss is already the expensive path.

	LAST, after every other branch, so it is only a FALLBACK: a module that
	binds ``__builtins__'' itself -- which is how a sandbox restricts one --
	stores a dynamic instVar, and that is found at the top of this method and
	wins.  Here the name is unbound, and the answer is the real namespace."
	aSym == #'__builtins__' ifTrue: [
		| view |
		view := (Python @env0:at: #'PyModuleDict')
			@env0:___forModuleNamed___: 'builtins'.
		view isNil ifFalse: [^ view]].
	^ aBlock @env0:value

]

{ #category : 'Grail-Attribute Access' }
module >> ___globalNames___ [
	"Ordered key list for the module's global namespace (the globals()
	live view -- PyModuleDict).  Union of the three stores the
	___globalAt___:otherwise: chain reads, deduplicated, as Strings:
	  1. legacy SymbolDictionary slot entries (built-in module data
	     attributes, __doc__),
	  2. dynamic instVars in declaration order (user globals -- the
	     insertion-ordered common case),
	  3. the module class's OWN top-level defs ('Grail-Methods'
	     category) not yet lazily wrapped into a dynamic slot, so
	     ``'myfunc' in globals()'' is true before the first bare read.
	Internal ``___...___'' selectors are excluded."

	| names seen add defs |
	names := OrderedCollection @env0:new.
	defs := Set @env0:new.
	seen := Set @env0:new.
	add := [:nm |
		(seen @env0:includes: nm) ifFalse: [
			seen @env0:add: nm.
			names @env0:add: nm]].
	self @env0:keysDo: [:k | add @env0:value: k @env0:asString].
	"A def whose statement has not run is no name yet (GrailUnboundDef), in
	either home: its marked slot here, nor its method below."
	(self @env0:dynamicInstanceVariables) @env0:do: [:k |
		(self ___isUnboundDef___: k) ifFalse: [add @env0:value: k @env0:asString]].
	"Only a module's OWN generated class holds its top-level defs.  A bare
	``types.ModuleType(name)'' is an instance of ``module'' itself, and a
	ModuleType subclass a program defined holds that class's METHODS -- in
	neither case are they namespace entries (CPython: vars(ModuleType('m')) is
	__name__, __doc__, __package__, __loader__, __spec__), and listing them
	put ``update'', ``__repr__'' and the rest into runpy's run_path globals."
	self ___grailHasNoOwnDefs___ ifTrue: [^ self ___withCreationNamesFirst___: names].
	self ___unstoredNamesDo___: [:nm | add @env0:value: nm].
	(self @env0:class @env0:selectorsForEnvironment: 1) @env0:do: [:sel |
		| s skip |
		s := sel @env0:asString.
		"THE SAME CATEGORY RULE AS __dir__, which EXCLUDES the two artifact
		categories rather than REQUIRING 'Grail-Methods'.

		Requiring it was too narrow by exactly the modules written in
		Smalltalk: sys's functions (exit, exc_info, _getframe, ...) are
		hand-written in a .gs file under their own categories, so they were
		reported by dir(sys) and by getattr, and NOT by vars(sys) /
		sys.__dict__ / globals().  CPython's invariant is that those agree --
		test_builtin test_vars asserts ``set(vars(sys)) == set(dir(sys))'' --
		and 32 of sys's 82 names were missing from one side.

		Worse than missing: PyModuleDict's __contains__ answers from the
		attribute chain rather than from this list, so ``'exit' in vars(sys)''
		was TRUE while ``'exit' in set(vars(sys))'' was False.  A membership
		test and an enumeration of the same mapping disagreed.

		Nothing changes for a module written in PYTHON: its top-level defs all
		compile into 'Grail-Methods', which neither rule excludes."
		"The tombstone holds the PYTHON name, so the test uses it: a one-argument
		def is ``f:'' and its forwarder ``_f:kw:'', and neither IS #f.  A
		selector no read resolves (a Smalltalk helper's ``_kwAt:in:'') is no
		name at all: ___isPythonNameSelector___:."
		skip := (self ___isPythonNameSelector___: sel) @env0:not
			@env0:or: [(self ___isGrailInternalSelector___: s)
			@env0:or: [(self ___isDeletedGlobal___: (self ___pythonNameOfSelector___: sel) @env0:asSymbol)
			@env0:or: [(self ___isAbsentAccessor___: sel)
			@env0:or: [self ___isUnboundDef___: (self ___pythonNameOfSelector___: sel) @env0:asSymbol]]]].
		skip ifFalse: [
			| cat |
			cat := self @env0:class @env0:categoryOfSelector: sel environmentId: 1.
			skip := (cat @env0:= #'Grail-Module Body')
				@env0:or: [cat @env0:= #'Grail-Initialization'].
			"A module written in Smalltalk that implements dir() for itself
			(builtins does) has a ``__dir__'' method, and that is protocol, not
			a global: CPython's builtins.__dict__ has no such key.  A Python
			module's own ``def __dir__()'' compiles into 'Grail-Methods' and
			stays."
			(sel == #'__dir__' and: [cat @env0:~= #'Grail-Methods'])
				ifTrue: [skip := true]].
		skip ifFalse: [
			"A varargs def / forwarder compiles to ``_<name>:kw:'', whose leading
			underscore is not part of the Python name (test_operator's
			test___all__) -- ___pythonNameOfSelector___: has the rule."
			defs @env0:add: (self ___pythonNameOfSelector___: sel).
			add @env0:value: (self ___pythonNameOfSelector___: sel)]].
	^ self ___withCreationNamesFirst___: (self ___inBindingOrder___: names defs: defs)

]

{ #category : 'Grail-Attribute Access' }
module >> ___grailBoundSuper___ [
	"This module's own binding of ``super'', wherever it holds it, or nil while
	it has none -- the probe a zero-argument ``super()'' asks in a module whose
	BODY binds the name (CallAst >> ___superModuleBindingIsProbed___).

	CPython reads the global when the call runs, so a method calling
	``super()'' above a ``class super:'' still gets the builtin until that
	statement has run, and gets it again after ``del super'' (#2375).  So the
	question is a run-time one, asked through the full module read rather than
	___grailShadowedSuper___'s single slot: a binding the body made may live
	anywhere the module keeps one.  The builtin itself bound under the name is
	no shadow, as CPython's LOAD_SUPER_ATTR treats it.  Only such a module asks
	this, so the ordinary super() keeps the cheap probe."

	| v |
	v := self ___globalAt___: #'super' otherwise: [nil].
	^ v == Super ifTrue: [nil] ifFalse: [v]

]

{ #category : 'Grail-Python-Protocol' }
module >> ___grailHasNoOwnDefs___ [
	"True when this module's class holds no top-level defs of its own: a bare
	``types.ModuleType(name)'' (an instance of ``module'' itself), or an
	instance of a ModuleType subclass a program defined, whose methods are
	that class's, not namespace entries.  Such a module's namespace is only
	what was stored in it -- see ___globalNames___ and PyModuleDict >>
	___moduleValueAt___:ifAbsent:, which must agree."

	^ self @env0:___isBareModule___
		or: [self @env0:class @env0:includesSelector: #'___pyDefinedClass___' environmentId: 1]

]

{ #category : 'Grail-Attribute Access' }
module >> ___grailShadowedSuper___ [
	"The module attribute ``super'' if this module has one, else nil -- the
	RUNTIME half of ``does the program bind the name super''.

	CPython does not treat ``super()'' as a syntactic form: the compiler emits
	an ordinary LOAD of the name, so whatever the module currently binds wins.
	Grail rewrites ``super()'' at codegen time, so it needs to ask.  The
	question is split in two, by WHEN the binding can be seen:

	  * STATICALLY, from a ``class super:'' or ``super = ...'' in the module
	    body -- CallAst >> ___superNameIsShadowed___, which suppresses the
	    rewrite entirely and costs nothing at run time.
	  * At RUN TIME, from a name set on the module after it was compiled
	    (``unittest.mock.patch(f'{__name__}.super', MySuper)'', which is
	    test_super's test_shadowed_dynamic and test_shadowed_dynamic_two_arg).
	    That is this method.

	Deliberately ONLY the dynamic-instVar slot, not the full
	___globalAt___:otherwise: chain.  A runtime setattr on a module lands in
	that slot and nowhere else, so one probe is the whole answer -- whereas the
	full chain's MISS path (accessor-category test, several
	whichClassIncludesSelector: probes, the legacy SymbolDictionary) is the
	expensive one, and a miss is the case EVERY ordinary super() call in the
	corpus takes.  Anything the full chain would find that this does not is
	static by construction, and therefore already the static half's job."

	^ self @env0:dynamicInstVarAt: #'super'

]

{ #category : 'Grail-Attribute Access' }
module >> ___hasMethodBackedGlobal___: aSym [
	"Whether a class METHOD would answer aSym -- the third home, the one no
	store can remove."

	| cls s |
	cls := self @env0:class.
	s := aSym @env0:asString.
	(cls @env0:whichClassIncludesSelector: aSym environmentId: 1) @env0:notNil
		ifTrue: [^ true].
	((cls @env0:whichClassIncludesSelector: ('_' @env0:, s @env0:, ':kw:') @env0:asSymbol
		environmentId: 1) @env0:notNil) ifTrue: [^ true].
	^ (cls @env0:whichClassIncludesSelector: (s @env0:, ':') @env0:asSymbol
		environmentId: 1) @env0:notNil

]

{ #category : 'Grail-Attribute Access' }
module >> ___inBindingOrder___: names defs: defNames [
	"names, the module's global names as Strings, with each of defNames where its
	def statement stands among the others (#2379).  The module stores every other
	name, in the order the body bound them, and that order is kept: a def comes
	before the first of them that the source binds after it
	(ModuleAst >> ___bindingOrder___)."

	| order place defs out next |
	order := self @env0:class ___bindingOrder___.
	(order isNil or: [defNames @env0:isEmpty]) ifTrue: [^ names].
	place := IdentityKeyValueDictionary @env0:new.
	order @env0:doWithIndex: [:sym :i | place @env0:at: sym put: i].
	defs := (defNames @env0:select: [:nm |
		(place @env0:at: nm @env0:asSymbol otherwise: nil) ~~ nil])
			@env0:asSortedCollection: [:a :b |
				(place @env0:at: a @env0:asSymbol) @env0:<= (place @env0:at: b @env0:asSymbol)].
	defs := Array @env0:withAll: defs.
	out := OrderedCollection @env0:new.
	next := 1.
	names @env0:do: [:nm | | i |
		(defs @env0:includes: nm) ifFalse: [
			i := place @env0:at: nm @env0:asSymbol otherwise: nil.
			i == nil ifFalse: [
				[next @env0:<= defs @env0:size
					and: [(place @env0:at: (defs @env0:at: next) @env0:asSymbol) @env0:< i]] @env0:whileTrue: [
						out @env0:add: (defs @env0:at: next).
						next := next @env0:+ 1]].
			out @env0:add: nm]].
	next @env0:to: defs @env0:size do: [:k | out @env0:add: (defs @env0:at: k)].
	^ out

]

{ #category : 'Grail-Initialization' }
module >> ___initFrom___: positional kw: keywords [
	"In-place init from positional + keyword args -- the route Grail uses for
	a subclass that does NOT override __init__.  six's
	``Module_six_moves_urllib'' is exactly that shape, and without this it
	inherited dict's ___initFrom___:kw:, which reads positional[1] as a
	MAPPING and so read the module's NAME as a sequence of (key, value)
	pairs.

	CPython's signature is ``module(name, doc=None)'', verified against
	3.14: both arguments may be passed by keyword, three positionals raise
	``module() takes at most 2 arguments (3 given)'', and no name at all
	raises ``module() missing required argument 'name' (pos 1)''."

	| name doc |
	(positional @env0:size @env0:> 2) ifTrue: [
		^ TypeError ___signal___: ('module() takes at most 2 arguments ('
			@env0:, positional @env0:size @env0:printString @env0:, ' given)')].
	name := positional @env0:isEmpty
		ifTrue: [nil]
		ifFalse: [positional @env0:at: 1].
	doc := (positional @env0:size @env0:>= 2)
		ifTrue: [positional @env0:at: 2]
		ifFalse: [None].
	keywords @env0:ifNotNil: [
		keywords @env0:keysAndValuesDo: [:k :v |
			(k @env0:asString @env0:= 'name') ifTrue: [name := v].
			(k @env0:asString @env0:= 'doc') ifTrue: [doc := v]]].
	name == nil ifTrue: [
		^ TypeError ___signal___:
			'module() missing required argument ''name'' (pos 1)'].
	self ___initName___: name doc: doc.
	^ self

]

{ #category : 'Grail-Initialization' }
module >> ___initName___: aName doc: aDoc [
	"What CPython's module.__init__ sets on a module made by
	``types.ModuleType(name, doc=None)'': __name__ and __doc__, and
	__package__, __loader__ and __spec__ as None -- the five entries of
	vars(ModuleType('m')).  The last three were missing, and runpy reads them
	back off the namespace it builds that way.  One helper for every creation
	route (class-side __new__:, __new__:_:, _new:kw:; instance-side __init__:,
	__init__:_:, ___initFrom___:kw:)."

	self @env0:at: #__name__ put: aName.
	self @env0:at: #__doc__ put: aDoc.
	self @env0:at: #__package__ put: None.
	self @env0:at: #__loader__ put: None.
	self @env0:at: #__spec__ put: None

]

{ #category : 'Grail-Attribute Access' }
module >> ___isAbsentAccessor___: aSym [
	"Whether aSym is an accessor that DELIBERATELY reports no such attribute.

	``__cached__'' is implemented as a method that signals AttributeError for
	a module with no entry of its own -- a native module or a bare
	types.ModuleType, which have no __cached__ in CPython either; a module
	built from source has an entry (module >> __cached__).  Being a method,
	it appears in ``class selectorsForEnvironment: 1'', so the __dir__ and
	___globalNames___ sweeps reported a name that getattr refuses: dir()
	listed it, ``in'' said
	true, and reading it raised.  PyModuleDict >> ___moduleKeys___ unions
	__dir__ into its key list and keysAndValuesDo: READS each key, so the
	whole namespace view became untraversable -- ``dict(m.__dict__)'' and
	``exec(src, m.__dict__)'' both died on an otherwise healthy module.

	Only a module whose class is ``module'' itself showed it.  One loaded from
	a path gets a generated class whose env-1 selectors are its own globals,
	which is why this hid until a bare types.ModuleType was built.

	A NAMESPACE ENTRY STILL WINS, exactly as in the accessor: a module body may
	assign ``__cached__ = ...'' itself and CPython reads that back, so this is
	a default and not a veto.  Mirrors module >> __cached__ deliberately; the
	two must agree or the same disagreement returns."

	aSym @env0:== #'__cached__' ifFalse: [^ false].
	^ (self @env0:includesKey: #'__cached__') @env0:not

]

{ #category : 'Grail-Annotations' }
module >> ___isAnnotationAttribute___: aName [
	"Is aName one of the PEP 649 pair the module type serves through getsets
	rather than as ordinary namespace entries?"

	^ aName @env0:asString @env0:= '__annotate__'
		or: [aName @env0:asString @env0:= '__annotations__']

]

{ #category : 'Grail-Attribute Access' }
module >> ___isBuiltinsModule___ [
	"Whether this module is ``builtins'' -- the one module whose namespace
	___builtinNamespaceNames___ describes."

	^ [self @env0:== ((Python @env0:at: #builtins) @env1:instance)]
		@env0:on: AbstractException do: [:ex | ex @env0:return: false]

]

{ #category : 'Grail-Attribute Access' }
module >> ___isDeletedGlobal___: aSym [
	"Whether aSym has been deleted from this module.  Read on EVERY global
	resolution, so it answers nil-fast when nothing was ever deleted."

	| set |
	set := self ___deletedGlobals___.
	set @env0:isNil ifTrue: [^ false].
	^ set @env0:includes: aSym

]

{ #category : 'Grail-Attribute Access' }
module >> ___isFunctionCategory___: aCategory [
	"Is a module's unary method filed under aCategory a FUNCTION -- read as a
	function object, as ``time.time'' is -- rather than a value the read
	performs, as ``math.pi'' is?  A Python def compiles into 'Grail-Methods';
	a module written in Smalltalk files its functions under the others, and a C
	extension's are 'Grail-C Extension': ``vars(ext)['f']'' called f, and
	vars(ext).items() every function of the module.

	THE ONE LIST for both of a module's lookups: the attribute read
	(Object >> ___pyAttrLoad___:) and the namespace read behind globals(),
	vars() and bare names (___globalAt___:otherwise:).  They kept rules of
	their own, which disagreed for every value filed outside
	'Grail-Accessors': the namespace read wrapped math.pi, os.environ and
	datetime.date as functions and cached the wrapper in the slot the
	attribute read checks first, so after ``vars(os)'' os.environ was a
	function for the rest of the session.

	Compared as Strings so a Symbol or String category matches either way."

	^ #('Grail-Methods' 'Grail-Built-in Functions' 'Grail-Wall clock'
		'Grail-Monotonic' 'Grail-Formatting' 'Grail-Calendar' 'Grail-Recording'
		'Grail-TLS' 'Grail-C Extension') @env0:includes: aCategory @env0:asString

]

{ #category : 'Grail-Attribute Access' }
module >> ___isGrailInternalSelector___: aSelectorString [
	"Whether a selector is Grail MACHINERY rather than a Python name, for the
	two enumerations -- __dir__ and ___globalNames___ -- that must agree.

	Three leading underscores was the whole test, and it is one underscore too
	greedy.  Grail's internal names are ``___name___'': three leading AND
	three trailing.  A varargs Python builtin compiles to ``_<name>:kw:'', so
	a Python DUNDER builtin becomes ``___import__:kw:'' /
	``___build_class__:kw:'' -- three leading and only TWO trailing, which the
	old test could not tell apart from machinery.

	Both were therefore missing from builtins.__dict__ while dir(builtins)
	listed them, because dir() for that module answers the curated
	___builtinNamespaceNames___ spec instead.  The cost is not cosmetic: an
	exec() handed a COPY of builtins as its ``__builtins__'' got a copy with
	no __build_class__ and no __import__ in it, so class definitions and
	imports were forbidden in code CPython runs fine.

	Requiring the trailing ``___'' separates the two cleanly:
	___pyAttrLoad___: is machinery, ___import__:kw: is __import__."

	| base i |
	(aSelectorString @env0:size @env0:>= 3) ifFalse: [^ false].
	(aSelectorString @env0:copyFrom: 1 to: 3) @env0:= '___' ifFalse: [^ false].
	base := aSelectorString.
	i := base @env0:indexOf: $:.
	i @env0:== 0 ifFalse: [base := base @env0:copyFrom: 1 to: i @env0:- 1].
	"A base ending in exactly two underscores, with three at the front, is a
	Python dunder that picked up the varargs prefix -- not machinery."
	(base @env0:size @env0:>= 5) ifTrue: [
		| endsTwo endsThree pyName |
		endsTwo := (base @env0:copyFrom: base @env0:size @env0:- 1 to: base @env0:size) @env0:= '__'.
		endsThree := (base @env0:copyFrom: base @env0:size @env0:- 2 to: base @env0:size) @env0:= '___'.
		(endsTwo @env0:and: [endsThree @env0:not]) ifTrue: [
			"IT STILL HAS TO BE A NAME PYTHON HAS.  The shape alone is not
			enough: ``___reload__:kw:'' is Grail's own helper behind
			importlib.reload, spelled like a dunder and belonging to no Python
			namespace, and admitting it put ``__reload__'' into
			dir(builtins).  ___builtinNamespaceNames___ is the spec of what
			CPython's builtins hold, so it is the thing to ask -- and asking
			it means a future Grail-private dunder needs no maintenance here.

			Only for the BUILTINS module: that spec says nothing about any
			other module's namespace, so elsewhere the shape stands on its
			own."
			pyName := base @env0:copyFrom: 2 to: base @env0:size.
			self ___isBuiltinsModule___ ifFalse: [^ false].
			^ (((Python @env0:at: #builtins) @env0:___builtinNamespaceNames___)
					@env0:includes: pyName @env0:asSymbol) @env0:not]].
	^ true

]

{ #category : 'Grail-Printing' }
module >> ___isNamespaceLoader___: aLoader [
	"Is aLoader a namespace package's loader -- CPython's ``isinstance(loader,
	_bootstrap_external.NamespaceLoader)'' in _module_repr_from_spec?  Grail's
	NamespaceLoader is importlib.machinery's, and like CPython's check (which is
	skipped while _bootstrap_external is None) this does not import anything:
	a module that machinery has not been imported for cannot have one."

	| machinery cls |
	machinery := importlib modules @env0:at: 'importlib.machinery' ifAbsent: [nil].
	machinery == nil ifTrue: [^ false].
	cls := [machinery ___pyAttrLoad___: #'NamespaceLoader']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	cls == nil ifTrue: [^ false].
	^ [((Python @env0:at: #builtins) @env1:instance @env1:isinstance: aLoader _: cls) ___isTruthy___]
		@env0:on: AbstractException do: [:ex | ex @env0:return: false]

]

{ #category : 'Grail-Attribute Access' }
module >> ___isPythonNameSelector___: aSelector [
	"Whether a selector of this module's class is one that a read of its
	Python name resolves -- the shapes ___globalAt___:otherwise: looks for,
	and only those: a unary ``f'', ``f:'' followed by up to fifteen ``_:''
	(a def of that many positional parameters), or ``_f:kw:'' (a varargs def,
	whose leading underscore is the encoding's).  __dir__ and
	___globalNames___ list a selector only when this answers true, so what
	they list is what reads.

	They used to list every selector up to its first colon, which reported the
	PRIVATE HELPERS of the modules written in Smalltalk as attributes:
	``struct >> _kwAt: name in: kwargs'' put ``_kwAt'' into dir(struct) and
	vars(struct), and then ``struct._kwAt'' raised AttributeError and
	``vars(struct)['_kwAt']'' KeyError -- 39 such names in json, struct and
	zlib (#3435), and a ``for n in dir(m): getattr(m, n)'' scan met every one.
	A unary helper (``struct >> _clearcache'') does read, so it stays listed."

	| s keywords first |
	s := aSelector @env0:asString.
	(s @env0:includes: $:) ifFalse: [^ true].
	"subStrings: answers an empty last element after the final colon --
	``'f:_:' subStrings: ':''' is ('f' '_' '') -- so drop the empties."
	keywords := (s @env0:subStrings: ':') @env0:reject: [:k | k @env0:isEmpty].
	first := keywords @env0:at: 1.
	((keywords @env0:size == 2)
		and: [(keywords @env0:at: 2) @env0:= 'kw'
		and: [(first @env0:size @env0:> 1)
		and: [(first @env0:at: 1) == $_]]]) ifTrue: [^ true].
	(keywords @env0:size @env0:> 16) ifTrue: [^ false].
	2 to: keywords @env0:size do: [:i |
		(keywords @env0:at: i) @env0:= '_' ifFalse: [^ false]].
	^ true

]

{ #category : 'Grail-Attribute Access' }
module >> ___isUnboundDef___: aSym [
	"Is aSym a top-level def of this module whose statement has not run yet
	(#2166)?  Its slot holds a GrailUnboundDef, and every reader that lists or
	reads this module's names treats it as absent, its method included."

	^ (self @env0:dynamicInstVarAt: aSym) @env0:___isGrailUnboundDef___

]

{ #category : 'Grail-Attribute Access' }
module >> ___lazyGlobalAt___: aSym otherwise: aBlock [
	"The last step of ___globalAt___:otherwise: for a module with
	___lazyGlobalNames___, which ends its own lookup here: one of those names,
	not deleted, is what __getattr__: answers for it; anything else is aBlock's
	value.  An override of the module's own rather than a step of module's
	lookup, so no other module pays for it on a miss."

	((self ___lazyGlobalNames___ @env0:includes: aSym @env0:asSymbol)
		and: [(self ___isDeletedGlobal___: aSym @env0:asSymbol) @env0:not])
			ifTrue: [^ self __getattr__: aSym].
	^ aBlock @env0:value

]

{ #category : 'Grail-Attribute Access' }
module >> ___lazyGlobalNames___ [
	"The names this module answers from its own __getattr__: (PEP 562) that
	CPython's module holds as ordinary globals, as Symbols.  None for a module
	in general.  A module written in Smalltalk that imports a name's Python
	implementation on first use lists it here, so that __dir__ and
	___globalNames___ list it, and overrides ___globalAt___:otherwise: to end
	in ___lazyGlobalAt___:otherwise:, so that ``vars(m)[name]'' reads what
	``name in vars(m)'' lists (#3435): warnings' catch_warnings, cmath's
	inverse functions and isclose, zlib's _ZlibDecompressor.  The module's
	__getattr__: must answer each one."

	^ #()

]

{ #category : 'Grail-Attribute Access' }
module >> ___markGlobalDeleted___: aSym [
	"Record that aSym is gone, and make a later assignment revive it: a store
	goes to a dynamic instVar, which the read probes BEFORE the tombstone
	would matter, so ___pyAttrStore___ clears the mark rather than leaving a
	name that can be written and not read."

	| reg set |
	reg := SessionTemps @env0:current @env0:at: #'GrailDeletedGlobals' otherwise: nil.
	reg @env0:isNil ifTrue: [
		reg := IdentityKeyValueDictionary @env0:new.
		SessionTemps @env0:current @env0:at: #'GrailDeletedGlobals' put: reg].
	set := reg @env0:at: self otherwise: nil.
	set @env0:isNil ifTrue: [
		set := IdentitySet @env0:new.
		reg @env0:at: self put: set].
	set @env0:add: aSym

]

{ #category : 'Grail-Attribute Access' }
module >> ___mayCacheFunctionHandles___ [
	"May an attribute read of a module FUNCTION cache its BoundMethod in this
	module's dynamic-instVar slot?  Only when that store writes nothing
	committed (issue #851).

	The cache is what gives a function a STABLE identity that survives the
	session: ``__abs__ = abs'' in operator's body stores the handle a read of
	``abs'' answered, and ``operator.__abs__ is operator.abs'' holds in a later
	session only because that read cached the SAME handle in ``abs'' and both
	shipped in the deploy commit.  So a module still being BUILT -- not yet
	committed -- caches as it always has, and the handles become part of what
	its deploy commits.

	A COMMITTED module does not.  Its instance is shared by every session, so
	caching there made a function's first read a repository write: a pure call
	dirtied a clean session (gemdb.transaction() then refused), and two
	sessions making the same first call conflicted Write-Write on the module,
	wedging the loser's commits.  The read answers BoundMethod's per-session
	intern instead, which keeps ``m.f is m.f'' within the session.

	NativeModule overrides this: its slots already live in SessionTemps.

	Nor does a module whose stores are now session-local
	(___globalStoreIsSessionLocal___): the handle would go to this session's
	overlay, which every later read of the module would then have to search.
	The per-session intern serves just as well."

	"And not a module whose class holds no defs of its own -- a bare ModuleType,
	or a ModuleType subclass's instance.  What its reads find is the CLASS's
	method, not a namespace entry, and caching it put the method into
	vars(m), which CPython never shows (``m.hello(); 'hello' in vars(m)'')."
	"Nor does REBUILDING a committed module stop it.  A module rebuilt into its
	committed instance (a source edit or an install:
	docs/Persistent_Modules_and_Classes.md D2, D7) is being built as much as a
	new one is, and its rebuild commits as its deploy did; a handle its body
	does not cache is a per-session one, and what the body sets on it goes
	with the session.  typing's ``NamedTuple.__mro_entries__ = ...'' was lost
	that way, and every ``class P(NamedTuple)'' in a later session raised
	``cannot subclass a non-class base''."
	^ (self @env0:isCommitted @env0:not or: [self @env0:___bodyIsRunning___])
		and: [self @env0:___globalStoreIsSessionLocal___ @env0:not
		and: [self ___grailHasNoOwnDefs___ not]]

]

{ #category : 'Grail-Attribute Access' }
module >> ___mayDispatchToSetter___: aSym [
	"A MODULE's ordinary attributes are NAMESPACE BINDINGS, never accessor
	pairs, so an assignment to one must STORE and never dispatch.

	object's rule reads (name, name:) as a getter/setter pair wherever both
	exist.  On a module that shape is an ARITY FAMILY far more often than an
	accessor: sys has ``exit'' and ``exit:'' because sys.exit() and
	sys.exit(code) are both legal, and the same holds for audit, excepthook
	and friends.  So

	    sys.exit = Mock()

	did not replace sys.exit -- it CALLED sys.exit(Mock()), terminating the
	program with the Mock as its exit status.  unittest.mock.patch('sys.exit')
	is exactly that assignment, which is how test_builtin's TestBreakpoint
	tests reported ``aMock'' as a Smalltalk error: the test process was being
	asked to exit.

	It is the same failure object>>___mayDispatchToSetter___ already carves
	``__new__'' out for, and for the same stated reason -- the pair shape lies
	when the one-argument form takes an argument rather than a value.

	DUNDERS KEEP THE OLD PATH.  ``__name__'', ``__doc__'' and the other
	value-attribute accessors are genuine getter/setter pairs that Grail's own
	module machinery reads back through the accessor, so narrowing this to
	non-dunder names fixes the arity families without moving where a module's
	identity is stored."

	| s |
	s := aSym @env0:asString.
	((s @env0:size @env0:> 4)
		@env0:and: [(s @env0:copyFrom: 1 to: 2) @env0:= '__'
		@env0:and: [(s @env0:copyFrom: s @env0:size @env0:- 1 to: s @env0:size) @env0:= '__']])
		ifTrue: [^ super ___mayDispatchToSetter___: aSym].
	^ false

]

{ #category : 'Python-Mutation Methods' }
module >> ___mergePublicAttrsFrom___: aModule [
	"``from X import *'' in a module body, with CPython's rule: the names in
	X.__all__ when X defines one, and otherwise every name in X.__dict__ that
	does not start with an underscore, each read as an attribute of X.  Codegen
	also expands the import at PARSE time, from X's source; this binds what that
	misses, such as a name X adds with ``globals().update(...)''
	(re._constants._makecodes), and all of a module that has no source.

	WITH AN __all__, EXACTLY ITS NAMES.  This merge always took the public
	names, so a star import brought across everything X itself had imported.
	``from pk.sub import *'' with ``__all__ = ['pub']'' bound pub and also sub's
	Path and partial.  Harmless until a package re-exports several submodules
	that way: pydantic.v1's __init__ star-imports five, CPython's namespace
	there holds 219 names, and Grail's passed the 255 a module can hold, so
	``import pydantic.v1'' died with an uncatchable ImproperOperation.

	The rule is builtins >> ___doitStarImport___:into:'s, minus its raise: a
	name __all__ lists but X lacks is skipped here, because the parse-time half
	of the import has already reported it.

	THE NAMES ARE __dict__'S AND THE VALUES ARE ATTRIBUTE READS.  This walked
	a native module's method dictionary, taking the name from each selector and
	binding it as a function, so ``from math import *'' made pi a function,
	``from numbers import *'' did so with its classes, and Smalltalk's own
	``initialize'' came across (#3670).

	Not a def of a module still running its body whose statement has not run
	(GrailUnboundDef, a circular star import): CPython's namespace has no such
	name yet."

	| all iter done names |
	all := [aModule @env1:___pyAttrLoad___: #'__all__']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	iter := all @env0:isNil ifFalse: [
		[all __iter__] @env0:on: AbstractException do: [:ex | ex @env0:return: nil]].
	iter @env0:isNil ifTrue: [
		all := nil.
		iter := (aModule @env1:__dict__) __iter__].
	"All of the names first: reading an attribute can store in X."
	names := OrderedCollection @env0:new.
	done := false.
	[done] @env0:whileFalse: [ | nm |
		nm := [iter @env0:___nextOrDrained___] @env0:on: PythonLoopDrained do: [:ex |
			done := true. ex @env0:return: nil].
		done ifFalse: [names @env0:add: nm]].
	names @env0:do: [:nm | | str val |
		"Before the underscore test, as in CPython: a key that is not a str
		raises whatever it spells (#3509)."
		((Python @env0:at: #builtins) @env0:___instance___)
			___checkStarImportName___: nm of: aModule fromAll: all @env0:notNil.
		str := nm @env0:asString.
		(all @env0:notNil
			or: [str @env0:size @env0:> 0 and: [(str @env0:at: 1) @env0:~= $_]]) ifTrue: [
				val := [aModule @env1:___pyAttrLoad___: str @env0:asSymbol]
					@env0:on: AttributeError do: [:ex | ex @env0:return: nil].
				"Stored as the parse-time half stores a name, so that ``del'' finds
				it (#3693)."
				(val == nil or: [val @env0:___isGrailUnboundDef___]) ifFalse: [
					self @env0:dynamicInstVarAt: (NameAst @env0:___bindingKeyFor___: str) put: val.
					"Over one of the module's own defs, for a send too (#4044)."
					(self @env0:___isOwnTopLevelDef___: str @env0:asSymbol) ifTrue: [
						self @env0:___divertCallsOfDef___: str @env0:asSymbol]]]]

]

{ #category : 'Grail-Attribute Access' }
module >> ___moduleAttrLoad___: aSym [
	"Bare-name module-attribute load with NameError on miss.  The full
	resolution chain lives in ___globalAt___:otherwise: (shared with the
	PyModuleDict live view that backs globals()); this entry point adds
	the NameError — matching ``KeyError → NameError'' in CPython's
	__globals__[name] lookup."

	"Raised through ___signalUndefined___: so the exception carries CPython's
	``name'' -- traceback.py needs it both for ``Did you mean'' and for the
	``Did you forget to import 'io'?'' hint it derives from
	sys.stdlib_module_names.  This is the bare-name miss for module globals,
	which is the undefined-name path Python code actually hits."
	"Through ___resolveBuiltinOrSignal___: so a name injected into builtins at
	run time (gettext.install()'s ``_'') resolves before the raise; on a miss
	it signals the identical NameError."
	^ self ___globalAt___: aSym otherwise: [
		NameError @env0:___resolveBuiltinOrSignal___: aSym @env0:asString]

]

{ #category : 'Grail-Attribute Access' }
module >> ___ownDirHook___ [
	"The module's own ``__dir__'' binding other than a parameterless def, or nil
	-- what CPython's module_dir finds with ``__dict__.get('__dir__')''.  A
	value stored in the namespace (its dictionary or a dynamic instVar), or a
	def taking parameters, which compiles to ``__dir__:'' and its ``___dir__:kw:''
	forwarder on this module's class.  A parameterless def is not looked for:
	it is the unary ``__dir__'' method, which overrides module >> __dir__."

	| v cls |
	v := self @env0:at: #'__dir__' otherwise: nil.
	v == nil ifFalse: [^ v].
	v := self @env0:dynamicInstVarAt: #'__dir__'.
	(v ~~ nil and: [v @env0:___isGrailUnboundDef___ @env0:not]) ifTrue: [^ v].
	cls := self @env0:class.
	cls == module ifTrue: [^ nil].
	((cls @env0:whichClassIncludesSelector: #'___dir__:kw:' environmentId: 1) ~~ nil
		and: [(self ___isUnboundDef___: #'__dir__') @env0:not])
			ifTrue: [^ self ___functionHandleFor___: #'__dir__'].
	^ nil

]

{ #category : 'Grail-Attribute Access' }
module >> ___ownsFunction___: aSym family: aFamily [
	"Is aSym, which this module responds to under some spelling in aFamily, one of
	its own functions -- defined on its class or on module -- rather than the
	Smalltalk dictionary protocol SymbolDictionary and its superclasses carry, or
	a protocol refusal (__getitem__:)?

	The keyword twin of #1233's rule for a unary selector in ___pyAttrLoad___::
	``hasattr(json, 'get')'' answered KeyValueDictionary >> get:, and so did pop,
	update and setdefault.  A dunder is exempt, as it is there: the object
	protocol (__eq__:, __reduce_ex__:) legitimately lives above module."

	| walker |

	(self ___isProtocolFallback___: aSym) ifTrue: [^ false].
	(self ___grailIsDunderName___: aSym) ifTrue: [^ true].
	walker := self @env0:class.
	[walker == nil] whileFalse: [
		(self ___class___: walker owns: aSym family: aFamily) ifTrue: [^ true].
		walker == module ifTrue: [^ false].
		walker := walker @env0:superClass].
	^ false

]

{ #category : 'Grail-Python Protocol' }
module >> ___protocolOwnedBy___: walker name: aName [
	"A module is a SymbolDictionary in Smalltalk and no mapping in Python
	(#3066), so a method it inherits from the kernel dictionaries -- keys,
	items, __or__, __ror__ -- is no protocol a module has.  Counting one
	made ``{}.update(m)'' and ``{**m}'' take a module for a mapping and fail
	on its __getitem__ refusal, and ``{} | m'' call the dictionaries'
	__ror__.  A protocol counts only when module or the class Grail mints
	for this module (a def in its source, a ModuleType subclass) defines it."

	| s found |
	(super ___protocolOwnedBy___: walker name: aName) ifFalse: [^ false].
	s := aName @env0:asString.
	{ s @env0:asSymbol.
	  (s @env0:, ':') @env0:asSymbol.
	  (s @env0:, ':_:') @env0:asSymbol.
	  ('_' @env0:, s @env0:, ':kw:') @env0:asSymbol } @env0:do: [:sel |
		found := walker @env0:whichClassIncludesSelector: sel environmentId: 1.
		(found ~~ nil
			and: [(found == module or: [found @env0:inheritsFrom: module])
			and: [(self ___isProtocolFallbackSelector___: sel in: walker) == false]])
				ifTrue: [^ true]].
	^ false

]

{ #category : 'Grail-Attribute Access' }
module >> ___pyAttrDelete___: aName [
	"``del m.x'' removes the binding WHEREVER the module keeps it.

	A module is a SymbolDictionary subclass and its globals live in two
	places: dictionary entries (built-in module data set up at import, which
	is where sys puts breakpointhook, excepthook, displayhook and friends) and
	dynamic instVars (globals a Python module body assigns).  object's
	___pyAttrDelete___ knows only the second, so deleting one of the first
	SILENTLY did nothing -- ``del sys.breakpointhook'' answered None and the
	attribute was still there on the next read.

	That is the worst shape a delete can have: the caller is told it worked.
	PEP 553 makes it load-bearing -- breakpoint() is specified to raise
	RuntimeError once the hook has been deleted, and it cannot, because the
	hook was never gone (test_builtin TestBreakpoint
	test_runtime_error_when_hook_is_lost).

	Both stores are tried before giving up, because a name can legitimately be
	in either: a module body that assigns over a built-in name creates a
	dynamic instVar shadowing the dictionary entry, and deleting it must clear
	both or the read falls back to the value the program replaced.  Falling
	through to super when neither has it keeps the AttributeError a missing
	name is supposed to raise."

	| sym removed |
	"'' is in neither store below: the module's __dict__ keeps it with the
	non-string keys (object >> ___pyAttrDelete___:, #2763)."
	aName @env0:size == 0 ifTrue: [^ super ___pyAttrDelete___: aName].
	sym := aName @env0:asString @env0:asSymbol.
	"The PEP 649 pair are the module type's getsets, not namespace entries."
	sym == #'__annotate__' ifTrue: [
		^ TypeError ___signal___: 'cannot delete __annotate__ attribute'].
	sym == #'__annotations__' ifTrue: [^ self ___deleteAnnotations___].
	"...and __dict__ is a read-only member, as for the store (object's
	___pyAttrStore___:put:): ``del m.__dict__'' deleted nothing and answered as
	though it had (test_descr test_set_dict)."
	sym == #'__dict__' ifTrue: [^ AttributeError ___signal___: 'readonly attribute'].
	"A DATA DESCRIPTOR a Python SUBCLASS of module declares takes the delete,
	ahead of the namespace, as it takes the read (object >> ___pyAttrLoad___:)
	and the store (___pyInstanceDescriptorStore___:put:): a @property with no
	deleter refuses, as CPython's does."
	((self @env0:class ___grailIsPythonClass___)
		and: [self ___pyInstanceDescriptorDelete___: aName]) ifTrue: [^ None].
	"A def whose statement has not run is not there to delete: ``del m.f''
	during a circular import, above ``def f''."
	(self ___isUnboundDef___: sym) ifTrue: [
		^ AttributeError ___signal___: '''module'' object has no attribute '''
			@env0:, aName @env0:asString @env0:, ''''].
	removed := false.
	(self @env0:includesKey: sym) ifTrue: [
		self @env0:removeKey: sym.
		removed := true].
	((self @env0:dynamicInstVarAt: sym) @env0:== nil) ifFalse: [
		self @env0:___globalStoreIsSessionLocal___ ifFalse: [
			importlib @env0:___noteEditOf___: self global: sym value: nil removed: true].
		self @env0:removeDynamicInstVar: sym.
		removed := true].
	"A THIRD HOME: a lazily-wrapped class METHOD.  Neither store holds it and
	unfiling the method is not an option -- it is shared by every session and
	by every other module in the image -- so the name is TOMBSTONED instead,
	which is what makes ``del sys.stdout'' mean anything.

	Session-local, deliberately.  A module is a persistent object here, so
	removing a built-in attribute for good would outlive the program that did
	it; CPython's del touches one process's module object and nothing else."
	"UNCONDITIONALLY, not only when the stores had nothing.  Removing the
	dynamic instVar that shadowed a method does not delete the name -- it
	REVEALS the method underneath, so ``sys.stdout = f; del sys.stdout''
	quietly restored the original stdout and reported success."
	((self ___hasMethodBackedGlobal___: sym)
		"...unless that name is gone already: ``del m.f'' twice is an error."
		and: [removed or: [(self ___isDeletedGlobal___: sym) not]]) ifTrue: [
		self ___clearWrappedGlobal___: sym.
		"One of the module's own top-level defs, in a module built fresh, gets
		the marker instead (module >> ___unbindDeletedDef___:): a compiled bare
		call of the name then raises NameError too, which a tombstone cannot
		make it do (#2362), and a later def statement of the name binds it
		again, which a tombstone would outlive."
		((self @env0:___isOwnTopLevelDef___: sym)
			and: [self @env0:___mayMarkDeletedDef___])
				ifTrue: [self @env0:___unbindDeletedDef___: sym]
				ifFalse: [self ___markGlobalDeleted___: sym].
		self @env0:___divertDeletedCalls___: sym.
		^ None].
	removed ifTrue: [
		self ___clearWrappedGlobal___: sym.
		^ None].
	"CPython's message for delattr, which is NOT its message for getattr: a
	failed READ says ``module 'sys' has no attribute 'x''' and a failed DELETE
	says ``'module' object has no attribute 'x'''.  object's version answers
	the bare name and nothing else, which is not a sentence."
	^ AttributeError ___signal___: '''module'' object has no attribute '''
		@env0:, aName @env0:asString @env0:, ''''

]

{ #category : 'Grail-Attribute Access' }
module >> ___pyAttrStore___: aName put: aValue [
	"``m.x = v'' on a module, which also REVIVES a name ``del m.x'' removed.

	The revival cannot be left to the read order, and that is the lesson
	here.  A module has three homes for a global -- dynamic instVars,
	dictionary entries and class methods -- and a store does not always pick
	the first: sys.stdout has a compiled ACCESSOR PAIR, so assigning it
	performs the setter and writes neither store.  A tombstone checked after
	the dynamic-instVar probe therefore still hid a name that had just been
	assigned, and ``sys.stdout = f'' after a delete kept raising.

	Clearing the mark HERE is independent of where the value lands, which is
	the only version of this that cannot be wrong."

	self ___unmarkGlobalDeleted___: aName @env0:asString @env0:asSymbol.
	(self ___isAnnotationAttribute___: aName) ifTrue: [
		self ___storeAnnotationAttribute___: aName value: aValue.
		^ aValue].
	^ super ___pyAttrStore___: aName put: aValue

]

{ #category : 'Grail-Python-Protocol' }
module >> ___pyMetaclass___ [
	"type(m) for a module: ``module'', the one type CPython gives every module.

	Each Grail module is an instance of its OWN generated class -- ``sys'',
	``os'', ``__main__'' -- and that class is an implementation detail, so it
	must not be what type() answers.  It was, and ``type(sys)(name)'' -- the
	idiom for a blank module, which runpy uses for run_path's namespace
	(``ModuleType = type(sys)'') -- made a module carrying every member of
	sys: exec() then walked that namespace and PERFORMED sys.breakpoint.

	A ModuleType subclass a program defined (``class Lazy(types.ModuleType)'',
	then ``m.__class__ = Lazy'') is a real Python type, and is answered as one:
	the nearest class in the chain that Python code defined wins."

	| c name |
	c := self @env0:class.
	[c ~~ nil and: [c ~~ module]] whileTrue: [
		(c @env0:includesSelector: #'___pyDefinedClass___' environmentId: 1)
			ifTrue: [^ c].
		c := c @env0:superclass].
	"ONLY A MODULE.  Some Smalltalk classes under ``module'' are not modules in
	Python at all -- sys.flags, sys.float_info, sys.implementation are
	NativeModule subclasses for their namespace plumbing -- and keep their own
	class, which reports CPython's name for them (``flags'' in ``sys'').  A
	module is a bare ``module'', or the module sys.modules holds under its
	__name__."
	self @env0:___isBareModule___ ifTrue: [^ module].
	name := [self ___pyAttrLoad___: #'__name__']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	((name @env0:isKindOf: CharacterCollection)
		and: [(importlib lookupModule: name @env0:asString) == self])
			ifTrue: [^ module].
	^ self @env0:class

]

{ #category : 'Grail-Attribute Access' }
module >> ___pythonNameOfSelector___: aSelector [
	"The Python name a module-class selector stands for: up to its first colon,
	and without the leading underscore a varargs def's ``_<name>:kw:''
	forwarder adds (``_abs:kw:'' is abs; a genuine ``_foo'' forwards as
	``__foo:kw:'' and stays _foo).  The one rule ___globalNames___ and
	__dir__ both read, to list a def and to test its tombstone."

	| s index |
	s := aSelector @env0:asString.
	index := s @env0:indexOf: $:.
	(index == 0) ifFalse: [s := s @env0:copyFrom: 1 to: (index @env0:- 1)].
	((aSelector @env0:asString @env0:endsWith: ':kw:')
		and: [(s @env0:size @env0:> 1) and: [(s @env0:at: 1) @env0:== $_]])
		ifTrue: [s := s @env0:copyFrom: 2 to: s @env0:size].
	^ s

]

{ #category : 'Grail-Error Messages' }
module >> ___pyTypeNameForError___ [
	"``type(m).__name__'' -- ``module'', or the ModuleType subclass it was given.
	Object's asks the Smalltalk class, which for a module is the one Grail mints
	for it and names after it, so every message about a module named the module
	instead: ``'json' object is not callable''."

	^ (self __class__ __name__) @env0:asString

]

{ #category : 'Python-Mutation Methods' }
module >> ___pyUpdate___: other [
	"dict's update routes that a module inherits (the varargs _update:kw: of
	``globals().update(a, b=1)'') come here rather than to update: --
	KeyValueDictionary >> ___pyUpdate___: says why -- so send them on to
	module's own update:, which stores globals where NameAst reads them."

	^ self update: other

]

{ #category : 'Grail-Attribute Access' }
module >> ___readAnswersValueOf___: aSym in: owner [
	"Does the namespace read (___globalAt___:otherwise:) of aSym, a unary
	selector owner implements, PERFORM it for its value, as the attribute read
	does, rather than wrap it as a function?

	'Grail-Accessors' anywhere, as before.  Otherwise only a method of a
	module's OWN class -- one written in Smalltalk, or the class importlib
	compiles a .py into -- filed outside the function categories.  Not the
	module protocol on ``module'' itself or the dictionary protocol above it,
	nor a Python subclass of ModuleType, whose methods are no namespace
	entries; and not the module body or a Smalltalk module's initializers,
	which the namespace read never ran: performing them re-runs the module."

	| cat |
	cat := (owner @env0:categoryOfSelector: aSym environmentId: 1) @env0:asString.
	cat @env0:= 'Grail-Accessors' ifTrue: [^ true].
	(owner @env0:inheritsFrom: module) ifFalse: [^ false].
	owner ___grailIsPythonClass___ ifTrue: [^ false].
	(#('Grail-Module Body' 'Grail-Initialization') @env0:includes: cat)
		ifTrue: [^ false].
	^ (self ___isFunctionCategory___: cat) @env0:not

]

{ #category : 'Grail-Annotations' }
module >> ___removeAnnotationGlobal___: aSymbol [
	"Take aSymbol out of the namespace when it is there."

	(self @env0:dynamicInstVarAt: aSymbol) == nil ifFalse: [
		self @env0:removeDynamicInstVar: aSymbol]

]

{ #category : 'Grail-Annotations' }
module >> ___storeAnnotationAttribute___: aName value: aValue [
	"``mod.__annotate__ = v'' or ``mod.__annotations__ = d'', as
	module_set_annotate and module_set_annotations have them
	(Objects/moduleobject.c).  __annotate__ takes None or a callable, and a
	callable drops the cached __annotations__ so the next read calls it -- Grail
	stored anything and kept the cache, so the new function was never called.
	Assigning __annotations__ takes __annotate__ out, so it reads None after.
	A module BODY's own ``__annotate__ = ...'' is an ordinary global store and
	never gets here, as in CPython."

	(aName @env0:asString @env0:= '__annotations__') ifTrue: [
		self @env0:dynamicInstVarAt: #'__annotations__' put: aValue.
		self ___removeAnnotationGlobal___: #'__annotate__'.
		^ None].
	((aValue == None) or: [(builtins @env1:instance) @env1:callable: aValue]) ifFalse: [
		^ TypeError ___signal___: '__annotate__ must be callable or None'].
	self @env0:dynamicInstVarAt: #'__annotate__' put: aValue.
	aValue == None ifFalse: [self ___removeAnnotationGlobal___: #'__annotations__'].
	^ None

]

{ #category : 'Grail-Attribute Access' }
module >> ___unaryRead___: aSym [
	"m.<aSym> for a unary method that is filed under none of the function
	categories (___isFunctionCategory___:): its value, as for math.pi -- but the
	methods every object has are methods of a module too, and reading one must
	not run it.  ``m.__repr__()'' called the string that the read had answered
	(#4029).  Bound here and not kept (___functionHandleFor___:), because a
	module's __dict__ does not list them."

	(#(#'__repr__' #'__str__' #'__dir__' #'__hash__' #'__sizeof__')
		@env0:includesIdentical: aSym) ifTrue: [
			^ BoundMethod @env1:receiver: self selector: aSym].
	^ self @env0:perform: aSym env: 1

]

{ #category : 'Grail-Attribute Access' }
module >> ___unboundDefAttrLoad___: aSym [
	"``m.f'' -- getattr, hasattr, ``from m import f'' -- for a top-level def of
	m whose statement has not run yet (GrailUnboundDef in its slot: m's body is
	still running, and the reader reached it through a circular import).  The
	name is not there yet, so the read misses as any absent name's does:
	PEP 562's module ``__getattr__'' if m has one by now, else CPython's
	AttributeError for a partially initialized module.  Reached from object >>
	___pyAttrLoad___:'s slot probe, which costs every other read nothing more
	than one send on a hit -- and for a name deleted from m.

	The hook is a stored value or the module's def, a method of its class.  Not a
	method written in Smalltalk: that one answers the names such a module imports
	on first use, and a deleted one of those is gone."

	| hook nm owner |
	hook := self @env0:at: #'__getattr__' otherwise: nil.
	hook @env0:isNil ifTrue: [
		hook := self @env0:dynamicInstVarAt: #'__getattr__'.
		hook @env0:___isGrailUnboundDef___
			ifTrue: [hook := nil]
			ifFalse: [
				hook @env0:isNil ifTrue: [
					owner := self @env0:class
						@env0:whichClassIncludesSelector: #'__getattr__:' environmentId: 1.
					(owner @env0:notNil
						and: [(owner @env0:categoryOfSelector: #'__getattr__:' environmentId: 1)
							== #'Grail-Methods'
						and: [(self ___isDeletedGlobal___: #'__getattr__') @env0:not]])
							ifTrue: [hook := BoundMethod receiver: self selector: #'__getattr__']]]].
	hook @env0:isNil ifFalse: [
		^ AttributeError @env0:___callGetattrHook___: hook name: aSym @env0:asString obj: self].
	"A Smalltalk-implemented module keeps no __name__ entry -- its class names it
	(module >> __name__) -- so the entry alone named json.decoder '?'."
	nm := ((self @env0:at: #'__name__' otherwise: nil) @env0:ifNil: [
		[self __name__] @env0:on: AbstractException do: [:ex | ex @env0:return: '?']]) @env0:asString.
	^ AttributeError ___signal___: (self @env0:___missingAttrMessage___: aSym moduleName: nm)

]

{ #category : 'Grail-Attribute Access' }
module >> ___unmarkGlobalDeleted___: aSym [
	"Storing a name revives it."

	| set |
	set := self ___deletedGlobals___.
	set @env0:isNil ifFalse: [set @env0:remove: aSym ifAbsent: []]

]

{ #category : 'Grail-Attribute Access' }
module >> ___unstoredNamesDo___: aBlock [
	"Evaluate aBlock with each name, a String, that this module's namespace
	holds although neither of its stores nor any selector of its own class
	lists it -- for __dir__ and ___globalNames___, which must agree.  A name
	deleted from the module is not one.

	THE MODULE DUNDERS.  A module written in Smalltalk stores none of
	__name__, __doc__, __package__ and __loader__: they are module's own
	accessors, and only __spec__ is stamped (importlib class >>
	___stampBuiltinsOn___:).  So dir(sys) and vars(sys) listed __spec__ and
	none of the other four, though every one reads; CPython lists all five for
	its C modules, and every module has them.  A module importlib compiles from
	a .py stores them already, so for it this adds nothing.

	THE LAZY GLOBALS: ___lazyGlobalNames___."

	#(#'__name__' #'__doc__' #'__package__' #'__loader__' #'__spec__') @env0:do: [:sym |
		(self ___isDeletedGlobal___: sym) ifFalse: [aBlock @env0:value: sym @env0:asString]].
	self ___lazyGlobalNames___ @env0:do: [:sym |
		(self ___isDeletedGlobal___: sym) ifFalse: [aBlock @env0:value: sym @env0:asString]]

]

{ #category : 'Grail-Attribute Access' }
module >> ___withCreationNamesFirst___: names [
	"names with those a module has before its body runs ahead of the others, in the
	order the import system stores them (_init_module_attrs)."

	| first |
	first := #('__name__' '__doc__' '__package__' '__loader__' '__spec__'
		'__path__' '__file__' '__cached__')
			@env0:select: [:nm | names @env0:includes: nm].
	^ (OrderedCollection @env0:withAll: first)
		@env0:addAll: (names @env0:reject: [:nm | first @env0:includes: nm]);
		@env0:yourself

]

{ #category : 'Grail-Accessors' }
module >> __annotate__ [
	"PEP 649: the module's annotate function, or None.  ModuleAst stores the
	function in the module's own namespace as a dynamic instVar, which attribute
	loads probe first, so this answers only for a module with no annotations
	(measured: a module with none answers None) or one under ``from __future__
	import annotations'', where CPython also answers None.

	The read stores that None in the namespace, as the module type's getter does
	(#3188).  Never in a module the database holds: there the store is this
	session's, or is not made."

	(self @env0:isCommitted @env0:not or: [self @env0:___globalStoreIsSessionLocal___])
		ifTrue: [self @env0:dynamicInstVarAt: #'__annotate__' put: None].
	^ None

]

{ #category : 'Grail-Accessors' }
module >> __annotations__ [
	"PEP 649: the module's annotations, computed from __annotate__ on first read
	and cached in the namespace -- where CPython caches them too, so
	``'__annotations__' in mod.__dict__'' holds once read.  Reached only when no
	dict is stored yet: ModuleAst stores one eagerly under the future import, and
	the cache below is itself a dynamic instVar, which loads probe first.

	NOT cached while the module is still being imported, as CPython does not
	(Objects/moduleobject.c:1288-1350): an import cycle that reads it mid-body
	gets the annotations that ran so far, and the rest of the body has more to
	add (test_type_annotations test_partially_executed_module).

	Grail used to have no module __annotations__ at all, so
	get_annotations(module) raised ``does not have annotations''."

	| annotate ann |
	annotate := self @env0:dynamicInstVarAt: #'__annotate__'.
	((annotate @env0:isNil) or: [annotate == None])
		"PyDict is resolved late: this file compiles before PyDict exists."
		ifTrue: [ann := (Python @env0:at: #'PyDict') @env0:new]
		ifFalse: [
			ann := annotate @env1:___pyCallValue___: { 1 } kw: nil.
			(ann @env0:isKindOf: KeyValueDictionary) ifFalse: [
				^ TypeError ___signal___: ('__annotate__ returned non-dict of type '''
					@env0:, (bytes ___pyTypeNameOf___: ann) @env0:, '''')]].
	self @env0:___isInitializing___ ifFalse: [
		self @env0:dynamicInstVarAt: #'__annotations__' put: ann].
	^ ann

]

{ #category : 'Grail-Collection Protocol' }
module >> __bool__ [
	"A module object is ALWAYS truthy in Python, regardless of how
	many globals it holds.  Without this, ``bool(module)'' falls
	through to the dict-length path (module is a SymbolDictionary) and
	an empty-dict module reads as falsy — django.utils.module_loading's
	``cached_import'' does ``if not (module := sys.modules.get(...))
	and ...'', so a freshly-imported module wrongly looked unloaded."

	^ true

]

{ #category : 'Grail-Accessors' }
module >> __cached__ [
	"``__cached__'' for a module that has no entry of its own: AttributeError.

	A MODULE BUILT FROM A SOURCE FILE HAS AN ENTRY.  importlib class >>
	___initModuleAttrsFrom___:on: stores spec.cached there, as CPython's
	_init_module_attrs does: the path ``__pycache__/<name>.grail-314.pyc'' that
	cache_from_source names.  Grail compiles to methods and never writes that
	file, and CPython does not promise it either (there is none under -B or in
	a read-only directory), so callers already treat it as a name, not a file.
	Grail used to leave ``__cached__'' out altogether for that reason; it is
	reported now because CPython reports it and test_pkg, test_runpy and
	test_import read it (ModuleCachedTestCase).

	NO ENTRY IS A LEGAL CPYTHON STATE.  A built-in or extension module and a
	namespace package have no __cached__ in CPython (``hasattr(sys,
	'__cached__')'' is False), and neither do Grail's native modules nor a bare
	types.ModuleType.  For those this raises rather than answering None: None
	would claim a cache slot that is empty, and hasattr() must be False."

	"A NAMESPACE ENTRY WINS.  A module body may assign ``__cached__ = ...''
	itself, and CPython reads that back."
	(self @env0:includesKey: #'__cached__') ifTrue: [^ self @env0:at: #'__cached__'].
	^ AttributeError @env0:___signalMissing___: '__cached__' on: self

]

{ #category : 'Grail-Python-Protocol' }
module >> __class__ [
	"``m.__class__ is type(m)'', as CPython: see ___pyMetaclass___."

	^ self ___pyMetaclass___

]

{ #category : 'Grail-Protocol Refusal' }
module >> __contains__: key [
	<grailProtocolRefusal>
	"``'x' in mod'' raises CPython's catchable TypeError.  See __getitem__:."

	^ TypeError ___signal___: ('argument of type ''' @env0:, (self @env0:___pyDnuTypeName___)
		@env0:, ''' is not a container or iterable')

]

{ #category : 'Grail-Protocol Refusal' }
module >> __delitem__: key [
	<grailProtocolRefusal>
	"``del mod[k]'' raises CPython's catchable TypeError.  See __getitem__:."

	^ TypeError ___signal___: ('''' @env0:, (self @env0:___pyDnuTypeName___)
		@env0:, ''' object does not support item deletion')

]

{ #category : 'Grail-Accessors' }
module >> __dict__ [
	"Python ``mod.__dict__'' -- a LIVE view of the module's global
	namespace, same object semantics as globals() inside the module
	(writes create real globals; see PyModuleDict).  Category
	'Grail-Accessors' so attribute loads PERFORM this getter and hand
	back the view rather than wrapping it as a BoundMethod."

	^ (Python @env0:at: #'PyModuleDict') @env0:on: self

]

{ #category : 'Grail-Attribute Access' }
module >> __dir__ [
	"Module attribute names ONLY: dict entries (module-level value
	bindings), dynamic instVars, and the module class's OWN env-1
	methods (top-level defs + accessors).  Object's generic __dir__
	walks allSelectorsForEnvironment:, which for modules drags in the
	inherited SymbolDictionary/dict protocol — and a later
	getattr(module, name) EXECUTES unary methods, so dir()+getattr
	over that list would run popitem / clear / __getstate__ with
	their side effects.  unittest.TestLoader.loadTestsFromModule was
	the first caller to trip over this."

	| names cls declared hook |
	"CPython's module.__dir__ reads self.__dict__ and REFUSES when it is not a
	dictionary -- ``class Foo(ModuleType): __dict__ = 8'' is a real shape
	(test_builtin test_dir builds exactly it) and a module whose __dict__ has
	been replaced by something else cannot answer for its own names.  Grail
	ignored __dict__ entirely and enumerated selectors, so it answered a
	plausible-looking list for a module that is broken.

	Asked of the CLASS ATTRIBUTE rather than of ``self.__dict__'': an ordinary
	module has no stored __dict__ at all, so ___pyAttrLoad___ falls through to
	its method-wrap fallback and hands back a CALLABLE -- which is not a
	dictionary either, so reading it here condemned every module in the
	corpus and test_builtin could not even be imported.  The shape the test
	builds puts a real class attribute there (``class Foo(ModuleType):
	__dict__ = 8''), and ___dynamicClassAttr___ answers nil when none was
	declared, which is exactly the discrimination needed."
	declared := [self @env0:class @env1:___dynamicClassAttr___: #'__dict__']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	(declared @env0:notNil @env0:and: [
		((declared @env0:isKindOf: AbstractDictionary)
			@env0:or: [(declared @env0:isKindOf: KeyValueDictionary)
			@env0:or: [declared @env0:isKindOf: mappingproxy]]) @env0:not]) ifTrue: [
		^ TypeError ___signal___: '<module>.__dict__ is not a dictionary'].
	"CPython's module_dir calls the namespace's own ``__dir__'' when it has one,
	with no arguments, and lists the dictionary only when it has none.  A
	``def __dir__()'' compiles to a unary method that overrides this one, so it
	never gets here; every other binding did, and was ignored: ``__dir__ =
	'Surprise again!''' and ``def __dir__(bad_sig)'' both listed the names where
	CPython raises TypeError (test_module test_module_dir_errors)."
	hook := self ___ownDirHook___.
	hook == nil ifFalse: [^ hook ___pyCallValue___: #() kw: nil].
	names := Set @env0:new.
	cls := self @env0:class.
	self @env0:keysDo: [:k | names @env0:add: k @env0:asString].
	"A def whose statement has not run is no attribute yet (GrailUnboundDef):
	neither its marked slot nor its method is listed -- ___globalNames___'s rule."
	(self @env0:dynamicInstanceVariables) @env0:do: [:k |
		(self ___isUnboundDef___: k) ifFalse: [names @env0:add: k @env0:asString]].
	"The class's methods are attributes only for a module whose FUNCTIONS are
	methods: a built-in module's class, or the class importlib compiles a .py
	into.  ``module'' itself holds the module PROTOCOL (__bool__, __class__,
	__getitem__, ...), and a Python subclass of it holds methods of the
	subclass, which CPython's module.__dir__ -- sorted(self.__dict__) -- does not
	list either: dir(ModuleType.__new__(ModuleType)) is [] (test_module
	test_uninitialized), and dir(ModuleType('m')) the five names __init__ set."
	(cls == module or: [cls ___grailIsPythonClass___]) ifTrue: [
		^ OrderedCollection @env0:withAll: (names @env0:asSortedCollection: [:a :b | a @env0:<= b])].
	self ___unstoredNamesDo___: [:nm | names @env0:add: nm].
	(cls @env0:selectorsForEnvironment: 1) @env0:do: [:sel |
		| s index skip |
		s := sel @env0:asString.
		"Only a selector a read resolves: ___isPythonNameSelector___:."
		skip := (self ___isPythonNameSelector___: sel) @env0:not
			@env0:or: [(self ___isGrailInternalSelector___: s)
			@env0:or: [(self ___isDeletedGlobal___: (self ___pythonNameOfSelector___: sel) @env0:asSymbol)
			@env0:or: [(self ___isAbsentAccessor___: sel)
			@env0:or: [self ___isUnboundDef___: (self ___pythonNameOfSelector___: sel) @env0:asSymbol]]]].
		"The module BODY is compiled as an env-1 ``initialize'' method in
		category 'Grail-Module Body' (importlib class >>
		___defineModuleClass___).  It is an implementation artifact, not a
		Python attribute -- and reporting it here was actively destructive:
		a caller that walks dir() and getattr()s each name (unittest's
		loadTestsFromModule does exactly that) RE-RAN the whole module body,
		rebuilding every class the module defines.  The already-constructed
		TestCase classes then held first-generation classes while the module
		namespace answered second-generation ones, so pickle could not name
		them (test_bytes' SubclassTest.test_pickle).  Filter by CATEGORY, not
		by the name, so a module that legitimately defines ``def initialize()''
		still shows up."
		skip ifFalse: [
			| cat |
			cat := cls @env0:categoryOfSelector: sel environmentId: 1.
			"'Grail-Initialization' is the same artifact for a module written in
			SMALLTALK (enum.gs, functools.gs): its ``initialize'' populates the
			namespace at import and is Grail's setup hook, not something CPython's
			enum exports.  It leaked into dir(enum) as a public name, so every
			dir()-walking consumer saw an attribute that does not exist upstream --
			test_enum's test__all__ counted it as part of enum's API.

			Still a category test rather than a name test, for the reason above: a
			Python module's own ``def initialize()'' compiles into 'Grail-Module
			Body' or 'Grail-Methods', never into a hand-written Smalltalk
			category."
			skip := (cat @env0:= #'Grail-Module Body')
				or: [cat @env0:= #'Grail-Initialization']].
		skip ifFalse: [
			"A module-level ``def f(*args, **kwargs)'' compiles to the VARARGS
			selector ``_f:kw:'' -- Grail prefixes exactly one underscore.  That
			prefix is an encoding, not part of the Python name, so reporting it
			verbatim made a public function look private: ``enum.verify'' is
			spelled ``_verify:kw:'' and dir(enum) answered '_verify', which every
			caller that filters leading underscores (dir()-walking introspection,
			test.support.check__all__, pydoc) then dropped -- while
			getattr(enum, 'verify') worked perfectly.  Strip the one prefix
			underscore for that shape only, which leaves a genuinely private
			``def _f(*args)'' (compiled as ``__f:kw:'') still private."
			((s @env0:endsWith: ':kw:')
				and: [(s @env0:at: 1) @env0:= $_])
					ifTrue: [s := s @env0:copyFrom: 2 to: s @env0:size].
			index := s @env0:indexOf: $:.
			(index == 0) ifFalse: [s := s @env0:copyFrom: 1 to: (index @env0:- 1)].
			names @env0:add: s]].
	^ OrderedCollection @env0:withAll: (names @env0:asSortedCollection: [:a :b | a @env0:<= b])

]

{ #category : 'Grail-Accessors' }
module >> __doc__ [
	"The module's own docstring, or None.

	NEVER Object's DOCSTRING.  This used to end ``^ super __doc__'', which
	climbs the Smalltalk superclass chain to Object and answers ``The base
	class of the class hierarchy...'' -- so EVERY module in the corpus reported
	that as its docstring, including ones whose real docstring was sitting in
	the source file unread.  It was not a missing feature but a wrong answer,
	and a plausible-looking one, which is why it survived: nothing raises and
	the value is a string.

	Two sources, in CPython's order of precedence:
	  * an entry in the module namespace, which is where the compiled docstring
	    is stamped (importlib class >> ___stampDocstringOn___:) and where an
	    explicit ``__doc__ = ...'' in the module body lands.  Either way the
	    module's own binding wins;
	  * None when there is none.  A module without a docstring HAS the
	    attribute and its value is None -- distinct from not having it.

	The includesKey: guard stays: an unguarded ``at:'' raises LookupError for a
	module with no docstring, now that a bare ``__doc__'' read performs this
	accessor rather than being mis-wrapped as a BoundMethod."

	(self @env0:includesKey: #__doc__) ifTrue: [^ self @env0:at: #__doc__].
	"An instance of ``module'' itself or of a Python subclass with no entry is
	an UNINITIALIZED module (``ModuleType.__new__(ModuleType)''), and there
	CPython's lookup falls through to the TYPE's __doc__ -- ModuleType's own
	docstring, or the subclass's (test_module test_uninitialized)."
	(self @env0:___isBareModule___ or: [self @env0:class ___grailIsPythonClass___])
		ifTrue: [
			^ [self ___pyMetaclass___ ___pyAttrLoad___: #'__doc__']
				@env0:on: AttributeError do: [:ex | ex @env0:return: None]].
	^ None

]

{ #category : 'Grail-Accessors' }
module >> __doc__: aValue [
	"See __name__:."

	(self @env0:dynamicInstVarAt: #'__doc__') == nil
		ifFalse: [self @env0:dynamicInstVarAt: #'__doc__' put: aValue].
	self @env0:at: #__doc__ put: aValue

]

{ #category : 'Grail-Comparison' }
module >> __eq__: other [
	"Modules compare BY IDENTITY, as CPython's do (module declares no
	__eq__, so object.__eq__ applies).  Without this the receiver inherited
	dict >> __eq__:, which accepts any KeyValueDictionary and compares
	contents -- so two distinct modules holding the same globals were equal.

	Punts with NotImplemented rather than answering false, the same rule
	object >> __eq__: and dict >> __eq__: follow: the operator layer then
	gets to try the REFLECTED __eq__ on the right-hand operand, so a class
	that declares itself equal to a module still works from either side."

	(self @env0:== other) ifTrue: [^ true].
	^ NotImplemented

]

{ #category : 'Grail-Protocol Refusal' }
module >> __getitem__: key [
	<grailProtocolRefusal>
	"``mod[k]'' raises CPython's catchable TypeError: a module is not a container.

	``module'' is a SymbolDictionary, so it inherited the env-1 dict protocol --
	against the kernel dictionary's own slots, not the module's globals.
	``json['dumps']'' raised KeyError, ``len(json)'' counted those slots,
	``json['x'] = 1'' stored an attribute, and a key that is not a string was an
	uncatchable MessageNotUnderstood (SymbolDictionary >> __getitem__: sends it
	asSymbol).  These six refusals stand for the protocol, so each raises what
	CPython raises and none is an attribute (#1632)."

	^ TypeError ___signal___: ('''' @env0:, (self @env0:___pyDnuTypeName___)
		@env0:, ''' object is not subscriptable')

]

{ #category : 'Grail-Hashing & Identity' }
module >> __hash__ [
	"A module hashes BY IDENTITY, exactly as a plain object does -- and
	consistently with __eq__: above, which is the whole point of them
	landing together.

	This override exists for the same reason __bool__ above does, and it is
	the same bug: the send used to land on the MAPPING's __hash__ -- the None
	that makes a dict unhashable -- so every module answered ``cannot use
	'dict' as a dict key (unhashable type: 'dict')''.  That is dict-shaped
	STORAGE leaking through to an object whose Python type is not a mapping.

	Modules are ordinary dict keys and set elements in Python, and real code
	relies on it: test_decimal builds five module-keyed dicts at import time
	(``Signals = {C: ..., P: ...}'', OrderedSignals, ORIGINAL_CONTEXT,
	fractions) to run one test body against both the C and the pure-Python
	decimal.  It scored IMPORTERROR on that line alone.

	``hash(m)'' raised, and so did ``hasattr(m, '__hash__')'' -- a bare
	PROBE for the attribute was enough -- which is why the absence went
	unnoticed: nothing in the corpus hashed a module until test_decimal did."

	^ self @env0:identityHash

]

{ #category : 'Grail-Initialization' }
module >> __init__: aName [
	"CPython's ``types.ModuleType(name)'' -- build a fresh, empty module.

	Without this, ``module'' inherits KeyValueDictionary's dict-style
	``__init__:'', which walks its argument as a sequence of key/value
	PAIRS.  Handed the string 'probe' it iterated the characters and then
	indexed into one, so ``types.ModuleType('probe')'' died on
	``Character at:'' -- surfacing as ValueError (``dictionary update
	sequence element #0 has length 1; 2 is required'') for a direct call,
	and as the UNCATCHABLE Smalltalk OffsetError ``object does not have
	varying instVars'' when a subclass reached it through
	``super().__init__(name)''.  That second shape is the one six uses
	(``class _LazyModule(types.ModuleType)''), and being uncatchable it
	could not be worked around from Python at all.

	Note this is a distinct creation path from Grail's ordinary modules,
	which are singletons of their OWN generated class and are built by
	``module class >> instance''.  A module made here belongs to whatever
	class the caller subclassed and is deliberately NOT registered as
	anyone's singleton -- it is a namespace object, which is exactly what
	callers of types.ModuleType want."

	self ___initName___: aName doc: None.
	^ None

]

{ #category : 'Grail-Initialization' }
module >> __init__: aName _: aDoc [
	"Two-argument form: ``types.ModuleType(name, doc)''."

	self ___initName___: aName doc: aDoc.
	^ None

]

{ #category : 'Grail-Protocol Refusal' }
module >> __ior__: other [
	<grailProtocolRefusal>
	"``m |= x'' is CPython's TypeError for |=.  See __or__:."

	^ NotImplemented

]

{ #category : 'Grail-Protocol Refusal' }
module >> __iter__ [
	<grailProtocolRefusal>
	"``iter(mod)'' raises CPython's catchable TypeError.  See __getitem__:."

	^ TypeError ___signal___: ('''' @env0:, (self @env0:___pyDnuTypeName___)
		@env0:, ''' object is not iterable')

]

{ #category : 'Grail-Protocol Refusal' }
module >> __len__ [
	<grailProtocolRefusal>
	"``len(mod)'' raises CPython's catchable TypeError.  See __getitem__:."

	^ TypeError ___signal___: ('object of type ''' @env0:, (self @env0:___pyDnuTypeName___)
		@env0:, ''' has no len()')

]

{ #category : 'Grail-Accessors' }
module >> __loader__ [
	"None-as-absent (cf. __path__) — a bare read must not raise when
	the slot is unset.

	A built-in module sets none of its own, so it answers the loader its spec
	names, BuiltinImporter (ModuleSpec >> loader), as CPython's
	``sys.__loader__'' does."

	| stored spec |
	stored := (self @env0:includesKey: #__loader__)
		ifTrue: [self @env0:at: #__loader__]
		ifFalse: [None].
	stored == None ifFalse: [^ stored].
	spec := self @env0:dynamicInstVarAt: #'__spec__'.
	((spec @env0:isKindOf: ModuleSpec)
		and: [(spec @env0:dynamicInstVarAt: #'loader') @env0:isNil])
			ifFalse: [^ None].
	^ spec loader

]

{ #category : 'Grail-Accessors' }
module >> __loader__: aValue [
	"``m.__loader__ = v''.  An imported module holds its loader in a dynamic
	instVar (importlib class >> ___initModuleAttrsFrom___:on:), which a read
	finds before this dictionary, so the store goes there when it is set:
	writing only the dictionary left every imported module answering the
	loader it was imported with, and importlib.util.LazyLoader's exec_module
	could not hand a module its real loader."

	(self @env0:dynamicInstVarAt: #'__loader__') == nil
		ifFalse: [^ self @env0:dynamicInstVarAt: #'__loader__' put: aValue].
	self @env0:at: #__loader__ put: aValue

]

{ #category : 'Grail-Accessors' }
module >> __name__ [
	"The module's dotted name.  Guard the dict read with includesKey: — an
	unguarded ``at:'' raises a raw Smalltalk LookupError for a module with
	no ``__name__'' slot, and a Smalltalk error is invisible to Python's
	``except AttributeError''.  ``builtins'' is exactly such a module, so
	``max.__module__'' (BoundMethod>>__module__ forwards to the receiving
	module's __name__) killed any caller that merely PROBED for it —
	functools.update_wrapper reads __module__ off the wrapped function
	inside a try/except AttributeError.

	The fallback is the module class's own name, which is where a built-in
	module's identity actually lives (Grail names the class after the
	module).  Python-defined modules always carry the dict entry, set at
	import time, so they never reach the fallback."

	| cls |
	(self @env0:includesKey: #__name__) ifTrue: [^ self @env0:at: #__name__].
	"...and only a BUILT-IN module's class names it.  An instance of ``module''
	itself, or of a Python subclass, without the entry is an UNINITIALIZED
	module -- ``ModuleType.__new__(ModuleType)'', whose __init__ has not run --
	and CPython says it has no __name__ (test_descr test_uninitialized_modules);
	its repr is then <module '?'>.  The fallback named it 'module'."
	cls := self @env0:class.
	(cls == module or: [cls ___grailIsPythonClass___]) ifTrue: [
		^ AttributeError ___signal___: 'module has no attribute ''__name__'''].
	"A built-in module whose Smalltalk class name is FLATTENED (``os_path''
	for os.path, ``html_entities'' for html.entities) must still report its
	real dotted name -- ``os.path.__name__'' is 'posixpath' in CPython, since
	os.path IS the posixpath module."
	(self @env0:class ___pythonModuleAttrIdentity___)
		@env0:ifNotNil: [:___id | ^ (___id @env0:at: 1)].
	^ self @env0:class @env0:name @env0:asString

]

{ #category : 'Grail-Accessors' }
module >> __name__: aValue [
	"An exec() of source in the module's ``__dict__'' leaves the name in a dynamic
	instVar as well, which a read finds first (see __loader__:)."

	(self @env0:dynamicInstVarAt: #'__name__') == nil
		ifFalse: [self @env0:dynamicInstVarAt: #'__name__' put: aValue].
	self @env0:at: #__name__ put: aValue

]

{ #category : 'Grail-Comparison' }
module >> __ne__: other [
	"The negation of __eq__ above, and here for the same reason: __ne__: was
	inherited from dict too, so it answered the CONTENTS comparison's
	negation.  Punts in the same case __eq__: punts, so the reflected
	__ne__ still gets its turn."

	(self @env0:== other) ifTrue: [^ false].
	^ NotImplemented

]

{ #category : 'Grail-Protocol Refusal' }
module >> __or__: other [
	<grailProtocolRefusal>
	"``m | x'' is CPython's TypeError: a module defines no __or__.  module
	inherited KeyValueDictionary's PEP 584 merge, which read the kernel
	dictionary's slots, and its __ror__ made ``{} | m'' merge them too (#3066).
	NotImplemented lets the other operand's reflected method decide."

	^ NotImplemented

]

{ #category : 'Grail-Accessors' }
module >> __package__ [
	"None-as-absent (cf. __path__) — top-level modules have no package."

	^ (self @env0:includesKey: #__package__)
		ifTrue: [self @env0:at: #__package__]
		ifFalse: [None]

]

{ #category : 'Grail-Accessors' }
module >> __package__: aValue [
	"See __name__:."

	(self @env0:dynamicInstVarAt: #'__package__') == nil
		ifFalse: [self @env0:dynamicInstVarAt: #'__package__' put: aValue].
	self @env0:at: #__package__ put: aValue

]

{ #category : 'Grail-Accessors' }
module >> __path__ [
	"The module's __path__: a loader's (module >> __path__:, in the
	dictionary) or one the module body assigned (a dynamic instVar).  Only a
	package has one.

	ANY OTHER MODULE HAS NONE, and reading it misses as any absent name does
	(___unboundDefAttrLoad___:): the module's own __getattr__ if it has one,
	else CPython's ``module 'x' has no attribute '__path__''' AttributeError.
	It answered None, so ``hasattr(m, '__path__')'' -- CPython's test for a
	package -- was true of every module, and a reader handed the None searched
	sys.path instead: pkgutil.iter_modules(json.decoder.__path__) listed every
	top-level module there is, pydoc and django's module_has_submodule took a
	module for a package, and doctest iterated None (#2709).  Grail's own
	readers (importlib class >> ___isPackageForFromlist___:,
	___parentSearchPathFor___:, builtins >> ___isPackage___:) catch the error."

	| v |
	(self @env0:includesKey: #'__path__') ifTrue: [^ self @env0:at: #'__path__'].
	v := self @env0:dynamicInstVarAt: #'__path__'.
	v == nil ifFalse: [^ v].
	^ self ___unboundDefAttrLoad___: #'__path__'

]

{ #category : 'Grail-Accessors' }
module >> __path__: aValue [
	self @env0:at: #__path__ put: aValue

]

{ #category : 'Grail-Printing' }
module >> __repr__ [
	"CPython's module repr -- importlib._bootstrap._module_repr and
	_module_repr_from_spec, branch for branch:

	    <module 'sys' (built-in)>                 spec with an origin, no location
	    <module 'p.p.p' from '/.../p.py'>         spec with a location
	    <module 'x' (namespace) from ['a']>       spec, no origin, a NamespaceLoader
	    <module 'x' (<loader repr>)>              spec, no origin, any other loader
	    <module 'x'>                              spec with neither origin nor loader
	    <module 'x' from '/path'>                 no spec, but a __file__
	    <module 'x' (<loader repr>)>              no spec, no __file__, a __loader__

	The loader branches were missing, so a module that names its loader printed
	as a bare ``<module 'x'>'' (test_module's six test_module_repr_with_*loader*
	tests).  A spec with no name prints '?', as CPython's does, rather than the
	module's own __name__.

	A module is a SymbolDictionary underneath, so without this it printed its
	whole namespace as a dict -- repr(sys) was two thousand characters of
	``{'version': ...''.  test_reprlib's LongReprTest.test_module asserts both
	shapes.  Each read is guarded, as CPython's is: a repr must not raise
	because a module's dunders are odd."

	| rep read name spec loader origin file |
	rep := [:obj | ((Python @env0:at: #builtins) @env1:instance @env1:repr: obj) @env0:asString].
	read := [:obj :sym :default | [obj ___pyAttrLoad___: sym]
		@env0:on: AbstractException do: [:ex | ex @env0:return: default]].
	loader := read value: self value: #'__loader__' value: None.
	spec := read value: self value: #'__spec__' value: None.
	(spec ___isTruthy___) ifTrue: [
		| specName |
		specName := read value: spec value: #name value: None.
		specName == None ifTrue: [specName := '?'].
		origin := read value: spec value: #origin value: None.
		origin == None ifTrue: [
			loader := read value: spec value: #loader value: None.
			loader == None ifTrue: [
				^ '<module ' @env0:, (rep value: specName) @env0:, '>'].
			(self ___isNamespaceLoader___: loader) ifTrue: [
				| path |
				path := list ___new___.
				path extend: (read value: loader value: #'_path' value: #()).
				^ '<module ' @env0:, (rep value: specName) @env0:, ' (namespace) from '
					@env0:, (rep value: path) @env0:, '>'].
			^ '<module ' @env0:, (rep value: specName) @env0:, ' ('
				@env0:, (rep value: loader) @env0:, ')>'].
		((read value: spec value: #'has_location' value: false) ___isTruthy___) ifTrue: [
			^ '<module ' @env0:, (rep value: specName)
				@env0:, ' from ' @env0:, (rep value: origin) @env0:, '>'].
		"CPython's own last branch prints spec.name, not the '?' it substituted."
		^ '<module ' @env0:, (rep value: (read value: spec value: #name value: None))
			@env0:, ' (' @env0:, (origin __str__) @env0:asString
			@env0:, ')>'].
	name := read value: self value: #'__name__' value: '?'.
	file := [self ___pyAttrLoad___: #'__file__']
		@env0:on: AbstractException do: [:ex | ex @env0:return: self].
	file == self ifFalse: [
		^ '<module ' @env0:, (rep value: name)
			@env0:, ' from ' @env0:, (rep value: file) @env0:, '>'].
	loader == None ifTrue: [^ '<module ' @env0:, (rep value: name) @env0:, '>'].
	^ '<module ' @env0:, (rep value: name) @env0:, ' (' @env0:, (rep value: loader) @env0:, ')>'

]

{ #category : 'Grail-Protocol Refusal' }
module >> __reversed__ [
	<grailProtocolRefusal>
	"``reversed(mod)'' raises CPython's catchable TypeError.  KeyValueDictionary's
	answered a list iterator over the kernel dictionary's slots.  See
	__getitem__:."

	^ TypeError ___signal___: ('''' @env0:, (self @env0:___pyDnuTypeName___)
		@env0:, ''' object is not reversible')

]

{ #category : 'Grail-Protocol Refusal' }
module >> __ror__: other [
	<grailProtocolRefusal>
	"``x | m'' is CPython's TypeError unless x's own __or__ takes a module.
	See __or__:."

	^ NotImplemented

]

{ #category : 'Grail-Attribute Access' }
module >> __setattr__: aName _: aValue [
	"``m.x = v'' as codegen emits it -- and the path that actually matters for
	reviving a deleted name.

	An assignment to a module attribute compiles to ``__setattr__'', not to
	___pyAttrStore___, so hooking only the latter left ``sys.stdout = f''
	after a ``del sys.stdout'' still raising.  Both are hooked; this is the
	one the language uses."

	self ___unmarkGlobalDeleted___: aName @env0:asString @env0:asSymbol.
	(self ___isAnnotationAttribute___: aName) ifTrue: [
		^ self ___storeAnnotationAttribute___: aName value: aValue].
	^ super __setattr__: aName _: aValue

]

{ #category : 'Grail-Protocol Refusal' }
module >> __setitem__: key _: value [
	<grailProtocolRefusal>
	"``mod[k] = v'' raises CPython's catchable TypeError.  It used to
	store k, and the store read back as a module attribute.  See __getitem__:."

	^ TypeError ___signal___: ('''' @env0:, (self @env0:___pyDnuTypeName___)
		@env0:, ''' object does not support item assignment')

]

{ #category : 'Grail-Accessors' }
module >> __spec__ [
	"None-as-absent (cf. __path__) — a bare read must not raise when
	the slot is unset."

	^ (self @env0:includesKey: #__spec__)
		ifTrue: [self @env0:at: #__spec__]
		ifFalse: [None]

]

{ #category : 'Grail-Accessors' }
module >> __spec__: aValue [
	"``m.__spec__ = v'', where a read finds it: in the dynamic instVar an
	imported module holds its spec in, as module >> __loader__: says."

	(self @env0:dynamicInstVarAt: #'__spec__') == nil
		ifFalse: [^ self @env0:dynamicInstVarAt: #'__spec__' put: aValue].
	self @env0:at: #__spec__ put: aValue

]

{ #category : 'Python-Mutation Methods' }
module >> update: other [
	"Merge ``other`` (a dict-like) into this module's namespace.  Used by
	Python sources that call `globals().update(...)`.  CallAst rewrites
	bare `globals()` to `self` for module-method context, so this lands
	on a module instance.

	Phase A: writes go to dynamic-instVar storage (the canonical home
	for module globals after the SymbolDictionary fast-path was
	removed).  NameAst codegen reads from the same store, so a name
	injected here via `globals().update({'X': 1})` is visible to any
	subsequent bare ``X'' reference in the module body."

	| isDict |
	isDict := other isKindOf: dict.
	isDict ifTrue: [
		other @env0:keysAndValuesDo: [:key :value |
			self @env0:dynamicInstVarAt: key @env0:asSymbol put: value
		]
	] ifFalse: [
		"Iterable of (key, value) pairs"
		other @env0:do: [:pair |
			self @env0:dynamicInstVarAt: (pair @env0:at: 1) @env0:asSymbol put: (pair @env0:at: 2)
		]
	]

]

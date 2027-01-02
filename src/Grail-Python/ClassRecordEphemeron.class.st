"
gc.collect() for classes (#3308).

A class Grail builds at run time is anonymous, so Grail records it in
session registries: its bases and MRO, its direct subclasses, the caches its
attribute reads fill.  Each holds the class strongly, where CPython's
tp_subclasses is weak, so a class nothing else referred to lived until logout.

The registries are read on hot paths, so they stay ordinary dictionaries and
sets.  Instead, gc.collect() (WeakReference class >> _collect) takes the
records of every class this session made OUT of them, each class's own into one
of these ephemerons keyed by the class, collects, and puts back the records of
the classes that survived.  An ephemeron's value may refer to its key, as an MRO
does, and a class reached only through a live class's record survives.

THREE THINGS KEEP THE WINDOW SAFE, during which no class has its records:

* no Python runs in it.  A weak reference's callback runs as its ephemeron is
  mourned, inside the collection, so WeakReferenceHolder hands it to
  _deferCallbackOf: until the records are back;
* a dying object's __del__ needs its class whole.  When the collection queued
  any hook, EVERY record goes back, the hooks run, and the sweep is repeated;
* the records go back in an ensure block.

A COMMITTED class is never touched.  Its records name what the session read
from the repository, and #Module_pinnedClasses must keep it in memory.

What else holds a class, on 4.0.0.a8 and alpha.11, is the VM's own: the IR of
the last method compiled (session state 19) and the lookup caches.  Both are
cleared before the full collection (_fullCollection).

NOT FREED: a class type() makes while a module is first imported, which the
canonical registry enters in the repository so that the module can be stored; a
namedtuple class, whose methods' finished builders are soft references, cleared
only when memory runs short; a class whose method another class was given
(``type('D', (), {'m': C.m})'', or a dataclass(slots=True) with a method), since
the method is compiled in the first; and, in a session that never calls gc.collect(),
every class.
"
Class {
	#name : 'ClassRecordEphemeron',
	#superclass : 'Object',
	#instVars : [
		'pyClass',
		'entries',
		'fired'
	],
	#category : 'Grail-Weak'
}

{ #category : 'Grail-Weak-finalization' }
ClassRecordEphemeron class >> _bucketsIn: aDictionary records: records byClass: byClass [
	"Take the session's classes out of the ORDERED collections aDictionary
	holds as values -- importlib's subclass registry, base -> its direct
	subclasses in creation order.  Answers {collection. elements} pairs for
	_refill:, where each class taken is replaced by its ephemeron."

	| answer |
	answer := OrderedCollection new.
	aDictionary valuesDo: [:bucket |
		((bucket isKindOf: OrderedCollection)
			and: [bucket anySatisfy: [:c | self _isSessionClass: c]]) ifTrue: [
				| elements |
				elements := bucket asArray collect: [:c |
					(self _isSessionClass: c)
						ifTrue: [self _recordFor: c in: records byClass: byClass]
						ifFalse: [c]].
				answer add: { bucket. elements }.
				bucket size: 0]].
	^ answer

]

{ #category : 'Grail-Weak-finalization' }
ClassRecordEphemeron class >> _deferCallbackOf: aHolder [
	"Inside a sweep, or _holdingCallbacksDo:, keep aHolder's callback for its
	end and answer true."

	| deferred |
	deferred := SessionTemps current at: #'GrailClassSweep' otherwise: nil.
	deferred == nil ifTrue: [
		deferred := SessionTemps current at: #'GrailHeldCallbacks' otherwise: nil].
	deferred == nil ifTrue: [^ false].
	deferred add: aHolder.
	^ true

]

{ #category : 'Grail-Weak-finalization' }
ClassRecordEphemeron class >> _detachInto: records buckets: buckets [
	"Move every session class's records out of the registries.  A method of its
	own, so that its frame -- whose temps hold classes -- is gone before the
	collection."

	| temps byClass |
	temps := SessionTemps current.
	byClass := IdentityKeyValueDictionary new.
	#( #'GrailSubclassRegistry' ) do: [:name |
		(temps at: name otherwise: nil) ifNotNil: [:reg |
			buckets addAll: (self _bucketsIn: reg records: records byClass: byClass)]].
	self _registryNames do: [:name |
		(temps at: name otherwise: nil) ifNotNil: [:reg |
			self _takeFrom: reg records: records byClass: byClass]].
	self _functionTableNames do: [:name |
		(temps at: name otherwise: nil) ifNotNil: [:table |
			self _takeFrom: table _owned records: records byClass: byClass]].
	self _takeBuildersInto: records byClass: byClass.
	"module name -> {base. subclass} pairs."
	(temps at: #'GrailSubclassOrigins' otherwise: nil) ifNotNil: [:reg |
		reg valuesDo: [:trail |
			(trail select: [:pair | self _isSessionClass: (pair at: 2)]) do: [:pair |
				(self _recordFor: (pair at: 2) in: records byClass: byClass)
					_addEntry: { trail. pair }.
				trail removeIdentical: pair]]]

]

{ #category : 'Grail-Weak-finalization' }
ClassRecordEphemeron class >> _fullCollection [
	"A mark-sweep that compacts code and permanent space too, which is where a
	class and its methods live (System class >> _vmMarkSweepCode), with the
	VM's own two references to recent classes cleared first, and two kinds of
	cache that hold methods: the table of known method calls (PyKnownCall), and
	what tracebacks and frame walks learned of a method."

	WeakReference _flushProcessStackAreas.
	System __sessionStateAt: 19 put: nil.
	PyKnownCall forgetAll.
	BaseException ___forgetMethodCaches___.
	Object _clearLookupCaches: 0.
	Object _clearLookupCaches: 1.
	System _vmMarkSweepCode.
	GcFinalizeNotification new _finalizeEphemerons

]

{ #category : 'Grail-Weak-finalization' }
ClassRecordEphemeron class >> _functionTableNames [
	"The GrailMethodTables of the functions a class's methods define, its
	__annotate__ among them: what a def stamps on its function, and the code
	object.  Keyed by the method of the function's block, which holds the class
	the def is in.

	Not caches: a live function needs its entry, and under native code the VM
	does not see that the function holds its method (GrailMethodTable), so it
	can report the class dead all the same.  _putBackLiveFunctionsOf: keeps
	those."

	^ #( #'GrailBlockMethodCodes' #'___ExecBlockStaticSlotsTable___' )

]

{ #category : 'Grail-Weak-finalization' }
ClassRecordEphemeron class >> _holdingCallbacksDo: aBlock [
	"Evaluate aBlock, and only then the callbacks of the weak references whose
	objects died meanwhile."

	| temps held |
	temps := SessionTemps current.
	(temps at: #'GrailHeldCallbacks' otherwise: nil) == nil ifFalse: [^ aBlock value].
	held := OrderedCollection new.
	temps at: #'GrailHeldCallbacks' put: held.
	^ aBlock ensure: [
		temps removeKey: #'GrailHeldCallbacks' ifAbsent: [nil].
		held do: [:holder | holder _runCallback]]

]

{ #category : 'Grail-Weak-finalization' }
ClassRecordEphemeron class >> _isSessionClass: anObject [
	"Is anObject a class (or metaclass) this session made and has not
	committed?"

	^ (anObject isKindOf: Behavior) and: [anObject isCommitted not]

]

{ #category : 'Grail-Weak-finalization' }
ClassRecordEphemeron class >> _ownerOf: anObject [
	"The session class whose record anObject belongs to: itself, or for a
	compiled method, or a block's, the class it is installed in.  nil for
	anything else."

	| owner |
	owner := (anObject isKindOf: GsNMethod)
		ifTrue: [anObject inClass]
		ifFalse: [anObject].
	^ (self _isSessionClass: owner) ifTrue: [owner] ifFalse: [nil]

]

{ #category : 'Grail-Weak-finalization' }
ClassRecordEphemeron class >> _putBackLiveFunctionsOf: records [
	"records are those of classes that died.  Put back the entries of their
	functions that are still in memory (_functionTableNames), found by looking
	through the session's memory for blocks: under a millisecond, and only when
	such a class had one."

	| temps tables taken blockClasses live |
	temps := SessionTemps current.
	tables := IdentitySet new.
	self _functionTableNames do: [:name |
		(temps at: name otherwise: nil) ifNotNil: [:table | tables add: table _owned]].
	taken := OrderedCollection new.
	records do: [:each | taken addAll: (each _entriesIn: tables)].
	taken isEmpty ifTrue: [^ self].
	blockClasses := #( #ExecBlock #ExecBlock0 #ExecBlock1 #ExecBlock2 #ExecBlock3
		#ExecBlock4 #ExecBlock5 #ExecBlockN )
			collect: [:name | Globals at: name otherwise: nil].
	live := IdentitySet new.
	(SystemRepository listInstancesInMemory:
		(blockClasses reject: [:each | each == nil])) do: [:blocks |
			blocks do: [:each | live add: each method]].
	taken do: [:entry | (live includes: (entry at: 2)) ifTrue: [
		(entry at: 1) at: (entry at: 2) put: (entry at: 3)]]

]

{ #category : 'Grail-Weak-finalization' }
ClassRecordEphemeron class >> _recordFor: aClass in: records byClass: byClass [
	"The ephemeron holding aClass's records; a metaclass's go with its class's."

	| cls record |
	cls := aClass isMeta ifTrue: [aClass thisClass] ifFalse: [aClass].
	record := byClass at: cls otherwise: nil.
	record == nil ifTrue: [
		record := self new _setClass: cls.
		records add: record.
		byClass at: cls put: record].
	^ record

]

{ #category : 'Grail-Weak-finalization' }
ClassRecordEphemeron class >> _refill: buckets all: aBoolean [
	"Put back, in their order, the classes _bucketsIn:records:byClass: took
	that are to stay."

	buckets do: [:each | | bucket |
		bucket := each at: 1.
		(each at: 2) do: [:element |
			(element isKindOf: self)
				ifTrue: [(aBoolean or: [element _isLive]) ifTrue: [
					bucket add: element _pyClass]]
				ifFalse: [bucket add: element]]]

]

{ #category : 'Grail-Weak-finalization' }
ClassRecordEphemeron class >> _registryNames [
	"The SessionTemps entries that hold classes: a dictionary keyed by class,
	or with classes in its values, or a set of classes; or the same of a class's
	compiled methods, each of which holds its class (_ownerOf:).  Not the C
	shim's (#GrailShimWrapperMap and the rest), which stand for pointers C still
	holds.  The tables of a def inside a method are _functionTableNames'."

	^ #( #'GrailAbcAnswers' #'GrailAbcMetaclassGate'
		#'GrailBoundMethodCache' #'GrailClassBuilding'
		#'GrailClassCompileScopes' #'GrailClassDictDescriptors'
		#'GrailClassMetaclass' #'GrailClassMetaclassCallable'
		#'GrailClassReadProperties' #'GrailClearedTypeDescriptors'
		#'GrailEnumRegistry'
		#'GrailExposedBuiltinFor' #'GrailGetSetDescriptors'
		#'GrailMemberDescriptors'
		#'GrailMetaclassCall' #'GrailMethodAnnotateCache'
		#'GrailMethodAttrCache' #'GrailMethodCodeTables'
		#'GrailMethodTypeParamsCache'
		#'GrailMiRegistry' #'GrailModuleFunctionDefaults'
		#'GrailMroOverrideRegistry' #'GrailMroPending' #'GrailMroReachers'
		#'GrailOffChainClasses' #'GrailOffChainReachers'
		#'GrailPendingClassBases' #'GrailPendingNsImplicit'
		#'GrailPendingSelfSendOverrides' #'GrailSelfSendDispatchers'
		#'GrailSubclassRegistry' #'GrailUnannotatedFunctionAnnotationsCache'
		#'GrailUnboundMethodCache' #'GrailUnstampedMethodCodeTables'
		#'Module_pinnedClasses' )

]

{ #category : 'Grail-Weak-finalization' }
ClassRecordEphemeron class >> _sweep [
	"Collect once with no session class's records in the registries.  Answers
	whether the collection queued a hook, in which case nothing was dropped."

	| temps records buckets deferred revive |
	temps := SessionTemps current.
	records := OrderedCollection new.
	buckets := OrderedCollection new.
	deferred := OrderedCollection new.
	revive := true.
	temps at: #'GrailClassSweep' put: deferred.
	[self _detachInto: records buckets: buckets.
	self _fullCollection.
	revive := FinalizerEphemeron _queuedCount > 0]
		ensure: [
			records do: [:each | (revive or: [each _isLive]) ifTrue: [each _putBack]].
			revive ifFalse: [
				self _putBackLiveFunctionsOf: (records reject: [:each | each _isLive])].
			self _refill: buckets all: revive.
			records do: [:each | each _release].
			temps removeKey: #'GrailClassSweep' ifAbsent: [nil]].
	deferred do: [:holder | holder _runCallback].
	^ revive

]

{ #category : 'Grail-Weak-finalization' }
ClassRecordEphemeron class >> _takeBuildersInto: records byClass: byClass [
	"The IR code generator keeps the finished builder of a method to generate it
	again: for the next class a function's class statement makes
	(importlib ___irSharedMethodTable___), or for a copy, keyed by the method
	(___irBuilderCache___).  A builder names the class it last generated for,
	and is told the next one before it is used again, so it only has to let go
	of this one.  A cache entry goes with the class its method belongs to."

	| temps |
	temps := SessionTemps current.
	(temps at: #'___grailIRSharedMethods___' otherwise: nil) ifNotNil: [:shared |
		shared valuesDo: [:entry | (entry at: 2) ___irReleaseClass___]].
	(temps at: #'___grailIRBuilderCache___' otherwise: nil) ifNotNil: [:cache |
		cache keys asArray do: [:method | | builder owner |
			builder := cache at: method otherwise: nil.
			owner := method inClass.
			builder == nil ifFalse: [builder ___irReleaseClass___].
			(builder ~~ nil and: [self _isSessionClass: owner]) ifTrue: [
				(self _recordFor: owner in: records byClass: byClass)
					_addEntry: { cache. method. builder }.
				cache removeKey: method ifAbsent: [nil]]]]

]

{ #category : 'Grail-Weak-finalization' }
ClassRecordEphemeron class >> _takeFrom: aRegistry records: records byClass: byClass [
	"Move the session classes' entries out of aRegistry: a set's elements, and a
	dictionary's entries whose key, or else whose value, is one.  A class's
	compiled method counts as the class (_ownerOf:): a code object read from
	``C.m'' is recorded by the method it is the code of, and kept C alive for
	the session.

	A value that is a set of classes, or an Array of such sets (#GrailMroReachers:
	class -> the classes whose MRO reaches it), gives up its elements first, each
	to its OWN record.  Left in place they would live as long as the key, which
	is the base, and a base outlives the classes made from it."

	(aRegistry isKindOf: IdentitySet) ifTrue: [
		(aRegistry select: [:each | (self _ownerOf: each) ~~ nil]) do: [:each |
			(self _recordFor: (self _ownerOf: each) in: records byClass: byClass)
				_addEntry: { aRegistry. each }.
			aRegistry remove: each].
		^ self].
	(aRegistry isKindOf: AbstractDictionary) ifFalse: [^ self].
	aRegistry keys asArray do: [:key | | value owner |
		value := aRegistry at: key.
		owner := self _ownerOf: key.
		owner == nil ifTrue: [
			(self _isSessionClass: value) ifTrue: [owner := value]].
		(value isKindOf: IdentitySet) ifTrue: [
			self _takeFrom: value records: records byClass: byClass].
		(value isKindOf: Array) ifTrue: [
			value do: [:each | (each isKindOf: IdentitySet) ifTrue: [
				self _takeFrom: each records: records byClass: byClass]]].
		owner == nil ifFalse: [
				(self _recordFor: owner in: records byClass: byClass)
					_addEntry: { aRegistry. key. value }.
				aRegistry removeKey: key]]

]

{ #category : 'Grail-Weak-finalization' }
ClassRecordEphemeron class >> collect [
	"gc.collect(): free what nothing refers to, the session's classes included.
	A sweep that queued a __del__ or a finalizer dropped no class, so those run
	and the sweep is repeated, at most twice more: each round's hooks may
	free something that has one of its own.

	Called from inside a sweep or a hook it is the ordinary collection, since
	the records of the classes in use there must stay."

	| temps rounds |
	temps := SessionTemps current.
	((temps at: #'GrailClassSweep' otherwise: nil) ~~ nil
		or: [(temps at: #'GrailFinalizerRunning' otherwise: false) == true])
			ifTrue: [^ WeakReference @env1:___collectUnreachable___].
	FinalizerEphemeron _runPending.
	rounds := 0.
	[rounds := rounds + 1.
	self _sweep and: [rounds < 3]]
		whileTrue: [FinalizerEphemeron _runPending]

]

{ #category : 'Grail-Weak-private' }
ClassRecordEphemeron >> _addEntry: anArray [
	"{set. element}, {ordered collection. element} or {dictionary. key. value}."

	entries add: anArray

]

{ #category : 'Grail-Weak-testing' }
ClassRecordEphemeron >> _entriesIn: dictionaries [

	^ entries select: [:each | each size = 3 and: [dictionaries includes: (each at: 1)]]

]

{ #category : 'Grail-Weak-testing' }
ClassRecordEphemeron >> _isLive [
	^ fired not

]

{ #category : 'Grail-Weak-private' }
ClassRecordEphemeron >> _putBack [
	entries do: [:each |
		each size == 3
			ifTrue: [(each at: 1) at: (each at: 2) put: (each at: 3)]
			ifFalse: [(each at: 1) add: (each at: 2)]]

]

{ #category : 'Grail-Weak-accessing' }
ClassRecordEphemeron >> _pyClass [
	^ pyClass

]

{ #category : 'Grail-Weak-private' }
ClassRecordEphemeron >> _release [
	self beEphemeron: false.
	pyClass := nil.
	entries := nil

]

{ #category : 'Grail-Weak-private' }
ClassRecordEphemeron >> _setClass: aClass [
	pyClass := aClass.
	entries := OrderedCollection new.
	fired := false.
	self beEphemeron: true

]

{ #category : 'Grail-Weak-finalization' }
ClassRecordEphemeron >> mourn [
	"Nothing but ephemerons refers to the class.  Only note it: the sweep
	decides, because a queued __del__ still needs the class
	(ClassRecordEphemeron class >> _sweep)."

	fired := true

]

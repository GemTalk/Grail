Extension { #name : 'gc' }

{ #category : 'Grail-Private' }
gc >> ___atomicTypes___ [
	"The types whose EXACT instances CPython's collector does not track
	(Doc/library/gc.rst, is_tracked): the atoms.  Each is the class
	``type(x)'' answers for such an x -- ``___pyMetaclass___'' answers Integer
	for every int, Unicode7 for every str, whatever class holds it."

	^ { Integer. Boolean. Float. complex. Unicode7. ByteArray. bytearray.
		Interval. NoneType. ellipsis. NotImplementedType }

]

{ #category : 'Grail-Private' }
gc >> ___noKeywords___: kwargs in: aName [
	"CPython's gc functions that take only positional arguments refuse any
	keyword."

	(kwargs == nil or: [kwargs @env0:isEmpty]) ifTrue: [^ self].
	^ TypeError ___signal___: aName @env0:, '() takes no keyword arguments'

]

{ #category : 'Grail-Private' }
gc >> ___stateAt___: aKey ifAbsent: aBlock [
	"Per-session state: CPython's is per process, and a Grail session is
	one.  Kept in SessionTemps, so that disabling the collector, or setting
	debug flags, never commits."

	^ SessionTemps @env0:current @env0:at: aKey ifAbsent: aBlock

]

{ #category : 'Grail-Private' }
gc >> ___stateAt___: aKey put: aValue [
	SessionTemps @env0:current @env0:at: aKey put: aValue.
	^ aValue

]

{ #category : 'Grail-Built-in Functions' }
gc >> _collect: positional kw: kwargs [
	"collect(generation=2), called with a keyword."

	| generation |
	positional @env0:size @env0:> 1 ifTrue: [
		^ TypeError ___signal___: 'collect() takes at most 1 argument ('
			@env0:, positional @env0:size @env0:printString @env0:, ' given)'].
	generation := positional @env0:isEmpty ifTrue: [2] ifFalse: [positional @env0:at: 1].
	(kwargs == nil or: [kwargs @env0:isEmpty]) ifFalse: [
		kwargs @env0:keysDo: [:k |
			k @env0:asString @env0:= 'generation' ifFalse: [
				^ TypeError ___signal___: 'collect() got an unexpected keyword argument '''
					@env0:, k @env0:asString @env0:, '''']].
		positional @env0:isEmpty ifFalse: [
			^ TypeError ___signal___: 'argument for collect() given by name (''generation'') and position (1)'].
		generation := kwargs @env0:at: 'generation'].
	^ self collect: generation

]

{ #category : 'Grail-Built-in Functions' }
gc >> _get_objects: positional kw: kwargs [
	"get_objects(generation=None), called with a keyword."

	^ list @env0:new

]

{ #category : 'Grail-Built-in Functions' }
gc >> _get_referents: positional kw: kwargs [
	"get_referents(*objs) with more than one object."

	self ___noKeywords___: kwargs in: 'get_referents'.
	^ list @env0:new

]

{ #category : 'Grail-Built-in Functions' }
gc >> _get_referrers: positional kw: kwargs [
	"get_referrers(*objs) with more than one object."

	self ___noKeywords___: kwargs in: 'get_referrers'.
	^ list @env0:new

]

{ #category : 'Grail-Built-in Functions' }
gc >> _set_threshold: positional kw: kwargs [
	"set_threshold(threshold0[, threshold1[, threshold2]]).  The thresholds
	are not stored: there is no collector for them to drive, and
	get_threshold answers fixed values."

	self ___noKeywords___: kwargs in: 'set_threshold'.
	positional @env0:isEmpty ifTrue: [
		^ TypeError ___signal___: 'set_threshold() takes at least 1 argument (0 given)'].
	^ None

]

{ #category : 'Grail-Built-in Functions' }
gc >> collect [
	"collect() -- generation 2, the full collection."

	^ self collect: 2

]

{ #category : 'Grail-Built-in Functions' }
gc >> collect: generation [
	"collect(generation).  GemStone has no CPython-style cyclic collector to
	drive, but it does have real weak references (ephemerons).  Code calling
	gc.collect() is almost always about to check that something is
	observably gone -- a weakref answering None, a finalizer having run -- so
	this drives the collector Grail has: a GemStone in-memory collection,
	then the ephemeron finalization queue (what _weakref._collect does).  As
	a no-op it left every such check looking like a leak (test_functools
	test_lru_cache_weakrefable).

	Answers 0.  CPython answers the number of unreachable objects it found,
	which GemStone does not report, and inventing a number would be worse."

	WeakReference @env1:_collect.
	^ 0

]

{ #category : 'Grail-Built-in Functions' }
gc >> disable [
	"disable() -- recorded for isenabled(); there is no collector to stop."

	self ___stateAt___: #'___GrailGcEnabled___' put: false.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
gc >> enable [
	self ___stateAt___: #'___GrailGcEnabled___' put: true.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
gc >> freeze [
	^ None

]

{ #category : 'Grail-Built-in Functions' }
gc >> get_count [
	^ tuple @env0:withAll: #(0 0 0)

]

{ #category : 'Grail-Built-in Functions' }
gc >> get_count_deprecated [
	"Kept from gc.py, which had it."

	^ tuple @env0:withAll: #(0 0 0)

]

{ #category : 'Grail-Built-in Functions' }
gc >> get_debug [
	^ self ___stateAt___: #'___GrailGcDebug___' ifAbsent: [0]

]

{ #category : 'Grail-Built-in Functions' }
gc >> get_objects [
	"get_objects(generation=None) -- nothing: Grail does not enumerate the
	GemStone heap."

	^ list @env0:new

]

{ #category : 'Grail-Built-in Functions' }
gc >> get_objects: generation [
	^ list @env0:new

]

{ #category : 'Grail-Built-in Functions' }
gc >> get_referents [
	^ list @env0:new

]

{ #category : 'Grail-Built-in Functions' }
gc >> get_referents: anObject [
	"get_referents(*objs) -- nothing: Grail does not enumerate references."

	^ list @env0:new

]

{ #category : 'Grail-Built-in Functions' }
gc >> get_referrers [
	^ list @env0:new

]

{ #category : 'Grail-Built-in Functions' }
gc >> get_referrers: anObject [
	"get_referrers(*objs) -- nothing: Grail does not enumerate references."

	^ list @env0:new

]

{ #category : 'Grail-Built-in Functions' }
gc >> get_stats [
	^ list @env0:new

]

{ #category : 'Grail-Built-in Functions' }
gc >> get_threshold [
	^ tuple @env0:withAll: #(700 10 10)

]

{ #category : 'Grail-Initialization' }
gc >> initialize [
	"The module's data attributes, as CPython's gc has them: the two lists a
	program may read or change, and the set_debug flags."

	self @env0:at: #garbage put: list @env0:new.
	self @env0:at: #callbacks put: list @env0:new.
	self @env0:at: #DEBUG_STATS put: 1.
	self @env0:at: #DEBUG_COLLECTABLE put: 2.
	self @env0:at: #DEBUG_UNCOLLECTABLE put: 4.
	self @env0:at: #DEBUG_SAVEALL put: 32.
	self @env0:at: #DEBUG_LEAK put: 38

]

{ #category : 'Grail-Built-in Functions' }
gc >> is_tracked: anObject [
	"is_tracked(obj).  CPython's answer is whether its cycle collector
	tracks the object, and its documented rule is that instances of atomic
	types are not tracked while containers and user-defined objects are.
	Grail has no such collector -- GemStone reclaims everything -- so the
	rule IS the answer.

	EXACT types: an instance of a user subclass of int has a __dict__ and is
	tracked in CPython.  The empty tuple is a static singleton there,
	untracked.  Where CPython untracks a container as an optimisation -- a
	tuple of atoms after a collection, a struct_time C code built -- this
	still says True (test_structseq's test_replace_gc_tracked asserts a
	struct_time holding a list is tracked)."

	| aType |
	aType := anObject ___pyMetaclass___.
	(aType == tuple and: [anObject @env0:size == 0]) ifTrue: [^ false].
	^ (self ___atomicTypes___ @env0:includesIdentical: aType) == false

]

{ #category : 'Grail-Built-in Functions' }
gc >> isenabled [
	^ self ___stateAt___: #'___GrailGcEnabled___' ifAbsent: [true]

]

{ #category : 'Grail-Built-in Functions' }
gc >> set_debug: flags [
	"set_debug(flags) -- recorded for get_debug(); there is no collector to
	report on."

	self ___stateAt___: #'___GrailGcDebug___' put: flags.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
gc >> set_threshold: threshold0 [
	^ None

]

{ #category : 'Grail-Built-in Functions' }
gc >> unfreeze [
	^ None

]

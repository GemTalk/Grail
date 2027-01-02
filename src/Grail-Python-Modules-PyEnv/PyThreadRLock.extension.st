Extension { #name : 'PyThreadRLock' }

{ #category : 'Grail-Introspection' }
PyThreadRLock class >> __module__ [
	"CPython's RLock is _thread's: ``_thread.RLock'' is the name its repr,
	pickle and pydoc read."

	^ '_thread'

]

{ #category : 'Grail-Introspection' }
PyThreadRLock class >> __name__ [
	^ self @env0:== PyThreadRLock
		ifTrue: ['RLock']
		ifFalse: [super __name__]

]

{ #category : 'Grail-Instantiation' }
PyThreadRLock class >> __new__ [
	"``_thread.RLock()'', which threading.RLock() answers (#3390)."

	^ self @env0:create

]

{ #category : 'Grail-Instantiation' }
PyThreadRLock class >> __new__: anObject [
	"``_thread.RLock(x)'', or an explicit ``_thread.RLock.__new__(cls)''.
	CPython's rlock_new ignores its arguments; threading.RLock() is what
	warns about them.  Object's __new__: read x as the class to make."

	((anObject @env0:isKindOf: Behavior)
		and: [anObject == self or: [anObject @env0:inheritsFrom: self]])
			ifTrue: [^ anObject @env0:create].
	^ self @env0:create

]

{ #category : 'Grail-Introspection' }
PyThreadRLock class >> __qualname__ [
	^ self @env0:== PyThreadRLock
		ifTrue: ['RLock']
		ifFalse: [super __qualname__]

]

{ #category : 'Grail-Instantiation' }
PyThreadRLock class >> _new: positional kw: keywords [
	"Keywords, or more than one positional: ignored, as in __new__:."

	^ self @env0:create

]

{ #category : 'Grail-Lock' }
PyThreadRLock >> __enter__ [
	"True, as acquire() answers."

	self @env0:_take.
	^ true

]

{ #category : 'Grail-Lock' }
PyThreadRLock >> __exit__: excType _: excValue _: tb [
	self @env0:_drop.
	^ None

]

{ #category : 'Grail-Introspection' }
PyThreadRLock >> __repr__ [
	"``<locked _thread.RLock object owner=... count=... at 0x...>'', CPython's
	words, with the owner as _thread.get_ident answers it, 0 when unheld."

	| typeName |
	typeName := self @env0:class == PyThreadRLock
		ifTrue: ['_thread.RLock']
		ifFalse: [(self @env0:class @env1:___pyAttrLoad___: #'__name__') @env0:asString].
	^ ('<' @env0:, (owner == nil ifTrue: ['unlocked'] ifFalse: ['locked'])
		@env0:, ' ' @env0:, typeName
		@env0:, ' object owner='
		@env0:, (owner == nil ifTrue: [0] ifFalse: [owner @env0:asOop]) @env0:printString
		@env0:, ' count=' @env0:, (count == nil ifTrue: [0] ifFalse: [count]) @env0:printString
		@env0:, ' at 0x' @env0:, (self ___pyId___ @env0:printStringRadix: 16) @env0:asLowercase
		@env0:, '>') @env0:asUnicodeString

]

{ #category : 'Grail-Lock' }
PyThreadRLock >> _acquire_restore: state [
	"Condition.wait's second hook: take the lock again at the depth
	_release_save answered, (count, owner).  The owner is the caller, which
	in Condition is the thread that saved it."

	PyProcessSignals @env0:___waitOn___: self @env0:_sem.
	owner := self @env0:_caller.
	count := state @env0:at: 1.
	PyThreadLock @env0:___hold___: self.
	^ None

]

{ #category : 'Grail-Lock' }
PyThreadRLock >> _acquire: positional kw: kwargs [
	"``acquire(blocking=True, timeout=-1)'', by position or by name, checked as
	a lock's is (PyThreadLock class >> ___acquireTimeout___:kw:).  A re-entrant
	acquire by the owner never waits."

	| taken |
	taken := self @env0:_take: (PyThreadLock ___acquireTimeout___: positional kw: kwargs).
	_thread @env0:___runPendingSignals___.
	^ taken

]

{ #category : 'Grail-Lock' }
PyThreadRLock >> _is_owned [
	"CPython's private predicate: does the calling thread hold this lock?
	Condition asks it before a wait or a notify."

	^ owner ~~ nil and: [owner == self @env0:_caller]

]

{ #category : 'Grail-Lock' }
PyThreadRLock >> _recursion_count [
	"How many times the calling thread holds this lock: 0 when another
	thread holds it or none does, as CPython's."

	^ (owner ~~ nil and: [owner == self @env0:_caller])
		ifTrue: [count]
		ifFalse: [0]

]

{ #category : 'Grail-Lock' }
PyThreadRLock >> _release_save [
	"Condition.wait's first hook: leave every level of the hold at once, so a
	waiter that holds the lock twice does not wait holding it, and answer
	(count, owner) for _acquire_restore: to put back.  Like CPython's it asks
	only that the lock is held, not by whom."

	| state |
	self @env0:_sem.
	(count == nil or: [count @env0:= 0]) ifTrue: [
		^ (Python @env0:at: #RuntimeError)
			___signal___: 'cannot release un-acquired lock'].
	state := tuple @env0:withAll: { count. owner @env0:asOop }.
	owner := nil.
	count := 0.
	PyThreadLock @env0:___letGo___: self.
	sem @env0:signal.
	^ state

]

{ #category : 'Grail-Lock' }
PyThreadRLock >> acquire [
	self @env0:_take.
	_thread @env0:___runPendingSignals___.
	^ true

]

{ #category : 'Grail-Lock' }
PyThreadRLock >> locked [
	^ self @env0:_sem @env0:isLocked

]

{ #category : 'Grail-Lock' }
PyThreadRLock >> release [
	self @env0:_drop.
	^ None

]

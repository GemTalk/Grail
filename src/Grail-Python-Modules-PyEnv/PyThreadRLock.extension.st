Extension { #name : 'PyThreadRLock' }

{ #category : 'Grail-Lock' }
PyThreadRLock >> __enter__ [
	self @env0:_take.
	^ self

]

{ #category : 'Grail-Lock' }
PyThreadRLock >> __exit__: excType _: excValue _: tb [
	self @env0:_drop.
	^ false

]

{ #category : 'Grail-Lock' }
PyThreadRLock >> _acquire: positional kw: kwargs [
	"``acquire(blocking=True, timeout=-1)'', by position or by name, checked as
	a lock's is (PyThreadLock class >> ___acquireTimeout___:kw:).  A re-entrant
	acquire by the owner never waits."

	^ self @env0:_take: (PyThreadLock ___acquireTimeout___: positional kw: kwargs)

]

{ #category : 'Grail-Lock' }
PyThreadRLock >> acquire [
	^ self @env0:_take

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

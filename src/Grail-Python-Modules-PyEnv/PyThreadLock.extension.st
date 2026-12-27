Extension { #name : 'PyThreadLock' }

{ #category : 'Grail-Lock' }
PyThreadLock class >> ___acquireSecondsFrom___: timeout [
	"CPython's _PyTime_FromSecondsObject (Python/pytime.c): a float, or an int
	or anything with __index__, in seconds, within what its nanosecond time
	type holds."

	| seconds |
	(timeout @env0:isKindOf: Float)
		ifTrue: [
			timeout @env0:_isNaN ifTrue: [
				^ ValueError ___signal___: 'Invalid value NaN (not a number)'].
			seconds := timeout]
		ifFalse: [
			((timeout @env0:isKindOf: Integer) or: [timeout ___hasIndexDunder___])
				ifFalse: [
					^ TypeError ___signal___: '''' @env0:, timeout ___pyTypeNameForError___
						@env0:, ''' object cannot be interpreted as an integer or float'].
			seconds := timeout ___asIndex___].
	((seconds @env0:* 1000000000) @env0:>= 9223372036854775808
		or: [(seconds @env0:* 1000000000) @env0:< -9223372036854775808])
			ifTrue: [^ OverflowError ___signal___: 'timestamp out of range for C PyTime_t'].
	^ seconds

]

{ #category : 'Grail-Lock' }
PyThreadLock class >> ___acquireTimeout___: positional kw: kwargs [
	"CPython's lock_acquire_parse_args (Modules/_threadmodule.c), for a lock's
	and an RLock's ``acquire(blocking=True, timeout=-1)'': the seconds to wait,
	-1 for as long as it takes and 0 for one try, or the TypeError, ValueError
	or OverflowError CPython raises.

	Both acquires used to drop their keywords, so ``acquire(blocking=False)''
	on a held lock waited for it -- and with no other thread to release it, the
	scheduler stopped the program -- and ``acquire(timeout=1)'' waited for
	ever.  An RLock ignored its timeout by position too."

	| n total blocking timeout seconds |
	n := positional == nil ifTrue: [0] ifFalse: [positional @env0:size].
	total := n @env0:+ (kwargs == nil ifTrue: [0] ifFalse: [kwargs @env0:size]).
	total @env0:> 2 ifTrue: [
		^ TypeError ___signal___: 'acquire() takes at most 2 arguments ('
			@env0:, total @env0:printString @env0:, ' given)'].
	blocking := n @env0:>= 1 ifTrue: [positional @env0:at: 1] ifFalse: [true].
	timeout := n @env0:>= 2 ifTrue: [positional @env0:at: 2] ifFalse: [nil].
	kwargs == nil ifFalse: [
		kwargs @env0:keysAndValuesDo: [:k :v | | name index |
			name := k @env0:asString.
			index := name @env0:= 'blocking'
				ifTrue: [1]
				ifFalse: [name @env0:= 'timeout' ifTrue: [2] ifFalse: [0]].
			index @env0:= 0 ifTrue: [
				^ TypeError ___signal___: 'acquire() got an unexpected keyword argument '''
					@env0:, name @env0:, ''''].
			index @env0:<= n ifTrue: [
				^ TypeError ___signal___: 'argument for acquire() given by name ('''
					@env0:, name @env0:, ''') and position ('
					@env0:, index @env0:printString @env0:, ')'].
			index @env0:= 1 ifTrue: [blocking := v] ifFalse: [timeout := v]]].
	blocking := blocking ___isTruthy___.
	seconds := timeout == nil ifTrue: [-1] ifFalse: [self ___acquireSecondsFrom___: timeout].
	(blocking @env0:not and: [seconds @env0:~= -1]) ifTrue: [
		^ ValueError ___signal___: 'can''t specify a timeout for a non-blocking call'].
	(seconds @env0:< 0 and: [seconds @env0:~= -1]) ifTrue: [
		^ ValueError ___signal___: 'timeout value must be a non-negative number'].
	blocking ifFalse: [^ 0].
	^ seconds

]

{ #category : 'Grail-Lock' }
PyThreadLock >> ___acquireFor___: seconds [
	"Take the lock, waiting at most seconds: -1 for as long as it takes, 0 for
	one try.  Answers whether it took it."

	seconds @env0:= 0 ifTrue: [^ self @env0:_sem @env0:tryLock].
	seconds @env0:< 0 ifTrue: [self @env0:_sem @env0:wait. ^ true].
	^ self @env0:_sem @env0:waitForMilliseconds: (seconds @env0:* 1000) @env0:ceiling

]

{ #category : 'Grail-Lock' }
PyThreadLock >> __enter__ [
	self @env0:_sem @env0:wait.
	^ self

]

{ #category : 'Grail-Lock' }
PyThreadLock >> __exit__: excType _: excValue _: tb [
	self @env0:_sem @env0:signal.
	PyThreadLock @env0:___yieldIfSliceSpent___.
	^ false

]

{ #category : 'Grail-Lock' }
PyThreadLock >> _acquire: positional kw: kwargs [
	"``acquire(blocking=True, timeout=-1)'', by position or by name."

	^ self ___acquireFor___: (PyThreadLock ___acquireTimeout___: positional kw: kwargs)

]

{ #category : 'Grail-Lock' }
PyThreadLock >> acquire [
	"Block until the lock is available, then take it.  Returns True."

	self @env0:_sem @env0:wait.
	^ true

]

{ #category : 'Grail-Lock' }
PyThreadLock >> acquire: blocking [
	"``acquire(blocking)'': any object, by its truth, as CPython's ``p''
	format takes it -- ``acquire(0)'' is one try."

	^ self _acquire: { blocking } kw: nil

]

{ #category : 'Grail-Lock' }
PyThreadLock >> acquire: blocking _: timeout [
	"``acquire(blocking, timeout)'', checked as by name."

	^ self _acquire: { blocking. timeout } kw: nil

]

{ #category : 'Grail-Lock' }
PyThreadLock >> locked [
	^ self @env0:_sem @env0:isLocked

]

{ #category : 'Grail-Lock' }
PyThreadLock >> release [
	"Release the lock (signal one waiter), and switch threads if this one has
	had its slice (PyThreadLock class >> ___yieldIfSliceSpent___)."

	self @env0:_sem @env0:signal.
	PyThreadLock @env0:___yieldIfSliceSpent___.
	^ None

]

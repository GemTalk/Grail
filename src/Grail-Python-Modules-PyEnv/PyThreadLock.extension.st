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

{ #category : 'Grail-Instantiation' }
PyThreadLock class >> ___subclass___: aSymbol instVarNames: ivarNames classInstVarNames: classIvarNames [
	"CPython's type has no Py_TPFLAGS_BASETYPE."

	^ TypeError ___signal___: 'type ''_thread.lock'' is not an acceptable base type'

]

{ #category : 'Grail-Introspection' }
PyThreadLock class >> __module__ [
	"CPython's lock type is _thread's, ``_thread.lock''."

	^ '_thread'

]

{ #category : 'Grail-Introspection' }
PyThreadLock class >> __name__ [
	^ self @env0:== PyThreadLock
		ifTrue: ['lock']
		ifFalse: [super __name__]

]

{ #category : 'Grail-Instantiation' }
PyThreadLock class >> __new__ [
	"``_thread.LockType()'', which is threading.Lock() (#3390): a fresh,
	unlocked lock."

	^ self @env0:create

]

{ #category : 'Grail-Instantiation' }
PyThreadLock class >> __new__: anObject [
	"``_thread.LockType(x)'' is refused in CPython's words, where object's
	__new__: read x as the class to make.  An explicit
	``_thread.LockType.__new__(cls)'' makes one."

	((anObject @env0:isKindOf: Behavior)
		and: [anObject == self or: [anObject @env0:inheritsFrom: self]])
			ifTrue: [^ anObject @env0:create].
	^ TypeError ___signal___: 'lock expected 0 arguments, got 1'

]

{ #category : 'Grail-Introspection' }
PyThreadLock class >> __qualname__ [
	^ self @env0:== PyThreadLock
		ifTrue: ['lock']
		ifFalse: [super __qualname__]

]

{ #category : 'Grail-Instantiation' }
PyThreadLock class >> _new: positional kw: keywords [
	"Keywords, or more than one positional: refused, keywords first, as
	CPython's lock_new checks them."

	(keywords ~~ nil and: [keywords @env0:notEmpty]) ifTrue: [
		^ TypeError ___signal___: 'lock() takes no keyword arguments'].
	^ TypeError ___signal___: 'lock expected 0 arguments, got '
		@env0:, positional @env0:size @env0:printString

]

{ #category : 'Grail-Lock' }
PyThreadLock >> ___acquireFor___: seconds [
	"Take the lock, waiting at most seconds: -1 for as long as it takes, 0 for
	one try.  Answers whether it took it."

	| taken |
	seconds @env0:< 0 ifTrue: [^ self acquire].
	taken := self @env0:_sem @env0:tryLock.
	(taken or: [seconds @env0:= 0]) ifFalse: [
		_thread @env0:___runPendingSignals___.
		taken := PyProcessSignals @env0:___waitOn___: self @env0:_sem ms: (seconds @env0:* 1000) @env0:ceiling].
	taken ifTrue: [PyThreadLock @env0:___hold___: self].
	_thread @env0:___runPendingSignals___.
	^ taken

]

{ #category : 'Grail-Lock' }
PyThreadLock >> __enter__ [
	"True, as acquire() answers."

	PyProcessSignals @env0:___waitOn___: self @env0:_sem ms: nil.
	PyThreadLock @env0:___hold___: self.
	^ true

]

{ #category : 'Grail-Lock' }
PyThreadLock >> __exit__: excType _: excValue _: tb [
	"Refuses a lock released inside the with, as release() does."

	self release.
	^ None

]

{ #category : 'Grail-Introspection' }
PyThreadLock >> __repr__ [
	"``<unlocked _thread.lock object at 0x...>'', CPython's words."

	| typeName |
	typeName := self @env0:class == PyThreadLock
		ifTrue: ['_thread.lock']
		ifFalse: [(self @env0:class @env1:___pyAttrLoad___: #'__name__') @env0:asString].
	^ ('<' @env0:, (self @env0:_sem @env0:isLocked ifTrue: ['locked'] ifFalse: ['unlocked'])
		@env0:, ' ' @env0:, typeName
		@env0:, ' object at 0x' @env0:, (self ___pyId___ @env0:printStringRadix: 16) @env0:asLowercase
		@env0:, '>') @env0:asUnicodeString

]

{ #category : 'Grail-Lock' }
PyThreadLock >> _acquire: positional kw: kwargs [
	"``acquire(blocking=True, timeout=-1)'', by position or by name."

	^ self ___acquireFor___: (PyThreadLock ___acquireTimeout___: positional kw: kwargs)

]

{ #category : 'Grail-Lock' }
PyThreadLock >> acquire [
	"Block until the lock is available, then take it.  Returns True.  A signal
	that is pending has its handler run before the wait, and not after it."

	self @env0:_sem @env0:tryLock ifFalse: [
		_thread @env0:___runPendingSignals___.
		PyProcessSignals @env0:___waitOn___: self @env0:_sem ms: nil].
	PyThreadLock @env0:___hold___: self.
	_thread @env0:___runPendingSignals___.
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
	had its slice (PyThreadLock class >> ___yieldIfSliceSpent___).  One that is
	not locked is refused: signalled, the mutex would let two threads in."

	self @env0:_sem @env0:isLocked ifFalse: [
		^ RuntimeError ___signal___: 'release unlocked lock'].
	PyThreadLock @env0:___letGo___: self.
	self @env0:_sem @env0:signal.
	PyThreadLock @env0:___yieldIfSliceSpent___.
	^ None

]

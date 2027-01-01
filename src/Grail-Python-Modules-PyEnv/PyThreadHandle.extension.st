Extension { #name : 'PyThreadHandle' }

{ #category : 'Grail-Introspection' }
PyThreadHandle class >> __module__ [
	^ '_thread'

]

{ #category : 'Grail-Introspection' }
PyThreadHandle class >> __name__ [
	^ '_ThreadHandle'

]

{ #category : 'Grail-Instantiation' }
PyThreadHandle class >> __new__ [
	^ self @env0:create

]

{ #category : 'Grail-Instantiation' }
PyThreadHandle class >> __new__: anObject [
	"CPython's ignores its arguments.  An explicit ``__new__(cls)'' makes one
	too."

	^ self @env0:create

]

{ #category : 'Grail-Introspection' }
PyThreadHandle class >> __qualname__ [
	^ '_ThreadHandle'

]

{ #category : 'Grail-Instantiation' }
PyThreadHandle class >> _new: positional kw: keywords [
	^ self @env0:create

]

{ #category : 'Grail-Introspection' }
PyThreadHandle >> __repr__ [
	^ ('<_thread._ThreadHandle object: ident=' @env0:, self @env0:_ident @env0:printString
		@env0:, '>') @env0:asUnicodeString

]

{ #category : 'Grail-Thread' }
PyThreadHandle >> _set_done [
	self @env0:_isNew ifTrue: [^ RuntimeError ___signal___: 'thread not started'].
	self @env0:_setDone.
	^ None

]

{ #category : 'Grail-Accessors' }
PyThreadHandle >> ident [
	^ self @env0:_ident

]

{ #category : 'Grail-Thread' }
PyThreadHandle >> is_done [
	^ self @env0:_isDone

]

{ #category : 'Grail-Thread' }
PyThreadHandle >> join [
	^ self join: None

]

{ #category : 'Grail-Thread' }
PyThreadHandle >> join: timeout [
	"Wait for the thread to end, at most timeout seconds; None or a negative
	number is for as long as it takes."

	| seconds |
	seconds := timeout == None
		ifTrue: [nil]
		ifFalse: [PyThreadLock ___acquireSecondsFrom___: timeout].
	(seconds ~~ nil and: [seconds @env0:< 0]) ifTrue: [seconds := nil].
	self @env0:_isDone ifTrue: [^ None].
	self @env0:_isNew ifTrue: [^ RuntimeError ___signal___: 'thread not started'].
	self @env0:_ident @env0:= (importlib @env0:___pythonThreadOf___: GsProcess @env0:current) @env0:asOop
		ifTrue: [^ RuntimeError ___signal___: 'Cannot join current thread'].
	self @env0:_waitSeconds: seconds.
	_thread @env0:___runPendingSignals___.
	^ None

]

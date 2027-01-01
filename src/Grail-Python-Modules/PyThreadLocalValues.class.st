"
What each thread has stored in one threading.local: a dict per thread.

An EPHEMERON keyed by the local, so that a local nothing else refers to is
collected with its values, even one its own values refer to, as CPython's is.
The session finds it by the local's oop (_registry).  A thread's dict goes when
the thread ends (forgetThread:), and the rest when the local dies (mourn).

SESSION STATE, NEVER COMMITTED: it names this session's processes, and one
session's values are no business of another's.  A committed local is not
collected while the session runs, so its values stay until logout, or until the
thread that stored them ends.
"
Class {
	#name : 'PyThreadLocalValues',
	#superclass : 'Object',
	#instVars : [
		'owner',
		'dicts'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Threading' }
PyThreadLocalValues class >> _registry [
	"The locals this session has used: oop -> values."

	^ SessionTemps current at: #'GrailPyThreadLocals' ifAbsent: [
		SessionTemps current at: #'GrailPyThreadLocals' put: IdentityKeyValueDictionary new]

]

{ #category : 'Grail-Threading' }
PyThreadLocalValues class >> dictOf: aLocal ifNewDo: aBlock [
	"The calling thread's dict of aLocal.  On the thread's first use of it the
	dict is new, and aBlock is evaluated once the dict is in place: it runs the
	subclass's __init__, which stores into it."

	| values thread dict |
	values := self on: aLocal.
	thread := _thread ___contextProcess___.
	dict := values dictFor: thread.
	dict == nil ifFalse: [^ dict].
	dict := values addDictFor: thread.
	aBlock value.
	^ dict

]

{ #category : 'Grail-Threading' }
PyThreadLocalValues class >> forgetThread: aProcess [
	"aProcess's thread is ending: release what it stored, in every local."

	| used |
	used := aProcess environmentAt: #'GrailPyThreadLocals' ifAbsent: [nil].
	used == nil ifTrue: [^ self].
	aProcess environmentAt: #'GrailPyThreadLocals' put: nil.
	used do: [:values | values forgetDictOf: aProcess]

]

{ #category : 'Grail-Threading' }
PyThreadLocalValues class >> on: aLocal [
	"aLocal's values, made on its first use in the session."

	| registry values |
	registry := self _registry.
	values := registry at: aLocal asOop otherwise: nil.
	(values ~~ nil and: [values owner == aLocal]) ifTrue: [^ values].
	values := self new _setOwner: aLocal.
	registry at: aLocal asOop put: values.
	"No effect on a committed local, whose values then stay (class comment)."
	[values beEphemeron: true] on: Error do: [:ex | ex return: nil].
	^ values

]

{ #category : 'Grail-Threading' }
PyThreadLocalValues class >> valueOf: aSym in: aLocal [
	"What the calling thread stored in aLocal under aSym, or nil when something
	else has the answer: the thread has not used the local yet, has nothing
	under the name, or the type comes first (_thread >>
	_local_getattribute:_:, which is asked then)."

	| registry values dict value cls |
	registry := SessionTemps current at: #'GrailPyThreadLocals' otherwise: nil.
	registry == nil ifTrue: [^ nil].
	values := registry at: aLocal asOop otherwise: nil.
	(values ~~ nil and: [values owner == aLocal]) ifFalse: [^ nil].
	dict := values dictFor: _thread ___contextProcess___.
	dict == nil ifTrue: [^ nil].
	value := dict at: aSym asString otherwise: nil.
	value == nil ifTrue: [^ nil].
	cls := aLocal class.
	((cls @env1:___grailDataDescriptorNamed___: aSym)
		or: [(cls @env1:___grailDeclaredSlotNamed___: aSym)
		or: [aSym == #'__dict__']]) ifTrue: [^ nil].
	^ value

]

{ #category : 'Grail-Threading' }
PyThreadLocalValues >> _setOwner: aLocal [

	owner := aLocal.
	dicts := IdentityKeyValueDictionary new

]

{ #category : 'Grail-Threading' }
PyThreadLocalValues >> addDictFor: aProcess [
	"A new dict for the thread aProcess, nil for the main one, noted on the
	process so that the thread's end can release it."

	| dict used |
	dict := PyDict new.
	dicts at: (self keyFor: aProcess) put: dict.
	aProcess == nil ifTrue: [^ dict].
	used := aProcess environmentAt: #'GrailPyThreadLocals' ifAbsent: [nil].
	used == nil ifTrue: [
		used := IdentitySet new.
		aProcess environmentAt: #'GrailPyThreadLocals' put: used].
	used add: self.
	^ dict

]

{ #category : 'Grail-Threading' }
PyThreadLocalValues >> dictFor: aProcess [

	^ dicts at: (self keyFor: aProcess) otherwise: nil

]

{ #category : 'Grail-Threading' }
PyThreadLocalValues >> forgetDictOf: aProcess [

	dicts removeKey: aProcess ifAbsent: []

]

{ #category : 'Grail-Threading' }
PyThreadLocalValues >> keyFor: aProcess [
	"The main thread is not one process (_thread >> _get_context), so it has a
	key of its own."

	^ aProcess == nil ifTrue: [#main] ifFalse: [aProcess]

]

{ #category : 'Grail-Threading' }
PyThreadLocalValues >> mourn [
	"The local is dead, unless it was committed after its first use: then only
	the session's memory has let go of it, and the values stay."

	| registry |
	owner isCommitted ifTrue: [^ self].
	registry := self class _registry.
	(registry at: owner asOop otherwise: nil) == self
		ifTrue: [registry removeKey: owner asOop].
	dicts keysDo: [:thread | | used |
		thread == #main ifFalse: [
			used := thread environmentAt: #'GrailPyThreadLocals' ifAbsent: [nil].
			used == nil ifFalse: [used remove: self ifAbsent: []]]].
	owner := nil.
	dicts := nil

]

{ #category : 'Grail-Threading' }
PyThreadLocalValues >> owner [

	^ owner

]

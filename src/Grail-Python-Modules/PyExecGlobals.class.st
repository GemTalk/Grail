"The dict exec() or eval() was handed as its globals: still the caller's own
dict, and from then on a live view of the scope the source runs in, as
PyExecNamespace describes.

A CLASS OF ITS OWN, which the dict changes to at its first exec (___adopt___:),
so that no other dict pays for any of this.  Python sees no difference: type(d)
is dict.  The namespace is in a dynamic instVar, because changeClassTo: cannot
give the dict a named one."
Class {
	#name : 'PyExecGlobals',
	#superclass : 'PyDict',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
PyExecGlobals class >> ___adopt___: aDict [
	"Make aDict, a plain dict, an instance of this class, and answer whether it
	is one now.  It is not when it may not be written.

	changeClassTo: refuses an object that is self on the active process's stack,
	which aDict is when one of its methods led to the exec: through a key's
	__eq__, say.  A forked process makes the change then, as in PyManyNamesModule
	class >> ___adopt___:."

	| change done |
	aDict class == self ifTrue: [^ true].
	aDict class == PyDict ifFalse: [^ false].
	change := [[aDict changeClassTo: self] on: Error do: [:ex |
		(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
		ex return: nil]].
	change value.
	aDict class == self ifFalse: [
		done := Semaphore new.
		[[change value] ensure: [done signal]] fork.
		done wait.
		aDict class == self ifFalse: [^ false]].
	aDict
		dynamicInstVarAt: #'___grailNamespace___'
		put: (PyExecNamespace of: aDict globals: aDict).
	^ true

]

{ #category : 'Grail-Attribute Access' }
PyExecGlobals class >> ___grailInstancesHaveNoDict___ [
	"It is a plain dict to Python."

	^ self == PyExecGlobals

]

{ #category : 'Grail-Mutation' }
PyExecGlobals >> ___clear___ [
	| ns |
	ns := self ___namespace___.
	ns clear.
	ns whileSyncing: [super ___clear___]

]

{ #category : 'Grail-Namespace' }
PyExecGlobals >> ___execScope___ [
	"The scope to compile source against that runs in this dict, with a slot for
	each name the dict holds.

	___version___ counts the keys that came and went, so an exec into a dict that
	gained none since the last one has nothing to do, however large the dict."

	| ns |
	ns := self ___namespace___.
	ns sync.
	ns seenVersion = self ___version___ ifFalse: [
		ns whileSyncing: [
			super keysAndValuesDo: [:key :value |
				(self ___isStrKey___: key) ifTrue: [ns seed: key value: value]]].
		ns seenVersion: self ___version___].
	^ ns scope

]

{ #category : 'Grail-Namespace' }
PyExecGlobals >> ___isStrKey___: aKey [
	"Is aKey a str itself, whose hash and equality no Python code defines?"

	| c |
	c := aKey class.
	^ c == Unicode7 or: [c == String or: [c == Unicode16 or: [c == Unicode32
		or: [c == Symbol or: [c == DoubleByteSymbol]]]]]

]

{ #category : 'Grail-Namespace' }
PyExecGlobals >> ___namespace___ [
	^ self dynamicInstVarAt: #'___grailNamespace___'

]

{ #category : 'Grail-Order' }
PyExecGlobals >> ___order___ [
	self ___namespace___ sync.
	^ super ___order___

]

{ #category : 'Grail-Namespace' }
PyExecGlobals >> ___ownGlobalAt___: aName [
	^ super at: aName otherwise: nil

]

{ #category : 'Grail-Namespace' }
PyExecGlobals >> ___ownGlobalAt___: aName put: aValue [
	^ super at: aName put: aValue

]

{ #category : 'Grail-Namespace' }
PyExecGlobals >> ___ownGlobalRemove___: aName [
	super removeKey: aName ifAbsent: [nil]

]

{ #category : 'Grail-Mutation' }
PyExecGlobals >> ___popLast___ [
	| ns assoc |
	ns := self ___namespace___.
	ns sync.
	ns whileSyncing: [assoc := super ___popLast___].
	assoc == nil ifTrue: [^ nil].
	self ___storedUnder___: assoc key.
	^ assoc

]

{ #category : 'Grail-Mutation' }
PyExecGlobals >> ___readsItsOwnTable___ [
	"No: see PyDict >> ___readsItsOwnTable___."

	^ false

]

{ #category : 'Grail-Namespace' }
PyExecGlobals >> ___slotAt___: aKey [
	"The slot of aKey, for a read; nil when the dict has the answer itself, up to
	date."

	| sym |
	(self ___isStrKey___: aKey) ifFalse: [self ___namespace___ sync. ^ nil].
	"A slot has a Symbol for its name, so a str with no Symbol has no slot."
	sym := aKey class == Symbol ifTrue: [aKey] ifFalse: [Symbol _existingWithAll: aKey].
	sym == nil ifTrue: [^ nil].
	^ self ___namespace___ slotToRead: sym

]

{ #category : 'Grail-Namespace' }
PyExecGlobals >> ___slotToStore___: aKey [
	"The slot a store under aKey, a str, or a delete of it changes as well; or
	nil."

	| sym |
	sym := aKey class == Symbol ifTrue: [aKey] ifFalse: [Symbol _existingWithAll: aKey].
	sym == nil ifTrue: [^ nil].
	^ self ___namespace___ slotToStore: sym

]

{ #category : 'Grail-Namespace' }
PyExecGlobals >> ___storedUnder___: aKey [
	"The dict was just changed under aKey, so the slot of the name it stands for
	may be out of date.

	An instance of a str subclass, or of any class with an __eq__ to say so, can
	be equal to a name, and only the dict can tell which."

	((aKey isKindOf: Number) or: [aKey class == tuple or: [aKey isKindOf: Behavior]])
		ifFalse: [self ___namespace___ takeFromOwner]

]

{ #category : 'Grail-Namespace' }
PyExecGlobals >> ___syncUnlessRehashing___ [
	"While the table is rebuilt, a walk of the dict is a walk of the table
	(PyDict >> rebuildTable:), and the first one may come before there is a
	namespace."

	rehashing == true ifFalse: [self ___namespace___ sync]

]

{ #category : 'Grail-Private' }
PyExecGlobals >> ___valueOfStored___: aStoredKey otherwise: aDefault [
	"The slot's value, as in at: -- a walk sees a store compiled code has made."

	| slot |
	slot := self ___slotAt___: aStoredKey.
	slot == nil ifTrue: [^ super ___valueOfStored___: aStoredKey otherwise: aDefault].
	slot value == nil ifFalse: [^ slot value].
	^ self ___namespace___ whileSyncing: [
		super ___valueOfStored___: aStoredKey otherwise: aDefault]

]

{ #category : 'Grail-Mutation' }
PyExecGlobals >> add: anAssociation [
	self at: anAssociation key put: anAssociation value.
	^ anAssociation

]

{ #category : 'Grail-Iteration' }
PyExecGlobals >> associationsDo: aBlock [
	self ___syncUnlessRehashing___.
	^ super associationsDo: aBlock

]

{ #category : 'Grail-Accessing' }
PyExecGlobals >> at: aKey [
	| slot |
	slot := self ___slotAt___: aKey.
	slot == nil ifTrue: [^ super at: aKey].
	slot value == nil ifFalse: [^ slot value].
	"Deleted by compiled code.  A walk of the dict that began before then is
	still handed the name, and its value is the one the dict has."
	^ self ___namespace___ whileSyncing: [super at: aKey]

]

{ #category : 'Grail-Accessing' }
PyExecGlobals >> at: aKey ifAbsent: aBlock [
	| slot |
	slot := self ___slotAt___: aKey.
	slot == nil ifTrue: [^ super at: aKey ifAbsent: aBlock].
	slot value == nil ifTrue: [^ aBlock value].
	^ slot value

]

{ #category : 'Grail-Accessing' }
PyExecGlobals >> at: aKey otherwise: aValue [
	| slot |
	slot := self ___slotAt___: aKey.
	slot == nil ifTrue: [^ super at: aKey otherwise: aValue].
	slot value == nil ifTrue: [^ aValue].
	^ slot value

]

{ #category : 'Grail-Mutation' }
PyExecGlobals >> at: aKey put: aValue [
	"The slot first, so that a sync on the way finds the two alike."

	| slot |
	rehashing == true ifTrue: [^ super at: aKey put: aValue].
	(self ___isStrKey___: aKey) ifFalse: [
		self ___namespace___ sync.
		super at: aKey put: aValue.
		self ___storedUnder___: aKey.
		^ aValue].
	slot := self ___slotToStore___: aKey.
	slot == nil ifFalse: [slot value: aValue].
	^ super at: aKey put: aValue

]

{ #category : 'Grail-Copying' }
PyExecGlobals >> copy [
	"A copy is a plain dict: no source runs in it."

	| copy |
	copy := PyDict new.
	self keysAndValuesDo: [:k :v | copy at: k put: v].
	^ copy

]

{ #category : 'Grail-Iteration' }
PyExecGlobals >> do: aBlock [
	self ___syncUnlessRehashing___.
	^ super do: aBlock

]

{ #category : 'Grail-Accessing' }
PyExecGlobals >> includesKey: aKey [
	| slot |
	slot := self ___slotAt___: aKey.
	slot == nil ifTrue: [^ super includesKey: aKey].
	^ slot value ~~ nil

]

{ #category : 'Grail-Iteration' }
PyExecGlobals >> keysAndValuesDo: aBlock [
	self ___syncUnlessRehashing___.
	^ super keysAndValuesDo: aBlock

]

{ #category : 'Grail-Iteration' }
PyExecGlobals >> keysDo: aBlock [
	self ___syncUnlessRehashing___.
	^ super keysDo: aBlock

]

{ #category : 'Grail-Mutation' }
PyExecGlobals >> removeAllKeys: aCollection [
	aCollection do: [:k | self removeKey: k ifAbsent: [nil]].
	^ aCollection

]

{ #category : 'Grail-Mutation' }
PyExecGlobals >> removeKey: aKey [
	| absent value |
	absent := Object new.
	value := self removeKey: aKey ifAbsent: [absent].
	value == absent ifTrue: [^ super removeKey: aKey].
	^ value

]

{ #category : 'Grail-Mutation' }
PyExecGlobals >> removeKey: aKey ifAbsent: aBlock [
	| slot value |
	self ___namespace___ sync.
	(self ___isStrKey___: aKey) ifFalse: [
		value := super removeKey: aKey ifAbsent: [^ aBlock value].
		self ___storedUnder___: aKey.
		^ value].
	slot := self ___slotToStore___: aKey.
	slot == nil ifTrue: [^ super removeKey: aKey ifAbsent: aBlock].
	value := slot value.
	value == nil ifTrue: [^ aBlock value].
	slot value: nil.
	self ___namespace___ sync.
	^ value

]

{ #category : 'Grail-Mutation' }
PyExecGlobals >> removeKey: aKey otherwise: aValue [
	^ self removeKey: aKey ifAbsent: [aValue]

]

{ #category : 'Grail-Accessing' }
PyExecGlobals >> size [
	self ___syncUnlessRehashing___.
	^ super size

]

{ #category : 'Grail-Iteration' }
PyExecGlobals >> valuesDo: aBlock [
	self ___syncUnlessRehashing___.
	^ super valuesDo: aBlock

]

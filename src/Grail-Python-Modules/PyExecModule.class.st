"A module made by hand -- types.ModuleType(name),
importlib.util.module_from_spec -- once exec() has run source in its
``__dict__'': a live view of the scope the source runs in, as PyExecNamespace
describes, so ``m.late = 'later''' is what the module's own functions read
(#3784, #2622).

An imported module has a class of its own, whose functions read its globals in
the module itself, and needs none of this.  A module made by hand is an instance
of ``module'' itself, and changes to this class (___adopt___:) at its first exec.
Python sees no difference: type(m) is types.ModuleType (___pyMetaclass___)."
Class {
	#name : 'PyExecModule',
	#superclass : 'PyManyNamesModule',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
PyExecModule class >> ___adoptForExec___: aModule [
	"Make aModule an instance of this class if it is a module made by hand, and
	answer whether it is one now.  A committed one is left alone: it is every
	session's, and its scope would be too."

	(self ___canAdopt___: aModule) ifFalse: [^ false].
	aModule class == self ifFalse: [self ___adopt___: aModule].
	(aModule ___execNamespace___) == nil ifTrue: [aModule ___startExecNamespace___].
	^ true

]

{ #category : 'Grail-Instance Creation' }
PyExecModule class >> ___canAdopt___: anObject [

	| c |
	c := anObject class.
	^ c == self or: [(c == module or: [c == PyManyNamesModule]) and: [anObject isCommitted not]]

]

{ #category : 'Grail-Namespace' }
PyExecModule >> ___execScope___ [
	"The scope to compile source against that runs in this module, with a slot for
	each name the module holds."

	| ns |
	ns := self ___execNamespace___.
	ns sync.
	ns whileSyncing: [
		(PyModuleDict on: self) keysAndValuesDo: [:key :value |
			(key isKindOf: CharacterCollection)
				ifTrue: [ns seed: key asString value: value]]].
	^ ns scope

]

{ #category : 'Grail-Namespace' }
PyExecModule >> ___startExecNamespace___ [
	"globals() in the scope is this module's ``__dict__''."

	self ___setExecNamespace___: (PyExecNamespace of: self globals: (PyModuleDict on: self))

]

{ #category : 'Grail-Spilled Globals' }
PyExecModule >> dynamicInstanceVariables [

	| ns |
	ns := self ___execNamespace___.
	ns == nil ifTrue: [^ super dynamicInstanceVariables].
	ns sync.
	^ super dynamicInstanceVariables reject: [:n | n == #'___grailNamespace___']

]

{ #category : 'Grail-Spilled Globals' }
PyExecModule >> dynamicInstVarAt: aSymbol [

	| ns slot |
	ns := self ___execNamespace___.
	ns == nil ifTrue: [^ super dynamicInstVarAt: aSymbol].
	slot := ns slotToRead: aSymbol.
	slot == nil ifTrue: [^ super dynamicInstVarAt: aSymbol].
	^ slot value

]

{ #category : 'Grail-Spilled Globals' }
PyExecModule >> dynamicInstVarAt: aSymbol put: aValue [
	"nil and _remoteNil remove the name."

	| ns slot |
	ns := self ___execNamespace___.
	ns == nil ifFalse: [
		slot := ns slotToStore: aSymbol.
		slot == nil ifFalse: [
			slot value: (aValue == _remoteNil ifTrue: [nil] ifFalse: [aValue])]].
	^ super dynamicInstVarAt: aSymbol put: aValue

]

{ #category : 'Grail-Spilled Globals' }
PyExecModule >> dynamicInstVarPairs [

	| ns pairs out |
	ns := self ___execNamespace___.
	ns == nil ifTrue: [^ super dynamicInstVarPairs].
	ns sync.
	pairs := super dynamicInstVarPairs.
	out := OrderedCollection new.
	1 to: pairs size by: 2 do: [:i |
		(pairs at: i) == #'___grailNamespace___' ifFalse: [
			out add: (pairs at: i); add: (pairs at: i + 1)]].
	^ out asArray

]

{ #category : 'Grail-Spilled Globals' }
PyExecModule >> removeDynamicInstVar: aSymbol [

	| ns slot |
	ns := self ___execNamespace___.
	ns == nil ifFalse: [
		ns sync.
		slot := ns slotToStore: aSymbol.
		slot == nil ifFalse: [
			slot value: nil.
			"Which removes it here."
			ns sync.
			^ self]].
	^ super removeDynamicInstVar: aSymbol

]

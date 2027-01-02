"
A class registered with an ABC is registered again when their module is rebuilt
(#4144).

A rebuild makes the same class with an empty registry, and isinstance() and
issubclass() keep a True answer for the session.  register() asks issubclass()
first, got the answer of the build before, and registered nothing, so the next
session found that contextvars.Context was not a Mapping after an upgrade.
"
Class {
	#name : 'RebuiltAbcRegistrationTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'path',
		'snapshot'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
RebuiltAbcRegistrationTestCase >> load: registers [
	"Load the module, which registers Other with Base if registers is true."

	| f lf |
	lf := String with: Character lf.
	f := GsFile openWriteOnServer: path.
	f nextPutAll: 'import abc' , lf
		, 'class Base(abc.ABC): pass' , lf
		, 'class Other: pass' , lf
		, (registers ifTrue: ['Base.register(Other)' , lf] ifFalse: [''])
		, 'answer = issubclass(Other, Base)' , lf
		, 'registered = Other in Base._abc_registry' , lf.
	f close.
	(importlib @env1:modules) removeKey: self moduleName asSymbol ifAbsent: [].
	^ importlib loadModuleFromPath: path name: self moduleName

]

{ #category : 'Grail-Helpers' }
RebuiltAbcRegistrationTestCase >> moduleName [
	^ 'grail_rebuilt_abc_registration'

]

{ #category : 'Grail-Setup' }
RebuiltAbcRegistrationTestCase >> setUp [
	"Per-user path: several worktrees share one stone and /tmp."
	path := '/tmp/grail_rebuilt_abc_registration_' , System myUserProfile userId asString , '.py'.
	snapshot := importlib ___canonicalRegistrySnapshot___.
	self ___forgetCanonicalModule___: self moduleName

]

{ #category : 'Grail-Setup' }
RebuiltAbcRegistrationTestCase >> tearDown [
	[GsFile removeServerFile: path] on: Error do: [:e | ].
	(importlib @env1:modules) removeKey: self moduleName asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: self moduleName.
	snapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		snapshot := nil]

]

{ #category : 'Grail-Tests' }
RebuiltAbcRegistrationTestCase >> testARebuildRegistersAgain [

	| first second |
	first := self load: true.
	second := self load: true.
	self assert: (second @env1:___pyAttrLoad___: #Base) == (first @env1:___pyAttrLoad___: #Base)
		description: 'the rebuild made a new class, so this tests nothing'.
	self assert: (second @env1:___pyAttrLoad___: #answer) equals: true.
	self assert: (second @env1:___pyAttrLoad___: #registered) equals: true

]

{ #category : 'Grail-Tests' }
RebuiltAbcRegistrationTestCase >> testARebuildWithoutTheRegistrationAnswersFalse [

	self assert: ((self load: true) @env1:___pyAttrLoad___: #answer) equals: true.
	self assert: ((self load: false) @env1:___pyAttrLoad___: #answer) equals: false

]

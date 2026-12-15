Class {
	#name : 'TypesFromLiveObjectsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
TypesFromLiveObjectsTestCase >> registryWith: aKey [
	"The class the canonical registry holds under aKey, or nil."

	^ importlib ___canonicalClassRegistry___ at: aKey otherwise: nil

]

{ #category : 'Grail-Tests' }
TypesFromLiveObjectsTestCase >> testAFinalTypeIsRefusedWithoutTypesLoaded [
	"A session that imports a deployed types has types.FunctionType without
	having loaded _types, the module that defines it.  The class is still no base
	(importlib class >> ___isFinalType___:)."

	| modules loaded cls namespace |
	cls := importlib @env1:___typesAttribute___: #FunctionType.
	namespace := importlib @env1:___typesAttribute___: #SimpleNamespace.
	modules := importlib @env1:modules.
	loaded := modules at: #'_types'.
	[ modules removeKey: #'_types'.
	self assert: (importlib ___isFinalType___: cls).
	self deny: (importlib ___isFinalType___: namespace) ]
		ensure: [modules at: #'_types' put: loaded]

]

{ #category : 'Grail-Tests' }
TypesFromLiveObjectsTestCase >> testAMovedClassKeepsItsIdentity [
	"A database made before types.py's classes moved to _types.py holds them under
	``types.'', with instances stored against them.  The first build of _types
	takes such a class over under its own key, and leaves nothing under the old
	one, which would stop types from being rebuilt (importlib class >>
	___adoptMovedClass___:name:).  tests/upgrade/upgrade_app.py checks the same
	with a whole install."

	| reg cls |
	reg := importlib ___canonicalClassRegistry___.
	cls := PythonInstance @env1:___subclass___: #'GrailMovedClass' instVarNames: #() classInstVarNames: #().
	[ reg at: 'types.GrailMovedClass' put: cls.
	self assert: (importlib ___adoptMovedClass___: 'typing' name: 'GrailMovedClass') equals: nil.
	self assert: (self registryWith: 'types.GrailMovedClass') == cls.
	self assert: (importlib ___adoptMovedClass___: '_types' name: 'GrailMovedClass') == cls.
	self assert: (self registryWith: '_types.GrailMovedClass') == cls.
	self assert: (self registryWith: 'types.GrailMovedClass') equals: nil.
	"Nothing left to take over: a class _types adds is a new one."
	self assert: (importlib ___adoptMovedClass___: '_types' name: 'GrailMovedClass') equals: nil ]
		ensure: [
			reg removeKey: 'types.GrailMovedClass' ifAbsent: [].
			reg removeKey: '_types.GrailMovedClass' ifAbsent: [] ]

]

{ #category : 'Grail-Tests' }
TypesFromLiveObjectsTestCase >> testATypeIsTheSameObjectHoweverTypesGotIt [
	"tests/python/types_from_live_objects.py: types.py imported without ``_types''
	asks objects for their types, as CPython's does, and gets the classes
	``_types'' holds.  A lambda, a nested def and a method read off its class
	answer types.FunctionType to type(), sys.implementation is a
	types.SimpleNamespace, and FunctionType.__code__ and the rest are descriptors.
	Each EXPECTED check agrees with CPython 3.14."

	| fixture |
	importlib @env1:modules removeKey: #'types_from_live_objects' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/types_from_live_objects.py')
		name: 'types_from_live_objects'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '30 checks, 0 disagreeing [], keys match: True'

]

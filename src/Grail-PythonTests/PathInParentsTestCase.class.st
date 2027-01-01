"`x in path.parents` builds one ancestor and gives CPython's answer (#3974).

The test loads tests/python/path_in_parents.py and compares every check with
CPython's answer."
Class {
	#name : 'PathInParentsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PathInParentsTestCase >> fixtureCheckCount [

	^ 137

]

{ #category : 'Grail-Fixture' }
PathInParentsTestCase >> fixtureModuleName [

	^ 'path_in_parents'

]

{ #category : 'Grail-Fixture' }
PathInParentsTestCase >> fixturePath [

	^ 'tests/python/path_in_parents.py'

]

{ #category : 'Grail-Tests' }
PathInParentsTestCase >> testOneAncestorIsBuilt [
	"Not CPython's: it builds each ancestor until one is equal.  What is asked
	for is the last but one of 30."

	| mod built |
	self ___forget___.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/' , self fixturePath
		name: self fixtureModuleName.
	built := (mod @env1:___pyAttrLoad___: #'ancestors_built') @env1:___pyCallValue___: { 30 } kw: nil.
	self assert: (built at: 1).
	self assert: (built at: 2) equals: 1

]

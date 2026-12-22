"A class attribute whose name has the shape of Grail's internal ones --
``___'', ``____'', ``___y___'', ``___b__'' -- is in the class's __dict__ and
in dir().  Both dropped every such name, so a method or value a class body
defined under one was listed nowhere (#2855).

The test loads tests/python/underscore_shaped_names.py and compares every
check with CPython's answer."
Class {
	#name : 'UnderscoreShapedNamesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
UnderscoreShapedNamesTestCase >> fixtureCheckCount [

	^ 8

]

{ #category : 'Grail-Fixture' }
UnderscoreShapedNamesTestCase >> fixtureModuleName [

	^ 'underscore_shaped_names'

]

{ #category : 'Grail-Fixture' }
UnderscoreShapedNamesTestCase >> fixturePath [

	^ 'tests/python/underscore_shaped_names.py'

]

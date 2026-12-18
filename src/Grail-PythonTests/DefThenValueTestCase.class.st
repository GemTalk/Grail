"A value replaces a def the class body gave the name earlier, for calls too.

``def m(self, p)'' and then ``m = 3'' leaves the class with the value alone, so
CPython's ``self.m(1)'' raises TypeError.  Grail compiles ``self.m(1)'' to a
direct send of the def's method and stores the value where reads look first,
so a read found 3 and the call ran the def.  A value that is neither callable
nor a descriptor now gets the self-send dispatchers when a def of its name is
there to stand over (Object class >> ___grailValueTakesADefsCalls___:name:).

The test loads tests/python/def_then_value.py and compares every check with
CPython's answer."
Class {
	#name : 'DefThenValueTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DefThenValueTestCase >> fixtureCheckCount [

	^ 5053

]

{ #category : 'Grail-Fixture' }
DefThenValueTestCase >> fixtureModuleName [

	^ 'defthenvalue'

]

{ #category : 'Grail-Fixture' }
DefThenValueTestCase >> fixturePath [

	^ 'tests/python/def_then_value.py'

]

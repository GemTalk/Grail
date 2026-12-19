"Of two methods of one name, the nearest class's is the one that runs, whatever
decorator either has.

Grail compiles @staticmethod and @classmethod onto the metaclass and a plain
def onto the class.  Reading obj.m asked the metaclass first, so a plain def in
a subclass lost to a base's @staticmethod m (Behavior >>
___grailNearestDefSide___:family:).

The test loads tests/python/nearest_def_wins.py and compares every check with
CPython's answer."
Class {
	#name : 'NearestDefWinsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NearestDefWinsTestCase >> fixtureCheckCount [

	^ 68

]

{ #category : 'Grail-Fixture' }
NearestDefWinsTestCase >> fixtureModuleName [

	^ 'nearestdefwins'

]

{ #category : 'Grail-Fixture' }
NearestDefWinsTestCase >> fixturePath [

	^ 'tests/python/nearest_def_wins.py'

]

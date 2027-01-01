"A list is empty while sort() runs Python code, and ``in'' on a dict's values
notices a dict that changed.

The sort left the list as it was: a key function read its elements, and a
clear() raised ``list modified during sort''.  ``x in d.values()'' walked the
live dict, so an __eq__ that added a key each time kept it going until the gem
was out of memory.

The test loads tests/python/containers_change_in_use.py and compares every
check with CPython's answer."
Class {
	#name : 'ContainersChangeInUseTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ContainersChangeInUseTestCase >> fixtureCheckCount [

	^ 51

]

{ #category : 'Grail-Fixture' }
ContainersChangeInUseTestCase >> fixtureModuleName [

	^ 'containers_change_in_use'

]

{ #category : 'Grail-Fixture' }
ContainersChangeInUseTestCase >> fixturePath [

	^ 'tests/python/containers_change_in_use.py'

]

{ #category : 'Grail-Fixture' }
ContainersChangeInUseTestCase >> fixtureResultsName [

	^ #'r'

]

"io.StringIO and io.BytesIO instances answer __dict__, as CPython's do
(#3248): the live view of their assigned attributes, without the stream's own
state.  A subclass keeps it whatever its __slots__ says, and lists neither
__dict__ nor __weakref__ in its namespace.  Grail raised AttributeError on
the read though the store worked, and made a slotted subclass strict.

The test loads tests/python/io_instance_dict.py and compares every check
with CPython's answer."
Class {
	#name : 'IoInstanceDictTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
IoInstanceDictTestCase >> fixtureCheckCount [

	^ 16

]

{ #category : 'Grail-Fixture' }
IoInstanceDictTestCase >> fixtureModuleName [

	^ 'io_instance_dict'

]

{ #category : 'Grail-Fixture' }
IoInstanceDictTestCase >> fixturePath [

	^ 'tests/python/io_instance_dict.py'

]

{ #category : 'Grail-Fixture' }
IoInstanceDictTestCase >> fixtureResultsName [

	^ #'r'

]

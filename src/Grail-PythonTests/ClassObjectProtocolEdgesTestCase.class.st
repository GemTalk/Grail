"
Edges of the object protocol test_class reaches: an instance's __new__ is its
class's, object has no __getattr__, a slotted instance refuses a store over a
name its type holds as read-only, an operator dunder whose descriptor raises
AttributeError is absent, and a class body's del moves a rebound name to the
end of __dict__.

The test loads tests/python/class_object_protocol_edges.py and compares every
check with CPython's answer.
"
Class {
	#name : 'ClassObjectProtocolEdgesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassObjectProtocolEdgesTestCase >> fixtureCheckCount [

	^ 16

]

{ #category : 'Grail-Fixture' }
ClassObjectProtocolEdgesTestCase >> fixtureModuleName [

	^ 'classobjectprotocoledges'

]

{ #category : 'Grail-Fixture' }
ClassObjectProtocolEdgesTestCase >> fixturePath [

	^ 'tests/python/class_object_protocol_edges.py'

]

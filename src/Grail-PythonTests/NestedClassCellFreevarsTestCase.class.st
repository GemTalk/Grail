"A def nested in a method, or a staticmethod, that uses ``super`` or
``__class__`` closes over the class cell: ``('__class__',)`` in its
co_freevars and the class in its __closure__, as CPython has it (#3151).

The test loads tests/python/nested_class_cell_freevars.py and compares every
check with CPython's answer."
Class {
	#name : 'NestedClassCellFreevarsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NestedClassCellFreevarsTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
NestedClassCellFreevarsTestCase >> fixtureModuleName [

	^ 'nested_class_cell_freevars'

]

{ #category : 'Grail-Fixture' }
NestedClassCellFreevarsTestCase >> fixturePath [

	^ 'tests/python/nested_class_cell_freevars.py'

]

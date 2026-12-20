"tests/python/method_local_class_name_cells.py: a method-local class's
methods read the class's NAME as the enclosing function's variable -- after
its decorators, and after any later rebinding, ``class B(B)'' included --
and ``__class__'' / zero-argument super() as the class the class statement
built (#2400, #2426).  A method-local class in a @classmethod reads the
classmethod's ``cls'', in its methods and in its body (#2585).  Every check
is compared with CPython's answer."
Class {
	#name : 'MethodLocalClassNameCellsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MethodLocalClassNameCellsTestCase >> fixtureCheckCount [

	^ 32

]

{ #category : 'Grail-Fixture' }
MethodLocalClassNameCellsTestCase >> fixtureModuleName [

	^ 'method_local_class_name_cells'

]

{ #category : 'Grail-Fixture' }
MethodLocalClassNameCellsTestCase >> fixturePath [

	^ 'tests/python/method_local_class_name_cells.py'

]

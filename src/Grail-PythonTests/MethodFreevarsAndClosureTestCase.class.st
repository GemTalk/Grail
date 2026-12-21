"A method of a class defined in a function lists the function's locals it
reads in co_freevars, merged with ``__class__'' in code-point order, gives
each a cell in __closure__, and shows them in locals().  The walk for a
def's free variables stopped at the class body, so a method reported none
of them (#2665).

The test loads tests/python/method_freevars_and_closure.py and compares
every check with CPython's answer."
Class {
	#name : 'MethodFreevarsAndClosureTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MethodFreevarsAndClosureTestCase >> fixtureCheckCount [

	^ 24

]

{ #category : 'Grail-Fixture' }
MethodFreevarsAndClosureTestCase >> fixtureModuleName [

	^ 'method_freevars_and_closure'

]

{ #category : 'Grail-Fixture' }
MethodFreevarsAndClosureTestCase >> fixturePath [

	^ 'tests/python/method_freevars_and_closure.py'

]

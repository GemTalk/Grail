"A class body that declares __firstlineno__ global or nonlocal sends the line
to that binding, and the class gets no entry of its own: its __firstlineno__ is
then inherited or missing, locals() and a __prepare__ namespace lack it, and
inspect.getsource raises OSError (#3162; test_inspect
test_getsource_on_class_without_firstlineno).  ast.parse still shows only the
declaration.

The test loads tests/python/class_firstlineno_declared.py and compares every
check with CPython's answer."
Class {
	#name : 'ClassFirstlinenoDeclaredTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassFirstlinenoDeclaredTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
ClassFirstlinenoDeclaredTestCase >> fixtureModuleName [

	^ 'class_firstlineno_declared'

]

{ #category : 'Grail-Fixture' }
ClassFirstlinenoDeclaredTestCase >> fixturePath [

	^ 'tests/python/class_firstlineno_declared.py'

]

{ #category : 'Grail-Fixture' }
ClassFirstlinenoDeclaredTestCase >> fixtureResultsName [

	^ #'r'

]

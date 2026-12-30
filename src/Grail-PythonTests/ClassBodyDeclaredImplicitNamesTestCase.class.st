"A class body that declares ``__qualname__`` or ``__module__`` global or
nonlocal sends CPython's implicit store of the name to that binding, and the
class gets the bare name or the caller's module name, as type.__new__ supplies
them (#3333).

The test loads tests/python/class_body_declared_implicit_names.py and compares
every check with CPython's answer."
Class {
	#name : 'ClassBodyDeclaredImplicitNamesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassBodyDeclaredImplicitNamesTestCase >> fixtureCheckCount [

	^ 8

]

{ #category : 'Grail-Fixture' }
ClassBodyDeclaredImplicitNamesTestCase >> fixtureModuleName [

	^ 'class_body_declared_implicit_names'

]

{ #category : 'Grail-Fixture' }
ClassBodyDeclaredImplicitNamesTestCase >> fixturePath [

	^ 'tests/python/class_body_declared_implicit_names.py'

]

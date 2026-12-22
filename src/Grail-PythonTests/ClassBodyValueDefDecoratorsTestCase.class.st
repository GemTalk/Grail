"A decorator over @classmethod or @staticmethod gets the classmethod or
staticmethod, wherever in a class body the def stands.  A def in a class-body
``if'', ``try'', loop or ``with'', or of a name the body declares ``global'' or
``nonlocal'', is built as a value, and there the wrapper was applied after
every other decorator, so ``@deco @classmethod def f'' handed deco the bare
function (#2987).

The test loads tests/python/class_body_value_def_decorators.py and compares
every check with CPython's answer."
Class {
	#name : 'ClassBodyValueDefDecoratorsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassBodyValueDefDecoratorsTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
ClassBodyValueDefDecoratorsTestCase >> fixtureModuleName [

	^ 'class_body_value_def_decorators'

]

{ #category : 'Grail-Fixture' }
ClassBodyValueDefDecoratorsTestCase >> fixturePath [

	^ 'tests/python/class_body_value_def_decorators.py'

]

"A def statement evaluates its decorator expressions first, before its
defaults and before it binds the name, as CPython does: Grail ran the
defaults first (#2933), and a module-level def cleared its name's slot
before evaluating them, so a decorator reading the def's own name got the
new function (#2943).

The test loads tests/python/decorators_evaluate_first.py and compares every
check with CPython's answer."
Class {
	#name : 'DecoratorsEvaluateFirstTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DecoratorsEvaluateFirstTestCase >> fixtureCheckCount [

	^ 26

]

{ #category : 'Grail-Fixture' }
DecoratorsEvaluateFirstTestCase >> fixtureModuleName [

	^ 'decorators_evaluate_first'

]

{ #category : 'Grail-Fixture' }
DecoratorsEvaluateFirstTestCase >> fixturePath [

	^ 'tests/python/decorators_evaluate_first.py'

]

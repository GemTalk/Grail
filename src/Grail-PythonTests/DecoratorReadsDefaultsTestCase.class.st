"A def in a class body has its defaults when its decorators run, as in CPython.
They were stored after the decorators, so a decorator read ``__defaults__'' and
``__kwdefaults__'' as None, and SQLAlchemy's, which build a wrapper with the same
signature, made every argument required.

The test loads tests/python/decorator_reads_defaults.py and compares every
check with CPython's answer."
Class {
	#name : 'DecoratorReadsDefaultsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DecoratorReadsDefaultsTestCase >> fixtureCheckCount [

	^ 24

]

{ #category : 'Grail-Fixture' }
DecoratorReadsDefaultsTestCase >> fixtureModuleName [

	^ 'decorator_reads_defaults'

]

{ #category : 'Grail-Fixture' }
DecoratorReadsDefaultsTestCase >> fixturePath [

	^ 'tests/python/decorator_reads_defaults.py'

]

{ #category : 'Grail-Fixture' }
DecoratorReadsDefaultsTestCase >> fixtureResultsName [

	^ #'r'

]

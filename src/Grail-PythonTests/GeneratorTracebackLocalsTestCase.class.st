"
The frames of a generator, a coroutine or an async generator have their
variables on a traceback (#3686; BaseException >>
___saveUnwound___:in:capture: and ___bodyLocalsOf___:...).

The test loads tests/python/generator_traceback_locals.py and compares every
check with CPython's answer.
"
Class {
	#name : 'GeneratorTracebackLocalsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GeneratorTracebackLocalsTestCase >> fixtureCheckCount [

	^ 17

]

{ #category : 'Grail-Fixture' }
GeneratorTracebackLocalsTestCase >> fixtureModuleName [

	^ 'generator_traceback_locals'

]

{ #category : 'Grail-Fixture' }
GeneratorTracebackLocalsTestCase >> fixturePath [

	^ 'tests/python/generator_traceback_locals.py'

]

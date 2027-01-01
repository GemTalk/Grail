"A built-in type's method called through the type -- ``float.hex('x')'' --
refuses an object of another type in CPython's words.  Grail ran it, which
ended the process or answered nonsense (#4074).

The test loads tests/python/builtin_method_checks_self.py and compares every
check with CPython's answer."
Class {
	#name : 'BuiltinMethodChecksSelfTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinMethodChecksSelfTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
BuiltinMethodChecksSelfTestCase >> fixtureModuleName [

	^ 'builtin_method_checks_self'

]

{ #category : 'Grail-Fixture' }
BuiltinMethodChecksSelfTestCase >> fixturePath [

	^ 'tests/python/builtin_method_checks_self.py'

]

{ #category : 'Grail-Fixture' }
BuiltinMethodChecksSelfTestCase >> fixtureResultsName [

	^ #r

]

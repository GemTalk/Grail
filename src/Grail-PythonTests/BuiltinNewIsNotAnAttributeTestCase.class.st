"A built-in type has no attribute ``new'' (#2748): the class-side varargs
entry ``_new:kw:'' a built-in takes a class call through is also the
spelling of a Python ``new'', and was answered as one
(Object >> ___isClassCallTransportOnly___:in:).  test_hmac's
test_hmac_digest_digestmod_parameter.

The test loads tests/python/builtin_new_is_not_an_attribute.py and compares
every check with CPython's answer, including the forms of ``new'' a Python
class defines, which must still read."
Class {
	#name : 'BuiltinNewIsNotAnAttributeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinNewIsNotAnAttributeTestCase >> fixtureCheckCount [

	^ 24

]

{ #category : 'Grail-Fixture' }
BuiltinNewIsNotAnAttributeTestCase >> fixtureModuleName [

	^ 'builtin_new_is_not_an_attribute'

]

{ #category : 'Grail-Fixture' }
BuiltinNewIsNotAnAttributeTestCase >> fixturePath [

	^ 'tests/python/builtin_new_is_not_an_attribute.py'

]

{ #category : 'Grail-Fixture' }
BuiltinNewIsNotAnAttributeTestCase >> fixtureResultsName [

	^ #'r'

]

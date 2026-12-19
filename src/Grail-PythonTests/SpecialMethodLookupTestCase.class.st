"An implicit special-method call -- bytes(x), a length hint, sys.getsizeof,
dir(), round(), math.floor/ceil/trunc, complex(), a dict subclass's
__missing__, the with statement -- finds its method on the TYPE, applies the
descriptor protocol to it, and never runs the instance's __getattribute__ or
__getattr__ (CPython's _PyObject_LookupSpecial; test_descr
test_special_method_lookup).

The test loads tests/python/special_method_lookup.py and compares every check
with CPython's answer."
Class {
	#name : 'SpecialMethodLookupTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SpecialMethodLookupTestCase >> fixtureCheckCount [

	^ 24

]

{ #category : 'Grail-Fixture' }
SpecialMethodLookupTestCase >> fixtureModuleName [

	^ 'specialmethodlookup'

]

{ #category : 'Grail-Fixture' }
SpecialMethodLookupTestCase >> fixturePath [

	^ 'tests/python/special_method_lookup.py'

]

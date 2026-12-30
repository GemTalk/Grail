"
A @property getter with a parameter to fill in -- a default, *args, **kw or a
keyword-only one -- is run by a read, as CPython runs fget(obj) (#3593).

Such a def compiles only in the packed form, and a read that found no plain
getter answered a bound method.  The class body now adds the plain one
(ClassDefAst >> ___isPackedPropertyGetter___:).

The test loads tests/python/property_getter_defaults.py and compares every
check with CPython's answer.
"
Class {
	#name : 'PropertyGetterDefaultsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PropertyGetterDefaultsTestCase >> fixtureCheckCount [

	^ 49

]

{ #category : 'Grail-Fixture' }
PropertyGetterDefaultsTestCase >> fixtureModuleName [

	^ 'property_getter_defaults'

]

{ #category : 'Grail-Fixture' }
PropertyGetterDefaultsTestCase >> fixturePath [

	^ 'tests/python/property_getter_defaults.py'

]

"What a class body puts over an inherited property is read, and called, as it is.

``p = helper'' over a base class's property p: the send self.p() is also the
property's getter, so the class used to get a getter that answered the value,
and self.p() answered helper instead of calling it.  A read asks the class for
the value now (Object >> ___grailPairEntry___:setter:), so the generated methods
only ever mean a call (Object class >> ___grailInstallAttrMethodShadows___:),
and ``del C.p'' removes them.

The test loads tests/python/function_over_property.py and compares every check
with CPython's answer."
Class {
	#name : 'FunctionOverPropertyTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FunctionOverPropertyTestCase >> fixtureCheckCount [

	^ 3990

]

{ #category : 'Grail-Fixture' }
FunctionOverPropertyTestCase >> fixtureModuleName [

	^ 'functionoverproperty'

]

{ #category : 'Grail-Fixture' }
FunctionOverPropertyTestCase >> fixturePath [

	^ 'tests/python/function_over_property.py'

]

"The type of re's opcode constants reads as CPython's
re._constants._NamedIntConstant (__name__, __qualname__, __module__,
repr), and re/_constants.py binds it only under that name, so a star
import does not carry it into re._parser, re._compiler or the sre_*
shims.  Its __module__ raised before, which test_pyclbr's check of
sre_parse reads.

The test loads tests/python/re_named_int_constant_type.py and compares
every check with CPython's answer."
Class {
	#name : 'ReNamedIntConstantTypeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ReNamedIntConstantTypeTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
ReNamedIntConstantTypeTestCase >> fixtureModuleName [

	^ 're_named_int_constant_type'

]

{ #category : 'Grail-Fixture' }
ReNamedIntConstantTypeTestCase >> fixturePath [

	^ 'tests/python/re_named_int_constant_type.py'

]

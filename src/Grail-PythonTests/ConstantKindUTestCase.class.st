"A string literal written u'...' has Constant.kind 'u', as CPython's parser
gives it (PythonParser >> ___stringKindOf___:), so ast.dump and ast.unparse
keep it and PEP 563 stores ``x: u'a''' as ``u'a'''.  Grail gave every
string kind None.

The test loads tests/python/constant_kind_u.py and compares every check
with CPython's answer."
Class {
	#name : 'ConstantKindUTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ConstantKindUTestCase >> fixtureCheckCount [

	^ 54

]

{ #category : 'Grail-Fixture' }
ConstantKindUTestCase >> fixtureModuleName [

	^ 'constant_kind_u'

]

{ #category : 'Grail-Fixture' }
ConstantKindUTestCase >> fixturePath [

	^ 'tests/python/constant_kind_u.py'

]

"In-place operators, os.fspath and async iteration find a special method
the type holds as a CLASS ATTRIBUTE -- a descriptor, a plain callable, a
value bound in the class body -- and not only a compiled def.  The binary
operators already asked the class-attribute store; ``x += y'' asked it only
for the None sentinel, so a MagicMock's ``m @= 24'' ran __matmul__, and
os.fspath and ``async for'' refused a MagicMock (Object >>
___augmentedOpTry___:inplace:binary:, os >> ___callFspath___:,
PythonCoroutine class >> ___grailAiter___:).

The test loads tests/python/type_attr_special_methods.py and compares every
check with CPython's answer."
Class {
	#name : 'TypeAttrSpecialMethodsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TypeAttrSpecialMethodsTestCase >> fixtureCheckCount [

	^ 23

]

{ #category : 'Grail-Fixture' }
TypeAttrSpecialMethodsTestCase >> fixtureModuleName [

	^ 'type_attr_special_methods'

]

{ #category : 'Grail-Fixture' }
TypeAttrSpecialMethodsTestCase >> fixturePath [

	^ 'tests/python/type_attr_special_methods.py'

]

"A class statement whose metaclass is no subclass of type -- a function, or a
class such as ``class Meta(int)'' -- calls it with the bases as written,
classes or not, after CPython's metaclass-conflict check for a class.  Grail
refused a base that was no class and ignored a class that was no type
(test_class testClassWithExtCall).  A vendored stub that declares
``__grail_metaclass_stub__'' is still ignored.

The test loads tests/python/non_type_metaclass.py and compares every check
with CPython's answer."
Class {
	#name : 'NonTypeMetaclassTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NonTypeMetaclassTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
NonTypeMetaclassTestCase >> fixtureModuleName [

	^ 'non_type_metaclass'

]

{ #category : 'Grail-Fixture' }
NonTypeMetaclassTestCase >> fixturePath [

	^ 'tests/python/non_type_metaclass.py'

]

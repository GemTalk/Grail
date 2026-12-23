"A class statement with no ``metaclass='' whose first base is no class takes
that base's type as its metaclass, lifted to the most derived over every base,
and calls it with the bases as written.  Grail refused it as ``cannot subclass
a non-class base'' (test_descr test_metaclass, #3039), and handed a called
metaclass ``(object,)'' for a sole base that was no class.

The test loads tests/python/implicit_metaclass_from_instance_base.py and
compares every check with CPython's answer."
Class {
	#name : 'ImplicitMetaclassFromInstanceBaseTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ImplicitMetaclassFromInstanceBaseTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
ImplicitMetaclassFromInstanceBaseTestCase >> fixtureModuleName [

	^ 'implicit_metaclass_from_instance_base'

]

{ #category : 'Grail-Fixture' }
ImplicitMetaclassFromInstanceBaseTestCase >> fixturePath [

	^ 'tests/python/implicit_metaclass_from_instance_base.py'

]

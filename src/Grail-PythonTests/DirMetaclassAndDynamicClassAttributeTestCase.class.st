"A class is asked about its attributes through its metaclass, as CPython asks:
dir(C) calls a metaclass __dir__ (builtins >> ___metaclassDir___:), and a
types.DynamicClassAttribute read off the class falls back to the metaclass
__getattr__ (Object >> ___classDescriptorGet___:).  inspect's
classify_class_attrs and getmembers build on both: test_inspect's classify and
getmembers rows and test_pydoc's PydocWithMetaClasses rows.

The test loads tests/python/dir_metaclass_and_dynamic_class_attribute.py and
compares every check with CPython's answer."
Class {
	#name : 'DirMetaclassAndDynamicClassAttributeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DirMetaclassAndDynamicClassAttributeTestCase >> fixtureCheckCount [

	^ 19

]

{ #category : 'Grail-Fixture' }
DirMetaclassAndDynamicClassAttributeTestCase >> fixtureModuleName [

	^ 'dir_metaclass_and_dynamic_class_attribute'

]

{ #category : 'Grail-Fixture' }
DirMetaclassAndDynamicClassAttributeTestCase >> fixturePath [

	^ 'tests/python/dir_metaclass_and_dynamic_class_attribute.py'

]

{ #category : 'Grail-Fixture' }
DirMetaclassAndDynamicClassAttributeTestCase >> fixtureResultsName [

	^ #'r'

]

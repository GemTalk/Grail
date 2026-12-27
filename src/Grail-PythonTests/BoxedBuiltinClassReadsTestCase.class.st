"A subclass of int, float or str, and an IntEnum, IntFlag or StrEnum, reads
the built-in's methods off the class as the built-in's: MyInt.bit_length is
int.bit_length, StrEnum.__len__ is str.__len__. Grail's boxes are rooted at
AbstractPyInt, AbstractPyFloat and AbstractPyStr, so those reads used to fall
through to object's slot wrappers, to the enum metaclass, or to nothing
(#3106, #2864, #3204).

The test loads tests/python/boxed_builtin_class_reads.py and compares every
check with CPython's answer."
Class {
	#name : 'BoxedBuiltinClassReadsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BoxedBuiltinClassReadsTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
BoxedBuiltinClassReadsTestCase >> fixtureModuleName [

	^ 'boxed_builtin_class_reads'

]

{ #category : 'Grail-Fixture' }
BoxedBuiltinClassReadsTestCase >> fixturePath [

	^ 'tests/python/boxed_builtin_class_reads.py'

]

{ #category : 'Grail-Fixture' }
BoxedBuiltinClassReadsTestCase >> fixtureResultsName [

	^ #'r'

]

"A dict finds a str key by code-point equality, however the str was made.
PyDict >> compareKey:with: settles two exact strs with the kernel's
code-point comparison rather than the rich-comparison dispatch (#3378);
these checks pin what that must keep: str keys made in different ways meet,
strs that differ in one code point, in case or only in normalization stay
distinct, and a str subclass's own __eq__ is still consulted from either
side.  PyDict >> hashFunction: hashes an exact str directly too, so a str
subclass's own __hash__ must still place its instances.

The test loads tests/python/dict_str_key_equality.py and compares every
check with CPython's answer."
Class {
	#name : 'DictStrKeyEqualityTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DictStrKeyEqualityTestCase >> fixtureCheckCount [

	^ 9

]

{ #category : 'Grail-Fixture' }
DictStrKeyEqualityTestCase >> fixtureModuleName [

	^ 'dict_str_key_equality'

]

{ #category : 'Grail-Fixture' }
DictStrKeyEqualityTestCase >> fixturePath [

	^ 'tests/python/dict_str_key_equality.py'

]

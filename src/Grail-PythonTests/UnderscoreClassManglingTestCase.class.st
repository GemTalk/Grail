"A class named ``_'' mangles no private name, as CPython's doesn't: a class
name that is all underscores mangles nothing.  Grail mangled with the
parser's spelling of ``_'', so ``__a'' in class _ became ``_unused_____a''
and a module global ``__g'' read there was a NameError (#3054, test_pyclbr
test_cases).  __getstate__ of a computed __slots__ missed the slot in an
all-underscore class, ``class __'' as well.

The test loads tests/python/underscore_class_mangling.py and compares every
check with CPython's answer."
Class {
	#name : 'UnderscoreClassManglingTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
UnderscoreClassManglingTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
UnderscoreClassManglingTestCase >> fixtureModuleName [

	^ 'underscore_class_mangling'

]

{ #category : 'Grail-Fixture' }
UnderscoreClassManglingTestCase >> fixturePath [

	^ 'tests/python/underscore_class_mangling.py'

]

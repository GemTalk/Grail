"inspect.getsource(abc.ABCMeta) raises OSError, as under CPython's
pure-Python abc: abc.py stores ``ABCMeta.__module__ = 'abc''' after the class,
and a __module__ store on a class whose type is type drops its
__firstlineno__.  Grail made that drop only on the store path a type() class
takes; a class statement's ``C.__module__ = m'' took the accessor shortcut in
__setattr__:_: and kept its line.

The test loads tests/python/getsource_of_pure_python_abcmeta.py and compares
every check with CPython's answer."
Class {
	#name : 'GetsourceOfPurePythonAbcmetaTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GetsourceOfPurePythonAbcmetaTestCase >> fixtureCheckCount [

	^ 8

]

{ #category : 'Grail-Fixture' }
GetsourceOfPurePythonAbcmetaTestCase >> fixtureModuleName [

	^ 'getsource_of_pure_python_abcmeta'

]

{ #category : 'Grail-Fixture' }
GetsourceOfPurePythonAbcmetaTestCase >> fixturePath [

	^ 'tests/python/getsource_of_pure_python_abcmeta.py'

]

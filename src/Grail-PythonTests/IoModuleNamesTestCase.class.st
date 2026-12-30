"io's buffered and text classes are _io's and _pyio's are _pyio's, as in
CPython.  Grail's io takes those six classes (the Buffered* classes,
IncrementalNewlineDecoder, TextIOWrapper) from _pyio, and they were the very
same classes as _pyio's, so everything io built printed ``_pyio'':
sock.makefile('rb') read <_pyio.BufferedReader name=-1> (#3247).  _pyio now
defines them under _io's name, for io, and rebinds its own names to
subclasses carrying '_pyio'.

The test loads tests/python/io_module_names.py and compares every check with
CPython's answer: both modules and both reprs, and that io's and _pyio's
classes are distinct and each still works."
Class {
	#name : 'IoModuleNamesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
IoModuleNamesTestCase >> fixtureCheckCount [

	^ 24

]

{ #category : 'Grail-Fixture' }
IoModuleNamesTestCase >> fixtureModuleName [

	^ 'io_module_names'

]

{ #category : 'Grail-Fixture' }
IoModuleNamesTestCase >> fixturePath [

	^ 'tests/python/io_module_names.py'

]

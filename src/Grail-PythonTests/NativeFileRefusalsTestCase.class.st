"io's files refuse what CPython's C files refuse: pickling a file is
TypeError naming its type, iter() of a closed file is ValueError, tell() is
OSError while a for loop reads ahead until the end of the file or a flush or
seek, and io.TextIOWrapper.__new__ allocates an uninitialized wrapper.

The test loads tests/python/native_file_refusals.py and compares every check
with CPython's answer."
Class {
	#name : 'NativeFileRefusalsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NativeFileRefusalsTestCase >> fixtureCheckCount [

	^ 8

]

{ #category : 'Grail-Fixture' }
NativeFileRefusalsTestCase >> fixtureModuleName [

	^ 'native_file_refusals'

]

{ #category : 'Grail-Fixture' }
NativeFileRefusalsTestCase >> fixturePath [

	^ 'tests/python/native_file_refusals.py'

]

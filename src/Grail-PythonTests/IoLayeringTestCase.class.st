"open() answers CPython's layers: a BufferedReader, BufferedWriter or
BufferedRandom over a raw FileIO, the FileIO itself for buffering=0, and a
TextIOWrapper over the buffered file, closing together.  Every binary file
was the raw FileIO, and a text file a subclass of it (#2782).

The test loads tests/python/io_layering.py and compares every check with
CPython's answer."
Class {
	#name : 'IoLayeringTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
IoLayeringTestCase >> fixtureCheckCount [

	^ 59

]

{ #category : 'Grail-Fixture' }
IoLayeringTestCase >> fixtureModuleName [

	^ 'io_layering'

]

{ #category : 'Grail-Fixture' }
IoLayeringTestCase >> fixturePath [

	^ 'tests/python/io_layering.py'

]

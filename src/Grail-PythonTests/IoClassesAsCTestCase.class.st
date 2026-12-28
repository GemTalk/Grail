"io's buffered and text classes do what CPython's C classes do, which
_pyio's still do not: a failed __init__ leaves the object unusable;
TextIOWrapper() and reconfigure() check encoding and errors as C's argument
parsing does; _CHUNK_SIZE starts at 8192, takes only a positive int and
cannot be deleted; text writes are held until they come to _CHUNK_SIZE
bytes, in order even when buffer.write() writes again; close() is quiet when
asking closed detaches the wrapper; and BufferedReader fills its buffer
through raw.readinto() and refuses a count it cannot use.  io.IOBase,
RawIOBase, BufferedIOBase and TextIOBase, which are _pyio's, report the
module io, as CPython's do.

The test loads tests/python/io_classes_as_c.py and compares every check with
CPython's answer."
Class {
	#name : 'IoClassesAsCTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
IoClassesAsCTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
IoClassesAsCTestCase >> fixtureModuleName [

	^ 'io_classes_as_c'

]

{ #category : 'Grail-Fixture' }
IoClassesAsCTestCase >> fixturePath [

	^ 'tests/python/io_classes_as_c.py'

]

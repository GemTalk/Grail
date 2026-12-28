"A traceback finds a frame's source through its module's loader, as
CPython's does: every frame's globals go to linecache.lazycache() before a
line is read, so a module imported from a zip archive, or built by a loader
with get_source(), shows its lines in extract_stack(), extract_tb() and
StackSummary.extract().

The test loads tests/python/traceback_source_through_loader.py and compares
every check with CPython's answer."
Class {
	#name : 'TracebackSourceThroughLoaderTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TracebackSourceThroughLoaderTestCase >> fixtureCheckCount [

	^ 3

]

{ #category : 'Grail-Fixture' }
TracebackSourceThroughLoaderTestCase >> fixtureModuleName [

	^ 'traceback_source_through_loader'

]

{ #category : 'Grail-Fixture' }
TracebackSourceThroughLoaderTestCase >> fixturePath [

	^ 'tests/python/traceback_source_through_loader.py'

]

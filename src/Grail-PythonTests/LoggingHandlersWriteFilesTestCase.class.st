"logging.handlers exists (CPython 3.14.8's), and a FileHandler writes to its
file: it used to be a StreamHandler that never opened its file, so its records,
and basicConfig(filename=)'s, went to sys.stderr.

The test loads tests/python/logging_handlers_write_files.py and compares every
check with CPython's answer."
Class {
	#name : 'LoggingHandlersWriteFilesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
LoggingHandlersWriteFilesTestCase >> fixtureCheckCount [

	^ 9

]

{ #category : 'Grail-Fixture' }
LoggingHandlersWriteFilesTestCase >> fixtureModuleName [

	^ 'logging_handlers_write_files'

]

{ #category : 'Grail-Fixture' }
LoggingHandlersWriteFilesTestCase >> fixturePath [

	^ 'tests/python/logging_handlers_write_files.py'

]

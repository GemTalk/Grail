"A traceback's columns count UTF-8 bytes, as CPython's co_positions and
FrameSummary.colno do.  Grail counted characters, so after a non-ASCII
character the caret line started one column early for every extra byte, and
``raise ValueError('clé')'' drew a caret under the whole line where CPython
draws none (test_doctest test_unicode).

The test loads tests/python/traceback_columns_count_bytes.py and compares
every check with CPython's answer."
Class {
	#name : 'TracebackColumnsCountBytesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TracebackColumnsCountBytesTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
TracebackColumnsCountBytesTestCase >> fixtureModuleName [

	^ 'traceback_columns_count_bytes'

]

{ #category : 'Grail-Fixture' }
TracebackColumnsCountBytesTestCase >> fixturePath [

	^ 'tests/python/traceback_columns_count_bytes.py'

]

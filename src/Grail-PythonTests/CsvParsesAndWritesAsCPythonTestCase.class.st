"csv over a port of CPython's _csv.

Grail's csv was its own reduced module: dialects only as keyword arguments,
no Dialect, Sniffer, dialect registry or strict mode, every line ending
inside a quoted field replaced with \n (#1235), and each field built a
character at a time with a concatenation.  test_csv scored 23 failures and
79 errors of 134.  csv.py is now CPython 3.14.8's, verbatim, over _csv.py, a
port of Modules/_csv.c with its messages.

The test loads tests/python/csv_parses_and_writes_as_cpython.py and compares
every check with CPython's answer: dialect validation and its messages, the
argument errors, reading in each state of _csv.c's machine, writing in every
quoting mode, the registry and the Sniffer."
Class {
	#name : 'CsvParsesAndWritesAsCPythonTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CsvParsesAndWritesAsCPythonTestCase >> fixtureCheckCount [

	^ 30

]

{ #category : 'Grail-Fixture' }
CsvParsesAndWritesAsCPythonTestCase >> fixtureModuleName [

	^ 'csv_parses_and_writes_as_cpython'

]

{ #category : 'Grail-Fixture' }
CsvParsesAndWritesAsCPythonTestCase >> fixturePath [

	^ 'tests/python/csv_parses_and_writes_as_cpython.py'

]

{ #category : 'Grail-Fixture' }
CsvParsesAndWritesAsCPythonTestCase >> fixtureResultsName [

	^ #'r'

]

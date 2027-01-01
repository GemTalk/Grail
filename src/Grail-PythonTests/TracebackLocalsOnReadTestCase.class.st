"A traceback frame's f_locals says the same whenever it is first read (#1399)."
Class {
	#name : 'TracebackLocalsOnReadTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TracebackLocalsOnReadTestCase >> fixtureCheckCount [

	^ 32

]

{ #category : 'Grail-Fixture' }
TracebackLocalsOnReadTestCase >> fixtureModuleName [

	^ 'traceback_locals_on_read'

]

{ #category : 'Grail-Fixture' }
TracebackLocalsOnReadTestCase >> fixturePath [

	^ 'tests/python/traceback_locals_on_read.py'

]

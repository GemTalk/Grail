"Opening a named pipe waits for its other end while the other threads run (#3615)."
Class {
	#name : 'OsFifoTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsFifoTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
OsFifoTestCase >> fixtureModuleName [

	^ 'os_fifo'

]

{ #category : 'Grail-Fixture' }
OsFifoTestCase >> fixturePath [

	^ 'tests/python/os_fifo.py'

]

{ #category : 'Grail-Fixture' }
OsFifoTestCase >> fixtureResultsName [

	^ #'r'

]

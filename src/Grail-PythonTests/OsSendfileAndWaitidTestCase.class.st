"os.sendfile and os.waitid, and what uses them (#3615)."
Class {
	#name : 'OsSendfileAndWaitidTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsSendfileAndWaitidTestCase >> fixtureCheckCount [

	^ 20

]

{ #category : 'Grail-Fixture' }
OsSendfileAndWaitidTestCase >> fixtureModuleName [

	^ 'os_sendfile_and_waitid'

]

{ #category : 'Grail-Fixture' }
OsSendfileAndWaitidTestCase >> fixturePath [

	^ 'tests/python/os_sendfile_and_waitid.py'

]

{ #category : 'Grail-Fixture' }
OsSendfileAndWaitidTestCase >> fixtureResultsName [

	^ #'r'

]

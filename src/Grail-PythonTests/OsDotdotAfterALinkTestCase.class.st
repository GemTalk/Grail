"A path with .. after a link names a place beside what the link points to (#3771)."
Class {
	#name : 'OsDotdotAfterALinkTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsDotdotAfterALinkTestCase >> fixtureCheckCount [

	^ 17

]

{ #category : 'Grail-Fixture' }
OsDotdotAfterALinkTestCase >> fixtureModuleName [

	^ 'os_dotdot_after_a_link'

]

{ #category : 'Grail-Fixture' }
OsDotdotAfterALinkTestCase >> fixturePath [

	^ 'tests/python/os_dotdot_after_a_link.py'

]

{ #category : 'Grail-Fixture' }
OsDotdotAfterALinkTestCase >> fixtureResultsName [

	^ #'r'

]

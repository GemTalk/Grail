"datetime's fields and a frame's computed fields read off the class as
CPython's member and getset descriptors: ``timedelta.days'' a member,
``date.year'', ``time.hour'' and ``type(frame).f_locals'' getsets, each
answering only its own inspect predicate.  test_inspect's
test_excluding_predicates.

The test loads tests/python/datetime_frame_descriptors.py and compares every
check with CPython's answer."
Class {
	#name : 'DatetimeFrameDescriptorsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DatetimeFrameDescriptorsTestCase >> fixtureCheckCount [

	^ 24

]

{ #category : 'Grail-Fixture' }
DatetimeFrameDescriptorsTestCase >> fixtureModuleName [

	^ 'datetime_frame_descriptors'

]

{ #category : 'Grail-Fixture' }
DatetimeFrameDescriptorsTestCase >> fixturePath [

	^ 'tests/python/datetime_frame_descriptors.py'

]

{ #category : 'Grail-Fixture' }
DatetimeFrameDescriptorsTestCase >> fixtureResultsName [

	^ #'r'

]

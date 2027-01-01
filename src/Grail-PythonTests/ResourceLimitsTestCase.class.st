"The resource module and os.abort."
Class {
	#name : 'ResourceLimitsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ResourceLimitsTestCase >> fixtureCheckCount [

	^ 21

]

{ #category : 'Grail-Fixture' }
ResourceLimitsTestCase >> fixtureModuleName [

	^ 'resource_limits'

]

{ #category : 'Grail-Fixture' }
ResourceLimitsTestCase >> fixturePath [

	^ 'tests/python/resource_limits.py'

]

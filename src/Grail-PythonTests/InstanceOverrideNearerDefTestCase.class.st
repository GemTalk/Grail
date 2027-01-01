"One instance is given its own method; the others keep the nearest class's, not
a base's stored one (tests/python/instance_override_nearer_def.py)."
Class {
	#name : 'InstanceOverrideNearerDefTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
InstanceOverrideNearerDefTestCase >> fixtureCheckCount [

	^ 32

]

{ #category : 'Grail-Fixture' }
InstanceOverrideNearerDefTestCase >> fixtureModuleName [

	^ 'instance_override_nearer_def'

]

{ #category : 'Grail-Fixture' }
InstanceOverrideNearerDefTestCase >> fixturePath [

	^ 'tests/python/instance_override_nearer_def.py'

]

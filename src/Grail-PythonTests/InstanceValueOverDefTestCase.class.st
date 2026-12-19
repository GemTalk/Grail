"A value stored on an instance over a def is what that instance's calls reach.

After ``o.m = None'' over ``def m(self, p)'', CPython's ``o.m(1)'' and the
instance's own ``self.m(1)'' find the instance's attribute first and raise
TypeError.  Grail compiles both to a direct send of the def's method, and a
store on an instance gave the send's self-send dispatchers only a callable, so
the def ran.  A value that is not callable now gets them too when a def of its
name is there to stand over (Object class >> ___grailInstanceValueTakesADefsCalls___:).

The test loads tests/python/instance_value_over_def.py and compares every check
with CPython's answer."
Class {
	#name : 'InstanceValueOverDefTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
InstanceValueOverDefTestCase >> fixtureCheckCount [

	^ 6409

]

{ #category : 'Grail-Fixture' }
InstanceValueOverDefTestCase >> fixtureModuleName [

	^ 'instancevalueoverdef'

]

{ #category : 'Grail-Fixture' }
InstanceValueOverDefTestCase >> fixturePath [

	^ 'tests/python/instance_value_over_def.py'

]

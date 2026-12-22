"A missed ``in'' on a dict, set or frozenset is one hash probe, and the
stored object itself is still found by identity (#2946).

After a hash miss, __contains__ walked every stored key comparing identity,
for a NaN key, which is not equal to itself; it did so on every miss, so a
miss cost time in proportion to the table.  The walk now runs only for a key
not = to itself.  The fixture checks every membership answer against
CPython's (the stored NaN, a tuple holding it, an object unequal to itself,
a different NaN, unhashable probes) and that a miss on a 20,000-entry table
costs about what a hit does.

The test loads tests/python/dict_set_membership_misses.py and compares every
check with CPython's answer."
Class {
	#name : 'DictSetMembershipMissesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DictSetMembershipMissesTestCase >> fixtureCheckCount [

	^ 19

]

{ #category : 'Grail-Fixture' }
DictSetMembershipMissesTestCase >> fixtureModuleName [

	^ 'dict_set_membership_misses'

]

{ #category : 'Grail-Fixture' }
DictSetMembershipMissesTestCase >> fixturePath [

	^ 'tests/python/dict_set_membership_misses.py'

]

{ #category : 'Grail-Fixture' }
DictSetMembershipMissesTestCase >> fixtureResultsName [

	^ #'r'

]

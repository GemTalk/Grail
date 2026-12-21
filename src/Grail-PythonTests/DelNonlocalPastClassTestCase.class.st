"``del x'' of a ``nonlocal x'' reached past a class -- in a method of a class
defined in the function, or in a class body inside such a method -- raises
NameError when x is already unbound, as CPython's DELETE_DEREF does.  It
wrote nil without looking, so the delete succeeded, twice (#2583).

The test loads tests/python/del_nonlocal_past_class.py and compares every
check with CPython's answer."
Class {
	#name : 'DelNonlocalPastClassTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DelNonlocalPastClassTestCase >> fixtureCheckCount [

	^ 9

]

{ #category : 'Grail-Fixture' }
DelNonlocalPastClassTestCase >> fixtureModuleName [

	^ 'del_nonlocal_past_class'

]

{ #category : 'Grail-Fixture' }
DelNonlocalPastClassTestCase >> fixturePath [

	^ 'tests/python/del_nonlocal_past_class.py'

]

"An owner's __del__ runs before that of what it owns when the two die
together, as in CPython, where freeing the owner is what frees what it held
(#3413).  Grail ran the finalizers of objects that died together in the
order their watches were set, so whenever the owned object was made first --
the Inner of ``Outer(Inner())'', the raw file under a buffered one -- its
__del__ had already run when the owner's did.  FinalizerEphemeron class >>
_referrerFirst: orders each batch.

The test loads tests/python/del_referrer_first.py and compares every check
with CPython's answer."
Class {
	#name : 'DelReferrerFirstTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DelReferrerFirstTestCase >> fixtureCheckCount [

	^ 7

]

{ #category : 'Grail-Fixture' }
DelReferrerFirstTestCase >> fixtureModuleName [

	^ 'del_referrer_first'

]

{ #category : 'Grail-Fixture' }
DelReferrerFirstTestCase >> fixturePath [

	^ 'tests/python/del_referrer_first.py'

]

"A scope nested in a method -- a method of a class defined there, a nested def,
a class body -- that declares the method's ``self'' (or a classmethod's
``cls'') ``nonlocal'' and assigns it rebinds the method's receiver, and the
method reads the new value, as in CPython.  Grail switched the receiver to a
temp only when the method's own body rebound it, so the nested store wrote to
Smalltalk ``self'' and the method did not compile (#2790).

The test loads tests/python/nonlocal_rebinds_receiver.py and compares every
check with CPython's answer."
Class {
	#name : 'NonlocalRebindsReceiverTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NonlocalRebindsReceiverTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
NonlocalRebindsReceiverTestCase >> fixtureModuleName [

	^ 'nonlocal_rebinds_receiver'

]

{ #category : 'Grail-Fixture' }
NonlocalRebindsReceiverTestCase >> fixturePath [

	^ 'tests/python/nonlocal_rebinds_receiver.py'

]

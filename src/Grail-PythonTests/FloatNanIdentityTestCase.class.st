"A float operation that makes a NaN or an infinity makes a new float
(#3302).  float('nan') used to answer the kernel's one shared NaN, so
[float('nan')] == [float('nan')] was True and {float('nan'), float('nan')}
had one element; float.fromhex, divmod, several math functions and complex
abs and division answered the shared NaN or infinity too.  math.nan,
math.inf, cmath.nan and json's NaN stay single objects, as in CPython.

The test loads tests/python/float_nan_identity.py and compares every check
with CPython's answer."
Class {
	#name : 'FloatNanIdentityTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FloatNanIdentityTestCase >> fixtureCheckCount [

	^ 75

]

{ #category : 'Grail-Fixture' }
FloatNanIdentityTestCase >> fixtureModuleName [

	^ 'float_nan_identity'

]

{ #category : 'Grail-Fixture' }
FloatNanIdentityTestCase >> fixturePath [

	^ 'tests/python/float_nan_identity.py'

]

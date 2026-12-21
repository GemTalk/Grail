"int.__pow__(self, exp, mod) called directly is CPython's long_pow (#2886).

Integer >> __pow__:_: computed (self raisedTo: exp) \\ mod whatever the
operands were, so a non-int operand killed the gem, a zero modulus was an
uncatchable ZeroDivide, a negative exponent gave a Fraction where CPython takes
the modular inverse, and a big exponent overflowed before it was reduced.  It
now answers NotImplemented for a non-int operand and uses builtins pow()'s
modular helpers.

The test loads tests/python/int_pow_with_a_modulus.py and compares every check
with CPython's answer."
Class {
	#name : 'IntPowWithAModulusTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
IntPowWithAModulusTestCase >> fixtureCheckCount [

	^ 28

]

{ #category : 'Grail-Fixture' }
IntPowWithAModulusTestCase >> fixtureModuleName [

	^ 'intpowwithamodulus'

]

{ #category : 'Grail-Fixture' }
IntPowWithAModulusTestCase >> fixturePath [

	^ 'tests/python/int_pow_with_a_modulus.py'

]

"bool's methods inherited from int are int's, and take any int (#3543,
#3125).  Grail's bool is Smalltalk's Boolean, which is no Integer and
implements int's methods itself, so bool.bit_length was a handle of bool's
own: its __qualname__ read 'bool.bit_length', bool.bit_length(5) ran
Boolean's code on 5 and ended the program, and bool's slot wrappers refused
an int.  int.__add__(True, 1) ran Integer's code on a Boolean and ended the
program too.  The rows call both types' methods with ints and bools, and
check the handles' names, identity and reduction.

The test loads tests/python/bool_inherited_int_methods.py and compares every
check with CPython's answer."
Class {
	#name : 'BoolInheritedIntMethodsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BoolInheritedIntMethodsTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
BoolInheritedIntMethodsTestCase >> fixtureModuleName [

	^ 'bool_inherited_int_methods'

]

{ #category : 'Grail-Fixture' }
BoolInheritedIntMethodsTestCase >> fixturePath [

	^ 'tests/python/bool_inherited_int_methods.py'

]

{ #category : 'Grail-Fixture' }
BoolInheritedIntMethodsTestCase >> fixtureResultsName [

	^ #'r'

]

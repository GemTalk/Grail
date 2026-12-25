"A function's __annotations__ is computed on the first read and kept, so every
read answers the same dict and a key added to it stays (#2922): module
functions and methods of every kind, with nested defs, assignments,
``__annotate__ = None'', redefinition and a raising annotation as controls.
And a module's namespace has no ``__annotate__'' it did not store (#2923): a
PEP 563 module's and an unannotated one's ``vars(mod).get('__annotate__', d)''
is d, and the bare name is a NameError.

The test loads tests/python/function_annotations_identity.py and compares
every check with CPython's answer."
Class {
	#name : 'FunctionAnnotationsIdentityTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FunctionAnnotationsIdentityTestCase >> fixtureCheckCount [

	^ 20

]

{ #category : 'Grail-Fixture' }
FunctionAnnotationsIdentityTestCase >> fixtureModuleName [

	^ 'function_annotations_identity'

]

{ #category : 'Grail-Fixture' }
FunctionAnnotationsIdentityTestCase >> fixturePath [

	^ 'tests/python/function_annotations_identity.py'

]

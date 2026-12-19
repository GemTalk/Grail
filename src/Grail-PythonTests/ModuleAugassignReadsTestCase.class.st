"
An augmented assignment to a module name, at module scope or under
``global'', reads the name as a plain read does: a module's __doc__, a
top-level def and a builtin are found, and only a name bound nowhere raises
NameError (#2682: numpy.typing's ``__doc__ += ...'' stopped ``import pandas'').

The test loads tests/python/module_augassign_reads.py and compares every check
with CPython's answer.
"
Class {
	#name : 'ModuleAugassignReadsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleAugassignReadsTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
ModuleAugassignReadsTestCase >> fixtureModuleName [

	^ 'moduleaugassignreads'

]

{ #category : 'Grail-Fixture' }
ModuleAugassignReadsTestCase >> fixturePath [

	^ 'tests/python/module_augassign_reads.py'

]

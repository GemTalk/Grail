"dir(m) and vars(m) of the modules written in Smalltalk list what reads
(#3435): no private Smalltalk helper (struct >> _kwAt:in:) is listed, and
warnings.catch_warnings, cmath.acos and the other names a module serves
from its __getattr__:, and every such module's __name__, __doc__,
__package__ and __loader__ are.

The test loads tests/python/module_dir_lists_what_reads.py and compares every
check with CPython's answer."
Class {
	#name : 'ModuleDirListsWhatReadsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleDirListsWhatReadsTestCase >> fixtureCheckCount [

	^ 8

]

{ #category : 'Grail-Fixture' }
ModuleDirListsWhatReadsTestCase >> fixtureModuleName [

	^ 'module_dir_lists_what_reads'

]

{ #category : 'Grail-Fixture' }
ModuleDirListsWhatReadsTestCase >> fixturePath [

	^ 'tests/python/module_dir_lists_what_reads.py'

]

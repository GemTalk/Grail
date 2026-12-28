"exec() of source that opens with a docstring binds it as __doc__ in the
namespace the code runs in, as CPython's compiler does for module code
(#3407).  Single mode binds none, and optimize level 2 drops it.

The test loads tests/python/exec_binds_docstring.py and compares every check
with CPython's answer."
Class {
	#name : 'ExecBindsDocstringTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecBindsDocstringTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
ExecBindsDocstringTestCase >> fixtureModuleName [

	^ 'exec_binds_docstring'

]

{ #category : 'Grail-Fixture' }
ExecBindsDocstringTestCase >> fixturePath [

	^ 'tests/python/exec_binds_docstring.py'

]

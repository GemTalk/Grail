"A module's function written in C has CPython's signature -- ``math.sin'' is
(x, /), ``os.stat'' (path, *, dir_fd=None, follow_symlinks=True) -- from the
text CPython 3.14.8's carries (_grail_text_signatures MODULE_TEXT_SIGNATURES).
Grail's native module functions answered () for every one.

The test loads tests/python/module_function_signatures.py and compares every
check with CPython's answer."
Class {
	#name : 'ModuleFunctionSignaturesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleFunctionSignaturesTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
ModuleFunctionSignaturesTestCase >> fixtureModuleName [

	^ 'module_function_signatures'

]

{ #category : 'Grail-Fixture' }
ModuleFunctionSignaturesTestCase >> fixturePath [

	^ 'tests/python/module_function_signatures.py'

]

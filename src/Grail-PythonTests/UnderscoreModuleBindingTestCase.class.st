"A module's ``_'' is stored as ``_'' (#2854): every way a module binds or reads
``_'' -- assignment, loops, imports, defs and classes (repeated, conditional,
decorated), a function's ``global'', globals(), exec, another module -- reaches
the one binding CPython has, and none of them shows the parser's
``___unused___'' rename.

The test loads tests/python/underscore_module_binding.py and compares every
check with CPython's answer."
Class {
	#name : 'UnderscoreModuleBindingTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
UnderscoreModuleBindingTestCase >> fixtureCheckCount [

	^ 31

]

{ #category : 'Grail-Fixture' }
UnderscoreModuleBindingTestCase >> fixtureModuleName [

	^ 'underscore_module_binding'

]

{ #category : 'Grail-Fixture' }
UnderscoreModuleBindingTestCase >> fixturePath [

	^ 'tests/python/underscore_module_binding.py'

]

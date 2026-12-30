"A module's __spec__._initializing is true while its import runs its body, as
CPython's _load_unlocked makes it, and the import errors read it (#3582).
Grail had no such attribute, and called a module being reloaded partially
initialized.

The test loads tests/python/module_spec_initializing.py and compares every
check with CPython's answer: during and after an import, in a cycle, after a
failed one, a reload, module_from_spec, a package and a namespace package, a
Python loader's spec, a spec the program puts on a module, and errors that
follow what the program stores there."
Class {
	#name : 'ModuleSpecInitializingTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleSpecInitializingTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
ModuleSpecInitializingTestCase >> fixtureModuleName [

	^ 'module_spec_initializing'

]

{ #category : 'Grail-Fixture' }
ModuleSpecInitializingTestCase >> fixturePath [

	^ 'tests/python/module_spec_initializing.py'

]

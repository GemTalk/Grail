"A missing name read from a module above its ``def __getattr__'' (PEP 562)
is an AttributeError, as in CPython, so a package's submodules can import each
other while it is still at its own imports, as asyncio's do.  It was NameError:
name '__getattr__' is not defined (#4040).

The test loads tests/python/module_getattr_before_def.py and compares every
check with CPython's answer."
Class {
	#name : 'ModuleGetattrBeforeDefTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleGetattrBeforeDefTestCase >> fixtureCheckCount [

	^ 6

]

{ #category : 'Grail-Fixture' }
ModuleGetattrBeforeDefTestCase >> fixtureModuleName [

	^ 'module_getattr_before_def'

]

{ #category : 'Grail-Fixture' }
ModuleGetattrBeforeDefTestCase >> fixturePath [

	^ 'tests/python/module_getattr_before_def.py'

]

{ #category : 'Grail-Fixture' }
ModuleGetattrBeforeDefTestCase >> fixtureResultsName [

	^ #'r'

]

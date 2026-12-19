"A module may be named what no identifier can spell.

``__import__('@test_<pid>_tmp')'' imports ``@test_<pid>_tmp.py'' in CPython
(test_source_encoding test_file_parse).  Grail backs a module with a GemStone
class named after it, and GemStone refuses a class name that is not an
identifier, so the import was ArgumentError 2149.  Such a name now gets an
escaped class name (importlib >> ___asSmalltalkModuleName___:), and Python
sees only its own.

The test loads tests/python/module_name_not_an_identifier.py and compares
every check with CPython's answer."
Class {
	#name : 'ModuleNameNotAnIdentifierTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleNameNotAnIdentifierTestCase >> fixtureCheckCount [

	^ 63

]

{ #category : 'Grail-Fixture' }
ModuleNameNotAnIdentifierTestCase >> fixtureModuleName [

	^ 'module_name_not_an_identifier'

]

{ #category : 'Grail-Fixture' }
ModuleNameNotAnIdentifierTestCase >> fixturePath [

	^ 'tests/python/module_name_not_an_identifier.py'

]

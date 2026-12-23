"A module object is not a dict, and is not taken for a mapping (#3066).

In Smalltalk a module is a SymbolDictionary, so isinstance(m, dict) was True for
every module, and dict(m), d.update(m), {**m}, d | m and json.dumps(m) took a
module for a mapping.  A module's namespace and sys.modules stay dicts.

The test loads tests/python/module_is_not_a_dict.py and compares every check
with CPython's answer."
Class {
	#name : 'ModuleIsNotADictTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleIsNotADictTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
ModuleIsNotADictTestCase >> fixtureModuleName [

	^ 'module_is_not_a_dict'

]

{ #category : 'Grail-Fixture' }
ModuleIsNotADictTestCase >> fixturePath [

	^ 'tests/python/module_is_not_a_dict.py'

]

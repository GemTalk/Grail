"sys.builtin_module_names agrees with the modules whose spec is built-in:
_imp, BuiltinImporter and the imported module call every listed name
built-in, and every loaded module whose spec says built-in is listed.  Grail
kept an eight-name literal that named two .py modules and left out zlib, json
and the other Smalltalk modules (#3448).  SysTestCase >>
testBuiltinModuleNamesAreTheSmalltalkModules keeps the constant in step.

The test loads tests/python/builtin_module_names_match_builtin_specs.py and
compares every check with CPython's answer."
Class {
	#name : 'BuiltinModuleNamesMatchBuiltinSpecsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinModuleNamesMatchBuiltinSpecsTestCase >> fixtureCheckCount [

	^ 7

]

{ #category : 'Grail-Fixture' }
BuiltinModuleNamesMatchBuiltinSpecsTestCase >> fixtureModuleName [

	^ 'builtin_module_names_match_builtin_specs'

]

{ #category : 'Grail-Fixture' }
BuiltinModuleNamesMatchBuiltinSpecsTestCase >> fixturePath [

	^ 'tests/python/builtin_module_names_match_builtin_specs.py'

]

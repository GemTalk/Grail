"
``m.f(x)'' calls what f is bound to in m, also after m's own code bound the name
again or deleted it (#4044; module >> ___divertReboundDefs___:).

The test loads tests/python/module_rebinds_its_def.py and compares every check
with CPython's answer.
"
Class {
	#name : 'ModuleRebindsItsDefTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleRebindsItsDefTestCase >> fixtureCheckCount [

	^ 78

]

{ #category : 'Grail-Fixture' }
ModuleRebindsItsDefTestCase >> fixtureModuleName [

	^ 'module_rebinds_its_def'

]

{ #category : 'Grail-Fixture' }
ModuleRebindsItsDefTestCase >> fixturePath [

	^ 'tests/python/module_rebinds_its_def.py'

]

"A module whose body replaces its own sys.modules entry,
``sys.modules[__name__] = other'', is what every import of it binds, the
import that ran the body included, as CPython's _load_unlocked answers the
entry once the body has run.  Grail answered the module it built for the
file (GemTalk/Grail#3428).  decimal is that idiom, now that decimal.py is
CPython's: with no _decimal it puts _pydecimal in its place.

The test loads tests/python/module_replacing_its_sys_modules_entry.py and
compares every check with CPython's answer."
Class {
	#name : 'ModuleReplacingItsSysModulesEntryTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleReplacingItsSysModulesEntryTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
ModuleReplacingItsSysModulesEntryTestCase >> fixtureModuleName [

	^ 'module_replacing_its_sys_modules_entry'

]

{ #category : 'Grail-Fixture' }
ModuleReplacingItsSysModulesEntryTestCase >> fixturePath [

	^ 'tests/python/module_replacing_its_sys_modules_entry.py'

]

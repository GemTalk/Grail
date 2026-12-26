"A submodule left in sys.modules by an earlier module of its parent's name is
not bound onto a later one, as in CPython, which binds a submodule onto its
package only as it imports it.  registerModule:with: used to bind every
'spam.*' entry in sys.modules onto each new 'spam', so after a test deleted
sys.modules['spam'] and kept 'spam.ham', the next spam had a ham attribute.
It now binds only the submodules it registered while the package was absent
(importlib class >> ___bindOrphansOf___:on:).

The test loads tests/python/stale_submodule_rebind.py and compares every check
with CPython's answer."
Class {
	#name : 'StaleSubmoduleRebindTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StaleSubmoduleRebindTestCase >> fixtureCheckCount [

	^ 6

]

{ #category : 'Grail-Fixture' }
StaleSubmoduleRebindTestCase >> fixtureModuleName [

	^ 'stale_submodule_rebind'

]

{ #category : 'Grail-Fixture' }
StaleSubmoduleRebindTestCase >> fixturePath [

	^ 'tests/python/stale_submodule_rebind.py'

]

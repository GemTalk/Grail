"A name exec(src, g) binds and then deletes leaves g, even when it had
reached g while the exec ran (#3516): through a __globals__ read of a
function the exec made, or another exec into the same dict.  It stayed in g,
and the next exec into g bound it again.

The test loads tests/python/exec_delete_after_sync.py and compares every
check with CPython's answer; testThePinnedDifferencesStillHold checks what
Grail still answers differently (#3530)."
Class {
	#name : 'ExecDeleteAfterSyncTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecDeleteAfterSyncTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
ExecDeleteAfterSyncTestCase >> fixtureModuleName [

	^ 'exec_delete_after_sync'

]

{ #category : 'Grail-Fixture' }
ExecDeleteAfterSyncTestCase >> fixturePath [

	^ 'tests/python/exec_delete_after_sync.py'

]

{ #category : 'Grail-Fixture' }
ExecDeleteAfterSyncTestCase >> fixtureResultsName [

	^ #'r'

]

{ #category : 'Grail-Tests' }
ExecDeleteAfterSyncTestCase >> testThePinnedDifferencesStillHold [
	"A read of the dict while the exec runs still misses what the source bound
	or deleted since the last sync, as KNOWN_DIVERGENCES says (#3530).  One
	that changes has been fixed, and belongs in EXPECTED."

	| mod stale |
	self ___forget___.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/' , self fixturePath
		name: self fixtureModuleName.
	stale := (mod @env1:___pyAttrLoad___: #'stale_pins') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: stale size = 0
		description: ((1 to: stale size) collect: [:i | (stale at: i) asString]) printString

]

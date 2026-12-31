"A name exec(src, g) binds and then deletes leaves g, even when it had
reached g while the exec ran (#3516): through a __globals__ read of a
function the exec made, or another exec into the same dict.  It stayed in g,
and the next exec into g bound it again.

The dict is a live view of the scope the source runs in now, so a read of it
while the exec runs sees each binding and deletion too (#3530).

The test loads tests/python/exec_delete_after_sync.py and compares every
check with CPython's answer."
Class {
	#name : 'ExecDeleteAfterSyncTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecDeleteAfterSyncTestCase >> fixtureCheckCount [

	^ 17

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

"A value Python discards as the last statement of a ``with'' or ``try'' body
is gone by the time the cleanup runs.  The body runs as a block whose value is
its last statement's, and the ensure: that runs __exit__ or the finally held
that value until the cleanup returned -- so an unawaited coroutine survived a
gc.collect() made there, and mock's assertNeverAwaited saw no RuntimeWarning.
The IR with-body now ends with nil, as the text's ends with ``true'' (WithAst
>> ___emitIRItem___:on:), and BaseException >> ___ensureFinally___:finally:
drops the try body's value before the finally runs, for both arms.

The test loads tests/python/discarded_value_outlives_cleanup.py and compares
every check with CPython's answer."
Class {
	#name : 'DiscardedValueOutlivesCleanupTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DiscardedValueOutlivesCleanupTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
DiscardedValueOutlivesCleanupTestCase >> fixtureModuleName [

	^ 'discarded_value_outlives_cleanup'

]

{ #category : 'Grail-Fixture' }
DiscardedValueOutlivesCleanupTestCase >> fixturePath [

	^ 'tests/python/discarded_value_outlives_cleanup.py'

]

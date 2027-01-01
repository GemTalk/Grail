"
A signal raised on another thread, by _thread.interrupt_main() or
signal.raise_signal(), is handled by the main thread (#3965; _thread class >>
___runPendingSignals___).

The test loads tests/python/interrupt_main_from_a_thread.py and compares every
check with CPython's answer.
"
Class {
	#name : 'InterruptMainFromAThreadTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
InterruptMainFromAThreadTestCase >> fixtureCheckCount [

	^ 19

]

{ #category : 'Grail-Fixture' }
InterruptMainFromAThreadTestCase >> fixtureModuleName [

	^ 'interrupt_main_from_a_thread'

]

{ #category : 'Grail-Fixture' }
InterruptMainFromAThreadTestCase >> fixturePath [

	^ 'tests/python/interrupt_main_from_a_thread.py'

]

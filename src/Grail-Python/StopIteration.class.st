"Python StopIteration exception.

Carries the iterator's return value as the ``value' attribute (PEP 380).
It is DERIVED from args rather than stored: every construction path already
routes through ___args___:, so a single reader keeps ``StopIteration(v).value'
and ``raise StopIteration(v)' agreeing without each path remembering to set a
slot.  An explicit ``e.value = x' store lands in dynamic-instVar storage,
which ___pyAttrLoad___ probes BEFORE methods, so the assignment shadows the
derivation with no setter needed.

"
Class {
	#name : 'StopIteration',
	#superclass : 'Exception',
	#category : 'Grail-Exceptions'
}

{ #category : 'Grail-Python Attribute Hook' }
StopIteration class >> ___pythonValueAttrs___ [
	"``e.value'' is the returned VALUE, not a callable, so ___pyAttrLoad___ must
	perform the accessor instead of wrapping it as a BoundMethod -- without this
	``e.value'' answered ``<BoundMethod object ...>'' and every comparison
	against it silently failed rather than erroring.

	Extends the inherited set (args / __traceback__ / the chaining trio) rather
	than replacing it; BaseException builds a fresh IdentitySet per call, so
	adding to the answer is safe."

	^ super ___pythonValueAttrs___
		add: #'value';
		yourself

]

{ #category : 'Grail-Signalling' }
StopIteration class >> ___signalEnd___ [
	"An iterator is spent.  A native iterator's ___next___: is told which class
	reports that: this one for a __next__ call, whose caller may read the
	exception's traceback, or PythonLoopDrained for a loop, which only needs to
	stop and so should not pay to capture the stack (#3644).

	Signalled as every other exception the runtime raises is.  A bare #signal
	left out what CPython gives this one too: the exception being handled as
	its __context__, and a traceback when it is the session's first."

	^ self @env1:___signalReturn___: None

]

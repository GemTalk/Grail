Extension { #name : 'Break' }

{ #category : 'Grail-Signals' }
Break >> _signal [
	"A soft break was asked for, and _signalAsync:, which the VM sends between
	two bytecodes, sends this.  A signal that has arrived for a Python program
	asks for one (PyProcessSignals), and its handler runs here, ahead of the
	search for a Smalltalk handler: Grail's own, on: AbstractException, would
	take the Break for an error of what they guard.

	In ./grail every soft break is the library's.  One that finds nothing noted
	came while another was being served, and has nothing left to do.  Answering
	resumes what the session was doing."

	PyProcessSignals isActive ifTrue: [
		PyProcessSignals ___arrived___.
		^ nil].
	^ super _signal

]

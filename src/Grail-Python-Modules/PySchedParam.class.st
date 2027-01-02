"
os.sched_param: the scheduling parameters of a process, a struct sequence of
one field (Modules/posixmodule.c, SchedParamType).  Its constructor takes the
priority itself and not a sequence.
"
Class {
	#name : 'PySchedParam',
	#superclass : 'PyStructSequence',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Fields' }
PySchedParam class >> ___fieldDocs___ [
	"CPython's docstring of each named field."

	^ #(
		#(#'sched_priority' 'the scheduling priority'))

]

{ #category : 'Grail-Fields' }
PySchedParam class >> ___sequenceNames___ [
	^ #(#'sched_priority')

]

{ #category : 'Grail-Fields' }
PySchedParam class >> ___typeName___ [
	^ 'posix.sched_param'

]

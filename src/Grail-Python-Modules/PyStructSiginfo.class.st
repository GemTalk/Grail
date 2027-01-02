"
signal.struct_siginfo: what is known of a signal that sigwaitinfo() or
sigtimedwait() took, a struct sequence (Modules/signalmodule.c).
"
Class {
	#name : 'PyStructSiginfo',
	#superclass : 'PyStructSequence',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Fields' }
PyStructSiginfo class >> ___sequenceNames___ [
	^ #(#'si_signo' #'si_code' #'si_errno' #'si_pid' #'si_uid' #'si_status' #'si_band')

]

{ #category : 'Grail-Fields' }
PyStructSiginfo class >> ___typeName___ [
	^ 'signal.struct_siginfo'

]

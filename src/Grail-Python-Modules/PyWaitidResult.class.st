"
os.waitid_result: what os.waitid answers about a child, a struct sequence
(Modules/posixmodule.c, WaitidResultType).
"
Class {
	#name : 'PyWaitidResult',
	#superclass : 'PyStructSequence',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Fields' }
PyWaitidResult class >> ___sequenceNames___ [
	^ #(#'si_pid' #'si_uid' #'si_signo' #'si_status' #'si_code')

]

{ #category : 'Grail-Fields' }
PyWaitidResult class >> ___typeName___ [
	^ 'posix.waitid_result'

]

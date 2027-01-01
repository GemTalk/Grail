"
resource.struct_rusage: what a process has used, a struct sequence
(Modules/resource.c).
"
Class {
	#name : 'PyStructRusage',
	#superclass : 'PyStructSequence',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Fields' }
PyStructRusage class >> ___sequenceNames___ [
	^ #(#'ru_utime' #'ru_stime' #'ru_maxrss' #'ru_ixrss' #'ru_idrss' #'ru_isrss'
		#'ru_minflt' #'ru_majflt' #'ru_nswap' #'ru_inblock' #'ru_oublock' #'ru_msgsnd'
		#'ru_msgrcv' #'ru_nsignals' #'ru_nvcsw' #'ru_nivcsw')

]

{ #category : 'Grail-Fields' }
PyStructRusage class >> ___typeName___ [
	^ 'resource.struct_rusage'

]

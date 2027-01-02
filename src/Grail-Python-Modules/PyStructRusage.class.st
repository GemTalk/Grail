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
PyStructRusage class >> ___fieldDocs___ [
	"CPython's docstring of each named field."

	^ #(
		#(#'ru_utime' 'user time used')
		#(#'ru_stime' 'system time used')
		#(#'ru_maxrss' 'max. resident set size')
		#(#'ru_ixrss' 'shared memory size')
		#(#'ru_idrss' 'unshared data size')
		#(#'ru_isrss' 'unshared stack size')
		#(#'ru_minflt' 'page faults not requiring I/O')
		#(#'ru_majflt' 'page faults requiring I/O')
		#(#'ru_nswap' 'number of swap outs')
		#(#'ru_inblock' 'block input operations')
		#(#'ru_oublock' 'block output operations')
		#(#'ru_msgsnd' 'IPC messages sent')
		#(#'ru_msgrcv' 'IPC messages received')
		#(#'ru_nsignals' 'signals received')
		#(#'ru_nvcsw' 'voluntary context switches')
		#(#'ru_nivcsw' 'involuntary context switches'))

]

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

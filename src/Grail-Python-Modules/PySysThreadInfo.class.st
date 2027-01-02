"
sys.thread_info: the thread implementation, a struct sequence of name, lock and version (Python/thread.c, PyThread_GetInfo).
name is 'pthread', as CPython's is wherever _POSIX_THREADS is defined ('nt' is Windows'), and every platform GemStone runs on is POSIX. test_sys's test_thread_info requires 'pthread' on Linux and FreeBSD; Grail answered None, which failed it in CI and passed on macOS, where None is allowed.
lock and version are None, which documents them as unknown: Grail's Python threads are GemStone processes and its locks GemStone's, neither CPython's 'semaphore' nor its 'mutex+cond', and there is no thread library version to report.
"
Class {
	#name : 'PySysThreadInfo',
	#superclass : 'PyStructSequence',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Fields' }
PySysThreadInfo class >> ___fieldDocs___ [
	"CPython's docstring of each named field."

	^ #(
		#(#'name' 'name of the thread implementation')
		#(#'lock' 'name of the lock implementation')
		#(#'version' 'name and version of the thread library'))

]

{ #category : 'Grail-Fields' }
PySysThreadInfo class >> ___sequenceNames___ [
	^ #(#'name' #'lock' #'version')

]

{ #category : 'Grail-Fields' }
PySysThreadInfo class >> ___sysInstance___ [
	^ self ___sequence___: { 'pthread'. None. None } named: nil

]

{ #category : 'Grail-Fields' }
PySysThreadInfo class >> ___typeName___ [
	^ 'sys.thread_info'

]

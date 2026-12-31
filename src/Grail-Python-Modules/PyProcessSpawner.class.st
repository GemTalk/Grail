"Starts a program with libc's posix_spawn(3), for os.posix_spawn,
os.posix_spawnp and os.spawn*.

A gem cannot fork itself, and posix_spawn does not ask it to: the C library
starts the program in one call.  The strings go to it as the bytes they are,
with no shell between, and a program that cannot be started is the call's own
error.  The options are posix_spawn's.  One this system does not have raises
NotImplementedError.

An instance is a child that nobody has waited for yet.  It is in
PyHostProcess class >> ___children___ with subprocess's, which is where os.wait()
and os.waitpid(-1) look.

	pid		the child's process id"
Class {
	#name : 'PyProcessSpawner',
	#superclass : 'Object',
	#instVars : [
		'pid'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Children' }
PyProcessSpawner class >> forPid: aPid [

	^ self new setPid: aPid

]

{ #category : 'Grail-Children' }
PyProcessSpawner >> setPid: aPid [

	pid := aPid

]

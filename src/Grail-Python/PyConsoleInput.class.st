"The program's standard input as bytes, where ./grail says that descriptor 0 is
the program's and it is not a terminal (SessionTemps #GrailConsoleIn).

sys.stdin, sys.stdin.buffer, input() and the prompt read one line at a time with
GsFile stdin nextLine, which cannot carry a stream of bytes: a pipe's last line
was lost when it had no newline, a file's gained one, a NUL ended nothing but
vanished, and a byte that is not UTF-8 came back as two (#4078).  They all take
their bytes from this one object now, so what one of them leaves the next gets.

A read asks the system once and takes what there is, so a program that is sent
four bytes and asks for four gets them while the pipe is still open.

Instance variables:
* descriptor -- the file descriptor, 0
* pending -- a ByteArray: what was read and not taken yet"
Class {
	#name : 'PyConsoleInput',
	#superclass : 'Object',
	#instVars : [
		'descriptor',
		'pending'
	],
	#gs_superclassDictionary : 'Globals',
	#category : 'Grail-Console'
}

{ #category : 'Grail-Instance Creation' }
PyConsoleInput class >> current [
	"The one ./grail installed for this session, or nil."

	^ SessionTemps current at: #'GrailConsoleIn' otherwise: nil

]

{ #category : 'Grail-Instance Creation' }
PyConsoleInput class >> installOn: aDescriptor [
	"Read aDescriptor for this session's standard input.  It may be a pipe, so a
	read of it lets the program's other threads run (os class >> ___pipeFds)."

	| inst |
	os @env1:___pipeFds add: aDescriptor.
	inst := self new.
	inst ___descriptor___: aDescriptor.
	SessionTemps current at: #'GrailConsoleIn' put: inst.
	^ inst

]

{ #category : 'Grail-Private' }
PyConsoleInput >> ___descriptor___: aDescriptor [

	descriptor := aDescriptor.
	pending := ByteArray new

]

{ #category : 'Grail-Private' }
PyConsoleInput >> ___read___ [
	"What one read of the descriptor gives: empty at the end of the input."

	^ (os @env1:instance) @env1:read: descriptor _: 65536

]

{ #category : 'Grail-Private' }
PyConsoleInput >> ___take___: count [

	| answer |
	count >= pending size ifTrue: [
		answer := pending.
		pending := ByteArray new.
		^ answer].
	answer := pending copyFrom: 1 to: count.
	pending := pending copyFrom: count + 1 to: pending size.
	^ answer

]

{ #category : 'Grail-Reading' }
PyConsoleInput >> nextBytes [
	"What is pending, else what one read gives: empty at the end of the input."

	pending isEmpty ifTrue: [^ self ___read___].
	^ self ___take___: pending size

]

{ #category : 'Grail-Reading' }
PyConsoleInput >> nextCharacters: count [
	"The bytes of the next count characters, or of the ones left.  A byte that
	starts no character counts as one, and the decoder reports it."

	| out left chunk size next byte |
	count < 1 ifTrue: [^ ByteArray new].
	out := WriteStream on: ByteArray new.
	left := count.
	next := 1.
	[chunk := self nextBytes.
	 size := chunk size.
	 [left > 0 and: [next <= size]] whileTrue: [
		byte := chunk at: next.
		next := next + (byte < 16rC2
			ifTrue: [1]
			ifFalse: [byte < 16rE0
				ifTrue: [2]
				ifFalse: [byte < 16rF0 ifTrue: [3] ifFalse: [byte < 16rF5 ifTrue: [4] ifFalse: [1]]]]).
		left := left - 1].
	 size > 0 and: [left > 0 or: [next > (size + 1)]]] whileTrue: [
		out nextPutAll: chunk.
		next := next - size].
	next <= size ifTrue: [
		self unread: (chunk copyFrom: next to: size).
		chunk := chunk copyFrom: 1 to: next - 1].
	^ out nextPutAll: chunk; contents

]

{ #category : 'Grail-Reading' }
PyConsoleInput >> nextLine [
	"The next line with its newline, or what follows the last newline: empty at
	the end of the input."

	| out chunk lf |
	out := nil.
	[chunk := self nextBytes.
	 lf := chunk isEmpty ifTrue: [0] ifFalse: [chunk indexOf: 10].
	 lf = 0 and: [chunk notEmpty]] whileTrue: [
		out == nil ifTrue: [out := WriteStream on: ByteArray new].
		out nextPutAll: chunk].
	lf > 0 ifTrue: [
		self unread: (chunk copyFrom: lf + 1 to: chunk size).
		chunk := chunk copyFrom: 1 to: lf].
	out == nil ifTrue: [^ chunk].
	^ out nextPutAll: chunk; contents

]

{ #category : 'Grail-Reading' }
PyConsoleInput >> unread: someBytes [
	"Put back bytes that a read took and its caller did not want."

	someBytes isEmpty ifFalse: [pending := someBytes , pending]

]

{ #category : 'Grail-Reading' }
PyConsoleInput >> upToEnd [
	"Everything up to the end of the input."

	| out chunk |
	out := WriteStream on: ByteArray new.
	[(chunk := self nextBytes) isEmpty] whileFalse: [out nextPutAll: chunk].
	^ out contents

]

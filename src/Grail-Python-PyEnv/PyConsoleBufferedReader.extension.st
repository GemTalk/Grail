Extension { #name : 'PyConsoleBufferedReader' }

{ #category : 'Grail-Reading' }
PyConsoleBufferedReader >> ___keep___: someBytes [
	"Hold back the bytes a read did not take, for the next read to answer first."

	| input |
	input := PyConsoleInput @env0:current.
	input == nil ifFalse: [^ input @env0:unread: someBytes].
	someBytes @env0:isEmpty ifFalse: [
		self @env0:dynamicInstVarAt: #'_pending' put: someBytes]

]

{ #category : 'Grail-Reading' }
PyConsoleBufferedReader >> ___nextChunk___ [
	"The bytes an earlier read held back, else the console's next line --
	newline included -- encoded as UTF-8, or empty bytes at end of input.  The
	line comes from the text stream's readline, so input arrives from the same
	source sys.stdin and input() read.

	Where descriptor 0 is the program's, they are what one read of it gives, line
	or no line (PyConsoleInput)."

	| pending input |
	input := PyConsoleInput @env0:current.
	input == nil ifFalse: [^ input @env0:nextBytes].
	pending := self @env0:dynamicInstVarAt: #'_pending'.
	(pending @env0:notNil and: [pending @env0:notEmpty]) ifTrue: [
		self @env0:dynamicInstVarAt: #'_pending' put: nil.
		^ pending].
	^ self ___stream___ readline @env0:encodeAsUTF8 @env0:asByteArray

]

{ #category : 'Grail-Reading' }
PyConsoleBufferedReader >> ___take___: count from: chunk [
	"At most count bytes of chunk; the rest is held back."

	chunk @env0:size @env0:<= count ifTrue: [^ chunk].
	self ___keep___: (chunk @env0:copyFrom: count @env0:+ 1 to: chunk @env0:size).
	^ chunk @env0:copyFrom: 1 to: count

]

{ #category : 'Grail-Reading' }
PyConsoleBufferedReader >> __iter__ [
	^ self

]

{ #category : 'Grail-Reading' }
PyConsoleBufferedReader >> __next__ [
	| line |
	line := self readline.
	line @env0:isEmpty ifTrue: [^ StopIteration ___signal___: None].
	^ line

]

{ #category : 'Grail-Reading' }
PyConsoleBufferedReader >> read [
	"Everything up to end of input."

	| out chunk |
	out := WriteStream @env0:on: ByteArray @env0:new.
	[(chunk := self ___nextChunk___) @env0:isEmpty]
		@env0:whileFalse: [out @env0:nextPutAll: chunk].
	^ out @env0:contents

]

{ #category : 'Grail-Reading' }
PyConsoleBufferedReader >> read: count [
	"At most count bytes, reading lines until there are that many or the input
	ends -- CPython's read(n).  A negative or None count reads to the end."

	| out chunk |
	(count == None or: [count @env0:< 0]) ifTrue: [^ self read].
	out := WriteStream @env0:on: ByteArray @env0:new.
	[out @env0:size @env0:< count and: [(chunk := self ___nextChunk___) @env0:notEmpty]]
		@env0:whileTrue: [
			out @env0:nextPutAll: (self ___take___: count @env0:- out @env0:size from: chunk)].
	^ out @env0:contents

]

{ #category : 'Grail-Reading' }
PyConsoleBufferedReader >> read1 [
	"What one read of the console gives: a line, or what an earlier read held
	back."

	^ self ___nextChunk___

]

{ #category : 'Grail-Reading' }
PyConsoleBufferedReader >> read1: count [
	"At most count bytes of one read of the console.  A negative or None count
	is read1()."

	(count == None or: [count @env0:< 0]) ifTrue: [^ self read1].
	(count @env0:= 0) ifTrue: [^ ByteArray @env0:new].
	^ self ___take___: count from: self ___nextChunk___

]

{ #category : 'Grail-State' }
PyConsoleBufferedReader >> readable [
	^ true

]

{ #category : 'Grail-Reading' }
PyConsoleBufferedReader >> readline [
	"One line, with its newline, or empty bytes at end of input."

	^ self readline: None

]

{ #category : 'Grail-Reading' }
PyConsoleBufferedReader >> readline: count [
	"Bytes up to and including the next newline, but at most count of them; a
	negative or None count is no limit.  Whatever follows is held back."

	| unlimited out chunk |
	unlimited := count == None or: [count @env0:< 0].
	out := WriteStream @env0:on: ByteArray @env0:new.
	[(unlimited or: [out @env0:size @env0:< count])
		and: [(chunk := self ___nextChunk___) @env0:notEmpty]] @env0:whileTrue: [ | lf n |
			lf := chunk @env0:indexOf: 10.
			n := (lf @env0:= 0) ifTrue: [chunk @env0:size] ifFalse: [lf].
			unlimited ifFalse: [n := n @env0:min: count @env0:- out @env0:size].
			out @env0:nextPutAll: (self ___take___: n from: chunk).
			(lf @env0:> 0 and: [lf @env0:<= n]) ifTrue: [^ out @env0:contents]].
	^ out @env0:contents

]

{ #category : 'Grail-Reading' }
PyConsoleBufferedReader >> readlines [
	| lines line |
	lines := OrderedCollection @env0:new.
	[(line := self readline) @env0:isEmpty] @env0:whileFalse: [lines @env0:add: line].
	^ lines

]

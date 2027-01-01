Extension { #name : 'PyConsoleStream' }

{ #category : 'Grail-State' }
PyConsoleStream >> ___isError___ [
	"The console's ERROR stream -- sys.stderr / sys.__stderr__ -- which writes
	to the console's error channel (builtins ___consoleErrorWrite___:), fd 2
	under ./grail, rather than to the channel sys.stdout and print share."

	^ (self @env0:dynamicInstVarAt: #'_name') @env0:= '<stderr>'

]

{ #category : 'Grail-State' }
PyConsoleStream >> ___isInput___ [
	"The console's INPUT stream -- sys.stdin -- as opposed to its two output
	streams.  One class for all three, told apart by name, as stdout and stderr
	already were."

	^ (self @env0:dynamicInstVarAt: #'_name') @env0:= '<stdin>'

]

{ #category : 'Grail-Reading' }
PyConsoleStream >> ___requireReadable___ [
	"sys.stdout.read() is CPython's io.UnsupportedOperation, not a read."

	self ___isInput___ ifFalse: [^ UnsupportedOperation ___signal___: 'not readable'].
	^ self

]

{ #category : 'Grail-State' }
PyConsoleStream >> ___standardNumber___ [
	"The descriptor this stream has in CPython."

	self ___isInput___ ifTrue: [^ 0].
	^ self ___isError___ ifTrue: [2] ifFalse: [1]

]

{ #category : 'Grail-Context manager' }
PyConsoleStream >> __enter__ [
	^ self

]

{ #category : 'Grail-Context manager' }
PyConsoleStream >> __exit__: a _: b _: c [
	"close() is a no-op, so leaving a ``with sys.stdout'' block does not
	silence the console."

	^ None

]

{ #category : 'Grail-Reading' }
PyConsoleStream >> __iter__ [
	self ___requireReadable___.
	^ self

]

{ #category : 'Grail-Reading' }
PyConsoleStream >> __next__ [
	| line |
	line := self readline.
	line @env0:isEmpty ifTrue: [^ StopIteration ___signal___: None].
	^ line

]

{ #category : 'Grail-String Representation' }
PyConsoleStream >> __repr__ [
	"CPython''s shape for the real thing:
	<_io.TextIOWrapper name='<stdout>' mode='w' encoding='utf-8'>"

	^ '<_io.TextIOWrapper name=''' @env0:,
		(self @env0:dynamicInstVarAt: #'_name') @env0:asString @env0:,
		''' mode=''' @env0:, self mode @env0:, ''' encoding=''utf-8''>'

]

{ #category : 'Grail-String Representation' }
PyConsoleStream >> __str__ [
	^ self __repr__

]

{ #category : 'Grail-State' }
PyConsoleStream >> buffer [
	"The binary stream under this text stream, as a TextIOWrapper's ``buffer''
	is in CPython: a BufferedReader for sys.stdin, a BufferedWriter for
	sys.stdout and sys.stderr (#2764).  Binary output reaches the console this
	way -- argparse's FileType('wb') answers ``sys.stdout.buffer'' for '-', and
	``sys.stdout.buffer.write(data)'' is the usual idiom.  Without it the read
	raised AttributeError.

	One buffer per stream for the session, so ``sys.stdout.buffer is
	sys.stdout.buffer''.  Kept in SessionTemps, keyed by the stream, rather than
	on the stream: a buffer is over THIS session's console."

	| cache |
	cache := SessionTemps @env0:current @env0:at: #'GrailConsoleBuffers' otherwise: nil.
	cache == nil ifTrue: [
		cache := IdentityKeyValueDictionary @env0:new.
		SessionTemps @env0:current @env0:at: #'GrailConsoleBuffers' put: cache].
	^ cache @env0:at: self ifAbsent: [
		cache @env0:at: self put: (self ___isInput___
			ifTrue: [PyConsoleBufferedReader @env0:___over___: self]
			ifFalse: [PyConsoleBufferedWriter @env0:___over___: self])]

]

{ #category : 'Grail-State' }
PyConsoleStream >> close [
	"CPython lets you close sys.stdout; there is nothing here to close, and a
	closed console would silence every later print in the session.  A no-op,
	and ``closed'' stays false."

	^ None

]

{ #category : 'Grail-State' }
PyConsoleStream >> closed [
	^ false

]

{ #category : 'Grail-State' }
PyConsoleStream >> encoding [
	"UTF-8.  Not a guess: ___consoleWrite___: encodes as UTF-8 for a sink that
	declares it takes bytes, and hands characters straight to one that takes
	characters."

	^ 'utf-8'

]

{ #category : 'Grail-State' }
PyConsoleStream >> errors [
	"CPython's: backslashreplace for stderr, so a str holding a lone surrogate
	still reaches it (written as ``\udc80''), and strict for stdout and stdin,
	their handler under a UTF-8 locale (#2976).  write: does what this says."

	self ___isError___ ifTrue: [^ 'backslashreplace'].
	^ 'strict'

]

{ #category : 'Grail-State' }
PyConsoleStream >> fileno [
	"0, 1 or 2 in a script that ./grail runs, as in CPython.  Elsewhere
	io.UnsupportedOperation, CPython's answer for a stream with no file
	descriptor: the sink may be the Transcript or a ClientForwarder whose
	descriptor lives in the CLIENT process, and descriptor 1 is then the gem's
	own (os class >> ___isStandardDescriptor___:).  UnsupportedOperation is an
	OSError subclass, so ``except OSError'' -- what a caller wraps fileno() in
	-- catches it."

	| n |
	n := self ___standardNumber___.
	(os ___isStandardDescriptor___: n) ifTrue: [^ n].
	^ UnsupportedOperation ___signal___: 'fileno'

]

{ #category : 'Grail-Writing' }
PyConsoleStream >> flush [
	"Push what the program has printed to its standard output or error, where
	the sink is that (os class >> ___isStandardDescriptor___:): GsFile keeps it
	in the C library's buffer, so ``print(x); sys.stdout.flush();
	os.write(1, b)'' came out in the other order.

	Any other sink is left alone, and has to be.  ___consoleWrite___: never
	sends to it unasked -- a streaming ClientForwarder forwards every send to a
	client that is not ready to answer it -- and a flush would be exactly such a
	send.  Each write is passed to the sink as it is made."

	self ___isInput___ ifFalse: [
		(builtins @env0:___instance___) ___consoleFlush___: self ___standardNumber___].
	^ None

]

{ #category : 'Grail-State' }
PyConsoleStream >> isatty [
	"Whether the descriptor fileno() answers is a terminal, and False where
	there is none.  There the sink is all there is, and it must never be sent
	anything -- see the class comment."

	| n |
	n := self ___standardNumber___.
	^ (os ___isStandardDescriptor___: n) and: [(os instance) isatty: n]

]

{ #category : 'Grail-State' }
PyConsoleStream >> line_buffering [
	"True: every write reaches the sink immediately (see flush)."

	^ true

]

{ #category : 'Grail-State' }
PyConsoleStream >> mode [
	"``w'' for sys.stdout and sys.stderr, ``r'' for sys.stdin -- CPython's."

	^ self ___isInput___ ifTrue: ['r'] ifFalse: ['w']

]

{ #category : 'Grail-State' }
PyConsoleStream >> name [
	^ self @env0:dynamicInstVarAt: #'_name'

]

{ #category : 'Grail-State' }
PyConsoleStream >> newlines [
	^ None

]

{ #category : 'Grail-Reading' }
PyConsoleStream >> read [
	"Everything up to end of file."

	| out line input |
	self ___requireReadable___.
	input := PyConsoleInput @env0:current.
	input == nil ifFalse: [^ input @env0:upToEnd ___bytesDecode___: 'utf-8'].
	out := WriteStream @env0:on: String @env0:new.
	[(line := self readline) @env0:isEmpty] @env0:whileFalse: [out @env0:nextPutAll: line].
	^ out @env0:contents

]

{ #category : 'Grail-Reading' }
PyConsoleStream >> read: size [
	"At most ``size'' characters; a negative or None size reads to end of file."

	| out line input |
	(size == None or: [size @env0:< 0]) ifTrue: [^ self read].
	self ___requireReadable___.
	input := PyConsoleInput @env0:current.
	input == nil ifFalse: [^ (input @env0:nextCharacters: size) ___bytesDecode___: 'utf-8'].
	out := WriteStream @env0:on: String @env0:new.
	[out @env0:size @env0:< size and: [(line := self readline: size @env0:- out @env0:size) @env0:notEmpty]]
		@env0:whileTrue: [out @env0:nextPutAll: line].
	^ out @env0:contents

]

{ #category : 'Grail-State' }
PyConsoleStream >> readable [
	^ self ___isInput___

]

{ #category : 'Grail-Reading' }
PyConsoleStream >> readline [
	"One line, WITH its newline, or '' at end of file -- CPython's contract,
	which ``for line in sys.stdin'' and every read below are built on.  The line
	comes from the console: the session's stdin provider, else the gem's
	terminal (builtins >> ___consoleReadLine___, the source input() reads).

	Where descriptor 0 is the program's, it is that one's next line, and the last
	has a newline only if the input does (PyConsoleInput)."

	| pending line input |
	self ___requireReadable___.
	input := PyConsoleInput @env0:current.
	input == nil ifFalse: [^ input @env0:nextLine ___bytesDecode___: 'utf-8'].
	pending := self @env0:dynamicInstVarAt: #'_pending'.
	(pending @env0:notNil and: [pending @env0:notEmpty]) ifTrue: [
		self @env0:dynamicInstVarAt: #'_pending' put: nil.
		^ pending].
	line := (builtins @env0:___instance___) ___consoleReadLine___.
	line @env0:isNil ifTrue: [^ ''].
	line := line @env0:asString.
	(line @env0:notEmpty and: [(line @env0:last) @env0:== (Character @env0:lf)])
		ifFalse: [line := line @env0:, (String @env0:with: Character @env0:lf)].
	^ line

]

{ #category : 'Grail-Reading' }
PyConsoleStream >> readline: size [
	"At most ``size'' characters of the next line; the rest stays for the next
	read.  A negative or None size reads the whole line."

	| line rest |
	line := self readline.
	(size == None or: [size @env0:< 0 or: [line @env0:size @env0:<= size]]) ifTrue: [^ line].
	PyConsoleInput @env0:current == nil ifFalse: [
		rest := line @env0:copyFrom: size @env0:+ 1 to: line @env0:size.
		PyConsoleInput @env0:current @env0:unread: rest @env0:encodeAsUTF8 @env0:asByteArray.
		^ line @env0:copyFrom: 1 to: size].
	self @env0:dynamicInstVarAt: #'_pending'
		put: (line @env0:copyFrom: size @env0:+ 1 to: line @env0:size).
	^ line @env0:copyFrom: 1 to: size

]

{ #category : 'Grail-Reading' }
PyConsoleStream >> readlines [
	| lines line |
	lines := OrderedCollection @env0:new.
	[(line := self readline) @env0:isEmpty] @env0:whileFalse: [lines @env0:add: line].
	^ lines

]

{ #category : 'Grail-State' }
PyConsoleStream >> seekable [
	^ false

]

{ #category : 'Grail-State' }
PyConsoleStream >> writable [
	^ self ___isInput___ not

]

{ #category : 'Grail-Writing' }
PyConsoleStream >> write: data [
	"CPython''s TextIOWrapper.write(s): write the text, answer the number of
	CHARACTERS written.  The count is what callers add up -- CPython returns
	len(s), not a byte count -- so it is the string''s size, before any UTF-8
	encoding ___consoleWrite___: may do for a byte-taking sink.

	A non-str argument is a TypeError, as in CPython: ``sys.stdout.write(5)''
	raises rather than stringifying, and a bare send would have been an
	uncatchable MessageNotUnderstood.

	A str holding a lone surrogate (PyStrSurrogate) is a str too, and it is
	the stream's error handler (``errors'') that decides it (#2976): stderr's
	backslashreplace writes each surrogate as ``\udc80'', and stdout's strict
	refuses it with UTF-8's UnicodeEncodeError, before writing anything.  It
	was refused as ``write() argument must be str, not str''."

	| text |
	self ___isInput___ ifTrue: [^ UnsupportedOperation ___signal___: 'not writable'].
	text := data.
	(data @env0:isKindOf: PyStrSurrogate) ifTrue: [
		self ___isError___ ifFalse: [
			"Strict UTF-8 refuses every lone surrogate, so this raises."
			data encode: self encoding _: self errors].
		text := data @env0:___backslashReplaced___].
	(text @env0:isKindOf: CharacterCollection) ifFalse: [
		^ TypeError ___signal___: 'write() argument must be str, not '
			@env0:, (bytes ___pyTypeNameOf___: data)].
	self ___isError___
		ifTrue: [(builtins @env0:___instance___) ___consoleErrorWrite___: text]
		ifFalse: [(builtins @env0:___instance___) ___consoleWrite___: text].
	^ (data @env0:isKindOf: PyStrSurrogate)
		ifTrue: [data @env0:___codePoints___ @env0:size]
		ifFalse: [data @env0:size]

]

{ #category : 'Grail-Writing' }
PyConsoleStream >> writelines: lines [
	"Write each element in order, with no separator added.  Iterate LAZILY via
	the Python protocol (__iter__/__next__) rather than a Smalltalk #do:, for
	StringIO writelines''s reason: a non-iterable argument then raises a
	catchable TypeError instead of a #do: MessageNotUnderstood."

	| it |
	it := lines __iter__.
	[true] @env0:whileTrue: [ | line |
		line := [it __next__] @env0:on: StopIteration do: [:ex | ^ None].
		self write: line]

]

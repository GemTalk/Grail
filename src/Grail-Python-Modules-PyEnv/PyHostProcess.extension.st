Extension { #name : 'PyHostProcess' }

{ #category : 'Grail-Status' }
PyHostProcess class >> ___children___ [
	"The children nobody has reaped, of this session.  os.wait() and
	os.waitpid(-1) look here; and holding them here keeps a child alive whose
	Popen has been dropped, since GsHostProcess ends the child of a collected
	instance with SIGTERM and CPython lets it run."

	^ SessionTemps @env0:current
		@env0:at: #'Grail_host_children'
		ifAbsentPut: [IdentitySet @env0:new]

]

{ #category : 'Grail-Private' }
PyHostProcess class >> ___forkUntilExec___: proc [
	"Fork proc, a GsHostProcess, and return once its child has called exec, as
	CPython's Popen does.

	Until then the child is a copy of this gem, with the gem's own signal
	handlers.  A signal sent as soon as Popen returned met those: SIGBUS and
	SIGSEGV printed the gem's fault report instead of killing the child, and
	SIGSTOP was lost (#3638).

	The child holds the write end of a close-on-exec pipe, so the read end
	reports a hangup when it calls exec, or exits without managing to.  The
	wait is a few milliseconds inside poll(2), with a turn for the other Python
	threads every 10.  It gives up after 5 seconds: a child that slow is
	still a child, and Popen must not hang on it."

	| module ends pollfd deadline |
	module := os instance.
	ends := module pipe.
	[[proc @env0:fork] @env0:ensure: [module close: (ends @env0:at: 2)].
	pollfd := CByteArray @env0:gcMalloc: 8.
	deadline := System @env0:_timeMs @env0:+ 5000.
	[pollfd @env0:int32At: 0 put: (ends @env0:at: 1).
	pollfd @env0:int16At: 4 put: 1.
	pollfd @env0:int16At: 6 put: 0.
	(module ___libc: #poll with: { pollfd. 1. 10 } ifFail: [:errno | 0]) @env0:= 0
		@env0:and: [System @env0:_timeMs @env0:< deadline]]
			@env0:whileTrue: [Processor @env0:yield]]
				@env0:ensure: [module close: (ends @env0:at: 1)].
	^ proc

]

{ #category : 'Grail-Private' }
PyHostProcess class >> ___hostProcessText___: aString [
	"SUPERSEDED: ___spawn___ is given bytes, and nothing sends this.  It stays
	because a method cannot be removed from a -PyEnv package yet
	(rowan/needs-newer-rowan.txt).

	aString as GsHostProcess accepts it -- a one-byte String or a Utf8 -- and
	as CPython passes it to execve: its UTF-8 bytes.  So every string is
	encoded, not just a wide one: a one-byte String holding Latin-1 past 127
	(``é'') would pass the check but reach the child as Latin-1.  The kernel's
	test is _isOneByteString, which a Unicode16 is not although it IS a
	String."

	(aString @env0:isKindOfClass: Utf8) ifTrue: [^ aString].
	(aString @env0:isKindOf: CharacterCollection) ifTrue: [^ aString @env0:encodeAsUTF8].
	^ aString

]

{ #category : 'Grail-Spawning' }
PyHostProcess class >> ___spawn___: argvList _: cwdOrNone _: envPairsOrNone _: modesList [
	"Fork a child and answer the PyHostProcess watching it.

	argvList   list of bytes -- argv, argv[0] being the program
	cwdOrNone  bytes, the working directory, or None
	envPairsOrNone  list of b'K=V' replacing the whole environment, or None
	modesList  stdin, stdout, stderr: 0 inherit 1 PIPE 2 DEVNULL
	           3 = stderr to stdout (stderr only); then the umask or None, and
	           the program as the caller gave it, for the error's filename

	Each bytes becomes a String of the same bytes, which GsHostProcess hands to
	execve as they are.  subprocess has refused a NUL and a cwd that is not a
	directory.  Raises FileNotFoundError when the program cannot be resolved, and
	PermissionError when it is a path to something that cannot be run."

	| argv cwd envPairs prog resolved merged needShell cmdLine args proc inM outM errM umask child |
	argv := OrderedCollection @env0:new.
	argvList @env0:do: [:a | argv @env0:add: (PyHostProcess @env0:___bytesToString___: a)].
	argv @env0:isEmpty ifTrue: [ValueError ___signal___: 'argv must not be empty'].
	cwd := (cwdOrNone == None or: [cwdOrNone == nil]) ifTrue: [nil]
		ifFalse: [PyHostProcess @env0:___bytesToString___: cwdOrNone].
	envPairs := (envPairsOrNone == None or: [envPairsOrNone == nil])
		ifTrue: [nil]
		ifFalse: [ | oc | oc := OrderedCollection @env0:new.
			envPairsOrNone @env0:do: [:p | oc @env0:add: (PyHostProcess @env0:___bytesToString___: p)]. oc].
	"1-based env-0 indexing: a Python list IS an OrderedCollection, so this
	 works whether the caller is Python or Smalltalk."
	inM := modesList @env0:at: 1.
	outM := modesList @env0:at: 2.
	errM := modesList @env0:at: 3.
	umask := modesList @env0:at: 4.
	umask == None ifTrue: [umask := nil].

	prog := argv @env0:first.
	resolved := PyHostProcess @env0:___resolveExecutable___: prog env: envPairs cwd: cwd.
	"Through os, so the error carries errno, strerror and filename as CPython's
	does: code that catches this reads e.filename to say WHICH program was not
	found, and got None before."
	resolved == nil ifTrue: [
		(os instance)
			___signalErrno: (PyHostProcess @env0:___errnoForUnresolved___: prog cwd: cwd)
			filename: (modesList @env0:at: 5)].

	"A cd, an env replacement, a umask, a space in the path, or stderr=STDOUT over
	a pipe all need a shell."
	merged := errM @env0:= 3 @env0:and: [outM @env0:= 1].
	needShell := (cwd ~~ nil) @env0:or: [
		(envPairs ~~ nil) @env0:or: [(umask ~~ nil) @env0:or: [
			(resolved @env0:includesValue: $ ) @env0:or: [merged]]]].

	needShell
		ifTrue: [ | ws |
			"Shape:  [umask N;] [exec 2>&1;] [cd DIR &&] exec [/usr/bin/env -i K=V ...] ``$@''
			 ``exec'' has to come FIRST: written the other way round the shell
			 hands ``exec'' to env(1) as the program name, env cannot find a
			 binary called exec, and the child produces nothing at all."
			ws := WriteStream @env0:on: String @env0:new.
			umask == nil ifFalse: [
				ws @env0:nextPutAll: 'umask '.
				ws @env0:nextPutAll: ((umask @env0:bitAnd: 8r777) @env0:printStringRadix: 8 showRadix: false).
				ws @env0:nextPutAll: '; '].
			merged ifTrue: [ws @env0:nextPutAll: 'exec 2>&1; '].
			cwd == nil ifFalse: [
				ws @env0:nextPutAll: 'cd '.
				"./ keeps the shell from reading a relative name as an option, as
				``-'' for the last directory, or as one to look for in CDPATH."
				(cwd @env0:at: 1) @env0:== $/ ifFalse: [ws @env0:nextPutAll: './'].
				ws @env0:nextPutAll: (PyHostProcess @env0:___shellQuote___: cwd).
				ws @env0:nextPutAll: ' && '].
			ws @env0:nextPutAll: 'exec '.
			envPairs == nil ifFalse: [
				ws @env0:nextPutAll: '/usr/bin/env -i --'.
				envPairs @env0:do: [:p |
					ws @env0:nextPutAll: ' '.
					ws @env0:nextPutAll: (PyHostProcess @env0:___shellQuote___: p)].
				ws @env0:nextPutAll: ' '].
			ws @env0:nextPutAll: '"$@"'.
			cmdLine := '/bin/sh'.
			args := OrderedCollection @env0:new.
			args @env0:add: '-c'; @env0:add: ws @env0:contents; @env0:add: 'sh'.
			args @env0:add: resolved.
			2 @env0:to: argv @env0:size do: [:i | args @env0:add: (argv @env0:at: i)]]
		ifFalse: [
			cmdLine := resolved.
			args := OrderedCollection @env0:new.
			2 @env0:to: argv @env0:size do: [:i | args @env0:add: (argv @env0:at: i)]].

	proc := GsHostProcess @env0:new.
	proc @env0:commandLine: cmdLine.
	args @env0:isEmpty ifFalse: [proc @env0:args: (args @env0:asArray)].

	"Anything not asked to be a pipe must be pointed at a file, or the child
	inherits nothing and blocks on its first read/write."
	inM @env0:= 1 ifFalse: [proc @env0:stdinPath: '/dev/null'].
	outM @env0:= 1 ifFalse: [proc @env0:stdoutPath: '/dev/null'].
	errM @env0:= 3
		ifTrue: [
			"redirectStderrToStdout requires a stdout PATH; with a stdout pipe the
			 shell above has pointed stderr at it, which keeps the order the child
			 wrote in."
			merged
				ifTrue: [proc @env0:stderrPath: '/dev/null']
				ifFalse: [proc @env0:redirectStderrToStdout]]
		ifFalse: [errM @env0:= 1 ifFalse: [proc @env0:stderrPath: '/dev/null']].

	[self ___forkUntilExec___: proc]
		@env0:on: Error
		do: [:ex |
			OSError ___signal___:
				('cannot spawn ' @env0:, (prog @env0:printString) @env0:, ': '
					@env0:, (ex @env0:messageText @env0:asString))].

	child := (PyHostProcess @env0:new)
		@env0:___setHostProc___: proc in: inM out: outM err: errM.
	self ___children___ @env0:add: child.
	^ child

]

{ #category : 'Grail-Termination' }
PyHostProcess >> ___abandon___ [
	"The Popen is gone while the child runs.  Its streams stay open, as CPython's
	do, until the child is reaped (___keep___:)."

	^ None

]

{ #category : 'Grail-Termination' }
PyHostProcess >> ___closePipes___ [
	"Release the parent ends.  Finalization would do it eventually; a
	long-lived gem running many children should not wait for that."

	[hostProc @env0:_closeSockets] @env0:on: Error do: [:ex | ex @env0:return: nil].
	stdinClosed := true.
	^ None

]

{ #category : 'Grail-IO' }
PyHostProcess >> ___closeStdin___ [
	| sock |
	stdinClosed ifTrue: [^ None].
	inMode @env0:= 1 ifFalse: [^ None].
	sock := hostProc @env0:stdin.
	sock == nil ifFalse: [
		[sock @env0:close] @env0:on: Error do: [:ex | ex @env0:return: nil]].
	stdinClosed := true.
	^ None

]

{ #category : 'Grail-IO' }
PyHostProcess >> ___communicate___: inputBytesOrNone _: timeoutMs [
	"SUPERSEDED by ___exchange___, and so are ___readAvailable___:,
	___writeStdin___: and ___closeStdin___: they use the GsSockets that
	___takePipe___: closes.  They stay because a method cannot be removed from a
	-PyEnv package yet (rowan/needs-newer-rowan.txt).

	Write input, drain stdout+stderr, wait for exit.  Answers a 3-element
	list {stdoutBytes. stderrBytes. timedOut}.

	This is the only safe way to run a child with pipes, and the loop shape is
	GsHostProcess>>_executeWithInput:'s for the reason given in the file
	header: reads have to keep happening WHILE waiting, or a child that
	outruns the pipe buffer blocks and neither side ever moves.

	stdout and stderr are read as byte strings and answered as Python bytes;
	decoding is the Python side's business (text=/encoding=)."

	| outStr errStr outSock errSock toWrite writeOfs inSock rc deadline waitForever timedOut |
	outStr := String @env0:new.
	errStr := String @env0:new.
	outSock := outMode @env0:= 1 ifTrue: [hostProc @env0:stdout] ifFalse: [nil].
	errSock := errMode @env0:= 1 ifTrue: [hostProc @env0:stderr] ifFalse: [nil].
	inSock := (inMode @env0:= 1 and: [stdinClosed @env0:not])
		ifTrue: [hostProc @env0:stdin] ifFalse: [nil].

	toWrite := nil.
	writeOfs := 1.
	(inputBytesOrNone == None or: [inputBytesOrNone == nil]) ifFalse: [
		toWrite := PyHostProcess @env0:___bytesToString___: inputBytesOrNone].
	toWrite == nil ifTrue: [
		"Nothing to send: close stdin so a child reading it sees EOF."
		inSock == nil ifFalse: [
			[inSock @env0:close] @env0:on: Error do: [:ex | ex @env0:return: nil].
			stdinClosed := true.
			inSock := nil]].

	waitForever := (timeoutMs == None) @env0:or: [timeoutMs == nil].
	deadline := waitForever
		ifTrue: [0]
		ifFalse: [(System @env0:timeNs) @env0:+ (timeoutMs @env0:* 1000000)].
	timedOut := false.

	[true] @env0:whileTrue: [
		"1. push whatever stdin will take without blocking"
		(toWrite ~~ nil and: [inSock ~~ nil]) ifTrue: [
			(inSock @env0:writeWillNotBlock) ifTrue: [ | nWrote remaining |
				remaining := toWrite @env0:size @env0:- writeOfs @env0:+ 1.
				remaining @env0:> 0
					ifTrue: [
						nWrote := [inSock @env0:write: remaining from: toWrite startingAt: writeOfs]
							@env0:on: Error do: [:ex | ex @env0:return: nil].
						nWrote == nil
							ifTrue: [ "child closed stdin early (EPIPE) -- not fatal"
								writeOfs := toWrite @env0:size @env0:+ 1]
							ifFalse: [writeOfs := writeOfs @env0:+ nWrote]]
					ifFalse: [remaining := 0].
				(writeOfs @env0:> toWrite @env0:size) ifTrue: [
					[inSock @env0:close] @env0:on: Error do: [:ex | ex @env0:return: nil].
					stdinClosed := true.
					inSock := nil]]].

		"2. drain both pipes so the child never blocks on a full buffer"
		self @env0:___drainInto___: outStr from: outSock.
		self @env0:___drainInto___: errStr from: errSock.

		"3. done?"
		rc := self @env0:___rawPoll___.
		rc == nil ifFalse: [
			"Reaped.  Anything still in the pipes is readable now -- the kernel
			 doc is explicit that data outlives the child -- so drain to EOF."
			self @env0:___drainInto___: outStr from: outSock.
			self @env0:___drainInto___: errStr from: errSock.
			^ self ___resultOut___: outStr err: errStr timedOut: false].

		waitForever ifFalse: [
			(System @env0:timeNs) @env0:>= deadline ifTrue: [
				timedOut := true.
				^ self ___resultOut___: outStr err: errStr timedOut: true]].
		(Delay @env0:forMilliseconds: 5) @env0:wait].
	^ None

]

{ #category : 'Grail-IO' }
PyHostProcess >> ___exchange___: inFd _: input _: offset _: outFd _: errFd _: timeoutMs [
	"Write input (bytes, those before offset already written) to inFd while
	reading outFd and errFd, each a descriptor or None; reading has to go on
	WHILE writing, or a child that outruns the pipe stops and neither side moves.

	Answers a list {stdout. stderr. offset. state}.  State 0: both outputs have
	ended.  1: timeoutMs passed.  2: the input is all written, or the child no
	longer reads it -- the caller closes its end, so that the child sees the end
	of its input, and asks again for the rest."

	| theOs fds outs buffer chunk size done deadline pause answer |
	theOs := os instance.
	fds := { inFd. outFd. errFd } @env0:collect: [:each | each == None ifTrue: [nil] ifFalse: [each]].
	outs := { nil. OrderedCollection @env0:new. OrderedCollection @env0:new }.
	size := (fds @env0:at: 1) == nil ifTrue: [0] ifFalse: [input @env0:size].
	done := offset.
	"What a pipe that is ready to write takes without waiting: PIPE_BUF."
	chunk := os ___isDarwin ifTrue: [512] ifFalse: [4096].
	buffer := CByteArray @env0:gcMalloc: 65536.
	deadline := timeoutMs == None
		ifTrue: [nil]
		ifFalse: [(System @env0:timeNs) @env0:+ (timeoutMs @env0:* 1000000)].
	answer := [:state | | res |
		res := list ___new___.
		res append: (self ___joined___: (outs @env0:at: 2)).
		res append: (self ___joined___: (outs @env0:at: 3)).
		res append: done.
		res append: state.
		res].
	pause := 1.
	[true] @env0:whileTrue: [ | idle |
		idle := true.
		((fds @env0:at: 1) ~~ nil @env0:and: [theOs ___isReady___: (fds @env0:at: 1) for: 4]) ifTrue: [ | part |
			idle := false.
			part := input @env0:copyFrom: done @env0:+ 1 to: ((done @env0:+ chunk) @env0:min: size).
			done := done @env0:+ (theOs
				___libc: #write
				with: { fds @env0:at: 1. CByteArray @env0:withAll: part nullTerminate: false. part @env0:size }
				ifFail: [:errno |
					"EINTR: nothing written.  EPIPE: nobody reads the rest."
					errno @env0:= 4 ifTrue: [0] ifFalse: [
						errno @env0:= 32
							ifTrue: [size @env0:- done]
							ifFalse: [theOs ___signalErrno: errno]]]).
			done @env0:>= size ifTrue: [^ answer @env0:value: 2]].
		2 @env0:to: 3 do: [:i | | fd got |
			fd := fds @env0:at: i.
			(fd ~~ nil @env0:and: [theOs ___isReady___: fd for: 1]) ifTrue: [
				idle := false.
				got := theOs ___libc: #read with: { fd. buffer. 65536 } ifFail: [:errno |
					errno @env0:= 4 ifTrue: [nil] ifFalse: [theOs ___signalErrno: errno]].
				got == nil ifFalse: [
					got @env0:= 0
						ifTrue: [fds @env0:at: i put: nil]
						ifFalse: [(outs @env0:at: i) @env0:add: (buffer @env0:byteArrayFrom: 0 numBytes: got)]]]].
		((fds @env0:at: 1) == nil @env0:and: [(fds @env0:at: 2) == nil @env0:and: [(fds @env0:at: 3) == nil]])
			ifTrue: [^ answer @env0:value: 0].
		(deadline ~~ nil @env0:and: [(System @env0:timeNs) @env0:>= deadline])
			ifTrue: [^ answer @env0:value: 1].
		idle
			ifTrue: [
				(Delay @env0:forMilliseconds: pause) @env0:wait.
				pause := (pause @env0:* 2) @env0:min: 8]
			ifFalse: [
				pause := 1.
				Processor @env0:yield]]

]

{ #category : 'Grail-Private' }
PyHostProcess >> ___joined___: chunks [
	"The ByteArrays of chunks as one."

	| total joined at |
	chunks @env0:size @env0:= 1 ifTrue: [^ chunks @env0:first].
	total := chunks @env0:inject: 0 into: [:sum :each | sum @env0:+ each @env0:size].
	joined := ByteArray @env0:new: total.
	at := 1.
	chunks @env0:do: [:each |
		joined @env0:replaceFrom: at to: at @env0:+ each @env0:size @env0:- 1 with: each startingAt: 1.
		at := at @env0:+ each @env0:size].
	^ joined

]

{ #category : 'Grail-Termination' }
PyHostProcess >> ___keep___: streams [
	"Hold the Popen's streams for as long as the child is unreaped, as
	___children___ holds this: a Popen that is dropped leaves them open, so the
	child can still write."

	pyArgs := streams.
	^ None

]

{ #category : 'Grail-Termination' }
PyHostProcess >> ___kill___ [
	"SIGKILL, matching CPython's Popen.kill() on POSIX."

	^ self ___signal___: 9

]

{ #category : 'Grail-Status' }
PyHostProcess >> ___pid___ [
	^ hostProc @env0:processId

]

{ #category : 'Grail-Status' }
PyHostProcess >> ___poll___ [
	"Return code if the child has been reaped, else None."

	| rc |
	rc := self @env0:___rawPoll___.
	rc == nil ifTrue: [^ None].
	^ rc

]

{ #category : 'Grail-IO' }
PyHostProcess >> ___readAvailable___: whichStream [
	"Non-blocking read of whatever has arrived on stdout (1) or stderr (2).
	Answers bytes, possibly empty.  Used by the file-like pipe wrappers."

	| sock s |
	sock := whichStream @env0:= 1
		ifTrue: [outMode @env0:= 1 ifTrue: [hostProc @env0:stdout] ifFalse: [nil]]
		ifFalse: [errMode @env0:= 1 ifTrue: [hostProc @env0:stderr] ifFalse: [nil]].
	sock == nil ifTrue: [^ '' @env0:asByteArray].
	s := String @env0:new.
	self @env0:___drainInto___: s from: sock.
	^ s @env0:asByteArray

]

{ #category : 'Grail-Private' }
PyHostProcess >> ___resultOut___: outStr err: errStr timedOut: aBool [
	| res |
	res := list ___new___.
	res append: (outMode @env0:= 1 ifTrue: [outStr @env0:asByteArray] ifFalse: [None]).
	res append: (errMode @env0:= 1 ifTrue: [errStr @env0:asByteArray] ifFalse: [None]).
	res append: aBool.
	^ res

]

{ #category : 'Grail-Termination' }
PyHostProcess >> ___signal___: signum [
	"Send signum with kill(2), as CPython's Popen.send_signal does, unless the
	child has been reaped: its number may be another process's by now.  A
	child that is gone is not an error."

	| pid |
	self @env0:___rawPoll___ == nil ifFalse: [^ None].
	pid := hostProc @env0:processId.
	"Never 0 or less: kill(2) takes those for a group, or for every process."
	(pid == nil or: [pid @env0:< 1]) ifTrue: [^ None].
	(os instance) ___libc: #kill with: { pid. (os instance) ___asCInt: signum }
		ifFail: [:errno | errno @env0:= 3 ifFalse: [(os instance) ___signalErrno: errno]].
	^ None

]

{ #category : 'Grail-IO' }
PyHostProcess >> ___takePipe___: whichStream [
	"The descriptor of the parent's end of the child's stdin (0), stdout (1) or
	stderr (2), for a Python file object to own; None when it is not a pipe."

	| mode sock fd |
	mode := whichStream @env0:= 0 ifTrue: [inMode] ifFalse: [
		whichStream @env0:= 1 ifTrue: [outMode] ifFalse: [errMode]].
	mode @env0:= 1 ifFalse: [^ None].
	sock := whichStream @env0:= 0 ifTrue: [hostProc @env0:stdin] ifFalse: [
		whichStream @env0:= 1 ifTrue: [hostProc @env0:stdout] ifFalse: [hostProc @env0:stderr]].
	fd := (os instance) ___adoptPipe___: sock @env0:id.
	sock @env0:close.
	whichStream @env0:= 0 ifTrue: [stdinClosed := true].
	^ fd

]

{ #category : 'Grail-Termination' }
PyHostProcess >> ___terminate___ [
	"SIGTERM.  Not GsHostProcess>>killChild, which waits up to a second for the
	child to go."

	^ self ___signal___: 15

]

{ #category : 'Grail-Status' }
PyHostProcess >> ___waitMs___: timeoutMs [
	"Poll until the child is reaped or the timeout expires; None on timeout.

	Only safe when no pipe can fill: a child writing to an undrained pipe
	blocks forever and this would spin until the timeout.  The Python side
	enforces that rule, and communicate() is the drain-while-waiting path."

	| rc deadline waitForever |
	waitForever := (timeoutMs == None) @env0:or: [timeoutMs == nil].
	deadline := waitForever
		ifTrue: [0]
		ifFalse: [(System @env0:timeNs) @env0:+ (timeoutMs @env0:* 1000000)].
	[true] @env0:whileTrue: [
		rc := self @env0:___rawPoll___.
		rc == nil ifFalse: [^ rc].
		waitForever ifFalse: [
			(System @env0:timeNs) @env0:>= deadline ifTrue: [^ None]].
		(Delay @env0:forMilliseconds: 5) @env0:wait]

]

{ #category : 'Grail-Status' }
PyHostProcess >> ___waitStatus___: options [
	"What os.waitpid(pid, options) reports of this child now, or nil: its wait
	status when it has ended, and it is then reaped, or that it has stopped or
	gone on, when options ask."

	| status |
	status := (os instance) ___exitStatusOf___: hostProc @env0:processId.
	status == nil ifFalse: [
		self @env0:___rawPoll___ == nil ifTrue: [^ nil].
		^ status].
	^ (os instance) ___stoppedStatusOf___: hostProc @env0:processId options: options

]

{ #category : 'Grail-IO' }
PyHostProcess >> ___writeStdin___: someBytes [
	"Blocking write to the child's stdin; answers the number of bytes written."

	| sock data ofs remaining |
	inMode @env0:= 1 ifFalse: [
		ValueError ___signal___: 'stdin was not opened as a pipe'].
	stdinClosed ifTrue: [
		ValueError ___signal___: 'write to a closed stdin'].
	sock := hostProc @env0:stdin.
	sock == nil ifTrue: [^ 0].
	data := PyHostProcess @env0:___bytesToString___: someBytes.
	ofs := 1.
	[ofs @env0:<= data @env0:size] @env0:whileTrue: [
		(sock @env0:writeWillNotBlock)
			ifTrue: [ | n |
				remaining := data @env0:size @env0:- ofs @env0:+ 1.
				n := [sock @env0:write: remaining from: data startingAt: ofs]
					@env0:on: Error do: [:ex | ex @env0:return: nil].
				"errno and strerror, not just the text of them -- CPython's
				BrokenPipeError carries both, and a pipe error names no file."
				n == nil ifTrue: [
					BrokenPipeError ___signalNew___:
						{ 32. (os instance) strerror: 32 } kw: nil].
				ofs := ofs @env0:+ n]
			ifFalse: [(Delay @env0:forMilliseconds: 2) @env0:wait]].
	^ data @env0:size

]

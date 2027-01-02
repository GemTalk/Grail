"Python ``_socket.socket' -- the primitive socket type, wrapping one
GemStone ``GsSocket' in the ``gsSocket' instVar.

CPython's socket.py subclasses this (``class socket(_socket.socket)') and
calls ``_socket.socket.__init__(self, family, type, proto, fileno)'
explicitly, so the constructor here is a real ``__init__' rather than a
class-side factory: the instance may already have been allocated by a
Python subclass before we ever see it.

``timeoutSecs' follows CPython's three-state convention exactly:
  nil      blocking (no timeout)
  0        non-blocking
  n > 0    blocking with an n-second timeout
which is what gettimeout()/getblocking() report and what settimeout()/
setblocking() write.  GsSocket has no single ""timeout"" notion, so the value
is applied per call site (connectTo:on:timeoutMs:, acceptTimeoutMs:,
read:into:startingAt:maxWait:)."
Class {
	#name : 'PyRawSocket',
	#superclass : 'Object',
	#instVars : [
		'gsSocket',
		'sockFamily',
		'sockType',
		'sockProto',
		'timeoutSecs',
		'sockClosed',
		'connectIssued',
		'hadPeer'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Select' }
PyRawSocket class >> ___await___: askBlock reading: readFds writing: writeFds ms: msOrNil on: sem wakes: othersSignal [
	"Ask, and wait until askBlock has an answer or msOrNil milliseconds have
	passed (nil: no limit).  askBlock asks the operating system without
	waiting and answers nil while nothing is ready; so does this method when
	the time is up.

	The scheduler signals sem when a socket of this session becomes ready.  A
	descriptor it cannot watch (a pipe, a file, a descriptor from elsewhere) is
	asked about again every 1 to 8 milliseconds, as ___awaitPipe___:for: does.

	othersSignal: another thread may signal sem to end the wait early.

	ARM FIRST, THEN ASK, and only then wait.  A socket that became ready before
	the arming never fires its event -- the registry signals on a TRANSITION --
	and the wait would run to the full timeout with the data already there.
	That lost wakeup broke the Flask HTTPS test.

	An answer found WITHOUT waiting yields the processor before returning.
	CPython releases the GIL around select(2), so another thread runs even when
	the call answers at once; Grail's threads do not preempt, so a thread
	polling a socket that is always ready never let the thread that would make
	progress run again (#2676, test_poplib)."

	| answer deadline pause |
	answer := askBlock value.
	(answer notNil or: [msOrNil notNil and: [msOrNil <= 0]]) ifTrue: [
		Processor yield.
		^ answer].
	msOrNil isNil ifFalse: [deadline := System _timeMs + msOrNil].
	pause := 1.
	[ | armedR armedW all left signalled |
		armedR := self ___registerAll___: (self ___watchable___: readFds) forWrite: false on: sem.
		armedW := self ___registerAll___: (self ___watchable___: writeFds) forWrite: true on: sem.
		all := armedR size + armedW size = (readFds size + writeFds size).
		signalled := false.
		[answer := askBlock value.
		answer isNil ifTrue: [
			left := deadline isNil ifTrue: [3600000] ifFalse: [(deadline - System _timeMs) min: 3600000].
			left > 0 ifTrue: [
				all ifFalse: [
					left := left min: pause.
					pause := pause * 2 min: 8].
				signalled := PyProcessSignals ___waitOn___: sem ms: left.
				answer := askBlock value]]
		] ensure: [
			self ___cancelAll___: armedR forWrite: false on: sem.
			self ___cancelAll___: armedW forWrite: true on: sem].
		answer isNil
			and: [(othersSignal and: [signalled]) not
			and: [deadline isNil or: [System _timeMs < deadline]]]
	] whileTrue.
	^ answer

]

{ #category : 'Grail-Private' }
PyRawSocket class >> ___cancelAll___: armed forWrite: forWrite on: sem [
	"Unregister.  A FIRED event cancels itself, but the ones that did not fire
	stay armed and would later signal a semaphore nobody is waiting on."

	armed do: [:sock |
		[forWrite
			ifTrue: [Processor cancelWhenWritable: sock signal: sem]
			ifFalse: [Processor cancelWhenReadable: sock signal: sem]]
			on: Error do: [:ex | ex return: nil]]

]

{ #category : 'Grail-Private' }
PyRawSocket class >> ___defaultTimeout___ [
	"socket.getdefaulttimeout() -- session-local, nil means blocking."

	^ SessionTemps current at: #GrailSocketDefaultTimeout ifAbsent: [nil]

]

{ #category : 'Grail-Private' }
PyRawSocket class >> ___defaultTimeout___: secondsOrNil [
	SessionTemps current at: #GrailSocketDefaultTimeout put: secondsOrNil.
	^ secondsOrNil

]

{ #category : 'Grail-Private' }
PyRawSocket class >> ___fdRegistry___ [
	"Session-local fd -> GsSocket map.  See design note 2 in the file header:
	it lets __init__(fileno=fd) reclaim a GsSocket this session created,
	rather than asking fromFileHandle: to re-adopt an fd it does not own."

	^ SessionTemps current
		at: #GrailRawSocketFds
		ifAbsentPut: [IdentityKeyValueDictionary new]

]

{ #category : 'Grail-Select' }
PyRawSocket class >> ___fdSet___: fds [
	"fds as select(2)'s fd_set, 1,024 bits with the lowest first in each byte."

	| set |
	set := CByteArray gcMalloc: 128.
	set memset: 0 from: 0 to: 127.
	fds do: [:fd | | i |
		i := fd // 8.
		set uint8At: i put: ((set uint8At: i) bitOr: (1 bitShift: fd \\ 8))].
	^ set

]

{ #category : 'Grail-Private' }
PyRawSocket class >> ___forgetFd___: fd [
	| gs |
	fd isNil ifTrue: [^ self].
	gs := self ___fdRegistry___ removeKey: fd ifAbsent: [nil].
	gs isNil ifFalse: [self ___peeredGsSockets___ remove: gs ifAbsent: [nil]].
	^ self

]

{ #category : 'Grail-Private' }
PyRawSocket class >> ___gsOptionFor: level opt: optname [
	"Map a CPython (level, optname) pair onto the GsSocket option NAME and
	its value kind.  Answers { nameString . #bool|#int } or nil when the
	option has no GsSocket counterpart.  See design note 1: the integers
	are Grail's own, so this table is the whole story."

	| sol tcp |
	sol := 1.        "SOL_SOCKET"
	tcp := 6.        "IPPROTO_TCP"
	level = sol ifTrue: [
		optname = 1  ifTrue: [^ { 'DEBUG' . #bool }].
		optname = 2  ifTrue: [^ { 'REUSEADDR' . #bool }].
		optname = 3  ifTrue: [^ { 'TYPE' . #int }].
		optname = 4  ifTrue: [^ { 'ERROR' . #int }].
		optname = 5  ifTrue: [^ { 'DONTROUTE' . #bool }].
		optname = 6  ifTrue: [^ { 'BROADCAST' . #bool }].
		optname = 7  ifTrue: [^ { 'SNDBUF' . #int }].
		optname = 8  ifTrue: [^ { 'RCVBUF' . #int }].
		optname = 9  ifTrue: [^ { 'KEEPALIVE' . #bool }].
		optname = 10 ifTrue: [^ { 'OOBINLINE' . #bool }].
		optname = 15 ifTrue: [^ { 'REUSEPORT' . #bool }].
		^ nil].
	level = tcp ifTrue: [
		optname = 1 ifTrue: [^ { 'NODELAY' . #bool }].
		^ nil].
	^ nil

]

{ #category : 'Grail-Private' }
PyRawSocket class >> ___gsSocketForFd___: fd [
	"The live GsSocket for fd if this session made it, else nil."

	^ self ___fdRegistry___ at: fd ifAbsent: [nil]

]

{ #category : 'Grail-Select' }
PyRawSocket class >> ___indicesOf___: fds in: set [
	"The 0-based indices, a Python list, of the fds whose bit is set."

	| out |
	out := list @env1:___new___.
	set isNil ifTrue: [^ out].
	1 to: fds size do: [:i | | fd |
		fd := fds at: i.
		((set uint8At: fd // 8) bitAt: fd \\ 8 + 1) = 1 ifTrue: [out add: i - 1]].
	^ out

]

{ #category : 'Grail-Private' }
PyRawSocket class >> ___peeredGsSockets___ [
	"The GsSockets that have had a peer (connect, accept, a getpeername that
	found one, a detach of a socket that knew it).  hadPeer is the
	only record of that once Linux has seen the peer's RESET -- getpeername
	then fails with ENOTCONN, as for a socket that never connected -- and
	ssl.py wraps a socket by detaching it and adopting its fd into a new
	object.  Without this the adopter judged afresh, after the reset, and
	read ENOTCONN where the bytes sent before it were waiting (test_ssl
	TestPreHandshakeClose, Linux only)."

	^ SessionTemps current
		at: #GrailRawSocketPeered
		ifAbsentPut: [IdentitySet new]

]

{ #category : 'Grail-Select' }
PyRawSocket class >> ___poll___: fds events: masks ms: msOrNil waker: lockOrNil [
	"poll(2) on fds, each with its own mask of events: an Array of what
	happened on each.  See select.py.

	lockOrNil is for the asyncio loop: a _thread lock its owner HOLDS, whose
	release by another thread ends the wait.  The wait is then on the lock's own
	semaphore, so a release that lands BEFORE it leaves a signal behind and the
	wait returns at once.  Sockets signal that semaphore too; taking what is
	left afterwards puts the lock back to held.  That can also take a release
	that came in meanwhile, which is safe: the releaser queued its work first,
	and the loop reads its queue after this returns.

	The loop also leaves out a descriptor that has been closed, as epoll and
	kqueue do, where poll(2) reports it (POLLNVAL) at once and every time."

	| count pollfds pick sem |
	count := fds size.
	pollfds := CByteArray gcMalloc: (count * 8 max: 8).
	1 to: count do: [:i |
		pollfds int32At: i - 1 * 8 put: (fds at: i).
		pollfds uint16At: i - 1 * 8 + 4 put: (masks at: i).
		pollfds uint16At: i - 1 * 8 + 6 put: 0].
	pick := [:mask | | some |
		some := OrderedCollection new.
		1 to: count do: [:i |
			((masks at: i) bitAnd: mask) = 0 ifFalse: [some add: (fds at: i)]].
		some asArray].
	sem := lockOrNil isNil ifTrue: [Semaphore new] ifFalse: [lockOrNil _sem].
	self
		___await___: [ | ready |
			ready := count = 0
				ifTrue: [0]
				ifFalse: [self ___readinessCall___: #poll with: { pollfds. count. 0 }].
			lockOrNil isNil ifFalse: [
				0 to: count - 1 do: [:i |
					(pollfds uint16At: i * 8 + 6) = 32 ifTrue: [
						"poll(2) skips a negative descriptor."
						pollfds int32At: i * 8 put: -1.
						pollfds uint16At: i * 8 + 6 put: 0.
						ready := ready - 1]]].
			ready > 0 ifTrue: [pollfds] ifFalse: [nil]]
		reading: (pick value: 1 + 2 + 64 + 128)
		writing: (pick value: 4 + 256 + 512)
		ms: msOrNil
		on: sem
		wakes: lockOrNil notNil.
	lockOrNil isNil ifFalse: [[sem tryLock] whileTrue].
	^ (1 to: count) asArray collect: [:i | pollfds uint16At: i - 1 * 8 + 6]

]

{ #category : 'Grail-Python Attribute Hook' }
PyRawSocket class >> ___pythonValueAttrs___ [
	"``family''/``type''/``proto''/``timeout'' are DATA attributes in CPython
	(``s.family'', not ``s.family()''), so they must answer their value
	rather than a BoundMethod wrapping the accessor.  socket.py reads all
	four directly -- ``self._sock.family'' and friends -- so without this
	hook the vendored facade gets a callable where it expects an int."

	^ IdentitySet new
		add: #'family';
		add: #'type';
		add: #'proto';
		add: #'timeout';
		yourself

]

{ #category : 'Grail-Select' }
PyRawSocket class >> ___readinessCall___: aName with: anArray [
	"libc's select or poll.  -1 is an errno, raised as OSError; a signal that
	arrived during the call (EINTR) reads as nothing being ready yet, so the
	caller asks again."

	| callouts errno result |
	callouts := SessionTemps current
		at: #GrailReadinessCallouts
		ifAbsentPut: [ | lib |
			lib := CLibrary named: os @env1:___libcName.
			SymbolDictionary new
				at: #select put: (CCallout library: lib name: 'select' result: #'int32'
					args: #(#'int32' #'ptr' #'ptr' #'ptr' #'ptr'));
				at: #poll put: (CCallout library: lib name: 'poll' result: #'int32'
					args: #(#'ptr' #'uint64' #'int32'));
				yourself].
	errno := Array new: 1.
	result := (callouts at: aName) callWith: anArray errno: errno.
	result = -1 ifFalse: [^ result].
	(errno at: 1) = 4 ifTrue: [^ 0].
	^ os @env1:instance @env1:___signalErrno: (errno at: 1)

]

{ #category : 'Grail-Private' }
PyRawSocket class >> ___readyNow___: gsSocks forWrite: forWrite into: out [
	"Append the 1-based indices of the sockets that would not block."

	1 to: gsSocks size do: [:i | | sock ready |
		sock := gsSocks at: i.
		ready := sock == nil
			ifTrue: [false]
			ifFalse: [[forWrite
					ifTrue: [sock writeWillNotBlock]
					ifFalse: [sock readWillNotBlock]]
				on: Error do: [:ex | ex return: false]].
		ready == true ifTrue: [out add: i]].
	^ out

]

{ #category : 'Grail-Private' }
PyRawSocket class >> ___registerAll___: gsSocks forWrite: forWrite on: sem [
	"Arm a readiness event per socket; answer those actually armed so the same
	set can be cancelled afterwards."

	| armed |
	armed := OrderedCollection new.
	gsSocks do: [:sock |
		sock == nil ifFalse: [
			[forWrite
				ifTrue: [Processor whenWritable: sock signal: sem]
				ifFalse: [Processor whenReadable: sock signal: sem].
			armed add: sock]
				on: Error do: [:ex | ex return: nil]]].
	^ armed

]

{ #category : 'Grail-Private' }
PyRawSocket class >> ___registerFd___: aGsSocket [
	"Remember aGsSocket under its own fd and answer that fd."

	| fd |
	aGsSocket isNil ifTrue: [^ nil].
	fd := aGsSocket id.
	fd isNil ifTrue: [^ nil].
	self ___fdRegistry___ at: fd put: aGsSocket.
	^ fd

]

{ #category : 'Grail-Select' }
PyRawSocket class >> ___selectFds___: readFds writing: writeFds except: exceptFds ms: msOrNil [
	"select(2) on three collections of descriptors, each below 1,024: a tuple of
	three lists of 0-based indices, the ready ones in each.  See select.py."

	| count timeout r w x |
	count := 0.
	{ readFds. writeFds. exceptFds } do: [:fds |
		fds do: [:fd | count := count max: fd + 1]].
	timeout := CByteArray gcMalloc: 16.
	timeout memset: 0 from: 0 to: 15.
	self
		___await___: [
			count = 0 ifTrue: [nil] ifFalse: [
				r := self ___fdSet___: readFds.
				w := self ___fdSet___: writeFds.
				x := self ___fdSet___: exceptFds.
				(self ___readinessCall___: #select with: { count. r. w. x. timeout }) > 0
					ifTrue: [true]
					ifFalse: [r := w := x := nil]]]
		reading: readFds , exceptFds
		writing: writeFds
		ms: msOrNil
		on: Semaphore new
		wakes: false.
	^ tuple withAll: {
		self ___indicesOf___: readFds in: r.
		self ___indicesOf___: writeFds in: w.
		self ___indicesOf___: exceptFds in: x }

]

{ #category : 'Grail-Select' }
PyRawSocket class >> ___watchable___: fds [
	"The GsSockets of those fds that this session has open as sockets."

	| out |
	out := OrderedCollection new.
	fds do: [:fd | | sock |
		sock := self ___gsSocketForFd___: fd.
		(sock notNil and: [sock isActive]) ifTrue: [out add: sock]].
	^ out

]

{ #category : 'Grail-Private' }
PyRawSocket class >> wrapping: aGsSocket family: fam type: typ proto: prot [
	"Adopt an existing GsSocket (the one accept returns)."

	| inst |
	inst := self new.
	inst ___setSock: aGsSocket family: fam type: typ proto: prot.
	^ inst

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___ensureOpen [
	"Answer the GsSocket, or raise CPython's error for a closed socket."

	"``___signal___:'' is an env-1 selector, so an env-0 helper must send it
	with the @env1: prefix -- a bare send is a MessageNotUnderstood, and an
	uncatchable Smalltalk one at that, exactly where Python code is waiting
	to catch OSError."
	"A GsSocket that is not active was closed by someone else: another
	socket object sharing its descriptor, or _socket.close(fd).  Every
	operation on it was a SocketError, 'operation attempted on closed
	socket', that no Python handler caught (test_setblocking_invalidfd)."
	(sockClosed == true or: [gsSocket isNil or: [gsSocket isActive not]]) ifTrue: [
		"OSError(EBADF, ...), 9 on Darwin and Linux alike: a message that only
		READ ``[Errno 9]'' left e.errno None."
		^ OSError @env1:___signalNew___: { 9 . 'Bad file descriptor' } kw: nil].
	^ gsSocket

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___errnoIn: aMessage [
	"The errno in the text of a GsSocket error (``sendto failed, errno 65,
	No route to host''), or nil when there is none."

	| i j |
	aMessage isNil ifTrue: [^ nil].
	i := aMessage findString: 'errno ' startingAt: 1.
	i = 0 ifTrue: [^ nil].
	i := j := i + 6.
	[j <= aMessage size and: [(aMessage at: j) isDigit]] whileTrue: [j := j + 1].
	j = i ifTrue: [^ nil].
	^ (aMessage copyFrom: i to: j - 1) asNumber

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___fail: what [
	"Raise an OSError carrying whatever GsSocket last recorded.  GsSocket
	reports failure by answering nil and stashing the detail, so without
	this the Python side would see a bare ''operation failed''."

	| detail code cls |
	"A peer that RESET or went away is CPython's errno-carrying subclass --
	``except ConnectionResetError'' is how callers tell a dropped peer from a
	bug -- not a bare OSError with GemStone's ``recv(14,...) failed with'' text
	and no errno.  A reset is what an abortive close (SO_LINGER 0) sends."
	code := [gsSocket isNil ifTrue: [nil] ifFalse: [gsSocket lastErrorCode]]
		on: Error do: [:e | e return: nil].
	code isNil ifFalse: [
		"The platform's errno, so OSError's errnomap names the class -- it maps
		the network errnos now that it resolves them by name per platform."
		cls := OSError @env1:___classForErrno: code.
		((cls == ConnectionResetError or: [cls == ConnectionAbortedError])
			or: [cls == BrokenPipeError]) ifTrue: [
				^ cls @env1:___signalNew___:
					{ code . (os @env1:___strerrorCallout callWith: { code }) } kw: nil]].
	detail := [gsSocket isNil ifTrue: [nil] ifFalse: [gsSocket lastErrorString]]
		on: Error do: [:e | e return: nil].
	^ OSError @env1:___signal___:
		(detail isNil
			ifTrue: [what]
			ifFalse: [what , ': ' , detail asString])

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___gsSocket [
	^ gsSocket

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___setSock: aGsSocket family: fam type: typ proto: prot [
	gsSocket := aGsSocket.
	sockFamily := fam.
	sockType := typ.
	sockProto := prot.
	sockClosed := false.
	timeoutSecs := PyRawSocket ___defaultTimeout___.
	aGsSocket ifNotNil: [PyRawSocket ___registerFd___: aGsSocket].
	"An adopted socket -- the fd accept() hands back -- is connected already."
	hadPeer := aGsSocket notNil
		and: [(PyRawSocket ___peeredGsSockets___ includes: aGsSocket)
			or: [([aGsSocket peerAddress] on: Error do: [:e | e return: nil]) notNil]].
	"Watched for dying open: ___finalizeUnclosed___ is CPython's sock_finalize."
	aGsSocket ifNotNil: [
		FinalizerEphemeron
			on: self
			do: [:aSocket :unused | aSocket @env1:___finalizeUnclosed___]
			with: nil].
	^ self

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___timeoutMs [
	"timeoutSecs (seconds, CPython's three states) -> milliseconds for the
	GsSocket call sites that take one.  nil stays nil: blocking forever."

	timeoutSecs isNil ifTrue: [^ nil].
	^ (timeoutSecs * 1000) rounded max: 0

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___tlsReadError: aSocketError [
	"A TLS read failed.  GsSecureSocket reports that by SIGNALLING a
	SocketError (or its subclass SecureSocketError), not by answering nil as
	a plain GsSocket read does.  A Smalltalk exception is invisible to Python:
	it escaped every ``except'' and ended the whole process with OpenSSL's
	bare text.

	A peer that closes without a close_notify alert is a RAGGED EOF.
	http.server does exactly that after an HTTP/1.0 response with no
	Content-Length, which the client must read to EOF.  OpenSSL 3 reports it
	as ``unexpected eof while reading'', and every later read on the same
	connection as SSL_ERROR_SYSCALL.  CPython maps both to SSLEOFError (a
	syscall error with no errno is EOF), and SSLSocket.read answers b'' for
	that under suppress_ragged_eofs, which defaults to True.  So answer EOF
	for both.  The later SSL_ERROR_SYSCALL counts as EOF only once this socket
	has seen the ragged EOF: a reset in mid-stream reports the same code, and
	that must still raise.  Anything else raises as a catchable OSError."

	| text |
	text := aSocketError messageText.
	text := text isNil ifTrue: ['no details'] ifFalse: [text asString].
	(text includesString: 'unexpected eof') ifTrue: [
		self dynamicInstVarAt: #'___tlsRaggedEof' put: true.
		^ ByteArray new].
	((text includesString: 'SSL_ERROR_SYSCALL')
		and: [(self dynamicInstVarAt: #'___tlsRaggedEof') == true])
			ifTrue: [^ ByteArray new].
	^ OSError @env1:___signal___: 'recv failed: ' , text

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___toByteArray: data [
	"Python bytes (a ByteArray) or str -> a ByteArray GsSocket can write."

	(data isKindOf: ByteArray) ifTrue: [^ data].
	(data isKindOf: CharacterCollection) ifTrue: [^ data asByteArray].
	^ data asByteArray

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___toRawString: aByteArray [
	"ByteArray -> a String holding THE SAME BYTES, for GsSocket calls that
	take a String (sendUdp:flags:toHost:port:).  Not ``asString'': GemStone
	answers the receiver's DESCRIPTION for that, so a datagram sent through
	it arrives as the literal text ''aByteArray''."

	| s |
	s := String new: aByteArray size.
	1 to: aByteArray size do: [:i |
		s at: i put: (Character withValue: (aByteArray at: i))].
	^ s

]

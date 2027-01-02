Extension { #name : 'PyRawSocket' }

{ #category : 'Grail-Private' }
PyRawSocket class >> ___afInet6___ [
	"The platform's AF_INET6: 30 on Darwin, 10 on Linux.  _socket names it and
	a socket reports it as its family, so it has to be the number CPython has
	on this platform (#2752)."

	^ os ___isDarwin ifTrue: [30] ifFalse: [10]

]

{ #category : 'Grail-Select' }
PyRawSocket class >> ___indexResult___: rIdx _: wIdx [
	"Two OrderedCollections of 1-based indices as a Python list of two lists."

	| out a b |
	a := list ___new___.
	rIdx @env0:do: [:i | a append: i].
	b := list ___new___.
	wIdx @env0:do: [:i | b append: i].
	out := list ___new___.
	out append: a.
	out append: b.
	^ out

]

{ #category : 'Grail-Select' }
PyRawSocket class >> ___select___: readSocks _: writeSocks _: timeoutMs [
	"Plain select: a private semaphore nobody else can signal."

	^ self ___select___: readSocks _: writeSocks _: timeoutMs on: Semaphore @env0:new

]

{ #category : 'Grail-Select' }
PyRawSocket class >> ___select___: readSocks _: writeSocks _: timeoutMs on: sem [
	"N-way readiness wait.  Answers a list of two lists holding the 1-based
	INDICES of the ready sockets in readSocks and writeSocks respectively.

	timeoutMs: nil/None waits forever, 0 polls, otherwise milliseconds.

	Indices rather than the sockets themselves because the Python caller has to
	map back to the ORIGINAL objects it was handed -- which may be socketserver
	instances wrapping a socket, not sockets.

	Every element must be a PyRawSocket (or a subclass -- socket.socket and
	ssl.SSLSocket are) or an int descriptor one of them owns; select.py
	resolves wrappers first.

	A select that answers WITHOUT waiting -- something was ready already, or
	the timeout was zero -- yields the processor before it returns.  CPython
	releases the GIL around select(2), so another thread gets to run even when
	the call answers at once; Grail's green threads never preempt, so without
	the yield a thread polling a socket that is always ready (an SSL server
	handler with a greeting queued before its handshake, asyncore's loop)
	never let the thread that would make progress run again (#2676,
	test_poplib)."

	| rGs wGs rReady wReady armedR armedW waitForever ms |
	rGs := OrderedCollection @env0:new.
	readSocks @env0:do: [:s | rGs @env0:add: (self ___selectGsSocketFor___: s)].
	wGs := OrderedCollection @env0:new.
	writeSocks @env0:do: [:s | wGs @env0:add: (self ___selectGsSocketFor___: s)].

	"1. Cheap pass first: if anything is already ready, no event machinery."
	rReady := PyRawSocket @env0:___readyNow___: rGs forWrite: false into: (OrderedCollection @env0:new).
	wReady := PyRawSocket @env0:___readyNow___: wGs forWrite: true into: (OrderedCollection @env0:new).
	waitForever := (timeoutMs == None) @env0:or: [timeoutMs == nil].
	ms := waitForever ifTrue: [0] ifFalse: [timeoutMs].
	(rReady @env0:notEmpty @env0:or: [wReady @env0:notEmpty]) ifTrue: [
		Processor @env0:yield.
		^ PyRawSocket ___indexResult___: rReady _: wReady].
	(waitForever @env0:not and: [ms @env0:<= 0]) ifTrue: [
		Processor @env0:yield.
		^ PyRawSocket ___indexResult___: rReady _: wReady].

	"2. Nothing ready: arm one semaphore for every socket and sleep on it.

	 ARM FIRST, THEN RE-CHECK, and only then wait.  A socket that became ready
	 between the cheap pass above and the arming would otherwise never fire its
	 event -- the registry signals on a TRANSITION -- and the wait would run to
	 the full timeout with the data already sitting there.  That lost wakeup is
	 not theoretical: it broke the Flask HTTPS test, where the client connects
	 while the server is between the two steps, and the handshake then failed
	 with a connection reset."
	armedR := PyRawSocket @env0:___registerAll___: rGs forWrite: false on: sem.
	armedW := PyRawSocket @env0:___registerAll___: wGs forWrite: true on: sem.
	rReady := PyRawSocket @env0:___readyNow___: rGs forWrite: false into: (OrderedCollection @env0:new).
	wReady := PyRawSocket @env0:___readyNow___: wGs forWrite: true into: (OrderedCollection @env0:new).
	(rReady @env0:notEmpty @env0:or: [wReady @env0:notEmpty]) ifTrue: [
		PyRawSocket @env0:___cancelAll___: armedR forWrite: false on: sem.
		PyRawSocket @env0:___cancelAll___: armedW forWrite: true on: sem.
		Processor @env0:yield.
		^ PyRawSocket ___indexResult___: rReady _: wReady].
	[
		PyProcessSignals @env0:___waitOn___: sem
			ms: (waitForever ifTrue: [nil] ifFalse: [ms])
	] @env0:ensure: [
		PyRawSocket @env0:___cancelAll___: armedR forWrite: false on: sem.
		PyRawSocket @env0:___cancelAll___: armedW forWrite: true on: sem
	].

	"3. Re-test everything: several sockets may have become ready at once, and
	 select() must report all of them, not just whichever woke us."
	rReady := PyRawSocket @env0:___readyNow___: rGs forWrite: false into: (OrderedCollection @env0:new).
	wReady := PyRawSocket @env0:___readyNow___: wGs forWrite: true into: (OrderedCollection @env0:new).
	^ PyRawSocket ___indexResult___: rReady _: wReady

]

{ #category : 'Grail-Select' }
PyRawSocket class >> ___select___: readSocks _: writeSocks _: timeoutMs wake: aLock [
	"select that a SECOND green thread can cut short by releasing aLock --
	the asyncio loop's call_soon_threadsafe wake-up (asyncio/events.py).

	The wait happens on aLock's own semaphore, so a release() that lands while
	the loop is waiting wakes it, and one that lands BEFORE the wait leaves a
	signal behind that makes the wait return at once: no lost wake-up, which a
	flag checked before the wait could not promise.  aLock is held (signal
	count 0) by its owner while nothing is pending.

	Readiness events signal that semaphore too, so after the wait it may hold
	stray signals; draining them puts the lock back to held.  Draining also
	eats a wake-up that raced in, which is safe: the waker queued its callback
	BEFORE releasing, and the loop reads its ready queue after this returns."

	| sem result |
	sem := aLock @env0:_sem.
	result := self ___select___: readSocks _: writeSocks _: timeoutMs on: sem.
	[sem @env0:tryLock] @env0:whileTrue.
	^ result

]

{ #category : 'Grail-Select' }
PyRawSocket class >> ___selectGsSocketFor___: anEntry [
	"The GsSocket select() watches for one entry: a socket, or an int file
	descriptor.  asyncore (test.support.asyncore, and test_ssl's
	AsyncoreEchoServer on it) selects on fds, so an fd this session's sockets
	own is resolved through the registry; any other fd is EBADF, CPython's
	answer for a descriptor that is not open."

	| gs |
	anEntry == None ifTrue: [^ nil].
	(anEntry @env0:isKindOf: SmallInteger) ifFalse: [^ anEntry @env0:___gsSocket].
	gs := self @env0:___gsSocketForFd___: anEntry.
	gs @env0:isNil ifTrue: [
		^ OSError ___signalNew___: { 9 . 'Bad file descriptor' } kw: nil].
	^ gs

]

{ #category : 'Grail-Private' }
PyRawSocket class >> ___setsockoptCallout___ [
	"libc's setsockopt, for the options GsSocket has no name for.  A CCallout
	wraps per-process C state, so it is cached in SessionTemps, as os's are."

	^ SessionTemps @env0:current
		@env0:at: #'Grail_socket_setsockopt_callout'
		ifAbsentPut: [
			CCallout
				@env0:library: (CLibrary @env0:named: os ___libcName)
				name: 'setsockopt'
				result: #'int32'
				args: #(#'int32' #'int32' #'int32' #'ptr' #'uint32')]

]

{ #category : 'Grail-Private' }
PyRawSocket class >> ___socketArgs___: aName with: anArray [
	"_grail_socket_args's aName applied to anArray.  It converts what the
	socket calls and _socket's functions are given -- addresses, ports,
	backlogs, timeouts, byte-order values, IPv4 text -- as
	Modules/socketmodule.c does, and raises what CPython raises for a value
	it cannot use.  GsSocket instead signals a Smalltalk error no Python
	handler catches, or quietly uses part of the value."

	^ ((importlib ___runtimeModule___: '_grail_socket_args') ___pyAttrLoad___: aName)
		___pyCallValue___: anArray kw: nil

]

{ #category : 'Grail-Introspection' }
PyRawSocket class >> __module__ [
	"_socket.socket is the C type socket.socket subclasses, in module _socket;
	a Python subclass keeps the __module__ its class statement stored, as
	GrailIOBase's and partial's do.  It had no __module__ at all, so
	``_socket.socket.__module__'' was an AttributeError."

	^ '_socket'

]

{ #category : 'Grail-Introspection' }
PyRawSocket class >> __name__ [
	"``socket'', CPython's name for _socket.socket -- not the implementation
	class's.  Only PyRawSocket itself: a Python subclass sees its own name."

	^ self @env0:== PyRawSocket
		ifTrue: ['socket']
		ifFalse: [super __name__]

]

{ #category : 'Grail-Constructors' }
PyRawSocket class >> __new__ [
	^ self _new: #() kw: nil

]

{ #category : 'Grail-Constructors' }
PyRawSocket class >> __new__: family [
	^ self _new: { family } kw: nil

]

{ #category : 'Grail-Constructors' }
PyRawSocket class >> __new__: family _: type [
	^ self _new: { family . type } kw: nil

]

{ #category : 'Grail-Constructors' }
PyRawSocket class >> __new__: family _: type _: proto [
	^ self _new: { family . type . proto } kw: nil

]

{ #category : 'Grail-Constructors' }
PyRawSocket class >> __new__: family _: type _: proto _: fileno [
	^ self _new: { family . type . proto . fileno } kw: nil

]

{ #category : 'Grail-Introspection' }
PyRawSocket class >> __qualname__ [
	"See __name__."

	^ self @env0:== PyRawSocket
		ifTrue: ['socket']
		ifFalse: [super __qualname__]

]

{ #category : 'Grail-Constructors' }
PyRawSocket class >> _new: positional kw: kwargs [
	| inst |
	inst := self @env0:new.
	inst ___init__: (positional @env0:ifNil: [#()]) kw: kwargs.
	^ inst

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___bytesLike___: data [
	"The ``y*'' format send(), sendall() and sendto() take their data in:
	bytes or a bytearray as it is, another bytes-like object as its bytes,
	and anything else, a str included, TypeError as in CPython (#3205).
	___toByteArray: turns a str into bytes too, for GsSocket's own answers,
	so it cannot be the check: a str was sent, and a complex was a Smalltalk
	error no Python handler caught."

	(data @env0:isKindOf: ByteArray) ifTrue: [^ data].
	^ PyRawSocket ___socketArgs___: #bytes_of with: { data }

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___connectCode___: sock on: host port: port [
	"Start (or ask after) a non-blocking connect and answer CPython's ERRNO for
	this call.  Shared by connect and connect_ex, which differ only in whether
	they raise it.

	GEMSTONE ALREADY DOES THE RIGHT THING HERE, and it is easy to miss.  Every
	socket the image creates is non-blocking at the OS level; the connect
	primitive is ALWAYS issued non-blocking; and it answers three things -- the
	socket itself once connected, false while the connect is still going, and the
	real errno once it has resolved and failed.  Re-sending it POLLS; it does not
	restart the connect.  So the primitive is both the issuer and the oracle, and
	it must be BOTH: it delivers a pending error once and answers EINVAL
	afterwards, so a connect issued by the public connectTo: and re-polled here
	reports EINVAL instead of the real error, intermittently.

	THREE ORACLES WERE MEASURED for the failure verdict.  Recording which lost,
	because two of them look better than they are:

	  * READINESS (``writable answers nil, therefore refused'').  True on macOS,
	    and it HUNG CI ON LINUX: whether an errored socket reports ready at all is
	    platform-dependent, and the inference failed open to ``still in progress'',
	    which on the asyncio path means wait forever.  Kept only as the fallback,
	    where a heuristic that terminates beats none at all.
	  * SO_ERROR, which is what CPython's own asyncio reads, and which GsSocket
	    does expose.  It is UNRELIABLE here: the read is destructive, GemStone's
	    own connect machinery reads it too, and whoever reads first wins -- so
	    measured across successive sockets it answers 61, 0, 61, 0 for identical
	    refusals.  A single clean probe made it look dependable; four did not.
	  * THE PRIMITIVE, which is deterministic -- 4 of 4 sockets answered
	    ``false, 61, 22, 22'' for a refused connect and ``false, SELF, SELF,
	    SELF'' for an accepted one.  It wins on evidence, not on preference.

	``connectIssued'' is the one bit of state that turns that into CPython's
	sequence, by separating the first call from every poll after it.  Both
	sequences measured against CPython 3.14.6:
	    open port:  36 (EINPROGRESS), then 56 (EISCONN), 56, 56 ...
	    refused:    36 (EINPROGRESS), then 61 (ECONNREFUSED), then 22 (EINVAL) ...

	The answer is deliberately a code rather than an exception so connect and
	connect_ex cannot disagree about what happened -- they did."

	| addrs status verdict |
	addrs := [sock @env0:_twoArgPrim: 25 with: host with: port]
		@env0:on: Error do: [:e | e @env0:return: nil].
	(addrs @env0:isNil @env0:or: [addrs @env0:size @env0:< 2]) ifTrue: [
		^ self ___connectCodeFallback___: sock on: host port: port].

	"The FIRST address only.  CPython's connect() does not iterate either --
	create_connection is what walks getaddrinfo -- and polling a different address
	than the connect was issued on would ask about the wrong connect."
	status := [sock @env0:_twoArgPrim: 2 with: (addrs @env0:at: 2) with: nil]
		@env0:on: Error do: [:e | e @env0:return: #'unknown'].

	connectIssued == true ifFalse: [
		connectIssued := true.
		status @env0:== sock ifTrue: [^ 0].
		status @env0:== false ifTrue: [^ self ___errno: 'EINPROGRESS'].
		(status @env0:isKindOf: Integer)
			ifTrue: [^ status]
			ifFalse: [^ self ___connectCodeFallback___: sock on: host port: port]].

	"A poll of a connect already started.  CPython answers EISCONN once it has
	completed and EALREADY while it is still going -- and EISCONN is NOT a
	BlockingIOError, so a retry loop terminates instead of silently succeeding.

	READINESS IS CONSULTED FIRST, AND ONLY WHEN IT IS UNAMBIGUOUS.  The primitive
	above is the oracle this method was built on, and on macOS 27 it stopped being
	one -- measured, 5 sockets each:

	    open port   prim: false false false false | write=true read=false
	    refused     prim: false false SELF SELF   | write=nil  read=true

	It never reports success for a connect that SUCCEEDED, and it reports SELF --
	which this method reads as EISCONN -- for one that was REFUSED.  That is how a
	refused connect came back from asyncio as ``connected?!''.  Readiness, by
	contrast, separated the two 5 times out of 5, and the split is the ordinary
	one: a connected socket is writable, a socket whose connect resolved and
	FAILED is readable.

	So this defers to readiness only when exactly ONE of the two is true, and
	falls through to the primitive otherwise.  That is what keeps the older
	platforms unchanged: on macOS 26.6 a refused connect is readable and not
	writable, so readiness answers 61 where the primitive also answered 61; on
	Linux an errored socket tends to report BOTH, which is not unambiguous, so the
	primitive keeps deciding exactly as before.  The clause that hung CI on Linux
	inferred refusal from ``not writable'' and failed open to in-progress; this one
	requires a POSITIVE readable, and anything it cannot call still ends up at the
	primitive rather than at a guess."
	verdict := self ___connectVerdictFromReadiness___: sock.
	verdict @env0:isNil ifFalse: [^ verdict].
	status @env0:== sock ifTrue: [^ self ___errno: 'EISCONN'].
	status @env0:== false ifTrue: [^ self ___errno: 'EALREADY'].
	(status @env0:isKindOf: Integer) ifTrue: [^ status].
	^ self ___connectCodeFallback___: sock on: host port: port

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___connectCodeFallback___: sock on: host port: port [
	"FALLBACK for an image that cannot answer SO_ERROR.  Measured on macOS: after
	connectTo: has answered false, a connect still going leaves the socket neither
	readable nor writable, while one that resolved and FAILED answers nil to
	writeWillNotBlock.

	This is a heuristic, and it is the one that hung CI on Linux when it was the
	primary path -- so it is only reached when there is nothing better, and the
	caller polls on a timer rather than waiting on readiness alone, which is what
	turns being wrong here into a slow connect instead of a hang.

	Read for nil SPECIFICALLY, not for ``not true'': if the probe cannot answer,
	say in progress, because a caller that polls recovers from that."

	| probe |
	(sock @env0:connectTo: port on: host timeoutMs: 0) == true ifTrue: [^ 0].
	probe := [sock @env0:writeWillNotBlock]
		@env0:on: Error do: [:e | e @env0:return: #'unknown'].
	^ probe @env0:isNil
		ifTrue: [self ___errno: 'ECONNREFUSED']
		ifFalse: [self ___errno: 'EINPROGRESS']

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___connectVerdictFromReadiness___: sock [
	"Answer 56 (EISCONN) for a connect that completed, 61 (ECONNREFUSED) for one
	that resolved and FAILED, or nil for ``cannot tell'' -- and nil is the common
	case while a connect is still in flight.

	ONLY AN UNAMBIGUOUS SPLIT COUNTS.  A connected socket is writable and has
	nothing to read; a failed one is readable (the pending error is what there is
	to read) and not writable.  When BOTH are true the socket is telling us
	nothing useful -- a connected socket with data already waiting looks exactly
	like that, and so does an errored socket on Linux -- so the caller falls back
	to the primitive rather than guessing here.  Guessing from ``not writable''
	alone is precisely what once hung CI on Linux.

	nil from either probe means the probe itself failed, which GsSocket reports
	the same way GsFile does.  It is treated as ``not true'' rather than as an
	answer, and it is the READABLE half that is load-bearing: measured on macOS
	27, writeWillNotBlock answered nil on only 1 of 3 sockets at one sampling and
	5 of 5 at another, while readWillNotBlock answered true every time -- so a
	rule resting on the nil would be timing-dependent.

	The errno is ECONNREFUSED rather than the real one because there is none to be
	had: measured on macOS 27, lastErrorCode answers 0, lastErrorSymbol nil, and
	option: cannot read SO_ERROR.  A connect that TIMED OUT is therefore reported
	as refused -- the same trade ___connectCodeFallback___ already makes."

	| w r |
	w := [sock @env0:writeWillNotBlock] @env0:on: Error do: [:e | e @env0:return: nil].
	r := [sock @env0:readWillNotBlock] @env0:on: Error do: [:e | e @env0:return: nil].
	(w @env0:== true @env0:and: [r @env0:~~ true]) ifTrue: [^ self ___errno: 'EISCONN'].
	(r @env0:== true @env0:and: [w @env0:~~ true]) ifTrue: [^ self ___errno: 'ECONNREFUSED'].
	^ nil

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___dontWait___: flags [
	"Whether send's flags ask for MSG_DONTWAIT: 64, the number _socket gives
	it.  flags is an index, as CPython's ``i'' format takes it, so
	socket.MSG_DONTWAIT, a MsgFlag, counts."

	| bits |
	(flags @env0:isNil or: [flags == 0]) ifTrue: [^ false].
	bits := flags ___asIndex___.
	^ (bits @env0:bitAnd: 64) @env0:~= 0

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___errno: aName [
	"The running platform's errno called aName -- ECONNREFUSED is 61 on Darwin
	and 111 on Linux.  Every errno this class reports is the platform's own,
	which is what errno.py publishes now too (OSError >> ___errnoPairsFor___:).
	It used to translate Linux numbers onto Darwin's, because errno.py was the
	Darwin table everywhere; os never did, so the two disagreed on Linux."

	^ OSError ___errnoNamed: aName

]

{ #category : 'Grail-Finalization' }
PyRawSocket >> ___finalizeUnclosed___ [
	"CPython's sock_finalize: a socket that dies still holding its descriptor
	warns ``ResourceWarning: unclosed <socket ...>'' and then closes it --
	warning FIRST, so the repr still shows the address it leaked.  Run at the
	next safe point after the socket dies (FinalizerEphemeron), and never by
	way of a Python close() override, which CPython's destructor does not
	call either.  A closed or detached socket is quiet.  Nothing raised here
	may escape into whatever code reached the safe point (test_ssl
	test_dealloc_warn)."

	| fd |
	(sockClosed == true or: [gsSocket @env0:isNil]) ifTrue: [^ self].
	[ | wmClass |
		wmClass := Python @env0:at: #warnings otherwise: nil.
		wmClass == nil ifFalse: [
			wmClass instance
				___warn___: 'unclosed ' @env0:, (self __repr__) @env0:asString
				category: ResourceWarning
				stacklevel: 1]]
		@env0:on: AbstractException
		do: [:ex |
			((ex @env0:isKindOf: AlmostOutOfStack)
				or: [ex @env0:isKindOf: AlmostOutOfStackError])
					ifTrue: [ex @env0:pass].
			ex @env0:return: nil].
	gsSocket @env0:isNil ifTrue: [^ self].
	fd := gsSocket @env0:id.
	[gsSocket @env0:close] @env0:on: Error do: [:e | e @env0:return: nil].
	PyRawSocket @env0:___forgetFd___: fd.
	gsSocket := nil.
	sockClosed := true

]

{ #category : 'Grail-Constructors' }
PyRawSocket >> ___init__: positional kw: kwargs [
	"``_socket.socket(*args, **kwargs)'' -- the varargs form, which is how
	CPython's socket.py actually calls up:
	    _socket.socket.__init__(self, family, type, proto, fileno)
	``fileno'' is the interesting one: it adopts an EXISTING descriptor
	instead of creating a socket, and it is the mechanism accept() uses."

	| args n family type proto fileno fd adopted kind status typeOf cInt |
	args := positional @env0:ifNil: [#()].
	n := args @env0:size.
	family := n @env0:>= 1 ifTrue: [args @env0:at: 1] ifFalse: [nil].
	type := n @env0:>= 2 ifTrue: [args @env0:at: 2] ifFalse: [nil].
	proto := n @env0:>= 3 ifTrue: [args @env0:at: 3] ifFalse: [nil].
	fileno := n @env0:>= 4 ifTrue: [args @env0:at: 4] ifFalse: [nil].
	kwargs @env0:ifNotNil: [
		kwargs @env0:keysAndValuesDo: [:k :v | | key |
			key := k @env0:asString.
			key @env0:= 'family' ifTrue: [family := v]
			ifFalse: [key @env0:= 'type' ifTrue: [type := v]
			ifFalse: [key @env0:= 'proto' ifTrue: [proto := v]
			ifFalse: [key @env0:= 'fileno' ifTrue: [fileno := v]
			ifFalse: [^ TypeError ___signal___:
				('socket() got an unexpected keyword argument ''' @env0:, key @env0:, '''')]]]]]].

	"Family, type and proto are C ints before anything else is looked at, the
	descriptor included: socket(2.5, fileno=fd) is the TypeError socket(2.5)
	is.  An int that fits is taken as it is."
	cInt := [:x | (x @env0:isNil or: [(x @env0:isKindOf: SmallInteger)
			and: [x @env0:between: -2147483648 and: 2147483647]])
		ifTrue: [x]
		ifFalse: [PyRawSocket ___socketArgs___: #'_c_int' with: { x }]].
	family := cInt value: family.
	type := cInt value: type.
	proto := cInt value: proto.

	"CPython treats family/type/proto as -1 = 'take it from the fd'."
	(family @env0:notNil @env0:and: [family @env0:= -1]) ifTrue: [family := nil].
	(type @env0:notNil @env0:and: [type @env0:= -1]) ifTrue: [type := nil].
	(proto @env0:notNil @env0:and: [proto @env0:= -1]) ifTrue: [proto := nil].

	(fileno @env0:isNil @env0:or: [fileno @env0:== None]) ifTrue: [
		^ self __init__: (family @env0:ifNil: [2])
			_: (type @env0:ifNil: [1])
			_: (proto @env0:ifNil: [0])].

	"CPython's order: the descriptor is an index that fits a C int, not
	negative (TypeError, OverflowError, ValueError), then it must be an open
	socket (EBADF, ENOTSOCK), and a type not given is the socket's own
	SO_TYPE -- an adopted UDP descriptor is SOCK_DGRAM.  GsSocket's 'TYPE'
	option is that getsockopt, and answers nil for a descriptor that is no
	longer a socket."
	typeOf := [:gs | gs @env0:isNil
		ifTrue: [nil]
		ifFalse: [[gs @env0:option: 'TYPE'] @env0:on: Error do: [:e | e @env0:return: nil]]].
	fd := PyRawSocket ___socketArgs___: #fileno with: { fileno }.
	adopted := PyRawSocket @env0:___gsSocketForFd___: fd.
	kind := typeOf value: adopted.
	kind @env0:isNil ifTrue: [
		"Not one of ours, or one of ours whose descriptor was closed under it
		(os.close) and the number since reused: what the descriptor is NOW
		decides, as getsockname() decides for CPython.  fstat first, because
		fromFileHandle: accepts any open descriptor -- a file's, stdout -- and
		marks it close-on-exec."
		adopted @env0:ifNotNil: [PyRawSocket @env0:___forgetFd___: fd].
		status := (os instance) ___fstatOrErrno___: fd.
		(status @env0:isKindOf: GsFileStat) ifFalse: [^ self ___raiseErrno___: status].
		((status @env0:mode) @env0:bitAnd: 8r170000) @env0:= 8r140000
			ifFalse: [^ self ___raiseErrno___: (self ___errno: 'ENOTSOCK')].
		adopted := [GsSocket @env0:fromFileHandle: fd]
			@env0:on: Error do: [:e | e @env0:return: nil].
		adopted @env0:isNil ifTrue: [^ self ___raiseErrno___: 9].
		kind := typeOf value: adopted.
		kind @env0:isNil ifTrue: [
			^ self ___raiseLastErrnoOf___: adopted else: 'socket(fileno=...) failed'].
		"The GsSocket owns the descriptor now.  One _socket.dup made was
		os's, for os.close to take back; left there, os.close would close it
		under the GsSocket, whose close would then close whatever reused the
		number."
		os ___openFds @env0:remove: fd ifAbsent: [nil]].
	self @env0:___setSock: adopted
		family: (family @env0:ifNil: [2])
		type: (type @env0:ifNil: [kind])
		proto: (proto @env0:ifNil: [0]).
	^ None

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> ___intoCount___: nbytes for: aCapacity what: aName [
	"How many bytes recv_into or recvfrom_into (aName) may read into a buffer
	of aCapacity bytes: all of them for nbytes 0 or None, else nbytes, which
	CPython refuses, in each function's own words, when it is negative or
	more than the buffer holds."

	(nbytes @env0:isNil or: [nbytes == None or: [nbytes @env0:= 0]])
		ifTrue: [^ aCapacity].
	nbytes @env0:< 0 ifTrue: [
		^ ValueError ___signal___: 'negative buffersize in ' @env0:, aName].
	nbytes @env0:> aCapacity ifTrue: [
		^ ValueError ___signal___: ((aName @env0:= 'recv_into')
			ifTrue: ['buffer too small for requested bytes']
			ifFalse: ['nbytes is greater than the length of the buffer'])].
	^ nbytes

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___isNonBlocking___ [
	"The middle of CPython's three timeout states: timeout 0, which is
	``do not wait at all''.  Same test as getblocking, negated."

	^ timeoutSecs @env0:notNil @env0:and: [timeoutSecs @env0:= 0]

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___isStream___ [
	"Whether this is a SOCK_STREAM socket; if not, it is a datagram one.  It
	reads the field because ``self type'' on a socket.socket is the Python
	property that makes a SocketKind, which took longer than the read or the
	send that asked."

	^ sockType @env0:isNil or: [sockType @env0:= 1]

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> ___msgRecv___: bufsize _: flags [
	"(data, msg_flags, address), the read behind recvmsg and recvmsg_into
	once _grail_socket_msg has checked their arguments.

	A STREAM socket reads as recv does, and its address is None, as
	recvfrom's is: CPython reports none for a connected TCP socket either.  A
	DATAGRAM socket reads one datagram as recvfrom does, and sets MSG_TRUNC
	(32, _socket's) when it was longer than bufsize; recvfrom has no way to
	say so.

	Of the flags only MSG_PEEK is acted on (___peek___:), as for recv: GsSocket
	has no recv() flags to pass the others to."

	| res data |
	self @env0:___ensureOpen.
	(self ___peeks___: flags)
		ifTrue: [
			res := self ___peek___: bufsize.
			self ___isStream___ ifTrue: [
				^ tuple @env0:withAll: { res @env0:at: 1 . 0 . None }]]
		ifFalse: [
			self ___isStream___ ifTrue: [
				^ tuple @env0:withAll: { self ___recvBytes___: bufsize . 0 . None }].
			res := self ___recvDatagram___: bufsize].
	data := res @env0:at: 1.
	data @env0:size @env0:> bufsize ifFalse: [
		^ tuple @env0:withAll: { data . 0 . res @env0:at: 2 }].
	^ tuple @env0:withAll: {
		data @env0:copyFrom: 1 to: bufsize .
		32 .
		res @env0:at: 2 }

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> ___msgSend___: data _: flags _: address [
	"The send behind sendmsg, once _grail_socket_msg has gathered its
	buffers into data: to address as sendto does, when there is one and the
	socket is a datagram socket, else as send does.  A stream socket ignores
	the address, as Darwin's sendmsg() does for a connected one."

	(address == None or: [self ___isStream___]) ifTrue: [
		^ self ___socketSend___: data _: flags].
	^ self ___socketSendto___: data _: flags _: address

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___neverConnected___: sock [
	"Whether sock is a stream socket that NEVER had a peer, the case recv(),
	recvfrom() and sendto() answer ENOTCONN for without touching the socket.

	getpeername cannot say so by itself.  After a peer's RESET it fails with
	EINVAL on Darwin but with ENOTCONN on Linux -- the same errno as a socket
	that never connected -- so on Linux the reset socket of test_ssl's
	test_wrong_cert_tls12 was answered ENOTCONN where CPython reads the TLS
	alert that arrived before the reset.  So a peer, once seen (connect,
	accept, any getpeername that found one), is remembered in hadPeer."

	hadPeer == true ifTrue: [^ false].
	^ (self ___noPeerErrno___: sock) @env0:= (self ___errno: 'ENOTCONN')

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___noPeerErrno___: sock [
	"nil when sock has a peer, else the errno its getpeername() failed with.
	The two errnos mean different things and only one is ``not connected'':
	57 (ENOTCONN) is a socket that never had a peer; 22 (EINVAL) is Darwin's
	answer once the peer RESET the connection.  Treating the second as the
	first made recv() on a reset socket raise ENOTCONN, where CPython reads
	what arrived or gets ECONNRESET (test_ssl test_wrong_cert_tls12)."

	sock @env0:peerAddress @env0:notNil ifTrue: [self ___notePeer___. ^ nil].
	"lastErrorCode is the PLATFORM's errno -- ENOTCONN is 107 on Linux -- so it
	is mapped onto Grail's errno module, which ssl.py compares it against
	(``e.errno != errno.ENOTCONN'' in SSLSocket._create).  Unmapped, every TLS
	wrap on Linux re-raised OSError 107.  EINVAL is 22 on both."
	^ ([sock @env0:lastErrorCode] @env0:on: Error do: [:e | e @env0:return: nil])
		@env0:ifNil: [self ___errno: 'ENOTCONN']

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___notConnected___ [
	"OSError(ENOTCONN), CPython's answer for getpeername() or recv() on a
	stream socket that has no peer.  The errno is Grail's errno module's
	(57), for the reason ___notReadyNow___ gives for EAGAIN."

	^ self ___raiseErrno: 'ENOTCONN' as: OSError

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___notePeer___ [
	"This socket has a peer: remember it here (hadPeer) and on the GsSocket
	(___peeredGsSockets___), for the object that adopts its fd.  ssl.py adopts
	BEFORE it detaches, so a client socket's connect is the only place the
	fact can be recorded in time."

	hadPeer := true.
	gsSocket @env0:isNil ifFalse: [
		PyRawSocket @env0:___peeredGsSockets___ @env0:add: gsSocket]

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___notReadyNow___ [
	"What a socket that is NOT ready raises -- which depends on which of
	CPython's three timeout states it is in, and Grail conflated two of them.

	``settimeout(0)'' is not ``a zero timeout'', it is NON-BLOCKING mode, and the
	answer there is BlockingIOError(EAGAIN): the call did not fail and did not
	time out, it declined to wait.  TimeoutError is for a POSITIVE timeout that
	expired.  Grail raised TimeoutError for both, which breaks the one idiom
	every non-blocking reader is written in --

	    try: data = sock.recv(n)
	    except (BlockingIOError, InterruptedError): <wait for readiness, retry>

	-- because in CPython (and here) TimeoutError is a SIBLING of
	BlockingIOError under OSError, not a subclass, so the except clause does not
	catch it.  Grail's own VENDORED socket.py contains exactly that clause twice
	(makefile's raw reader, and the sendfile fallback), so those paths could
	never reach their retry branch: the error escaped as a timeout instead.
	asyncio's sock_recv / sock_accept are written the same way, which is where
	this surfaced.

	The errno must agree with Grail's errno module -- Python code compares
	``e.errno'' against ``errno.EAGAIN'', so the two drifting apart is worse than
	either value being wrong; a test pins the agreement rather than the number.
	35 is what errno.py says today.  The strerror is CPython's for EAGAIN.

	The state is read from timeoutSecs, NOT from ___timeoutMs: a timeout small
	enough to round to zero milliseconds (settimeout(0.0001)) is still the
	blocking-with-a-timeout state, and answering BlockingIOError there would
	reintroduce the same confusion in the other direction."

	self ___isNonBlocking___ ifTrue: [
		^ self ___raiseErrno: 'EAGAIN' as: BlockingIOError].
	^ TimeoutError ___signal___: 'timed out'

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> ___peek___: bufsize [
	"{ data . address }: what the next read would answer, left queued, for
	MSG_PEEK (#3202).  GsSocket has no peek, so the C library does it
	(___recvWith___:flags:).  What was peeked at is still in the kernel's
	queue, so select() and the next read find it there.

	A TLS socket refuses: what is queued on its descriptor is ciphertext."

	((self @env0:___ensureOpen) @env0:isKindOf: GsSecureSocket) ifTrue: [
		^ OSError ___signalNew___: {
			self ___errno: 'EOPNOTSUPP' .
			'MSG_PEEK is not supported on a TLS socket' } kw: nil].
	^ self ___recvWith___: bufsize flags: 2

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> ___peekFailed___: errno [
	"nil, to wait and read or peek again, for a read that found nothing
	(EAGAIN, which is EWOULDBLOCK) or was interrupted (EINTR); anything else
	is raised as its OSError."

	(errno @env0:= (self ___errno: 'EAGAIN')
		or: [errno @env0:= (self ___errno: 'EINTR')]) ifTrue: [^ nil].
	^ self ___raiseErrno___: errno

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> ___peekFrom___: bufsize what: aName [
	"``(data, address)'' for a read with MSG_PEEK (aName, for the message):
	at most bufsize bytes of what the read would answer, left queued
	(___peek___:).  A negative bufsize is refused first, as CPython refuses
	it before looking at the socket."

	| res data |
	bufsize @env0:< 0 ifTrue: [
		^ ValueError ___signal___: 'negative buffersize in ' @env0:, aName].
	res := self ___peek___: bufsize.
	data := res @env0:at: 1.
	data @env0:size @env0:> bufsize ifTrue: [
		data := data @env0:copyFrom: 1 to: bufsize].
	^ tuple @env0:withAll: { data . res @env0:at: 2 }

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___peeks___: flags [
	"Whether a read's flags ask for MSG_PEEK: 2, the number _socket gives it,
	which is the C library's on Darwin and Linux both.  flags is an index,
	as CPython's ``i'' format takes it, so socket.MSG_PEEK, a MsgFlag,
	counts."

	(flags @env0:isNil or: [flags == 0]) ifTrue: [^ false].
	^ (flags ___asIndex___ @env0:bitAnd: 2) @env0:~= 0

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___raiseConnectCode___: code [
	"Turn ___connectCode___'s answer into what connect() raises.

	EINPROGRESS and EALREADY are both BlockingIOError, as in CPython -- which is
	what lets a caller write ``except BlockingIOError'' once and cover both the
	first call and every poll after it.  EISCONN is NOT: it is an ordinary
	OSError, so a retry loop written against CPython terminates rather than
	silently succeeding, which is the behaviour this class of bug hides in."

	code @env0:= 0 ifTrue: [^ None].
	code @env0:= (self ___errno: 'EINPROGRESS') ifTrue: [
		^ self ___raiseErrno: 'EINPROGRESS' as: BlockingIOError].
	code @env0:= (self ___errno: 'EALREADY') ifTrue: [
		^ self ___raiseErrno: 'EALREADY' as: BlockingIOError].
	code @env0:= (self ___errno: 'EISCONN') ifTrue: [
		^ self ___raiseErrno: 'EISCONN' as: OSError].
	code @env0:= (self ___errno: 'ECONNREFUSED') ifTrue: [
		^ self ___raiseErrno: 'ECONNREFUSED' as: ConnectionRefusedError].
	code @env0:= (self ___errno: 'ETIMEDOUT') ifTrue: [
		^ self ___raiseErrno: 'ETIMEDOUT' as: TimeoutError].
	(code @env0:= 22) ifTrue: [
		^ OSError ___signalNew___: { 22 . 'Invalid argument' } kw: nil].
	^ OSError ___signalNew___: { code . 'Connect call failed' } kw: nil

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___raiseErrno___: code [
	"OSError(code, strerror), its class chosen by the errno as CPython's is
	(ConnectionRefusedError for ECONNREFUSED, and so on)."

	^ (OSError ___classForErrno: code) ___signalNew___:
		{ code . (os ___strerrorCallout @env0:callWith: { code }) } kw: nil

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___raiseErrno: aName as: aClass [
	"aClass(errno, strerror) for the errno called aName, with libc's strerror,
	so the text is the platform's: Linux says ``Transport endpoint is not
	connected'' where Darwin says ``Socket is not connected''."

	| n |
	n := self ___errno: aName.
	^ aClass ___signalNew___:
		{ n . (os ___strerrorCallout @env0:callWith: { n }) } kw: nil

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___raiseLastErrnoOf___: sock else: what [
	"OSError(errno, strerror) for the error sock last recorded; ___fail:
	when it recorded none.  A failed bind() was ``bind failed: bind(13,
	127.0.0.1, port 63213) failed with Address already in use'' with no
	errno, so ``e.errno == errno.EADDRINUSE'', the way callers retry on
	another port, was never true."

	| code |
	code := [sock @env0:lastErrorCode] @env0:on: Error do: [:e | e @env0:return: nil].
	(code @env0:isNil or: [code @env0:= 0]) ifTrue: [^ self @env0:___fail: what].
	^ self ___raiseErrno___: code

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___readInto___: aBuffer what: aName do: aBlock [
	"aBlock's value for the { target. byte offset. byte length } recv_into or
	recvfrom_into (aName) reads into: aBuffer, their first argument, taken as
	CPython's w* conversion takes it -- a bytearray, a writable memoryview or
	slice of one, an array.array through the view it exports, held for the
	read and then released (memoryview class >> ___withWritableWindowOf:ifNone:do:).
	Anything else, bytes or a read-only view among them, is refused in
	CPython's words."

	^ memoryview
		___withWritableWindowOf: aBuffer
		ifNone: [TypeError ___signal___: aName
			@env0:, '() argument 1 must be read-write bytes-like object, not '
			@env0:, (bytes ___pyTypeNameOf___: aBuffer)]
		do: aBlock

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> ___recvBytes___: bufsize [
	"The read behind every recv arity and recv_into.  A Grail-internal name so
	that no Python subclass can override it: ssl.SSLSocket overrides recv and
	recv_into, and a base recv_into that self-sent ``recv:'' ran the SSL
	override -- which asks the base again, and recursed."

	| sock ba n ms |
	sock := self @env0:___ensureOpen.
	bufsize @env0:< 0 ifTrue: [
		^ ValueError ___signal___: 'negative buffersize in recv'].
	bufsize @env0:= 0 ifTrue: [^ ByteArray @env0:new].
	"A stream socket with no peer: ENOTCONN, as in CPython -- not the EAGAIN
	(or the wait) the readiness check below would answer.  ssl.py's
	SSLSocket._create probes an unconnected socket with exactly this call and
	accepts only ENOTCONN or EINVAL."
	(self ___isStream___ and: [self ___neverConnected___: sock]) ifTrue: [
		^ self ___notConnected___].
	ms := self @env0:___timeoutMs.
	ba := ByteArray @env0:new: bufsize.
	"Both the readiness probe (GsSecureSocket>>_peek) and the read itself
	SIGNAL a SocketError on a TLS failure; see ___tlsReadError:."
	n := [ms @env0:notNil ifTrue: [
			(PyProcessSignals @env0:___socket___: sock readableWithin: ms) == true ifFalse: [
				^ self ___notReadyNow___]].
		ms @env0:isNil ifTrue: [PyProcessSignals @env0:___awaitReadable___: sock].
		sock @env0:read: bufsize into: ba startingAt: 1]
			@env0:on: SocketError
			do: [:e | ^ self @env0:___tlsReadError: e].
	n @env0:isNil ifTrue: [^ self @env0:___fail: 'recv failed'].
	n @env0:= 0 ifTrue: [^ ByteArray @env0:new].
	^ ba @env0:copyFrom: 1 to: n

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> ___recvDatagram___: bufsize [
	"{ data . address }: the next datagram and its sender, for recvfrom
	(___recvfromBytes___:) and recvmsg (___msgRecv___:_:), which cut it to
	bufsize themselves: one byte more than that is read, because recvmsg has
	to see that it was cut to report it.

	GsSocket's own primitive is not used.  It answers false for an empty
	datagram, without its sender (#3233), and ignores the number of bytes it
	is asked for (#2826, for GemTalk)."

	^ self ___recvWith___: bufsize flags: 0

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> ___recvfromBytes___: bufsize [
	"``(data, address)'', the read behind recvfrom and recvfrom_into.
	Grail-internal for the reason ___recvBytes___: is.

	A STREAM socket reads exactly as recv does -- at most bufsize bytes,
	within the socket's timeout, b'' at EOF, ENOTCONN with no peer, errors
	translated -- and the address is None, as CPython answers on both Linux
	and Darwin for a connected TCP socket.  It used to go through GsSocket >>
	recvfrom:, which is GemStone's UDP support: that answered every byte
	waiting whatever bufsize asked, waited with no timeout, and on a stream at
	EOF looped for good, because its primitive (_recvfrom:, 884) reports a
	zero-byte read as would-block.  test_socket's testOverFlowRecvFrom hung on
	Linux (#2826).

	A DATAGRAM socket reads one datagram (___recvDatagram___:) and cuts it to
	bufsize, discarding the rest as POSIX recvfrom does."

	| res data |
	self @env0:___ensureOpen.
	bufsize @env0:< 0 ifTrue: [
		^ ValueError ___signal___: 'negative buffersize in recvfrom'].
	self ___isStream___ ifTrue: [
		^ tuple @env0:withAll: { self ___recvBytes___: bufsize . None }].
	res := self ___recvDatagram___: bufsize.
	data := res @env0:at: 1.
	data @env0:size @env0:> bufsize ifTrue: [
		data := data @env0:copyFrom: 1 to: bufsize].
	^ tuple @env0:withAll: { data . res @env0:at: 2 }

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> ___recvWith___: bufsize flags: someFlags [
	"{ data . address }: one read of a datagram, or of what a STREAM socket has,
	with the C library's recvfrom() or recv() on the GsSocket's descriptor,
	which is an ordinary socket.  someFlags is 0, or 2 for MSG_PEEK.

	This waits for readiness with the socket's timeout as every read does,
	then reads with MSG_DONTWAIT (64 on Linux, 128 on Darwin), so the call
	itself never blocks the gem.

	A STREAM socket reads up to bufsize bytes, and its address is None.  A
	DATAGRAM socket is asked for one byte more than bufsize, for the caller to
	cut (and recvmsg to report cut), and the address is the sender's.  No
	datagram is longer than 65535 bytes."

	| sock datagram ms size buffer address length flags n |
	sock := self @env0:___ensureOpen.
	datagram := self ___isStream___ @env0:not.
	datagram ifFalse: [
		bufsize @env0:= 0 ifTrue: [^ { ByteArray @env0:new . None }].
		(self ___neverConnected___: sock) ifTrue: [^ self ___notConnected___]].
	size := datagram
		ifTrue: [(bufsize @env0:+ 1) @env0:min: 65536]
		ifFalse: [bufsize].
	buffer := CByteArray @env0:gcMalloc: size.
	address := CByteArray @env0:gcMalloc: 128.
	length := CByteArray @env0:gcMalloc: 4.
	flags := someFlags @env0:bitOr: (os ___isDarwin ifTrue: [128] ifFalse: [64]).
	ms := self @env0:___timeoutMs.
	"Ready, then read; ready again if the read finds nothing after all."
	[ms @env0:isNil
		ifTrue: [
			[(sock @env0:readWillNotBlockWithin: 0) == true] @env0:whileFalse: [
				PyProcessSignals @env0:isActive
					ifTrue: [PyProcessSignals @env0:___socket___: sock readableWithin: 1000]
					ifFalse: [sock @env0:_waitForReadReady]]]
		ifFalse: [
			(PyProcessSignals @env0:___socket___: sock readableWithin: ms) == true ifFalse: [
				^ self ___notReadyNow___]].
	 n := datagram
		ifTrue: [
			length @env0:uint32At: 0 put: 128.
			(os instance) ___libc: #recvfrom
				with: { sock @env0:id . buffer . size . flags . address . length }
				ifFail: [:errno | self ___peekFailed___: errno]]
		ifFalse: [
			(os instance) ___libc: #recv
				with: { sock @env0:id . buffer . size . flags }
				ifFail: [:errno | self ___peekFailed___: errno]].
	 n @env0:isNil] @env0:whileTrue.
	^ {
		n @env0:= 0
			ifTrue: [ByteArray @env0:new]
			ifFalse: [buffer @env0:byteArrayFrom: 0 numBytes: n] .
		datagram
			ifTrue: [self ___senderIn___: address size: (length @env0:uint32At: 0)]
			ifFalse: [None] }

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___resolvedConnectCode___: sock on: host port: port timeoutMs: ms [
	"CPython's errno for a blocking connect that was WAITED for and did not
	succeed.  Shared by connect, which raises it, and connect_ex, which answers it.

	The fallback's EINPROGRESS cannot stand here: this connect was waited for.
	With a TIMEOUT that expired it is CPython's SOCK_TIMEOUT_ERR, EWOULDBLOCK
	(test_ssl test_timeout_connect_ex; 35 is Grail's errno.EWOULDBLOCK, as for
	___notReadyNow___).  With no timeout the wait ran until the connect
	resolved, so it FAILED: Linux reports a refused socket writable, which the
	fallback reads as still going (test_ssl test_connect_ex_error)."

	| code |
	code := self ___connectCodeFallback___: sock on: host port: port.
	^ code @env0:= (self ___errno: 'EINPROGRESS')
		ifTrue: [self ___errno: (ms @env0:notNil ifTrue: ['EWOULDBLOCK'] ifFalse: ['ECONNREFUSED'])]
		ifFalse: [code]

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___sendEmptyDatagram___: flags to: address [
	"Send a datagram that carries no bytes, answering 0: to address, a (host,
	port) as ___socketSendto___:_:_: is given it, or to the connected peer
	when address is nil.  An empty datagram is a datagram, and its receiver
	reads b''; GsSocket cannot send one -- write:from: has nothing to write and
	the UDP primitive fails -- so the C library's sendto() does, on the
	descriptor (#3233).

	MSG_DONTWAIT (64 on Linux, 128 on Darwin) keeps the call from blocking the
	gem: with no room the wait is for writability, with the socket's timeout,
	as ___socketSend___:_: waits.  Of the caller's flags only MSG_DONTWAIT is
	acted on, as for any send."

	| sock to buffer raw length callFlags ms deadline left n |
	sock := self @env0:___ensureOpen.
	address @env0:isNil
		ifTrue: [to := nil. length := 0]
		ifFalse: [
			raw := PyRawSocket ___socketArgs___: #datagram_address with: {
				self . address @env0:at: 1 . address @env0:at: 2 }.
			length := raw @env0:size.
			to := CByteArray @env0:withAll: raw nullTerminate: false].
	buffer := CByteArray @env0:gcMalloc: 1.
	callFlags := os ___isDarwin ifTrue: [128] ifFalse: [64].
	ms := ((self ___isNonBlocking___) or: [self ___dontWait___: flags])
		ifTrue: [0]
		ifFalse: [self @env0:___timeoutMs].
	ms @env0:isNil ifFalse: [
		deadline := Time @env0:millisecondClockValue @env0:+ ms].
	[n := (os instance) ___libc: #sendto
		with: { sock @env0:id . buffer . 0 . callFlags . to . length }
		ifFail: [:errno |
			((errno @env0:= (self ___errno: 'EAGAIN'))
				or: [errno @env0:= (self ___errno: 'EINTR')]) ifFalse: [
					^ self ___raiseErrno___: errno].
			nil].
	 n @env0:isNil] @env0:whileTrue: [
		ms == 0 ifTrue: [^ self ___raiseErrno: 'EAGAIN' as: BlockingIOError].
		left := ms @env0:isNil
			ifTrue: [1000]
			ifFalse: [(deadline @env0:- Time @env0:millisecondClockValue) @env0:max: 0].
		(ms @env0:notNil and: [left @env0:= 0]) ifTrue: [
			^ TimeoutError ___signal___: 'timed out'].
		PyProcessSignals @env0:___socket___: sock writableWithin: left].
	^ n

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___senderIn___: aCByteArray size: size [
	"(host, port) of a datagram's sender, from the struct sockaddr recvfrom()
	filled in.  An IPv4 one is read here: the port at 2 and the address at 4,
	both in network order, on Darwin and Linux both."

	| at host |
	(sockFamily @env0:isNil or: [sockFamily @env0:= 2]) ifFalse: [
		^ PyRawSocket ___socketArgs___: #peeked_address with: {
			aCByteArray @env0:byteArrayFrom: 0 numBytes: size }].
	at := [:i | aCByteArray @env0:uint8At: i].
	host := (at @env0:value: 4) @env0:asString.
	5 @env0:to: 7 do: [:i |
		host := (host @env0:, '.') @env0:, (at @env0:value: i) @env0:asString].
	^ tuple @env0:withAll: {
		host .
		((at @env0:value: 2) @env0:* 256) @env0:+ (at @env0:value: 3) }

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___setLinger___: value on: sock [
	"SO_LINGER, which GsSocket has no named option for (``option: 'LINGER'''
	is ArgumentError 2291), so it goes to libc's setsockopt on the socket's
	own fd, with THIS platform's constants rather than Grail's Linux ones
	(design note 1).  Ignoring it, as an unknown option is ignored, made
	``struct.pack('ii', 1, 0)'' -- the abortive close -- a no-op: close()
	sent a FIN instead of a RST, and test_ssl's TestPreHandshakeClose then
	saw a peer that still read as connected and handshook with plaintext.
	The value is the packed ``struct linger'' (or an int, which the kernel
	judges, as CPython passes it through)."

	| bytes buf errno result |
	bytes := (value @env0:isKindOf: Integer)
		ifTrue: [ | ba |
			ba := ByteArray @env0:new: 4.
			1 @env0:to: 4 do: [:i |
				ba @env0:at: i put: ((value @env0:bitShift: (i @env0:- 1) @env0:* -8) @env0:bitAnd: 255)].
			ba]
		ifFalse: [
			(value @env0:isKindOf: ByteArray) ifFalse: [
				^ TypeError ___signal___: 'a bytes-like object is required, not '''
					@env0:, value ___pyDnuTypeName___ @env0:, ''''].
			value].
	buf := CByteArray @env0:withAll: bytes nullTerminate: false.
	errno := Array @env0:new: 1.
	result := PyRawSocket ___setsockoptCallout___
		@env0:callWith: {
			sock @env0:id.
			os ___isDarwin ifTrue: [16rFFFF] ifFalse: [1].
			os ___isDarwin ifTrue: [16r80] ifFalse: [13].
			buf.
			bytes @env0:size }
		errno: errno.
	result @env0:= -1 ifTrue: [
		^ OSError ___signalNew___: {
			errno @env0:at: 1.
			os ___strerrorCallout @env0:callWith: { errno @env0:at: 1 } } kw: nil].
	^ None

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___socketGetsockopt___: level _: optname [
	| sock entry raw |
	sock := self @env0:___ensureOpen.
	entry := PyRawSocket @env0:___gsOptionFor: level opt: optname.
	entry @env0:isNil ifTrue: [
		^ OSError ___signal___: '[Errno 92] Protocol not available'].
	raw := sock @env0:option: (entry @env0:at: 1).
	raw @env0:isNil ifTrue: [^ 0].
	(entry @env0:at: 2) @env0:= #bool ifTrue: [
		^ raw == true ifTrue: [1] ifFalse: [0]].
	^ raw

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___socketListen___: backlog [
	| sock |
	sock := self @env0:___ensureOpen.
	(sock @env0:makeListener: backlog) @env0:isNil ifTrue: [
		^ self @env0:___fail: 'listen failed'].
	^ None

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___socketRecv___: bufsize _: flags [
	"Read up to bufsize bytes.  An empty result is EOF, as in CPython.  With
	MSG_PEEK in flags they stay queued (___peek___:)."

	(self ___peeks___: flags) ifTrue: [
		^ (self ___peekFrom___: bufsize what: 'recv') @env0:at: 1].
	^ self ___recvBytes___: bufsize

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___socketRecvfrom___: bufsize _: flags [
	"``(data, address)''; with MSG_PEEK in flags the data stays queued
	(___peek___:)."

	(self ___peeks___: flags) ifTrue: [
		^ self ___peekFrom___: bufsize what: 'recvfrom'].
	^ self ___recvfromBytes___: bufsize

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___socketRecvfromInto___: buffer _: nbytes _: flags [
	"``(nbytes, address)'', the datagram read into buffer."

	self @env0:___ensureOpen.
	^ self ___readInto___: buffer what: 'recvfrom_into' do: [:window | | want res data |
		want := self ___intoCount___: nbytes for: (window @env0:at: 3) what: 'recvfrom_into'.
		res := (self ___peeks___: flags)
			ifTrue: [self ___peekFrom___: want what: 'recvfrom_into']
			ifFalse: [self ___recvfromBytes___: want].
		data := res @env0:at: 1.
		self ___store___: data in: window.
		tuple @env0:withAll: { data @env0:size . res @env0:at: 2 }]

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___socketRecvInto___: buffer _: nbytes [
	^ self ___socketRecvInto___: buffer _: nbytes _: 0

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___socketRecvInto___: buffer _: nbytes _: flags [
	"Read straight into a bytearray/memoryview, answering the count.  This
	is what makefile()'s buffered reader uses, so it matters for throughput.
	The three-argument form is the one ssl.SSLSocket reaches through
	``super().recv_into(buffer, nbytes, flags)''.  It writes through the
	buffer's window (___readInto___:what:do:), so a memoryview, a slice of one
	or an array.array takes the bytes as a bytearray does (#2829)."

	self @env0:___ensureOpen.
	^ self ___readInto___: buffer what: 'recv_into' do: [:window | | want data |
		want := self ___intoCount___: nbytes for: (window @env0:at: 3) what: 'recv_into'.
		want @env0:= 0
			ifTrue: [0]
			ifFalse: [
				data := (self ___peeks___: flags)
					ifTrue: [(self ___peekFrom___: want what: 'recv_into') @env0:at: 1]
					ifFalse: [self ___recvBytes___: want].
				self ___store___: data in: window.
				data @env0:size]]

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___socketSend___: data _: flags [
	"Write what fits, answering the count -- a short write is legal here.

	A NON-BLOCKING socket whose send buffer is full raises BlockingIOError
	rather than writing nothing: ``send'' returning 0 is indistinguishable from
	a socket that took no bytes for some other reason, and asyncio's sock_sendall
	decides whether to wait for writability from that exception.  The readiness
	probe FAILS OPEN -- if GsSocket cannot answer writeWillNotBlock the write is
	attempted as before -- because refusing a send that would have worked is the
	worse error of the two.

	``sendall'' is deliberately not given the same guard: its loop reports a
	full buffer through GsSocket's own failure path, and a partial ``sendall''
	has no way to report how much it wrote anyway (which is why asyncio uses
	``send'').

	MSG_DONTWAIT in flags makes this one call non-blocking, as it does on
	Linux and Darwin: no room is BlockingIOError(EAGAIN) whatever the socket's
	timeout (___dontWait___:).

	A socket with a TIMEOUT waits up to it for room, raises TimeoutError if
	none came, and then writes what fits, as CPython's sock_send does.  It
	used to take the blocking path below, which writes every byte and waits
	as long as that takes, so against a peer that had stopped reading, send()
	hung for good where CPython raises TimeoutError: test_socket's
	testSendmsgTimeout, and testWithTimeoutTriggeredSend, which ended in the
	reset that came when its peer gave up instead."

	| sock ba n ms deadline left ready |
	sock := self @env0:___ensureOpen.
	(data @env0:size @env0:= 0 and: [self ___isStream___ @env0:not]) ifTrue: [
		^ self ___sendEmptyDatagram___: flags to: nil].
	(self ___isNonBlocking___ or: [self ___dontWait___: flags]) ifTrue: [
		([sock @env0:writeWillNotBlock] @env0:on: Error
			do: [:e | e @env0:return: true]) == false ifTrue: [
				^ self ___raiseErrno: 'EAGAIN' as: BlockingIOError].
		n := self ___writeOnce___: (self @env0:___toByteArray: data) on: sock.
		n @env0:isNil ifTrue: [^ self ___raiseErrno: 'EAGAIN' as: BlockingIOError].
		^ n].
	ba := self @env0:___toByteArray: data.
	ms := self @env0:___timeoutMs.
	ms @env0:isNil ifFalse: [
		ba @env0:isEmpty ifTrue: [^ 0].
		deadline := Time @env0:millisecondClockValue @env0:+ ms.
		[left := (deadline @env0:- Time @env0:millisecondClockValue) @env0:max: 0.
		 ready := PyProcessSignals @env0:___socket___: sock writableWithin: left.
		 ready @env0:isNil ifTrue: [^ self @env0:___fail: 'send failed'].
		 ready == true ifFalse: [^ TimeoutError ___signal___: 'timed out'].
		 (n := self ___writeOnce___: ba on: sock) @env0:isNil]
			@env0:whileTrue: [
				left @env0:= 0 ifTrue: [^ TimeoutError ___signal___: 'timed out']].
		^ n].
	^ self ___writeAll___: ba on: sock

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___socketSendall___: data _: flags [
	"Loop until everything is written; answer None.

	A socket with a TIMEOUT gives the whole call that long, as CPython's
	sendall has since 3.5: it waits for room up to the time that is left,
	writes what fits, and raises TimeoutError when the time runs out before the
	last byte is out.  It used to take the blocking loop below, which waits as
	long as the write takes, so against a peer that had stopped reading,
	sendall hung for good (#3491, test_timeout testSendall)."

	| sock ba size total n ms deadline left ready |
	sock := self @env0:___ensureOpen.
	ba := self @env0:___toByteArray: data.
	size := ba @env0:size.
	"CPython's loop sends before it asks what is left, so on a datagram
	socket sendall(b'') sends the empty datagram."
	(size @env0:= 0 and: [self ___isStream___ @env0:not]) ifTrue: [
		self ___sendEmptyDatagram___: flags to: nil.
		^ None].
	total := 0.
	ms := self @env0:___timeoutMs.
	(ms @env0:notNil and: [self ___isNonBlocking___ @env0:not]) ifTrue: [
		deadline := Time @env0:millisecondClockValue @env0:+ ms.
		[total @env0:< size] @env0:whileTrue: [
			left := (deadline @env0:- Time @env0:millisecondClockValue) @env0:max: 0.
			ready := PyProcessSignals @env0:___socket___: sock writableWithin: left.
			ready @env0:isNil ifTrue: [^ self @env0:___fail: 'sendall failed'].
			ready == true ifFalse: [^ TimeoutError ___signal___: 'timed out'].
			n := self ___writeOnce___: ba from: total @env0:+ 1 on: sock.
			n @env0:isNil
				ifTrue: [left @env0:= 0 ifTrue: [^ TimeoutError ___signal___: 'timed out']]
				ifFalse: [total := total @env0:+ n]].
		^ None].
	self ___writeAll___: ba on: sock.
	^ None

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___socketSendto___: data _: flags _: address [
	"Send one datagram to (host, port), answering the byte count.  On a stream
	socket with no peer it is ENOTCONN, which Darwin answers too -- GsSocket
	instead signals its own error, which no Python handler sees as OSError.

	The arguments are checked before this, by _grail_socket_args.sendto or
	_grail_socket_msg.sendmsg.  A send the OS refuses is OSError with its
	errno, as in CPython (#3205): GsSocket SIGNALS that rather than answering
	nil, and its error is not one a Python handler sees, not even ``except
	BaseException'' -- a datagram to an unreachable host ended the program."

	| sock ba host port sent failure code |
	sock := self @env0:___ensureOpen.
	self ___isStream___ ifTrue: [
		(self ___neverConnected___: sock) ifTrue: [^ self ___notConnected___].
		"A connected stream socket sends to its peer whatever the address says,
		as Linux and Darwin do: so it is a send, with send's timeout.  The UDP
		send below blocks however long the write takes, so against a peer that
		had stopped reading, sendto hung for good (#3491, test_timeout
		testSendto)."
		^ self ___socketSend___: data _: flags].
	ba := self @env0:___toByteArray: data.
	ba @env0:isEmpty ifTrue: [
		^ self ___sendEmptyDatagram___: flags to: address].
	host := (address @env0:at: 1) @env0:asString.
	port := address @env0:at: 2.
	sent := [sock @env0:sendUdp: (self @env0:___toRawString: ba)
			flags: (flags @env0:ifNil: [0])
			toHost: host
			port: port]
		@env0:on: Error do: [:e |
			failure := e @env0:messageText.
			e @env0:return: nil].
	sent @env0:isNil ifTrue: [
		"The UDP send records no lastErrorCode: the errno is only in the
		text, ``sendto failed, errno 65, No route to host''."
		code := self @env0:___errnoIn: failure.
		code @env0:isNil ifTrue: [^ self @env0:___fail: 'sendto failed'].
		^ self ___raiseErrno___: code].
	^ ba @env0:size

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___sockmsg___: aName with: anArray [
	"_grail_socket_msg's aName applied to this socket and anArray.  sendmsg,
	recvmsg and recvmsg_into check their arguments there, as
	Modules/socketmodule.c does, and come back here for the I/O through
	___msgSend___:_:_: and ___msgRecv___:_:."

	^ ((importlib ___runtimeModule___: '_grail_socket_msg') ___pyAttrLoad___: aName)
		___pyCallValue___: ({ self } @env0:, anArray) kw: nil

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___store___: someBytes in: aWindow [
	"Write someBytes over the start of aWindow, the { target. byte offset.
	byte length } ___readInto___:what:do: answered, in bulk: into the bytes
	themselves, or through a 'B' view where they are not a ByteArray
	(memoryview >> ___writableWindowIfNone: says when)."

	| offset |
	someBytes @env0:isEmpty ifTrue: [^ self].
	offset := aWindow @env0:at: 2.
	(aWindow @env0:at: 1)
		@env0:replaceFrom: offset @env0:+ 1
		to: offset @env0:+ someBytes @env0:size
		with: someBytes
		startingAt: 1

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___writeAll___: ba on: sock [
	"Write every byte of ba, waiting for room as long as it takes, and answer how
	many that is.  The main thread of a program writes what fits and waits for
	room itself: GsSocket >> write:from:startingAt: does not end, or let a
	handler of Python's run, before the last byte is out, and a peer that has
	stopped reading may be waiting for just that handler.

	It writes first and then waits, as CPython does: for a socket with no peer
	the write fails, and on Darwin the wait would not end."

	| size total n |
	size := ba @env0:size.
	PyProcessSignals @env0:___waitsInSlices___ ifFalse: [
		n := sock @env0:write: size from: ba.
		n @env0:isNil ifTrue: [^ self @env0:___fail: 'send failed'].
		^ n].
	total := 0.
	[total @env0:< size] @env0:whileTrue: [
		n := self ___writeOnce___: ba from: total @env0:+ 1 on: sock.
		n == nil
			ifTrue: [PyProcessSignals @env0:___socket___: sock writableWithin: -1]
			ifFalse: [total := total @env0:+ n]].
	^ total

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___writeOnce___: ba from: start on: sock [
	"ONE write of what fits of ba from index start on, answering the count,
	or nil if the socket took nothing (EAGAIN).  GsSocket >> write:from: loops
	until every byte is out and suspends the green thread between tries, so a
	non-blocking send of 8K into a buffer with 1K of room blocked -- and with a
	peer that was not reading, it blocked for good (test_ssl
	test_nonblocking_send).  The primitive answers the count written, true for
	EINTR (retry), nil for an error, and anything else for EAGAIN."

	| n |
	start @env0:> ba @env0:size ifTrue: [^ 0].
	[n := sock @env0:_write: ba startingAt: start ofSize: ba @env0:size @env0:- start @env0:+ 1.
	 n == true] @env0:whileTrue.
	n @env0:isNil ifTrue: [^ self @env0:___fail: 'send failed'].
	(n @env0:isKindOf: SmallInteger) ifFalse: [^ nil].
	^ n

]

{ #category : 'Grail-Private' }
PyRawSocket >> ___writeOnce___: ba on: sock [
	"___writeOnce___:from:on: from the first byte."

	^ self ___writeOnce___: ba from: 1 on: sock

]

{ #category : 'Grail-Constructors' }
PyRawSocket >> __init__ [
	^ self __init__: 2 _: 1 _: 0

]

{ #category : 'Grail-Constructors' }
PyRawSocket >> __init__: family [
	^ self __init__: family _: 1 _: 0

]

{ #category : 'Grail-Constructors' }
PyRawSocket >> __init__: family _: type [
	^ self __init__: family _: type _: 0

]

{ #category : 'Grail-Constructors' }
PyRawSocket >> __init__: family _: type _: proto [
	"``_socket.socket(family, type, proto)'' -- make the underlying GsSocket.
	Family and type actually steer the choice here (TCP/UDP x IPv4/IPv6),
	unlike the older socket module, which was TCP/IPv4 only and ignored both."

	| fam typ prot sock inet6 checked nonblocking |
	fam := family @env0:isNil ifTrue: [2] ifFalse: [family].
	typ := type @env0:isNil ifTrue: [1] ifFalse: [type].
	prot := proto @env0:isNil ifTrue: [0] ifFalse: [proto].
	inet6 := PyRawSocket ___afInet6___.
	nonblocking := false.
	"The usual socket -- AF_INET or AF_INET6, TCP or UDP, protocol 0 or its
	own -- is made as it is.  Anything else is judged as CPython's socket()
	judges it (_grail_socket_args.socket_args): the three converted as C
	ints, -1 the default, and the platform's errno for a socket GsSocket
	cannot make.  A float was taken as it was (type 1.0), and an unknown
	family was a message that read [Errno 97], Linux's number, everywhere,
	with errno None."
	((fam == 2 or: [fam == inet6])
		and: [(typ == 1 or: [typ == 2])
		and: [prot == 0 or: [prot == (typ == 1 ifTrue: [6] ifFalse: [17])]]])
			ifFalse: [
				checked := PyRawSocket ___socketArgs___: #socket_args
					with: { fam . typ . prot . inet6 }.
				fam := checked @env0:at: 1.
				typ := checked @env0:at: 2.
				prot := checked @env0:at: 3.
				nonblocking := (checked @env0:at: 4) == true].
	sock := typ @env0:= 2
		ifTrue: [fam @env0:= inet6
			ifTrue: [GsSocket @env0:newUdpIpv6]
			ifFalse: [GsSocket @env0:newUdp]]
		ifFalse: [fam @env0:= inet6
			ifTrue: [GsSocket @env0:newIpv6]
			ifFalse: [GsSocket @env0:new]].
	sock @env0:isNil ifTrue: [^ OSError ___signal___: 'socket() failed'].
	self @env0:___setSock: sock family: fam type: typ proto: prot.
	"Linux's SOCK_NONBLOCK in the type: a socket that starts non-blocking."
	nonblocking ifTrue: [self settimeout: 0].
	^ None

]

{ #category : 'Grail-Introspection' }
PyRawSocket >> __repr__ [
	"sock_repr: ``<socket object, fd=N, family=F, type=T, proto=P>'', the fd
	-1 once closed.  socket.socket has its own __repr__, which every socket
	Python code makes inherits; this is what a bare _socket.socket shows
	(test_csocket_repr)."

	^ '<socket object, fd=' @env0:, self fileno @env0:printString
		@env0:, ', family=' @env0:, self family @env0:printString
		@env0:, ', type=' @env0:, self type @env0:printString
		@env0:, ', proto=' @env0:, self proto @env0:printString
		@env0:, '>'

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> _accept [
	"CPython's ``_socket.socket._accept()'' -- answers ``(fd, addr)'', NOT a
	socket object.  socket.py then rebuilds a socket from the fd, which is
	why the accepted GsSocket has to be findable again by descriptor; see
	design note 2."

	| sock conn ms fd |
	sock := self @env0:___ensureOpen.
	ms := self @env0:___timeoutMs.
	ms @env0:notNil ifTrue: [
		(PyProcessSignals @env0:___socket___: sock readableWithin: ms) == true ifFalse: [
			^ self ___notReadyNow___]].
	ms @env0:isNil ifTrue: [PyProcessSignals @env0:___awaitReadable___: sock].
	conn := sock @env0:accept.
	conn @env0:isNil ifTrue: [^ self @env0:___fail: 'accept failed'].
	"Keep the fd alive past this GsSocket's own GC: socket.py will adopt it."
	[conn @env0:setCloseOnGc: false] @env0:on: Error do: [:e | e @env0:return: nil].
	fd := PyRawSocket @env0:___registerFd___: conn.
	"An accepted connection HAD a peer, even if it resets before socket.py
	adopts the fd (see ___peeredGsSockets___)."
	PyRawSocket @env0:___peeredGsSockets___ @env0:add: conn.
	^ tuple @env0:withAll: { fd . tuple @env0:withAll: { (conn @env0:peerAddress @env0:ifNil: ['']) .
			(conn @env0:peerPort @env0:ifNil: [0]) } }

]

{ #category : 'Grail-Readiness' }
PyRawSocket >> _readableNow [
	"True if a read or accept would not block right now -- data pending, or on
	a listening socket a connection waiting.  select.py uses the presence of
	this method as the marker for ``this object IS a socket''."

	^ (self @env0:___ensureOpen) @env0:readWillNotBlock

]

{ #category : 'Grail-Readiness' }
PyRawSocket >> _readableWithin: ms [
	"Block up to ``ms'' milliseconds (negative = forever) waiting for the
	socket to become readable; answer whether it did.  Suspends the GsProcess
	while waiting, so other green threads run."

	^ PyProcessSignals @env0:___socket___: self @env0:___ensureOpen readableWithin: ms

]

{ #category : 'Grail-TLS' }
PyRawSocket >> _sslCipherName [
	"The negotiated cipher description string, empty if not yet connected."

	^ (self @env0:___ensureOpen) @env0:fetchCipherDescription

]

{ #category : 'Grail-TLS' }
PyRawSocket >> _sslLastVerifyError [
	"OpenSSL's last client-side certificate verification error, or an empty
	string when there is none.  Turns a failed handshake into
	ssl.SSLCertVerificationError."

	| err |
	err := [GsSecureSocket @env0:fetchLastCertificateVerificationErrorForClient]
		@env0:on: Error do: [:e | e @env0:return: nil].
	^ err @env0:isNil ifTrue: [''] ifFalse: [err @env0:asString]

]

{ #category : 'Grail-TLS' }
PyRawSocket >> _sslSecureAccept [
	"Run the server-side TLS handshake (suspends the GsProcess while waiting,
	so a peer in another green thread can drive its half)."

	(self @env0:___ensureOpen) @env0:secureAccept.
	^ None

]

{ #category : 'Grail-TLS' }
PyRawSocket >> _sslSecureConnect [
	"Run the client-side TLS handshake (suspends while waiting).

	GsSecureSocket signals a Smalltalk Error on a failed handshake -- an
	untrusted, expired or mismatched peer certificate being the common case.
	A raw Smalltalk Error is not catchable from Python, so it would abort the
	program instead of raising; convert it to OSError, which ssl.py re-raises
	as SSLCertVerificationError / SSLError."

	[(self @env0:___ensureOpen) @env0:secureConnect]
		@env0:on: Error
		do: [:e |
			OSError @env1:___signal___:
				(e @env0:messageText @env0:ifNil: ['TLS handshake failed']) @env0:asString].
	^ None

]

{ #category : 'Grail-TLS' }
PyRawSocket >> _sslServerName [
	"The server name (SNI) the handshake carried: on a SERVER endpoint, the
	name the client asked for; None when it sent none.  ssl.py hands it to
	SSLContext.sni_callback, as CPython does (test_urllib2_localnet
	test_https_sni)."

	| name |
	name := [(self @env0:___ensureOpen) @env0:getServerNameIndication]
		@env0:on: Error do: [:e | e @env0:return: nil].
	(name == nil @env0:or: [name @env0:isEmpty]) ifTrue: [^ None].
	^ name @env0:asString

]

{ #category : 'Grail-TLS' }
PyRawSocket >> _sslUseCADirectory: path [
	"Verify peer certificates against the OpenSSL hash directory ``path''."

	GsSecureSocket @env0:useCACertificateDirectoryForClients: path @env0:asString.
	^ None

]

{ #category : 'Grail-TLS' }
PyRawSocket >> _sslUseCAFile: path [
	"Verify peer certificates against the PEM bundle at ``path''."

	GsSecureSocket @env0:useCACertificateFileForClients: path @env0:asString.
	^ None

]

{ #category : 'Grail-TLS' }
PyRawSocket >> _sslVersionName [
	"The negotiated TLS protocol version (e.g. ``TLSv1.3'')."

	^ (self @env0:___ensureOpen) @env0:tlsActualVersion @env0:asString

]

{ #category : 'Grail-TLS' }
PyRawSocket >> _sslWrapClientSNI: host _: doVerify [
	"Hand this socket's live TCP connection to a new TLS *client* endpoint.
	``host'' (empty = none) sets the SNI name and, when verifying, the expected
	peer name.  Call ``_sslSecureConnect'' next."

	| sock sec hostStr hasHost |
	sock := self @env0:___ensureOpen.
	sec := GsSecureSocket @env0:newClientFromGsSocket: sock.
	gsSocket := sec.
	PyRawSocket @env0:___registerFd___: sec.
	hostStr := host @env0:asString.
	hasHost := hostStr @env0:isEmpty @env0:not.
	hasHost ifTrue: [sec @env0:setServerNameIndication: hostStr].
	"@env1: on the truthiness send, NOT @env0:.  ``___isTruthy___'' is an env-1
	method, and ssl.py hands a Python bool here -- which in Grail IS a plain
	Smalltalk Boolean, a class with no env-0 ___isTruthy___ at all.  So the
	env-0 spelling raised an uncatchable ``a Boolean does not understand
	#___isTruthy___'' the moment any client wrapped a socket, and the visible
	symptom was on the OTHER side of the connection: the server sat in
	secureAccept until it reported ``secure accept timed out'', because the
	client died before sending a ClientHello.  Kept as a truthiness test rather
	than the plain ifTrue:ifFalse: this replaced, so a caller passing something
	other than a bool still gets Python semantics."
	(doVerify @env1:___isTruthy___)
		ifTrue: [sec @env0:enableCertificateVerification]
		ifFalse: [sec @env0:disableCertificateVerification].
	((doVerify @env1:___isTruthy___) @env0:and: [hasHost])
		ifTrue: [sec @env0:addExpectedHost: hostStr].
	^ None

]

{ #category : 'Grail-TLS' }
PyRawSocket >> _sslWrapServerCert: certFile _: keyFile _: pw [
	"Hand this socket's live TCP connection to a new TLS *server* endpoint and
	load the PEM certificate + private key (``pw'' empty = no passphrase).
	Call ``_sslSecureAccept'' next to run the handshake."

	| sock sec pwArg |
	sock := self @env0:___ensureOpen.
	sec := GsSecureSocket @env0:newServerFromGsSocket: sock.
	gsSocket := sec.
	"The fd map keys on the descriptor and the secure socket carries the same
	one, so re-register: the entry must point at the object that now owns the
	descriptor, not at the plain GsSocket we just handed over."
	PyRawSocket @env0:___registerFd___: sec.
	pwArg := pw @env0:asString.
	pwArg @env0:isEmpty ifTrue: [pwArg := nil].
	sec @env0:disableCertificateVerification.
	sec @env0:useCertificateFile: certFile @env0:asString
		withPrivateKeyFile: keyFile @env0:asString
		privateKeyPassphrase: pwArg.
	^ None

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> bind: address [
	"``s.bind((host, port))''.  An empty host means INADDR_ANY.  The address
	is checked first, as CPython's getsockaddrarg() does (___socketArgs___:):
	a port out of range was a Smalltalk OutOfRange no handler caught.

	The C library's bind() does it, on the GsSocket's descriptor, because
	GsSocket's bindTo:toAddress: also turns SO_REUSEADDR on.  On Linux two
	sockets that both have it on can share a UDP port, so a port in use was
	not refused (#4051).

	An IPv6 socket is given the address GsSocket looks up, as its connect is:
	GsSocket makes ::1 the IPv4 127.0.0.1, and a server bound to the real ::1
	waited for a client that had gone to the other."

	| pair sock host raw |
	pair := PyRawSocket ___socketArgs___: #sockaddr with: { self . address . 'bind' }.
	sock := self @env0:___ensureOpen.
	host := pair @env0:at: 1.
	(sockFamily @env0:isNil or: [sockFamily @env0:= 2 or: [host @env0:isEmpty]])
		ifFalse: [
			"A name it cannot look up is left for datagram_address() to refuse."
			host := [GsSocket @env0:getHostAddressByName: host @env0:asString]
				@env0:on: Error do: [:e | e @env0:return: host]].
	raw := PyRawSocket ___socketArgs___: #datagram_address with: {
		self . host . pair @env0:at: 2 }.
	(os instance) ___libc: #bind
		with: { sock @env0:id .
			CByteArray @env0:withAll: raw nullTerminate: false .
			raw @env0:size }
		ifFail: [:errno | ^ self ___raiseErrno___: errno].
	^ None

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> close [
	"Release the descriptor.  Idempotent, like CPython's.

	A descriptor someone else closed -- another socket object that adopted it
	(socket(fileno=...)), or _socket.close(fd) -- fails as close(2) does
	there: OSError(EBADF), once, and the socket is closed after it either way
	(testCloseException).  GsSocket closes only when asked: a refused
	connect, a failed bind or a peer's reset all leave it active."

	| fd |
	gsSocket @env0:notNil ifTrue: [
		gsSocket @env0:isActive ifFalse: [
			gsSocket := nil.
			sockClosed := true.
			^ self ___raiseErrno___: 9].
		fd := gsSocket @env0:id.
		[gsSocket @env0:close] @env0:on: Error do: [:e | e @env0:return: nil].
		PyRawSocket @env0:___forgetFd___: fd.
		gsSocket := nil].
	sockClosed := true.
	^ None

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> connect_ex: address [
	"Like connect(), but ANSWER the errno instead of raising -- 0 on success.
	This is the form socketserver and port scanners use.

	It is built on the same classifier as connect rather than on catching what
	connect raises.  The catching version did not work: measured, a blocking
	connect_ex to a closed port RAISED ``OSError: connect failed'' instead of
	answering 61, so the one contract this method has -- never raise -- was not
	being kept.  Reading the errno from the classifier keeps connect and
	connect_ex from disagreeing about what happened, which is the other thing
	that went wrong.

	The outer handler stays as a backstop for the errors the classifier does not
	speak for at all (a bad address, a closed socket), where CPython also raises
	rather than answering a code."

	| sock pair host port |
	pair := PyRawSocket ___socketArgs___: #sockaddr with: { self . address . 'connect_ex' }.
	sock := self @env0:___ensureOpen.
	host := pair @env0:at: 1.
	port := pair @env0:at: 2.
	self ___isNonBlocking___ ifTrue: [
		^ self ___connectCode___: sock on: host port: port].

	"Blocking: connectTo: has already done the waiting, so a false answer means
	the connect RESOLVED -- and then the readiness probe says how.  NOT
	___connectCode___ here: that re-issues the connect, and re-issuing one on a
	socket whose connect has already failed answers EINVAL rather than the
	original error (measured: 22 instead of 61)."
	^ [ | ms ok |
		ms := self @env0:___timeoutMs.
		ok := ms @env0:isNil
			ifTrue: [sock @env0:connectTo: port on: host]
			ifFalse: [sock @env0:connectTo: port on: host timeoutMs: ms].
		ok == true
			ifTrue: [self ___notePeer___. 0]
			ifFalse: [self ___resolvedConnectCode___: sock on: host port: port timeoutMs: ms] ]
		@env0:on: Error
		do: [:e | | code |
			code := [gsSocket @env0:isNil ifTrue: [nil] ifFalse: [gsSocket @env0:lastErrorCode]]
				@env0:on: Error do: [:e2 | e2 @env0:return: nil].
			e @env0:return: (code @env0:ifNil: [111])]

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> connect: address [
	| sock pair host port ms ok |
	pair := PyRawSocket ___socketArgs___: #sockaddr with: { self . address . 'connect' }.
	sock := self @env0:___ensureOpen.
	host := pair @env0:at: 1.
	port := pair @env0:at: 2.
	self ___isNonBlocking___ ifTrue: [
		^ self ___raiseConnectCode___:
			(self ___connectCode___: sock on: host port: port)].
	ms := self @env0:___timeoutMs.
	ok := ms @env0:isNil
		ifTrue: [sock @env0:connectTo: port on: host]
		ifFalse: [sock @env0:connectTo: port on: host timeoutMs: ms].
	ok == true ifFalse: [ | code |
		(ms @env0:notNil @env0:and: [ok @env0:isNil]) ifTrue: [
			^ TimeoutError ___signal___: 'timed out'].
		"Raised as the errno connect_ex answers for the same failure, so the two
		cannot disagree: a refused connect is ConnectionRefusedError [Errno 61],
		as in CPython.  It was a bare ``OSError: connect failed: getpeername(15)
		failed with Invalid argument'', GemStone's own wording for how it found
		out -- which no ``except ConnectionRefusedError'' could catch."
		code := self ___resolvedConnectCode___: sock on: host port: port timeoutMs: ms.
		"A connect still in progress when the timeout ran out is the
		EWOULDBLOCK connect_ex answers, and for connect it is TimeoutError, as
		CPython's sock_connect raises.  It was BlockingIOError [Errno 35]
		(#3491, test_timeout testConnectTimeout)."
		(ms @env0:notNil @env0:and: [code @env0:= (self ___errno: 'EWOULDBLOCK')]) ifTrue: [
			^ TimeoutError ___signal___: 'timed out'].
		^ self ___raiseConnectCode___: code].
	self ___notePeer___.
	^ None

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> detach [
	"Give up ownership of the descriptor WITHOUT closing it, answering the
	fd (CPython's socket.detach()).  The GsSocket stays in the registry so
	whoever adopts the fd through socket(fileno=...) still finds it."

	| fd |
	fd := self fileno.
	gsSocket @env0:notNil ifTrue: [
		[gsSocket @env0:setCloseOnGc: false]
			@env0:on: Error do: [:e | e @env0:return: nil].
		hadPeer == true ifTrue: [
			PyRawSocket @env0:___peeredGsSockets___ @env0:add: gsSocket]].
	gsSocket := nil.
	sockClosed := true.
	^ fd

]

{ #category : 'Grail-Queries' }
PyRawSocket >> family [
	^ sockFamily @env0:ifNil: [2]

]

{ #category : 'Grail-Queries' }
PyRawSocket >> fileno [
	"The file descriptor, or -1 once closed -- CPython's convention."

	(sockClosed == true @env0:or: [gsSocket @env0:isNil]) ifTrue: [^ -1].
	^ gsSocket @env0:id @env0:ifNil: [-1]

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> getblocking [
	"True unless the socket is in the non-blocking (timeout == 0) state."

	^ (timeoutSecs @env0:notNil @env0:and: [timeoutSecs @env0:= 0]) @env0:not

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> getpeername [
	"The peer's address, or CPython's ENOTCONN when there is none.  It
	answered ``('', 0)'' for an unconnected socket, which is how ssl.py tells
	a LISTENER from a connection: SSLSocket._create asks getpeername() and
	only an OSError(ENOTCONN) means ``not connected, do not handshake''."

	| sock code |
	sock := self @env0:___ensureOpen.
	code := self ___noPeerErrno___: sock.
	code @env0:notNil ifTrue: [
		code @env0:= (self ___errno: 'ENOTCONN') ifTrue: [^ self ___notConnected___].
		^ OSError ___signalNew___: { code . (sock @env0:lastErrorString) @env0:asString } kw: nil].
	^ tuple @env0:withAll: { (sock @env0:peerAddress @env0:ifNil: ['']) @env0:asString .
		(sock @env0:peerPort @env0:ifNil: [0]) }

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> getsockname [
	| sock |
	sock := self @env0:___ensureOpen.
	"A TUPLE, as in CPython: ``s.getsockname() == ('127.0.0.1', port)''."
	^ tuple @env0:withAll: { (sock @env0:address @env0:ifNil: ['0.0.0.0']) @env0:asString .
		(sock @env0:port @env0:ifNil: [0]) }

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> getsockopt: level _: optname [

	^ self ___socketGetsockopt___: level _: optname

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> getsockopt: level _: optname _: buflen [
	"The buffer form returns bytes; only the int options are meaningful here."

	| v ba |
	v := self ___socketGetsockopt___: level _: optname.
	ba := ByteArray @env0:new: buflen.
	1 @env0:to: (buflen @env0:min: 4) do: [:i |
		ba @env0:at: i put: ((v @env0:bitShift: (i @env0:- 1) @env0:* -8) @env0:bitAnd: 255)].
	^ ba

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> gettimeout [
	^ timeoutSecs @env0:ifNil: [None]

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> listen [
	^ self ___socketListen___: 128

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> listen: backlog [
	"A negative backlog is 0, as in CPython; GsSocket refused it with an
	ArgumentError no Python handler caught."

	^ self ___socketListen___:
		(PyRawSocket ___socketArgs___: #backlog with: { backlog })

]

{ #category : 'Grail-Queries' }
PyRawSocket >> proto [
	^ sockProto @env0:ifNil: [0]

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> recv_into: buffer [
	^ self ___socketRecvInto___: buffer _: 0

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> recv_into: buffer _: nbytes [

	^ self ___socketRecvInto___: buffer _: nbytes

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> recv_into: buffer _: nbytes _: flags [

	^ self ___socketRecvInto___: buffer _: nbytes _: flags

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> recv: bufsize [
	^ self ___socketRecv___: bufsize _: 0

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> recv: bufsize _: flags [

	^ self ___socketRecv___: bufsize _: flags

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> recvfrom_into: buffer [
	^ self ___socketRecvfromInto___: buffer _: 0 _: 0

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> recvfrom_into: buffer _: nbytes [
	^ self ___socketRecvfromInto___: buffer _: nbytes _: 0

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> recvfrom_into: buffer _: nbytes _: flags [

	^ self ___socketRecvfromInto___: buffer _: nbytes _: flags

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> recvfrom: bufsize [
	^ self ___socketRecvfrom___: bufsize _: 0

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> recvfrom: bufsize _: flags [

	^ self ___socketRecvfrom___: bufsize _: flags

]


{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> recvmsg_into: buffers [
	"``recvmsg_into(buffers[, ancbufsize[, flags]])'' -- (nbytes, ancdata,
	msg_flags, address), scattering what recvmsg would answer over the
	writable buffers in turn."

	^ self ___sockmsg___: #recvmsg_into with: { buffers }

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> recvmsg_into: buffers _: ancbufsize [
	^ self ___sockmsg___: #recvmsg_into with: { buffers . ancbufsize }

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> recvmsg_into: buffers _: ancbufsize _: flags [
	^ self ___sockmsg___: #recvmsg_into with: { buffers . ancbufsize . flags }

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> recvmsg: bufsize [
	"``recvmsg(bufsize[, ancbufsize[, flags]])'' -- (data, ancdata, msg_flags,
	address).  No ancillary data is ever received: see _grail_socket_msg,
	which checks the arguments, and ___msgRecv___:_:, which reads."

	^ self ___sockmsg___: #recvmsg with: { bufsize }

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> recvmsg: bufsize _: ancbufsize [
	^ self ___sockmsg___: #recvmsg with: { bufsize . ancbufsize }

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> recvmsg: bufsize _: ancbufsize _: flags [
	^ self ___sockmsg___: #recvmsg with: { bufsize . ancbufsize . flags }

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> send: data [
	^ self ___socketSend___: (self ___bytesLike___: data) _: 0

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> send: data _: flags [

	^ self ___socketSend___: (self ___bytesLike___: data) _: flags

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> sendall: data [
	^ self ___socketSendall___: (self ___bytesLike___: data) _: 0

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> sendall: data _: flags [

	^ self ___socketSendall___: (self ___bytesLike___: data) _: flags

]


{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> sendmsg: buffers [
	"``sendmsg(buffers[, ancdata[, flags[, address]]])'' -- a gather write,
	answering the bytes sent.  Ancillary data is refused once checked: see
	_grail_socket_msg, which gathers the buffers, and ___msgSend___:_:_:,
	which sends them."

	^ self ___sockmsg___: #sendmsg with: { buffers }

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> sendmsg: buffers _: ancdata [
	^ self ___sockmsg___: #sendmsg with: { buffers . ancdata }

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> sendmsg: buffers _: ancdata _: flags [
	^ self ___sockmsg___: #sendmsg with: { buffers . ancdata . flags }

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> sendmsg: buffers _: ancdata _: flags _: address [
	^ self ___sockmsg___: #sendmsg with: { buffers . ancdata . flags . address }

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> sendto: data _: address [
	^ PyRawSocket ___socketArgs___: #sendto with: { self . data . address }

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> sendto: data _: flags _: address [

	^ PyRawSocket ___socketArgs___: #sendto with: { self . data . flags . address }

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> setblocking: flag [
	"setblocking(False) is settimeout(0); setblocking(True) is settimeout(None)."

	(flag @env0:= false @env0:or: [flag @env0:= 0])
		ifTrue: [^ self settimeout: 0].
	^ self settimeout: None

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> setsockopt: level _: optname _: value [
	"Real setsockopt, mapped onto GsSocket's named options.  An option with
	no GsSocket counterpart is accepted and ignored rather than raised: the
	stdlib sets plenty of tuning options opportunistically, and failing them
	would break callers that CPython does not."

	| sock entry |
	sock := self @env0:___ensureOpen.
	(level @env0:= 1 @env0:and: [optname @env0:= 13]) ifTrue: [
		^ self ___setLinger___: value on: sock].
	entry := PyRawSocket @env0:___gsOptionFor: level opt: optname.
	entry @env0:isNil ifTrue: [^ None].
	(entry @env0:at: 2) @env0:= #bool
		ifTrue: [sock @env0:option: (entry @env0:at: 1)
					put: (value @env0:= 0) @env0:not]
		ifFalse: [sock @env0:option: (entry @env0:at: 1) put: value].
	^ None

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> settimeout: seconds [
	"CPython's three states: None = blocking, 0 = non-blocking, n = timeout.

	THE GsSocket STAYS NON-BLOCKING IN ALL THREE.  Python's ``blocking'' is a
	promise about the CALLER -- recv() does not return until there is data --
	and a non-blocking GsSocket already keeps it: read:into:startingAt:,
	write:from:startingAt: and accept suspend just the calling GsProcess
	(_waitForReadReady / _waitForWriteReady) until the socket is ready.
	``makeBlocking'', which this used to send for None and for a timeout,
	blocks the OS THREAD instead, and every Grail thread is a green thread on
	that one OS thread -- so a blocking recv() stopped the whole gem, and a
	server on another Grail thread could never answer it.  That deadlocked
	any in-process client/server pair on blocking sockets: TwilioClientTestCase
	(PR #741, worked around there) and every TLS handshake through CPython's
	ssl.py, whose SSLSocket calls settimeout(None) on the socket it wraps.
	The timeout state still bounds each wait with readWillNotBlockWithin:."

	"The timeout is recorded BEFORE the socket is asked to change, as
	sock_settimeout does, so on a closed descriptor settimeout() raises EBADF
	and gettimeout() still answers the new value."

	| sock secs |
	(seconds @env0:isNil @env0:or: [seconds @env0:== None]) ifTrue: [
		timeoutSecs := nil.
		sock := self @env0:___ensureOpen.
		sock @env0:makeNonBlocking.
		^ None].
	"CPython stores the timeout as a FLOAT whatever it was given, so
	``settimeout(0); gettimeout()'' answers 0.0 and ``settimeout(1)'' answers
	1.0.  Grail kept the integer, which reads back as a different type than
	CPython reports -- and tests/python/raw_socket.py had pinned the integer as
	though it were the expectation.  The conversion is CPython's, in whole
	nanoseconds, with its ValueError, TypeError and OverflowError: a str was a
	Smalltalk error no Python handler caught."
	secs := PyRawSocket ___socketArgs___: #timeout with: { seconds }.
	timeoutSecs := secs.
	sock := self @env0:___ensureOpen.
	sock @env0:makeNonBlocking.
	^ None

]

{ #category : 'Grail-Socket Protocol' }
PyRawSocket >> shutdown: how [
	"SHUT_RD / SHUT_WR / SHUT_RDWR.  GsSocket has all three directions, so
	unlike the older socket module this does not collapse them into one."

	| sock |
	sock := self @env0:___ensureOpen.
	how @env0:= 0 ifTrue: [sock @env0:shutdownReading. ^ None].
	how @env0:= 1 ifTrue: [sock @env0:shutdownWriting. ^ None].
	sock @env0:shutdownReadingAndWriting.
	^ None

]

{ #category : 'Grail-Queries' }
PyRawSocket >> timeout [
	"The ``timeout'' DATA attribute (CPython 3.7+).  None means blocking."

	^ timeoutSecs @env0:ifNil: [None]

]

{ #category : 'Grail-Queries' }
PyRawSocket >> type [
	^ sockType @env0:ifNil: [1]

]

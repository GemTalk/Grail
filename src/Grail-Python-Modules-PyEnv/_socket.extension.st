Extension { #name : '_socket' }

{ #category : 'Grail-Private' }
_socket class >> ___hostCallouts [
	"The C library's host lookups.  Per session, as ___ifCallouts is, and
	versioned: bump the key when an entry is added or changed.

	gethostbyaddr() is the plain one on both platforms, not glibc's
	gethostbyaddr_r(): its static answer is copied out before anything else
	can call it."

	^ SessionTemps @env0:current
		@env0:at: #'Grail_socket_host_callouts_v1'
		ifAbsentPut: [ | lib d |
			lib := CLibrary @env0:named: os ___libcName.
			d := SymbolKeyValueDictionary @env0:new.
			d @env0:at: #getaddrinfo put: (CCallout @env0:library: lib name: 'getaddrinfo'
				result: #'int32' args: #(#'ptr' #'ptr' #'ptr' #'ptr')).
			d @env0:at: #freeaddrinfo put: (CCallout @env0:library: lib name: 'freeaddrinfo'
				result: #'void' args: #(#'ptr')).
			d @env0:at: #getnameinfo put: (CCallout @env0:library: lib name: 'getnameinfo'
				result: #'int32' args: #(#'ptr' #'uint32' #'ptr' #'uint32' #'ptr' #'uint32' #'int32')).
			d @env0:at: #gethostbyaddr put: (CCallout @env0:library: lib name: 'gethostbyaddr'
				result: #'ptr' args: #(#'ptr' #'uint32' #'int32')).
			#(#'gai_strerror' #'hstrerror') @env0:do: [:each |
				d @env0:at: each put: (CCallout @env0:library: lib name: each
					result: #'char*' args: #(#'int32'))].
			os ___isDarwin
				ifTrue: [d @env0:at: #dlsym put: (CCallout @env0:library: lib name: 'dlsym'
					result: #'ptr' args: #(#'int64' #'const char*'))]
				ifFalse: [d @env0:at: #'__h_errno_location' put: (CCallout @env0:library: lib
					name: '__h_errno_location' result: #'ptr' args: #())].
			d]

]

{ #category : 'Grail-Private' }
_socket class >> ___ifCallouts [
	"The C library's interface-name functions, which GsSocket has no
	counterpart for.  Per session, as os's descriptor callouts are
	(os class >> ___fdCallouts): a CCallout belongs to this gem's process."

	^ SessionTemps @env0:current
		@env0:at: #'Grail_socket_if_callouts_v1'
		ifAbsentPut: [ | lib d |
			lib := CLibrary @env0:named: os ___libcName.
			d := SymbolKeyValueDictionary @env0:new.
			d @env0:at: #if_nameindex put: (CCallout @env0:library: lib name: 'if_nameindex'
				result: #'ptr' args: #()).
			d @env0:at: #if_freenameindex put: (CCallout @env0:library: lib name: 'if_freenameindex'
				result: #'void' args: #(#'ptr')).
			d @env0:at: #if_nametoindex put: (CCallout @env0:library: lib name: 'if_nametoindex'
				result: #'uint32' args: #(#'ptr')).
			d @env0:at: #if_indextoname put: (CCallout @env0:library: lib name: 'if_indextoname'
				result: #'ptr' args: #(#'uint32' #'ptr')).
			d]

]

{ #category : 'Grail-Private' }
_socket >> ___addrinfo___: host _: service _: hints [
	"The C library's getaddrinfo(): a list of (family, type, proto, sockaddr)
	tuples, sockaddr the bytes of the struct.  host and service are ASCII, or
	None; hints is (flags, family, type, proto), the platform's numbers.  A
	failure is a gaierror with the library's own number and text.

	struct addrinfo on a 64-bit platform: four ints, the address length at
	16, ai_next at 40, and ai_addr at 24 on Linux and at 32 on Darwin, which
	has ai_canonname first."

	| callouts text hint result errno code pairs entry next addressAt |
	callouts := self @env0:class ___hostCallouts.
	text := [:x | x == None
		ifTrue: [nil]
		ifFalse: [CByteArray @env0:withAll: x @env0:asString nullTerminate: true]].
	hint := CByteArray @env0:gcMalloc: 48.
	hint @env0:memset: 0 from: 0 to: 47.
	1 @env0:to: 4 do: [:i | hint @env0:int32At: (i @env0:- 1) @env0:* 4 put: (hints @env0:at: i)].
	result := CByteArray @env0:gcMalloc: 8.
	result @env0:memset: 0 from: 0 to: 7.
	errno := Array @env0:new: 1.
	code := (callouts @env0:at: #getaddrinfo)
		@env0:callWith: { text @env0:value: host. text @env0:value: service. hint. result }
		errno: errno.
	code @env0:= 0 ifFalse: [^ self ___signalGai___: code errno: (errno @env0:at: 1)].
	addressAt := os ___isDarwin ifTrue: [32] ifFalse: [24].
	pairs := OrderedCollection @env0:new.
	next := result @env0:uint64At: 0.
	[next @env0:= 0] whileFalse: [
		entry := CByteArray @env0:fromCPointer: (CPointer @env0:forAddress: next) numBytes: 48.
		pairs @env0:add: (tuple @env0:withAll: {
			entry @env0:int32At: 4.
			entry @env0:int32At: 8.
			entry @env0:int32At: 12.
			self ___bytesAt___: (entry @env0:uint64At: addressAt) size: (entry @env0:uint32At: 16) }).
		next := entry @env0:uint64At: 40].
	(callouts @env0:at: #freeaddrinfo)
		@env0:callWith: { CPointer @env0:forAddress: (result @env0:uint64At: 0) }.
	^ list @env0:withAll: pairs

]

{ #category : 'Grail-Private' }
_socket >> ___bytesAt___: address size: count [
	"The count bytes of C memory at address, copied, as a Python bytes."

	^ bytes @env0:withAll: ((CByteArray
		@env0:fromCPointer: (CPointer @env0:forAddress: address) numBytes: count)
			@env0:byteArrayFrom: 0 numBytes: count)

]

{ #category : 'Grail-Private' }
_socket >> ___hostbyaddr___: family _: packed [
	"The C library's gethostbyaddr() of packed, the 4 or 16 address bytes: a
	(name, aliases, packed addresses) tuple.  No such host is an herror with
	h_errno and the library's text for it.

	struct hostent on a 64-bit platform: the name at 0, a NULL-terminated
	array of aliases at 8 (which may itself be NULL), the family at 16, the
	address length at 20, and a NULL-terminated array of addresses at 24."

	| answer entry size each |
	answer := (self @env0:class ___hostCallouts @env0:at: #gethostbyaddr)
		@env0:callWith: {
			CByteArray @env0:withAll: packed @env0:asByteArray.
			packed @env0:size.
			family }.
	answer @env0:isNull ifTrue: [^ self ___signalHerror].
	entry := CByteArray @env0:fromCPointer: answer numBytes: 32.
	(entry @env0:int32At: 16) @env0:= family ifFalse: [
		^ (os instance) ___signalErrno: (((importlib ___runtimeModule___: 'errno')
			___pyAttrLoad___: #EAFNOSUPPORT))].
	size := entry @env0:int32At: 20.
	each := [:array :block | | found i pointer |
		found := OrderedCollection @env0:new.
		array @env0:= 0 ifFalse: [
			i := 0.
			[pointer := (CByteArray
				@env0:fromCPointer: (CPointer @env0:forAddress: array @env0:+ (8 @env0:* i))
				numBytes: 8) @env0:uint64At: 0.
			pointer @env0:= 0] whileFalse: [
				found @env0:add: (block @env0:value: pointer).
				i := i @env0:+ 1]].
		list @env0:withAll: found].
	^ tuple @env0:withAll: {
		self ___ifName: (entry @env0:stringFromCharStarAt: 0).
		each @env0:value: (entry @env0:uint64At: 8) value: [:p |
			self ___ifName: (CPointer @env0:forAddress: p) @env0:stringFromCharStar].
		each @env0:value: (entry @env0:uint64At: 24) value: [:p |
			self ___bytesAt___: p size: size] }

]

{ #category : 'Grail-Private' }
_socket >> ___ifName: aString [
	"An interface name the C library answered, one byte a Character, decoded
	as CPython's PyUnicode_DecodeFSDefault decodes it: UTF-8 with
	surrogateescape, which leaves an ASCII name as it is."

	(aString @env0:allSatisfy: [:c | c @env0:codePoint @env0:< 128]) ifTrue: [^ aString].
	^ (bytes @env0:withAll: aString @env0:asByteArray) decode: 'utf-8' _: 'surrogateescape'

]

{ #category : 'Grail-Queries' }
_socket >> ___nameinfo___: address _: wantService _: flags [
	"The C library's getnameinfo() of address, the bytes of a struct sockaddr:
	a (host, service) tuple, service None unless wantService.  A failure is a
	gaierror with the library's own number and text."

	| hostBuffer portBuffer errno code host service |
	hostBuffer := CByteArray @env0:gcMalloc: 1025.
	portBuffer := wantService ifTrue: [CByteArray @env0:gcMalloc: 32] ifFalse: [nil].
	errno := Array @env0:new: 1.
	code := (self @env0:class ___hostCallouts @env0:at: #getnameinfo)
		@env0:callWith: {
			CByteArray @env0:withAll: address @env0:asByteArray.
			address @env0:size.
			hostBuffer. 1025.
			portBuffer. (wantService ifTrue: [32] ifFalse: [0]).
			flags }
		errno: errno.
	code @env0:= 0 ifFalse: [^ self ___signalGai___: code errno: (errno @env0:at: 1)].
	host := self ___ifName: (hostBuffer @env0:stringFrom: 0 numBytes: (hostBuffer @env0:strlenFrom: 0)).
	service := wantService
		ifTrue: [portBuffer @env0:stringFrom: 0 numBytes: (portBuffer @env0:strlenFrom: 0)]
		ifFalse: [None].
	^ tuple @env0:withAll: { host . service }

]

{ #category : 'Grail-Private' }
_socket >> ___signalGai___: code errno: errno [
	"Raise what CPython's set_gaierror() does for a getaddrinfo() or
	getnameinfo() that answered code: a gaierror with the C library's text,
	or for EAI_SYSTEM the OSError errno names."

	code @env0:= (self @env0:at: #EAI_SYSTEM) ifTrue: [^ (os instance) ___signalErrno: errno].
	^ gaierror ___signalNew___: {
		code.
		(self @env0:class ___hostCallouts @env0:at: #'gai_strerror') @env0:callWith: { code } } kw: nil

]

{ #category : 'Grail-Private' }
_socket >> ___signalHerror [
	"Raise the herror for the gethostbyaddr() that has just answered NULL:
	h_errno, and the C library's text for it.  h_errno is a variable on
	Darwin, found with dlsym(RTLD_DEFAULT), and behind a function in glibc."

	| callouts where code |
	callouts := self @env0:class ___hostCallouts.
	where := os ___isDarwin
		ifTrue: [(callouts @env0:at: #dlsym) @env0:callWith: { -2 . 'h_errno' }]
		ifFalse: [(callouts @env0:at: #'__h_errno_location') @env0:callWith: #()].
	code := (CByteArray @env0:fromCPointer: where numBytes: 4) @env0:int32At: 0.
	^ herror ___signalNew___: {
		code.
		(callouts @env0:at: #hstrerror) @env0:callWith: { code } } kw: nil

]

{ #category : 'Grail-Queries' }
_socket >> _getaddrinfo: positional kw: kwargs [
	"``getaddrinfo(host, port, family=0, type=0, proto=0, flags=0)'' ->
	a list of ``(family, type, proto, canonname, sockaddr)'' 5-tuples.

	Each address keeps its own family, as in CPython (#3052): an IPv6 one
	is AF_INET6 with a ``(host, port, flowinfo, scope_id)'' sockaddr, an
	IPv4 one AF_INET with ``(host, port)''.  A requested family filters
	them; none left is a gaierror.  A None host is the wildcard with
	AI_PASSIVE and the loopback without.  With no proto given, a
	SOCK_STREAM result reports IPPROTO_TCP and a SOCK_DGRAM one
	IPPROTO_UDP.

	GemStone carries :: and ::1 as 0.0.0.0 and 127.0.0.1, so an IPv6
	result that maps onto an IPv4 result already answered is left out:
	a server binding every result (asyncio's create_server) would bind one
	port twice.  So 'localhost' and a None host answer IPv4 only, while an
	IPv6 literal, or family=AF_INET6, still answers AF_INET6.

	Names resolve through GsSocket getHostAddressesByName:, which also
	answers the IPv4 address GemStone maps an IPv6 literal onto, so a
	literal keeps only its own family's addresses.  A numeric port is used as given; a service
	NAME is resolved through getservbyname, unless AI_NUMERICSERV forbids
	it.  With type 0 the results are SOCK_STREAM only, where CPython also
	answers SOCK_DGRAM (and on Linux SOCK_RAW)."

	| args n int host port family type proto flags inet6 candidates filtered out
	  typ prot |
	args := positional @env0:ifNil: [#()].
	n := args @env0:size.
	host := n @env0:>= 1 ifTrue: [args @env0:at: 1] ifFalse: [None].
	port := n @env0:>= 2 ifTrue: [args @env0:at: 2] ifFalse: [None].
	family := n @env0:>= 3 ifTrue: [args @env0:at: 3] ifFalse: [0].
	type := n @env0:>= 4 ifTrue: [args @env0:at: 4] ifFalse: [0].
	proto := n @env0:>= 5 ifTrue: [args @env0:at: 5] ifFalse: [0].
	flags := n @env0:>= 6 ifTrue: [args @env0:at: 6] ifFalse: [0].
	kwargs @env0:ifNotNil: [
		kwargs @env0:keysAndValuesDo: [:k :v | | key |
			key := k @env0:asString.
			key @env0:= 'host' ifTrue: [host := v].
			key @env0:= 'port' ifTrue: [port := v].
			key @env0:= 'family' ifTrue: [family := v].
			key @env0:= 'type' ifTrue: [type := v].
			key @env0:= 'proto' ifTrue: [proto := v].
			key @env0:= 'flags' ifTrue: [flags := v]]].
	"AddressFamily, SocketKind and AddressInfo members are ints to Python."
	int := [:x | (x @env0:isNil @env0:or: [x @env0:== None])
		ifTrue: [0]
		ifFalse: [(x @env0:isKindOf: Integer) ifTrue: [x] ifFalse: [x @env1:__index__]]].
	family := int value: family.
	typ := int value: type.
	typ @env0:= 0 ifTrue: [typ := 1].
	prot := int value: proto.
	prot @env0:= 0 ifTrue: [
		prot := typ @env0:= 1 ifTrue: [6] ifFalse: [typ @env0:= 2 ifTrue: [17] ifFalse: [0]]].
	flags := int value: flags.
	inet6 := self @env0:at: #AF_INET6.
	(family @env0:= 0 @env0:or: [family @env0:= 2 @env0:or: [family @env0:= inet6]]) ifFalse: [
		^ self ___signalGai___: (self @env0:at: #EAI_FAMILY) errno: 0].

	"The name the resolver takes: a host that is not ASCII is IDNA-encoded
	(_grail_socket_args.lookup_name, #3561)."
	(host @env0:isNil @env0:or: [host @env0:== None]) ifFalse: [
		host := PyRawSocket ___socketArgs___: #'lookup_name' with: { host . 'getaddrinfo' }].

	"A port given as a service name resolves; None means 0.  A str must
	encode as UTF-8 (one with a lone surrogate is a PyStrSurrogate, whose
	encode raises as CPython's does), and bytes are taken as ASCII."
	(port @env0:isNil @env0:or: [port @env0:== None]) ifTrue: [port := 0].
	(port @env0:isKindOf: PyStrSurrogate) ifTrue: [port @env1:encode: 'utf-8'].
	(port @env0:isKindOf: ByteArray) ifTrue: [port := port @env1:decode: 'ascii'].
	((port @env0:isKindOf: Integer) @env0:or: [port @env0:isKindOf: CharacterCollection])
		ifFalse: [^ OSError ___signal___: 'Int or String expected'].
	(port @env0:isKindOf: CharacterCollection) ifTrue: [
		(port @env0:notEmpty @env0:and: [port @env0:allSatisfy: [:c | c @env0:isDigit]])
			ifTrue: [port := port @env0:asNumber]
			ifFalse: [
				(flags @env0:bitAnd: (self @env0:at: #AI_NUMERICSERV)) @env0:= 0 ifFalse: [
					^ self ___signalGai___: (self @env0:at: #EAI_NONAME) errno: 0].
				port := self getservbyname: port _:
					(typ @env0:= 2 ifTrue: ['udp'] ifFalse: ['tcp'])]].

	"The candidate addresses, IPv4 ones without a colon."
	((host @env0:isNil @env0:or: [host @env0:== None])
		@env0:or: [host @env0:asString @env0:isEmpty])
			ifTrue: [
				candidates := (flags @env0:bitAnd: (self @env0:at: #AI_PASSIVE)) @env0:= 0
					ifTrue: [{ '127.0.0.1' . '::1' }]
					ifFalse: [{ '0.0.0.0' . '::' }]]
			ifFalse: [
				candidates := [GsSocket @env0:getHostAddressesByName: host @env0:asString]
					@env0:on: Error do: [:e | e @env0:return: nil].
				(candidates @env0:isNil @env0:or: [candidates @env0:isEmpty]) ifTrue: [
					^ self ___signalGai___: (self @env0:at: #EAI_NONAME) errno: 0].
				candidates := candidates @env0:collect: [:a | a @env0:asString].
				"A literal keeps only its own family's addresses; a name keeps all."
				(host @env0:asString @env0:includes: $:)
					ifTrue: [candidates := candidates @env0:select: [:a | a @env0:includes: $:]]
					ifFalse: [
						(host @env0:asString @env0:allSatisfy: [:c | c @env0:isDigit @env0:or: [c @env0:= $.]])
							ifTrue: [candidates := candidates @env0:reject: [:a | a @env0:includes: $:]]]].

	"The requested family; then duplicates, and IPv6 results GemStone would
	carry as an IPv4 result already here."
	filtered := OrderedCollection @env0:new.
	candidates @env0:do: [:a | | v6 |
		v6 := a @env0:includes: $:.
		((family @env0:= 0 @env0:or: [(family @env0:= inet6) @env0:= v6])
			@env0:and: [(filtered @env0:includes: a) @env0:not]) ifTrue: [filtered @env0:add: a]].
	filtered := filtered @env0:reject: [:a |
		(a @env0:= '::1' @env0:and: [filtered @env0:includes: '127.0.0.1'])
			@env0:or: [a @env0:= '::' @env0:and: [filtered @env0:includes: '0.0.0.0']]].
	filtered @env0:isEmpty ifTrue: [
		^ self ___signalGai___: (self @env0:at: #EAI_NONAME) errno: 0].

	out := OrderedCollection @env0:new.
	filtered @env0:do: [:a |
		out @env0:add: ((a @env0:includes: $:)
			ifTrue: [{ inet6 . typ . prot . '' . (tuple @env0:withAll: { a . port . 0 . 0 }) }]
			ifFalse: [{ 2 . typ . prot . '' . (tuple @env0:withAll: { a . port }) }])].
	^ out @env0:asArray

]

{ #category : 'Grail-Queries' }
_socket >> _getnameinfo: positional kw: kwargs [
	"``getnameinfo((host, port), flags)'' -> ``(host, port-as-string)''.
	_grail_socket_args checks the arguments as CPython does -- a tuple, two
	arguments, and a NUMERIC host, never a name to resolve -- and comes back
	to ___nameinfo___:_:_: for the lookup."

	(kwargs @env0:notNil and: [kwargs @env0:size @env0:> 0]) ifTrue: [
		^ TypeError ___signal___: 'getnameinfo() takes no keyword arguments'].
	^ PyRawSocket ___socketArgs___: #getnameinfo with: (positional @env0:ifNil: [#()])

]

{ #category : 'Grail-Select' }
_socket >> _poll_fds: fds _: masks _: timeoutMs _: wakeLock [
	"select.py's wait on fds, each with its mask of poll events: what happened
	on each, 0 for nothing.  timeoutMs is None to wait without a limit.
	wakeLock is None, or a _thread lock whose release ends the wait."

	| happened |
	happened := PyRawSocket
		@env0:___poll___: fds @env0:asArray
		events: masks @env0:asArray
		ms: (timeoutMs == None ifTrue: [nil] ifFalse: [timeoutMs])
		waker: (wakeLock == None ifTrue: [nil] ifFalse: [wakeLock]).
	_thread @env0:___runPendingSignals___.
	^ tuple @env0:withAll: happened

]

{ #category : 'Grail-Select' }
_socket >> _select_fds: readFds _: writeFds _: exceptFds _: timeoutMs [
	"select.select's wait: a tuple of three lists of the 0-based indices that
	are ready.  timeoutMs is None to wait without a limit."

	| ready |
	ready := PyRawSocket
		@env0:___selectFds___: readFds @env0:asArray
		writing: writeFds @env0:asArray
		except: exceptFds @env0:asArray
		ms: (timeoutMs == None ifTrue: [nil] ifFalse: [timeoutMs]).
	_thread @env0:___runPendingSignals___.
	^ ready

]

{ #category : 'Grail-Select' }
_socket >> _select: readSocks _: writeSocks _: timeoutMs [
	"SUPERSEDED by _select_fds and _poll_fds, which select.py uses now.  Until a
	database's own select module has been redeployed, it still calls this and
	the form below; they and the ___select___ methods of PyRawSocket can go
	when env-1 methods can be removed (rowan/needs-newer-rowan.txt)."

	^ PyRawSocket ___select___: readSocks _: writeSocks _: timeoutMs

]

{ #category : 'Grail-Select' }
_socket >> _select: readSocks _: writeSocks _: timeoutMs _: wakeLock [
	"SUPERSEDED by _poll_fds, as above."

	^ PyRawSocket ___select___: readSocks _: writeSocks _: timeoutMs wake: wakeLock

]

{ #category : 'Grail-Built-in Functions' }
_socket >> _socketpair: positional kw: kwargs [
	"``socketpair([family[, type[, proto]]])'' -- a connected pair of sockets.

	GsSocket has no Unix-domain sockets, so this module has no AF_UNIX (see
	initialize), and the pair is the one CPython builds where the platform
	has no socketpair() of its own: socket.py's _fallback_socketpair, a TCP
	connection over loopback, accepted and checked against its own peer.
	socket.socketpair() asks for AF_INET by default for the same reason: it
	tries AF_UNIX first.  Any other family, type or proto is refused as that
	function refuses it, with ValueError.

	It raised OSError for every call, so socket.socketpair() never worked,
	and the CPython code that falls back when the platform lacks one never
	ran: socket.py takes its fallback only when _socket has no socketpair."

	| args n family type proto |
	(kwargs @env0:notNil and: [kwargs @env0:isEmpty not]) ifTrue: [
		^ TypeError ___signal___: 'socketpair() takes no keyword arguments'].
	args := positional @env0:ifNil: [#()].
	n := args @env0:size.
	n @env0:> 3 ifTrue: [
		^ TypeError ___signal___:
			('socketpair expected at most 3 arguments, got ' @env0:, n @env0:printString)].
	family := n @env0:>= 1 ifTrue: [args @env0:at: 1] ifFalse: [self @env0:at: #AF_INET].
	type := n @env0:>= 2 ifTrue: [args @env0:at: 2] ifFalse: [self @env0:at: #SOCK_STREAM].
	proto := n @env0:>= 3 ifTrue: [args @env0:at: 3] ifFalse: [0].
	^ ((importlib ___runtimeModule___: 'socket') ___pyAttrLoad___: #'_fallback_socketpair')
		___pyCallValue___: { family . type . proto } kw: nil

]

{ #category : 'Grail-TLS' }
_socket >> _sslLibraryVersionString [
	"``_socket._sslLibraryVersionString()'' -- the banner of the OpenSSL library
	this session has loaded (e.g. ``OpenSSL 3.0.19 27 Jan 2026''), or None if
	GemStone will not say.

	PRIVATE, not part of CPython's _socket.  It exists because Grail has no
	``_ssl'' extension to carry OPENSSL_VERSION: the library that actually
	performs every handshake is the one GemStone links, and
	``GsSecureSocket class >> sslLibraryVersionString'' is the only thing that
	knows which that is.  It is a primitive (_zeroArgSslPrim: 19) and the
	selector is absent from old images, so a failure answers None rather than
	signalling -- ssl.py then reports the version as unknown instead of
	guessing one."

	| banner |
	banner := [GsSecureSocket @env0:sslLibraryVersionString]
		@env0:on: Error do: [:e | e @env0:return: nil].
	(banner @env0:isNil @env0:or: [banner @env0:isString @env0:not])
		ifTrue: [^ None].
	^ banner @env0:asString

]

{ #category : 'Grail-Queries' }
_socket >> close: fd [
	"``_socket.close(fd)'' -- close(2) on a descriptor, as CPython's is: a
	socket this session made by closing its GsSocket (any socket object over
	it then fails with EBADF), and any other descriptor as os.close closes
	it, EBADF for one that is not open.  fd is read as CPython reads it, so
	None or a float is a TypeError rather than EBADF."

	| n sock |
	n := PyRawSocket ___socketArgs___: #descriptor with: { fd }.
	sock := PyRawSocket @env0:___gsSocketForFd___: n.
	sock @env0:isNil ifTrue: [^ (os instance) close: n].
	[sock @env0:close] @env0:on: Error do: [:e | e @env0:return: nil].
	PyRawSocket @env0:___forgetFd___: n.
	^ None

]

{ #category : 'Grail-Conversions' }
_socket >> CMSG_LEN: length [
	"``CMSG_LEN(length)'' -- the platform's cmsg_len for length bytes of
	ancillary data.  Arithmetic only, so it answers what CPython does on this
	platform although sendmsg() refuses ancillary data (_grail_socket_msg)."

	^ ((importlib ___runtimeModule___: '_grail_socket_msg') ___pyAttrLoad___: #CMSG_LEN)
		___pyCallValue___: { length } kw: nil

]

{ #category : 'Grail-Conversions' }
_socket >> CMSG_SPACE: length [
	"``CMSG_SPACE(length)'' -- the buffer size ancillary data of length bytes
	takes, padding included; see CMSG_LEN:."

	^ ((importlib ___runtimeModule___: '_grail_socket_msg') ___pyAttrLoad___: #CMSG_SPACE)
		___pyCallValue___: { length } kw: nil

]

{ #category : 'Grail-Queries' }
_socket >> dup: fd [
	"``_socket.dup(fd)'' -- a new descriptor for the same socket, close-on-exec,
	as CPython's _Py_dup makes it: socket.dup() and socket.fromfd() adopt it
	with socket(fileno=...), and closing either copy leaves the other open.
	GsSocket has no dup(), but fcntl does (os ___dupNonInheritable___:).

	fd is read as CPython reads a socket descriptor, so None or a float is a
	TypeError.  Only a descriptor this session may use is duplicated (os
	___fd:): a copy of one of the gem's own would let Python read the stone's
	connection.  Anything else is EBADF, as a closed one is for CPython."

	| n |
	n := PyRawSocket ___socketArgs___: #descriptor with: { fd }.
	^ (os instance) ___dupNonInheritable___: ((os instance) ___fd: n)

]

{ #category : 'Grail-Built-in Functions' }
_socket >> getdefaulttimeout [
	^ PyRawSocket @env0:___defaultTimeout___ @env0:ifNil: [None]

]

{ #category : 'Grail-Queries' }
_socket >> gethostbyaddr: addr [
	"``(hostname, aliaslist, ipaddrlist)'' for an address, or for the first
	address of a name, from the C library's gethostbyaddr()
	(_grail_socket_args.gethostbyaddr).

	GsSocket getHostNameByAddress: answered it before.  That looks an IPv4
	address up as the IPv6 one it maps to: an address with no name came back
	as '::ffff:127.0.0.2', and in CI's container 127.0.0.1 itself often had
	none (#3364)."

	^ PyRawSocket ___socketArgs___: #gethostbyaddr with: { addr }

]

{ #category : 'Grail-Queries' }
_socket >> gethostbyname_ex: aName [
	"``(hostname, aliaslist, ipaddrlist)''.  GsSocket resolves to addresses
	but reports no aliases, so the alias list is honestly empty.  A name that
	is not ASCII is looked up, and answered, IDNA-encoded (#3561).

	CPython asks for AF_INET only.  GsSocket answers the IPv6 addresses too,
	and an IPv4 one once per socket type, so each is taken once; for
	an IPv6 address it answers 127.0.0.1 as well, where CPython finds nothing."

	| host addrs ipv4 |
	host := PyRawSocket ___socketArgs___: #'lookup_name' with: { aName . 'gethostbyname_ex' }.
	addrs := [GsSocket @env0:getHostAddressesByName: host]
		@env0:on: Error do: [:e | e @env0:return: nil].
	ipv4 := OrderedCollection @env0:new.
	(addrs @env0:isNil @env0:or: [host @env0:includes: $:]) ifFalse: [
		addrs @env0:do: [:a | | s |
			s := a @env0:asString.
			((s @env0:includes: $:) @env0:or: [ipv4 @env0:includes: s])
				ifFalse: [ipv4 @env0:add: s]]].
	ipv4 @env0:isEmpty ifTrue: [
		^ self ___signalGai___: (self @env0:at: #EAI_NONAME) errno: 0].
	^ tuple @env0:withAll: {
		host .
		list @env0:withAll: #() .
		list @env0:withAll: ipv4 }

]

{ #category : 'Grail-Queries' }
_socket >> gethostbyname: aName [
	"The IPv4 address of a host.  A name that is not ASCII is looked up
	IDNA-encoded (#3561)."

	| host addr |
	host := PyRawSocket ___socketArgs___: #'lookup_name' with: { aName . 'gethostbyname' }.
	addr := [GsSocket @env0:getHostAddressByName: host]
		@env0:on: Error do: [:e | e @env0:return: nil].
	addr @env0:isNil ifTrue: [
		^ self ___signalGai___: (self @env0:at: #EAI_NONAME) errno: 0].
	^ addr @env0:asString

]

{ #category : 'Grail-Built-in Functions' }
_socket >> gethostname [
	^ GsSocket @env0:getLocalHostName

]

{ #category : 'Grail-Queries' }
_socket >> getprotobyname: aName [
	"The handful of protocol numbers GsSocket's own _protocolToInt: knows."

	| n |
	n := aName @env0:asString @env0:asLowercase.
	n @env0:= 'ip' ifTrue: [^ 0].
	n @env0:= 'icmp' ifTrue: [^ 1].
	n @env0:= 'tcp' ifTrue: [^ 6].
	n @env0:= 'udp' ifTrue: [^ 17].
	n @env0:= 'ipv6' ifTrue: [^ 41].
	n @env0:= 'raw' ifTrue: [^ 255].
	^ OSError ___signal___: ('protocol not found: ' @env0:, n)

]

{ #category : 'Grail-Queries' }
_socket >> getservbyname: aName [
	^ self getservbyname: aName _: nil

]

{ #category : 'Grail-Queries' }
_socket >> getservbyname: aName _: proto [
	"getservbyname(name[, proto]): two strings, checked as CPython checks them
	(_grail_socket_args.servbyname), where bytes or None were 'not found'.
	A name that is a number is not a service: GsSocket's lookup reads '80'
	as port 80, the C library's getservbyname() does not."

	| port |
	PyRawSocket ___socketArgs___: #servbyname
		with: (proto @env0:isNil ifTrue: [{ aName }] ifFalse: [{ aName . proto }]).
	port := [proto @env0:isNil
		ifTrue: [GsSocket @env0:getServicePortByName: aName @env0:asString]
		ifFalse: [GsSocket @env0:getServicePortByName: aName @env0:asString
					withProtocol: proto @env0:asString]]
		@env0:on: Error do: [:e | e @env0:return: nil].
	port @env0:isNil ifTrue: [
		^ OSError ___signal___: 'service/proto not found'].
	^ port

]

{ #category : 'Grail-Queries' }
_socket >> getservbyport: aPort [
	^ self getservbyport: aPort _: nil

]

{ #category : 'Grail-Queries' }
_socket >> getservbyport: aPort _: proto [
	"getservbyport(port[, proto]): the port a C int in 0-65535 (OverflowError
	outside it) and proto a string (_grail_socket_args.servbyport); -1, a
	float or None were 'not found'.  GsSocket answers the number itself for a
	port with no service -- '0' -- where the C library finds none."

	| port name |
	port := PyRawSocket ___socketArgs___: #servbyport
		with: (proto @env0:isNil ifTrue: [{ aPort }] ifFalse: [{ aPort . proto }]).
	name := [proto @env0:isNil
		ifTrue: [GsSocket @env0:getServiceNameByPort: port]
		ifFalse: [GsSocket @env0:getServiceNameByPort: port
					withProtocol: proto @env0:asString]]
		@env0:on: Error do: [:e | e @env0:return: nil].
	(name @env0:isNil
		or: [name @env0:asString @env0:= port @env0:printString])
			ifTrue: [^ OSError ___signal___: 'port/proto not found'].
	^ name @env0:asString

]

{ #category : 'Grail-Conversions' }
_socket >> htonl: x [
	"Host-to-network long, of an unsigned 32-bit value: ValueError below
	zero and OverflowError above, as in CPython.  It took the low 32 bits of
	a larger value, and a float or a bool was a Smalltalk error."

	^ PyRawSocket ___socketArgs___: #htonl with: { x }

]

{ #category : 'Grail-Conversions' }
_socket >> htons: x [
	"Host-to-network short, of an unsigned 16-bit value; see htonl:."

	^ PyRawSocket ___socketArgs___: #htons with: { x }

]

{ #category : 'Grail-Built-in Functions' }
_socket >> if_indextoname: index [
	"``socket.if_indextoname(index)'' -- the name of the interface whose
	index is a C unsigned int (_grail_socket_args.ifindex), from the C
	library's if_indextoname(), which writes it into a buffer of IF_NAMESIZE
	(16) bytes.  No such interface is the errno the C library sets: ENXIO on
	Darwin and Linux both."

	| n buffer errno answer |
	n := PyRawSocket ___socketArgs___: #ifindex with: { index }.
	buffer := CByteArray @env0:gcMalloc: 17.
	errno := Array @env0:new: 1.
	answer := (self @env0:class ___ifCallouts @env0:at: #if_indextoname)
		@env0:callWith: { n. buffer } errno: errno.
	answer @env0:isNull ifTrue: [^ (os instance) ___signalErrno: (errno @env0:at: 1)].
	^ self ___ifName: (buffer @env0:stringFrom: 0 numBytes: (buffer @env0:strlenFrom: 0))

]

{ #category : 'Grail-Built-in Functions' }
_socket >> if_nameindex [
	"``socket.if_nameindex()'' -- the network interfaces, a list of (index,
	name) tuples.  GsSocket has no interface table, but the C library does:
	if_nameindex() answers an array of struct if_nameindex { unsigned
	if_index; char *if_name; }, 16 bytes an entry on a 64-bit platform (the
	pointer 8-aligned), ended by an entry whose index is 0, and
	if_freenameindex() frees it."

	| callouts errno array pairs i entry index |
	callouts := self @env0:class ___ifCallouts.
	errno := Array @env0:new: 1.
	array := (callouts @env0:at: #if_nameindex) @env0:callWith: #() errno: errno.
	array @env0:isNull ifTrue: [^ (os instance) ___signalErrno: (errno @env0:at: 1)].
	pairs := OrderedCollection @env0:new.
	i := 0.
	[entry := CByteArray
		@env0:fromCPointer: (CPointer @env0:forAddress: array @env0:memoryAddress @env0:+ (16 @env0:* i))
		numBytes: 16.
	index := entry @env0:uint32At: 0.
	index @env0:= 0] whileFalse: [
		pairs @env0:add: (tuple @env0:withAll: {
			index.
			self ___ifName: (entry @env0:stringFromCharStarAt: 8) }).
		i := i @env0:+ 1].
	(callouts @env0:at: #if_freenameindex) @env0:callWith: { array }.
	^ list @env0:withAll: pairs

]

{ #category : 'Grail-Built-in Functions' }
_socket >> if_nametoindex: name [
	"``socket.if_nametoindex(name)'' -- the index of the interface named by
	a str, bytes or os.PathLike, encoded as a file name is
	(_grail_socket_args.ifname), from the C library's if_nametoindex().  It
	answers 0 for no such interface, with the errno CPython reports: ENXIO
	on Darwin, ENODEV on Linux."

	| data errno n |
	data := PyRawSocket ___socketArgs___: #ifname with: { name }.
	errno := Array @env0:new: 1.
	n := (self @env0:class ___ifCallouts @env0:at: #if_nametoindex)
		@env0:callWith: { CByteArray @env0:withAll: data @env0:asByteArray nullTerminate: true }
		errno: errno.
	n @env0:= 0 ifTrue: [^ (os instance) ___signalErrno: (errno @env0:at: 1)].
	^ n

]

{ #category : 'Grail-Conversions' }
_socket >> inet_aton: ipString [
	"Dotted-quad -> the 4 packed bytes, by the C library's rules: one to four
	parts, decimal, octal or hex, the last filling the bytes left (``127.1''
	is 127.0.0.1).  It split on dots, so ``0.0.0.'' and `` 1.2.3.4'' were
	addresses, and ``127.1'' and ``0x7f.1'' were not."

	^ PyRawSocket ___socketArgs___: #inet_aton with: { ipString }

]

{ #category : 'Grail-Conversions' }
_socket >> inet_ntoa: packed [
	"The 4 packed bytes -> a dotted quad."

	packed @env0:size @env0:= 4 ifFalse: [
		^ OSError ___signal___: 'packed IP wrong length for inet_ntoa'].
	^ ((packed @env0:at: 1) @env0:printString @env0:, '.'
		@env0:, (packed @env0:at: 2) @env0:printString @env0:, '.'
		@env0:, (packed @env0:at: 3) @env0:printString @env0:, '.'
		@env0:, (packed @env0:at: 4) @env0:printString)

]

{ #category : 'Grail-Conversions' }
_socket >> inet_ntop: family _: packed [
	family @env0:= 2 ifTrue: [^ self inet_ntoa: packed].
	family @env0:= PyRawSocket ___afInet6___ ifTrue: [
		^ OSError ___signal___:
			'inet_ntop: AF_INET6 is not supported by this build'].
	^ ValueError ___signal___:
		('unknown address family ' @env0:, family @env0:printString)

]

{ #category : 'Grail-Conversions' }
_socket >> inet_pton: family _: ipString [
	"Presentation -> packed.  IPv4 only: an IPv6 literal needs a parser
	GsSocket does not expose, and guessing would corrupt addresses.  AF_INET
	is the strict form, four decimal parts; it was inet_aton:, which named
	itself in the error and took ``1.2.3.4 x''."

	^ PyRawSocket ___socketArgs___: #inet_pton with: { family . ipString }

]

{ #category : 'Grail-Initialization' }
_socket >> initialize [
	"Module constants.  See the class comment: these are Grail-internal
	integers, mapped onto GsSocket's named options by PyRawSocket."

	"--- address families.  No AF_UNIX: GsSocket has no Unix-domain sockets,
	so this module is a platform without them, as CPython's is wherever the
	C library has none.  Code that asks ``hasattr(socket, 'AF_UNIX')'' --
	socketserver, multiprocessing, test suites -- takes its other branch,
	where naming AF_UNIX only for socket() to refuse it sent that code down
	a path that could never work.  socket(1, ...) still raises rather than
	quietly giving back IPv4 (PyRawSocket >> __init__:_:_:)."
	self @env0:at: #AF_UNSPEC put: 0.
	self @env0:at: #AF_INET put: 2.
	self @env0:at: #AF_INET6 put: PyRawSocket ___afInet6___.

	"--- socket types"
	self @env0:at: #SOCK_STREAM put: 1.
	self @env0:at: #SOCK_DGRAM put: 2.
	self @env0:at: #SOCK_RAW put: 3.
	self @env0:at: #SOCK_RDM put: 4.
	self @env0:at: #SOCK_SEQPACKET put: 5.

	"--- option levels and names"
	self @env0:at: #SOL_SOCKET put: 1.
	self @env0:at: #SOL_TCP put: 6.
	self @env0:at: #SOL_UDP put: 17.
	self @env0:at: #SO_DEBUG put: 1.
	self @env0:at: #SO_REUSEADDR put: 2.
	self @env0:at: #SO_TYPE put: 3.
	self @env0:at: #SO_ERROR put: 4.
	self @env0:at: #SO_DONTROUTE put: 5.
	self @env0:at: #SO_BROADCAST put: 6.
	self @env0:at: #SO_SNDBUF put: 7.
	self @env0:at: #SO_RCVBUF put: 8.
	self @env0:at: #SO_KEEPALIVE put: 9.
	self @env0:at: #SO_OOBINLINE put: 10.
	self @env0:at: #SO_LINGER put: 13.
	self @env0:at: #SO_REUSEPORT put: 15.
	self @env0:at: #SO_RCVTIMEO put: 20.
	self @env0:at: #SO_SNDTIMEO put: 21.
	self @env0:at: #SO_ACCEPTCONN put: 30.

	"--- control-message types.  SCM_RIGHTS is 1 on Linux and Darwin alike.
	Grail passes no descriptors -- sendmsg() refuses any ancillary data
	with EOPNOTSUPP (_grail_socket_msg) -- but CPython names it wherever
	sendmsg() exists, and code reads it before sending: socket.send_fds()
	and test_socket's test_sendmsg_reentrant_ancillary_mutation got
	AttributeError where CPython's OSError was due.  Unlike AF_UNIX
	(#3112) naming it opens no path that cannot work: passing descriptors
	needs a Unix-domain socket first, and _socket has none (#3363)."
	self @env0:at: #SCM_RIGHTS put: 1.

	"--- protocols"
	self @env0:at: #IPPROTO_IP put: 0.
	self @env0:at: #IPPROTO_ICMP put: 1.
	self @env0:at: #IPPROTO_TCP put: 6.
	self @env0:at: #IPPROTO_UDP put: 17.
	self @env0:at: #IPPROTO_IPV6 put: 41.
	self @env0:at: #IPPROTO_RAW put: 255.
	self @env0:at: #TCP_NODELAY put: 1.
	self @env0:at: #TCP_KEEPIDLE put: 4.
	self @env0:at: #TCP_KEEPINTVL put: 5.
	self @env0:at: #TCP_KEEPCNT put: 6.
	"TCP_KEEPALIVE is Darwin's name for the idle time before the first
	keepalive probe, and CPython names it where the C library does: 16 on
	Darwin, absent on Linux.  Code written for macOS reads it there
	(test_socket's TestMacOSTCPFlags); setsockopt accepts and ignores it,
	as it does TCP_KEEPIDLE, which GsSocket has no option for either."
	os ___isDarwin ifTrue: [self @env0:at: #TCP_KEEPALIVE put: 16].
	self @env0:at: #IPV6_V6ONLY put: 26.

	"--- shutdown directions"
	self @env0:at: #SHUT_RD put: 0.
	self @env0:at: #SHUT_WR put: 1.
	self @env0:at: #SHUT_RDWR put: 2.

	"--- message flags, Linux's numbers on every platform, as the rest of
	this table is: they are Grail's, never handed to the C library.
	MSG_TRUNC is what recvmsg() sets in msg_flags for a datagram longer
	than its buffer (PyRawSocket >> ___msgRecv___:_:); recvmsg() never sets
	MSG_CTRUNC (it receives no ancillary data) or MSG_EOR."
	self @env0:at: #MSG_OOB put: 1.
	self @env0:at: #MSG_PEEK put: 2.
	self @env0:at: #MSG_DONTROUTE put: 4.
	self @env0:at: #MSG_CTRUNC put: 8.
	self @env0:at: #MSG_TRUNC put: 32.
	self @env0:at: #MSG_DONTWAIT put: 64.
	self @env0:at: #MSG_EOR put: 128.
	self @env0:at: #MSG_WAITALL put: 256.

	"--- getaddrinfo / getnameinfo flags and errors"
	self @env0:at: #AI_PASSIVE put: 1.
	self @env0:at: #AI_CANONNAME put: 2.
	self @env0:at: #AI_NUMERICHOST put: 4.
	self @env0:at: #AI_V4MAPPED put: 8.
	self @env0:at: #AI_ALL put: 16.
	self @env0:at: #AI_ADDRCONFIG put: 32.
	self @env0:at: #AI_NUMERICSERV put: 1024.
	self @env0:at: #NI_MAXHOST put: 1025.
	self @env0:at: #NI_MAXSERV put: 32.
	"The NI_ flags go to the C library's getnameinfo(), and its errors and
	gethostbyaddr()'s come from there, so these are the platform's own."
	(os ___isDarwin
		ifTrue: [#(#(#NI_NOFQDN 1) #(#NI_NUMERICHOST 2) #(#NI_NAMEREQD 4)
			#(#NI_NUMERICSERV 8) #(#NI_DGRAM 16)
			#(#EAI_ADDRFAMILY 1) #(#EAI_AGAIN 2) #(#EAI_BADFLAGS 3) #(#EAI_FAIL 4)
			#(#EAI_FAMILY 5) #(#EAI_MEMORY 6) #(#EAI_NODATA 7) #(#EAI_NONAME 8)
			#(#EAI_SERVICE 9) #(#EAI_SOCKTYPE 10) #(#EAI_SYSTEM 11)
			#(#EAI_BADHINTS 12) #(#EAI_PROTOCOL 13) #(#EAI_OVERFLOW 14) #(#EAI_MAX 15))]
		ifFalse: [#(#(#NI_NUMERICHOST 1) #(#NI_NUMERICSERV 2) #(#NI_NOFQDN 4)
			#(#NI_NAMEREQD 8) #(#NI_DGRAM 16)
			#(#EAI_BADFLAGS -1) #(#EAI_NONAME -2) #(#EAI_AGAIN -3) #(#EAI_FAIL -4)
			#(#EAI_NODATA -5) #(#EAI_FAMILY -6) #(#EAI_SOCKTYPE -7) #(#EAI_SERVICE -8)
			#(#EAI_ADDRFAMILY -9) #(#EAI_MEMORY -10) #(#EAI_SYSTEM -11)
			#(#EAI_OVERFLOW -12))])
		@env0:do: [:pair | self @env0:at: (pair @env0:at: 1) put: (pair @env0:at: 2)].

	"--- well-known addresses"
	self @env0:at: #INADDR_ANY put: 0.
	self @env0:at: #INADDR_LOOPBACK put: 2130706433.
	self @env0:at: #INADDR_BROADCAST put: 4294967295.
	self @env0:at: #INADDR_NONE put: 4294967295.
	self @env0:at: #SOMAXCONN put: 4096.

	"False, as on a CPython built without IPv6, though GsSocket has
	newIpv6/newUdpIpv6 and PyRawSocket routes AF_INET6 to them: GemStone maps
	::1 to 127.0.0.1 (mappedIp4AnyLoopback in the VM's socket.c), so a socket
	bound to ::1 reports an IPv4 address and connects over IPv4.  Code that
	asks has_ipv6 then takes its IPv4 path, and IPv6 tests skip (#2752)."
	self @env0:at: #has_ipv6 put: false.

	"--- the socket type, and the exception aliases.  Since CPython 3.10
	socket.error IS OSError and socket.timeout IS TimeoutError."
	self @env0:at: #socket put: PyRawSocket.
	self @env0:at: #SocketType put: PyRawSocket.
	self @env0:at: #error put: OSError.
	self @env0:at: #timeout put: TimeoutError.
	self @env0:at: #gaierror put: gaierror.
	self @env0:at: #herror put: herror.

]

{ #category : 'Grail-Conversions' }
_socket >> ntohl: x [
	^ PyRawSocket ___socketArgs___: #ntohl with: { x }

]

{ #category : 'Grail-Conversions' }
_socket >> ntohs: x [
	^ PyRawSocket ___socketArgs___: #ntohs with: { x }

]

{ #category : 'Grail-Queries' }
_socket >> setdefaulttimeout: secondsOrNone [
	"Converted as settimeout() converts it, so a new socket's gettimeout()
	is the float CPython's is, and a str is TypeError rather than a
	Smalltalk error."

	| secs |
	secs := PyRawSocket ___socketArgs___: #timeout with: { secondsOrNone }.
	PyRawSocket @env0:___defaultTimeout___: (secs == None ifTrue: [nil] ifFalse: [secs]).
	^ None

]

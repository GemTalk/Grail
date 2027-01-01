Class {
	#name : 'SelectReadinessTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-helpers' }
SelectReadinessTestCase >> fixtureResults [
	| mod |
	importlib @env1:modules removeKey: #'select_readiness' ifAbsent: [].
	mod := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/select_readiness.py')
		name: 'select_readiness'.
	^ mod @env1:___pyAttrLoad___: #RESULTS

]

{ #category : 'Grail-Tests - Errors' }
SelectReadinessTestCase >> testForeignFileDescriptorIsEbadf [
	"A descriptor that is not open is CPython's OSError(EBADF), not a silent
	never-ready.  One that has been open: Darwin's select(2) does not look at a
	descriptor past the process's table, and calls it ready.  And a high one,
	which nothing takes in between."

	self should: [self eval: 'import os, select
fd = os.dup2(0, 200)
os.close(fd)
select.select([fd], [], [], 0)'] raise: OSError

]

{ #category : 'Grail-Tests - Multiplexing' }
SelectReadinessTestCase >> testSecondSocketNoticedPromptly [
	"The old loop only ever blocked on live[0], so a later socket in the list
	was found up to 50ms late.  Both are armed now, so the one that becomes
	ready wakes the wait regardless of position."

	self assert: (self eval: 'import select, socket
a = socket.socket(); a.bind(("127.0.0.1", 0)); a.listen(1)
b = socket.socket(); b.bind(("127.0.0.1", 0)); b.listen(1)
cli = socket.socket()
cli.connect(b.getsockname())          # the SECOND listener gets the traffic
r, w, x = select.select([a, b], [], [], 2.0)
ok = (r == [b])
cli.close(); a.close(); b.close()
ok') equals: true

]

{ #category : 'Grail-Tests - Fixture' }
SelectReadinessTestCase >> testSelectAndSelectorsSurface [
	"Every check in the fixture, each named so a failure says which one."

	| results |
	results := self fixtureResults.
	#('idle_listener_not_ready' 'idle_listener_waited' 'poll_is_immediate'
	  'pending_conn_ready' 'data_makes_readable' 'data_roundtrip'
	  'quiet_socket_not_readable' 'writable_reported' 'mixed_lists'
	  'wrapper_resolves' 'socket_fd_selects' 'closed_fd_ebadf'
	  'empty_with_timeout_ok' 'selectors_read' 'selectors_timeout_empty'
	  'selectors_write' 'selectors_unregister' 'selectors_empty_returns_empty'
	  'selectorkey_unpacks'
	  'wakes_on_late_connection' 'woke_before_timeout' 'waited_for_it') do: [:key |
		self assert: ((results @env1:__getitem__: key) = true) description: key]

]

{ #category : 'Grail-Tests - Blocking' }
SelectReadinessTestCase >> testSelectBlocksRatherThanSpinning [
	"The property the 50ms polling loop could not have: a select that finds
	nothing waits for the timeout inside ONE scheduler sleep."

	self assert: (self eval: 'import select, socket, time
s = socket.socket()
s.bind(("127.0.0.1", 0))
s.listen(1)
t0 = time.monotonic()
r, w, x = select.select([s], [], [], 0.4)
dt = time.monotonic() - t0
s.close()
r == [] and dt >= 0.3 and dt < 3.0') equals: true

]

{ #category : 'Grail-Tests - TLS' }
SelectReadinessTestCase >> testTlsSocketHandsOverItsSocket [
	"REGRESSION.  Grail's old ssl.SSLSocket was a wrapper that select could
	not watch: the attempt took the whole HTTPS server down with a connection
	reset.  CPython's ssl.py, now vendored unchanged, makes SSLSocket a
	socket.socket SUBCLASS.  Any other wrapper is watched by its fileno()."

	self assert: (self eval: 'import ssl, socket
issubclass(ssl.SSLSocket, socket.socket)') equals: true.
	self assert: (self eval: 'import select, socket, ssl

class FakeTls:
    def __init__(self, s):
        self._s = s
    def fileno(self):
        return self._s.fileno()

srv = socket.socket()
srv.bind(("127.0.0.1", 0))
srv.listen(1)
cli = socket.socket()
cli.connect(srv.getsockname())
w = FakeTls(srv)
r, wr, x = select.select([w], [], [], 2.0)
ok = (r == [w])
cli.close(); srv.close()
ok') equals: true

]

{ #category : 'Grail-Tests - Blocking' }
SelectReadinessTestCase >> testWritabilityIsTestedNotAssumed [
	"wlist used to be echoed back verbatim.  A socket that is genuinely
	writable must be reported, and the answer must come from the socket."

	self assert: (self eval: 'import select, socket
srv = socket.socket()
srv.bind(("127.0.0.1", 0))
srv.listen(1)
cli = socket.socket()
cli.connect(srv.getsockname())
conn, _ = srv.accept()
r, w, x = select.select([], [conn], [], 1.0)
ok = (w == [conn])
conn.close(); cli.close(); srv.close()
ok') equals: true

]

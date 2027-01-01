Extension { #name : '_posixsubprocess' }

{ #category : 'Grail-Spawning' }
_posixsubprocess >> ___cStrings___: byteStrings [
	"Some bytes objects as C strings."

	^ (list __new__: byteStrings) @env0:collect: [:each | PyProcessSpawner ___cString___: each]

]

{ #category : 'Grail-Spawning' }
_posixsubprocess >> ___refuse___: aName [
	"An option that only code running in the child, before its program starts, could
	carry out.  Refused, never ignored: a program passes user= to run the child with
	fewer rights than its own."

	^ ValueError ___signal___: aName @env0:,
		' is not supported in Grail: a session cannot fork, and posix_spawn has no such option'

]

{ #category : 'Grail-Spawning' }
_posixsubprocess >> _fork_exec: positional kw: kwargs [
	"fork_exec(args, executable_list, close_fds, pass_fds, cwd, env, p2cread,
	p2cwrite, c2pread, c2pwrite, errread, errwrite, errpipe_read, errpipe_write,
	restore_signals, call_setsid, pgid_to_set, gid, extra_groups, uid, child_umask,
	preexec_fn, /) -- start a child and answer its process id.

	A session of the database cannot fork itself, and posix_spawn does not ask it
	to (PyProcessSpawner).  As in C, a program that cannot be started is not an error
	here: the error is written to errpipe_write, and the child ended with 255."

	| a closing keep group argv env cwd result error |
	(kwargs ~~ nil @env0:and: [kwargs @env0:notEmpty]) ifTrue: [
		^ TypeError ___signal___: '_posixsubprocess.fork_exec() takes no keyword arguments'].
	positional @env0:size @env0:= 22 ifFalse: [
		^ TypeError ___signal___: 'fork_exec expected 22 arguments, got '
			@env0:, positional @env0:size @env0:printString].
	a := positional.
	closing := (a @env0:at: 3) ___isTruthy___.
	(closing and: [(a @env0:at: 14) @env0:< 3]) ifTrue: [
		^ ValueError ___signal___: 'errpipe_write must be >= 3'].
	keep := a @env0:at: 4.
	(keep isKindOf: tuple) ifFalse: [
		^ TypeError ___signal___: 'fork_exec() argument 4 must be tuple, not '
			@env0:, (keep ___pyTypeNameForError___) @env0:asString].
	keep @env0:inject: -1 into: [:before :each |
		((each @env0:isKindOf: Integer) and: [each @env0:> before and: [each @env0:<= 2147483647]])
			ifFalse: [^ ValueError ___signal___: 'bad value(s) in fds_to_keep'].
		each].
	argv := self ___cStrings___: (a @env0:at: 1).
	env := (a @env0:at: 6) == None ifTrue: [nil] ifFalse: [self ___cStrings___: (a @env0:at: 6)].
	cwd := (a @env0:at: 5) == None ifTrue: [nil] ifFalse: [PyProcessSpawner ___cString___: (a @env0:at: 5)].
	(a @env0:at: 19) == None ifFalse: [^ self ___refuse___: 'extra_groups'].
	(a @env0:at: 18) == None ifFalse: [^ self ___refuse___: 'group'].
	(a @env0:at: 20) == None ifFalse: [^ self ___refuse___: 'user'].
	(a @env0:at: 22) == None ifFalse: [^ self ___refuse___: 'preexec_fn'].
	group := PyProcessSpawner ___int___: (a @env0:at: 17).
	"posix_spawn itself tells of a program that did not start, so the child needs no
	errpipe_write."
	result := PyProcessSpawner
		___start___: (self ___cStrings___: (a @env0:at: 2))
		argv: argv
		env: env
		cwd: cwd
		umask: (PyProcessSpawner ___int___: (a @env0:at: 21))
		streams: { a @env0:at: 7. a @env0:at: 10. a @env0:at: 12 }
		keep: ((Array @env0:withAll: keep) @env0:reject: [:each | each @env0:= (a @env0:at: 14)])
		closing: closing
		options: {
			group @env0:< 0 ifTrue: [None] ifFalse: [group].
			false.
			(a @env0:at: 16) ___isTruthy___.
			#().
			"SIGPIPE and SIGXFSZ, which CPython ignores."
			((a @env0:at: 15) ___isTruthy___ ifTrue: [#(13 25)] ifFalse: [#()]).
			None }.
	(result @env0:at: 1) == nil ifFalse: [^ result @env0:at: 1].
	error := (('OSError:' @env0:, ((result @env0:at: 2) @env0:printStringRadix: 16 showRadix: false) @env0:asLowercase)
		@env0:, ':') @env0:, (result @env0:at: 3).
	(os instance) write: (a @env0:at: 14) _: error @env0:asByteArray.
	"The child that C has forked by now."
	^ (PyProcessSpawner
		___start___: (self ___cStrings___: #('/bin/sh'))
		argv: (self ___cStrings___: #('sh' '-c' 'exit 255'))
		env: nil cwd: nil umask: -1 streams: #(-1 -1 -1) keep: #() closing: true
		options: { None. false. false. #(). #(). None }) @env0:at: 1

]

{ #category : 'Grail-Spawning' }
_posixsubprocess >> keep: pid _: streams [
	"Hold streams, a Popen's, for as long as nobody has waited for its child.  Not
	CPython's: see its use in subprocess."

	PyProcessSpawner ___children___ @env0:do: [:each |
		each ___pid___ @env0:= pid ifTrue: [each @env0:kept: streams]].
	^ None

]

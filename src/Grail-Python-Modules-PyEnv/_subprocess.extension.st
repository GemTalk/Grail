Extension { #name : '_subprocess' }

{ #category : 'Grail-Spawning' }
_subprocess >> spawn: argvList _: cwd _: envPairs _: modes [
	"Fork a child; answers the handle subprocess.Popen drives.

	argv    list of bytes
	cwd     bytes or None
	env     list of b'K=V' replacing the environment, or None
	modes   [stdin, stdout, stderr, umask, program]: for the streams 0 inherit,
	        1 PIPE, 2 DEVNULL, 3 stderr-to-stdout; umask an int or None; and the
	        program as the caller gave it, which an error names"

	^ PyHostProcess ___spawn___: argvList _: cwd _: envPairs _: modes

]

{ #category : 'Grail-Spawning' }
_subprocess >> which: prog [
	"Absolute path for prog using PATH, or None -- the lookup execvp does.
	Exposed because shutil.which and subprocess's own error messages both
	want it, and it is the check that lets a missing program raise
	FileNotFoundError before any child exists."

	| r |
	r := PyHostProcess @env0:___resolveExecutable___: prog env: nil.
	r == nil ifTrue: [^ None].
	^ r

]

Extension { #name : 'os_path' }

{ #category : 'Grail-Path Manipulation' }
os_path >> ___componentsOf___: p do: aBlock [
	"``p.split('/')'', empty fields included, one block call per field."

	| start |
	start := 1.
	1 @env0:to: p @env0:size do: [:i |
		(p @env0:at: i) @env0:= $/ ifTrue: [
			aBlock @env0:value: (p @env0:copyFrom: start to: i @env0:- 1).
			start := i @env0:+ 1]].
	aBlock @env0:value: (p @env0:copyFrom: start to: p @env0:size)

]

{ #category : 'Grail-Path Manipulation' }
os_path >> ___fileIdentityOf___: aPath [
	"The (st_dev, st_ino) pair that makes two paths name the same file."

	| status |

	status := (os instance) stat: aPath.
	^ Array
		@env0:with: (status @env1:___pyAttrLoad___: #'st_dev')
		with: (status @env1:___pyAttrLoad___: #'st_ino')

]

{ #category : 'Grail-Path Manipulation' }
os_path >> ___hasExactlyTwoLeadingSlashes___: aPath [
	"CPython's test, for a path already known to start with a slash:
	``p[1:2] == sep and p[2:3] != sep''."

	^ (aPath @env0:size @env0:>= 2 and: [(aPath @env0:at: 2) @env0:= $/])
		and: [aPath @env0:size @env0:= 2 or: [(aPath @env0:at: 3) @env0:~= $/]]

]

{ #category : 'Grail-Path Manipulation' }
os_path >> ___headOf___: p upTo: i [
	"``head = p[:i]; if head and head != sep*len(head): head = head.rstrip(sep)''
	-- the head posixpath's dirname and split share."

	| end |
	end := i.
	[end @env0:> 0 and: [(p @env0:at: end) @env0:= $/]] @env0:whileTrue: [end := end @env0:- 1].
	"All slashes (or empty): kept whole."
	end @env0:= 0 ifTrue: [^ p @env0:copyFrom: 1 to: i].
	^ p @env0:copyFrom: 1 to: end

]

{ #category : 'Grail-Path Manipulation' }
os_path >> ___isStrict: kwargs [

	^ kwargs notNil and: [(kwargs @env0:at: 'strict' ifAbsent: [false]) ___isTruthy___]

]

{ #category : 'Grail-Path Manipulation' }
os_path >> ___joinComponents___: somedPaths [
	"Internal helper — apply Python's os.path.join semantics over
	an indexable collection of path strings.  Empty → ''; absolute
	component restarts; trailing separator avoids doubling.

	Every join spelling (1-arg, 2-arg, varargs) funnels through here, so
	coercing PathLike components once covers all of them — and
	``join(Path(dir), name)'' is the single most common way a Path reaches
	os.path at all.

	The arguments are checked as CPython 3.14's posixpath.join checks them:
	the first through os.fspath, the rest through genericpath's
	_check_arg_types, whose message names join().  They had been passed
	through unchecked, so ``join(None)'' sent collect: to nil, an error no
	``except'' catches -- which mattered once these ports became posixpath's
	own functions (#2749)."

	| result sep sepElement isBytes size paths osInst |
	osInst := os instance.
	size := somedPaths @env0:size.
	paths := Array @env0:new: size.
	1 @env0:to: size do: [:i |
		| each |
		each := somedPaths @env0:at: i.
		(i @env0:> 1 and: [((osInst ___isStrOrBytes___: each) or: [osInst ___isPathLike___: each]) not])
			ifTrue: [^ TypeError ___signal___: 'join() argument must be str, bytes, or os.PathLike object, not '''
				@env0:, (each ___pyTypeNameForError___) @env0:asString @env0:, ''''].
		paths @env0:at: i put: (osInst fspath: each)].
	(paths @env0:anySatisfy: [:p | p isKindOf: PyStrSurrogate])
		ifTrue: [^ self ___posixpath___: #join with: paths @env0:asArray].
	(paths @env0:isEmpty) ifTrue: [^ ''].
	"bytes components join as bytes, as in CPython's posixpath (#1511:
	shutil.which(b'sh', path=b'/bin') joins them), with b'/' between them --
	so the separator is tested by ELEMENT, a Character or a byte, since a
	ByteArray has neither beginsWith: nor endsWith:.  Mixing the two kinds
	is CPython's TypeError."
	isBytes := paths @env0:first @env0:isKindOf: ByteArray.
	(paths @env0:detect: [:p | (p @env0:isKindOf: ByteArray) ~~ isBytes] ifNone: [nil]) @env0:notNil
		ifTrue: [^ TypeError ___signal___: 'Can''t mix strings and bytes in path components'].
	((paths @env0:size) == 1) ifTrue: [^ paths @env0:first].
	isBytes
		ifTrue: [sepElement := 47. sep := ByteArray @env0:new: 1. sep @env0:at: 1 put: 47]
		ifFalse: [sepElement := $/. sep := '/'].
	result := paths @env0:first.
	2 @env0:to: size do: [:i |
		| each |
		each := paths @env0:at: i.
		(each @env0:notEmpty @env0:and: [(each @env0:at: 1) @env0:= sepElement]) ifTrue: [
			result := each
		] ifFalse: [
			"``result isEmpty'' is the arm that was missing.  CPython's rule is
			``elif not path or path.endswith(sep)'' -- an EMPTY accumulator
			takes the component as-is, because there is nothing to separate it
			from.  Without it join('', 'a') answered '/a', turning a RELATIVE
			path into an ABSOLUTE one, and join('', '', '') answered '/'
			instead of ''.

			Found through importlib.util >> cache_from_source, whose first
			component is the empty dirname of a bare filename: it answered
			'/__pycache__/x.pyc' for 'x.py'."
			(result @env0:isEmpty @env0:or: [result @env0:last @env0:= sepElement]) ifTrue: [
				result := result @env0:, each
			] ifFalse: [
				result := (result @env0:, sep) @env0:, each
			]
		]
	].
	^ result

]

{ #category : 'Grail-Path Manipulation' }
os_path >> ___lastIndexOf___: aCharacter in: p [
	| i |
	i := p @env0:size.
	[i @env0:> 0] @env0:whileTrue: [
		(p @env0:at: i) @env0:= aCharacter ifTrue: [^ i].
		i := i @env0:- 1].
	^ 0

]

{ #category : 'Grail-Path Manipulation' }
os_path >> ___lastSlashIn___: p [
	"The 1-based index of the last $/ in p, 0 when there is none -- CPython's
	``p.rfind(sep) + 1''."

	^ self ___lastIndexOf___: $/ in: p

]

{ #category : 'Grail-Path Manipulation' }
os_path >> ___leavesToPosixpath___: aPath [
	"Is aPath (already through os.fspath) one the Smalltalk ports here do not
	handle -- bytes, or a str holding lone surrogates -- so that the function
	answers what CPython's posixpath answers for it, through
	___posixpath___:with:?"

	^ (aPath @env0:isKindOf: ByteArray) or: [aPath isKindOf: PyStrSurrogate]

]

{ #category : 'Grail-Path Manipulation' }
os_path >> ___osGetcwdIsReplaced___ [
	"Whether a program has put a function of its own in place of os.getcwd, as
	test_posixpath's test_relpath does.  posixpath.py's abspath calls os.getcwd
	and so meets it; the port asks posix, which is another module."

	| module value |
	module := importlib ___registeredModule___: 'os' ifAbsent: [^ false].
	value := module @env0:dynamicInstVarAt: #getcwd.
	^ ((value isKindOf: BoundMethod)
		and: [value @env0:receiver == (os instance)
		and: [value @env0:selector == #getcwd]]) not

]

{ #category : 'Grail-Path Manipulation' }
os_path >> ___plainPathString___: aPath [
	"aPath reduced by os.fspath, when the result is a plain Smalltalk string the
	ports here can scan; nil for bytes or a str holding lone surrogates, both of
	which CPython's own posixpath handles instead.  Strict, as CPython is: a
	non-path is os.fspath's TypeError, not a pass-through.  The ports stay in
	Smalltalk because the Python originals measured 5-17 times slower, and
	these are called in loops."

	| p |
	p := (os instance) fspath: aPath.
	^ (p @env0:isKindOf: CharacterCollection) ifTrue: [p] ifFalse: [nil]

]

{ #category : 'Grail-Path Manipulation' }
os_path >> ___posixpath___: aName with: anArray [
	"posixpath.<aName>(*anArray): CPython's own algorithm, for the arguments
	the Smalltalk ports here leave to it.

	A str holding lone surrogates -- an undecodable filename, as os.listdir
	and os.fsdecode answer it (PEP 383) -- cannot go to posixpath as it is:
	PyStrSurrogate implements only part of the str protocol, and posixpath
	reaches for rfind, rstrip, split and the rest.  So every argument goes as
	its bytes and every str in the answer comes back decoded the same way, as
	CPython's posixpath would have answered it: its bytes branch is the same
	algorithm over the same bytes, because a ``/'' or a ``.'' is one byte in
	UTF-8 and part of no other character's encoding.  A list argument
	(commonpath, commonprefix) is converted element by element.

	The bytes are os.fsencode's, surrogateescape, whenever it can make them:
	that is the encoding an undecodable name came from, so a path built from
	one reaches the filesystem as the bytes it was read as.  It maps only
	U+DC80..U+DCFF, though, and any other surrogate -- test_filecmp's
	``'\ud834\udd1e.py''' -- raised its UnicodeEncodeError here, where
	CPython's posixpath, working on the str, answers.  Such arguments go as
	UTF-8 with surrogatepass, which holds every code point and decodes back to
	the same str."

	| surrogates errors args result |
	surrogates := anArray @env0:anySatisfy: [:a |
		(a isKindOf: PyStrSurrogate) or: [(a isKindOf: list)
			and: [a @env0:anySatisfy: [:e | e isKindOf: PyStrSurrogate]]]].
	surrogates ifFalse: [
		^ (self ___posixpathOriginal___: aName) ___pyCallValue___: anArray kw: nil].
	errors := 'surrogateescape'.
	args := [self ___posixpathArguments___: anArray errors: errors]
		@env0:on: UnicodeEncodeError
		do: [:ex | ex @env0:return: nil].
	args @env0:isNil ifTrue: [
		errors := 'surrogatepass'.
		args := self ___posixpathArguments___: anArray errors: errors].
	result := (self ___posixpathOriginal___: aName) ___pyCallValue___: args kw: nil.
	(result @env0:isKindOf: ByteArray) ifTrue: [^ result decode: 'utf-8' _: errors].
	(result isKindOf: tuple) ifTrue: [
		^ tuple @env0:withAll: (result @env0:collect: [:e |
			(e @env0:isKindOf: ByteArray) ifTrue: [e decode: 'utf-8' _: errors] ifFalse: [e]])].
	^ result

]

{ #category : 'Grail-Path Manipulation' }
os_path >> ___posixpathArguments___: anArray errors: anErrors [
	"anArray's paths as ___posixpath___:with: hands them to posixpath: each
	through os.fspath, then a str encoded as UTF-8 under anErrors -- os.fsencode
	when anErrors is surrogateescape -- and bytes as they are."

	| theOs bytes |
	theOs := os instance.
	bytes := [:aPath | | path |
		path := theOs fspath: aPath.
		(path @env0:isKindOf: ByteArray)
			ifTrue: [path]
			ifFalse: [path encode: 'utf-8' _: anErrors]].
	^ anArray @env0:collect: [:a |
		(a isKindOf: list)
			ifTrue: [list @env0:withAll: (a @env0:collect: bytes)]
			ifFalse: [bytes @env0:value: a]]

]

{ #category : 'Grail-Path Manipulation' }
os_path >> ___posixpathModule [
	"CPython's posixpath.  A Grail import is a database read, and sys.modules
	caches it per session, so asking each time costs a dictionary lookup
	after the first."

	^ (importlib @env0:___instance___) @env1:import_module: 'posixpath'

]

{ #category : 'Grail-Path Manipulation' }
os_path >> ___posixpathOriginal___: aName [
	"posixpath's own Python function aName, for an argument a port here leaves
	to CPython's algorithm.  posixpath.py puts the ports in place of the
	functions they port (its GRAIL ADAPTATION, #2749), and keeps each one it
	replaces as ``_grail_py_<name>'': reading aName itself would answer the
	port again, and the port would call itself."

	| module |
	module := self ___posixpathModule.
	^ [module @env1:___pyAttrLoad___: ('_grail_py_' @env0:, aName) @env0:asSymbol]
		@env0:on: AttributeError
		do: [:ex | ex @env0:return: (module @env1:___pyAttrLoad___: aName @env0:asSymbol)]

]

{ #category : 'Grail-Path Manipulation' }
os_path >> ___strictKeyword: kwargs [
	"strict= with the caller's own value.  It used to be ``true'' whatever
	was passed, which turned 3.14's strict=ALLOW_MISSING into strict=True:
	a missing component then raised instead of being allowed."

	^ Dictionary @env0:new
		@env0:at: 'strict' put: (kwargs @env0:at: 'strict');
		@env0:yourself

]

{ #category : 'Grail-Path Manipulation' }
os_path >> __getattr__: aName [
	"PEP 562: every name this module does not define is posixpath's, as it
	is in CPython, where os.path IS posixpath.

	This module answered only the names it had a method for, so anything
	never forwarded was an AttributeError: expandvars (which stopped
	``import pytest''), getsize, getatime, getctime, isdevdrive, samestat,
	sameopenfile and ALLOW_MISSING (#1452).  Eight forwarders would have
	fixed those and left the same trap for the next name posixpath gains.
	The module attribute read consults this only after its own lookup
	fails, so every method defined here still wins.

	A name posixpath lacks too raises posixpath's own AttributeError, whose
	message CPython gives for os.path as well."

	^ self ___posixpathModule @env1:___pyAttrLoad___: aName @env0:asSymbol

]

{ #category : 'Grail-Path Manipulation' }
os_path >> _join: positional kw: kwargs [
	"os.path.join(a, b, c, ...) — varargs form.  Python's join
	walks the positional args left-to-right.  A call with none is
	CPython's TypeError, since its signature is join(a, *p): it answered ''
	here, which test_posixpath's test_no_argument found once this became
	posixpath's own join (#2749)."

	(positional @env0:isEmpty) ifTrue: [
		^ TypeError ___signal___: 'join() missing 1 required positional argument: ''a'''].
	^ self ___joinComponents___: positional

]

{ #category : 'Grail-Path Manipulation' }
os_path >> _realpath: positional kw: kwargs [
	"os.path.realpath(filename, *, strict=False), for a call that passes a
	keyword.  CPython's pathlib resolves with ``os.path.realpath(self,
	strict=strict)'', so without this Path.resolve() matched no selector --
	and resolve() is the one call there the old hand-written pathlib had.

	strict is posixpath's own now, not a stat bolted on afterwards.  That
	matters for a symlink LOOP, which is an OSError carrying ELOOP rather
	than the FileNotFoundError a re-stat would have produced, and for a
	missing component in the MIDDLE of the path."

	| filename |

	filename := (os instance) ___requiredArgument: 'filename' at: 1 in: positional kw: kwargs for: 'realpath'.
	(self ___isStrict: kwargs) ifFalse: [^ self realpath: filename].
	"A surrogate-escaped filename goes through its bytes; see ___posixpath___:with:."
	(filename isKindOf: PyStrSurrogate) ifTrue: [
		^ (os instance) fsdecode: (self ___posixpathModule
			@env1:_realpath: { (os instance) fsencode: filename }
			kw: (self ___strictKeyword: kwargs))].
	^ self ___posixpathModule @env1:_realpath: { filename } kw: (self ___strictKeyword: kwargs)

]

{ #category : 'Grail-Path Manipulation' }
os_path >> _relpath: positional kw: kwargs [
	"os.path.relpath(path, start=...), for a call that passes a keyword.
	zoneinfo.available_timezones() calls ``relpath(fpath, start=tz_root)'',
	and without this it matched no selector (#1452)."

	| args |
	args := positional @env0:asArray.
	(kwargs notNil and: [kwargs @env0:includesKey: 'start'])
		ifTrue: [args := args @env0:, { kwargs @env0:at: 'start' }].
	"A surrogate-escaped argument goes through its bytes; see ___posixpath___:with:."
	((args @env0:anySatisfy: [:a | a isKindOf: PyStrSurrogate])
			and: [kwargs isNil or: [kwargs @env0:size @env0:<= 1]])
		ifTrue: [^ self ___posixpath___: #relpath with: args].
	^ self ___posixpathModule @env1:_relpath: positional kw: kwargs

]

{ #category : 'Grail-Path Manipulation' }
os_path >> abspath: path [
	"os.path.abspath(path) — return normalized absolute pathname.  Strict
	about what a path is, as isabs: is."

	(self ___leavesToPosixpath___: ((os instance) fspath: path))
		ifTrue: [^ self ___posixpath___: #abspath with: { path }].
	(self isabs: path) ifTrue: [^ self normpath: path].
	self ___osGetcwdIsReplaced___
		ifTrue: [^ self ___posixpath___: #abspath with: { path }].
	^ self normpath: (self join: (os instance) getcwd _: path)

]

{ #category : 'Grail-Path Manipulation' }
os_path >> basename: aPath [
	"os.path.basename(path) -- CPython's posixpath.basename: everything after the
	LAST slash, so a trailing slash yields ''.  The previous version stripped one
	trailing slash first (basename('a/') was 'a') and answered '/' for ''."

	| p |
	p := self ___plainPathString___: aPath.
	p @env0:isNil ifTrue: [^ self ___posixpath___: #basename with: { aPath }].
	^ p @env0:copyFrom: (self ___lastSlashIn___: p) @env0:+ 1 to: p @env0:size

]

{ #category : 'Grail-Path Manipulation' }
os_path >> commonpath: somePaths [
	"os.path.commonpath(paths) -- CPython's posixpath.commonpath, which Grail
	ships and which answers exactly what CPython does.

	This used to be its own Smalltalk walk, wrong four ways: two absolute
	paths with only the root in common raised ``Paths do not start from a
	common point'' (CPython answers '/'), a RELATIVE pair came back absolute
	('a/b', 'a/c' -> '/a'), mixing absolute and relative gave that same wrong
	message, and bytes failed with an uncatchable ArgumentTypeError.  The first
	one sent pytest's rootdir to the invocation directory whenever the tests
	lived under an unrelated tree -- a common ancestor of '/' is the case pytest
	tests for (is_fs_root) -- so collection walked down from '/' through every
	entry of /private/tmp: 264 of a 270s run, for 14 tests."

	^ self ___posixpath___: #commonpath with: { somePaths }

]

{ #category : 'Grail-Path Manipulation' }
os_path >> commonprefix: somePaths [
	"os.path.commonprefix(paths) — longest path prefix (char-by-char)."

	| pathsSize minLen prefix i char allMatch paths |
	paths := somePaths @env0:collect: [:p | (os instance) ___fsPath___: p].
	(paths @env0:anySatisfy: [:p | self ___leavesToPosixpath___: p])
		ifTrue: [^ self ___posixpath___: #commonprefix with: { list @env0:withAll: paths }].
	(paths @env0:isEmpty) ifTrue: [^ ''].
	pathsSize := paths @env0:size.
	(pathsSize == 1) ifTrue: [^ paths @env0:first].
	minLen := paths @env0:inject: ((paths @env0:first) @env0:size) into: [:min :p |
		(min @env0:min: (p @env0:size))
	].
	prefix := ''.
	i := 1.
	[(i @env0:<= minLen)] @env0:whileTrue: [
		char := (paths @env0:first) @env0:at: i.
		allMatch := true.
		1 @env0:to: pathsSize do: [:j |
			((((paths @env0:at: j) @env0:at: i) @env0:= char)) ifFalse: [allMatch := false]
		].
		allMatch ifTrue: [
			prefix := prefix @env0:, (char @env0:asString).
			i := i @env0:+ 1
		] ifFalse: [
			i := minLen @env0:+ 1
		]
	].
	^ prefix

]

{ #category : 'Grail-Path Manipulation' }
os_path >> dirname: aPath [
	"os.path.dirname(path) -- CPython's posixpath.dirname: everything up to the
	LAST slash, with trailing slashes stripped unless the head is ONLY slashes
	(so '//a' keeps '//').  A name with no slash has the dirname '' -- not '.',
	which is what this answered before.  SimpleHTTPRequestHandler.translate_path
	skips any component with a truthy dirname, so under '.' it skipped every
	one and served the root directory for every URL."

	| p |
	p := self ___plainPathString___: aPath.
	p @env0:isNil ifTrue: [^ self ___posixpath___: #dirname with: { aPath }].
	^ self ___headOf___: p upTo: (self ___lastSlashIn___: p)

]

{ #category : 'Grail-Path Manipulation' }
os_path >> exists: path [
	"os.path.exists(path) — delegates to os.exists."

	^ (os instance) exists: path

]

{ #category : 'Grail-Path Manipulation' }
os_path >> expanduser: aPath [
	"~ expansion via the HOME environment variable."

	| home path |
	path := (os instance) ___fsPath___: aPath.
	(self ___leavesToPosixpath___: path) ifTrue: [^ self ___posixpath___: #expanduser with: { path }].
	(path @env0:size @env0:> 0 and: [(path @env0:at: 1) @env0:= $~]) ifFalse: [^ path].
	home := System @env0:gemEnvironmentVariable: 'HOME'.
	home @env0:isNil ifTrue: [^ path].
	path @env0:size @env0:= 1 ifTrue: [^ home].
	^ home @env0:, (path @env0:copyFrom: 2 to: path @env0:size)

]

{ #category : 'Grail-Path Manipulation' }
os_path >> getmtime: path [
	"os.path.getmtime(path) — last-modification time in seconds since the epoch.
	Delegates to os, like the other filesystem queries here."

	^ (os instance) getmtime: path

]

{ #category : 'Grail-Initialization' }
os_path >> initialize [
	"Module-level constants matching CPython's posixpath:
	  altsep — alternative separator (None on POSIX, '/' on Windows
	    when sep is '\\'); Grail assumes posix so this is None.
	  sep — primary separator '/'.
	  pathsep — list-separator ':' for PATH-style env vars.
	  extsep — file extension delimiter '.'.
	  defpath — default search path for execvpe.
	  devnull — '/dev/null' on POSIX.
	  supports_unicode_filenames — whether the filesystem is known to accept
	    arbitrary Unicode names.  NOT a constant: CPython's posixpath says
	    ``supports_unicode_filenames = (sys.platform == 'darwin')'', so it is
	    True on macOS and False on Linux, and the same test is made here off
	    the same GemStone osName that sys.platform itself is derived from.
	    Hardcoding either value would be right on one platform and wrong on
	    the other, and Grail runs on both.
	    test_sax reads it at import time to decide whether to run its
	    non-ascii-filename cases, and an ABSENT attribute is not the same as
	    a False one -- it raised AttributeError and took the whole module
	    down with it.
	Werkzeug.utils.secure_filename iterates ``os.sep, os.path.altsep''
	to strip path separators from uploaded filenames."

	self @env0:dynamicInstVarAt: #supports_unicode_filenames
		put: ((System @env0:gemVersionAt: #osName) @env0:= 'Darwin').
	self @env0:dynamicInstVarAt: #altsep put: None.
	self @env0:dynamicInstVarAt: #sep put: '/'.
	self @env0:dynamicInstVarAt: #curdir put: '.'.
	self @env0:dynamicInstVarAt: #pardir put: '..'.
	self @env0:dynamicInstVarAt: #pathsep put: ':'.
	self @env0:dynamicInstVarAt: #extsep put: '.'.
	self @env0:dynamicInstVarAt: #defpath put: '/bin:/usr/bin'.
	self @env0:dynamicInstVarAt: #devnull put: '/dev/null'

]

{ #category : 'Grail-Path Manipulation' }
os_path >> isabs: aPath [
	"os.path.isabs(path) — True if path is absolute.  The path is read
	strictly, by os.fspath, as CPython's is: a None or an int was handed on
	to beginsWith:, an error no ``except'' catches."

	| path |
	path := (os instance) fspath: aPath.
	(self ___leavesToPosixpath___: path) ifTrue: [^ self ___posixpath___: #isabs with: { path }].
	^ path @env0:beginsWith: '/'

]

{ #category : 'Grail-Path Manipulation' }
os_path >> isdir: path [
	"os.path.isdir(path) — delegates to os.isdir."

	^ (os instance) isdir: path

]

{ #category : 'Grail-Path Manipulation' }
os_path >> isfile: path [
	"os.path.isfile(path) — delegates to os.isfile."

	^ (os instance) isfile: path

]

{ #category : 'Grail-Path Predicates' }
os_path >> isjunction: path [
	"os.path.isjunction(path) -- FALSE everywhere off Windows, which is what
	CPython answers here too, after coercing the argument.  Path.is_junction()
	is this call.  posixpath re-exports genericpath's, so the coercion (and so
	the TypeError for a non-path) is CPython's rather than a bare ``^ false''."

	^ self ___posixpath___: #isjunction with: { path }

]

{ #category : 'Grail-Path Manipulation' }
os_path >> islink: path [
	"os.path.islink(path) — true iff path names a symbolic link.

	Unlike isdir/isfile this has no ``os.islink'' counterpart to delegate to,
	because CPython has none either: islink lives on os.path alone.  The
	primitive is os >> ___isLink___:, which lstats rather than stats -- stat
	follows the link and would report the target's type."

	^ (os instance) ___isLink___: path

]

{ #category : 'Grail-Path Predicates' }
os_path >> ismount: path [
	"os.path.ismount(path) -- CPython's own, which compares the path's device
	and inode against its parent's.  Path.is_mount() is this call, and there is
	no primitive to shortcut it with: what it needs is os.lstat, os.fspath and
	realpath, all of which Grail has."

	^ self ___posixpath___: #ismount with: { path }

]

{ #category : 'Grail-Path Manipulation' }
os_path >> join: paths [
	"os.path.join(path) — 1-arg form.  Python's os.path.join is
	variadic; this entry matches the ``join(arg)'' call shape and
	answers os.fspath(arg), as CPython does.  Variadic calls
	``join(a, b, c)'' go through ``_join:kw:'' (2+ positional args).

	It used to join the ELEMENTS of a list or tuple, which CPython refuses
	(``join(['a', 'b'])'' is os.fspath's TypeError), and to hand any other
	non-string to the joiner, where None was an uncatchable error (#2749)."

	((paths isKindOf: CharacterCollection) or: [self ___leavesToPosixpath___: paths]) ifTrue: [^ paths].
	^ self ___joinComponents___: { paths }

]

{ #category : 'Grail-Path Manipulation' }
os_path >> join: aPath _: anotherPath [
	"os.path.join(a, b) — 2-arg fast path.  Joins two path strings
	with the standard separator semantics: if ``anotherPath''
	starts with ``/'' it replaces ``aPath''; if ``aPath'' ends with
	``/'' the separator isn't doubled."

	^ self ___joinComponents___: (Array @env0:with: aPath with: anotherPath)

]

{ #category : 'Grail-Path Manipulation' }
os_path >> lexists: path [
	"os.path.lexists(path) -- true when path exists, a BROKEN symbolic link
	included: CPython lstats rather than stats, so the link itself is enough.
	Only OSError and ValueError mean no, as in CPython.  CPython's glob binds
	this in a class body (_StringGlobber.lexists), so without it glob -- and
	pathlib, which imports glob -- could not even be imported."

	^ [(os instance) lstat: path.
		true]
			@env0:on: (OSError @env0:, ValueError)
			do: [:ex | ex @env0:return: false]

]

{ #category : 'Grail-Path Manipulation' }
os_path >> normcase: aPath [
	"POSIX normcase is the identity (case is significant) — but it still has
	to answer a STRING for a PathLike argument, as CPython's does, and refuse
	anything that is no path, which it does through os.fspath."

	^ (os instance) fspath: aPath

]

{ #category : 'Grail-Path Manipulation' }
os_path >> normpath: aPath [
	"os.path.normpath(path) -- CPython's posixpath.normpath, component by
	component.  EXACTLY two leading slashes survive (POSIX leaves '//'
	implementation-defined, so CPython keeps it); one or three-plus collapse to
	one.  A leading '..' survives only in a RELATIVE path.  The previous version
	collapsed '//a' to '/a' along with the rest."

	| p initialSlashes comps newComps out |
	p := self ___plainPathString___: aPath.
	p @env0:isNil ifTrue: [^ self ___posixpath___: #normpath with: { aPath }].
	p @env0:isEmpty ifTrue: [^ '.'].
	initialSlashes := 0.
	(p @env0:at: 1) @env0:= $/ ifTrue: [
		initialSlashes := (self ___hasExactlyTwoLeadingSlashes___: p)
			ifTrue: [2] ifFalse: [1]].
	comps := OrderedCollection @env0:new.
	self ___componentsOf___: p do: [:c | comps @env0:add: c].
	newComps := OrderedCollection @env0:new.
	comps @env0:do: [:comp |
		(comp @env0:isEmpty or: [comp @env0:= '.']) ifFalse: [
			((comp @env0:= '..') @env0:not
				or: [(initialSlashes @env0:= 0 and: [newComps @env0:isEmpty])
				or: [newComps @env0:notEmpty and: [newComps @env0:last @env0:= '..']]])
				ifTrue: [newComps @env0:add: comp]
				ifFalse: [newComps @env0:notEmpty ifTrue: [newComps @env0:removeLast]]]].
	out := p @env0:copyFrom: 1 to: 0.
	initialSlashes @env0:timesRepeat: [out := out @env0:, '/'].
	newComps @env0:doWithIndex: [:comp :k |
		k @env0:> 1 ifTrue: [out := out @env0:, '/'].
		out := out @env0:, comp].
	^ out @env0:isEmpty ifTrue: ['.'] ifFalse: [out]

]

{ #category : 'Grail-Path Manipulation' }
os_path >> realpath: path [
	"CPython's own posixpath.realpath, which Grail already ships and which
	already works here: pathlib imports posixpath, so the module is in the
	tree and exercised.  This answered ``abspath'' instead -- no link
	resolved at all -- which is what Path.resolve() inherited.

	DELEGATED rather than rewritten.  Resolving is not one readlink: it is a
	component-by-component walk that re-resolves each link against the
	directory holding it, unwinds ``..'' AFTER following, and has to notice a
	symlink LOOP and answer differently for strict.  A second copy of that
	algorithm beside the one in the tree would be a second thing to get
	wrong.

	os.lstat encodes the path the filesystem's way, and CPython's realpath lets
	that UnicodeEncodeError through.  So a surrogate surrogateescape cannot map
	is refused here, as _realpath:kw: refuses it, before ___posixpath___:with:
	could carry it as surrogatepass and resolve a path no lstat can be handed."

	| filename |
	filename := (os instance) fspath: path.
	(filename isKindOf: PyStrSurrogate) ifTrue: [(os instance) fsencode: filename].
	^ self ___posixpath___: #realpath with: { filename }

]

{ #category : 'Grail-Path Manipulation' }
os_path >> relpath: path [
	"os.path.relpath(path, start=os.curdir) -- CPython's own.  Missing
	entirely before, and it is not a shortening of abspath: the two paths are
	split, their common prefix dropped, and one ``..'' emitted per remaining
	component of start."

	^ self ___posixpath___: #relpath with: { path }

]

{ #category : 'Grail-Path Manipulation' }
os_path >> relpath: path _: start [

	^ self ___posixpath___: #relpath with: { path. start }

]

{ #category : 'Grail-Path Manipulation' }
os_path >> samefile: aPath _: anotherPath [
	"os.path.samefile(path1, path2) -- the same inode on the same device, as
	CPython's samestat decides it."

	^ (self ___fileIdentityOf___: aPath) @env0:= (self ___fileIdentityOf___: anotherPath)

]

{ #category : 'Grail-Path Manipulation' }
os_path >> split: aPath [
	"os.path.split(path) -- (dirname, basename), as CPython computes them, so
	``head + sep + tail'' round-trips.  split('/a') was ('', 'a') before, and a
	doubled slash was dropped from the head."

	| p i |
	p := self ___plainPathString___: aPath.
	p @env0:isNil ifTrue: [^ self ___posixpath___: #split with: { aPath }].
	i := self ___lastSlashIn___: p.
	^ tuple @env0:with: (self ___headOf___: p upTo: i)
		with: (p @env0:copyFrom: i @env0:+ 1 to: p @env0:size)

]

{ #category : 'Grail-Path Manipulation' }
os_path >> splitdrive: aPath [
	"os.path.splitdrive(path) -- POSIX has no drives, so the drive is always
	empty.  Strict about what a path is: a None came back as ('', None)."

	| path |
	path := (os instance) fspath: aPath.
	(self ___leavesToPosixpath___: path) ifTrue: [^ self ___posixpath___: #splitdrive with: { path }].
	^ tuple @env0:with: '' with: path

]

{ #category : 'Grail-Path Manipulation' }
os_path >> splitext: aPath [
	"os.path.splitext(path) -- genericpath._splitext.  The extension starts at
	the last dot of the last component, unless everything before that dot in
	the component is also dots: '.b' and '..b' have no extension.  A trailing
	dot IS one ('a.' is ('a', '.')), and a dotfile in a subdirectory
	('a/.b') has none -- the version this replaces had both of those backwards."

	| p sepIndex dotIndex i |
	p := self ___plainPathString___: aPath.
	p @env0:isNil ifTrue: [^ self ___posixpath___: #splitext with: { aPath }].
	sepIndex := self ___lastSlashIn___: p.
	dotIndex := self ___lastIndexOf___: $. in: p.
	dotIndex @env0:> sepIndex ifTrue: [
		i := sepIndex @env0:+ 1.
		[i @env0:< dotIndex] @env0:whileTrue: [
			(p @env0:at: i) @env0:= $. ifFalse: [
				^ tuple @env0:with: (p @env0:copyFrom: 1 to: dotIndex @env0:- 1)
					with: (p @env0:copyFrom: dotIndex to: p @env0:size)].
			i := i @env0:+ 1]].
	^ tuple @env0:with: p with: (p @env0:copyFrom: 1 to: 0)

]

{ #category : 'Grail-Path Manipulation' }
os_path >> splitroot: aPath [
	"os.path.splitroot(path) -- (drive, root, tail).  Exactly two leading slashes
	are a root of their own: POSIX leaves a leading ``//'' implementation-defined,
	and CPython keeps it rather than collapsing it to ``/''.  Strict about
	what a path is, as isabs: is."

	| path |

	path := (os instance) fspath: aPath.
	(self ___leavesToPosixpath___: path) ifTrue: [^ self ___posixpath___: #splitroot with: { path }].
	(path @env0:beginsWith: '/') ifFalse: [^ tuple @env0:with: '' with: '' with: path].
	(self ___hasExactlyTwoLeadingSlashes___: path)
		ifTrue: [^ tuple @env0:with: '' with: '//' with: (path @env0:copyFrom: 3 to: path @env0:size)].
	^ tuple @env0:with: '' with: '/' with: (path @env0:copyFrom: 2 to: path @env0:size)

]

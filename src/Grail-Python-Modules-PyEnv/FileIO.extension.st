Extension { #name : 'FileIO' }

{ #category : 'Grail-Opening' }
FileIO class >> ___badModeMessage [

	^ 'Must have exactly one of create/read/write/append mode and at most one plus'

]

{ #category : 'Grail-Opening' }
FileIO class >> ___binaryModeOf___: aMode [

	"The binary open() mode -- 'rb', 'wb', 'ab' or 'xb', with a '+' -- that a
	FileIO mode asks for, parsed as _io_FileIO___init___impl parses it
	(Modules/_io/fileio.c:327-373), in its own words: one of r, w, a and x, at
	most one +, any number of b, and no other letter."

	| access plus |

	access := ''.
	plus := ''.
	aMode @env0:do: [:character |
		('rwaxb+' @env0:includes: character) ifFalse: [
			^ ValueError ___signal___: (self ___invalidModeMessageFor: aMode)].
		('rwax' @env0:includes: character) ifTrue: [
			access := access @env0:copyWith: character].
		character @env0:= $+ ifTrue: [plus := plus @env0:copyWith: character].
		(access @env0:size @env0:> 1 @env0:or: [plus @env0:size @env0:> 1]) ifTrue: [
			^ ValueError ___signal___: self ___badModeMessage]].
	access @env0:isEmpty ifTrue: [^ ValueError ___signal___: self ___badModeMessage].
	^ access @env0:, 'b' @env0:, plus

]

{ #category : 'Grail-Opening' }
FileIO class >> ___checkDescriptorToOpen___: aDescriptor named: aName [

	"fileio.c:470-497: a descriptor fstat finds not open is EBADF, any other
	failure of fstat is tolerated, and a directory is EISDIR, naming the file as
	it was given."

	| status |

	status := (os instance) ___fstatOrErrno___: aDescriptor.
	status @env0:= 9 ifTrue: [^ (os instance) ___signalErrno: 9].
	((status @env0:isKindOf: GsFileStat) @env0:and: [status @env0:isDirectory]) ifTrue: [
		^ (os instance) ___signalErrno: 21 filename: aName]

]

{ #category : 'Grail-Opening' }
FileIO class >> ___closedFileMessage [
	"CPython's raw file says it without a full stop (Modules/_io/fileio.c:588)."

	^ 'I/O operation on closed file'

]

{ #category : 'Grail-Opening' }
FileIO class >> ___closeOwnedDescriptor___: aDescriptor [
	"Close aDescriptor through the open Grail file whose fileno() handed it out,
	and answer whether there was one.  os.close(f.fileno()) arrives here: the
	descriptor is that file's GsFile's, so the GsFile is what closes it, and the
	file stays open over nothing (see FileIO >> ___checkDescriptor___)."

	| owner gsfile |
	owner := self ___fdOwners___ @env0:at: aDescriptor ifAbsent: [^ false].
	self ___fdOwners___ @env0:removeKey: aDescriptor.
	(owner @env0:dynamicInstVarAt: #_closed) == true ifTrue: [^ false].
	gsfile := owner @env0:dynamicInstVarAt: #_gsfile.
	gsfile @env0:fileDescriptor @env0:= aDescriptor ifFalse: [^ false].
	gsfile @env0:close.
	^ true

]

{ #category : 'Grail-Opening' }
FileIO class >> ___codecText___: aFileIO mode: modeArg encoding: encodingArg errors: errorsArg newline: newlineArg [
	"_pyio's TextIOWrapper over an open binary file, with ``mode'' set as
	CPython's open() sets it.  An encoding the codec registry does not know
	raises LookupError from here, and the binary file is closed first."

	| text |
	text := [((io instance) ___pyioClass___: #'TextIOWrapper')
			@env1:value: { aFileIO.
				(encodingArg == nil) ifTrue: [None] ifFalse: [encodingArg].
				(errorsArg == nil) ifTrue: [None] ifFalse: [errorsArg].
				(newlineArg == nil) ifTrue: [None] ifFalse: [newlineArg] }
			value: nil]
		@env0:ifCurtailed: [aFileIO close].
	text @env1:__setattr__: 'mode' _: modeArg.
	^ text

]

{ #category : 'Grail-Opening' }
FileIO class >> ___construct___: fileArg mode: modeArg [
	"``io.FileIO(name, mode)'': open the file and answer an instance OF SELF.

	Distinct from ___open___:mode:encoding: in three ways that all matter.

	It answers an instance of SELF, not of FileIO, so a SUBCLASS gets its own
	class -- which is the whole point.  test_wave's ``class UnseekableIO(
	io.FileIO)'' overrides tell/seek to raise, and 20 of its tests need it.
	Before this, FileIO had NO Python-visible constructor at all: ``io.FileIO(p,
	'rb')'' raised ``FileIO() takes wrong number of arguments'' -- while the
	SUBCLASS call silently answered an UNINITIALISED instance, because the call
	protocol fell back to plain ``new'' when it found no constructor.  The failure
	then surfaced far away, as ``nil does not understand #close'', naming neither
	the class nor the missing constructor.

	It is ALWAYS BINARY.  CPython's FileIO is a raw byte stream: it takes 'r',
	'w', 'x', 'a' and '+', ignores a 'b', and rejects 't' -- ``io.FileIO(p, 'rt')''
	is a ValueError there.  Text decoding is TextIOWrapper's job.

	And ``mode'' reports NORMALISED, with the 'b' put back and '+' last:
	CPython answers 'rb' for 'r' and 'rb+' for 'r+'."

	^ self @env0:new ___openInto___: fileArg mode: modeArg

]

{ #category : 'Grail-Opening' }
FileIO class >> ___descriptorIn___: aFile [

	"The descriptor ``io.FileIO(file)'' is made over, or nil when file is a path
	to open (fileio.c:279-291): an int, or a bool, which warns as os's
	descriptor arguments do.  An int no C int holds is no descriptor, so the
	path conversion refuses it, and a negative one is refused here."

	| descriptor |

	((aFile @env0:isKindOf: Integer) @env0:or: [aFile @env0:isKindOf: Boolean]) ifFalse: [^ nil].
	descriptor := [(os instance) ___fileDescriptorArgument___: aFile]
		@env0:on: OverflowError
		do: [:error | error @env0:return: nil].
	descriptor == nil ifTrue: [^ nil].
	descriptor @env0:< 0 ifTrue: [^ ValueError ___signal___: self ___negativeDescriptorMessage].
	^ descriptor

]

{ #category : 'Grail-Opening' }
FileIO class >> ___fdOwners___ [
	"descriptor -> the Grail file whose fileno() handed it out, this session.
	Per session, as the descriptors are: they belong to this gem's process."

	^ SessionTemps @env0:current
		@env0:at: #'Grail_io_fd_owners'
		ifAbsentPut: [IntegerKeyValueDictionary @env0:new]

]

{ #category : 'Grail-Opening' }
FileIO class >> ___filenoUnavailableMessage [
	^ 'fileno() is unavailable for this file'

]

{ #category : 'Grail-Opening' }
FileIO class >> ___fileOver___: aDescriptor [

	"What a file over aDescriptor reads and writes through: the GsFile under the
	open Grail file whose fileno() handed it out, so that the two share a
	position as two files over one descriptor do, or else a DescriptorFile."

	(self ___isOpenOwnedDescriptor___: aDescriptor) ifTrue: [
		^ (self ___fdOwners___ @env0:at: aDescriptor) @env0:dynamicInstVarAt: #_gsfile].
	^ DescriptorFile @env0:on: aDescriptor

]

{ #category : 'Grail-Opening' }
FileIO class >> ___invalidModeMessageFor: aMode [

	^ 'invalid mode: ' @env0:, aMode

]

{ #category : 'Grail-Opening' }
FileIO class >> ___isOpenOwnedDescriptor___: aDescriptor [
	"Whether aDescriptor is the one under an open Grail file whose fileno()
	handed it out."

	| owner |
	owner := self ___fdOwners___ @env0:at: aDescriptor ifAbsent: [^ false].
	(owner @env0:dynamicInstVarAt: #_closed) == true ifTrue: [^ false].
	^ (owner @env0:dynamicInstVarAt: #_gsfile) @env0:fileDescriptor @env0:= aDescriptor

]

{ #category : 'Grail-Opening' }
FileIO class >> ___legalNewline___: aNewline [
	"None, '', '\n', '\r' or '\r\n': the values CPython's TextIOWrapper
	accepts (textio.c, validate_newline).  The type was checked already."

	| lf cr |
	(aNewline == nil @env0:or: [aNewline == None]) ifTrue: [^ true].
	lf := String @env0:with: Character @env0:lf.
	cr := String @env0:with: Character @env0:cr.
	^ aNewline @env0:isEmpty
		@env0:or: [(aNewline @env0:= lf)
		@env0:or: [(aNewline @env0:= cr)
		@env0:or: [aNewline @env0:= (cr @env0:, lf)]]]

]

{ #category : 'Grail-Opening' }
FileIO class >> ___nativeEncoding___: anEncoding errors: anErrors [
	"The encoding Grail's own TextIOWrapper decodes for this open(), or nil
	when the file needs _pyio's (see ___open___:mode:encoding:errors:...).
	Only strict error handling is native: every other handler needs the
	codec."

	| e |
	(anErrors == nil @env0:or: [anErrors == None @env0:or: [
		(anErrors isKindOf: CharacterCollection) @env0:and: [anErrors @env0:= 'strict']]])
			ifFalse: [^ nil].
	(anEncoding == nil @env0:or: [anEncoding == None]) ifTrue: [^ 'utf-8'].
	(anEncoding isKindOf: CharacterCollection) ifFalse: [
		TypeError ___signal___: 'open() argument ''encoding'' must be str or None'].
	e := anEncoding @env0:asLowercase.
	((e @env0:= 'utf-8') @env0:or: [e @env0:= 'utf8']) ifTrue: [^ 'utf-8'].
	((e @env0:= 'latin-1') @env0:or: [(e @env0:= 'latin1') @env0:or: [(e @env0:= 'iso-8859-1') @env0:or: [e @env0:= 'l1']]]) ifTrue: [^ 'latin-1'].
	((e @env0:= 'iso-8859-15') @env0:or: [(e @env0:= 'iso8859-15') @env0:or: [(e @env0:= 'iso8859_15')
		@env0:or: [(e @env0:= 'latin-9') @env0:or: [(e @env0:= 'latin9') @env0:or: [e @env0:= 'l9']]]]])
			ifTrue: [^ 'iso-8859-15'].
	^ nil

]

{ #category : 'Grail-Opening' }
FileIO class >> ___nativeNewline___: aNewline [
	"Whether Grail's own TextIOWrapper reads and writes this newline
	argument: None and '' (universal newlines) and '\n'.  '\r' and '\r\n'
	translate each \n written, and end a line only at themselves, and are
	_pyio's TextIOWrapper's, as is a value it refuses."

	(aNewline == nil @env0:or: [aNewline == None]) ifTrue: [^ true].
	(aNewline isKindOf: CharacterCollection) ifFalse: [^ false].
	^ aNewline @env0:isEmpty
		@env0:or: [aNewline @env0:size @env0:= 1 @env0:and: [(aNewline @env0:at: 1) == Character @env0:lf]]

]

{ #category : 'Grail-Opening' }
FileIO class >> ___negativeDescriptorMessage [

	^ 'negative file descriptor'

]

{ #category : 'Grail-Private' }
FileIO class >> ___notOpenForReadingMessage [

	^ 'File not open for reading'

]

{ #category : 'Grail-Private' }
FileIO class >> ___notOpenForWritingMessage [

	^ 'File not open for writing'

]

{ #category : 'Grail-Attribute Access' }
FileIO class >> ___notWritableMessageFor: anAttributeName [

	^ 'attribute ''' @env0:, anAttributeName @env0:asString
		@env0:, ''' of ''_io.FileIO'' objects is not writable'

]

{ #category : 'Grail-Opening' }
FileIO class >> ___open___: fileArg mode: modeArg encoding: encodingArg [
	"open(file, mode, encoding=encoding) with every later argument at its
	default."

	^ self ___open___: fileArg mode: modeArg encoding: encodingArg
		errors: nil newline: nil closefd: true

]

{ #category : 'Grail-Opening' }
FileIO class >> ___open___: fileArg mode: modeArg encoding: encodingArg errors: errorsArg newline: newlineArg closefd: closefdArg [
	"Master entry point behind the open() builtin and io.open().
	Parses the Python mode string, maps it to a GsFile fopen mode
	(always with 'b' - decoding is the TextIOWrapper's job), and
	answers a FileIO (binary) or TextIOWrapper (text) instance.

	TEXT MODE HAS TWO IMPLEMENTATIONS.  Grail's own TextIOWrapper decodes
	three encodings over the GsFile directly -- UTF-8, latin-1 and latin-9
	-- strictly, and that is what nearly every open() asks for.  Anything
	else (another encoding, or an errors handler other than strict) answers
	_pyio's TextIOWrapper over the binary file, which is how CPython's
	open() is built and which has the whole codec registry behind it.  Those
	arguments used to be dropped or refused: errors=xmlcharrefreplace was
	ignored, so a latin-1 file raised UnicodeEncodeError at the first
	character outside it; utf-16 and utf-8-sig were LookupError; and ascii
	silently wrote UTF-8.  test_sax's ParseTest writes its fixtures with
	each of these.

	``file'' may also be a descriptor, as in CPython -- see
	___openDescriptor___:."

	| file mode hasR hasW hasA hasX hasPlus hasB hasT count gsMode gsfile inst fd native errName errno |
	file := fileArg.
	fd := nil.
	(file isKindOf: CharacterCollection) ifFalse: [
		(file isKindOf: Integer)
			ifTrue: [fd := file]
			ifFalse: [
				"The path converter CPython's open() uses (PEP 519): a str, a
				bytes, or what a PathLike's __fspath__ answers -- anything else
				is the TypeError os.fspath raises.  It used to be opened under
				its __str__, so ``open([])'' looked for a file named '[]' and
				raised FileNotFoundError (test_fileio testWarnings).

				A bytes path is a filesystem name in the filesystem encoding, as
				os.fsdecode reads it (test_sax test_expat_binary_file_bytes_name);
				the file's NAME stays the bytes, as in CPython.  A
				surrogate-escaped str stays a str: the primitives below get its
				exact bytes through ___primPath___:."
				file := (os instance) fspath: file.
				(file isKindOf: ByteArray) ifTrue: [
					file := (os instance) fsdecode: file]]].
	"AN EMBEDDED NUL IS A BAD ARGUMENT, not a missing file.  A path cannot
	hold one -- the OS call takes a NUL-terminated string, so everything after
	it is silently dropped -- and CPython refuses up front with ``ValueError:
	embedded null byte''.

	Grail passed it through, and the open then failed as a FileNotFoundError
	naming a path the caller did not ask for (the truncated one).  Wrong
	exception for the wrong reason: a caller catching FileNotFoundError to
	CREATE the file would go on to create it under the truncated name.
	test_builtin test_open checks the str and the bytes spelling."
	(fd == nil @env0:and: [(FileIO ___pathHasNul___: file) @env0:or: [FileIO ___pathHasNul___: fileArg]]) ifTrue: [
		^ ValueError ___signal___: 'embedded null byte'].
	(fd == nil @env0:and: [closefdArg ___isTruthy___ @env0:not]) ifTrue: [
		^ ValueError ___signal___: 'Cannot use closefd=False with file name'].
	mode := (modeArg == nil @env0:or: [modeArg == None]) ifTrue: ['r'] ifFalse: [modeArg].
	(mode isKindOf: CharacterCollection) ifFalse: [
		TypeError ___signal___: 'open() argument ''mode'' must be str'].
	(newlineArg == nil @env0:or: [newlineArg == None
		@env0:or: [newlineArg isKindOf: CharacterCollection]]) ifFalse: [
			TypeError ___signal___: 'open() argument ''newline'' must be str or None, not '
				@env0:, (bytes ___pyTypeNameOf___: newlineArg)].
	hasR := false. hasW := false. hasA := false. hasX := false.
	hasPlus := false. hasB := false. hasT := false.
	mode @env0:do: [:c |
		c @env0:= $r ifTrue: [hasR := true]
		ifFalse: [c @env0:= $w ifTrue: [hasW := true]
		ifFalse: [c @env0:= $a ifTrue: [hasA := true]
		ifFalse: [c @env0:= $x ifTrue: [hasX := true]
		ifFalse: [c @env0:= $+ ifTrue: [hasPlus := true]
		ifFalse: [c @env0:= $b ifTrue: [hasB := true]
		ifFalse: [c @env0:= $t ifTrue: [hasT := true]
		ifFalse: [ValueError ___signal___: ('invalid mode: ''' @env0:, mode @env0:, '''')]]]]]]]].
	count := 0.
	hasR ifTrue: [count := count @env0:+ 1].
	hasW ifTrue: [count := count @env0:+ 1].
	hasA ifTrue: [count := count @env0:+ 1].
	hasX ifTrue: [count := count @env0:+ 1].
	(hasB @env0:and: [hasT]) ifTrue: [
		ValueError ___signal___: 'can''t have text and binary mode at once'].
	count @env0:= 1 ifFalse: [
		ValueError ___signal___: 'must have exactly one of create/read/write/append mode'].
	(hasB @env0:and: [(encodingArg == nil @env0:or: [encodingArg == None]) @env0:not]) ifTrue: [
		ValueError ___signal___: 'binary mode doesn''t take an encoding argument'].
	(hasB @env0:and: [(errorsArg == nil @env0:or: [errorsArg == None]) @env0:not]) ifTrue: [
		ValueError ___signal___: 'binary mode doesn''t take an errors argument'].
	(hasB @env0:and: [(newlineArg == nil @env0:or: [newlineArg == None]) @env0:not]) ifTrue: [
		ValueError ___signal___: 'binary mode doesn''t take a newline argument'].
	"``== true'' on every GsFile predicate here.  BOTH answer nil rather
	than false when the probe itself errors -- and a path whose PARENT is a
	plain file makes that ordinary (``open(''grail/x.txt'')'', where ./grail
	is the CLI shell script, stats with ENOTDIR).  A nil reaching an inlined
	ifTrue:/and:/not: raised ImproperOperation (error 2085, ``Expected nil
	to be a Boolean''), which no ``except OSError'' can catch, instead of
	the NotADirectoryError CPython raises.  ``== true'' alone also subsumes
	the old existsOnServer: pre-guard: isServerDirectory: answers nil for a
	path that is not there, which is not true."
	native := hasB ifTrue: [nil] ifFalse: [
		FileIO ___nativeEncoding___: encodingArg errors: errorsArg].
	(native ~~ nil @env0:and: [(FileIO ___nativeNewline___: newlineArg) @env0:not]) ifTrue: [
		native := nil].
	fd == nil ifFalse: [
		(hasB @env0:not @env0:and: [(FileIO ___legalNewline___: newlineArg) @env0:not]) ifTrue: [
			^ ValueError ___signal___: 'illegal newline value: ' @env0:, newlineArg].
		^ FileIO ___openDescriptor___: fd mode: mode binary: hasB
			readable: ((hasR) @env0:or: [hasPlus])
			writable: ((hasR @env0:not) @env0:or: [hasPlus])
			native: native encoding: encodingArg errors: errorsArg
			newline: newlineArg closefd: closefdArg].
	"An error names the argument as given -- bytes stay bytes -- as CPython's
	open() does."
	errName := (fileArg isKindOf: ByteArray) ifTrue: [fileArg] ifFalse: [file].
	((GsFile @env0:isServerDirectory: ((os instance) ___primPath___: file)) == true) ifTrue: [
		(os instance) ___signalErrno: 21 filename: errName].
	hasX ifTrue: [
		((GsFile @env0:existsOnServer: ((os instance) ___primPath___: file)) == true) ifTrue: [
			(os instance) ___signalErrno: 17 filename: errName]].
	gsMode := hasR ifTrue: ['r'] ifFalse: [hasA ifTrue: ['a'] ifFalse: ['w']].
	hasPlus ifTrue: [gsMode := gsMode @env0:, '+'].
	gsMode := gsMode @env0:, 'b'.
	gsfile := GsFile @env0:openOnServer: ((os instance) ___primPath___: file) mode: gsMode.
	gsfile == nil ifTrue: [
		"Ask STAT why, rather than re-testing existence: os >>
		___statOrSignal___: already raises the errno as CPython does (ENOENT
		-> FileNotFoundError, ENOTDIR -> NotADirectoryError, EACCES ->
		PermissionError, each carrying errno, strerror and filename), so a
		shadowed path reports what is actually wrong instead of ``No such
		file''.  It raises whenever the stat fails;
		reaching past it means the file IS there and the open failed for
		another reason."
		errno := GsFile @env0:stat: ((os instance) ___primPath___: file) isLstat: false.
		(errno @env0:isKindOf: SmallInteger) ifTrue: [
			"A file that is not there may be one being CREATED, and why that
			failed is open(2)'s to say: macOS refuses a name that is not UTF-8
			with EILSEQ, which the stat reports as ENOENT."
			(hasR @env0:not and: [errno @env0:= 2]) ifTrue: [
				errno := (os instance) ___errnoOfOpening: file mode: gsMode.
				errno @env0:= 0 ifTrue: [errno := 2]].
			^ (os instance) ___signalErrno: errno filename: errName].
		OSError ___signal___: ('could not open file: ' @env0:, ((builtins @env0:___instance___) repr: errName) @env0:asString)].
	(hasB @env0:not @env0:and: [(FileIO ___legalNewline___: newlineArg) @env0:not]) ifTrue: [
		"CPython's open() makes the file, then its TextIOWrapper refuses the
		value and the file is closed: the file is left behind."
		gsfile @env0:close.
		^ ValueError ___signal___: 'illegal newline value: ' @env0:, newlineArg].
	inst := ((hasB @env0:or: [native == nil]) ifTrue: [FileIO] ifFalse: [TextIOWrapper]) @env0:new.
	inst ___initGsFile___: gsfile
		name: ((fileArg isKindOf: ByteArray) ifTrue: [fileArg] ifFalse: [file])
		mode: mode
		readable: ((hasR) @env0:or: [hasPlus])
		writable: ((hasR @env0:not) @env0:or: [hasPlus]).
	hasB ifTrue: [^ inst ___renormaliseMode___].
	native == nil ifTrue: [
		^ FileIO ___codecText___: inst mode: mode encoding: encodingArg
			errors: errorsArg newline: newlineArg].
	inst @env0:dynamicInstVarAt: #_encoding put: native.
	inst @env0:dynamicInstVarAt: #_newline put: (newlineArg == None ifTrue: [nil] ifFalse: [newlineArg]).
	^ inst

]

{ #category : 'Grail-Opening' }
FileIO class >> ___openCompressedPath___: fileArg mode: modeArg [
	"Backing for gzip.open / gzip.compress / gzip.decompress: a file
	object whose GsFile transparently reads/writes gzip framing
	(GsFile openOnServerCompressed:mode:).  Python modes rb/wb/ab
	(binary) and rt/wt/at (text, utf-8).  The instance is flagged
	#_streamOnly: fileSize reports the COMPRESSED size, so full reads
	must chunk to EOF and seek/tell are unreliable."

	| file mode reading binary base gsfile inst |
	file := fileArg.
	(file isKindOf: CharacterCollection) ifFalse: [file := file __str__].
	mode := (modeArg == nil @env0:or: [modeArg == None]) ifTrue: ['rb'] ifFalse: [modeArg].
	binary := (mode @env0:includes: $t) @env0:not.
	reading := mode @env0:includes: $r.
	base := reading
		ifTrue: ['rb']
		ifFalse: [(mode @env0:includes: $a) ifTrue: ['ab'] ifFalse: ['wb']].
	"``~~ true'', not ``not'': existsOnServer: answers nil when the probe
	errors, and nil ``not'' is error 2085 (see ___open___).  The stat call
	then reports WHICH error -- ENOENT, ENOTDIR, EACCES -- as the matching
	OSError subclass."
	((GsFile @env0:existsOnServer: file) ~~ true @env0:and: [reading]) ifTrue: [
		(os instance) ___statOrSignal___: file isLstat: false.
		(os instance) ___signalErrno: 2 filename: file].
	gsfile := GsFile @env0:openOnServerCompressed: file mode: base.
	gsfile == nil ifTrue: [
		OSError ___signal___: ('could not open compressed file: ''' @env0:, file @env0:, '''')].
	inst := (binary ifTrue: [FileIO] ifFalse: [TextIOWrapper]) @env0:new.
	inst @env0:dynamicInstVarAt: #_gsfile put: gsfile.
	inst @env0:dynamicInstVarAt: #_name put: file.
	inst @env0:dynamicInstVarAt: #name put: file.
	inst @env0:dynamicInstVarAt: #_mode put: mode.
	inst @env0:dynamicInstVarAt: #_closed put: false.
	inst @env0:dynamicInstVarAt: #_readable put: reading.
	inst @env0:dynamicInstVarAt: #_writable put: reading @env0:not.
	inst @env0:dynamicInstVarAt: #_streamOnly put: true.
	binary ifFalse: [inst @env0:dynamicInstVarAt: #_encoding put: 'utf-8'].
	^ inst

]

{ #category : 'Grail-Opening' }
FileIO class >> ___openDescriptor___: fd mode: mode binary: isBinary readable: isReadable writable: isWritable native: native encoding: encodingArg errors: errorsArg newline: newlineArg closefd: closefdArg [
	"open(fd, ...) -- a file object over a descriptor this session already
	has, as open(f.fileno(), 'rb', closefd=False) does (test_sax
	test_expat_binary_file_int_name).  Two kinds qualify:

	  * one a Grail file's fileno() handed out: the new object shares that
	    file's GsFile, and so its position -- which is what sharing a
	    descriptor means in CPython too.  closefd=False leaves it open when
	    the new object closes;
	  * one os.open handed out: _pyio.open, which is built on os's
	    descriptor functions, opens it.

	Any other number is EBADF, the answer os gives for the same reason (see
	os's descriptor section): the gem's own descriptors share this process,
	and a Python file object over one of them could break the session."

	| owner gsfile inst |
	(fd isKindOf: SmallInteger) ifFalse: [
		^ OverflowError ___signal___: 'Python int too large to convert to C int'].
	fd @env0:< 0 ifTrue: [^ ValueError ___signal___: self ___negativeDescriptorMessage].
	owner := self ___fdOwners___ @env0:at: fd ifAbsent: [nil].
	(owner ~~ nil
		@env0:and: [(owner @env0:dynamicInstVarAt: #_closed) ~~ true
		@env0:and: [((owner @env0:dynamicInstVarAt: #_gsfile) @env0:fileDescriptor) @env0:= fd]])
			ifTrue: [
				gsfile := owner @env0:dynamicInstVarAt: #_gsfile.
				inst := ((isBinary @env0:or: [native == nil]) ifTrue: [FileIO] ifFalse: [TextIOWrapper]) @env0:new.
				inst ___initGsFile___: gsfile name: fd mode: mode
					readable: isReadable writable: isWritable.
				closefdArg ___isTruthy___ ifFalse: [
					inst @env0:dynamicInstVarAt: #_closefd put: false].
				isBinary ifTrue: [^ inst ___renormaliseMode___].
				native == nil ifTrue: [
					^ self ___codecText___: inst mode: mode encoding: encodingArg
						errors: errorsArg newline: newlineArg].
				inst @env0:dynamicInstVarAt: #_encoding put: native.
				inst @env0:dynamicInstVarAt: #_newline put: (newlineArg == None ifTrue: [nil] ifFalse: [newlineArg]).
				^ inst].
	(os ___openFds @env0:includes: fd) ifTrue: [
		^ ((io instance) ___pyioModule___ @env1:___pyAttrLoad___: #'open')
			@env1:value: { fd. mode. -1.
				(encodingArg == nil) ifTrue: [None] ifFalse: [encodingArg].
				(errorsArg == nil) ifTrue: [None] ifFalse: [errorsArg].
				(newlineArg == nil) ifTrue: [None] ifFalse: [newlineArg].
				closefdArg }
			value: nil].
	^ (os instance) ___signalErrno: 9

]

{ #category : 'Grail-Opening' }
FileIO class >> ___pathHasNul___: aPath [
	"True when a path argument carries an embedded NUL.

	Asked of BOTH the coerced string and the ORIGINAL argument, because
	``open(b'a\\x00b')'' arrives as bytes and the coercion turns it into the
	bytes object's printString, in which the NUL is no longer a NUL.  Checking
	only the coerced form lets the bytes spelling through, which is the half
	test_open checks second."

	(aPath @env0:isKindOf: CharacterCollection) ifTrue: [
		^ aPath @env0:anySatisfy: [:c | c @env0:codePoint @env0:= 0]].
	(aPath @env0:isKindOf: ByteArray) ifTrue: [
		^ aPath @env0:includes: 0].
	(aPath isKindOf: PyStrSurrogate) ifTrue: [
		^ (os instance) ___hasNul___: aPath].
	^ false

]

{ #category : 'Grail-Printing' }
FileIO class >> ___reentrantReprMessageFor: aTypeName [

	^ 'reentrant call inside ' @env0:, aTypeName @env0:asString @env0:, '.__repr__'

]

{ #category : 'Grail-Introspection' }
FileIO class >> __module__ [

	"CPython's io classes come from the C accelerator, _io.  Grail's had no
	__module__ at all, so test.support.check__all__ -- which asks it of every
	name a module holds -- counted plistlib's imported BytesIO as plistlib's
	own public API (test_plistlib test__all__)."

	^ '_io'

]

{ #category : 'Grail-Opening' }
FileIO class >> __new__ [
	"``io.FileIO()'' -- the file name is required.

	Needed as its own arity: a 0-positional call does not reach the varargs
	``_new:kw:'' form (which does guard for it), so without this it fell through
	to plain ``new'' and answered an UNINITIALISED instance -- the same silent
	failure the subclass path had, one arity over.  Caught by the fixture's
	a_missing_name_is_a_typeerror, which is exactly what that check is for."

	^ TypeError ___signal___: 'FileIO() missing required argument ''file'' (pos 1)'

]

{ #category : 'Grail-Opening' }
FileIO class >> __new__: fileArg [
	"``io.FileIO(name)'' -- CPython's default mode is 'r'."

	^ self ___construct___: fileArg mode: 'r'

]

{ #category : 'Grail-Opening' }
FileIO class >> __new__: fileArg _: modeArg [
	"``io.FileIO(name, mode)''."

	^ self ___construct___: fileArg mode: modeArg

]

{ #category : 'Grail-Opening' }
FileIO class >> _new: posArgs kw: kwArgs [

	"``io.FileIO(file, mode='r', closefd=True, opener=None)'' in its varargs
	form, which is also the form a keyword call arrives in."

	^ self @env0:new ___openInto___: posArgs kw: kwArgs

]

{ #category : 'Grail-Private' }
FileIO >> ___checkDescriptor___ [
	"EBADF once the descriptor under this open file is closed: CPython's FileIO
	does not notice the close, so every operation that reaches the descriptor
	fails as the system call does (test_fileio's ClosedFDRaises tests close
	``f.fileno()'' under the file)."

	self ___descriptorIsClosed___ ifTrue: [^ os instance ___signalErrno: 9]

]

{ #category : 'Grail-Private' }
FileIO >> ___descriptorIsClosed___ [
	"Whether the descriptor under this file was closed while the file stayed
	open: by os.close of the number fileno() handed out, or, for a file over a
	borrowed descriptor, by the file that lent it.  Either closes the GsFile,
	which is the one record of the descriptor."

	^ (self @env0:dynamicInstVarAt: #_gsfile) @env0:isOpen == false

]

{ #category : 'Grail-Opening' }
FileIO >> ___initGsFile___: gsfile name: aName mode: aMode readable: isReadable writable: isWritable [
	"Stamp the bookkeeping instVars every FileIO needs onto SELF, among them
	the number of its descriptor, which fileno() answers once the descriptor is
	closed underneath (see ___checkDescriptor___).

	Extracted so the open() path and the ``io.FileIO(name, mode)'' constructor
	initialise an instance the same way.  open() builds the instance itself (it
	chooses FileIO vs TextIOWrapper from the mode); the constructor cannot, since
	the class is already fixed -- and is usually a SUBCLASS."

	self @env0:dynamicInstVarAt: #_gsfile put: gsfile.
	self @env0:dynamicInstVarAt: #_name put: aName.
	self @env0:dynamicInstVarAt: #name put: aName.
	self @env0:dynamicInstVarAt: #_mode put: aMode.
	self @env0:dynamicInstVarAt: #_closed put: false.
	self @env0:dynamicInstVarAt: #_readable put: isReadable.
	self @env0:dynamicInstVarAt: #_writable put: isWritable.
	self @env0:dynamicInstVarAt: #_fileno put: gsfile @env0:fileDescriptor.
	^ self

]

{ #category : 'Grail-Private' }
FileIO >> ___ioRead___: n [
	"read(size=-1) - read up to size bytes; -1 / None means to EOF."

	self _checkReadable.
	(n == nil @env0:or: [n == None @env0:or: [n @env0:< 0]]) ifTrue: [
		^ (self _readToEnd) @env0:asByteArray].
	^ (self _rawRead: n) @env0:asByteArray

]

{ #category : 'Grail-Private' }
FileIO >> ___ioReadline___: limit [
	self _checkReadable.
	^ (self _rawReadline: limit) @env0:asByteArray

]

{ #category : 'Grail-Private' }
FileIO >> ___ioReadlines___: aHint [
	"readlines(hint): the lines up to the one that brings their total size to
	hint; None, or a hint that is not positive, reads every one, as
	IOBase.readlines does."

	| hint out line total |
	self _checkReadable.
	hint := aHint == None ifTrue: [-1] ifFalse: [aHint ___asIndex___].
	out := list ___new___.
	total := 0.
	[
		line := self readline.
		line @env0:isEmpty
	] @env0:whileFalse: [
		out append: line.
		total := total @env0:+ line @env0:size.
		(hint @env0:> 0 @env0:and: [total @env0:>= hint]) ifTrue: [^ out]].
	^ out

]

{ #category : 'Grail-Private' }
FileIO >> ___ioSeek___: pos whence: whence [
	"seek(pos, whence=0): 0=set, 1=cur, 2=end.  Byte offsets."

	| f |
	self _checkOpen.
	self ___checkDescriptor___.
	f := self @env0:dynamicInstVarAt: #_gsfile.
	whence @env0:= 0 ifTrue: [
		pos @env0:< 0 ifTrue: [
			ValueError ___signal___: ('negative seek position ' @env0:, pos @env0:printString)].
		f @env0:position: pos]
	ifFalse: [whence @env0:= 1 ifTrue: [
		"GsFile seekFromCurrent: rejects negative offsets; skip: does a
		proper relative seek in both directions."
		f @env0:skip: pos]
	ifFalse: [whence @env0:= 2 ifTrue: [f @env0:seekFromEnd: pos]
	ifFalse: [
		ValueError ___signal___: 'whence must be 0, 1, or 2'
	]]].
	^ f @env0:position

]

{ #category : 'Grail-Private' }
FileIO >> ___ioTruncate___: size [
	"FileIO.truncate(size=None) (Modules/_io/fileio.c,
	_io_FileIO_truncate_impl): ftruncate(2) on the descriptor -- to the current
	position when no size is given -- answering the size and leaving the
	position where it was.  The GsFile's buffered writes go first, so the
	descriptor holds them; flushing a file open for reading and writing moves
	the GsFile to the end of what it had read ahead, so the position is put
	back.  It used to refuse outright (test_fileio testTruncate)."

	| gsfile position length |
	self _checkWritable.
	gsfile := self @env0:dynamicInstVarAt: #_gsfile.
	position := self tell.
	gsfile @env0:flush.
	gsfile @env0:position: position.
	length := (size == nil or: [size == None])
		ifTrue: [position]
		ifFalse: [size ___asIndex___].
	(os instance) ftruncate: self fileno _: length.
	^ length

]

{ #category : 'Grail-Printing' }
FileIO >> ___modeAndClosefdRepr___ [
	"`` mode='rb' closefd=True>'', the tail both of fileio_repr's forms end in."

	^ ' mode=''' @env0:, self mode @env0:asString @env0:, ''' closefd='
		@env0:, ((self @env0:dynamicInstVarAt: #_closefd) == false
			ifTrue: ['False']
			ifFalse: ['True'])
		@env0:, '>'

]

{ #category : 'Grail-Private' }
FileIO >> ___numberOfClosedDescriptor___ [
	"The number the descriptor closed underneath had, as ___initGsFile___...
	recorded it."

	| fd |
	fd := self @env0:dynamicInstVarAt: #_fileno.
	((fd isKindOf: Integer) and: [fd @env0:>= 0]) ifFalse: [
		^ OSError ___signal___: FileIO ___filenoUnavailableMessage].
	^ fd

]

{ #category : 'Grail-Opening' }
FileIO >> ___openInto___: positional kw: keywords [

	"``io.FileIO(file, mode='r', closefd=True, opener=None)'' opened into SELF,
	its arguments bound and refused as Argument Clinic does it
	(Modules/_io/clinic/fileio.c.h): a mode is a str, and closefd is taken by
	its truth.  The opener is bound and not called.

	Instance-side on purpose: the SUBCLASS path cannot allocate.  A Python
	``class UnseekableIO(io.FileIO)'' is allocated by ClassDefAst's general
	construction path and then handed to ___pyBuiltinSubclassInit___, which has an
	instance and needs it initialised in place -- so both routes end here rather
	than one of them answering a fresh object the other would throw away."

	| arguments mode closefd |

	arguments := TypeError @env0:___argumentsOf___: (positional @env0:ifNil: [#()])
		keywords: keywords
		named: #('file' 'mode' 'closefd' 'opener')
		positionalOnly: 0
		required: 1
		for: 'FileIO'.
	mode := (arguments @env0:at: 2) == nil
		ifTrue: ['r']
		ifFalse: [TypeError @env0:___requireStr___: (arguments @env0:at: 2) argument: 'mode' of: 'FileIO'].
	closefd := (arguments @env0:at: 3) == nil @env0:or: [(arguments @env0:at: 3) ___isTruthy___].
	^ self ___openInto___: (arguments @env0:at: 1) mode: mode closefd: closefd

]

{ #category : 'Grail-Opening' }
FileIO >> ___openInto___: fileArg mode: modeArg [

	"``io.FileIO(file, mode)'' opened into SELF -- see ___openInto___:kw:."

	^ self ___openInto___: { fileArg. modeArg } kw: nil

]

{ #category : 'Grail-Opening' }
FileIO >> ___openInto___: aFile mode: aMode closefd: aClosefd [

	"Open aFile -- a path, or a descriptor -- into SELF, refusing what is wrong
	in _io_FileIO___init___impl's order (fileio.c:279-405): the descriptor, then
	a path that is none (os.fspath's TypeError), then the mode, before anything
	is opened."

	| descriptor binaryMode |

	descriptor := FileIO ___descriptorIn___: aFile.
	descriptor == nil ifTrue: [(os instance) fspath: aFile].
	binaryMode := FileIO ___binaryModeOf___: aMode.
	descriptor == nil ifTrue: [^ self ___openPath___: aFile mode: binaryMode closefd: aClosefd].
	^ self ___openOver___: descriptor named: aFile mode: binaryMode closefd: aClosefd

]

{ #category : 'Grail-Opening' }
FileIO >> ___openOver___: aDescriptor named: aName mode: aBinaryMode closefd: aClosefd [

	"SELF made a file over aDescriptor, which the caller holds, as fileio.c makes
	one: the mode says what SELF may do and is not checked against the
	descriptor, whose size is not known up front.  The name is set as an
	attribute, so that a subclass's __setattr__ sees it; one it refuses leaves
	the descriptor open, as it is the caller's (fileio.c:507-513)."

	| reads plus |

	FileIO ___checkDescriptorToOpen___: aDescriptor named: aName.
	reads := aBinaryMode @env0:first @env0:= $r.
	plus := aBinaryMode @env0:last @env0:= $+.
	self ___initGsFile___: (FileIO ___fileOver___: aDescriptor)
		name: aName
		mode: aBinaryMode
		readable: (reads @env0:or: [plus])
		writable: (reads @env0:not @env0:or: [plus]).
	self @env0:dynamicInstVarAt: #_streamOnly put: true.
	aClosefd ifFalse: [self @env0:dynamicInstVarAt: #_closefd put: false].
	self ___renormaliseMode___.
	self __setattr__: 'name' _: aName.
	^ self

]

{ #category : 'Grail-Opening' }
FileIO >> ___openPath___: aPath mode: aBinaryMode closefd: aClosefd [

	"SELF made a file over the one at aPath, which open() opens.  A name SELF's
	__setattr__ refuses closes the file again, as fileio.c does with a
	descriptor it opened itself."

	| opened |

	opened := FileIO
		___open___: aPath
		mode: aBinaryMode
		encoding: nil
		errors: nil
		newline: nil
		closefd: aClosefd.
	self ___initGsFile___: (opened @env0:dynamicInstVarAt: #_gsfile)
		name: (opened @env0:dynamicInstVarAt: #_name)
		mode: (opened @env0:dynamicInstVarAt: #_mode)
		readable: (opened @env0:dynamicInstVarAt: #_readable)
		writable: (opened @env0:dynamicInstVarAt: #_writable).
	self ___renormaliseMode___.
	[self __setattr__: 'name' _: (opened @env0:dynamicInstVarAt: #_name)]
		@env0:ifCurtailed: [(opened @env0:dynamicInstVarAt: #_gsfile) @env0:close].
	^ self

]

{ #category : 'Grail-Printing' }
FileIO >> ___optionalAttribute___: aName [
	"The attribute, or nil when the file has none: PyObject_GetOptionalAttr,
	which the reprs read the name and the mode with."

	^ [self ___pyAttrLoad___: aName] @env0:on: AttributeError do: [:error | nil]

]

{ #category : 'Grail-Attribute Access' }
FileIO >> ___readOnlyAttributeNames___ [
	"mode, closed, closefd and _blksize are getsets with no setter on
	CPython's FileIO."

	^ #('closed' 'closefd' 'mode' '_blksize')

]

{ #category : 'Grail-Opening' }
FileIO >> ___renormaliseMode___ [
	"Report ``mode'' as CPython's FileIO does (Modules/_io/fileio.c,
	mode_string): by what the file can do, not how the mode was spelt --
	'xb' or 'ab' for a created or appending file, with a '+' when it also
	reads, 'rb+' for any other file that reads and writes (so 'w+b' too),
	and 'rb' or 'wb' otherwise.

	open() keeps the mode string the caller passed for a TEXT file, which is
	right -- ``open(p).mode'' is 'r' there too.  A binary file's mode is its
	raw file's, so open() normalises that one as well: ``open(p,
	'w+b').mode'' is 'rb+'."

	| mode plus |
	mode := self @env0:dynamicInstVarAt: #_mode.
	(mode isKindOf: CharacterCollection) ifFalse: [^ self].
	plus := (mode @env0:includes: $+) ifTrue: ['+'] ifFalse: [''].
	self @env0:dynamicInstVarAt: #_mode put: ((mode @env0:includes: $x)
		ifTrue: ['xb' @env0:, plus]
		ifFalse: [(mode @env0:includes: $a)
			ifTrue: ['ab' @env0:, plus]
			ifFalse: [plus @env0:isEmpty
				ifTrue: [(mode @env0:includes: $r) ifTrue: ['rb'] ifFalse: ['wb']]
				ifFalse: ['rb+']]]).
	^ self

]

{ #category : 'Grail-Printing' }
FileIO >> ___withReprGuard___: aBlock [
	"Py_ReprEnter: a repr re-entered on a file already being repr'd -- whose
	name is the file itself -- is CPython's RuntimeError, not a recursion.  The
	seen set is the #GrailReprSeen session set the containers' reprs use."

	| seen |
	seen := SessionTemps @env0:current @env0:at: #GrailReprSeen otherwise: nil.
	seen @env0:isNil ifTrue: [
		seen := IdentitySet @env0:new.
		SessionTemps @env0:current @env0:at: #GrailReprSeen put: seen].
	(seen @env0:includes: self) ifTrue: [
		^ RuntimeError ___signal___:
			(FileIO ___reentrantReprMessageFor: self ___pyTypeNameForError___)].
	seen @env0:add: self.
	^ aBlock @env0:ensure: [seen @env0:remove: self ifAbsent: [nil]]

]

{ #category : 'Grail-Attribute Access' }
FileIO >> __delattr__: name [
	"A read-only attribute cannot be deleted either: CPython's getset with no
	setter refuses a delete in the words it refuses an assignment in."

	(self ___readOnlyAttributeNames___ @env0:includes: name @env0:asString) ifTrue: [
		^ AttributeError ___signal___: (FileIO ___notWritableMessageFor: name)].
	^ super __delattr__: name

]

{ #category : 'Grail-Context manager' }
FileIO >> __enter__ [
	^ self

]

{ #category : 'Grail-Context manager' }
FileIO >> __exit__: a _: b _: c [
	self close.
	^ false

]

{ #category : 'Grail-Iter protocol' }
FileIO >> __iter__ [
	^ self

]

{ #category : 'Grail-Iter protocol' }
FileIO >> __next__ [
	| line |
	line := self readline.
	line @env0:isEmpty ifTrue: [
		StopIteration ___signal___: ''
	].
	^ line

]

{ #category : 'Grail-Printing' }
FileIO >> __repr__ [
	"fileio_repr (Modules/_io/fileio.c): the type, the name -- or the
	descriptor once the file has none -- the mode and closefd, or only
	``[closed]''.  The name is read as an attribute, so ``del f.name'' shows
	the descriptor, and a name that is the file itself raises RuntimeError
	rather than recursing."

	| typeName name |
	typeName := self ___pyTypeNameForError___ @env0:asString.
	self closed == true ifTrue: [^ '<' @env0:, typeName @env0:, ' [closed]>'].
	name := self ___optionalAttribute___: #name.
	name == nil ifTrue: [
		^ '<' @env0:, typeName @env0:, ' fd=' @env0:, self fileno @env0:printString
			@env0:, self ___modeAndClosefdRepr___].
	^ self ___withReprGuard___: [
		'<' @env0:, typeName
			@env0:, ' name=' @env0:, ((builtins @env1:instance) @env1:repr: name)
			@env0:, self ___modeAndClosefdRepr___]

]

{ #category : 'Grail-Attribute Access' }
FileIO >> __setattr__: name _: value [
	"mode and closed are getsets with no setter in CPython: assigning one is
	AttributeError.  Grail's are reader methods, and a store beside one made
	a dynamic instVar the reader then ignored, so the assignment silently did
	nothing (test_fileio testAttributes)."

	(self ___readOnlyAttributeNames___ @env0:includes: name @env0:asString) ifTrue: [
		^ AttributeError ___signal___: (FileIO ___notWritableMessageFor: name)].
	^ super __setattr__: name _: value

]

{ #category : 'Grail-State' }
FileIO >> _blksize [
	"The descriptor's st_blksize, as fileio_get_blksize (Modules/_io/fileio.c)
	reports it, or io.DEFAULT_BUFFER_SIZE when it is no more than 1 or the
	descriptor cannot be stat'ed."

	| stat |
	stat := (os instance) ___fstatOrErrno___: self fileno.
	((stat isKindOf: GsFileStat) and: [stat @env0:blksize @env0:> 1])
		ifTrue: [^ stat @env0:blksize].
	^ (io instance) @env0:at: #DEFAULT_BUFFER_SIZE

]

{ #category : 'Grail-Private' }
FileIO >> _checkOpen [
	(self @env0:dynamicInstVarAt: #_closed) == true ifTrue: [
		ValueError ___signal___: self @env0:class ___closedFileMessage]

]

{ #category : 'Grail-Private' }
FileIO >> _checkReadable [
	self _checkOpen.
	(self @env0:dynamicInstVarAt: #_readable) == true ifFalse: [
		UnsupportedOperation ___signal___: self @env0:class ___notOpenForReadingMessage].
	self ___checkDescriptor___

]

{ #category : 'Grail-Private' }
FileIO >> _checkWritable [
	self _checkOpen.
	(self @env0:dynamicInstVarAt: #_writable) == true ifFalse: [
		UnsupportedOperation ___signal___: self @env0:class ___notOpenForWritingMessage].
	self ___checkDescriptor___

]

{ #category : 'Grail-Private' }
FileIO >> _rawRead: n [
	"Read up to n bytes from the GsFile; answer a raw byte String
	(possibly empty - GsFile next: answers nil at EOF)."

	| f r |
	n @env0:<= 0 ifTrue: [^ String @env0:new].
	f := self @env0:dynamicInstVarAt: #_gsfile.
	r := f @env0:next: n.
	r == nil ifTrue: [^ String @env0:new].
	^ r

]

{ #category : 'Grail-Private' }
FileIO >> _rawReadline: limit [
	"Read one line including its trailing \n (GsFile nextLine keeps the
	terminator).  A non-negative limit caps the read at `limit` bytes,
	repositioning the file just past the returned chunk."

	| f start line |
	f := self @env0:dynamicInstVarAt: #_gsfile.
	start := f @env0:position.
	line := f @env0:nextLine.
	line == nil ifTrue: [^ String @env0:new].
	(limit == nil @env0:or: [limit == None @env0:or: [limit @env0:< 0]]) ifFalse: [
		line @env0:size @env0:> limit ifTrue: [
			line := line @env0:copyFrom: 1 to: limit.
			f @env0:position: start @env0:+ limit]].
	^ line

]

{ #category : 'Grail-Private' }
FileIO >> _readToEnd [
	"Read everything from the current position.  Plain files size the
	read from fileSize; gzip-compressed GsFiles report the COMPRESSED
	size there, so streams flagged #_streamOnly chunk-read until EOF."

	| out chunk |
	(self @env0:dynamicInstVarAt: #_streamOnly) == true ifFalse: [
		^ self _rawRead: (self _remaining)].
	out := String @env0:new.
	[
		chunk := (self @env0:dynamicInstVarAt: #_gsfile) @env0:next: 65536.
		chunk == nil
	] @env0:whileFalse: [out := out @env0:, chunk].
	^ out

]

{ #category : 'Grail-Private' }
FileIO >> _remaining [
	| f |
	f := self @env0:dynamicInstVarAt: #_gsfile.
	^ (f @env0:fileSize @env0:- f @env0:position) @env0:max: 0

]

{ #category : 'Grail-State' }
FileIO >> close [
	"Idempotent, like CPython.  A file opened over a borrowed descriptor
	with closefd=False leaves the GsFile to its owner.

	A file whose descriptor was closed underneath still closes, and then
	reports EBADF: CPython's close(2) fails after the file has let go of the
	descriptor, so a second close() is quiet."

	| gsfile owners fd lostDescriptor |
	(self @env0:dynamicInstVarAt: #_closed) == true ifTrue: [^ None].
	gsfile := self @env0:dynamicInstVarAt: #_gsfile.
	owners := SessionTemps @env0:current @env0:at: #'Grail_io_fd_owners' ifAbsent: [nil].
	owners == nil ifFalse: [
		fd := gsfile @env0:fileDescriptor.
		((fd isKindOf: SmallInteger) @env0:and: [(owners @env0:at: fd ifAbsent: [nil]) == self])
			ifTrue: [owners @env0:removeKey: fd]].
	lostDescriptor := self ___descriptorIsClosed___.
	(self @env0:dynamicInstVarAt: #_closefd) == false ifFalse: [gsfile @env0:close].
	self @env0:dynamicInstVarAt: #_closed put: true.
	(lostDescriptor @env0:and: [(self @env0:dynamicInstVarAt: #_closefd) ~~ false])
		ifTrue: [^ os instance ___signalErrno: 9].
	^ None

]

{ #category : 'Grail-State' }
FileIO >> closed [
	^ (self @env0:dynamicInstVarAt: #_closed)

]

{ #category : 'Grail-State' }
FileIO >> closefd [

	"Whether close() closes the descriptor too (fileio_get_closefd,
	Modules/_io/fileio.c:1284)."

	^ (self @env0:dynamicInstVarAt: #_closefd) ~~ false

]

{ #category : 'Grail-State' }
FileIO >> fileno [
	"io.IOBase.fileno() — the underlying OS file descriptor.

	This used to refuse outright.  It need not: every open server-side
	GsFile carries a real fd, which ``GsFile >> _open:mode:onClient:''
	fills in from the GsfGetFileDesc user action and ``IO >>
	fileDescriptor'' answers.

	Two cases still have no descriptor to report, and CPython's own
	contract for them is OSError (``UnsupportedOperation'' is an OSError
	subclass): a client-side file, where the fd lives in the client
	process and is -1 here, and a compressed stream, which GsFile drives
	through zlib rather than a plain descriptor.

	A descriptor closed underneath leaves the GsFile with none, and fileno()
	still answers its number, as CPython's does: it reads the number, not the
	descriptor."

	| fd |
	self _checkOpen.
	self ___descriptorIsClosed___ ifTrue: [^ self ___numberOfClosedDescriptor___].
	fd := (self @env0:dynamicInstVarAt: #_gsfile) @env0:fileDescriptor.
	((fd isKindOf: Integer) and: [fd @env0:>= 0]) ifFalse: [
		OSError ___signal___: FileIO ___filenoUnavailableMessage
	].
	"Remembered, so open(fd) can find the file it belongs to."
	FileIO ___fdOwners___ @env0:at: fd put: self.
	^ fd

]

{ #category : 'Grail-State' }
FileIO >> flush [
	self _checkOpen.
	(self @env0:dynamicInstVarAt: #_gsfile) @env0:flush.
	^ None

]

{ #category : 'Grail-State' }
FileIO >> isatty [
	"Whether this stream is attached to a terminal.  GsFile answers this
	for the standard streams (``isTerminal'' tests the file kind); it was
	previously hardcoded false, which made ``sys.stdout.isatty()'' lie in
	an interactive topaz session."

	self _checkOpen.
	self ___descriptorIsClosed___ ifTrue: [^ false].
	^ ((self @env0:dynamicInstVarAt: #_gsfile) @env0:isTerminal) == true

]

{ #category : 'Grail-State' }
FileIO >> mode [
	^ (self @env0:dynamicInstVarAt: #_mode)

]

{ #category : 'Grail-State' }
FileIO >> name [
	"The name is an ordinary attribute, as CPython's is: stored when the file
	is made (___initGsFile___), so this reader is reached only once it is
	gone -- ``del f.name'' -- or by a Smalltalk send, and answers what the
	attribute read would."

	| stored |
	stored := self @env0:dynamicInstVarAt: #name.
	stored == nil ifTrue: [^ AttributeError @env0:___signalMissing___: #name on: self].
	^ stored

]

{ #category : 'Grail-Reading' }
FileIO >> read [
	^ self ___ioRead___: -1

]

{ #category : 'Grail-Reading' }
FileIO >> read: n [
	^ self ___ioRead___: n

]

{ #category : 'Grail-State' }
FileIO >> readable [
	self _checkOpen.
	^ (self @env0:dynamicInstVarAt: #_readable) == true

]

{ #category : 'Grail-Reading' }
FileIO >> readall [
	"FileIO.readall(): the rest of the file.  It reads without asking the mode,
	as CPython's does, so a file not open for reading fails as its read(2)
	does: EBADF."

	self _checkOpen.
	self ___checkDescriptor___.
	(self @env0:dynamicInstVarAt: #_readable) == true ifFalse: [^ os instance ___signalErrno: 9].
	^ self _readToEnd @env0:asByteArray

]

{ #category : 'Grail-Reading' }
FileIO >> readinto: aBuffer [
	"FileIO.readinto(b): read as many bytes as the writable buffer b holds -- a
	bytearray, a memoryview whatever its shape, or an array.array -- into it,
	and answer how many arrived.  The buffer is refused before the file is asked
	anything, as CPython's argument conversion runs first."

	^ os instance ___withWritableWindowOf: aBuffer argument: 1 do: [:window |
		| data |
		self _checkReadable.
		data := (self _rawRead: (window @env0:at: 3)) @env0:asByteArray.
		data @env0:isEmpty ifFalse: [
			(window @env0:at: 1)
				@env0:replaceFrom: (window @env0:at: 2) @env0:+ 1
				to: (window @env0:at: 2) @env0:+ data @env0:size
				with: data
				startingAt: 1].
		data @env0:size]

]

{ #category : 'Grail-Reading' }
FileIO >> readline [
	^ self ___ioReadline___: -1

]

{ #category : 'Grail-Reading' }
FileIO >> readline: limit [
	^ self ___ioReadline___: limit

]

{ #category : 'Grail-Reading' }
FileIO >> readlines [
	"Read all remaining lines into a list.  Goes through self readline
	so the TextIOWrapper subclass inherits this unchanged."

	^ self ___ioReadlines___: None

]

{ #category : 'Grail-Reading' }
FileIO >> readlines: aHint [

	^ self ___ioReadlines___: aHint

]

{ #category : 'Grail-Position' }
FileIO >> seek: pos [
	^ self ___ioSeek___: pos whence: 0

]

{ #category : 'Grail-Position' }
FileIO >> seek: pos _: whence [
	^ self ___ioSeek___: pos whence: whence

]

{ #category : 'Grail-State' }
FileIO >> seekable [
	"False once the descriptor is closed underneath, where CPython's lseek
	fails."

	self _checkOpen.
	^ self ___descriptorIsClosed___ @env0:not

]

{ #category : 'Grail-Position' }
FileIO >> tell [
	self _checkOpen.
	self ___checkDescriptor___.
	^ (self @env0:dynamicInstVarAt: #_gsfile) @env0:position

]

{ #category : 'Grail-Position' }
FileIO >> truncate [
	^ self ___ioTruncate___: nil

]

{ #category : 'Grail-Position' }
FileIO >> truncate: size [
	^ self ___ioTruncate___: size

]

{ #category : 'Grail-State' }
FileIO >> writable [
	self _checkOpen.
	^ (self @env0:dynamicInstVarAt: #_writable) == true

]

{ #category : 'Grail-Writing' }
FileIO >> write: data [
	"Write bytes; answer the byte count (CPython contract)."

	| bytes f r |
	self _checkWritable.
	"Any buffer, as CPython's ``y*'' converter reads one -- an array, a
	memoryview -- and anything else is its TypeError.  It sent asByteArray to
	whatever it was given, which an array and an int both answered with a
	MessageNotUnderstood no Python code could catch (test_fileio
	testWritelinesError)."
	bytes := (data isKindOf: ByteArray)
		ifTrue: [data]
		ifFalse: [ByteArray ___bytesOfBuffer___: data].
	bytes @env0:isEmpty ifTrue: [^ 0].
	f := self @env0:dynamicInstVarAt: #_gsfile.
	r := f @env0:nextPutAllBytes: bytes.
	r == nil ifTrue: [
		OSError ___signal___: ('write failed: ' @env0:, (self @env0:dynamicInstVarAt: #_name))].
	^ bytes @env0:size

]

{ #category : 'Grail-Writing' }
FileIO >> writelines: lines [
	"Write each element of lines in order.  Iterate LAZILY via the Python
	protocol (__iter__/__next__), NOT a Smalltalk #do:: a non-iterable
	argument (None/int) then raises a catchable TypeError instead of a #do:
	MessageNotUnderstood, and a dict yields its KEYS -- matching CPython
	(test_iter test_writelines).  A text file is a TextIOWrapper < FileIO, so
	it inherits this."

	| it |
	self _checkWritable.
	it := lines __iter__.
	[true] @env0:whileTrue: [ | line |
		line := [it __next__] @env0:on: StopIteration do: [:ex | ^ None].
		self write: line]

]

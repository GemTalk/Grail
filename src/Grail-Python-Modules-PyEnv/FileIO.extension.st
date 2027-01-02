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
FileIO class >> ___classForBinary: isBinary buffering: buffering native: native readable: isReadable writable: isWritable [
	"The class of the file open() makes over a GsFile, as CPython's open()
	layers it: binary is buffered unless buffering is 0, which answers the raw
	FileIO; text is Grail's TextIOWrapper for an encoding it decodes itself,
	and otherwise the buffered binary file _pyio's TextIOWrapper is put over
	(___codecText___:...)."

	(isBinary @env0:not @env0:and: [native ~~ nil]) ifTrue: [^ TextIOWrapper].
	(isBinary @env0:and: [buffering @env0:= 0]) ifTrue: [^ FileIO].
	^ GrailIOBase ___bufferedClassReadable: isReadable writable: isWritable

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
	"Without line buffering."

	^ self ___codecText___: aFileIO mode: modeArg encoding: encodingArg
		errors: errorsArg newline: newlineArg lineBuffering: false

]

{ #category : 'Grail-Opening' }
FileIO class >> ___codecText___: aFileIO mode: modeArg encoding: encodingArg errors: errorsArg newline: newlineArg lineBuffering: lineBuffering [
	"_pyio's TextIOWrapper over an open buffered binary file, with ``mode'' set
	as CPython's open() sets it.  An encoding the codec registry does not know
	raises LookupError from here, and the binary file is closed first.

	The text file hands each write() to the binary file at once
	(_grail_writes_at_once), which writes it through: io's TextIOWrapper
	otherwise holds writes until it has _CHUNK_SIZE bytes, as C's does, and
	with no refcount to close a dropped file, ``open(p, 'w',
	newline='\r\n').write(s)'' would never reach the disk."

	| text |
	text := [((io instance) ___pyioClass___: #'TextIOWrapper')
			@env1:value: { aFileIO.
				(encodingArg == nil) ifTrue: [None] ifFalse: [encodingArg].
				(errorsArg == nil) ifTrue: [None] ifFalse: [errorsArg].
				(newlineArg == nil) ifTrue: [None] ifFalse: [newlineArg].
				lineBuffering }
			value: nil]
		@env0:ifCurtailed: [aFileIO close].
	text @env1:__setattr__: 'mode' _: modeArg.
	text @env1:__setattr__: '_grail_writes_at_once' _: true.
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
FileIO class >> ___descriptorFromOpener___: anOpener path: aPath mode: aBinaryMode [

	"The descriptor anOpener answers, called as fileio.c calls it: with the path
	as it was given and the open(2) flags of aBinaryMode.  The answer must be an
	int that a C int holds, and not negative, which is ``opener returned N''
	(bpo-27066) rather than a descriptor fstat would only call EBADF."

	| answer descriptor |

	answer := anOpener ___pyCallValue___: { aPath. self ___openFlagsOf___: aBinaryMode } kw: nil.
	((builtins @env0:___instance___) isinstance: answer
		_: ((builtins @env0:___instance___) ___pyAttrLoad___: #'int')) ___isTruthy___
			ifFalse: [^ TypeError ___signal___: 'expected integer from opener'].
	descriptor := answer ___asIndex___.
	(descriptor @env0:> 2147483647 @env0:or: [descriptor @env0:< -2147483648]) ifTrue: [
		^ OverflowError ___signal___: 'Python int too large to convert to C int'].
	descriptor @env0:< 0 ifTrue: [
		^ ValueError ___signal___: 'opener returned ' @env0:, descriptor @env0:printString].
	^ descriptor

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
FileIO class >> ___isFileClass___: anObject [
	"Is anObject the class that ``FileIO.__new__(cls, ...)'' is asked to make an
	instance of?  A file is never a class, so the two calls cannot be confused."

	^ (anObject @env0:isKindOf: Behavior)
		and: [anObject == FileIO or: [anObject @env0:inheritsFrom: FileIO]]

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
FileIO class >> ___open___: fileArg mode: modeArg buffering: bufferingArg encoding: encodingArg errors: errorsArg newline: newlineArg closefd: closefdArg [
	"open() without an opener; see
	___open___:mode:buffering:encoding:errors:newline:closefd:opener:."

	^ self ___open___: fileArg mode: modeArg buffering: bufferingArg encoding: encodingArg
		errors: errorsArg newline: newlineArg closefd: closefdArg opener: nil

]

{ #category : 'Grail-Opening' }
FileIO class >> ___open___: fileArg mode: modeArg buffering: bufferingArg encoding: encodingArg errors: errorsArg newline: newlineArg closefd: closefdArg opener: openerArg [
	"Master entry point behind the open() builtin and io.open().
	Parses the Python mode string, maps it to a GsFile fopen mode
	(always with 'b' - decoding is the TextIOWrapper's job), and
	answers what CPython's open() does: a BufferedReader, BufferedWriter or
	BufferedRandom for a binary mode, the raw FileIO for one with
	buffering=0, and a TextIOWrapper for a text mode (#2782).  They read and
	write the GsFile directly, which buffers on its own; buffering only
	chooses the class, and line buffering for text.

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
	___openDescriptor___:.  An opener, when there is one, makes the descriptor
	in place of the open below (#3246)."

	| file fsPath mode hasR hasW hasA hasX hasPlus hasB hasT count gsMode gsfile inst fd native errName errno buffering isReadable isWritable lineBuffering openArguments fileStat |
	"Converted first, as CPython's argument clinic does: ``buffering='x''' is a
	TypeError whatever else is wrong."
	buffering := bufferingArg == nil ifTrue: [-1] ifFalse: [bufferingArg ___asIndex___].
	file := fileArg.
	fsPath := fileArg.
	fd := nil.
	(file isKindOf: CharacterCollection) ifFalse: [
		"A bool is a descriptor too, with a warning."
		(file isKindOf: Boolean) ifTrue: [
			file := (os instance) ___fileDescriptorArgument___: file].
		"One that no C int holds is not a descriptor, nor a path."
		((file isKindOf: Integer) @env0:and: [file @env0:between: -2147483648 and: 2147483647])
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
				fsPath := file.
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
	(hasB @env0:and: [buffering @env0:= 1]) ifTrue: [
		warnings instance
			___warn___: 'line buffering (buffering=1) isn''t supported in binary mode, the default buffer size will be used'
			category: RuntimeWarning
			stacklevel: 1].
	isReadable := hasR @env0:or: [hasPlus].
	isWritable := hasR @env0:not @env0:or: [hasPlus].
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
		(hasB @env0:not @env0:and: [buffering @env0:= 0]) ifTrue: [
			^ ValueError ___signal___: 'can''t have unbuffered text I/O'].
		(hasB @env0:not @env0:and: [(FileIO ___legalNewline___: newlineArg) @env0:not]) ifTrue: [
			^ ValueError ___signal___: 'illegal newline value: ' @env0:, newlineArg].
		^ FileIO ___openDescriptor___: fd mode: mode binary: hasB
			readable: isReadable
			writable: isWritable
			buffering: buffering
			native: native encoding: encodingArg errors: errorsArg
			newline: newlineArg closefd: closefdArg].
	"AN OPENER MAKES THE DESCRIPTOR, so nothing below may look at the path:
	CPython calls the opener with the path and open(2)'s flags in place of
	open(2) itself, and the path need not name a file at all --
	tempfile.NamedTemporaryFile passes a directory's, with an opener that makes
	the temporary file.  _pyio.open is CPython's own open() over os's
	descriptor functions, and is what a descriptor os.open handed out already
	opens through (___openDescriptor___:), so it calls the opener and refuses
	its answer in CPython's words.  It is given the path as os.fspath answered
	it, as CPython's open() gives it to FileIO.

	A PATH WITH $ OR A DOUBLE QUOTE GOES THERE TOO, with no opener (#2781).
	Every GsFile primitive below passes its path through HostExpandFileName,
	which replaces $NAME with an environment variable and drops double
	quotes, so open('a$b', 'w') wrote the file a.  So does A PATH TOO LONG
	for those primitives, which end the program (#3695).  _pyio's FileIO opens with
	os.open, which calls the C library's open(2) with the path as written."
	openArguments := [{ fsPath. mode. buffering.
		(encodingArg == nil) ifTrue: [None] ifFalse: [encodingArg].
		(errorsArg == nil) ifTrue: [None] ifFalse: [errorsArg].
		(newlineArg == nil) ifTrue: [None] ifFalse: [newlineArg].
		closefdArg.
		openerArg == nil ifTrue: [None] ifFalse: [openerArg] }].
	((openerArg == nil @env0:or: [openerArg == None]) @env0:not
		@env0:or: [(os instance) ___pathNeedsLibc___: fsPath]) ifTrue: [
		^ self ___pyioOpen___: openArguments @env0:value].
	"An error names the argument as given -- bytes stay bytes -- as CPython's
	open() does."
	errName := (fileArg isKindOf: ByteArray) ifTrue: [fileArg] ifFalse: [file].
	"One stat for both questions.  A NAMED PIPE goes by os.open as well: GsFile
	would wait for its other end inside the C library, and stop the Python
	thread about to open that end (os >> ___openNamedPipe___:in:flags:mode:)."
	fileStat := GsFile @env0:stat: ((os instance) ___primPath___: file) isLstat: false.
	(fileStat @env0:isKindOf: GsFileStat) ifTrue: [
		fileStat @env0:isDirectory ifTrue: [
			(os instance) ___signalErrno: 21 filename: errName].
		((os instance) ___isNamedPipe___: fileStat) ifTrue: [
			^ self ___pyioOpen___: openArguments @env0:value]].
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
		"The file is there and could not be opened: open(2) says why, EACCES for
		one whose permissions refuse this mode (#3749)."
		errno := (os instance) ___errnoOfOpening: file mode: gsMode.
		errno @env0:= 0 ifFalse: [^ (os instance) ___signalErrno: errno filename: errName].
		OSError ___signal___: ('could not open file: ' @env0:, ((builtins @env0:___instance___) repr: errName) @env0:asString)].
	"CPython's open() makes the file, then refuses text without a buffer, or
	its TextIOWrapper refuses the newline, and the file is closed: the file
	is left behind."
	(hasB @env0:not @env0:and: [buffering @env0:= 0]) ifTrue: [
		gsfile @env0:close.
		^ ValueError ___signal___: 'can''t have unbuffered text I/O'].
	(hasB @env0:not @env0:and: [(FileIO ___legalNewline___: newlineArg) @env0:not]) ifTrue: [
		gsfile @env0:close.
		^ ValueError ___signal___: 'illegal newline value: ' @env0:, newlineArg].
	inst := (FileIO ___classForBinary: hasB buffering: buffering native: native
		readable: isReadable writable: isWritable) @env0:new.
	inst ___initGsFile___: gsfile
		name: ((fileArg isKindOf: ByteArray) ifTrue: [fileArg] ifFalse: [file])
		mode: mode
		readable: isReadable
		writable: isWritable.
	hasB ifTrue: [^ inst ___renormaliseMode___].
	"Text is line-buffered when asked, or on a terminal unless buffering says
	otherwise, as in CPython."
	lineBuffering := buffering @env0:= 1 @env0:or: [buffering @env0:< 0
		@env0:and: [GrailIOBase ___isTerminal___: gsfile]].
	native == nil ifTrue: [
		^ FileIO ___codecText___: inst ___renormaliseMode___ mode: mode encoding: encodingArg
			errors: errorsArg newline: newlineArg lineBuffering: lineBuffering].
	inst @env0:dynamicInstVarAt: #_encoding put: native.
	inst @env0:dynamicInstVarAt: #_newline put: (newlineArg == None ifTrue: [nil] ifFalse: [newlineArg]).
	lineBuffering ifTrue: [inst @env0:dynamicInstVarAt: #_lineBuffering put: true].
	"An attribute, as CPython's open() sets it (``text.mode = mode''), so
	vars() lists it (#3336); ___codecText___ sets it on _pyio's the same way."
	inst @env0:dynamicInstVarAt: #mode put: mode.
	^ inst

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
	"open() with buffering at its default; see
	___open___:mode:buffering:encoding:errors:newline:closefd:."

	^ self ___open___: fileArg mode: modeArg buffering: -1 encoding: encodingArg
		errors: errorsArg newline: newlineArg closefd: closefdArg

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
FileIO class >> ___openDescriptor___: fd mode: mode binary: isBinary readable: isReadable writable: isWritable buffering: buffering native: native encoding: encodingArg errors: errorsArg newline: newlineArg closefd: closefdArg [
	"open(fd, ...) -- a file object over a descriptor this session already
	has, as open(f.fileno(), 'rb', closefd=False) does (test_sax
	test_expat_binary_file_int_name).  Two kinds qualify:

	  * one a Grail file's fileno() handed out: the new object shares that
	    file's GsFile, and so its position -- which is what sharing a
	    descriptor means in CPython too.  closefd=False leaves it open when
	    the new object closes;
	  * one os may use (os class >> ___maySessionUse___:), os.open's and a
	    script's standard streams: _pyio.open, which is built on os's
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
				inst := (self ___classForBinary: isBinary buffering: buffering native: native
					readable: isReadable writable: isWritable) @env0:new.
				inst ___initGsFile___: gsfile name: fd mode: mode
					readable: isReadable writable: isWritable.
				closefdArg ___isTruthy___ ifFalse: [
					inst @env0:dynamicInstVarAt: #_closefd put: false].
				isBinary ifTrue: [^ inst ___renormaliseMode___].
				native == nil ifTrue: [
					^ self ___codecText___: inst ___renormaliseMode___ mode: mode encoding: encodingArg
						errors: errorsArg newline: newlineArg lineBuffering: buffering @env0:= 1].
				inst @env0:dynamicInstVarAt: #_encoding put: native.
				inst @env0:dynamicInstVarAt: #_newline put: (newlineArg == None ifTrue: [nil] ifFalse: [newlineArg]).
				buffering @env0:= 1 ifTrue: [inst @env0:dynamicInstVarAt: #_lineBuffering put: true].
				inst @env0:dynamicInstVarAt: #mode put: mode.
				^ inst].
	(os ___maySessionUse___: fd) ifTrue: [
		^ self ___pyioOpen___: { fd. mode. buffering.
				(encodingArg == nil) ifTrue: [None] ifFalse: [encodingArg].
				(errorsArg == nil) ifTrue: [None] ifFalse: [errorsArg].
				(newlineArg == nil) ifTrue: [None] ifFalse: [newlineArg].
				closefdArg }].
	^ (os instance) ___signalErrno: 9

]

{ #category : 'Grail-Opening' }
FileIO class >> ___openDescriptor___: fd mode: mode binary: isBinary readable: isReadable writable: isWritable native: native encoding: encodingArg errors: errorsArg newline: newlineArg closefd: closefdArg [
	"With buffering at its default; see
	___openDescriptor___:mode:binary:readable:writable:buffering:native:encoding:errors:newline:closefd:."

	^ self ___openDescriptor___: fd mode: mode binary: isBinary readable: isReadable
		writable: isWritable buffering: -1 native: native encoding: encodingArg
		errors: errorsArg newline: newlineArg closefd: closefdArg

]

{ #category : 'Grail-Opening' }
FileIO class >> ___openFlagsOf___: aBinaryMode [

	"The open(2) flags fileio.c opens a file of aBinaryMode with -- 'rb', 'wb',
	'ab' or 'xb', with a '+' -- which are what an opener is called with: the
	access mode, the creation flags of w, a and x, and close-on-exec."

	| table access flags |

	table := os ___openFlags.
	flags := table @env0:at: #O_CLOEXEC.
	access := aBinaryMode @env0:first.
	access @env0:= $w ifTrue: [
		flags := flags @env0:bitOr: ((table @env0:at: #O_CREAT) @env0:bitOr: (table @env0:at: #O_TRUNC))].
	access @env0:= $a ifTrue: [
		flags := flags @env0:bitOr: ((table @env0:at: #O_APPEND) @env0:bitOr: (table @env0:at: #O_CREAT))].
	access @env0:= $x ifTrue: [
		flags := flags @env0:bitOr: ((table @env0:at: #O_EXCL) @env0:bitOr: (table @env0:at: #O_CREAT))].
	(aBinaryMode @env0:includes: $+) ifTrue: [^ flags @env0:bitOr: 2].
	access @env0:= $r ifTrue: [^ flags].
	^ flags @env0:bitOr: 1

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

{ #category : 'Grail-Opening' }
FileIO class >> ___pyioOpen___: arguments [
	"_pyio.open with these positional arguments, building io's classes: a
	file open() answers prints ``<_io.BufferedRandom ...>'', and _pyio's own
	are subclasses that print ``_pyio'' (the end of _pyio.py)."

	| keywords |
	keywords := dict ___new___.
	keywords __setitem__: '_grail_io' _: true.
	^ ((io instance) ___pyioModule___ @env1:___pyAttrLoad___: #'open')
		@env1:value: arguments value: keywords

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
	"``io.FileIO(name)'' -- CPython's default mode is 'r' -- or
	``FileIO.__new__(cls)'', which opens nothing: __init__ does."

	(self ___isFileClass___: fileArg) ifTrue: [^ fileArg @env0:new].
	^ self ___construct___: fileArg mode: 'r'

]

{ #category : 'Grail-Opening' }
FileIO class >> __new__: fileArg _: modeArg [
	"``io.FileIO(name, mode)'', or ``FileIO.__new__(cls, name)'' (see
	__new__:)."

	(self ___isFileClass___: fileArg) ifTrue: [^ fileArg @env0:new].
	^ self ___construct___: fileArg mode: modeArg

]

{ #category : 'Grail-Opening' }
FileIO class >> _new: posArgs kw: kwArgs [

	"``io.FileIO(file, mode='r', closefd=True, opener=None)'' in its varargs
	form, which is also the form a keyword call arrives in, or
	``FileIO.__new__(cls, ...)'' (see __new__:)."

	(posArgs @env0:size @env0:> 0 and: [self ___isFileClass___: (posArgs @env0:at: 1)])
		ifTrue: [^ (posArgs @env0:at: 1) @env0:new].
	^ self @env0:new ___openInto___: posArgs kw: kwArgs

]

{ #category : 'Grail-Private' }
FileIO >> ___checkDescriptor___ [
	"GrailIOBase's (#2782)."

	^ super ___checkDescriptor___

]

{ #category : 'Grail-State' }
FileIO >> ___closeLayers___ [
	"_io_FileIO_close: a file closed while _finalizing is true was never
	closed by the program, and the ResourceWarning says so."

	self _finalizing ifTrue: [self ___deallocWarn___: self].
	^ super ___closeLayers___

]

{ #category : 'Grail-Private' }
FileIO >> ___descriptorIsClosed___ [
	"GrailIOBase's (#2782)."

	^ super ___descriptorIsClosed___

]

{ #category : 'Grail-Opening' }
FileIO >> ___init__: positional kw: keywords [
	"``super().__init__(...)'' in a subclass (#3664), or __init__ called again,
	which closes the file it had, as fileio.c does."

	(self @env0:dynamicInstVarAt: #_closed) == false ifTrue: [self close].
	self ___openInto___: positional kw: keywords.
	^ None

]

{ #category : 'Grail-Opening' }
FileIO >> ___initGsFile___: gsfile name: aName mode: aMode readable: isReadable writable: isWritable [
	"GrailIOBase's (#2782)."

	^ super ___initGsFile___: gsfile name: aName mode: aMode readable: isReadable writable: isWritable

]

{ #category : 'Grail-Private' }
FileIO >> ___ioRead___: n [
	"GrailIOBase's (#2782)."

	^ super ___ioRead___: n

]

{ #category : 'Grail-Private' }
FileIO >> ___ioReadline___: limit [
	"GrailIOBase's (#2782)."

	^ super ___ioReadline___: limit

]

{ #category : 'Grail-Private' }
FileIO >> ___ioReadlines___: aHint [
	"GrailIOBase's (#2782)."

	^ super ___ioReadlines___: aHint

]

{ #category : 'Grail-Private' }
FileIO >> ___ioSeek___: pos whence: whence [
	"GrailIOBase's (#2782)."

	^ super ___ioSeek___: pos whence: whence

]

{ #category : 'Grail-Private' }
FileIO >> ___ioTruncate___: size [
	"GrailIOBase's (#2782)."

	^ super ___ioTruncate___: size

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
	"GrailIOBase's (#2782)."

	^ super ___numberOfClosedDescriptor___

]

{ #category : 'Grail-Opening' }
FileIO >> ___openInto___: positional kw: keywords [

	"``io.FileIO(file, mode='r', closefd=True, opener=None)'' opened into SELF,
	its arguments bound and refused as Argument Clinic does it
	(Modules/_io/clinic/fileio.c.h): a mode is a str, and closefd is taken by
	its truth.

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
		opener: (arguments @env0:at: 4)

]

{ #category : 'Grail-Opening' }
FileIO >> ___openInto___: fileArg mode: modeArg [

	"``io.FileIO(file, mode)'' opened into SELF -- see ___openInto___:kw:."

	^ self ___openInto___: { fileArg. modeArg } kw: nil

]

{ #category : 'Grail-Opening' }
FileIO >> ___openInto___: aFile mode: aMode closefd: aClosefd [

	"Open aFile into SELF without an opener -- see ___openInto___:mode:closefd:opener:."

	^ self ___openInto___: aFile mode: aMode closefd: aClosefd opener: nil

]

{ #category : 'Grail-Opening' }
FileIO >> ___openInto___: aFile mode: aMode closefd: aClosefd opener: anOpener [

	"Open aFile -- a path, or a descriptor -- into SELF, refusing what is wrong
	in _io_FileIO___init___impl's order (fileio.c:279-405): the descriptor, then
	a path that is none (os.fspath's TypeError), then the mode, before anything
	is opened.

	An opener opens a path in place of open(2) (#3246): SELF is made over the
	descriptor it answers, which is SELF's own, so it is closed again if SELF
	cannot be made -- the EISDIR of a directory's, or a name SELF's __setattr__
	refuses.  A descriptor given as aFile is opened over as it is, and the
	opener is not called.

	A path with $ or a double quote, or one too long for GsFile, or a named
	pipe's (os >> ___pathNeedsOsOpen___:), is opened as an opener opens one, by
	os.open with fileio.c's flags and mode 0o666 (#2781): ___openPath___:
	opens through GsFile, which would expand it (see ___open___:...opener:)."

	| descriptor binaryMode noOpener |

	descriptor := FileIO ___descriptorIn___: aFile.
	descriptor == nil ifTrue: [(os instance) fspath: aFile].
	binaryMode := FileIO ___binaryModeOf___: aMode.
	descriptor == nil ifFalse: [
		^ self ___openOver___: descriptor named: aFile mode: binaryMode closefd: aClosefd].
	noOpener := anOpener == nil @env0:or: [anOpener == None].
	(noOpener @env0:and: [((os instance) ___pathNeedsOsOpen___: ((os instance) fspath: aFile)) @env0:not]) ifTrue: [
		^ self ___openPath___: aFile mode: binaryMode closefd: aClosefd].
	(FileIO ___pathHasNul___: ((os instance) fspath: aFile)) ifTrue: [
		^ ValueError ___signal___: 'embedded null byte'].
	aClosefd ifFalse: [^ ValueError ___signal___: 'Cannot use closefd=False with file name'].
	descriptor := noOpener
		ifTrue: [(os instance) open: aFile _: (FileIO ___openFlagsOf___: binaryMode) _: 8r666]
		ifFalse: [FileIO ___descriptorFromOpener___: anOpener path: aFile mode: binaryMode].
	^ [self ___openOver___: descriptor named: aFile mode: binaryMode closefd: true]
		@env0:ifCurtailed: [(DescriptorFile @env0:on: descriptor) @env0:close]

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
	"A refused name leaves the descriptor to the caller, so SELF must not close
	it when it is collected (GrailIOBase >> __del__)."
	[self __setattr__: 'name' _: aName]
		@env0:ifCurtailed: [self @env0:dynamicInstVarAt: #_closed put: true].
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
		buffering: 0
		encoding: nil
		errors: nil
		newline: nil
		closefd: aClosefd.
	self ___initGsFile___: (opened @env0:dynamicInstVarAt: #_gsfile)
		name: (opened @env0:dynamicInstVarAt: #_name)
		mode: (opened @env0:dynamicInstVarAt: #_mode)
		readable: (opened @env0:dynamicInstVarAt: #_readable)
		writable: (opened @env0:dynamicInstVarAt: #_writable).
	"The file is SELF's now: the one that opened it must not close it when it
	is collected (GrailIOBase >> __del__)."
	opened @env0:dynamicInstVarAt: #_closed put: true.
	self ___renormaliseMode___.
	[self __setattr__: 'name' _: (opened @env0:dynamicInstVarAt: #_name)]
		@env0:ifCurtailed: [
			(opened @env0:dynamicInstVarAt: #_gsfile) @env0:close.
			self @env0:dynamicInstVarAt: #_closed put: true].
	^ self

]

{ #category : 'Grail-Printing' }
FileIO >> ___optionalAttribute___: aName [
	"GrailIOBase's (#2782)."

	^ super ___optionalAttribute___: aName

]

{ #category : 'Grail-Attribute Access' }
FileIO >> ___readOnlyAttributeNames___ [
	"mode, closed, closefd and _blksize are getsets with no setter on
	CPython's FileIO."

	^ #('closed' 'closefd' 'mode' '_blksize')

]

{ #category : 'Grail-Opening' }
FileIO >> ___renormaliseMode___ [
	"GrailIOBase's (#2782)."

	^ super ___renormaliseMode___

]

{ #category : 'Grail-Printing' }
FileIO >> ___withReprGuard___: aBlock [
	"GrailIOBase's (#2782)."

	^ super ___withReprGuard___: aBlock

]

{ #category : 'Grail-Attribute Access' }
FileIO >> __delattr__: name [
	"_finalizing is a C bool field in CPython, which cannot be deleted."

	name @env0:asString @env0:= '_finalizing' ifTrue: [
		^ TypeError ___signal___: 'can''t delete numeric/char attribute'].
	^ super __delattr__: name

]

{ #category : 'Grail-Context manager' }
FileIO >> __enter__ [
	"GrailIOBase's (#2782)."

	^ super __enter__

]

{ #category : 'Grail-Context manager' }
FileIO >> __exit__: a _: b _: c [
	"GrailIOBase's (#2782)."

	^ super __exit__: a _: b _: c

]

{ #category : 'Grail-Iter protocol' }
FileIO >> __iter__ [
	"GrailIOBase's (#2782)."

	^ super __iter__

]

{ #category : 'Grail-Iter protocol' }
FileIO >> __next__ [
	"GrailIOBase's (#2782)."

	^ super __next__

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
	"_finalizing is a C bool field in CPython, which takes only a bool."

	(name @env0:asString @env0:= '_finalizing'
		and: [(value @env0:isKindOf: Boolean) @env0:not]) ifTrue: [
			^ TypeError ___signal___: 'attribute value type must be bool'].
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
	"GrailIOBase's (#2782), and a file whose __init__ has not run is closed."

	(self @env0:dynamicInstVarAt: #_closed) == nil ifTrue: [^ ValueError ___signal___: 'I/O operation on closed file'].
	^ super _checkOpen

]

{ #category : 'Grail-Private' }
FileIO >> _checkReadable [
	"GrailIOBase's (#2782)."

	^ super _checkReadable

]

{ #category : 'Grail-Private' }
FileIO >> _checkWritable [
	"GrailIOBase's (#2782)."

	^ super _checkWritable

]

{ #category : 'Grail-Finalization' }
FileIO >> _dealloc_warn: aSource [
	"CPython's FileIO._dealloc_warn (fileio_dealloc_warn), which a buffered or
	text file collected open calls on its raw file, passing itself: the
	ResourceWarning names the outermost file.  _pyio's buffered and text
	classes, which are io's, ask for it by name."

	^ self ___deallocWarn___: aSource

]

{ #category : 'Grail-State' }
FileIO >> _finalizing [
	"Whether the file is being finalized (fileio's finalizing field).  A
	close() while it is true warns that the file was left open."

	^ (self @env0:dynamicInstVarAt: #_finalizing) == true

]

{ #category : 'Grail-Private' }
FileIO >> _rawRead: n [
	"GrailIOBase's (#2782)."

	^ super _rawRead: n

]

{ #category : 'Grail-Private' }
FileIO >> _rawReadline: limit [
	"GrailIOBase's (#2782)."

	^ super _rawReadline: limit

]

{ #category : 'Grail-Private' }
FileIO >> _readToEnd [
	"GrailIOBase's (#2782)."

	^ super _readToEnd

]

{ #category : 'Grail-Private' }
FileIO >> _remaining [
	"GrailIOBase's (#2782)."

	^ super _remaining

]

{ #category : 'Grail-State' }
FileIO >> close [
	"GrailIOBase's (#2782).  A file whose __init__ has not run has nothing to
	close."

	(self @env0:dynamicInstVarAt: #_closed) == nil ifTrue: [^ None].
	^ super close

]

{ #category : 'Grail-State' }
FileIO >> closed [
	"GrailIOBase's (#2782), and a file whose __init__ has not run is closed."

	(self @env0:dynamicInstVarAt: #_closed) == nil ifTrue: [^ true].
	^ super closed

]

{ #category : 'Grail-State' }
FileIO >> closefd [

	"Whether close() closes the descriptor too (fileio_get_closefd,
	Modules/_io/fileio.c:1284)."

	^ (self @env0:dynamicInstVarAt: #_closefd) ~~ false

]

{ #category : 'Grail-State' }
FileIO >> fileno [
	"GrailIOBase's (#2782)."

	^ super fileno

]

{ #category : 'Grail-State' }
FileIO >> flush [
	"GrailIOBase's (#2782)."

	^ super flush

]

{ #category : 'Grail-State' }
FileIO >> isatty [
	"GrailIOBase's (#2782)."

	^ super isatty

]

{ #category : 'Grail-State' }
FileIO >> mode [
	"GrailIOBase's (#2782)."

	^ super mode

]

{ #category : 'Grail-State' }
FileIO >> name [
	"GrailIOBase's (#2782)."

	^ super name

]

{ #category : 'Grail-Reading' }
FileIO >> read [
	"GrailIOBase's (#2782)."

	^ super read

]

{ #category : 'Grail-Reading' }
FileIO >> read: n [
	"GrailIOBase's (#2782)."

	^ super read: n

]

{ #category : 'Grail-State' }
FileIO >> readable [
	"GrailIOBase's (#2782)."

	^ super readable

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
	"GrailIOBase's, which the buffered files share."

	^ self ___readInto___: aBuffer

]

{ #category : 'Grail-Reading' }
FileIO >> readline [
	"GrailIOBase's (#2782)."

	^ super readline

]

{ #category : 'Grail-Reading' }
FileIO >> readline: limit [
	"GrailIOBase's (#2782)."

	^ super readline: limit

]

{ #category : 'Grail-Reading' }
FileIO >> readlines [
	"GrailIOBase's (#2782)."

	^ super readlines

]

{ #category : 'Grail-Reading' }
FileIO >> readlines: aHint [
	"GrailIOBase's (#2782)."

	^ super readlines: aHint

]

{ #category : 'Grail-Position' }
FileIO >> seek: pos [
	"GrailIOBase's (#2782)."

	^ super seek: pos

]

{ #category : 'Grail-Position' }
FileIO >> seek: pos _: whence [
	"GrailIOBase's (#2782)."

	^ super seek: pos _: whence

]

{ #category : 'Grail-State' }
FileIO >> seekable [
	"GrailIOBase's (#2782), and False too over a descriptor lseek(2) refuses,
	as a pipe's (_io_FileIO_seekable_impl)."

	| file |
	super seekable ifFalse: [^ false].
	file := self @env0:dynamicInstVarAt: #_gsfile.
	(file @env0:isKindOf: DescriptorFile) ifFalse: [^ true].
	^ [file @env0:position. true] @env0:on: OSError do: [:ex | ex @env0:return: false]

]

{ #category : 'Grail-Position' }
FileIO >> tell [
	"GrailIOBase's (#2782)."

	^ super tell

]

{ #category : 'Grail-Position' }
FileIO >> truncate [
	"GrailIOBase's (#2782)."

	^ super truncate

]

{ #category : 'Grail-Position' }
FileIO >> truncate: size [
	"GrailIOBase's (#2782)."

	^ super truncate: size

]

{ #category : 'Grail-State' }
FileIO >> writable [
	"GrailIOBase's (#2782)."

	^ super writable

]

{ #category : 'Grail-Writing' }
FileIO >> write: data [
	"GrailIOBase's (#2782)."

	^ super write: data

]

{ #category : 'Grail-Writing' }
FileIO >> writelines: lines [
	"GrailIOBase's (#2782)."

	^ super writelines: lines

]

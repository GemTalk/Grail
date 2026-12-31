Extension { #name : 'GrailIOBase' }

{ #category : 'Grail-Opening' }
GrailIOBase class >> ___bufferedClassReadable: isReadable writable: isWritable [
	"The buffered binary file open() answers for a file that reads, writes or
	both, as CPython's open() chooses it."

	(isReadable @env0:and: [isWritable]) ifTrue: [^ BufferedRandom].
	isReadable ifTrue: [^ BufferedReader].
	^ BufferedWriter

]

{ #category : 'Grail-Private' }
GrailIOBase class >> ___closedFileMessage [
	"CPython's buffered and text files say it with a full stop; its raw FileIO
	without (FileIO class >> ___closedFileMessage)."

	^ 'I/O operation on closed file.'

]

{ #category : 'Grail-Private' }
GrailIOBase class >> ___detachedMessage [
	"What a buffered file says once detach() has handed its raw file on."

	^ 'raw stream has been detached'

]

{ #category : 'Grail-State' }
GrailIOBase class >> ___isTerminal___: aFile [
	"Whether aFile, the GsFile or DescriptorFile under a stream, is a terminal.

	Not GsFile >> isTerminal alone: it begins ``pathName at: 1 equals: 'std''',
	and a Utf8 refuses at:equals: with rtErrShouldNotImplement, which no
	``except'' can catch.  A file opened by a name that is not valid UTF-8 has
	a Utf8 pathName (os >> ___primPath___:).  So on Linux, which accepts such
	names, every text-mode open of one died AFTER the file was opened, when
	open() asked whether to line-buffer, and so did isatty() (#3100).

	GsFile answers true only for the standard streams, whose pathName is the
	String 'stdin', 'stdout' or 'stderr', so a Utf8 pathName is no terminal."

	((aFile @env0:isKindOf: GsFile)
		@env0:and: [aFile @env0:pathName @env0:isKindOf: ByteArray])
			ifTrue: [^ false].
	^ (aFile @env0:isTerminal) == true

]

{ #category : 'Grail-Private' }
GrailIOBase class >> ___notOpenForReadingMessage [

	^ 'File not open for reading'

]

{ #category : 'Grail-Private' }
GrailIOBase class >> ___notOpenForWritingMessage [

	^ 'File not open for writing'

]

{ #category : 'Grail-Introspection' }
GrailIOBase class >> __module__ [
	"CPython's io classes come from its C accelerator, _io."

	^ '_io'

]

{ #category : 'Grail-Private' }
GrailIOBase >> ___checkDescriptor___ [
	"EBADF once the descriptor under this open file is closed: CPython's FileIO
	does not notice the close, so every operation that reaches the descriptor
	fails as the system call does (test_fileio's ClosedFDRaises tests close
	``f.fileno()'' under the file)."

	self ___descriptorIsClosed___ ifTrue: [^ os instance ___signalErrno: 9]

]

{ #category : 'Grail-State' }
GrailIOBase >> ___closeLayers___ [
	"close() once it has flushed.  A file opened over a borrowed descriptor
	with closefd=False leaves the GsFile to its owner.

	A file whose descriptor was closed underneath still closes, and then
	reports EBADF: CPython's close(2) fails after the file has let go of the
	descriptor, so a second close() is quiet.

	Closing any layer closes them all -- a text file, its buffer, the buffer's
	raw file (___layers___) -- as in CPython, where each closes the one under
	it and answers closed by asking it."

	| state gsfile layers owners fd owner lostDescriptor |
	state := self @env0:dynamicInstVarAt: #_closed.
	state == true ifTrue: [^ None].
	state == #detached ifTrue: [
		^ ValueError ___signal___: self @env0:class ___detachedMessage].
	gsfile := self @env0:dynamicInstVarAt: #_gsfile.
	layers := self ___layers___.
	owners := SessionTemps @env0:current @env0:at: #'Grail_io_fd_owners' ifAbsent: [nil].
	owners == nil ifFalse: [
		fd := gsfile @env0:fileDescriptor.
		(fd isKindOf: SmallInteger) ifTrue: [
			owner := owners @env0:at: fd ifAbsent: [nil].
			(owner == self @env0:or: [owner ~~ nil @env0:and: [layers ~~ nil
				@env0:and: [layers @env0:includes: owner]]])
					ifTrue: [owners @env0:removeKey: fd]]].
	lostDescriptor := self ___descriptorIsClosed___.
	(self @env0:dynamicInstVarAt: #_closefd) == false ifFalse: [gsfile @env0:close].
	self @env0:dynamicInstVarAt: #_closed put: true.
	layers == nil ifFalse: [
		layers @env0:do: [:each | each @env0:dynamicInstVarAt: #_closed put: true]].
	(lostDescriptor @env0:and: [(self @env0:dynamicInstVarAt: #_closefd) ~~ false])
		ifTrue: [^ os instance ___signalErrno: 9].
	^ None

]

{ #category : 'Grail-Finalization' }
GrailIOBase >> ___deallocWarn___: aSource [
	"CPython's fileio_dealloc_warn, for a file collected open: ``ResourceWarning:
	unclosed file <repr>'', naming aSource -- the outermost file, which a
	buffered or text file passes down -- when this one would close its
	descriptor.  One opened with closefd=False, or already closed, is quiet.
	The warning cannot escape into the code that reached the collection."

	| state |
	state := self @env0:dynamicInstVarAt: #_closed.
	state == false ifFalse: [^ None].
	(self @env0:dynamicInstVarAt: #_closefd) == false ifTrue: [^ None].
	[ | wmClass |
		wmClass := Python @env0:at: #warnings otherwise: nil.
		wmClass == nil ifFalse: [
			wmClass instance
				___warn___: 'unclosed file ' @env0:, ((builtins @env1:instance) @env1:repr: aSource) @env0:asString
				category: ResourceWarning
				stacklevel: 1]]
		@env0:on: AbstractException
		do: [:ex |
			((ex @env0:isKindOf: AlmostOutOfStack)
				or: [ex @env0:isKindOf: AlmostOutOfStackError])
					ifTrue: [ex @env0:pass].
			ex @env0:return: nil].
	^ None

]

{ #category : 'Grail-Private' }
GrailIOBase >> ___descriptorIsClosed___ [
	"Whether the descriptor under this file was closed while the file stayed
	open: by os.close of the number fileno() handed out, or, for a file over a
	borrowed descriptor, by the file that lent it.  Either closes the GsFile,
	which is the one record of the descriptor."

	^ (self @env0:dynamicInstVarAt: #_gsfile) @env0:isOpen == false

]

{ #category : 'Grail-State' }
GrailIOBase >> ___detach___ [
	"detach() of this layer, which the caller has flushed: it stops working --
	every operation then says ___detachedMessage -- and leaves the layers that
	close together, while the one under it, which the caller answers, carries
	on with the file.  Its name goes too, so reading it reaches the name
	method, which refuses."

	| layers |
	self @env0:dynamicInstVarAt: #_closed put: #detached.
	layers := self ___layers___.
	layers == nil ifFalse: [layers @env0:remove: self ifAbsent: [nil]].
	(self @env0:dynamicInstVarAt: #name) == nil ifFalse: [
		self @env0:removeDynamicInstVar: #name]

]

{ #category : 'Grail-Opening' }
GrailIOBase >> ___initGsFile___: gsfile name: aName mode: aMode readable: isReadable writable: isWritable [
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
	"Watched, so that a file collected open warns and closes (__del__)."
	^ self ___grailWatchForDel___

]

{ #category : 'Grail-Private' }
GrailIOBase >> ___ioRead___: n [
	"read(size=-1) - read up to size bytes; -1 / None means to EOF."

	self _checkReadable.
	(n == nil @env0:or: [n == None @env0:or: [n @env0:< 0]]) ifTrue: [
		^ (self _readToEnd) @env0:asByteArray].
	^ (self _rawRead: n) @env0:asByteArray

]

{ #category : 'Grail-Private' }
GrailIOBase >> ___ioReadline___: limit [
	self _checkReadable.
	^ (self _rawReadline: limit) @env0:asByteArray

]

{ #category : 'Grail-Private' }
GrailIOBase >> ___ioReadlines___: aHint [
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
GrailIOBase >> ___ioSeek___: pos whence: whence [
	"FileIO.seek(pos, whence=0): 0=set, 1=cur, 2=end, in bytes, answering the
	new position.  Both arguments are indexes, as in CPython: whence is
	converted first (Argument Clinic's ``int''), pos after the closed check
	(portable_lseek), so a float, a str or a list is CPython's TypeError, and
	an object with __index__ is its int.  They used to reach the GsFile as
	they came, and ``f.seek(0.0)'' ended the program with an OutOfRange no
	except can catch (#3245).

	What lseek(2) refuses -- a position before the start of the file, a whence
	that is not 0, 1 or 2 -- is its OSError, EINVAL.  The buffered and text
	files check whence themselves first (GrailBufferedIOBase, TextIOWrapper).
	GsFile has no SEEK_DATA or SEEK_HOLE, which Linux's lseek takes as 3 and 4."

	| where offset f target |
	where := whence ___asIndex___.
	self _checkOpen.
	self ___checkDescriptor___.
	offset := pos ___asIndex___.
	f := self @env0:dynamicInstVarAt: #_gsfile.
	where @env0:= 0
		ifTrue: [target := offset]
		ifFalse: [where @env0:= 1
			ifTrue: [target := f @env0:position @env0:+ offset]
			ifFalse: [where @env0:= 2
				ifTrue: [target := f @env0:fileSize @env0:+ offset]
				ifFalse: [^ (os instance) ___signalErrno: 22]]].
	target @env0:< 0 ifTrue: [^ (os instance) ___signalErrno: 22].
	where @env0:= 0
		ifTrue: [f @env0:position: target]
		ifFalse: [where @env0:= 1
			"GsFile seekFromCurrent: rejects negative offsets; skip: does a
			proper relative seek in both directions."
			ifTrue: [f @env0:skip: offset]
			ifFalse: [f @env0:seekFromEnd: offset]].
	^ f @env0:position

]

{ #category : 'Grail-Private' }
GrailIOBase >> ___ioTruncate___: size [
	"FileIO.truncate(size=None) (Modules/_io/fileio.c,
	_io_FileIO_truncate_impl): ftruncate(2) on the descriptor -- to the current
	position when no size is given -- answering the size and leaving the
	position where it was.  The GsFile's buffered writes go first, so the
	descriptor holds them; flushing a file open for reading and writing moves
	the GsFile to the end of what it had read ahead, so the position is put
	back.  It used to refuse outright (test_fileio testTruncate).

	A size is an index, converted after the writable check as CPython's is,
	and what answers is the object given, as CPython's truncate answers
	posobj: ``f.truncate(True)'' is True."

	| gsfile position length |
	self _checkWritable.
	gsfile := self @env0:dynamicInstVarAt: #_gsfile.
	position := self tell.
	gsfile @env0:flush.
	gsfile @env0:position: position.
	(size == nil or: [size == None]) ifTrue: [
		(os instance) ftruncate: self fileno _: position.
		^ position].
	length := size ___asIndex___.
	(os instance) ftruncate: self fileno _: length.
	^ size

]

{ #category : 'Grail-State' }
GrailIOBase >> ___layer___: aClass [
	"A layer of class aClass over this file's GsFile -- the buffer under a text
	file, the raw file under a buffer -- with this file's bookkeeping and a
	binary mode, closing with it (___layers___)."

	| layer layers |
	layer := aClass @env0:new.
	#(#_gsfile #_name #name #_mode #_closed #_readable #_writable #_fileno #_closefd #_streamOnly)
		@env0:do: [:key | | value |
			value := self @env0:dynamicInstVarAt: key.
			value == nil ifFalse: [layer @env0:dynamicInstVarAt: key put: value]].
	layers := self ___layers___.
	layers == nil ifTrue: [
		layers := IdentitySet @env0:new.
		layers @env0:add: self.
		self @env0:dynamicInstVarAt: #_layers put: layers].
	layers @env0:add: layer.
	layer @env0:dynamicInstVarAt: #_layers put: layers.
	^ layer ___renormaliseMode___

]

{ #category : 'Grail-State' }
GrailIOBase >> ___layers___ [
	"The layers over this file's GsFile that close together, this one among
	them, as an IdentitySet they all share; nil while it has none."

	^ self @env0:dynamicInstVarAt: #_layers

]

{ #category : 'Grail-Attribute Access' }
GrailIOBase >> ___notWritableMessageFor___: aName [
	"CPython's refusal of an assignment to a getset with no setter, naming this
	file's own type -- or to a read-only member, which names nothing."

	(self ___readOnlyMemberNames___ @env0:includes: aName @env0:asString) ifTrue: [
		^ 'readonly attribute'].
	^ 'attribute ''' @env0:, aName @env0:asString @env0:, ''' of '''
		@env0:, self ___pyTypeNameForError___ @env0:asString @env0:, ''' objects is not writable'

]

{ #category : 'Grail-Private' }
GrailIOBase >> ___numberOfClosedDescriptor___ [
	"The number the descriptor closed underneath had, as ___initGsFile___...
	recorded it."

	| fd |
	fd := self @env0:dynamicInstVarAt: #_fileno.
	((fd isKindOf: Integer) and: [fd @env0:>= 0]) ifFalse: [
		^ OSError ___signal___: FileIO ___filenoUnavailableMessage].
	^ fd

]

{ #category : 'Grail-Printing' }
GrailIOBase >> ___optionalAttribute___: aName [
	"The attribute, or nil when the file has none: PyObject_GetOptionalAttr,
	which the reprs read the name and the mode with."

	^ [self ___pyAttrLoad___: aName] @env0:on: AttributeError do: [:error | nil]

]

{ #category : 'Grail-Reflection' }
GrailIOBase >> ___pyHiddenStateNames___ [
	"The dynamic instVars that are Grail's implementation of the file, not
	attributes of it, which vars() and __dict__ leave out: CPython's files
	keep their descriptor, mode and flags in C fields, and a FileIO's
	__dict__ holds only ``name'' and what was assigned (#3336).  A buffered
	or text file's ``name'' is hidden too (GrailBufferedIOBase,
	TextIOWrapper), as CPython's reads its raw file's and stores none."

	^ #( #_buffer #_chunkSize #_closed #_closefd #_encoding #_fileno #_finalizing #_gsfile
		#_layers #_lineBuffering #_mode #_name #_newline #_raw #_readable
		#_seennl #_skipLf #_streamOnly #_telling #_writable )

]

{ #category : 'Grail-Reading' }
GrailIOBase >> ___readInto___: aBuffer [
	"readinto(b): read as many bytes as the writable buffer b holds -- a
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

{ #category : 'Grail-Attribute Access' }
GrailIOBase >> ___readOnlyAttributeNames___ [
	"closed is a getset with no setter on every CPython file."

	^ #('closed')

]

{ #category : 'Grail-Attribute Access' }
GrailIOBase >> ___readOnlyMemberNames___ [
	"Which of ___readOnlyAttributeNames___ are read-only MEMBERS in CPython,
	which refuse an assignment as ``readonly attribute''."

	^ #()

]

{ #category : 'Grail-Opening' }
GrailIOBase >> ___renormaliseMode___ [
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
GrailIOBase >> ___withReprGuard___: aBlock [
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

{ #category : 'Grail-Finalization' }
GrailIOBase >> __del__ [
	"CPython's IOBase finalizer (iobase_finalize; _pyio's IOBase.__del__): a
	file collected open says so with a ResourceWarning (___deallocWarn___:)
	and is closed through its close attribute, so a subclass's close runs,
	and flush with it.  A file that cannot say whether it is closed -- a
	detached one -- is left alone, as CPython leaves one whose ``closed''
	raises.  Watched from ___initGsFile___:name:mode:readable:writable:.

	CPython's destructor runs when the last reference goes; Grail's at the
	collection that finds the file dead (Object >> ___grailWatchForDel___),
	after that of anything that died with it and refers to it, such as the
	buffer over a raw file (FinalizerEphemeron class >> _referrerFirst:)."

	| closed |
	closed := [(self ___pyAttrLoad___: #closed) ___isTruthy___]
		@env0:on: AbstractException
		do: [:ex |
			((ex @env0:isKindOf: AlmostOutOfStack)
				or: [ex @env0:isKindOf: AlmostOutOfStackError])
					ifTrue: [ex @env0:pass].
			ex @env0:return: true].
	closed ifTrue: [^ None].
	self ___deallocWarn___: self.
	(self ___pyAttrLoad___: #close) ___pyCallValue___: #() kw: nil.
	^ None

]

{ #category : 'Grail-Attribute Access' }
GrailIOBase >> __delattr__: name [
	"A read-only attribute cannot be deleted either: CPython's getset with no
	setter refuses a delete in the words it refuses an assignment in."

	(self ___readOnlyAttributeNames___ @env0:includes: name @env0:asString) ifTrue: [
		^ AttributeError ___signal___: (self ___notWritableMessageFor___: name)].
	^ super __delattr__: name

]

{ #category : 'Grail-Introspection' }
GrailIOBase >> __dict__ [
	"``f.__dict__'': the live view of the attributes of a file open() or
	io.FileIO() made, or of an instance of a Python subclass of one, as vars()
	lists them.  CPython's files all carry one (_io._IOBase's, which this
	class is), and the read raised AttributeError here though a store worked
	(#3336).  The file's own state is not in it (___pyHiddenStateNames___).

	No <grailSubclassInstanceDict>, unlike StringIO's: CPython lists
	__dict__ in _IOBase's namespace and in dir() of every file class, and a
	subclass's namespace does not list it, as here."

	^ self ___grailInstanceDictView___

]

{ #category : 'Grail-Context manager' }
GrailIOBase >> __enter__ [
	^ self

]

{ #category : 'Grail-Context manager' }
GrailIOBase >> __exit__: a _: b _: c [
	self close.
	^ false

]

{ #category : 'Grail-Serialization' }
GrailIOBase >> __getstate__ [
	"_PyIOBase_cannot_pickle (Modules/_io/iobase.c): CPython's FileIO,
	buffered and text files refuse pickling with a TypeError naming their
	type.  Grail's default reduction pickled the file's instance variables
	instead and failed on its GsFile, with a PicklingError (test_io
	test_pickling).  A subclass that defines __getstate__ pickles as it says,
	as in CPython."

	| name |
	name := [((self @env1:__class__) ___pyAttrLoad___: #'__name__') @env0:asString]
		@env0:on: AbstractException
		do: [:ex | ex @env0:return: self @env0:class @env0:name @env0:asString].
	^ TypeError ___signal___: 'cannot pickle ''' @env0:, name @env0:, ''' instances'

]

{ #category : 'Grail-Iter protocol' }
GrailIOBase >> __iter__ [
	"iobase_iter (Modules/_io/iobase.c): a closed file refuses with
	ValueError, and IOBase's message, with its full stop, whatever the class.
	This answered the file, and only the first next() found it closed
	(test_io test_io_after_close)."

	(self @env0:dynamicInstVarAt: #_closed) == true ifTrue: [
		^ ValueError ___signal___: 'I/O operation on closed file.'].
	self _checkOpen.
	^ self

]

{ #category : 'Grail-Iter protocol' }
GrailIOBase >> __next__ [
	| line |
	line := self readline.
	line @env0:isEmpty ifTrue: [
		StopIteration ___signal___: ''
	].
	^ line

]

{ #category : 'Grail-Attribute Access' }
GrailIOBase >> __setattr__: name _: value [
	"mode and closed are getsets with no setter in CPython: assigning one is
	AttributeError.  Grail's are reader methods, and a store beside one made
	a dynamic instVar the reader then ignored, so the assignment silently did
	nothing (test_fileio testAttributes)."

	(self ___readOnlyAttributeNames___ @env0:includes: name @env0:asString) ifTrue: [
		^ AttributeError ___signal___: (self ___notWritableMessageFor___: name)].
	^ super __setattr__: name _: value

]

{ #category : 'Grail-Private' }
GrailIOBase >> _checkClosed [
	"IOBase._checkClosed(): ValueError on a closed file."

	self _checkOpen.
	^ None

]

{ #category : 'Grail-Private' }
GrailIOBase >> _checkOpen [
	"Closed, or -- the other state _closed can hold -- detached: a layer whose
	detach() handed its file to the layer under it (___detach___)."

	| state |
	state := self @env0:dynamicInstVarAt: #_closed.
	state == true ifTrue: [
		^ ValueError ___signal___: self @env0:class ___closedFileMessage].
	state == #detached ifTrue: [
		^ ValueError ___signal___: self @env0:class ___detachedMessage]

]

{ #category : 'Grail-Private' }
GrailIOBase >> _checkReadable [
	self _checkOpen.
	(self @env0:dynamicInstVarAt: #_readable) == true ifFalse: [
		UnsupportedOperation ___signal___: self @env0:class ___notOpenForReadingMessage].
	self ___checkDescriptor___

]

{ #category : 'Grail-Private' }
GrailIOBase >> _checkSeekable [
	"IOBase._checkSeekable(): UnsupportedOperation on a file that cannot seek."

	self seekable ifFalse: [
		^ UnsupportedOperation ___signal___: 'File or stream is not seekable.'].
	^ None

]

{ #category : 'Grail-Private' }
GrailIOBase >> _checkWritable [
	self _checkOpen.
	(self @env0:dynamicInstVarAt: #_writable) == true ifFalse: [
		UnsupportedOperation ___signal___: self @env0:class ___notOpenForWritingMessage].
	self ___checkDescriptor___

]

{ #category : 'Grail-Private' }
GrailIOBase >> _rawRead: n [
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
GrailIOBase >> _rawReadline: limit [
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
GrailIOBase >> _readToEnd [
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
GrailIOBase >> _remaining [
	| f |
	f := self @env0:dynamicInstVarAt: #_gsfile.
	^ (f @env0:fileSize @env0:- f @env0:position) @env0:max: 0

]

{ #category : 'Grail-State' }
GrailIOBase >> close [
	"Idempotent, like CPython.  It flushes first, as CPython's IOBase.close
	does (iobase_close): through the attribute, so a subclass's flush runs,
	or one set on the instance -- test_io's check_flush_error_on_close sets
	one that raises.  Whatever flush raises propagates, and the file is
	closed all the same.  A file whose descriptor was closed underneath has
	nothing to flush to.  ___closeLayers___ does the closing."

	| state |
	state := self @env0:dynamicInstVarAt: #_closed.
	state == true ifTrue: [^ None].
	state == #detached ifTrue: [
		^ ValueError ___signal___: self @env0:class ___detachedMessage].
	self ___descriptorIsClosed___ ifFalse: [
		[(self ___pyAttrLoad___: #flush) ___pyCallValue___: #() kw: nil]
			@env0:ifCurtailed: [
				[self ___closeLayers___]
					@env0:on: AbstractException
					do: [:ex | ex @env0:return: nil]]].
	^ self ___closeLayers___

]

{ #category : 'Grail-State' }
GrailIOBase >> closed [
	"A detached layer has no file to ask, and says so, as CPython's do."

	| state |
	state := self @env0:dynamicInstVarAt: #_closed.
	state == #detached ifTrue: [
		^ ValueError ___signal___: self @env0:class ___detachedMessage].
	^ state

]

{ #category : 'Grail-State' }
GrailIOBase >> fileno [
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
GrailIOBase >> flush [
	self _checkOpen.
	(self @env0:dynamicInstVarAt: #_gsfile) @env0:flush.
	^ None

]

{ #category : 'Grail-State' }
GrailIOBase >> isatty [
	"Whether this stream is attached to a terminal.  GsFile answers this
	for the standard streams (``isTerminal'' tests the file kind); it was
	previously hardcoded false, which made ``sys.stdout.isatty()'' lie in
	an interactive topaz session."

	self _checkOpen.
	self ___descriptorIsClosed___ ifTrue: [^ false].
	^ GrailIOBase ___isTerminal___: (self @env0:dynamicInstVarAt: #_gsfile)

]

{ #category : 'Grail-State' }
GrailIOBase >> mode [
	^ (self @env0:dynamicInstVarAt: #_mode)

]

{ #category : 'Grail-State' }
GrailIOBase >> name [
	"The name is an ordinary attribute, as CPython's is: stored when the file
	is made (___initGsFile___), so this reader is reached only once it is
	gone -- ``del f.name'' -- or by a Smalltalk send, and answers what the
	attribute read would."

	| stored |
	stored := self @env0:dynamicInstVarAt: #name.
	stored == nil ifTrue: [
		"A detached layer's name went with its file (___detach___)."
		(self @env0:dynamicInstVarAt: #_closed) == #detached ifTrue: [
			^ ValueError ___signal___: self @env0:class ___detachedMessage].
		^ AttributeError @env0:___signalMissing___: #name on: self].
	^ stored

]

{ #category : 'Grail-Reading' }
GrailIOBase >> read [
	^ self ___ioRead___: -1

]

{ #category : 'Grail-Reading' }
GrailIOBase >> read: n [
	"read(size=-1).  The size is converted before anything is checked, as
	Argument Clinic converts it: a float is a TypeError even on a file not
	open for reading (#3245)."

	^ self ___ioRead___: (n ___asSizeOr: -1)

]

{ #category : 'Grail-State' }
GrailIOBase >> readable [
	self _checkOpen.
	^ (self @env0:dynamicInstVarAt: #_readable) == true

]

{ #category : 'Grail-Reading' }
GrailIOBase >> readline [
	^ self ___ioReadline___: -1

]

{ #category : 'Grail-Reading' }
GrailIOBase >> readline: limit [
	"readline(size=-1), the size converted first as read:'s is."

	^ self ___ioReadline___: (limit ___asSizeOr: -1)

]

{ #category : 'Grail-Reading' }
GrailIOBase >> readlines [
	"Read all remaining lines into a list.  Goes through self readline
	so the TextIOWrapper subclass inherits this unchanged."

	^ self ___ioReadlines___: None

]

{ #category : 'Grail-Reading' }
GrailIOBase >> readlines: aHint [
	"readlines(hint=-1), the hint converted first as read:'s size is."

	^ self ___ioReadlines___: (aHint ___asSizeOr: -1)

]

{ #category : 'Grail-Position' }
GrailIOBase >> seek: pos [
	^ self ___ioSeek___: pos whence: 0

]

{ #category : 'Grail-Position' }
GrailIOBase >> seek: pos _: whence [
	^ self ___ioSeek___: pos whence: whence

]

{ #category : 'Grail-State' }
GrailIOBase >> seekable [
	"False once the descriptor is closed underneath, where CPython's lseek
	fails."

	self _checkOpen.
	^ self ___descriptorIsClosed___ @env0:not

]

{ #category : 'Grail-Position' }
GrailIOBase >> tell [
	self _checkOpen.
	self ___checkDescriptor___.
	^ (self @env0:dynamicInstVarAt: #_gsfile) @env0:position

]

{ #category : 'Grail-Position' }
GrailIOBase >> truncate [
	^ self ___ioTruncate___: nil

]

{ #category : 'Grail-Position' }
GrailIOBase >> truncate: size [
	^ self ___ioTruncate___: size

]

{ #category : 'Grail-State' }
GrailIOBase >> writable [
	self _checkOpen.
	^ (self @env0:dynamicInstVarAt: #_writable) == true

]

{ #category : 'Grail-Writing' }
GrailIOBase >> write: data [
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
GrailIOBase >> writelines: lines [
	"Write each element of lines in order.  Iterate LAZILY via the Python
	protocol (__iter__/__next__), NOT a Smalltalk #do:: a non-iterable
	argument (None/int) then raises a catchable TypeError instead of a #do:
	MessageNotUnderstood, and a dict yields its KEYS -- matching CPython
	(test_iter test_writelines).  Every file open() answers inherits this."

	| it |
	self _checkWritable.
	it := lines __iter__.
	[true] @env0:whileTrue: [ | line |
		line := [it __next__] @env0:on: StopIteration do: [:ex | ^ None].
		self write: line]

]

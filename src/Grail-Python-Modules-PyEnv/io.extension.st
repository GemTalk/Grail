Extension { #name : 'io' }

{ #category : 'Grail-Pure-Python Layer' }
io >> ___pyioClass___: aName [
	"The class io answers for aName, out of _pyio.

	For the six that CPython's io takes from _io -- the Buffered* classes,
	IncrementalNewlineDecoder and TextIOWrapper -- that is NOT the class
	_pyio's name holds.  _pyio defines each one under _io's name and rebinds
	its own name to a subclass carrying ``_pyio'', so that io's instances
	print ``<_io.BufferedReader>'' and _pyio's ``<_pyio.BufferedReader>''
	as in CPython (#3247; the GRAIL ADAPTATION at the end of _pyio.py).
	io's are kept in _pyio's _GRAIL_IO_CLASSES.  The other names, the ABCs
	IOBase and the rest, are still one class in both modules here.

	NOT cached into this module's dict.  The dict is PERSISTENT and the
	classes _pyio defines are rebuilt whenever the canonical generation
	moves (every install.sh), so a stored reference would go stale while
	still answering reads.  sys.modules already caches the module itself
	per session, which is where the cost actually is."

	^ self ___pyioClass___: aName in: self ___pyioModule___

]

{ #category : 'Grail-Pure-Python Layer' }
io >> ___pyioClass___: aName in: aPyioModule [
	"The class io answers for aName, out of aPyioModule: see
	___pyioClass___:.  Takes the module so ___registerGrailStreams___: can
	ask while ___pyioModule___ is still loading it.

	_pyio's own body reads io.IOBase while it runs, before the table at its
	end exists, and until then each of its names is still io's class: so no
	table answers the name _pyio holds."

	| table own |
	table := aPyioModule ___globalAt___: #'_GRAIL_IO_CLASSES' otherwise: [nil].
	table == nil ifFalse: [
		own := table @env1:get: aName @env0:asString _: None.
		own == None ifFalse: [^ own]].
	^ aPyioModule @env1:___pyAttrLoad___: aName

]

{ #category : 'Grail-Pure-Python Layer' }
io >> ___pyioModule___ [
	"The vendored CPython ``_pyio'', imported on demand.

	ON FIRST LOAD, Grail's own in-memory streams are REGISTERED into _pyio's
	ABC hierarchy -- see ___registerGrailStreams___: for why that is not
	cosmetic."

	| m path |
	m := importlib @env1:lookupModule: '_pyio'.
	m == nil ifTrue: [
		path := importlib @env1:___moduleNameToPath___: '_pyio'.
		path == nil ifTrue: [
			ImportError @env1:___signal___:
				'no _pyio module on the Grail search path'].
		m := importlib @env0:loadModuleFromPath: path name: '_pyio'.
		self ___registerGrailStreams___: m].
	^ m

]

{ #category : 'Grail-Pure-Python Layer' }
io >> ___registerGrailStreams___: aPyioModule [
	"Tell _pyio's ABCs that Grail's StringIO, BytesIO and file classes belong
	to them.

	CPython's StringIO IS a TextIOBase and its BytesIO IS a BufferedIOBase --
	``io.StringIO.__mro__'' is (StringIO, _TextIOBase, _IOBase, object).
	Grail's are Smalltalk classes written from scratch, outside that
	hierarchy, so ``isinstance(StringIO(), io.TextIOBase)'' answered False.
	Correctly, on the letter of it -- and WRONG for every caller that BRANCHES
	on the answer.

	xml.sax.saxutils'' _gettextwriter is the case that found this.  Its first
	branch is ``if isinstance(out, io.TextIOBase): return out'', which is the
	path CPython takes for a StringIO.  Falling past it instead landed in the
	branch for objects that merely have a write method, which builds an
	io.BufferedIOBase() by hand and wraps it in a TextIOWrapper -- so
	XMLGenerator(StringIO()) died inside machinery it should never have
	reached, reporting ``write to closed file'' about a stream that was open.
	An isinstance that is false for the wrong reason does not fail where it is
	wrong; it fails somewhere else entirely.

	abc.ABCMeta''s register is the mechanism CPython itself documents for
	exactly this -- a class that implements a protocol without inheriting it --
	and Grail honours it.  Done HERE, at the one point per session where the
	ABCs are built, because _pyio is rebuilt whenever the canonical generation
	moves and a registration against a stale class would be silently lost.

	The FILES open() answers are Grail's too, and outside the hierarchy in
	the same way: none of them was even an io.IOBase.  http.client sends a
	text-file body encoded only ``if isinstance(f, io.TextIOBase)'', so a
	text file's str went out unencoded (test_httplib test_text_file_body).
	So every class of file is registered as what CPython's is, through the
	bases they share as CPython's do: TextIOWrapper's as a TextIOBase,
	FileIO's as a RawIOBase, the buffered classes' as a BufferedIOBase, and
	theirs as an IOBase -- and each buffered class as io's class of the
	same name, the one _pyio defines for io (___pyioClass___:in:), not
	the subclass _pyio's name holds.  The buffered
	classes stood in for by FileIO until open() answered them (#2782), and
	FileIO could not be registered as buffered: TextIOWrapper was its
	subclass, so every text file would have claimed to be binary as well.

	The console's buffers -- sys.stdout.buffer and the rest -- are registered
	as what CPython's are, a BufferedWriter and a BufferedReader (#2764).

	Guarded: a _pyio that is missing any of the names must not stop io from
	loading, since nothing else here needs the registration to have happened."

	[ | tb bb ib |
	  tb := aPyioModule @env1:___pyAttrLoad___: #'TextIOBase'.
	  tb @env1:register: StringIO.
	  tb @env1:register: GrailTextIOBase.
	  bb := aPyioModule @env1:___pyAttrLoad___: #'BufferedIOBase'.
	  bb @env1:register: BytesIO.
	  bb @env1:register: GrailBufferedIOBase.
	  #(#BufferedReader #BufferedWriter #BufferedRandom) @env0:do: [:name |
		(self ___pyioClass___: name in: aPyioModule)
			@env1:register: (Python @env0:at: name)].
	  bb @env1:register: PyConsoleBuffer.
	  (self ___pyioClass___: #'BufferedReader' in: aPyioModule)
		@env1:register: PyConsoleBufferedReader.
	  (self ___pyioClass___: #'BufferedWriter' in: aPyioModule)
		@env1:register: PyConsoleBufferedWriter.
	  (aPyioModule @env1:___pyAttrLoad___: #'RawIOBase') @env1:register: GrailRawIOBase.
	  ib := aPyioModule @env1:___pyAttrLoad___: #'IOBase'.
	  ib @env1:register: GrailIOBase ]
		@env0:on: AbstractException
		do: [:ex | ex @env0:return: nil]

]

{ #category : 'Grail-Opening' }
io >> _gzip_open: path _: mode [
	"Private hook for the pure-Python gzip module: a file object over
	a gzip-compressed GsFile."

	^ FileIO ___openCompressedPath___: path mode: mode

]

{ #category : 'Grail-Opening' }
io >> _open: positional kw: kwargs [
	"Varargs/kwargs form - delegate to the builtins implementation so
	the argument parsing lives in exactly one place."

	^ (builtins instance) _open: positional kw: kwargs

]

{ #category : 'Grail-Opening' }
io >> _text_encoding: positional kw: kwargs [
	"``io.text_encoding(encoding, stacklevel=2)'' -- CPython's helper for a
	library that takes an ``encoding=None'' and must turn it into a real
	codec name.

	CPython answers the string ``'locale''', a sentinel its TextIOWrapper
	resolves against the process locale at open time.  Grail answers
	``'utf-8''' outright: there is no per-process text locale here, every
	Grail codec path already defaults to UTF-8, and 'locale' would only send
	_pyio off to locale.getpreferredencoding() to be told the same thing.

	Defined ONLY in the varargs form, on purpose.  A module's varargs
	selector is probed ahead of its unary one, so this makes the bare read
	``io.text_encoding'' answer a BoundMethod -- which is what a FUNCTION
	should be, and what makes hasattr(io, 'text_encoding') true.  (The
	classes above want the opposite and so have no varargs twin; see the
	comment over IOBase.)"

	| n enc |
	n := positional == nil ifTrue: [0] ifFalse: [positional @env0:size].
	n @env0:> 2 ifTrue: [
		TypeError ___signal___: 'text_encoding() takes at most 2 arguments'].
	enc := n @env0:>= 1 ifTrue: [positional @env0:at: 1] ifFalse: [
		(kwargs == nil @env0:or: [kwargs == None])
			ifTrue: [nil]
			ifFalse: [kwargs @env0:at: 'encoding' ifAbsent: [nil]]].
	(enc == nil @env0:or: [enc == None]) ifTrue: [^ 'utf-8'].
	enc @env0:= 'locale' ifTrue: [^ 'utf-8'].
	^ enc

]

{ #category : 'Grail-Type Accessors' }
io >> BufferedIOBase [
	^ self ___assignedGlobalAt___: #'BufferedIOBase'
		otherwise: [self ___pyioClass___: #'BufferedIOBase']

]

{ #category : 'Grail-Type Accessors' }
io >> BufferedRandom [
	^ self ___assignedGlobalAt___: #'BufferedRandom'
		otherwise: [self ___pyioClass___: #'BufferedRandom']

]

{ #category : 'Grail-Type Accessors' }
io >> BufferedReader [
	^ self ___assignedGlobalAt___: #'BufferedReader'
		otherwise: [self ___pyioClass___: #'BufferedReader']

]

{ #category : 'Grail-Type Accessors' }
io >> BufferedRWPair [
	^ self ___assignedGlobalAt___: #'BufferedRWPair'
		otherwise: [self ___pyioClass___: #'BufferedRWPair']

]

{ #category : 'Grail-Type Accessors' }
io >> BufferedWriter [
	^ self ___assignedGlobalAt___: #'BufferedWriter'
		otherwise: [self ___pyioClass___: #'BufferedWriter']

]

{ #category : 'Grail-Type Accessors' }
io >> IncrementalNewlineDecoder [
	"The universal-newlines decoder TextIOWrapper reads through, public in
	CPython's io and imported from there by doctest."

	^ self ___assignedGlobalAt___: #'IncrementalNewlineDecoder'
		otherwise: [self ___pyioClass___: #'IncrementalNewlineDecoder']

]

{ #category : 'Grail-Initialization' }
io >> initialize [
	"Store class references as plain module attributes (not unary
	method accessors) so the CallAst attribute-call fast path doesn't
	collapse ``io.StringIO()`` to a unary read.  Reads fall through
	the module ``___pyAttrLoad___`` chain to ``self at:``, returning
	the class; the call site then invokes value:value: on it.

	Seek whence constants mirror CPython: SEEK_SET=0 (from start),
	SEEK_CUR=1 (from current), SEEK_END=2 (from end).  Used by
	Werkzeug for file-upload streaming and request.stream.seek."

	self @env0:at: #StringIO put: StringIO.
	self @env0:at: #BytesIO put: BytesIO.
	self @env0:at: #FileIO put: FileIO.
	self @env0:at: #TextIOWrapper put: TextIOWrapper.
	self @env0:at: #UnsupportedOperation put: UnsupportedOperation.
	"io.BlockingIOError is the builtin, as in CPython's io (test_io imports it)."
	self @env0:at: #BlockingIOError put: BlockingIOError.
	"128 KiB since CPython 3.14 (Modules/_io/_iomodule.h:81), as _pyio's own is."
	self @env0:at: #DEFAULT_BUFFER_SIZE put: 128 @env0:* 1024.
	self @env0:at: #SEEK_SET put: 0.
	self @env0:at: #SEEK_CUR put: 1.
	self @env0:at: #SEEK_END put: 2.
	"CPython 3.14.8's io.__all__, in its order.  test_io's load_tests builds its
	C and Python namespaces from it."
	self @env0:at: #'__all__' put: (list @env0:withAll: #(
		'BlockingIOError' 'open' 'open_code' 'IOBase' 'RawIOBase' 'FileIO'
		'BytesIO' 'StringIO' 'BufferedIOBase' 'BufferedReader' 'BufferedWriter'
		'BufferedRWPair' 'BufferedRandom' 'TextIOBase' 'TextIOWrapper'
		'UnsupportedOperation' 'SEEK_SET' 'SEEK_CUR' 'SEEK_END'
		'DEFAULT_BUFFER_SIZE' 'text_encoding' 'IncrementalNewlineDecoder'
		'Reader' 'Writer'))

]

{ #category : 'Grail-Type Accessors' }
io >> IOBase [
	^ self ___assignedGlobalAt___: #'IOBase'
		otherwise: [self ___pyioClass___: #'IOBase']

]

{ #category : 'Grail-Opening' }
io >> open_code: path [
	"io.open_code(path) -- open a file of CODE for reading, as bytes.  CPython's
	is open(path, 'rb') behind an audit hook that lets an embedder vet what is
	about to run; Grail has no such hook, so it is the open.  runpy.run_path
	reads a script through it, and failed on its absence."

	^ FileIO ___open___: path mode: 'rb' encoding: nil

]

{ #category : 'Grail-Opening' }
io >> open: file [
	"io.open(file) - alias for the open() builtin."

	^ FileIO ___open___: file mode: nil encoding: nil

]

{ #category : 'Grail-Opening' }
io >> open: file _: mode [
	^ FileIO ___open___: file mode: mode encoding: nil

]

{ #category : 'Grail-Type Accessors' }
io >> RawIOBase [
	^ self ___assignedGlobalAt___: #'RawIOBase'
		otherwise: [self ___pyioClass___: #'RawIOBase']

]

{ #category : 'Grail-Type Accessors' }
io >> Reader [
	"CPython 3.14's io.Reader, defined in Lib/io.py and so in neither _io nor
	_pyio: src/python/stdlib/_grail_io.py holds it."

	^ self ___assignedGlobalAt___: #'Reader' otherwise: [
		((importlib @env0:___instance___) @env1:import_module: '_grail_io')
			@env1:___pyAttrLoad___: #'Reader']

]

{ #category : 'Grail-Type Accessors' }
io >> TextIOBase [
	^ self ___assignedGlobalAt___: #'TextIOBase'
		otherwise: [self ___pyioClass___: #'TextIOBase']

]

{ #category : 'Grail-Type Accessors' }
io >> Writer [
	"io.Writer; see io >> Reader."

	^ self ___assignedGlobalAt___: #'Writer' otherwise: [
		((importlib @env0:___instance___) @env1:import_module: '_grail_io')
			@env1:___pyAttrLoad___: #'Writer']

]

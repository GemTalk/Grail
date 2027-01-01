Extension { #name : 'TextIOWrapper' }

{ #category : 'Grail-Reading' }
TextIOWrapper class >> ___closedFileMessage [
	"CPython's text file says it with a full stop (Modules/_io/textio.c:1527)."

	^ 'I/O operation on closed file.'

]

{ #category : 'Grail-Instance Creation' }
TextIOWrapper class >> ___clsFirstTypeFor___: cls [
	"See Object class >> ___clsFirstTypeFor___:."

	^ TextIOWrapper

]

{ #category : 'Grail-Opening' }
TextIOWrapper class >> ___constructText___: posArgs kw: kwArgs [
	"``io.TextIOWrapper(buffer, encoding, errors, newline, ...)'' -- and this
	is the one place where Grail's TextIOWrapper and CPython's are two
	different objects wearing one name.

	Grail's own is a file over a GsFile: open() OPENS one and it decodes
	what it reads.  That is what open() answers in text mode, and what
	io.TextIOWrapper has always been here.  CPython's wraps an existing
	BUFFER -- a BufferedReader, a BytesIO -- and owns no file at all.  Text
	mode over a buffer is the second one, and socket.makefile('r') is exactly
	that call: ``io.TextIOWrapper(io.BufferedReader(SocketIO(...)), enc)''.
	Inherited unchanged, FileIO's constructors took the BUFFER for a FILE
	NAME and tried to open it.

	So every call is handed to _pyio's TextIOWrapper, CPython's own
	pure-Python implementation, already vendored here for the buffered layer.
	That one has been unusable until now for a reason that had nothing to do
	with io: its constructor asks ``codecs.lookup(encoding).incrementaldecoder'',
	and Grail's codecs was a stub whose lookup raised LookupError for every
	name.  With a real registry behind it, it works.

	A str used to open the file it named, through a FileIO constructor
	TextIOWrapper inherited while it was FileIO's subclass.  CPython's takes
	the str for a buffer and fails, and now so does Grail's (#2782).

	A Python ``class C(io.TextIOWrapper)'' is rooted at _pyio's TextIOWrapper
	(Class >> ___subclass___:instVarNames:classInstVarNames:, #1459), so it
	wraps a buffer as CPython's does and never arrives here."

	posArgs @env0:size @env0:< 1 ifTrue: [
		TypeError ___signal___:
			'TextIOWrapper() missing required argument ''buffer'' (pos 1)'].
	^ ((io instance) ___pyioClass___: #'TextIOWrapper')
		@env1:value: posArgs value: kwArgs

]

{ #category : 'Grail-Reading' }
TextIOWrapper class >> ___detachedMessage [
	"CPython's text file's words once detach() has handed its buffer on."

	^ 'underlying buffer has been detached'

]

{ #category : 'Grail-Opening' }
TextIOWrapper class >> ___isPathLikeArgument___: anObject [
	"True when the first constructor argument names a FILE rather than being
	a buffer.  A CharacterCollection is the common case; ``__fspath__'' is
	PEP 519's, so pathlib.Path lands here too.  Everything else -- anything
	with a read/readable -- is a buffer.

	Deliberately a positive test for path-ness rather than a negative test
	for buffer-ness: a buffer object is free to define almost anything, but
	the two spellings that mean ``open this'' are closed.  The class chain is
	probed rather than the own method dict, so a Path SUBCLASS counts."

	(anObject isKindOf: CharacterCollection) ifTrue: [^ true].
	^ (anObject @env0:class @env0:whichClassIncludesSelector: #'__fspath__'
		environmentId: 1) @env0:notNil

]

{ #category : 'Grail-Opening' }
TextIOWrapper class >> ___newWithClsFirst___: positional kw: kwargs [
	"object.__new__, which refuses arguments after cls when the class overrides
	__new__ (object_new, Objects/typeobject.c)."

	| cls |
	((positional @env0:size @env0:> 1 or: [kwargs @env0:notNil and: [kwargs @env0:notEmpty]])
		and: [cls := positional @env0:at: 1.
			(cls @env0:isKindOf: Behavior) and: [cls ___grailInheritsPythonNew___]]) ifTrue: [
				^ TypeError ___signal___:
					'object.__new__() takes exactly one argument (the type to instantiate)'].
	^ self ___textStaticNew: positional kw: kwargs

]

{ #category : 'Grail-Private' }
TextIOWrapper class >> ___notOpenForReadingMessage [
	"CPython's text layer says it in its own words."

	^ 'not readable'

]

{ #category : 'Grail-Private' }
TextIOWrapper class >> ___notOpenForWritingMessage [

	^ 'not writable'

]

{ #category : 'Grail-Opening' }
TextIOWrapper class >> ___textStaticNew: positional kw: kwargs [
	"CPython's ``TextIOWrapper.__new__(cls, *args, **kwargs)'', called
	EXPLICITLY with the class to build first.  It only allocates: the wrapper
	it answers is uninitialized until __init__ gives it a buffer, and every
	argument after cls is ignored.  CPython's TextIOWrapper defines no
	__new__ of its own, so this is object.__new__, with its messages.

	The class-side ``__new__:'' family above cannot serve that call: it is the
	class-call CONSTRUCTOR, whose first argument is the BUFFER, so
	``io.TextIOWrapper.__new__(io.TextIOWrapper)'' wrapped the class itself
	and failed inside __init__ (test_io CTextIOWrapperTest test_uninitialized
	and test_initialization).  The wrapper allocated is _pyio's TextIOWrapper,
	the class ``io.TextIOWrapper(buffer)'' builds (___constructText___:kw:).

	Reached through the __new__ that reading it from io.TextIOWrapper answers
	(BoundMethod class >> ___forAttrRead___:selector:), as module class >>
	___moduleStaticNew:kw: is for modules."

	| cls |
	(positional @env0:isNil or: [positional @env0:isEmpty]) ifTrue: [
		^ TypeError ___signal___: 'object.__new__(): not enough arguments'].
	cls := positional @env0:at: 1.
	cls == TextIOWrapper ifTrue: [
		cls := (io instance) ___pyioClass___: #'TextIOWrapper'].
	^ object @env1:__new__: cls

]

{ #category : 'Grail-Class Methods' }
TextIOWrapper class >> __instancecheck__: anObject [
	"isinstance(x, io.TextIOWrapper) for a TextIOWrapper over a BUFFER.

	Those are _pyio's class, not this one: a plain ``io.TextIOWrapper(buffer)''
	answers _pyio's (___constructText___:kw:), and a Python ``class
	C(io.TextIOWrapper)'' is rooted there (Class >> ___subclass___:...), so
	isKindOf: says no where CPython says yes -- for pytest's CaptureIO among
	others (#1459).  Consulted only after isKindOf: has failed, and only for
	TextIOWrapper itself, not for Grail's Smalltalk subclasses of it."

	| pyio |
	self == TextIOWrapper ifFalse: [^ false].
	pyio := [(io instance) ___pyioClass___: #'TextIOWrapper']
		@env0:on: Error do: [:ex | ex @env0:return: nil].
	^ (pyio @env0:isKindOf: Behavior) and: [anObject @env0:isKindOf: pyio]

]

{ #category : 'Grail-Introspection' }
TextIOWrapper class >> __module__ [

	"CPython's io classes come from the C accelerator, _io.  Grail's had no
	__module__ at all, so test.support.check__all__ -- which asks it of every
	name a module holds -- counted plistlib's imported BytesIO as plistlib's
	own public API (test_plistlib test__all__)."

	^ '_io'

]

{ #category : 'Grail-Opening' }
TextIOWrapper class >> __new__ [
	^ TypeError ___signal___:
		'TextIOWrapper() missing required argument ''buffer'' (pos 1)'

]

{ #category : 'Grail-Opening' }
TextIOWrapper class >> __new__: bufferArg [
	^ self ___constructText___: { bufferArg } kw: nil

]

{ #category : 'Grail-Opening' }
TextIOWrapper class >> __new__: bufferArg _: encodingArg [
	^ self ___constructText___: { bufferArg. encodingArg } kw: nil

]

{ #category : 'Grail-Opening' }
TextIOWrapper class >> __new__: bufferArg _: encodingArg _: errorsArg [
	^ self ___constructText___: { bufferArg. encodingArg. errorsArg } kw: nil

]

{ #category : 'Grail-Opening' }
TextIOWrapper class >> __new__: bufferArg _: encodingArg _: errorsArg _: newlineArg [
	^ self ___constructText___:
		{ bufferArg. encodingArg. errorsArg. newlineArg } kw: nil

]

{ #category : 'Grail-Opening' }
TextIOWrapper class >> __new__: bufferArg _: encodingArg _: errorsArg _: newlineArg _: lineBufferingArg [
	^ self ___constructText___:
		{ bufferArg. encodingArg. errorsArg. newlineArg. lineBufferingArg }
		kw: nil

]

{ #category : 'Grail-Opening' }
TextIOWrapper class >> __new__: bufferArg _: encodingArg _: errorsArg _: newlineArg _: lineBufferingArg _: writeThroughArg [
	^ self ___constructText___:
		{ bufferArg. encodingArg. errorsArg. newlineArg. lineBufferingArg.
		  writeThroughArg }
		kw: nil

]

{ #category : 'Grail-Class Methods' }
TextIOWrapper class >> __subclasscheck__: aClass [
	"issubclass(C, io.TextIOWrapper), the class-level twin of
	__instancecheck__: above."

	| pyio |
	self == TextIOWrapper ifFalse: [^ false].
	(aClass @env0:isKindOf: Behavior) ifFalse: [^ false].
	pyio := [(io instance) ___pyioClass___: #'TextIOWrapper']
		@env0:on: Error do: [:ex | ex @env0:return: nil].
	^ (pyio @env0:isKindOf: Behavior)
		and: [aClass == pyio or: [aClass @env0:inheritsFrom: pyio]]

]

{ #category : 'Grail-Opening' }
TextIOWrapper class >> _new: posArgs kw: kwArgs [
	"The keyword form -- ``io.TextIOWrapper(buf, encoding='utf-8')'', which
	is how _pyio.open and most callers spell it."

	^ self ___constructText___: posArgs kw: kwArgs

]

{ #category : 'Grail-State' }
TextIOWrapper >> ___chunkSize___: aValue [
	"Store aValue as _CHUNK_SIZE, converted and refused as CPython's setter
	converts and refuses it (PyNumber_AsSsize_t, then a positive test): an
	object with no __index__ is TypeError, one past ssize_t ValueError, and
	zero or less ValueError.  A detached file refuses first."

	| size |
	self ___refuseIfDetached___.
	size := aValue ___asIndex___.
	((size @env0:> 9223372036854775807) or: [size @env0:< -9223372036854775808]) ifTrue: [
		^ ValueError ___signal___: 'cannot fit ''int'' into an index-sized integer'].
	size @env0:<= 0 ifTrue: [
		^ ValueError ___signal___: 'a strictly positive integer is required'].
	self @env0:dynamicInstVarAt: #_chunkSize put: size.
	^ None

]

{ #category : 'Grail-Reading' }
TextIOWrapper >> ___ioRead___: n [
	"read(size=-1) -- size characters, fewer only at the end of the file;
	-1 or None reads to the end.  A character can be several bytes, and
	under universal newlines \r\n reads as one, so the bytes are read a
	chunk at a time (___readChunk___:) until that many characters have
	been decoded.  This read n BYTES once, so read(n) of non-ASCII text, or
	of text with \r\n endings, answered fewer than n characters."

	| text chunk |
	self _checkReadable.
	(n == nil @env0:or: [n == None @env0:or: [n @env0:< 0]]) ifTrue: [
		^ self _decode: (self ___newlinesIn___: self _readToEnd atEnd: true)].
	text := ''.
	[(text @env0:size @env0:< n) @env0:and: [
		chunk := self ___readChunk___: n @env0:- text @env0:size.
		chunk @env0:isEmpty @env0:not]]
			@env0:whileTrue: [text := text @env0:, chunk].
	^ text

]

{ #category : 'Grail-Reading' }
TextIOWrapper >> ___ioReadline___: limit [
	"readline(size=-1): one line with its ending.  Under newline=None or ''
	(universal newlines) a line ends at \n, \r\n or a \r on its own, and
	under None that ending reads as \n; under '\n' it ends only at \n.
	GsFile's nextLine stops at \n, so a lone \r earlier in what it read ends
	the line there, and the file is put back just after it."

	| nl f start line i |
	self _checkReadable.
	nl := self @env0:dynamicInstVarAt: #_newline.
	(nl ~~ nil @env0:and: [nl @env0:size @env0:> 0]) ifTrue: [
		^ self _decode: (self _rawReadline: limit)].
	f := self @env0:dynamicInstVarAt: #_gsfile.
	start := f @env0:position.
	line := self _rawReadline: limit.
	i := line @env0:indexOf: Character @env0:cr.
	((i @env0:> 0) @env0:and: [(i @env0:< line @env0:size)
		@env0:and: [(line @env0:at: i @env0:+ 1) ~~ Character @env0:lf]]) ifTrue: [
			line := line @env0:copyFrom: 1 to: i.
			f @env0:position: start @env0:+ i].
	^ self _decode: (self ___newlinesIn___: line atEnd: false)

]

{ #category : 'Grail-Position' }
TextIOWrapper >> ___ioSeek___: pos whence: whence [
	"seek(cookie, whence=0) as _io_TextIOWrapper_seek_impl takes it.  whence
	is an index.  A text file's position is an opaque cookie, so it moves
	relative to the current position or the end only by 0 -- anything else is
	UnsupportedOperation -- and whence is a ValueError unless 0, 1 or 2.  An
	absolute cookie is compared with 0 by Python's < (a str or an object with
	only __index__ is the TypeError that comparison raises), taken through
	int() -- seek(1.5) goes to 1 -- and answered as given.

	The byte seek under it took every argument as it came, so seek(0.0) ended
	the program with an OutOfRange no except can catch, and seek(1, 1) moved
	(#3245)."

	| where cookie |
	where := whence ___asIndex___.
	self _checkOpen.
	where @env0:= 1 ifTrue: [
		(pos __eq__: 0) ___isTruthy___ ifFalse: [
			^ UnsupportedOperation ___signal___: 'can''t do nonzero cur-relative seeks'].
		"C's asks tell() for the position, which refuses while iteration has
		telling turned off (__next__)."
		(self @env0:dynamicInstVarAt: #_telling) == false ifTrue: [
			^ OSError ___signal___: 'telling position disabled by next() call'].
		^ super ___ioSeek___: 0 whence: 1].
	where @env0:= 2 ifTrue: [
		(pos __eq__: 0) ___isTruthy___ ifFalse: [
			^ UnsupportedOperation ___signal___: 'can''t do nonzero end-relative seeks'].
		self @env0:dynamicInstVarAt: #_telling put: true.
		^ super ___ioSeek___: 0 whence: 2].
	where @env0:= 0 ifFalse: [
		^ ValueError ___signal___: 'invalid whence (' @env0:, where @env0:printString
			@env0:, ', should be 0, 1 or 2)'].
	(pos __lt__: 0) ___isTruthy___ ifTrue: [
		^ ValueError ___signal___: 'negative seek position ' @env0:, pos __repr__ @env0:asString].
	cookie := (pos isKindOf: Integer)
		ifTrue: [pos]
		ifFalse: [(pos @env0:class @env0:whichClassIncludesSelector: #__int__ environmentId: 1) == nil
			ifTrue: [pos ___asIndex___]
			ifFalse: [pos __int__]].
	"C's flushes first, which turns telling back on (flush)."
	self @env0:dynamicInstVarAt: #_telling put: true.
	super ___ioSeek___: cookie whence: 0.
	^ pos

]

{ #category : 'Grail-Reading' }
TextIOWrapper >> ___newlinesIn___: raw atEnd: atEnd [
	"raw, bytes just read from the file, with this file's newline argument
	applied as CPython's incremental newline decoder applies it: under
	newline=None each \r\n and each lone \r reads as \n; under '' nothing
	changes; under both, the kinds of ending seen are recorded for
	``newlines''.  Under '\n' the bytes are answered as they are.  \r and \n
	are one byte in each encoding this class decodes and never part of a
	UTF-8 sequence, so this can work on the bytes.

	A chunk that ends in \r may be the first half of a \r\n.  Unless atEnd
	says nothing follows, the next byte is looked at: under None a \n there
	is read now, so the pair becomes one \n; under '' it is left, and only
	counted as part of the pair."

	| nl translate cr lf seen out size i c |
	nl := self @env0:dynamicInstVarAt: #_newline.
	(nl ~~ nil @env0:and: [nl @env0:size @env0:> 0]) ifTrue: [^ raw].
	translate := nl == nil.
	cr := Character @env0:cr.
	lf := Character @env0:lf.
	seen := self @env0:dynamicInstVarAt: #_seennl.
	seen == nil ifTrue: [seen := 0].
	size := raw @env0:size.
	i := 1.
	((self @env0:dynamicInstVarAt: #_skipLf) == true) ifTrue: [
		self @env0:dynamicInstVarAt: #_skipLf put: false.
		(size @env0:> 0 @env0:and: [(raw @env0:at: 1) == lf]) ifTrue: [i := 2]].
	(raw @env0:includes: cr) ifFalse: [
		((seen @env0:bitAnd: 1) @env0:= 0 @env0:and: [
			(raw @env0:indexOf: lf startingAt: i) @env0:> 0]) ifTrue: [
				self @env0:dynamicInstVarAt: #_seennl put: (seen @env0:bitOr: 1)].
		^ raw].
	out := WriteStream @env0:on: (String @env0:new: size).
	i @env0:= 2 ifTrue: [out @env0:nextPut: lf].
	[i @env0:<= size] @env0:whileTrue: [
		c := raw @env0:at: i.
		c == cr
			ifTrue: [ | pair |
				i @env0:< size
					ifTrue: [pair := (raw @env0:at: i @env0:+ 1) == lf]
					ifFalse: [
						pair := atEnd @env0:not
							@env0:and: [((self @env0:dynamicInstVarAt: #_gsfile) @env0:peek) == lf].
						(pair @env0:and: [translate]) ifTrue: [
							(self @env0:dynamicInstVarAt: #_gsfile) @env0:next].
						(pair @env0:and: [translate @env0:not]) ifTrue: [
							self @env0:dynamicInstVarAt: #_skipLf put: true]].
				pair
					ifTrue: [
						seen := seen @env0:bitOr: 4.
						translate
							ifTrue: [out @env0:nextPut: lf]
							ifFalse: [
								out @env0:nextPut: cr.
								i @env0:< size ifTrue: [out @env0:nextPut: lf]].
						i := i @env0:+ 2]
					ifFalse: [
						seen := seen @env0:bitOr: 2.
						out @env0:nextPut: (translate ifTrue: [lf] ifFalse: [cr]).
						i := i @env0:+ 1]]
			ifFalse: [
				c == lf ifTrue: [seen := seen @env0:bitOr: 1].
				out @env0:nextPut: c.
				i := i @env0:+ 1]].
	self @env0:dynamicInstVarAt: #_seennl put: seen.
	^ out @env0:contents

]

{ #category : 'Grail-Reflection' }
TextIOWrapper >> ___pyHiddenStateNames___ [
	"GrailIOBase's, and ``name'': CPython's TextIOWrapper reads its name
	from the file under it and stores none, so its __dict__ never lists one
	(#3336).  Grail stores it on each layer (GrailIOBase >> ___layer___:)."

	^ super ___pyHiddenStateNames___ @env0:, #( #name )

]

{ #category : 'Grail-Reading' }
TextIOWrapper >> ___readChunk___: count [
	"At most count characters: count bytes, completed to a whole UTF-8
	sequence, with universal newlines applied (___newlinesIn___:atEnd:),
	decoded.  Empty only at the end of the file."

	| raw |
	raw := self _completeUtf8Tail: (self _rawRead: count).
	raw @env0:isEmpty ifTrue: [^ ''].
	^ self _decode: (self ___newlinesIn___: raw atEnd: false)

]

{ #category : 'Grail-Attribute Access' }
TextIOWrapper >> ___readOnlyAttributeNames___ [
	"CPython's text file's getsets with no setter and read-only members.  Its
	mode is an ordinary attribute, which open() sets, in CPython as here."

	^ #('buffer' 'closed' 'encoding' 'errors' 'line_buffering' 'name' 'newlines' 'write_through')

]

{ #category : 'Grail-Attribute Access' }
TextIOWrapper >> ___readOnlyMemberNames___ [

	^ #('encoding' 'line_buffering' 'write_through')

]

{ #category : 'Grail-State' }
TextIOWrapper >> ___refuseIfDetached___ [
	"CPython's CHECK_ATTACHED: a text file whose buffer detach() handed on
	refuses even the attributes a closed one still answers."

	(self @env0:dynamicInstVarAt: #_closed) == #detached ifTrue: [
		^ ValueError ___signal___: self @env0:class ___detachedMessage]

]

{ #category : 'Grail-Attribute Access' }
TextIOWrapper >> __delattr__: name [
	"_CHUNK_SIZE is a getset in CPython, which no deletion removes."

	(name @env0:asString @env0:= '_CHUNK_SIZE') ifTrue: [
		^ AttributeError ___signal___: 'attribute ''_CHUNK_SIZE'' of '''
			@env0:, self ___pyTypeNameForError___ @env0:asString @env0:, ''' objects cannot be deleted'].
	^ super __delattr__: name

]

{ #category : 'Grail-Iter protocol' }
TextIOWrapper >> __next__ [
	"textiowrapper_iternext (Modules/_io/textio.c): iterating turns tell()
	off, since a line read ahead leaves the file's position past it, and a
	line that comes back empty -- the end of the file -- turns it on again.
	CPython's tell() refuses meanwhile, and Grail's answered the position of
	the read-ahead (test_io test_telling)."

	| line |
	self @env0:dynamicInstVarAt: #_telling put: false.
	line := self readline.
	line @env0:isEmpty ifTrue: [
		self @env0:dynamicInstVarAt: #_telling put: true.
		^ StopIteration ___signal___: ''].
	^ line

]

{ #category : 'Grail-Printing' }
TextIOWrapper >> __repr__ [
	"textiowrapper_repr (Modules/_io/textio.c): the type, then the name and the
	mode when the file has them, then the encoding -- closed or not.  Re-entered
	through its own name, the RuntimeError FileIO's repr raises."

	^ self ___withReprGuard___: [ | name mode |
		"A detached file's name went with its buffer: CPython's repr ignores
		the ValueError reading it raises."
		name := (self @env0:dynamicInstVarAt: #_closed) == #detached
			ifTrue: [nil]
			ifFalse: [self ___optionalAttribute___: #name].
		mode := self ___optionalAttribute___: #mode.
		'<' @env0:, self ___pyTypeNameForError___ @env0:asString
			@env0:, (name == nil
				ifTrue: ['']
				ifFalse: [' name=' @env0:, ((builtins @env1:instance) @env1:repr: name)])
			@env0:, (mode == nil
				ifTrue: ['']
				ifFalse: [' mode=' @env0:, ((builtins @env1:instance) @env1:repr: mode)])
			@env0:, ' encoding=' @env0:, ((builtins @env1:instance) @env1:repr: self encoding)
			@env0:, '>']

]

{ #category : 'Grail-Attribute Access' }
TextIOWrapper >> __setattr__: name _: value [
	"_CHUNK_SIZE is a getset with a setter in CPython, which checks the value
	(___chunkSize___:)."

	(name @env0:asString @env0:= '_CHUNK_SIZE') ifTrue: [^ self ___chunkSize___: value].
	^ super __setattr__: name _: value

]

{ #category : 'Grail-State' }
TextIOWrapper >> _CHUNK_SIZE [
	"How many bytes CPython's TextIOWrapper reads from its buffer at a time:
	8192, unless a program set another (___chunkSize___:).  Grail's text file
	does not read in such chunks, so the size changes nothing here, but it is
	part of the type: CPython's test_io sizes its seeking tests by it and sets
	it, and every one of them stopped at AttributeError (#3247)."

	| size |
	self ___refuseIfDetached___.
	size := self @env0:dynamicInstVarAt: #_chunkSize.
	size == nil ifTrue: [^ 8192].
	^ size

]

{ #category : 'Grail-Private' }
TextIOWrapper >> _completeUtf8Tail: raw [
	"read(n) reads n BYTES, which can split a multi-byte UTF-8 sequence.
	If the tail is an incomplete sequence, read the missing continuation
	bytes so the decode below sees whole characters."

	| enc i have lead need extra |
	enc := self @env0:dynamicInstVarAt: #_encoding.
	enc @env0:= 'utf-8' ifFalse: [^ raw].
	raw @env0:isEmpty ifTrue: [^ raw].
	i := raw @env0:size.
	have := 0.
	[(i @env0:> 0) @env0:and: [(((raw @env0:at: i) @env0:codePoint) @env0:bitAnd: 16rC0) @env0:= 16r80]]
		@env0:whileTrue: [have := have @env0:+ 1. i := i @env0:- 1].
	i @env0:= 0 ifTrue: [^ raw].
	lead := (raw @env0:at: i) @env0:codePoint.
	lead @env0:< 16rC0 ifTrue: [^ raw].
	need := lead @env0:>= 16rF0 ifTrue: [3] ifFalse: [lead @env0:>= 16rE0 ifTrue: [2] ifFalse: [1]].
	have @env0:>= need ifTrue: [^ raw].
	extra := self _rawRead: (need @env0:- have).
	^ raw @env0:, extra

]

{ #category : 'Grail-Private' }
TextIOWrapper >> _decode: raw [
	"Decode a raw byte String per the stored encoding.  latin-1 is an
	identity map (single-byte String chars ARE latin-1 code points)."

	| enc |
	raw @env0:isEmpty ifTrue: [^ ''].
	enc := self @env0:dynamicInstVarAt: #_encoding.
	enc @env0:= 'latin-1' ifTrue: [^ raw].
	"latin-9 differs from latin-1 at 8 bytes, so it cannot be the identity map
	above; hand the bytes to the codec that already knows the table
	(bytes >> decode:_:) rather than repeating it here."
	enc @env0:= 'iso-8859-15' ifTrue: [ | ba |
		ba := bytes @env0:new: raw @env0:size.
		1 @env0:to: raw @env0:size do: [:i | ba @env0:at: i put: (raw @env0:at: i) @env0:codePoint].
		^ ba decode: 'iso-8859-15' _: 'strict'].
	^ [raw @env0:decodeFromUTF8] @env0:on: Error do: [:ex |
		UnicodeDecodeError ___signal___: ('''utf-8'' codec can''t decode bytes from file ' @env0:, (self @env0:dynamicInstVarAt: #_name))]

]

{ #category : 'Grail-State' }
TextIOWrapper >> buffer [
	"The buffered binary file under this text file, over the same GsFile: made
	on first use, and the same one after (___layer___:)."

	| buffer |
	(self @env0:dynamicInstVarAt: #_closed) == #detached ifTrue: [
		^ ValueError ___signal___: self @env0:class ___detachedMessage].
	buffer := self @env0:dynamicInstVarAt: #_buffer.
	buffer == nil ifTrue: [
		buffer := self ___layer___: (GrailIOBase
			___bufferedClassReadable: (self @env0:dynamicInstVarAt: #_readable) == true
			writable: (self @env0:dynamicInstVarAt: #_writable) == true).
		self @env0:dynamicInstVarAt: #_buffer put: buffer].
	^ buffer

]

{ #category : 'Grail-State' }
TextIOWrapper >> detach [
	"Flush, and hand the buffer on: this file then answers everything with
	ValueError, and the buffer carries on alone."

	| buffer |
	self flush.
	buffer := self buffer.
	self ___detach___.
	^ buffer

]

{ #category : 'Grail-State' }
TextIOWrapper >> encoding [
	^ (self @env0:dynamicInstVarAt: #_encoding)

]

{ #category : 'Grail-State' }
TextIOWrapper >> errors [
	"Grail's own text files decode strictly; any other handler is _pyio's
	TextIOWrapper (FileIO class >> ___nativeEncoding___:errors:)."

	^ 'strict'

]

{ #category : 'Grail-Writing' }
TextIOWrapper >> flush [
	"GrailIOBase's, and it turns telling back on, as CPython's flush() does
	(telling = seekable): iteration left early has no read-ahead once the
	file is flushed (__next__)."

	self @env0:dynamicInstVarAt: #_telling put: true.
	^ super flush

]

{ #category : 'Grail-State' }
TextIOWrapper >> line_buffering [

	^ (self @env0:dynamicInstVarAt: #_lineBuffering) == true

]

{ #category : 'Grail-State' }
TextIOWrapper >> newlines [
	"The kinds of line ending read so far, as CPython's newlines attribute
	reports them: None before any, the one kind, or a tuple of the kinds in
	the order \r, \n, \r\n.  Only universal newlines (newline=None or '')
	track them; under '\n' it is None."

	| nl seen kinds |
	nl := self @env0:dynamicInstVarAt: #_newline.
	(nl ~~ nil @env0:and: [nl @env0:size @env0:> 0]) ifTrue: [^ None].
	seen := self @env0:dynamicInstVarAt: #_seennl.
	seen == nil ifTrue: [seen := 0].
	seen @env0:= 0 ifTrue: [^ None].
	kinds := OrderedCollection @env0:new.
	(seen @env0:bitAnd: 2) @env0:= 0 ifFalse: [
		kinds @env0:add: (String @env0:with: Character @env0:cr)].
	(seen @env0:bitAnd: 1) @env0:= 0 ifFalse: [
		kinds @env0:add: (String @env0:with: Character @env0:lf)].
	(seen @env0:bitAnd: 4) @env0:= 0 ifFalse: [
		kinds @env0:add: (String @env0:with: Character @env0:cr with: Character @env0:lf)].
	kinds @env0:size @env0:= 1 ifTrue: [^ kinds @env0:first].
	^ tuple @env0:withAll: kinds @env0:asArray

]

{ #category : 'Grail-Position' }
TextIOWrapper >> tell [
	"GrailIOBase's, except while iteration has turned telling off
	(__next__): OSError, as CPython's, after the closed check that comes
	first in textio.c."

	self _checkOpen.
	(self @env0:dynamicInstVarAt: #_telling) == false ifTrue: [
		^ OSError ___signal___: 'telling position disabled by next() call'].
	^ super tell

]

{ #category : 'Grail-State' }
TextIOWrapper >> write_through [
	"Every write reaches the GsFile at once: there is no buffer of Grail's
	own to write through."

	^ false

]

{ #category : 'Grail-Writing' }
TextIOWrapper >> write: data [
	"Write a str; answer the character count (CPython contract)."

	| f enc out cp |
	self _checkWritable.
	(data isKindOf: CharacterCollection) ifFalse: [
		TypeError ___signal___: 'write() argument must be str'].
	data @env0:isEmpty ifTrue: [^ 0].
	f := self @env0:dynamicInstVarAt: #_gsfile.
	enc := self @env0:dynamicInstVarAt: #_encoding.
	enc @env0:= 'latin-1' ifTrue: [
		out := String @env0:new: data @env0:size.
		1 @env0:to: data @env0:size do: [:i |
			cp := (data @env0:at: i) @env0:codePoint.
			cp @env0:> 255 ifTrue: [
				UnicodeEncodeError ___signal___: '''latin-1'' codec can''t encode character'].
			out @env0:at: i put: (Character @env0:codePoint: cp)].
		f @env0:nextPutAll: out
	] ifFalse: [
		enc @env0:= 'iso-8859-15' ifTrue: [ | encoded |
			"The str codec owns the latin-9 table, including the UnicodeEncodeError
			for a character latin-9 cannot represent."
			encoded := data encode: 'iso-8859-15' _: 'strict'.
			out := String @env0:new: encoded @env0:size.
			1 @env0:to: encoded @env0:size do: [:i |
				out @env0:at: i put: (Character @env0:codePoint: (encoded @env0:at: i))].
			f @env0:nextPutAll: out
		] ifFalse: [
			f @env0:nextPutAllUtf8: data]].
	"Line buffering flushes a write that ends a line, as CPython's does."
	((self @env0:dynamicInstVarAt: #_lineBuffering) == true
		@env0:and: [(data @env0:includes: Character @env0:lf)
			@env0:or: [data @env0:includes: Character @env0:cr]])
				ifTrue: [f @env0:flush].
	^ data @env0:size

]

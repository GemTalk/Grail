Extension { #name : 'GrailBufferedIOBase' }

{ #category : 'Grail-Private' }
GrailBufferedIOBase class >> ___bufferSize [
	"io.DEFAULT_BUFFER_SIZE: the most CPython's buffer holds, and so the most
	read1() and peek() answer."

	^ 128 @env0:* 1024

]

{ #category : 'Grail-Private' }
GrailBufferedIOBase class >> ___notOpenForReadingMessage [
	"A buffered file names the operation it cannot do."

	^ 'read'

]

{ #category : 'Grail-Private' }
GrailBufferedIOBase class >> ___notOpenForWritingMessage [

	^ 'write'

]

{ #category : 'Grail-Private' }
GrailBufferedIOBase >> ___check: aCapability unsupported: anOperation closed: aMessage [
	"The checks a buffered operation makes, in CPython's order: a detached
	file refuses everything; then one that cannot read or write (aCapability,
	#_readable or #_writable, or nil for neither) refuses the operation by
	name, open or closed; then a closed one says aMessage -- ``read of closed
	file'' rather than the base class's words."

	| state |
	state := self @env0:dynamicInstVarAt: #_closed.
	state == #detached ifTrue: [
		^ ValueError ___signal___: self @env0:class ___detachedMessage].
	(aCapability ~~ nil @env0:and: [(self @env0:dynamicInstVarAt: aCapability) ~~ true]) ifTrue: [
		^ UnsupportedOperation ___signal___: anOperation].
	state == true ifTrue: [^ ValueError ___signal___: aMessage]

]

{ #category : 'Grail-Reading' }
GrailBufferedIOBase >> ___ioRead___: n [

	self ___check: #_readable unsupported: 'read' closed: 'read of closed file'.
	^ super ___ioRead___: n

]

{ #category : 'Grail-Reading' }
GrailBufferedIOBase >> ___ioReadline___: limit [

	self ___check: #_readable unsupported: 'read' closed: 'readline of closed file'.
	^ super ___ioReadline___: limit

]

{ #category : 'Grail-Positioning' }
GrailBufferedIOBase >> ___ioSeek___: pos whence: whence [
	"A buffered seek checks whence itself, before it asks whether the file is
	closed, as _io__Buffered_seek_impl does: one that is not 0, 1 or 2 is a
	ValueError naming it, where the raw file's lseek says EINVAL.  The
	position is converted by the raw file's seek (#3245)."

	| where |
	where := whence ___asIndex___.
	(where @env0:between: 0 and: 2) ifFalse: [
		^ ValueError ___signal___: 'whence value ' @env0:, where @env0:printString
			@env0:, ' unsupported'].
	self ___check: nil unsupported: nil closed: 'seek of closed file'.
	^ super ___ioSeek___: pos whence: where

]

{ #category : 'Grail-Writing' }
GrailBufferedIOBase >> ___ioTruncate___: size [

	self ___check: nil unsupported: nil closed: 'truncate of closed file'.
	self ___check: #_writable unsupported: 'truncate' closed: nil.
	^ super ___ioTruncate___: size

]

{ #category : 'Grail-Reading' }
GrailBufferedIOBase >> ___peek___: aSize [
	"peek(): the bytes at the current position, without moving it -- at least
	one unless at the end, and what CPython's buffer would hold.  Grail keeps
	no buffer of its own, so it reads them and seeks back; a stream that
	cannot seek shows its next byte."

	| gsfile position data |
	self ___check: #_readable unsupported: 'peek' closed: 'peek of closed file'.
	self _checkReadable.
	gsfile := self @env0:dynamicInstVarAt: #_gsfile.
	(self @env0:dynamicInstVarAt: #_streamOnly) == true ifTrue: [
		data := gsfile @env0:peek.
		^ data == nil
			ifTrue: [ByteArray @env0:new]
			ifFalse: [ByteArray @env0:with: data @env0:codePoint]].
	position := gsfile @env0:position.
	data := self _rawRead: ((aSize ___asIndex___ @env0:max: 8192)
		@env0:min: self @env0:class ___bufferSize).
	gsfile @env0:position: position.
	^ data @env0:asByteArray

]

{ #category : 'Grail-Reflection' }
GrailBufferedIOBase >> ___pyHiddenStateNames___ [
	"GrailIOBase's, and ``name'': CPython's buffered file reads its name
	from the file under it and stores none, so its __dict__ never lists one
	(#3336).  Grail stores it on each layer (GrailIOBase >> ___layer___:)."

	^ super ___pyHiddenStateNames___ @env0:, #( #name )

]

{ #category : 'Grail-Attribute Access' }
GrailBufferedIOBase >> ___readOnlyAttributeNames___ [
	"closed, mode and name are getsets with no setter on CPython's buffered
	files, and raw a read-only member."

	^ #('closed' 'mode' 'name' 'raw')

]

{ #category : 'Grail-Attribute Access' }
GrailBufferedIOBase >> ___readOnlyMemberNames___ [

	^ #('raw')

]

{ #category : 'Grail-Printing' }
GrailBufferedIOBase >> __repr__ [
	"buffered_repr: the type and the name, closed or not, or the type alone
	when the file has no name -- or no raw file, once detached."

	| typeName name |
	typeName := self ___pyTypeNameForError___ @env0:asString.
	name := (self @env0:dynamicInstVarAt: #_closed) == #detached
		ifTrue: [nil]
		ifFalse: [self ___optionalAttribute___: #name].
	name == nil ifTrue: [^ '<' @env0:, typeName @env0:, '>'].
	^ self ___withReprGuard___: [
		'<' @env0:, typeName
			@env0:, ' name=' @env0:, ((builtins @env1:instance) @env1:repr: name)
			@env0:, '>']

]

{ #category : 'Grail-Finalization' }
GrailBufferedIOBase >> _dealloc_warn: aSource [
	"CPython's buffered _dealloc_warn (buffered_dealloc_warn): a text file
	collected open over this buffer passes itself, and the ResourceWarning
	names it."

	^ self ___deallocWarn___: aSource

]


{ #category : 'Grail-State' }
GrailBufferedIOBase >> detach [
	"Flush, and hand the raw FileIO on: this file then answers everything with
	ValueError, and the raw file carries on alone."

	| raw |
	self flush.
	raw := self raw.
	self ___detach___.
	^ raw

]

{ #category : 'Grail-Writing' }
GrailBufferedIOBase >> flush [
	"A file that writes says which operation found it closed."

	(self @env0:dynamicInstVarAt: #_writable) == true ifTrue: [
		self ___check: nil unsupported: nil closed: 'flush of closed file'].
	^ super flush

]

{ #category : 'Grail-State' }
GrailBufferedIOBase >> raw [
	"The raw FileIO under this buffer, over the same GsFile: made on first
	use, and the same one after (___layer___:)."

	| raw |
	(self @env0:dynamicInstVarAt: #_closed) == #detached ifTrue: [^ None].
	raw := self @env0:dynamicInstVarAt: #_raw.
	raw == nil ifTrue: [
		raw := self ___layer___: FileIO.
		self @env0:dynamicInstVarAt: #_raw put: raw].
	^ raw

]

{ #category : 'Grail-Reading' }
GrailBufferedIOBase >> read1 [

	^ self read1: -1

]

{ #category : 'Grail-Reading' }
GrailBufferedIOBase >> read1: aSize [
	"read1(size=-1): at most size bytes from one read of the file -- for a
	negative size, at most what CPython's buffer holds."

	| size |
	size := aSize ___asIndex___.
	self ___check: #_readable unsupported: 'read1' closed: 'read of closed file'.
	self _checkReadable.
	size @env0:< 0 ifTrue: [size := self @env0:class ___bufferSize].
	^ (self _rawRead: size) @env0:asByteArray

]

{ #category : 'Grail-Reading' }
GrailBufferedIOBase >> readinto: aBuffer [

	self ___check: #_readable unsupported: 'read' closed: 'readinto of closed file'.
	^ self ___readInto___: aBuffer

]

{ #category : 'Grail-Reading' }
GrailBufferedIOBase >> readinto1: aBuffer [
	"One read of the file, which readinto already is here."

	self ___check: #_readable unsupported: 'read' closed: 'readinto of closed file'.
	^ self ___readInto___: aBuffer

]

{ #category : 'Grail-Writing' }
GrailBufferedIOBase >> write: data [

	self ___check: #_writable unsupported: 'write' closed: 'write to closed file'.
	^ super write: data

]

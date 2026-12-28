"What every file open() answers is built on: CPython's _io._IOBase, the name
Python sees (Object class >> ___pythonBuiltinTypeName___).

A GsFile under the file, and the bookkeeping beside it, in dynamic instVars:
_gsfile, _name and name, _mode, _closed, _readable, _writable, _fileno, and
_closefd and _streamOnly when they are not the default.  FileIO, the buffered
classes and TextIOWrapper are its subclasses through GrailRawIOBase,
GrailBufferedIOBase and GrailTextIOBase, as CPython's are _IOBase's through
_RawIOBase, _BufferedIOBase and _TextIOBase.  TextIOWrapper was FileIO's
subclass, so a text file was a raw binary file too, with readinto and
readall, and no binary file was buffered (#2782).

The layers of one open() -- a text file, the buffer under it (_buffer) and
the buffer's raw file (_raw) -- are separate objects over ONE GsFile, made
when first asked for, which close together (_layers)."
Class {
	#name : 'GrailIOBase',
	#superclass : 'Object',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Slots' }
GrailIOBase class >> ___grailAttributesSetByType___ [
	"The read-only ones: see GrailIOBase >> __setattr__:_:."

	^ #('closed')

]

{ #category : 'Grail-Introspection' }
GrailIOBase class >> ___pythonValueAttrs___ [
	"``obj.__dict__'' is a value read, not a callable wrapper -- see __dict__."

	^ IdentitySet new
		add: #'__dict__';
		add: #closed;
		add: #name;
		add: #mode;
		yourself

]

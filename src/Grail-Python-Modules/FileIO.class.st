"Binary file object backing the Python open() builtin.

Wraps a server-side GsFile, always opened with a 'b' fopen mode (on
Unix there is no text/binary distinction at the C level; text decoding
is layered on by the TextIOWrapper subclass).  The GsFile handle and
bookkeeping live in dynamic instVars: _gsfile, _name, _mode, _closed,
_readable, _writable (and _encoding on TextIOWrapper instances).

Known deviations from CPython, kept deliberately small for V1:
  * truncate() is ftruncate(2) on the GsFile's descriptor.
  * fileno() is not supported - raises OSError.
  * No universal-newline translation: \r\n is not folded to \n on read
    and \n is written as-is (matches POSIX platforms for LF files).
  * readline(limit) measures the limit in bytes, not characters."
Class {
	#name : 'FileIO',
	#superclass : 'Object',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Slots' }
FileIO class >> ___grailAttributesSetByType___ [
	"The read-only ones: see FileIO >> __setattr__:_:."

	^ #('closed' 'closefd' 'mode' '_blksize')

]

{ #category : 'Grail-Introspection' }
FileIO class >> ___pythonValueAttrs___ [
	^ IdentitySet new
		add: #closed;
		add: #closefd;
		add: #name;
		add: #mode;
		add: #'_blksize';
		yourself

]

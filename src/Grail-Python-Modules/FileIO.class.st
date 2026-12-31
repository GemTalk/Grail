"CPython's io.FileIO, the raw binary file: what open() answers with
buffering=0, what io.FileIO() makes, and the ``raw'' of a buffered file.

Wraps a server-side GsFile, always opened with a 'b' fopen mode (on
Unix there is no text/binary distinction at the C level).  What it shares
with the buffered and text files is GrailIOBase's, which keeps the GsFile
and its bookkeeping in dynamic instVars.

Known deviations from CPython, kept deliberately small for V1:
  * truncate() is ftruncate(2) on the GsFile's descriptor.
  * fileno() is not supported - raises OSError.
  * No universal-newline translation: \r\n is not folded to \n on read
    and \n is written as-is (matches POSIX platforms for LF files).
  * readline(limit) measures the limit in bytes, not characters."
Class {
	#name : 'FileIO',
	#superclass : 'GrailRawIOBase',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Slots' }
FileIO class >> ___grailAttributesSetByType___ [
	"The read-only ones, and _finalizing, which takes only a bool: see
	FileIO >> __setattr__:_:."

	^ #('closed' 'closefd' 'mode' '_blksize' '_finalizing')

]

{ #category : 'Grail-Introspection' }
FileIO class >> ___pythonValueAttrs___ [
	^ IdentitySet new
		add: #'__dict__';
		add: #closed;
		add: #closefd;
		add: #name;
		add: #mode;
		add: #'_blksize';
		add: #'_finalizing';
		yourself

]

"The binary stream under a console stream: what ``sys.stdin.buffer'',
``sys.stdout.buffer'' and ``sys.stderr.buffer'' answer (#2764).  Python code
sees CPython's names: the two subclasses report as _io.BufferedReader and
_io.BufferedWriter, and this class as their base, _BufferedIOBase.

WHY IT EXISTS.  CPython's standard streams are TextIOWrappers over a binary
buffer, and stdlib code reaches for it whenever it has bytes: argparse's
FileType('rb') answers ``sys.stdin.buffer'' for '-', and the command lines of
base64, gzip, pickle and tarfile write ``sys.stdout.buffer''.  PyConsoleStream
had no ``buffer'', so each of those raised AttributeError.

WHERE THE BYTES GO.  To the same sink as the text, through ``builtins >>
___consoleWriteBytes___:error:'', so bytes and text written in turn arrive in
turn.  A sink whose console box declares #'utf8' takes bytes, and gets them
unchanged; one that takes characters (the Transcript, a WriteStream, a
ClientForwarder) gets them decoded as UTF-8, the encoding PyConsoleStream
reports.  Nothing is buffered here, for PyConsoleStream's reason: the sink
must never be sent a flush.

ONE PER STREAM PER SESSION.  ``sys.stdin.buffer is sys.stdin.buffer'' holds,
as it does in CPython (test_argparse compares FileType's answer with it).
The buffer is kept in SessionTemps rather than on the stream, because the
stream may be a committed object, and a cache stored on it would be written
by every session that reads it."
Class {
	#name : 'PyConsoleBuffer',
	#superclass : 'object',
	#category : 'Grail-Console'
}

{ #category : 'Instance Creation' }
PyConsoleBuffer class >> ___over___: aConsoleStream [
	"The binary layer of aConsoleStream.  Answered by PyConsoleStream >> buffer,
	which keeps one per stream per session."

	| inst |
	inst := self new.
	inst dynamicInstVarAt: #'_stream' put: aConsoleStream.
	^ inst

]

{ #category : 'Grail-Python Attribute Hook' }
PyConsoleBuffer class >> ___pythonValueAttrs___ [
	"The attributes that are DATA in CPython, as on PyConsoleStream: without
	this, ``sys.stdout.buffer.name'' would read as a bound method."

	^ IdentitySet new
		add: #'name'; add: #'mode'; add: #'closed';
		yourself

]

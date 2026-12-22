"CPython's _io._BufferedIOBase, the name Python sees: the binary file open()
answers unless buffering=0 asks for the raw FileIO -- a BufferedReader,
BufferedWriter or BufferedRandom by the mode, as in CPython.  It reads and
writes the GsFile directly, which buffers on its own; ``raw'' is a FileIO
over the same GsFile (#2782)."
Class {
	#name : 'GrailBufferedIOBase',
	#superclass : 'GrailIOBase',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Slots' }
GrailBufferedIOBase class >> ___grailAttributesSetByType___ [
	"The read-only ones: see GrailIOBase >> __setattr__:_:."

	^ #('closed' 'mode' 'name' 'raw')

]

{ #category : 'Grail-Introspection' }
GrailBufferedIOBase class >> ___pythonValueAttrs___ [
	^ super ___pythonValueAttrs___
		add: #raw;
		yourself

]

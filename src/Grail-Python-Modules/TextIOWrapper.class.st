Class {
	#name : 'TextIOWrapper',
	#superclass : 'GrailTextIOBase',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Slots' }
TextIOWrapper class >> ___grailAttributesSetByType___ [
	"The read-only ones: see GrailIOBase >> __setattr__:_:."

	^ #('buffer' 'closed' 'encoding' 'errors' 'line_buffering' 'name' 'newlines' 'write_through')

]

{ #category : 'Grail-Introspection' }
TextIOWrapper class >> ___pythonValueAttrs___ [
	| attrs |
	attrs := super ___pythonValueAttrs___.
	attrs add: #'_CHUNK_SIZE'.
	attrs add: #buffer.
	attrs add: #encoding.
	attrs add: #errors.
	attrs add: #line_buffering.
	attrs add: #newlines.
	attrs add: #write_through.
	^ attrs

]

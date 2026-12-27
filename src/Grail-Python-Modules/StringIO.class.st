Class {
	#name : 'StringIO',
	#superclass : 'Object',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Introspection' }
StringIO class >> ___pythonValueAttrs___ [
	"TextIOBase's properties, which a StringIO answers as values: closed,
	encoding, errors, line_buffering and newlines.  And ``obj.__dict__'', a
	value read, not a callable wrapper -- see __dict__."

	^ IdentitySet new
		add: #'__dict__';
		add: #closed;
		add: #encoding;
		add: #errors;
		add: #line_buffering;
		add: #newlines;
		yourself

]

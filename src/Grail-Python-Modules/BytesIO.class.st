Class {
	#name : 'BytesIO',
	#superclass : 'Object',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Introspection' }
BytesIO class >> ___pythonValueAttrs___ [
	"closed, and ``obj.__dict__'': value reads, not callable wrappers -- see
	__dict__."

	^ IdentitySet new
		add: #'__dict__';
		add: #closed;
		yourself

]

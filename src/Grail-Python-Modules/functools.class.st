"Python functools module.

Provides higher-order functions and operations on callable objects.
Currently implements lru_cache as a pass-through (no caching) and reduce.
See https://docs.python.org/3/library/functools.html

"
Class {
	#name : 'functools',
	#superclass : 'NativeModule',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Python Attribute Hook' }
functools class >> ___pythonValueAttrs___ [
	"Read as a value: a class, not a function that answers one."

	^ IdentitySet new
		add: #singledispatchmethod;
		yourself

]

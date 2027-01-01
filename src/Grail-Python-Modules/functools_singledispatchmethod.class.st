"``@functools.singledispatchmethod' -- singledispatch for a METHOD.

Holds a functools_singledispatch over the decorated method (all the
registry, MRO walk and annotation inference live there) plus the method
itself.  It is a descriptor and is not callable: reading it answers a
functools_singledispatchmethod_get, which dispatches and binds."
Class {
	#name : 'functools_singledispatchmethod',
	#superclass : 'PythonInstance',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Python Attribute Hook' }
functools_singledispatchmethod class >> ___pythonValueAttrs___ [
	"Read as values, not as methods: the descriptor's own docstring and module,
	and the names it refuses, as an object with no name does.
	``__isabstractmethod__'' is a @property in CPython, so it too must READ as a
	value -- abc consults it with getattr and a callable would test truthy no
	matter what it wrapped.  __dict__ is the instance's namespace, which vars()
	reads."

	^ IdentitySet new
		add: #'__dict__';
		add: #'__name__';
		add: #'__doc__';
		add: #'__qualname__';
		add: #'__module__';
		add: #'__annotations__';
		add: #'__isabstractmethod__';
		yourself

]

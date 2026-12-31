Extension { #name : 'itertools_chain' }

{ #category : 'Grail-Docstrings' }
itertools_chain class >> ___methodDocTable___ [
	"CPython 3.14's __doc__ for the type's own methods."

	^ (KeyValueDictionary @env0:new)
		@env0:at: '__class_getitem__' put: 'chain is generic over the type of its contents.
This is the union of the types of the input iterable contents.';
		@env0:at: 'from_iterable' put: 'Alternative chain() constructor taking a single iterable argument that evaluates lazily.';
		@env0:yourself

]

{ #category : 'Grail-Instance Creation' }
itertools_chain class >> _from_iterable: positional kw: keywords [
	"Any call but one with a single positional argument."

	TypeError @env0:___refuseKeywordsIn___: keywords for: 'chain.from_iterable'.
	positional @env0:size @env0:= 1 ifFalse: [
		^ TypeError ___signal___: ('chain.from_iterable() takes exactly one argument ('
			@env0:, positional @env0:size @env0:printString) @env0:, ' given)'].
	^ self from_iterable: (positional @env0:at: 1)

]

{ #category : 'Grail-Instance Creation' }
itertools_chain class >> from_iterable: anIterable [
	"chain.from_iterable(iterable): the iterables come from iterable, one at a
	time as they are needed."

	^ self @env0:___on: (self @env0:___iter___: anIterable)

]

{ #category : 'Grail-Introspection' }
itertools_chain >> __class_getitem__: item [
	"``chain[int]'' -- a types.GenericAlias.  Run with the CLASS as receiver by
	Metaclass3 >> ___grailClassGetitemDispatch___:."

	^ (Python @env0:at: #'PyGenericAlias') ___fromSubscript___: item origin: self

]

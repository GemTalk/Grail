"https://docs.python.org/3/library/ast.html#ast.arg

A single argument in a function argument list.

arg is a raw string of the argument name.
annotation is its annotation, such as a Name node.
type_comment is an optional string with the type annotation as a comment.

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode(beginLine beginColumn endLine endColumn)
      ArgAst(arg annotation type_comment)

"
Class {
	#name : 'ArgAst',
	#superclass : 'AbstractLocationNode',
	#instVars : [
		'arg',
		'annotation',
		'type_comment'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-other' }
ArgAst >> annotation [
	"The parameter's annotation expression AST (or nil).  Read by
	FunctionDefAst when building a function's __annotations__ dict."

	^annotation

]

{ #category : 'Grail-other' }
ArgAst >> annotation: newValue [
	annotation := newValue

]

{ #category : 'Grail-other' }
ArgAst >> arg [
	^arg

]

{ #category : 'Grail-other' }
ArgAst >> arg: newValue [
	arg := newValue

]

{ #category : 'Grail-other' }
ArgAst >> name [

	^arg

]

{ #category : 'Grail-other' }
ArgAst >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		nextPutAll: arg;
		nextPut: $);
		yourself.

]

{ #category : 'Grail-other' }
ArgAst >> pythonName [
	"The parameter's name as Python sees it, a String: ``_'' for a parameter
	the parser renamed ``___unused___'' (NameAst class >>
	___writtenSpellingOf___:), every other name as it is.

	``name'' stays the parser's spelling, because it is also the parameter's
	temp and the key scope analysis knows it by -- a body's reads of ``_'' are
	renamed the same way.  This is for every place the name becomes a LITERAL
	Python can see: a keyword the binding looks up (a call's keyword ``_''
	arrives as ``_'', #2806), co_varnames, the signature, __kwdefaults__,
	__annotations__ and the names a TypeError quotes (#3077)."

	^ NameAst ___writtenSpellingOf___: arg

]

{ #category : 'Grail-other' }
ArgAst >> setTo: anObject scope: aScope [

	aScope set: arg to: anObject.

]

{ #category : 'Grail-other' }
ArgAst >> type_comment [
	^type_comment

]

{ #category : 'Grail-other' }
ArgAst >> type_comment: newValue [
	type_comment := newValue

]

"What a call of a builtin's name is sent to, in code exec() compiled, when a
global of the exec's has that name (#3794).

``len(x)'' compiles to a send of ``len:'' to the builtins instance, and ``int(x)''
to one of ``__new__:'' to int.  This takes the receiver's place in either, answers
no message itself, and calls the global with the arguments.  So the code needs no
second copy of the arguments, which would double at each level of a nested call."
Class {
	#name : 'PyShadowCallee',
	#superclass : 'Object',
	#instVars : [
		'callee'
	],
	#category : 'Grail-Runtime'
}

{ #category : 'Grail-Instance Creation' }
PyShadowCallee class >> on: aCallable [

	^ self new ___callee___: aCallable

]

{ #category : 'Grail-Private' }
PyShadowCallee >> ___callee___: aCallable [
	callee := aCallable

]

{ #category : 'Grail-Calling' }
PyShadowCallee >> cantPerform: aSymbol withArguments: anArray env: envId [
	^ self doesNotUnderstand: aSymbol args: anArray envId: envId

]

{ #category : 'Grail-Calling' }
PyShadowCallee >> doesNotUnderstand: aSelector args: anArray envId: envId [
	"``_name:kw:'' carries the arguments in an Array and the keywords; any other
	selector a builtin call compiles to carries the arguments."

	envId = 1 ifFalse: [^ super doesNotUnderstand: aSelector args: anArray envId: envId].
	(anArray size = 2 and: [aSelector asString endsWith: ':kw:']) ifTrue: [
		^ callee @env1:___pyCallValue___: (anArray at: 1) kw: (anArray at: 2)].
	^ callee @env1:___pyCallValue___: anArray kw: nil

]

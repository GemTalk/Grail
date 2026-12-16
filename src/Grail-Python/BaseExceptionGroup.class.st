"A group of unrelated exceptions.

Introduced in Python 3.11 to support exception groups.

Instance variables:
  message - description of the exception group
  exceptions - sequence of exceptions in the group

"
Class {
	#name : 'BaseExceptionGroup',
	#superclass : 'BaseException',
	#instVars : [
		'message',
		'exceptions'
	],
	#category : 'Grail-Exceptions'
}

{ #category : 'Grail-Slots' }
BaseExceptionGroup class >> ___grailAttributesSetByType___ [
	"``message'' and ``exceptions'' are read-only (___pyAttrStore___:put:)."

	^ #('args' 'exceptions' 'message')

]

{ #category : 'Grail-Python Attribute Hook' }
BaseExceptionGroup class >> ___pythonValueAttrs___ [
	"``eg.message'' / ``eg.exceptions'' are VALUE attributes in CPython, not
	callables, so a read must invoke the accessor rather than answer a
	BoundMethod wrapping the selector -- ``len(eg.exceptions)'' and
	``eg.message'' are how both the tests and traceback's group rendering
	consume them.  Extends BaseException's set (args, __notes__,
	__traceback__, the chaining trio); see the discussion there."

	^ super ___pythonValueAttrs___
		add: #'message';
		add: #'exceptions';
		yourself

]

{ #category : 'Grail-Initialization' }
BaseExceptionGroup >> ___newArgs___: anArray [
	"BaseExceptionGroup_new takes the message and the exceptions itself
	(Objects/exceptions.c:886-1011), so a group is complete, and its arguments
	checked, before any __init__ runs."

	self @env1:___args___: anArray

]

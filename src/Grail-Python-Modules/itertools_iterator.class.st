"What the types of itertools share.  Python never sees this class: its
subclasses' __mro__ goes from the type to object (importlib class >>
___isHiddenBase___:of:), as in CPython, where each is a C type of its own.

A subclass says how it is built (class side ___construct___:kw:) and what it
answers next (___advance___), after Modules/itertoolsmodule.c.  An item that is
nil here is a NULL there.  Where CPython reuses a result tuple nobody else
holds, these build a new one: Grail has no reference counts to ask."
Class {
	#name : 'itertools_iterator',
	#superclass : 'iterator',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Arguments' }
itertools_iterator class >> ___arguments___: positional kw: keywords atLeast: aMinimum atMost: aMaximum [
	"positional, for a type that takes its arguments by position only.  The
	refusals and their order are _PyArg_NoKeywords and _PyArg_CheckPositional
	(Python/getargs.c:2715-2760, 2803-2852): a subclass with an __init__ of its own may
	be given keywords, which are that method's business."

	| typeName given |
	typeName := self ___baseName___.
	self @env1:___grailInheritsPythonInit___ ifFalse: [
		TypeError ___refuseKeywordsIn___: keywords for: typeName].
	given := positional size.
	(given >= aMinimum and: [given <= aMaximum]) ifTrue: [^ positional].
	^ TypeError @env1:___signal___: typeName , ' expected '
		, (aMinimum = aMaximum
			ifTrue: ['']
			ifFalse: [given < aMinimum ifTrue: ['at least '] ifFalse: ['at most ']])
		, (given < aMinimum ifTrue: [aMinimum] ifFalse: [aMaximum]) printString
		, ((given < aMinimum ifTrue: [aMinimum] ifFalse: [aMaximum]) = 1
			ifTrue: [' argument, got ']
			ifFalse: [' arguments, got '])
		, given printString

]

{ #category : 'Grail-Arguments' }
itertools_iterator class >> ___baseName___ [
	"The name of the itertools type the receiver is or derives from: what its
	argument errors call it, ``filterfalse'' for a subclass of filterfalse."

	| type |
	type := self.
	[type superClass == itertools_iterator or: [type == itertools_iterator]] whileFalse: [
		type := type superClass].
	^ type name asString copyFrom: 'itertools_' size + 1 to: type name size

]

{ #category : 'Grail-Instance Creation' }
itertools_iterator class >> ___construct___: positional kw: keywords [
	"An instance of the RECEIVER class, so ``class C(count)'' builds a C, from
	a call's arguments.  Each type has its own."

	^ self subclassResponsibility: #___construct___:kw:

]

{ #category : 'Grail-Introspection' }
itertools_iterator class >> ___docText___ [
	"The type's CPython docstring."

	^ None

]

{ #category : 'Grail-Arguments' }
itertools_iterator class >> ___iter___: anIterable [
	"iter(anIterable), which refuses what is not iterable, and what answers a
	non-iterator, here and now."

	^ builtins ___instance___ @env1:___pyIter___: anIterable

]

{ #category : 'Grail-Arguments' }
itertools_iterator class >> ___pool___: anIterable [
	"tuple(anIterable)."

	anIterable class == tuple ifTrue: [^ anIterable].
	^ tuple @env1:__new__: (self ___iter___: anIterable)

]

{ #category : 'Grail-Arguments' }
itertools_iterator class >> ___ssize___: anObject [
	"anObject as Argument Clinic converts a Py_ssize_t argument: through
	__index__, and an OverflowError past 64 bits."

	| index |
	index := anObject class == SmallInteger ifTrue: [anObject] ifFalse: [anObject @env1:___asIndex___].
	(index > 9223372036854775807 or: [index < -9223372036854775808]) ifTrue: [
		^ OverflowError @env1:___signal___: 'Python int too large to convert to C ssize_t'].
	^ index

]

{ #category : 'Grail-Iterator Protocol' }
itertools_iterator >> ___advance___ [
	"The next item, or a PythonLoopDrained when there is none: the type's
	tp_iternext.  Each type has its own.  An exception a function argument or a
	source raises goes on to the caller."

	^ self subclassResponsibility: #___advance___

]

{ #category : 'Grail-Iterator Protocol' }
itertools_iterator >> ___nextOrDrained___ [
	"See Object >> ___nextOrDrained___.  A StopIteration a function argument
	raises ends the iteration too, as it does in CPython.  A Python subclass
	may define __next__, which super sends."

	self class superClass == itertools_iterator ifFalse: [^ super ___nextOrDrained___].
	^ [self ___advance___] on: StopIteration do: [:ex | PythonLoopDrained ___signal___]

]

{ #category : 'Grail-Iterator Protocol' }
itertools_iterator >> ___nextOrStop___ [
	"The next item for __next__, which reports the end with a StopIteration.  In
	environment 0 because the traceback walk takes an environment-1 block for
	part of a Python frame."

	^ [self ___advance___] on: PythonLoopDrained do: [:ex | StopIteration ___signalEnd___]

]

{ #category : 'Grail-Iterator Protocol' }
itertools_iterator >> ___tupleOf___: anArray [
	"A new tuple of anArray's elements."

	| size result |
	size := anArray size.
	size = 0 ifTrue: [^ tuple new].
	result := tuple new: size.
	result replaceFrom: 1 to: size with: anArray startingAt: 1.
	^ result immediateInvariant

]

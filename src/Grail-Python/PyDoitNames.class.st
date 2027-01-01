"The names of source that exec() or eval() runs with locals of their own, as its
top level uses them (#2401, #3023, #3800).

CPython runs such source as it runs a class body.  A store or a delete at the
top level goes to the locals mapping, there and then.  A read asks the locals,
the globals and the builtins in that order, as it runs.  A function, a lambda, a
generator expression or a class body in the source reads the globals and never the
locals, so its code is compiled against the globals' own scope as with one
mapping.

So the top level names an instance of this, ``___pyNames___'', where other code
exec() runs names a slot of the scope.  A name that any part of the source declares
``global'' is one for the top level too, and so is the target of a walrus in a
comprehension there: declaredGlobals has them.

It is used as well when there is one mapping for both, but one that cannot be kept
in step with a scope (PyExecNamespace): an imported module's ``__dict__'', a dict
subclass, a committed dict.  locals and globals are then the same object."
Class {
	#name : 'PyDoitNames',
	#superclass : 'PyDoitGlobals',
	#instVars : [
		'locals',
		'globals',
		'declaredGlobals'
	],
	#category : 'Grail-Runtime'
}

{ #category : 'Grail-Instance Creation' }
PyDoitNames class >> locals: aMapping globals: aGlobals scope: aScope [
	"aScope is the one that functions in the source are compiled against."

	^ (self on: aScope) ___setLocals___: aMapping globals: aGlobals

]

{ #category : 'Grail-Globals' }
PyDoitNames >> ___globalsAt___: aName [
	"What the globals mapping has for aName, or nil, past a dict subclass's own
	methods."

	(globals isKindOf: KeyValueDictionary) ifTrue: [^ globals at: aName otherwise: nil].
	^ super dynamicInstVarAt: aName asSymbol

]

{ #category : 'Grail-Globals' }
PyDoitNames >> ___localAt___: aName [
	"What the locals mapping has for aName, or nil.  Only a KeyError means that it
	has nothing: any other error its __getitem__ raises is the source's.

	The mapping is asked for the name a tree held, when compile() had to spell it
	another way (builtins >> ___sourceNameFor___:)."

	| name |
	(locals class == PyDict or: [locals class == PyExecGlobals])
		ifTrue: [^ locals at: aName otherwise: nil].
	name := (builtins ___instance___) @env1:___sourceNameFor___: aName.
	((locals isKindOf: PyModuleDict) and: [(locals @env1:__contains__: name) ~~ true])
		ifTrue: [^ nil].
	^ [locals @env1:__getitem__: name] on: KeyError do: [:ex | ex return: nil]

]

{ #category : 'Grail-Private' }
PyDoitNames >> ___setLocals___: aMapping globals: aGlobals [
	locals := aMapping.
	globals := aGlobals.
	declaredGlobals := IdentitySet new

]

{ #category : 'Grail-Accessing' }
PyDoitNames >> declaredGlobals [
	"The names, as Symbols, that are global at the top level.  Filled in when the
	source is parsed."

	^ declaredGlobals

]

{ #category : 'Grail-Globals' }
PyDoitNames >> dynamicInstVarAt: aSymbol [
	"The value the source's own namespace has for the name, or nil."

	^ (declaredGlobals includes: aSymbol)
		ifTrue: [super dynamicInstVarAt: aSymbol]
		ifFalse: [self ___localAt___: aSymbol asString]

]

{ #category : 'Grail-Globals' }
PyDoitNames >> dynamicInstVarAt: aSymbol put: aValue [

	(declaredGlobals includes: aSymbol)
		ifTrue: [^ super dynamicInstVarAt: aSymbol put: aValue].
	locals @env1:__setitem__: aSymbol asString _: aValue.
	^ aValue

]

{ #category : 'Grail-Accessing' }
PyDoitNames >> locals [
	"The locals mapping itself, which is what ``locals()'' answers."

	^ locals

]

{ #category : 'Grail-Globals' }
PyDoitNames >> removeDynamicInstVar: aSymbol [

	(declaredGlobals includes: aSymbol)
		ifTrue: [^ super removeDynamicInstVar: aSymbol].
	[locals @env1:__delitem__: aSymbol asString] on: KeyError do: [:ex | ex return: nil]

]

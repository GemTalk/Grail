"The globals of code an exec() compiled, for a statement that binds a name the
code declares ``global'' (#3798).

A module's code binds a global in the module: ``self dynamicInstVarAt: #x put: v''.
An exec's code has no module, only its scope and the mapping the exec was given,
so an instance of this stands where the module would and answers the same
messages.  Every emitter that can bind a name then writes one store for both
(AbstractNode >> ___emitModuleStoreReceiverOn___:,
___emitIRModuleReceiverOn___:)."
Class {
	#name : 'PyDoitGlobals',
	#superclass : 'Object',
	#instVars : [
		'scope'
	],
	#category : 'Grail-Runtime'
}

{ #category : 'Grail-Instance Creation' }
PyDoitGlobals class >> on: aScope [
	"aScope is the exec's, which its code names ``___pyGlobals___''."

	^ self new ___scope___: aScope

]

{ #category : 'Grail-Private' }
PyDoitGlobals >> ___scope___: aScope [
	scope := aScope

]

{ #category : 'Grail-Private' }
PyDoitGlobals >> ___separateGlobals___ [
	"The globals mapping of an exec() that was given separate locals, or nil."

	^ (scope at: #'___pyGlobalsView___' otherwise: nil)
		ifNil: [scope dynamicInstVarAt: #'___grailGlobalsBesideLiveLocals___']

]

{ #category : 'Grail-Globals' }
PyDoitGlobals >> dynamicInstVarAt: aSymbol [
	"The global's value, or nil when it is not bound.

	With separate locals the slot may hold theirs, so the globals are asked
	(NameAst >> ___readsDeclaredGlobalPastDoitLocals___)."

	^ (self ___separateGlobals___)
		ifNil: [scope at: (NameAst doitScopeNameFor: aSymbol) otherwise: nil]
		ifNotNil: [:globals | globals @env1:get: aSymbol asString _: nil]

]

{ #category : 'Grail-Globals' }
PyDoitGlobals >> dynamicInstVarAt: aSymbol ifAbsent: aBlock [
	| value |
	value := self dynamicInstVarAt: aSymbol.
	^ value == nil ifTrue: [aBlock value] ifFalse: [value]

]

{ #category : 'Grail-Globals' }
PyDoitGlobals >> dynamicInstVarAt: aSymbol put: aValue [
	^ NameError ___storeDoitGlobal___: aSymbol value: aValue scope: scope

]

{ #category : 'Grail-Globals' }
PyDoitGlobals >> removeDynamicInstVar: aSymbol [
	"Remove the global if it is bound: the end of an ``except E as x'', which
	does not mind that the handler deleted x."

	NameError ___unbindDoitGlobal___: aSymbol scope: scope

]

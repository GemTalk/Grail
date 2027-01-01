"The globals of code an exec() compiled, for a statement that binds a name the
code declares ``global'' (#3798).

A module's code binds a global in the module: ``self dynamicInstVarAt: #x put: v''.
An exec's code has no module, only its scope and the mapping the exec was given,
so an instance of this stands where the module would and answers the same
messages.  Every emitter that can bind a name then writes one store for both
(AbstractNode >> ___emitModuleStoreReceiverOn___:,
___emitIRModuleReceiverOn___:).

One is also the ``___pyShadows___'' of a scope over a mapping that cannot tell when
a global hides a builtin (builtins >> ___freshExecScopeOver___:), so the mapping is
asked at every use of a builtin's name."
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

{ #category : 'Grail-Shadowed Builtins' }
PyDoitGlobals >> ___calleeNamed___: aSymbol else: aBuiltinReceiver [
	"What a call of the builtin aSymbol is sent to: aBuiltinReceiver, unless a
	global has the name now (PyExecNamespace)."

	| value |
	value := self ___globalNamed___: aSymbol.
	value == nil ifTrue: [^ aBuiltinReceiver].
	^ PyShadowCallee on: value

]

{ #category : 'Grail-Shadowed Builtins' }
PyDoitGlobals >> ___globalNamed___: aSymbol [
	"The global that hides the builtin aSymbol, or nil."

	^ NameError ___doitGlobalAt___: aSymbol scope: scope

]

{ #category : 'Grail-Private' }
PyDoitGlobals >> ___scope___: aScope [
	scope := aScope

]

{ #category : 'Grail-Globals' }
PyDoitGlobals >> dynamicInstVarAt: aSymbol [
	"The global's value, or nil when it is not bound."

	^ NameError ___doitGlobalAt___: aSymbol scope: scope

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

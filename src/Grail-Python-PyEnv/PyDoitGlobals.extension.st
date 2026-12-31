Extension { #name : 'PyDoitGlobals' }

{ #category : 'Grail-Globals' }
PyDoitGlobals >> ___deleteGlobal___: aSymbol [
	"``del x''.  NameError when x is not bound."

	^ NameError @env0:___deleteDoitGlobal___: aSymbol @env0:asString scope: scope

]

{ #category : 'Grail-Globals' }
PyDoitGlobals >> ___moduleAttrLoad___: aSymbol [
	"The global x as a read finds it when it has no slot: in the exec's globals,
	else a builtin, else NameError."

	^ (self @env0:___separateGlobals___) @env0:isNil
		ifTrue: [NameError @env0:___resolveDoitGlobal___: aSymbol scope: scope]
		ifFalse: [NameError @env0:___resolveDoitGlobalPastLocals___: aSymbol scope: scope]

]

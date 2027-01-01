Extension { #name : 'PyDoitNames' }

{ #category : 'Grail-Globals' }
PyDoitNames >> ___deleteGlobal___: aSymbol [
	"``del x''.  CPython's DELETE_NAME raises NameError whatever the mapping's
	__delitem__ raised."

	(declaredGlobals @env0:includes: aSymbol)
		ifTrue: [^ super ___deleteGlobal___: aSymbol].
	^ [locals __delitem__: aSymbol @env0:asString. self]
		@env0:on: Exception do: [:ex |
			(ex @env0:isKindOf: AlmostOutOfStackError) ifTrue: [ex @env0:pass].
			ex @env0:return: (NameError @env0:___signalUndefined___: aSymbol)]

]

{ #category : 'Grail-Globals' }
PyDoitNames >> ___moduleAttrLoad___: aSymbol [
	"A read of the name: the locals, the globals, the builtins.

	The globals are read as CPython's LOAD_NAME reads them, past a dict subclass's
	own __getitem__ and __missing__, which a function's LOAD_GLOBAL does call."

	| value name |
	(declaredGlobals @env0:includes: aSymbol)
		ifTrue: [^ super ___moduleAttrLoad___: aSymbol].
	name := aSymbol @env0:asString.
	value := self @env0:___localAt___: name.
	value @env0:== nil ifFalse: [^ value].
	locals @env0:== globals ifFalse: [
		value := self @env0:___globalsAt___: name.
		value @env0:== nil ifFalse: [^ value]].
	^ NameError @env0:___resolveBuiltinOrSignal___: name

]

{ #category : 'Grail-Globals' }
PyDoitNames >> ___starBind___: aName value: aValue [
	"One name of ``from m import *''.  CPython writes the locals, whatever the source
	declares ``global''."

	locals __setitem__: aName @env0:asString _: aValue

]

"A module made by hand -- types.ModuleType(name),
importlib.util.module_from_spec -- once it holds more names than the 255
dynamic instVars GemStone allows an object (#3711).

The names past the limit are in a holder (module >> ___storeNewGlobal___:put:),
and a class whose modules have one needs readers that look there.  An imported
module has a class of its own to put them on.  A module made by hand is an
instance of ``module'' itself, where they would make every global read in every
module a Smalltalk send.  So it becomes an instance of this class when it needs
the holder (___adopt___:).

Python sees no difference: type(m) is types.ModuleType (___pyMetaclass___).
"
Class {
	#name : 'PyManyNamesModule',
	#superclass : 'module',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Spilled Globals' }
PyManyNamesModule class >> ___adopt___: aModule [
	"Make aModule, an instance of ``module'' itself, an instance of this class.

	aModule is storing a global, so it is self on the active process's stack,
	where changeClassTo: refuses it.  A forked process makes the change, in a
	block whose self is this class -- as for ``self.__class__ = C'' in a method,
	where the reasons it is safe are given (Object class >>
	___pyObjectSetClassOf:to:).  done is signalled however the block ends."

	| failure done |
	done := Semaphore new.
	[[failure := [aModule changeClassTo: self. nil]
		on: Error do: [:ex | ex return: ex messageText]]
			ensure: [done signal]] fork.
	done wait.
	failure == nil ifFalse: [self error: failure asString]

]

{ #category : 'Grail-Singleton' }
PyManyNamesModule class >> ___standsForAModule___ [

	^ false

]

{ #category : 'Grail-Spilled Globals' }
PyManyNamesModule >> ___isBareModule___ [

	^ true

]

{ #category : 'Grail-Spilled Globals' }
PyManyNamesModule >> dynamicInstanceVariables [

	^ self ___storedGlobalNames___

]

{ #category : 'Grail-Spilled Globals' }
PyManyNamesModule >> dynamicInstVarAt: aSymbol [
	"A global, from the holder when the module's own instVars lack it."

	| v |
	v := super dynamicInstVarAt: aSymbol.
	v == nil ifFalse: [^ v].
	^ self ___spilledGlobalAt___: aSymbol

]

{ #category : 'Grail-Spilled Globals' }
PyManyNamesModule >> dynamicInstVarAt: aSymbol put: aValue [
	"The same store as module's.  That this class has one of its own keeps the
	stores in the module, as they are for an instance of ``module''
	(module >> ___globalStoreIsSessionLocal___)."

	^ super dynamicInstVarAt: aSymbol put: aValue

]

{ #category : 'Grail-Spilled Globals' }
PyManyNamesModule >> dynamicInstVarPairs [

	^ self ___storedGlobalPairs___

]

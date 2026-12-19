"A class body's ``global x'' / ``nonlocal x'' routes EVERY store of x (#2353):
a for target, an except-as name, an import, an unpack, a walrus, a with-as
name, a match capture, a del, a store in an if / try / loop body.  Each binds
the module global or the enclosing function's variable, never the class, and
the class body's later read reads it.  Grail honoured the declaration for the
plain assignment only.

tests/python/class_body_global_nonlocal_stores.py holds the checks -- every
form in a module-level class, a class in a class, a function-local class (and
one whose function binds the same names), a class in a class in a function,
a class in a method, a class in a method of a function-local class declaring
the function's names nonlocal (#2434), and the undeclared control -- and
agrees with CPython 3.14.  Its DIFFS lists the checks that disagree.

The fixture's Aug and Read rows declare nothing (#2431): a name the class body
binds is a local of the body, read with LOAD_NAME -- the class namespace, the
globals, the builtins.  ``x += v'' with no class binding yet read x as a CLASS
ATTRIBUTE and raised AttributeError, and a read of a name the body binds later
answered an enclosing function's local of that name.
"
Class {
	#name : 'ClassBodyGlobalNonlocalStoresTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'irModule',
		'irRegistrySnapshot'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
ClassBodyGlobalNonlocalStoresTestCase >> ___diffsOf___: aModule [
	^ (aModule @env1:___pyAttrLoad___: #'DIFFS') @env1:__repr__ @env0:asString

]

{ #category : 'Grail-Private' }
ClassBodyGlobalNonlocalStoresTestCase >> ___fixturePath___ [
	^ importlib grailDir , '/tests/python/class_body_global_nonlocal_stores.py'

]

{ #category : 'Grail-Private' }
ClassBodyGlobalNonlocalStoresTestCase >> ___irModule___ [
	"Forced rather than inherited: the IR arm routes these stores through code
	of its own (the method-local class helper's carried captures), so a
	flag-off run exercises none of it."

	irModule ifNotNil: [^ irModule].
	(importlib @env1:modules) removeKey: #'cbgns_ir' ifAbsent: [].
	self ___forgetCanonicalModule___: 'cbgns_ir'.
	irRegistrySnapshot ifNil: [
		irRegistrySnapshot := importlib ___canonicalRegistrySnapshot___].
	importlib ___irCodegenForce___: true.
	importlib ___irStatsReset___.
	irModule := importlib loadModuleFromPath: self ___fixturePath___ name: 'cbgns_ir'.
	^ irModule

]

{ #category : 'Grail-Setup' }
ClassBodyGlobalNonlocalStoresTestCase >> tearDown [
	importlib ___irCodegenEnabledInvalidate___.
	(importlib @env1:modules) removeKey: #'cbgns_ir' ifAbsent: [].
	(importlib @env1:modules) removeKey: #'class_body_global_nonlocal_stores' ifAbsent: [].
	irRegistrySnapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		irRegistrySnapshot := nil].
	self ___forgetCanonicalModule___: 'cbgns_ir'.
	irModule := nil

]

{ #category : 'Grail-Tests' }
ClassBodyGlobalNonlocalStoresTestCase >> testEveryStoreFormAgreesWithCPython [
	"Whichever arm the run is configured for."

	| fixture |
	(importlib @env1:modules) removeKey: #'class_body_global_nonlocal_stores' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: self ___fixturePath___
		name: 'class_body_global_nonlocal_stores'.
	self assert: (self ___diffsOf___: fixture) equals: '[]'

]

{ #category : 'Grail-Tests' }
ClassBodyGlobalNonlocalStoresTestCase >> testEveryStoreFormAgreesWithCPythonUnderIR [
	self assert: (self ___diffsOf___: self ___irModule___) equals: '[]'

]

{ #category : 'Grail-Tests' }
ClassBodyGlobalNonlocalStoresTestCase >> testTheIRArmActuallyCompiledTheFixture [
	"Correct answers prove nothing about the IR arm if it fell back to text."

	| stats |
	self ___irModule___.
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	stats := importlib ___irStats___.
	self assert: (stats at: #fallbacks) = 0
		description: 'IR fell back to text: ' , (stats at: #fallbacks) printString
			, ' (last error: ' , (stats at: #lastError) printString , ')'

]

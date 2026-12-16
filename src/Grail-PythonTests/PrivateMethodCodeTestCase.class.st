"A private method (``def __m`` in a class body) has a ``__code__`` (#2406):
tests/python/private_method_code.py, loaded on both codegen arms and compared
with CPython 3.14's answers, which the fixture records.

A class-body def's code object is in its class's ___methodCodeTable___, which
a method handle reads by its selector -- for ``def __m'' in ``class P'' the
mangled ``_P__m''.  The table was keyed by the name as written, so every
private method answered AttributeError.  See ClassDefAst >>
___codeTableKeyFor___:."
Class {
	#name : 'PrivateMethodCodeTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'irModule',
		'textModule',
		'registrySnapshot'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
PrivateMethodCodeTestCase >> ___expectedSummary___ [
	^ '7 checks, 0 disagreeing [], keys match: True'

]

{ #category : 'Grail-Private' }
PrivateMethodCodeTestCase >> ___fixturePath___ [
	^ importlib grailDir , '/tests/python/private_method_code.py'

]

{ #category : 'Grail-Private' }
PrivateMethodCodeTestCase >> ___irModule___ [
	irModule ifNotNil: [^ irModule].
	irModule := self ___load___: 'pmc_ir' ir: true.
	^ irModule

]

{ #category : 'Grail-Private' }
PrivateMethodCodeTestCase >> ___load___: aName ir: aBoolean [
	(importlib @env1:modules) removeKey: aName asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: aName.
	registrySnapshot ifNil: [
		registrySnapshot := importlib ___canonicalRegistrySnapshot___].
	importlib ___irCodegenForce___: aBoolean.
	importlib ___irStatsReset___.
	^ importlib loadModuleFromPath: self ___fixturePath___ name: aName

]

{ #category : 'Grail-Private' }
PrivateMethodCodeTestCase >> ___summaryOf___: aModule [
	^ (aModule @env1:___pyAttrLoad___: #'SUMMARY') asString

]

{ #category : 'Grail-Private' }
PrivateMethodCodeTestCase >> ___textModule___ [
	textModule ifNotNil: [^ textModule].
	textModule := self ___load___: 'pmc_text' ir: false.
	^ textModule

]

{ #category : 'Grail-Setup' }
PrivateMethodCodeTestCase >> tearDown [
	importlib ___irCodegenEnabledInvalidate___.
	(importlib @env1:modules) removeKey: #'pmc_ir' ifAbsent: [].
	(importlib @env1:modules) removeKey: #'pmc_text' ifAbsent: [].
	registrySnapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		registrySnapshot := nil].
	self ___forgetCanonicalModule___: 'pmc_ir'.
	self ___forgetCanonicalModule___: 'pmc_text'.
	irModule := nil.
	textModule := nil.
	super tearDown

]

{ #category : 'Grail-Tests' }
PrivateMethodCodeTestCase >> testEveryShapeAgreesWithCPythonOnTheTextArm [
	"The same checks with IR off."

	self
		assert: (self ___summaryOf___: self ___textModule___)
		equals: self ___expectedSummary___

]

{ #category : 'Grail-Tests' }
PrivateMethodCodeTestCase >> testEveryShapeAgreesWithCPythonUnderIR [
	"Plain, class, static and defaulted private methods; a class whose name has leading underscores, a nested and a function-local class; a private method using super(); a private property; and what inspect and functools read."

	self
		assert: (self ___summaryOf___: self ___irModule___)
		equals: self ___expectedSummary___

]

{ #category : 'Grail-Tests' }
PrivateMethodCodeTestCase >> testTheIRArmActuallyCompiledTheFixture [
	"Correct answers on the IR arm prove nothing about it if the module fell
	back to text."

	| stats |
	self ___irModule___.
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	stats := importlib ___irStats___.
	self assert: (stats at: #fallbacks) = 0
		description: 'IR fell back to text: ' , (stats at: #fallbacks) printString
			, ' (last error: ' , (stats at: #lastError) printString , ')'.
	self assert: (stats at: #compiled) > 0
		description: 'nothing was compiled through IR'

]

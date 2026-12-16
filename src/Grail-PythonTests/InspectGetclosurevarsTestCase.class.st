"inspect.getclosurevars (#2444): tests/python/inspect_getclosurevars.py,
loaded on both codegen arms and compared with CPython 3.14's answers, which
the fixture records.  Its ``globals'', ``builtins'' and ``unbound'' fields are
the fixture's KNOWN checks: a Grail code object has no co_names to find them
in."
Class {
	#name : 'InspectGetclosurevarsTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'irModule',
		'textModule',
		'registrySnapshot'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
InspectGetclosurevarsTestCase >> ___expectedSummary___ [
	^ '8 checks, 0 disagreeing [], keys match: True'

]

{ #category : 'Grail-Private' }
InspectGetclosurevarsTestCase >> ___fixturePath___ [
	^ importlib grailDir , '/tests/python/inspect_getclosurevars.py'

]

{ #category : 'Grail-Private' }
InspectGetclosurevarsTestCase >> ___irModule___ [
	irModule ifNotNil: [^ irModule].
	irModule := self ___load___: 'igcv_ir' ir: true.
	^ irModule

]

{ #category : 'Grail-Private' }
InspectGetclosurevarsTestCase >> ___load___: aName ir: aBoolean [
	(importlib @env1:modules) removeKey: aName asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: aName.
	registrySnapshot ifNil: [
		registrySnapshot := importlib ___canonicalRegistrySnapshot___].
	importlib ___irCodegenForce___: aBoolean.
	importlib ___irStatsReset___.
	^ importlib loadModuleFromPath: self ___fixturePath___ name: aName

]

{ #category : 'Grail-Private' }
InspectGetclosurevarsTestCase >> ___summaryOf___: aModule [
	^ (aModule @env1:___pyAttrLoad___: #'SUMMARY') asString

]

{ #category : 'Grail-Private' }
InspectGetclosurevarsTestCase >> ___textModule___ [
	textModule ifNotNil: [^ textModule].
	textModule := self ___load___: 'igcv_text' ir: false.
	^ textModule

]

{ #category : 'Grail-Setup' }
InspectGetclosurevarsTestCase >> tearDown [
	importlib ___irCodegenEnabledInvalidate___.
	(importlib @env1:modules) removeKey: #'igcv_ir' ifAbsent: [].
	(importlib @env1:modules) removeKey: #'igcv_text' ifAbsent: [].
	registrySnapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		registrySnapshot := nil].
	self ___forgetCanonicalModule___: 'igcv_ir'.
	self ___forgetCanonicalModule___: 'igcv_text'.
	irModule := nil.
	textModule := nil.
	super tearDown

]

{ #category : 'Grail-Tests' }
InspectGetclosurevarsTestCase >> testEveryShapeAgreesWithCPythonOnTheTextArm [
	"The same checks with IR off."

	self
		assert: (self ___summaryOf___: self ___textModule___)
		equals: self ___expectedSummary___

]

{ #category : 'Grail-Tests' }
InspectGetclosurevarsTestCase >> testEveryShapeAgreesWithCPythonUnderIR [
	"A method using super(), a bound method, a property setter, a closure over one and over several variables, a method closing over nothing, a builtin refused, and the field names."

	self
		assert: (self ___summaryOf___: self ___irModule___)
		equals: self ___expectedSummary___

]

{ #category : 'Grail-Tests' }
InspectGetclosurevarsTestCase >> testTheIRArmActuallyCompiledTheFixture [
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

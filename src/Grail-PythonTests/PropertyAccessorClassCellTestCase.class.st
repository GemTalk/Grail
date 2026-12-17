"Each property accessor reports its own class cell (#2445):
tests/python/property_accessor_class_cell.py, loaded on both codegen arms and
compared with CPython 3.14's answers, which the fixture records.

The defs that close over the class cell are recorded at compile time, and a
property's getter, setter and deleter are three defs with one name.  The record
held that name as well as each accessor's own selector, so the getter reported
the cell whichever accessor used it.  See CallAst class >>
___recordClassCellMethod___."
Class {
	#name : 'PropertyAccessorClassCellTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'irModule',
		'textModule',
		'registrySnapshot'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
PropertyAccessorClassCellTestCase >> ___expectedSummary___ [
	^ '10 checks, 0 disagreeing [], keys match: True'

]

{ #category : 'Grail-Private' }
PropertyAccessorClassCellTestCase >> ___fixturePath___ [
	^ importlib grailDir , '/tests/python/property_accessor_class_cell.py'

]

{ #category : 'Grail-Private' }
PropertyAccessorClassCellTestCase >> ___irModule___ [
	irModule ifNotNil: [^ irModule].
	irModule := self ___load___: 'pacc_ir' ir: true.
	^ irModule

]

{ #category : 'Grail-Private' }
PropertyAccessorClassCellTestCase >> ___load___: aName ir: aBoolean [
	(importlib @env1:modules) removeKey: aName asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: aName.
	registrySnapshot ifNil: [
		registrySnapshot := importlib ___canonicalRegistrySnapshot___].
	importlib ___irCodegenForce___: aBoolean.
	importlib ___irStatsReset___.
	^ importlib loadModuleFromPath: self ___fixturePath___ name: aName

]

{ #category : 'Grail-Private' }
PropertyAccessorClassCellTestCase >> ___summaryOf___: aModule [
	^ (aModule @env1:___pyAttrLoad___: #'SUMMARY') asString

]

{ #category : 'Grail-Private' }
PropertyAccessorClassCellTestCase >> ___textModule___ [
	textModule ifNotNil: [^ textModule].
	textModule := self ___load___: 'pacc_text' ir: false.
	^ textModule

]

{ #category : 'Grail-Setup' }
PropertyAccessorClassCellTestCase >> tearDown [
	importlib ___irCodegenEnabledInvalidate___.
	(importlib @env1:modules) removeKey: #'pacc_ir' ifAbsent: [].
	(importlib @env1:modules) removeKey: #'pacc_text' ifAbsent: [].
	registrySnapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		registrySnapshot := nil].
	self ___forgetCanonicalModule___: 'pacc_ir'.
	self ___forgetCanonicalModule___: 'pacc_text'.
	irModule := nil.
	textModule := nil.
	super tearDown

]

{ #category : 'Grail-Tests' }
PropertyAccessorClassCellTestCase >> testEveryShapeAgreesWithCPythonOnTheTextArm [
	"The same checks with IR off."

	self
		assert: (self ___summaryOf___: self ___textModule___)
		equals: self ___expectedSummary___

]

{ #category : 'Grail-Tests' }
PropertyAccessorClassCellTestCase >> testEveryShapeAgreesWithCPythonUnderIR [
	"The cell used by the setter only, the getter only, the deleter only, all three and none; through a nested function; on a private property; and the cells contents."

	self
		assert: (self ___summaryOf___: self ___irModule___)
		equals: self ___expectedSummary___

]

{ #category : 'Grail-Tests' }
PropertyAccessorClassCellTestCase >> testTheIRArmActuallyCompiledTheFixture [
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

"
Three things a class body does in CPython's order:

#2364: a class-body read of a @staticmethod / @classmethod def answers the
staticmethod / classmethod object, which the class then holds; ``f.attr = v''
after the body rebound ``f'' marks what ``f'' is then, not the def.
#2365: ``a, b = value'' evaluates value once and unpacks it as an iterable,
with CPython's length check.
#2330: the decorators of a @property def run at the def, in source order.

tests/python/class_body_def_reads_unpacks_and_property_order.py (self-running
against CPython 3.14) is loaded once per path; both must give CPython's
answers, and the IR load must build the classes through IR with no fallback.
"
Class {
	#name : 'ClassBodyDefReadsUnpacksAndPropertyOrderTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'irModule',
		'textModule',
		'irRegistrySnapshot'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
ClassBodyDefReadsUnpacksAndPropertyOrderTestCase >> ___fixturePath___ [
	^ importlib grailDir , '/tests/python/class_body_def_reads_unpacks_and_property_order.py'

]

{ #category : 'Grail-Private' }
ClassBodyDefReadsUnpacksAndPropertyOrderTestCase >> ___irModule___ [
	irModule ifNotNil: [^ irModule].
	(importlib @env1:modules) removeKey: #'cbdrupo_ir' ifAbsent: [].
	self ___forgetCanonicalModule___: 'cbdrupo_ir'.
	irRegistrySnapshot ifNil: [
		irRegistrySnapshot := importlib ___canonicalRegistrySnapshot___].
	importlib ___irCodegenForce___: true.
	importlib ___irStatsReset___.
	importlib ___irCensusReset___.
	importlib ___irCensusOn: true.
	[irModule := importlib loadModuleFromPath: self ___fixturePath___ name: 'cbdrupo_ir']
		ensure: [importlib ___irCensusOn: false].
	^ irModule

]

{ #category : 'Grail-Private' }
ClassBodyDefReadsUnpacksAndPropertyOrderTestCase >> ___mismatchesIn___: aModule [
	^ (aModule @env1:___pyAttrLoad___: #'mismatches')
		@env1:___pyCallValue___: #() kw: nil

]

{ #category : 'Grail-Private' }
ClassBodyDefReadsUnpacksAndPropertyOrderTestCase >> ___textModule___ [
	textModule ifNotNil: [^ textModule].
	(importlib @env1:modules) removeKey: #'cbdrupo_text' ifAbsent: [].
	self ___forgetCanonicalModule___: 'cbdrupo_text'.
	irRegistrySnapshot ifNil: [
		irRegistrySnapshot := importlib ___canonicalRegistrySnapshot___].
	importlib ___irCodegenForce___: false.
	textModule := importlib loadModuleFromPath: self ___fixturePath___ name: 'cbdrupo_text'.
	^ textModule

]

{ #category : 'Grail-Setup' }
ClassBodyDefReadsUnpacksAndPropertyOrderTestCase >> tearDown [
	importlib ___irCodegenEnabledInvalidate___.
	(importlib @env1:modules) removeKey: #'cbdrupo_ir' ifAbsent: [].
	(importlib @env1:modules) removeKey: #'cbdrupo_text' ifAbsent: [].
	irRegistrySnapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		irRegistrySnapshot := nil].
	self ___forgetCanonicalModule___: 'cbdrupo_ir'.
	self ___forgetCanonicalModule___: 'cbdrupo_text'.
	irModule := nil.
	textModule := nil

]

{ #category : 'Grail-Tests - class body order' }
ClassBodyDefReadsUnpacksAndPropertyOrderTestCase >> testEveryShapeAgreesWithCPythonOnTheTextPath [
	| bad |
	bad := self ___mismatchesIn___: self ___textModule___.
	self assert: (bad @env1:__len__) = 0
		description: 'class_body_def_reads_unpacks_and_property_order disagrees with CPython on the text path: '
			, (builtins @env1:instance @env1:repr: bad) asString

]

{ #category : 'Grail-Tests - class body order' }
ClassBodyDefReadsUnpacksAndPropertyOrderTestCase >> testEveryShapeAgreesWithCPythonUnderIR [
	| bad |
	bad := self ___mismatchesIn___: self ___irModule___.
	self assert: (bad @env1:__len__) = 0
		description: 'class_body_def_reads_unpacks_and_property_order disagrees with CPython under IR: '
			, (builtins @env1:instance @env1:repr: bad) asString

]

{ #category : 'Grail-Tests - class body order' }
ClassBodyDefReadsUnpacksAndPropertyOrderTestCase >> testTheIRArmBuildsTheClassesThroughIR [
	"Correct answers prove nothing if the classes were built as text: nothing
	fell back, and no class-body method of the fixture refused IR."

	| stats rows refused |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	self ___irModule___.
	stats := importlib ___irStats___.
	self assert: (stats at: #fallbacks) = 0
		description: 'IR fell back to text: ' , stats printString.
	rows := (importlib ___irCensus___ at: #byModule)
		at: 'cbdrupo_ir' ifAbsent: [KeyValueDictionary new].
	self assert: (rows at: #'cm:eligible' ifAbsent: [0]) > 0
		description: 'no method was built through IR: ' , rows printString.
	refused := rows keys select: [:k |
		(k beginsWith: 'cm:') and: [k asSymbol ~~ #'cm:eligible']].
	self assert: refused isEmpty
		description: 'refused IR: ' , rows printString

]

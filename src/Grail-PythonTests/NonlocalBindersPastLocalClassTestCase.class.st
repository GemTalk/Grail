"
#2332: in a method of a class defined inside a function, every binder of a
``nonlocal x'' -- def, class, for, with, except, a match capture, an unpack or
chained target -- binds the FUNCTION's x, through the class's setter cell, as
``x = v'' and an import already did.  Each wrote a bare ``x := ...'' instead,
which did not compile, so the method was a codegen-gap stub on both paths.
``except ... as x'' bound a stray temp, also in a plain nested function.

tests/python/nonlocal_binders_past_local_class.py (self-running against
CPython 3.14) is loaded once per path; both must give CPython's answers, and
the IR load must build the methods through IR with no fallback.
"
Class {
	#name : 'NonlocalBindersPastLocalClassTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'irModule',
		'textModule',
		'irRegistrySnapshot'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
NonlocalBindersPastLocalClassTestCase >> ___fixturePath___ [
	^ importlib grailDir , '/tests/python/nonlocal_binders_past_local_class.py'

]

{ #category : 'Grail-Private' }
NonlocalBindersPastLocalClassTestCase >> ___irModule___ [
	irModule ifNotNil: [^ irModule].
	(importlib @env1:modules) removeKey: #'nbplc_ir' ifAbsent: [].
	self ___forgetCanonicalModule___: 'nbplc_ir'.
	irRegistrySnapshot ifNil: [
		irRegistrySnapshot := importlib ___canonicalRegistrySnapshot___].
	importlib ___irCodegenForce___: true.
	importlib ___irStatsReset___.
	importlib ___irCensusReset___.
	importlib ___irCensusOn: true.
	[irModule := importlib loadModuleFromPath: self ___fixturePath___ name: 'nbplc_ir']
		ensure: [importlib ___irCensusOn: false].
	^ irModule

]

{ #category : 'Grail-Private' }
NonlocalBindersPastLocalClassTestCase >> ___mismatchesIn___: aModule [
	^ (aModule @env1:___pyAttrLoad___: #'mismatches')
		@env1:___pyCallValue___: #() kw: nil

]

{ #category : 'Grail-Private' }
NonlocalBindersPastLocalClassTestCase >> ___textModule___ [
	textModule ifNotNil: [^ textModule].
	(importlib @env1:modules) removeKey: #'nbplc_text' ifAbsent: [].
	self ___forgetCanonicalModule___: 'nbplc_text'.
	irRegistrySnapshot ifNil: [
		irRegistrySnapshot := importlib ___canonicalRegistrySnapshot___].
	importlib ___irCodegenForce___: false.
	textModule := importlib loadModuleFromPath: self ___fixturePath___ name: 'nbplc_text'.
	^ textModule

]

{ #category : 'Grail-Setup' }
NonlocalBindersPastLocalClassTestCase >> tearDown [
	importlib ___irCodegenEnabledInvalidate___.
	(importlib @env1:modules) removeKey: #'nbplc_ir' ifAbsent: [].
	(importlib @env1:modules) removeKey: #'nbplc_text' ifAbsent: [].
	irRegistrySnapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		irRegistrySnapshot := nil].
	self ___forgetCanonicalModule___: 'nbplc_ir'.
	self ___forgetCanonicalModule___: 'nbplc_text'.
	irModule := nil.
	textModule := nil

]

{ #category : 'Grail-Tests - binders of a nonlocal past a class' }
NonlocalBindersPastLocalClassTestCase >> testEveryShapeAgreesWithCPythonOnTheTextPath [
	| bad |
	bad := self ___mismatchesIn___: self ___textModule___.
	self assert: (bad @env1:__len__) = 0
		description: 'nonlocal_binders_past_local_class disagrees with CPython on the text path: '
			, (builtins @env1:instance @env1:repr: bad) asString

]

{ #category : 'Grail-Tests - binders of a nonlocal past a class' }
NonlocalBindersPastLocalClassTestCase >> testEveryShapeAgreesWithCPythonUnderIR [
	| bad |
	bad := self ___mismatchesIn___: self ___irModule___.
	self assert: (bad @env1:__len__) = 0
		description: 'nonlocal_binders_past_local_class disagrees with CPython under IR: '
			, (builtins @env1:instance @env1:repr: bad) asString

]

{ #category : 'Grail-Tests - binders of a nonlocal past a class' }
NonlocalBindersPastLocalClassTestCase >> testTheIRArmBuildsTheBindersThroughIR [
	"Correct answers prove nothing if the methods were built as text.  Nothing
	fell back, and the fixture's methods refuse IR for exactly two reasons,
	neither of them a binder's: a def whose decorator reads the def's own name
	(the pre-evaluated wrapper is written against a leaf, so it stays on text,
	as the module-scope one does), and the class two classes in
	(``past_two_classes''), which the helper does not carry."

	| stats rows refused |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	self ___irModule___.
	stats := importlib ___irStats___.
	self assert: (stats at: #fallbacks) = 0
		description: 'IR fell back to text: ' , stats printString.
	rows := (importlib ___irCensus___ at: #byModule)
		at: 'nbplc_ir' ifAbsent: [KeyValueDictionary new].
	self assert: (rows at: #'cm:eligible' ifAbsent: [0]) > 0
		description: 'no method was built through IR: ' , rows printString.
	refused := rows keys select: [:k |
		(k beginsWith: 'cm:')
			and: [(#(#'cm:eligible' #'cm:nestedDef:classCellTargetPreDecorated'
				#'cm:classDef:nonlocalNotCarried') includes: k asSymbol) not]].
	self assert: refused isEmpty
		description: 'refused IR: ' , rows printString.
	self assert: (rows at: #'cm:nestedDef:classCellTargetPreDecorated' ifAbsent: [0]) = 2
		description: rows printString.
	self assert: (rows at: #'cm:classDef:nonlocalNotCarried' ifAbsent: [0]) = 1
		description: rows printString

]

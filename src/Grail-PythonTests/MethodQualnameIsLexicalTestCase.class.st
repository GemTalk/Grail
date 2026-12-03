"A method's __qualname__ and __code__.co_qualname are LEXICAL (#2329, #2331):
tests/python/method_qualname_is_lexical.py, loaded on both codegen arms and
compared with CPython 3.14's answers, which the fixture records.

A method of a nested or function-local class had a short co_qualname
(``I.m'' for ``O.I.m''), and a method's __qualname__ followed its class's
CURRENT __qualname__, so ``__qualname__ = 'X''' in a class body renamed every
method in it.  See ClassDefAst >> emitMethodCodeTableOn:className: and
UnboundMethod >> __qualname__."
Class {
	#name : 'MethodQualnameIsLexicalTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'irModule',
		'textModule',
		'irRegistrySnapshot'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
MethodQualnameIsLexicalTestCase >> ___expectedSummary___ [
	^ '22 checks, 0 disagreeing [], keys match: True'

]

{ #category : 'Grail-Private' }
MethodQualnameIsLexicalTestCase >> ___fixturePath___ [
	^ importlib grailDir , '/tests/python/method_qualname_is_lexical.py'

]

{ #category : 'Grail-Private' }
MethodQualnameIsLexicalTestCase >> ___irModule___ [
	irModule ifNotNil: [^ irModule].
	(importlib @env1:modules) removeKey: #'mqil_ir' ifAbsent: [].
	self ___forgetCanonicalModule___: 'mqil_ir'.
	irRegistrySnapshot ifNil: [
		irRegistrySnapshot := importlib ___canonicalRegistrySnapshot___].
	importlib ___irCodegenForce___: true.
	importlib ___irStatsReset___.
	irModule := importlib loadModuleFromPath: self ___fixturePath___ name: 'mqil_ir'.
	^ irModule

]

{ #category : 'Grail-Private' }
MethodQualnameIsLexicalTestCase >> ___summaryOf___: aModule [
	^ (aModule @env1:___pyAttrLoad___: #'SUMMARY') asString

]

{ #category : 'Grail-Private' }
MethodQualnameIsLexicalTestCase >> ___textModule___ [
	textModule ifNotNil: [^ textModule].
	(importlib @env1:modules) removeKey: #'mqil_text' ifAbsent: [].
	self ___forgetCanonicalModule___: 'mqil_text'.
	irRegistrySnapshot ifNil: [
		irRegistrySnapshot := importlib ___canonicalRegistrySnapshot___].
	importlib ___irCodegenForce___: false.
	textModule := importlib loadModuleFromPath: self ___fixturePath___ name: 'mqil_text'.
	^ textModule

]

{ #category : 'Grail-Setup' }
MethodQualnameIsLexicalTestCase >> tearDown [
	importlib ___irCodegenEnabledInvalidate___.
	(importlib @env1:modules) removeKey: #'mqil_ir' ifAbsent: [].
	(importlib @env1:modules) removeKey: #'mqil_text' ifAbsent: [].
	irRegistrySnapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		irRegistrySnapshot := nil].
	self ___forgetCanonicalModule___: 'mqil_ir'.
	self ___forgetCanonicalModule___: 'mqil_text'.
	irModule := nil.
	textModule := nil.
	super tearDown

]

{ #category : 'Grail-Tests' }
MethodQualnameIsLexicalTestCase >> testEveryShapeAgreesWithCPythonOnTheTextArm [
	"The same checks with IR off: both defects were on both arms."

	self
		assert: (self ___summaryOf___: self ___textModule___)
		equals: self ___expectedSummary___

]

{ #category : 'Grail-Tests' }
MethodQualnameIsLexicalTestCase >> testEveryShapeAgreesWithCPythonUnderIR [
	"Nested, function-local, method-local and ``global'' classes; class and
	static methods, a property getter and __init__; a class renamed in its
	body and after it; reprs, inner defs and lambdas, a generator, the
	running frame, inheritance, assignment, functools.wraps, pickle and a
	dataclass's generated __init__."

	self
		assert: (self ___summaryOf___: self ___irModule___)
		equals: self ___expectedSummary___

]

{ #category : 'Grail-Tests' }
MethodQualnameIsLexicalTestCase >> testTheIRArmActuallyCompiledTheFixture [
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

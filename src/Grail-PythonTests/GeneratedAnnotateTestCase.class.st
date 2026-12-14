"The ``__annotate__'' function the compiler generates for a function, a class
and a module is CPython 3.14's: named ``__annotate__'' and qualified by its
owner, signature ``(format, /)'', and refusing FORWARDREF and STRING with
NotImplementedError (PyAnnotate class >> ___annotateFormat___:kw:name:).
annotationlib and functools.singledispatch still get those two formats, from
the stand-ins PyAnnotate class >> ___nativeFormatFor___:format: hands out.

tests/python/generated_annotate.py holds the checks with CPython's answers.
It is loaded under each codegen arm, because a nested def's annotate block
comes from FunctionDefAst >> ___emitIRAnnotateBlockOn___: under IR and from
emitAnnotateBlockOn: under text."
Class {
	#name : 'GeneratedAnnotateTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'registrySnapshot'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
GeneratedAnnotateTestCase >> ___summaryUnderIR___: aBoolean [
	"The fixture's SUMMARY, loaded cold with the IR arm forced on or off."

	| name fixture |
	name := aBoolean ifTrue: ['generated_annotate_ir'] ifFalse: ['generated_annotate_text'].
	(importlib @env1:modules) removeKey: name asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: name.
	registrySnapshot ifNil: [
		registrySnapshot := importlib ___canonicalRegistrySnapshot___].
	importlib ___irCodegenForce___: aBoolean.
	importlib ___irStatsReset___.
	fixture := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/generated_annotate.py'
		name: name.
	^ (fixture @env1:___pyAttrLoad___: #SUMMARY) asString

]

{ #category : 'Grail-Setup' }
GeneratedAnnotateTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	#('generated_annotate_ir' 'generated_annotate_text') do: [:name |
		(importlib @env1:modules) removeKey: name asSymbol ifAbsent: [].
		self ___forgetCanonicalModule___: name].
	registrySnapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		registrySnapshot := nil].
	super tearDown

]

{ #category : 'Grail-Tests' }
GeneratedAnnotateTestCase >> testOnlyAGeneratedFunctionIsAskedNatively [
	"The stand-ins go to a generated annotate function, for FORWARDREF and
	STRING only.  Any other callable, or any other format, is called with the
	format as given -- grail._annotate_native_format answers None -- so a
	hand-written __annotate__ sees exactly what CPython hands it."

	self
		assert: (self eval: 'import grail
def f(x: int): pass
def own(format): return {}
[grail._annotate_native_format(f.__annotate__, 1),
 grail._annotate_native_format(f.__annotate__, 2),
 grail._annotate_native_format(own, 3),
 grail._annotate_native_format(own, 4),
 grail._annotate_native_format(f.__annotate__, 3) is None,
 grail._annotate_native_format(f.__annotate__, 4) is None] == [None, None, None, None, False, False]')
		equals: true

]

{ #category : 'Grail-Tests' }
GeneratedAnnotateTestCase >> testTheFixtureAgreesWithCPythonUnderIR [
	"Every check in tests/python/generated_annotate.py, with the nested defs'
	annotate blocks built by the IR arm -- and the arm really built them."

	| stats |
	self
		assert: (self ___summaryUnderIR___: true)
		equals: '11 checks, 0 disagreeing [], keys match: True'.
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	stats := importlib ___irStats___.
	self assert: (stats at: #fallbacks) = 0
		description: 'IR fell back to text: ' , (stats at: #fallbacks) printString
			, ' (last error: ' , (stats at: #lastError) printString , ')'.
	self assert: (stats at: #compiled) > 0

]

{ #category : 'Grail-Tests' }
GeneratedAnnotateTestCase >> testTheFixtureAgreesWithCPythonUnderText [
	"The same checks with the text arm building every annotate block."

	self
		assert: (self ___summaryUnderIR___: false)
		equals: '11 checks, 0 disagreeing [], keys match: True'

]

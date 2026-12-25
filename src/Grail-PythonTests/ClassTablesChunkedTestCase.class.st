Class {
	#name : 'ClassTablesChunkedTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
ClassTablesChunkedTestCase >> ___holderOf___: aModule [
	^ aModule @env1:___pyAttrLoad___: #'Holder'

]

{ #category : 'Grail-Private' }
ClassTablesChunkedTestCase >> ___load___: aBudgetOrNil [
	"A fresh import of the fixture under aBudgetOrNil bytes a table literal,
	or the real budget when nil."

	(importlib @env1:modules) removeKey: #'ctc_chunked' ifAbsent: [].
	self ___forgetCanonicalModule___: 'ctc_chunked'.
	aBudgetOrNil isNil
		ifTrue: [SessionTemps current removeKey: #'___grailClassTableLiteralBudget___' ifAbsent: []]
		ifFalse: [SessionTemps current at: #'___grailClassTableLiteralBudget___' put: aBudgetOrNil].
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/class_tables_chunked.py'
		name: 'ctc_chunked'

]

{ #category : 'Grail-Private' }
ClassTablesChunkedTestCase >> ___splitTablesOf___: aClass [
	"The tables of aClass that were split into chunk accessors."

	^ #(#'___methodDocTable___' #'___methodCodeTable___' #'___methodSignatureTable___'
		#'___methodDefaultKeysTable___' #'___methodReceiverTable___'
		#'___methodAnnotationsTable___')
			select: [:sel |
				(aClass class
					whichClassIncludesSelector: ((sel copyFrom: 1 to: sel size - 3) , '_2___:') asSymbol
					environmentId: 1) notNil]

]

{ #category : 'Grail-Setup' }
ClassTablesChunkedTestCase >> tearDown [
	SessionTemps current removeKey: #'___grailClassTableLiteralBudget___' ifAbsent: [].
	(importlib @env1:modules) removeKey: #'ctc_chunked' ifAbsent: [].
	self ___forgetCanonicalModule___: 'ctc_chunked'

]

{ #category : 'Grail-Tests - class tables under the literal limit' }
ClassTablesChunkedTestCase >> testEveryTableReadsTheSameWhenSplit [
	"Lose or alter nothing: at a budget small enough to split every table,
	every method still has its docstring, code object, signature, defaults,
	receiver, annotations and type parameters, as CPython reports them.  A
	generic method's type parameters are no longer a table: it is the function
	its type-parameter scope returns, carrying its own.  An annotation that
	raises still reports its ``__annotate__'' frame at the annotation, which on
	the text arm reads a chunk accessor's marker and position map (#3134)."

	| mod split expected holder |
	mod := self ___load___: 300.
	holder := self ___holderOf___: mod.
	split := self ___splitTablesOf___: holder.
	"On the IR arm the annotations table is built through IR, with no literal
	to split (MethodAnnotationsTable): one IR method, read the same."
	expected := importlib ___irCodegenEnabled___ ifTrue: [5] ifFalse: [6].
	self assert: split size = expected
		description: 'a 300-byte budget split only ' , split printString
			, ', so the checks below would read single accessors and prove nothing'.
	importlib ___irCodegenEnabled___ ifTrue: [
		self assert: (BaseException ___isIRPythonMethod___:
				(holder class compiledMethodAt: #'___methodAnnotationsTable___' environmentId: 1))
			description: 'the annotations table is not an IR method'].
	self
		assert: (mod @env1:___pyAttrLoad___: #'SUMMARY') asString
		equals: '9 checks, 0 disagreeing'

]

{ #category : 'Grail-Tests - class tables under the literal limit' }
ClassTablesChunkedTestCase >> testTheFixtureAgreesWithCPythonAtTheRealBudget [
	"Includes the check that exec's a class whose docstring table alone is
	past the limit, which raised ``string literal too big'' before."

	| mod |
	mod := self ___load___: nil.
	self assert: (self ___splitTablesOf___: (self ___holderOf___: mod)) isEmpty
		description: 'the real budget split a class this small'.
	self
		assert: (mod @env1:___pyAttrLoad___: #'SUMMARY') asString
		equals: '9 checks, 0 disagreeing'

]

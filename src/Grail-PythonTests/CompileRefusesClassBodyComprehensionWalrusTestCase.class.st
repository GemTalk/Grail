"compile() refuses a walrus in a comprehension whose enclosing scope is a
class body, as exec() and import do (#2356).  CPython's symbol table refuses
it: the walrus would bind in the class namespace, which a comprehension cannot
write to.  Grail raised it only from code generation
(NamedExprAst >> ___checkNotInClassBodyComprehension___), which compile() never
reaches for a class body; the parser's validation pass now raises it
(PythonParser >> ___checkClassBodyComprehension___:), after the
comprehension's own PEP 572 rules, as CPython orders them.

The tests load tests/python/compile_refuses_a_class_body_comprehension_walrus.py
and compare every check -- message, line and column -- with CPython's answer on
the IR arm and on the text arm."
Class {
	#name : 'CompileRefusesClassBodyComprehensionWalrusTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
CompileRefusesClassBodyComprehensionWalrusTestCase >> ___disagreementsOf___: aModule [
	"The fixture's checks that disagree with CPython, as printable lines."

	| r expected keys bad |
	r := aModule @env1:___pyAttrLoad___: #'r'.
	expected := aModule @env1:___pyAttrLoad___: #'EXPECTED'.
	keys := aModule @env1:___pyAttrLoad___: #'KEYS'.
	bad := OrderedCollection new.
	self assert: (keys @env1:__len__) = 7
		description: 'the fixture lost its checks: ' , (keys @env1:__repr__) asString.
	1 to: (keys @env1:__len__) do: [:i |
		| k got want |
		k := (keys @env1:__getitem__: i - 1) @env0:asString.
		got := (r @env1:__getitem__: k) @env1:__repr__ @env0:asString.
		want := (expected @env1:__getitem__: k) @env1:__repr__ @env0:asString.
		got = want ifFalse: [bad add: k , ': ' , got , ' vs ' , want]].
	^ bad

]

{ #category : 'Grail-Helpers' }
CompileRefusesClassBodyComprehensionWalrusTestCase >> ___load___: irCodegen [
	"The fixture, freshly compiled on the IR arm (irCodegen true) or on the
	text arm."

	(importlib @env1:modules) removeKey: #'crcbcw' ifAbsent: [].
	self ___forgetCanonicalModule___: 'crcbcw'.
	importlib ___irCodegenForce___: irCodegen.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/compile_refuses_a_class_body_comprehension_walrus.py'
		name: 'crcbcw'

]

{ #category : 'Grail-Setup' }
CompileRefusesClassBodyComprehensionWalrusTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irStatsReset___.
	(importlib @env1:modules) removeKey: #'crcbcw' ifAbsent: [].
	self ___forgetCanonicalModule___: 'crcbcw'.
	super tearDown

]

{ #category : 'Grail-Tests' }
CompileRefusesClassBodyComprehensionWalrusTestCase >> testTheFixtureAgreesWithCPythonUnderIR [
	"Every check on the IR arm, with nothing falling back to text."

	| bad stats |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	bad := self ___disagreementsOf___: (self ___load___: true).
	stats := importlib ___irStats___.
	self assert: bad isEmpty
		description: 'class-body comprehension walruses disagreeing with CPython under IR: '
			, bad asArray printString.
	self assert: (stats at: #fallbacks) = 0
		description: 'IR fell back to text: ' , (stats at: #lastError) printString

]

{ #category : 'Grail-Tests' }
CompileRefusesClassBodyComprehensionWalrusTestCase >> testTheTextArmAgreesWithCPython [
	"Every check with IR codegen off (GRAIL_IR_CODEGEN=0's arm)."

	| bad |
	bad := self ___disagreementsOf___: (self ___load___: false).
	self assert: bad isEmpty
		description: 'class-body comprehension walruses disagreeing with CPython on the text arm: '
			, bad asArray printString

]

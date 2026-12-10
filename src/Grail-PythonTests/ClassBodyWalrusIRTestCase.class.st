"A walrus in a class body, built through the IR class helper (plan P4.4f).

PEP 572 binds the target in the CLASS namespace, beside the attribute it may
sit in: ``x = (y := 5) + 1'' leaves C.y == 5, and nothing in the enclosing
function or module.  The text arm has always built it (AbstractNode >>
emitNameStoreOn:target:rhs:); the IR class helper refused every such class
instead -- ``classDef:walrus'' made a method-local class's def compile from
text, and ``msr:class:walrus'' left a module-level class statement on text.
NamedExprAst >> ___emitIRClassBodyStoreOf___:in:on: now writes the text's
stores in IR.

The tests load tests/python/class_body_walrus_ir.py, 49 checks of module-level
and method-local classes (the body, its statements, defaults, decorators, the
class header, ``global'' / ``nonlocal'', nested classes, locals(), the
SyntaxErrors), and compare every check with CPython's answer on the text arm
(GRAIL_IR_CODEGEN=0, here its force) and on the IR arm, where nothing in the
fixture may refuse its walrus or fall back."
Class {
	#name : 'ClassBodyWalrusIRTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'census',
		'registrySnapshot'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
ClassBodyWalrusIRTestCase >> ___disagreementsOf___: aModule [
	"The fixture's checks that disagree with CPython, as printable lines."

	| r expected keys bad |
	r := aModule @env1:___pyAttrLoad___: #'r'.
	expected := aModule @env1:___pyAttrLoad___: #'EXPECTED'.
	keys := aModule @env1:___pyAttrLoad___: #'KEYS'.
	bad := OrderedCollection new.
	(keys @env1:__len__) = 49 ifFalse: [
		bad add: 'KEYS has ' , (keys @env1:__len__) printString , ' entries, not 49'].
	1 to: (keys @env1:__len__) do: [:i |
		| k got want |
		k := keys @env1:__getitem__: i - 1.
		got := (r @env1:__getitem__: k) @env1:__repr__ @env0:asString.
		want := (expected @env1:__getitem__: k) @env1:__repr__ @env0:asString.
		got = want ifFalse: [bad add: k @env0:asString , ': ' , got , ' vs ' , want]].
	^ bad

]

{ #category : 'Grail-Helpers' }
ClassBodyWalrusIRTestCase >> ___load___: useIR [
	"The fixture, freshly compiled on the IR arm (useIR true, with the census
	on) or on the text arm."

	| m |
	(importlib @env1:modules) removeKey: #'cbwir' ifAbsent: [].
	self ___forgetCanonicalModule___: 'cbwir'.
	registrySnapshot ifNil: [
		registrySnapshot := importlib ___canonicalRegistrySnapshot___].
	importlib ___irCodegenForce___: useIR.
	importlib ___irStatsReset___.
	importlib ___irCensusReset___.
	importlib ___irCensusOn: useIR.
	[m := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/class_body_walrus_ir.py'
		name: 'cbwir']
		ensure: [importlib ___irCensusOn: false].
	census := importlib ___irCensus___ at: #counts.
	^ m

]

{ #category : 'Grail-Setup' }
ClassBodyWalrusIRTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irStatsReset___.
	importlib ___irCensusReset___.
	(importlib @env1:modules) removeKey: #'cbwir' ifAbsent: [].
	registrySnapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		registrySnapshot := nil].
	self ___forgetCanonicalModule___: 'cbwir'.
	super tearDown

]

{ #category : 'Grail-Tests' }
ClassBodyWalrusIRTestCase >> testNoClassRefusesForItsWalrus [
	"On the IR arm nothing fell back, no def is refused for a class statement
	in it (``classDef:...'') and no module statement is left on text
	(``msr:...''): every class in the fixture is built by an IR helper,
	module-level and method-local alike.  ``mc:body:walrus'' is a SHAPE row of
	the module-class census, not a refusal, and must still count the
	module-level classes whose body binds a walrus."

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___load___: true.
	self assert: ((importlib ___irStats___) at: #fallbacks) = 0
		description: 'IR fell back to text: ' , ((importlib ___irStats___) at: #lastError) printString.
	census keysDo: [:k |
		((k asString beginsWith: 'classDef:')
			or: [(k asString beginsWith: 'msr:')
			or: [k asString includesString: 'classDef:walrus']])
				ifTrue: [self assert: false description: 'a class statement stayed on text: '
					, census printString]].
	self assert: (census at: #'mc:body:walrus' otherwise: 0) >= 20
		description: 'census: ' , census printString

]

{ #category : 'Grail-Tests' }
ClassBodyWalrusIRTestCase >> testTheFixtureAgreesWithCPythonOnText [
	"Every check on the text arm (GRAIL_IR_CODEGEN=0)."

	| bad |
	bad := self ___disagreementsOf___: (self ___load___: false).
	self assert: bad isEmpty
		description: 'class-body walruses disagreeing with CPython on text: '
			, bad asArray printString

]

{ #category : 'Grail-Tests' }
ClassBodyWalrusIRTestCase >> testTheFixtureAgreesWithCPythonUnderIR [
	"Every check on the IR arm, every class built by an IR helper."

	| bad |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	bad := self ___disagreementsOf___: (self ___load___: true).
	self assert: bad isEmpty
		description: 'class-body walruses disagreeing with CPython under IR: '
			, bad asArray printString

]

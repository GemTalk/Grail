"The class-body namespace in IR (plan P3.3, first step): a method-local
class whose attribute values, defaults and bare constants are ordinary
expressions has its helper built through IR, and every name in those
expressions is read through the class-body read the text writes too
(NameAst >> ___emitClassBodyValueWith___:).

The fixture tests load tests/python/class_body_namespace_ir.py and compare
every check with CPython's answer, on the IR arm and on the text arm, and
check that the helpers really were built through IR.  The refusal test pins
the census rows the shapes left to later steps keep."
Class {
	#name : 'ClassBodyNamespaceIRTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'module',
		'census'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
ClassBodyNamespaceIRTestCase >> ___classes___: aSource [
	"Every ClassDefAst of aSource, parsed and linked (``setParent: nil'', as
	the import path does), by name."

	| tree out |
	tree := PythonParser parse: aSource.
	tree setParent: nil.
	out := KeyValueDictionary new.
	tree ___anyDescendantSatisfies___: [:n |
		(n isKindOf: ClassDefAst) ifTrue: [out at: n name asString put: n].
		false].
	^ out

]

{ #category : 'Grail-Helpers' }
ClassBodyNamespaceIRTestCase >> ___disagreementsOf___: aModule [
	"The fixture's checks that disagree with CPython, as printable lines."

	| r expected bad |
	r := aModule @env1:___pyAttrLoad___: #'r'.
	expected := aModule @env1:___pyAttrLoad___: #'EXPECTED'.
	bad := OrderedCollection new.
	#('annotations' 'body_frame' 'chained' 'defaults' 'descriptors'
	  'enclosing_reads' 'error_frames' 'namespace_reads' 'not_yet_bound'
	  'unbound_free') do: [:k |
		| got want |
		got := (r @env1:__getitem__: k) @env1:__repr__ @env0:asString.
		want := (expected @env1:__getitem__: k) @env1:__repr__ @env0:asString.
		got = want ifFalse: [bad add: k , ': ' , got , ' vs ' , want]].
	^ bad

]

{ #category : 'Grail-Helpers' }
ClassBodyNamespaceIRTestCase >> ___fixtureModule___ [
	"tests/python/class_body_namespace_ir.py, compiled on the IR arm with the
	class helper built through IR and the census on."

	module ifNotNil: [^ module].
	module := self ___load___: true.
	^ module

]

{ #category : 'Grail-Helpers' }
ClassBodyNamespaceIRTestCase >> ___helpersOf___: aClass [
	"aClass's method-local class helpers, env 1: selector -> method."

	| out |
	out := KeyValueDictionary new.
	(aClass methodDictForEnv: 1) ifNotNil: [:md |
		md keysAndValuesDo: [:sel :meth |
			(sel beginsWith: '___irClassDef_') ifTrue: [out at: sel put: meth]]].
	^ out

]

{ #category : 'Grail-Helpers' }
ClassBodyNamespaceIRTestCase >> ___load___: irCodegen [
	"The fixture, freshly compiled with the census on, on the IR arm
	(irCodegen true) or on the text arm."

	| m |
	(importlib @env1:modules) removeKey: #'cbn_ir' ifAbsent: [].
	self ___forgetCanonicalModule___: 'cbn_ir'.
	importlib ___irCodegenForce___: irCodegen.
	importlib ___irStatsReset___.
	importlib ___irCensusReset___.
	importlib ___irCensusOn: true.
	[m := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/class_body_namespace_ir.py'
		name: 'cbn_ir']
		ensure: [importlib ___irCensusOn: false].
	census := importlib ___irCensus___ at: #counts.
	^ m

]

{ #category : 'Grail-Setup' }
ClassBodyNamespaceIRTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irStatsReset___.
	importlib ___irCensusReset___.
	(importlib @env1:modules) removeKey: #'cbn_ir' ifAbsent: [].
	self ___forgetCanonicalModule___: 'cbn_ir'.
	super tearDown

]

{ #category : 'Grail-Tests' }
ClassBodyNamespaceIRTestCase >> testTheFixtureAgreesWithCPython [
	"Every check of class_body_namespace_ir.py, on the IR arm with the
	helpers built through IR: class-body reads of prior attributes, sibling
	defs, builtins, module and enclosing names, defaults, descriptors, the
	class-body frame and an error raised in the body."

	| bad |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	bad := self ___disagreementsOf___: self ___fixtureModule___.
	self assert: bad isEmpty
		description: 'class-body values disagreeing with CPython under IR: '
			, bad asArray printString

]

{ #category : 'Grail-Tests' }
ClassBodyNamespaceIRTestCase >> testTheHelpersWereBuiltThroughIR [
	"Correct answers prove nothing if the helpers were compiled from text, so
	check the methods themselves: every helper of the fixture carries the IR
	marker, nothing fell back, and the census counts no text helper."

	| m helpers stats |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	m := self ___fixtureModule___.
	stats := importlib ___irStats___.
	self assert: (stats at: #fallbacks) = 0
		description: 'IR fell back to text: ' , (stats at: #lastError) printString.
	helpers := self ___helpersOf___: m class.
	self assert: helpers size >= 10
		description: 'expected the fixture''s helpers on its module class, found '
			, helpers keys asArray printString.
	helpers keysAndValuesDo: [:sel :meth |
		self assert: (BaseException ___isIRPythonMethod___: meth)
			description: sel , ' was compiled from text'].
	self assert: (census at: #'th:irHelper' otherwise: 0) >= 10
		description: 'census: ' , census printString.
	self assert: (census at: #'th:helper' otherwise: 0) = 0
		description: 'a helper of the fixture was compiled from text: ' , census printString

]

{ #category : 'Grail-Tests' }
ClassBodyNamespaceIRTestCase >> testTheRefusalsAreCensusRows [
	"The shapes the IR helper cannot build refuse the class's def, each under a
	census row of its own (``classDef:irHelper:<reason>''); the shapes it
	builds answer nil."

	| classes expect bad |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	classes := self ___classes___: 'G = 1
def mf(): pass
def f(p):
    class Values:
        a = G + p
        b = a * 2
        c = d = [a, b]
        ln = len
        ...
        def m(self, k=a, j=mf) -> int: return k
    class Lam:
        a = lambda: 1
    class Comp:
        a = [x for x in (1, 2)]
    class Walrus:
        a = (n := 1)
    class Sibling:
        def g(): return 1
        a = g()
    class Frame:
        a = locals()
    class FrameLam:
        a = lambda: locals()
    class FrameDir:
        a = dir()
    class Cell:
        a = __class__
    class CellLam:
        a = lambda: __class__
    class Ann:
        x: G = 1
        y: list[int]
        __slots__ = (''z'',)
    class AnnLam:
        x: (lambda: 1) = 1
    class AnnTarget:
        p.x: int = 1
    class Deco:
        @staticmethod
        def s(): pass
        @mf
        def t(self): pass
        @G.real
        def u(self): pass
    class DecoLam:
        @(lambda fn: fn)
        def s(self): pass
    class DecoCell:
        @mf(__class__)
        def s(self): pass
    class Expr:
        print(1)
    class Target:
        p.x = 1
    class Renamed:
        __renamed__ = {''a'': ''b''}
    class Default:
        def m(self, k=lambda: 1): pass
    return Values
'.
	expect := {
		'Values' -> nil.
		'Lam' -> nil.
		'Comp' -> nil.
		'Walrus' -> nil.	"built since plan P4.4f"
		'Sibling' -> nil.
		'Frame' -> nil.
		'FrameLam' -> nil.
		'FrameDir' -> nil.
		'Cell' -> nil.
		'CellLam' -> nil.
		'Ann' -> nil.
		'AnnLam' -> nil.
		'AnnTarget' -> nil.
		'Deco' -> nil.
		'DecoLam' -> nil.
		'DecoCell' -> nil.
		'Expr' -> nil.
		'Target' -> nil.
		'Renamed' -> nil.
		'Default' -> nil }.
	bad := OrderedCollection new.
	expect do: [:assoc |
		| got |
		got := (classes at: assoc key) ___irClassHelperReason___: #('p') asSet.
		got = assoc value ifFalse: [
			bad add: assoc key , ': ' , got printString , ' expected ' , assoc value printString]].
	self assert: bad isEmpty description: bad asArray printString

]

{ #category : 'Grail-Tests' }
ClassBodyNamespaceIRTestCase >> testTheTextArmAgreesWithCPython [
	"Every check with IR codegen off (GRAIL_IR_CODEGEN=0's arm), where the
	class is built inline in its enclosing def's text.  Every check but
	``body_frame'' and ``error_frames'': the class body has no frame of its
	own there, so sys._getframe sees the enclosing def where CPython (and the
	IR helper) see the class body, and a traceback has no class-body entry
	(as the fixture's docstring records).  Until plan P3.7c this ran on the
	IR arm with the method-local class helpers compiled from text
	(GRAIL_IR_CLASS_HELPER=0), which that step deleted; that helper had its
	``error_frames'' entry, being a method of its own."

	| bad |
	bad := (self ___disagreementsOf___: (self ___load___: false))
		reject: [:line | (line beginsWith: 'body_frame:') or: [line beginsWith: 'error_frames:']].
	self assert: bad isEmpty
		description: 'class-body values disagreeing with CPython on the text arm: '
			, bad asArray printString

]

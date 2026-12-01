"What a class body's locals() lists, and a bare-name decorator bound through
it (#2323, #2324, #2352).  CPython's class body runs into a dict, so its
locals() lists every name bound so far in the order the body bound it.  Grail
keeps that order as the body runs (object >> ___classBodyBindingOrder___),
which is what lists a name bound in a ``try'', ``for'' or ``except'' or
through an earlier locals(), and what drops a deleted one; a bare decorator in
such a body asks the class first (FunctionDefAst >>
___emitClassBodyDecoratorProbe___:with:read:).

The tests load tests/python/class_body_locals_order.py and compare every check
with CPython's answer on the IR arm, where nothing may fall back to text, and
on the text arm."
Class {
	#name : 'ClassBodyLocalsOrderTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
ClassBodyLocalsOrderTestCase >> ___disagreementsOf___: aModule [
	"The fixture's checks that disagree with CPython, as printable lines."

	| r expected keys bad |
	r := aModule @env1:___pyAttrLoad___: #'r'.
	expected := aModule @env1:___pyAttrLoad___: #'EXPECTED'.
	keys := aModule @env1:___pyAttrLoad___: #'KEYS'.
	bad := OrderedCollection new.
	self assert: (keys @env1:__len__) >= 25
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
ClassBodyLocalsOrderTestCase >> ___load___: irCodegen [
	"The fixture, freshly compiled on the IR arm (irCodegen true) or on the
	text arm."

	(importlib @env1:modules) removeKey: #'cbl_order' ifAbsent: [].
	self ___forgetCanonicalModule___: 'cbl_order'.
	importlib ___irCodegenForce___: irCodegen.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/class_body_locals_order.py'
		name: 'cbl_order'

]

{ #category : 'Grail-Setup' }
ClassBodyLocalsOrderTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irStatsReset___.
	(importlib @env1:modules) removeKey: #'cbl_order' ifAbsent: [].
	self ___forgetCanonicalModule___: 'cbl_order'.
	super tearDown

]

{ #category : 'Grail-Tests' }
ClassBodyLocalsOrderTestCase >> testTheFixtureAgreesWithCPythonUnderIR [
	"Every check on the IR arm, with nothing falling back to text: the issues'
	repros, the binding order of every binding form, deletes, values, and
	enum, dataclass and metaclass bodies."

	| bad stats |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	bad := self ___disagreementsOf___: (self ___load___: true).
	stats := importlib ___irStats___.
	self assert: bad isEmpty
		description: 'class-body locals() disagreeing with CPython under IR: '
			, bad asArray printString.
	self assert: (stats at: #fallbacks) = 0
		description: 'IR fell back to text: ' , (stats at: #lastError) printString

]

{ #category : 'Grail-Tests' }
ClassBodyLocalsOrderTestCase >> testTheTextArmAgreesWithCPython [
	"Every check with IR codegen off (GRAIL_IR_CODEGEN=0's arm)."

	| bad |
	bad := self ___disagreementsOf___: (self ___load___: false).
	self assert: bad isEmpty
		description: 'class-body locals() disagreeing with CPython on the text arm: '
			, bad asArray printString

]

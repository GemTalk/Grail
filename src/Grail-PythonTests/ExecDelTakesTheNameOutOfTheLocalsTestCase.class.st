"A ``del'' in exec()'d source takes the name out of the locals mapping
(#2367): through the mapping's own __delitem__ (PyDoitNames), which for a class
body's namespace (ClassBodyLocals) unbinds the class attribute.

The tests load tests/python/exec_del_takes_the_name_out_of_the_locals.py and
compare every check with CPython's answer on the IR arm and on the text arm."
Class {
	#name : 'ExecDelTakesTheNameOutOfTheLocalsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
ExecDelTakesTheNameOutOfTheLocalsTestCase >> ___disagreementsOf___: aModule [
	"The fixture's checks that disagree with CPython, as printable lines."

	| r expected keys bad |
	r := aModule @env1:___pyAttrLoad___: #'r'.
	expected := aModule @env1:___pyAttrLoad___: #'EXPECTED'.
	keys := aModule @env1:___pyAttrLoad___: #'KEYS'.
	bad := OrderedCollection new.
	self assert: (keys @env1:__len__) = 4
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
ExecDelTakesTheNameOutOfTheLocalsTestCase >> ___load___: irCodegen [
	"The fixture, freshly compiled on the IR arm (irCodegen true) or on the
	text arm."

	(importlib @env1:modules) removeKey: #'edtnol' ifAbsent: [].
	self ___forgetCanonicalModule___: 'edtnol'.
	importlib ___irCodegenForce___: irCodegen.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/exec_del_takes_the_name_out_of_the_locals.py'
		name: 'edtnol'

]

{ #category : 'Grail-Setup' }
ExecDelTakesTheNameOutOfTheLocalsTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irStatsReset___.
	(importlib @env1:modules) removeKey: #'edtnol' ifAbsent: [].
	self ___forgetCanonicalModule___: 'edtnol'.
	super tearDown

]

{ #category : 'Grail-Tests' }
ExecDelTakesTheNameOutOfTheLocalsTestCase >> testTheFixtureAgreesWithCPythonUnderIR [
	"Every check on the IR arm, with nothing falling back to text."

	| bad stats |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	bad := self ___disagreementsOf___: (self ___load___: true).
	stats := importlib ___irStats___.
	self assert: bad isEmpty
		description: 'exec() deletes disagreeing with CPython under IR: '
			, bad asArray printString.
	self assert: (stats at: #fallbacks) = 0
		description: 'IR fell back to text: ' , (stats at: #lastError) printString

]

{ #category : 'Grail-Tests' }
ExecDelTakesTheNameOutOfTheLocalsTestCase >> testTheTextArmAgreesWithCPython [
	"Every check with IR codegen off (GRAIL_IR_CODEGEN=0's arm)."

	| bad |
	bad := self ___disagreementsOf___: (self ___load___: false).
	self assert: bad isEmpty
		description: 'exec() deletes disagreeing with CPython on the text arm: '
			, bad asArray printString

]

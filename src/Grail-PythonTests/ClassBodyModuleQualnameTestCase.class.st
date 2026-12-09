"A class body's implicit ``__module__'', ``__qualname__'' and
``__firstlineno__'' bindings (#2346, #2354).  CPython's class body binds them
before its first statement, so the body can read, rebind and delete them, and
type.__new__ puts back a ``__module__'' the body deleted.  Grail stored them
from outside the body: a read raised NameError, and ``del __module__'' left the
class with no __module__.

The tests load tests/python/class_body_module_qualname.py and compare every
check with CPython's answer on the IR arm (method-local classes built by the
IR helper) and on the text arm, and check that the IR arm built its helpers
through IR with no fallback."
Class {
	#name : 'ClassBodyModuleQualnameTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
ClassBodyModuleQualnameTestCase >> ___disagreementsOf___: aModule [
	"The fixture's checks that disagree with CPython, as printable lines."

	| r expected bad |
	r := aModule @env1:___pyAttrLoad___: #'r'.
	expected := aModule @env1:___pyAttrLoad___: #'EXPECTED'.
	bad := OrderedCollection new.
	self ___keys___ do: [:k |
		| got want |
		got := (r @env1:__getitem__: k) @env1:__repr__ @env0:asString.
		want := (expected @env1:__getitem__: k) @env1:__repr__ @env0:asString.
		got = want ifFalse: [bad add: k , ': ' , got , ' vs ' , want]].
	^ bad

]

{ #category : 'Grail-Helpers' }
ClassBodyModuleQualnameTestCase >> ___helpersOf___: aClass [
	"aClass's class-statement helpers, env 1: selector -> method."

	| out |
	out := KeyValueDictionary new.
	(aClass methodDictForEnv: 1) ifNotNil: [:md |
		md keysAndValuesDo: [:sel :meth |
			(sel beginsWith: '___irClassDef_') ifTrue: [out at: sel put: meth]]].
	^ out

]

{ #category : 'Grail-Helpers' }
ClassBodyModuleQualnameTestCase >> ___keys___ [

	^ #('comprehension_l' 'comprehension_m' 'decorator_l' 'del_except_as_l' 'del_except_as_m'
		'del_for_m' 'del_if_m' 'del_l' 'del_m' 'del_qualname_l' 'del_qualname_m' 'del_read_l'
		'del_rebind_l' 'del_try_l' 'del_twice_l' 'dir_l' 'dir_m' 'exec_l' 'firstlineno_m'
		'global_shadow' 'in_body_if_m' 'in_for_m' 'in_if_l' 'in_if_m' 'in_try_m'
		'lambda_default_l' 'lambda_default_m'
		'locals_l' 'locals_m' 'meta_ns_l' 'method_m' 'nested_l' 'nested_m' 'prepare_l'
		'prepare_m' 'read_l' 'read_m' 'rebind_l' 'rebind_m')

]

{ #category : 'Grail-Helpers' }
ClassBodyModuleQualnameTestCase >> ___load___: irCodegen [
	"The fixture, freshly compiled: on the IR arm (irCodegen true), its
	method-local class helpers built through IR, or on the text arm."

	(importlib @env1:modules) removeKey: #'cbmq' ifAbsent: [].
	self ___forgetCanonicalModule___: 'cbmq'.
	importlib ___irCodegenForce___: irCodegen.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/class_body_module_qualname.py'
		name: 'cbmq'

]

{ #category : 'Grail-Setup' }
ClassBodyModuleQualnameTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irStatsReset___.
	(importlib @env1:modules) removeKey: #'cbmq' ifAbsent: [].
	self ___forgetCanonicalModule___: 'cbmq'.
	super tearDown

]

{ #category : 'Grail-Tests' }
ClassBodyModuleQualnameTestCase >> testTheFixtureAgreesWithCPython [
	"Every check on the IR arm, the method-local classes built by IR helpers,
	and nothing fell back to text."

	| bad stats helpers |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	bad := self ___disagreementsOf___: (self ___load___: true).
	self assert: bad isEmpty
		description: 'class-body __module__/__qualname__ disagreeing with CPython under IR: '
			, bad asArray printString.
	stats := importlib ___irStats___.
	self assert: (stats at: #fallbacks) = 0
		description: 'IR fell back to text: ' , (stats at: #lastError) printString.
	helpers := self ___helpersOf___:
		((importlib @env1:modules) @env1:__getitem__: 'cbmq') class.
	self assert: helpers size >= 15
		description: 'expected the helpers on the module class, found '
			, helpers keys asArray printString.
	helpers keysAndValuesDo: [:sel :meth |
		self assert: (BaseException ___isIRPythonMethod___: meth)
			description: sel , ' was compiled from text'].
	"The classes in a module-level if, try and for are built by IR class
	helpers of their own too (P4.4c), so their body reads go through IR."
	helpers := helpers keys asArray collect: [:sel |
		BaseException ___classBodyHelperClassNameFor___: sel].
	#('InIfM' 'InTryM' 'InForM' 'DelForM' 'DelIfM') do: [:n |
		self assert: (helpers includes: n) description: n , ' has no IR class helper']

]

{ #category : 'Grail-Tests' }
ClassBodyModuleQualnameTestCase >> testTheTextArmAgreesWithCPython [
	"Every check with IR codegen off (GRAIL_IR_CODEGEN=0's arm), where a
	method-local class is built inline in its enclosing method's text."

	| bad |
	bad := self ___disagreementsOf___: (self ___load___: false).
	self assert: bad isEmpty
		description: 'class-body __module__/__qualname__ disagreeing with CPython on the text arm: '
			, bad asArray printString

]

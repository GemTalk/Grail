"A class-body name called ``self'' (#2363), ``self.m()'' through a lambda's or
nested def's own ``self'' parameter (#2366), and a bare class-body decorator on
a def the class body builds as a value (#2350).  The first two took any name
spelled ``self'' for the Smalltalk receiver -- the module instance in a
module-level class body -- and the third read the decorator in the module
scope.

The tests load tests/python/class_body_self_and_decorators.py and compare every
check with CPython's answer on the IR arm (method-local classes built by the IR
helper) and on the text arm, check that the IR arm built its helpers through IR with no fallback, and
that a real method's ``self.m()'' still takes the class self-send fast path
while a nested ``self'' parameter's does not."
Class {
	#name : 'ClassBodySelfAndDecoratorsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
ClassBodySelfAndDecoratorsTestCase >> ___disagreementsOf___: aModule [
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
ClassBodySelfAndDecoratorsTestCase >> ___helpersOf___: aClass [
	"aClass's class-statement helpers, env 1: selector -> method."

	| out |
	out := KeyValueDictionary new.
	(aClass methodDictForEnv: 1) ifNotNil: [:md |
		md keysAndValuesDo: [:sel :meth |
			(sel beginsWith: '___irClassDef_') ifTrue: [out at: sel put: meth]]].
	^ out

]

{ #category : 'Grail-Helpers' }
ClassBodySelfAndDecoratorsTestCase >> ___keys___ [

	^ #('deco_blocks_l' 'deco_blocks_m' 'deco_chain_m' 'deco_enclosing_l' 'deco_late_l'
		'deco_late_m' 'deco_not_taken_l' 'deco_not_taken_m' 'deco_shadow_m' 'lambda_self_l' 'lambda_self_m'
		'nested_self_m' 'real_method_m' 'self_aug_nested_l' 'self_blocks_l' 'self_blocks_m'
		'self_bound_l' 'self_bound_m' 'self_global_lambda_m' 'self_global_m' 'self_param_l'
		'self_receiver_l' 'self_receiver_other_l' 'self_unbound_l' 'value_def_self_l'
		'value_def_self_m')

]

{ #category : 'Grail-Helpers' }
ClassBodySelfAndDecoratorsTestCase >> ___load___: irCodegen [
	"The fixture, freshly compiled: on the IR arm (irCodegen true), its
	method-local class helpers built through IR, or on the text arm."

	(importlib @env1:modules) removeKey: #'cbsad' ifAbsent: [].
	self ___forgetCanonicalModule___: 'cbsad'.
	importlib ___irCodegenForce___: irCodegen.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/class_body_self_and_decorators.py'
		name: 'cbsad'

]

{ #category : 'Grail-Helpers' }
ClassBodySelfAndDecoratorsTestCase >> ___selfSendsIn___: aModule arm: aString [
	"A real method's ``self.hi()'' and ``self.add(2, 3)'' are the class
	self-send fast path's direct sends, as is a closure's over the receiver; a
	nested def's or lambda's own ``self'' parameter is no receiver, so neither
	sends ``hi'' (#2366)."

	| real |
	real := self ___sendsOf___: #'real' in: aModule.
	self assert: ((real includes: #'hi') and: [real includes: #'add:_:'])
		description: aString , ': Nested>>real lost the self-send fast path: '
			, real asSortedCollection asArray printString.
	self assert: ((self ___sendsOf___: #'closure' in: aModule) includes: #'hi')
		description: aString , ': a closure over the receiver lost the self-send fast path'.
	"Only with GRAIL_DIRECT_CALLS off does the selector pool tell the two
	apart.  With it on, ``self.hi()'' on the nested parameter compiles to the
	direct send ``_self hi'' -- a ``hi'' in the pool, sent to the right object --
	so the pool cannot see which receiver it goes to.  What #2366 broke is the
	ANSWER, and nested_self_m checks that against CPython on both arms.  The
	flag is on by default, so testANestedSelfIsNoReceiverWithDirectCallsOff is
	what runs this part."
	importlib ___directCallsEnabled___ ifTrue: [^ self].
	#(#'by_def' #'by_lambda') do: [:sel |
		self deny: ((self ___sendsOf___: sel in: aModule) includes: #'hi')
			description: aString , ': Nested>>' , sel , ' self-sends through a nested self parameter']

]

{ #category : 'Grail-Helpers' }
ClassBodySelfAndDecoratorsTestCase >> ___sendsOf___: aSelector in: aModule [
	"The selectors class Nested's method aSelector sends, env 1."

	| cls meth |
	cls := aModule @env1:___pyAttrLoad___: #'Nested'.
	meth := cls compiledMethodAt: aSelector environmentId: 1 otherwise: nil.
	self assert: meth notNil description: 'Nested has no method ' , aSelector printString.
	^ meth _selectorPool

]

{ #category : 'Grail-Setup' }
ClassBodySelfAndDecoratorsTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	importlib ___directCallsInvalidate___.
	importlib ___irStatsReset___.
	(importlib @env1:modules) removeKey: #'cbsad' ifAbsent: [].
	self ___forgetCanonicalModule___: 'cbsad'.
	super tearDown

]

{ #category : 'Grail-Tests' }
ClassBodySelfAndDecoratorsTestCase >> testANestedSelfIsNoReceiverWithDirectCallsOff [
	"The selector-pool half of ___selfSendsIn___:arm:, which only a flag-off
	compile can show: GRAIL_DIRECT_CALLS is on by default, and with it on
	``self.hi()'' on a nested def's own ``self'' is a correct ``hi'' send."

	| mod |
	importlib ___directCallsForce___: false.
	mod := self ___load___: importlib ___irCodegenSupported___.
	self assert: (self ___disagreementsOf___: mod) isEmpty
		description: 'checks disagreeing with CPython with GRAIL_DIRECT_CALLS off'.
	self ___selfSendsIn___: mod arm: 'direct calls off'

]

{ #category : 'Grail-Tests' }
ClassBodySelfAndDecoratorsTestCase >> testTheFixtureAgreesWithCPython [
	"Every check on the IR arm, the method-local classes built by IR helpers,
	nothing fell back to text, and the self-send fast path is where it was."

	| bad stats mod helpers |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	mod := self ___load___: true.
	bad := self ___disagreementsOf___: mod.
	self assert: bad isEmpty
		description: 'checks disagreeing with CPython under IR: ' , bad asArray printString.
	stats := importlib ___irStats___.
	self assert: (stats at: #fallbacks) = 0
		description: 'IR fell back to text: ' , (stats at: #lastError) printString.
	helpers := self ___helpersOf___: mod class.
	(self ___helpersOf___: (mod @env1:___pyAttrLoad___: #'Receiver')) keysAndValuesDo: [:k :v |
		helpers at: k put: v].
	self assert: helpers size >= 13
		description: 'expected the method-local class helpers, found '
			, helpers keys asArray printString.
	helpers keysAndValuesDo: [:sel :meth |
		self assert: (BaseException ___isIRPythonMethod___: meth)
			description: sel , ' was compiled from text'].
	self ___selfSendsIn___: mod arm: 'IR'

]

{ #category : 'Grail-Tests' }
ClassBodySelfAndDecoratorsTestCase >> testTheTextArmAgreesWithCPython [
	"Every check with IR codegen off (GRAIL_IR_CODEGEN=0's arm), where a
	method-local class is built inline in its enclosing method's text."

	| mod bad |
	mod := self ___load___: false.
	bad := self ___disagreementsOf___: mod.
	self assert: bad isEmpty
		description: 'checks disagreeing with CPython on the text arm: '
			, bad asArray printString.
	self ___selfSendsIn___: mod arm: 'text'

]

"The frame-reading shapes of a class body (plan P3.7b): ``dir()'' and
``globals()'' in the body, ``locals()'' / ``vars()'' / ``dir()'' in a
comprehension of it, a walrus or ``yield'' in a lambda of it, ``super'' as a
value or as a class an enclosing def or the module binds, and ``__class__'' /
``__classdict__'' in a default, a decorator, an annotation, an ``if'' or a
loop.

The tests load tests/python/class_body_frame_reading_ir.py, whose every check
holds the class at module level and inside a def, and compare it with
CPython's answers on the IR arm with the method-local class helpers built
through IR, with them built from text, and on the text arm.  The last test
checks that the IR backend built every helper: these shapes were the last to
keep a method-local class on the text helper (plan P3.7)."
Class {
	#name : 'ClassBodyFrameReadingIRTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'census'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
ClassBodyFrameReadingIRTestCase >> ___assertAgrees___: aModule arm: aString [

	| bad |
	bad := self ___disagreementsOf___: aModule.
	self assert: (bad @env1:__len__) = 0
		description: 'class-body frame reads disagreeing with CPython ' , aString , ': '
			, (bad @env1:__repr__) asString

]

{ #category : 'Grail-Helpers' }
ClassBodyFrameReadingIRTestCase >> ___disagreementsOf___: aModule [
	"The fixture's own list of checks that disagree with CPython."

	^ (aModule @env1:___pyAttrLoad___: #'disagreements') @env1:value: { } value: nil

]

{ #category : 'Grail-Helpers' }
ClassBodyFrameReadingIRTestCase >> ___load___: irCodegen helperThroughIR: helperIR [
	"The fixture, freshly compiled with the census on: on the IR arm (irCodegen
	true) with its method-local class helpers built through IR or from text,
	or on the text arm."

	| m |
	(importlib @env1:modules) removeKey: #'cbfr_ir' ifAbsent: [].
	self ___forgetCanonicalModule___: 'cbfr_ir'.
	importlib ___irCodegenForce___: irCodegen.
	importlib ___irClassHelperIRForce___: helperIR.
	importlib ___irStatsReset___.
	importlib ___irCensusReset___.
	importlib ___irCensusOn: true.
	[m := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/class_body_frame_reading_ir.py'
		name: 'cbfr_ir']
		ensure: [importlib ___irCensusOn: false].
	census := importlib ___irCensus___ at: #counts.
	^ m

]

{ #category : 'Grail-Setup' }
ClassBodyFrameReadingIRTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irStatsReset___.
	importlib ___irCensusReset___.
	(importlib @env1:modules) removeKey: #'cbfr_ir' ifAbsent: [].
	self ___forgetCanonicalModule___: 'cbfr_ir'.
	super tearDown

]

{ #category : 'Grail-Tests' }
ClassBodyFrameReadingIRTestCase >> testTheFixtureAgreesWithCPython [
	"Every check on the IR arm, the method-local class helpers built through IR."

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___assertAgrees___: (self ___load___: true helperThroughIR: true)
		arm: 'under IR'

]

{ #category : 'Grail-Tests' }
ClassBodyFrameReadingIRTestCase >> testTheHelpersWereBuiltThroughIR [
	"Every method-local class in the fixture is built through the IR helper --
	before plan P3.7b each one was compiled from text -- nothing fell back, and
	no class statement refused its def."

	| stats |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___load___: true helperThroughIR: true.
	stats := importlib ___irStats___.
	self assert: (stats at: #fallbacks) = 0
		description: 'IR fell back to text: ' , (stats at: #lastError) printString.
	self assert: (census at: #'th:irHelper' otherwise: 0) >= 90
		description: 'census: ' , census printString.
	self assert: (census at: #'th:helper' otherwise: 0) = 0
		description: 'text helpers: ' , census printString.
	census keysDo: [:k |
		self deny: (k asString includesString: 'classDef:')
			description: 'a class statement refused its def: ' , census printString]

]

{ #category : 'Grail-Tests' }
ClassBodyFrameReadingIRTestCase >> testTheTextArmAgreesWithCPython [
	"Every check with IR codegen off (GRAIL_IR_CODEGEN=0's arm)."

	self ___assertAgrees___: (self ___load___: false helperThroughIR: true)
		arm: 'on the text arm'

]

{ #category : 'Grail-Tests' }
ClassBodyFrameReadingIRTestCase >> testTheTextHelperAgreesWithCPython [
	"Every check on the IR arm with the method-local class helpers compiled
	from text (GRAIL_IR_CLASS_HELPER=0's arm)."

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___assertAgrees___: (self ___load___: true helperThroughIR: false)
		arm: 'with the text class helper'

]

"A def that contains a class statement runs on any receiver.

The class statement is a helper method of the def's own class
(``___irClassDef_<n>_<C>___''), which the def used to SEND to its receiver.  On
a receiver that is no instance of that class -- ``setattr(C, 'm', A.m)'',
``A.m(other)'', a class ``type()'' or ``dataclass(slots=True)'' built from A's
namespace -- the send found nothing, an uncatchable MessageNotUnderstood, or
found a helper of another module that shares its offset and name.  The def holds
the helper and performs it now (PyMethodIRBuilder >>
___irPerformingHelpers___:do:).

The tests load tests/python/class_statement_any_receiver.py and compare every
check with CPython's answer on the IR arm and on the text arm, which builds the
class inline, and check that no method of the fixture's sends a helper."
Class {
	#name : 'ClassStatementAnyReceiverTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
ClassStatementAnyReceiverTestCase >> ___disagreementsOf___: aModule [
	"The fixture's checks that disagree with CPython, each ``name: got vs
	wanted''."

	| bad |
	self assert: ((aModule @env1:___pyAttrLoad___: #'r') @env1:__len__) equals: 26.
	bad := (aModule @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	^ (1 to: bad size) collect: [:i | (bad at: i) asString]

]

{ #category : 'Grail-Helpers' }
ClassStatementAnyReceiverTestCase >> ___forget___ [
	"The fixture and the two modules it writes and imports."

	#(#'csar' #'csar_twin_x' #'csar_twin_y') do: [:n |
		(importlib @env1:modules) removeKey: n ifAbsent: [].
		self ___forgetCanonicalModule___: n asString]

]

{ #category : 'Grail-Helpers' }
ClassStatementAnyReceiverTestCase >> ___load___: irCodegen [
	"The fixture, freshly compiled on the IR arm (irCodegen true) or the text
	arm."

	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/class_statement_any_receiver.py'
		name: 'csar'

]

{ #category : 'Grail-Setup' }
ClassStatementAnyReceiverTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irStatsReset___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
ClassStatementAnyReceiverTestCase >> testTheFixtureAgreesWithCPython [
	"Every check on the IR arm, with nothing fallen back to text."

	| mod bad stats |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	mod := self ___load___: true.
	bad := self ___disagreementsOf___: mod.
	self assert: bad isEmpty description: 'under IR: ' , bad printString.
	stats := importlib ___irStats___.
	self assert: (stats at: #fallbacks) = 0
		description: 'IR fell back to text: ' , (stats at: #lastError) printString

]

{ #category : 'Grail-Tests' }
ClassStatementAnyReceiverTestCase >> testTheMethodHoldsItsHelperAndDoesNotSendIt [
	"A's class statements are helpers on A, built through IR; the method that
	runs one has it among its literals and no helper's selector among its
	sends -- in its blocks either, where a nested def's class statement is."

	| mod cls md isHelper defs |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	mod := self ___load___: true.
	cls := mod @env1:___pyAttrLoad___: #'A'.
	isHelper := [:sel | (BaseException ___classBodyHelperClassNameFor___: sel) notNil].
	md := cls methodDictForEnv: 1.
	self assert: (md keys select: isHelper) size >= 20
		description: 'the fixture''s class statements were not built as helpers'.
	defs := #(#'none' #'one:' #'two:_:' #'five:_:_:_:_:' #'in_a_def' #'captures:' #'decorated'
		#'in_finally').
	defs do: [:sel |
		| meth todo sends literals |
		meth := cls compiledMethodAt: sel environmentId: 1 otherwise: nil.
		self assert: meth notNil description: 'A has no method ' , sel printString.
		sends := IdentitySet new.
		literals := OrderedCollection new.
		todo := OrderedCollection with: meth.
		[todo isEmpty] whileFalse: [
			| m |
			m := todo removeFirst.
			sends addAll: m _selectorPool.
			literals addAll: m literals.
			m blockLiterals do: [:blk | todo add: blk method]].
		self assert: (sends select: isHelper) isEmpty
			description: sel , ' sends ' , (sends select: isHelper) asArray printString.
		self assert: (literals anySatisfy: [:lit |
				(lit isKindOf: GsNMethod) and: [isHelper value: lit selector]])
			description: sel , ' does not hold its helper']

]

{ #category : 'Grail-Tests' }
ClassStatementAnyReceiverTestCase >> testTheTextArmAgreesWithCPython [
	"Every check with IR codegen off (GRAIL_IR_CODEGEN=0's arm), but for the
	tracebacks: the text builds a method-local class inline, so a traceback has
	no frame for its body (ClassBodyTracebackTestCase >>
	testTheTextPathStillHasNoClassBodyFrame)."

	| bad |
	bad := (self ___disagreementsOf___: (self ___load___: false))
		reject: [:each | each beginsWith: 'traceback_'].
	self assert: bad isEmpty description: 'on the text arm: ' , bad printString

]

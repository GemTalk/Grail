"
P4.6a of the IR-only codegen plan, decision D2: a class body that defines one
name twice -- two defs compiling to one selector -- emits only the LAST source
carrying a selector some def registered for an IR build.  When that source is
the registered def's own method it is installed through IR; when it is a
keyword companion it compiles from text; the earlier registrations are released
at once (ClassDefAst >> ___emitClassBodySource___:key:at:last:classSide:emitter:).

Before, the FIRST source found the registration the last def had overwritten,
emitted that def's IR install with the first source as its literal, and the
second source then compiled from text over it: the right method in the end, but
built from text, and an IR build thrown away.

The fixture, tests/python/class_redefined_defs.py, holds each first/last
combination (registered then registered, registered then a text companion, a
text companion then registered) on both sides, at module level and in a
method-local class.  These tests check that each method in its IR_METHODS
carries a def id and was built from the LAST def, that the companions in
TEXT_METHODS were compiled from text, that every IR install ran exactly once
per method (nothing was installed only to be replaced), that a method-local
class's overwritten registrations left the memo, and that both arms give
CPython's values.
"
Class {
	#name : 'RedefinedClassDefsIRTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'registrySnapshot'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
RedefinedClassDefsIRTestCase >> ___disagreementsIn___: aModule [
	"Every EXPECTED key whose recorded value differs, as readable strings."

	| bad expected r |
	bad := OrderedCollection new.
	expected := aModule @env1:___pyAttrLoad___: #'EXPECTED'.
	r := aModule @env1:___pyAttrLoad___: #'r'.
	#('instance' 'companion_last' 'property' 'classmethod' 'classmethod_companion_last'
	  'staticmethod' 'method_local' 'method_local_again' 'method_local_companion_last') do: [:k |
		| got want |
		got := (r @env1:__getitem__: k) @env0:asString.
		want := (expected @env1:__getitem__: k) @env0:asString.
		got = want ifFalse: [bad add: k , ': ' , got , ' vs ' , want]].
	^ bad

]

{ #category : 'Grail-Private' }
RedefinedClassDefsIRTestCase >> ___irMethodCountOf___: aClass [
	"How many IR-built class-body methods aClass has, both sides (helpers aside)."

	| n |
	n := 0.
	{ aClass. aClass class } do: [:c |
		(c methodDictForEnv: 1) keysAndValuesDo: [:sel :meth |
			((importlib ___irDefIdOf___: meth) notNil
				and: [(BaseException ___classBodyHelperClassNameFor___: sel) isNil])
					ifTrue: [n := n + 1]]].
	^ n

]

{ #category : 'Grail-Private' }
RedefinedClassDefsIRTestCase >> ___load___: aModuleName ir: irBoolean [
	| mods |
	mods := importlib @env1:modules.
	mods removeKey: aModuleName asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: aModuleName.
	registrySnapshot ifNil: [registrySnapshot := importlib ___canonicalRegistrySnapshot___].
	importlib ___irCodegenForce___: irBoolean.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/class_redefined_defs.py'
		name: aModuleName

]

{ #category : 'Grail-Private' }
RedefinedClassDefsIRTestCase >> ___methodsNamed___: aListName in: aModule [
	"{ label. method or nil. marker or nil } for each entry of the fixture's
	list aListName -- (class, side, selector[, marker]); side 'c' is the
	metaclass."

	| out |
	out := OrderedCollection new.
	(aModule @env1:___pyAttrLoad___: aListName asSymbol) do: [:t |
		| clsName side sel cls marker |
		clsName := (t @env1:__getitem__: 0) @env0:asString.
		side := (t @env1:__getitem__: 1) @env0:asString.
		sel := (t @env1:__getitem__: 2) @env0:asString.
		marker := (t @env1:__len__) > 3
			ifTrue: [(t @env1:__getitem__: 3) @env0:asString]
			ifFalse: [nil].
		cls := aModule @env1:___pyAttrLoad___: clsName asSymbol.
		side = 'c' ifTrue: [cls := cls class].
		out add: { clsName , (side = 'c' ifTrue: [' class>>'] ifFalse: ['>>']) , sel.
		  cls compiledMethodAt: sel asSymbol environmentId: 1 otherwise: nil.
		  marker }].
	^ out

]

{ #category : 'Grail-Private' }
RedefinedClassDefsIRTestCase >> ___moduleNames___ [
	^ #('class_redefined_defs_ir' 'class_redefined_defs_text')

]

{ #category : 'Grail-Setup' }
RedefinedClassDefsIRTestCase >> tearDown [
	importlib ___irCodegenEnabledInvalidate___.
	self ___moduleNames___ do: [:n |
		(importlib @env1:modules) removeKey: n asSymbol ifAbsent: []].
	registrySnapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		registrySnapshot := nil].
	self ___moduleNames___ do: [:n | self ___forgetCanonicalModule___: n].
	super tearDown

]

{ #category : 'Grail-Tests' }
RedefinedClassDefsIRTestCase >> testEachIRInstallRanOncePerMethod [
	"Nothing is installed through IR only to be replaced.  The module-level
	class R's IR installs ran from deferred registrations, one per IR method it
	ends with; the method-local class L was built three times (the module's
	own ``make_local('a')'' and two more calls), each time one memo install
	per IR method.  Before D2 a redefined def's first source ran an IR install
	that its second source's text compile then replaced, so R counted more
	installs than IR methods.  No install fell back or was refused."

	| mod installs |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___: 'class_redefined_defs_ir' ir: true.
	installs := importlib ___irStats___ at: #installs.
	self assert: (installs at: 'deferred' otherwise: 0)
		equals: (self ___irMethodCountOf___: (mod @env1:___pyAttrLoad___: #'R')).
	self assert: (installs at: 'memo' otherwise: 0)
		equals: 3 * (self ___irMethodCountOf___: (mod @env1:___pyAttrLoad___: #'L')).
	installs keysDo: [:k |
		self assert: (#('deferred' 'memo') includes: k)
			description: 'an install ran as ' , k , ': ' , installs printString]

]

{ #category : 'Grail-Tests' }
RedefinedClassDefsIRTestCase >> testOverwrittenMemoRegistrationsAreReleased [
	"A method-local class's defs are built when the enclosing def is emitted,
	and memoized by id.  A redefined def's earlier build is never installed, so
	its memo entry is released when the later def registers: L's ``f'' and
	class-side ``c'' each leave exactly one entry, the last def's."

	| mod prefix counts |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___: 'class_redefined_defs_ir' ir: true.
	prefix := 'class_redefined_defs_ir|'.
	counts := Dictionary new.
	importlib ___irSharedMethodTable___ keysDo: [:id |
		| parts |
		parts := id asString subStrings: '|'.
		((id asString indexOfSubCollection: prefix) = 1 and: [parts size = 5]) ifTrue: [
			counts at: (parts at: 4) , '|' , (parts at: 5)
				put: (counts at: (parts at: 4) , '|' , (parts at: 5) ifAbsent: [0]) + 1]].
	#('f|i' 'spam|i' 'class>>c|c' 'class>>s|c' 'class>>_k:kw:|c' '_h:kw:|i') do: [:k |
		self assert: (counts at: k ifAbsent: [0]) equals: 1].
	"g: the first def's ``_g:kw:'' was released too: the last source with that
	selector is the second def's keyword companion, compiled from text."
	self assert: (counts at: '_g:kw:|i' ifAbsent: [0]) equals: 0

]

{ #category : 'Grail-Tests' }
RedefinedClassDefsIRTestCase >> testTheLastDefIsInstalledThroughIR [
	"Each method in IR_METHODS carries a def id and was built from the LAST
	def of its selector: an IR method's source is its def's Python text, which
	holds the marker only the last def returns.  The companions in
	TEXT_METHODS, the last sources of their selectors, are text."

	| mod missing wrong text stats |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___: 'class_redefined_defs_ir' ir: true.
	stats := importlib ___irStats___.
	missing := OrderedCollection new.
	wrong := OrderedCollection new.
	text := OrderedCollection new.
	(self ___methodsNamed___: 'IR_METHODS' in: mod) do: [:each |
		(each at: 2) isNil
			ifTrue: [missing add: (each at: 1)]
			ifFalse: [
				(importlib ___irDefIdOf___: (each at: 2)) isNil
					ifTrue: [wrong add: (each at: 1) , ' compiled from text']
					ifFalse: [
						((each at: 2) sourceString indexOfSubCollection: (each at: 3)) = 0
							ifTrue: [wrong add: (each at: 1) , ' built from an earlier def']]]].
	(self ___methodsNamed___: 'TEXT_METHODS' in: mod) do: [:each |
		(each at: 2) isNil
			ifTrue: [missing add: (each at: 1)]
			ifFalse: [(importlib ___irDefIdOf___: (each at: 2)) isNil
				ifFalse: [text add: (each at: 1)]]].
	self assert: missing isEmpty description: 'no such method: ' , missing asArray printString.
	self assert: wrong isEmpty description: wrong asArray printString.
	self assert: text isEmpty description: 'built through IR: ' , text asArray printString.
	self assert: (stats at: #fallbacks) = 0
		description: 'IR fell back to text: ' , (stats at: #lastError) printString

]

{ #category : 'Grail-Tests' }
RedefinedClassDefsIRTestCase >> testValuesAgreeWithCPythonOnTheTextPath [
	| bad |
	bad := self ___disagreementsIn___: (self ___load___: 'class_redefined_defs_text' ir: false).
	self assert: bad isEmpty description: bad asArray printString

]

{ #category : 'Grail-Tests' }
RedefinedClassDefsIRTestCase >> testValuesAgreeWithCPythonUnderIR [
	| bad |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	bad := self ___disagreementsIn___: (self ___load___: 'class_redefined_defs_ir' ir: true).
	self assert: bad isEmpty description: bad asArray printString

]

"
P4.6c of the IR-only codegen plan: a method-local, nested or PEP 695 class's
IR defs install DIRECTLY, by def id and check value, with no source literal
(ClassDefAst >> emitIRDirectInstallOn:...), as a module-scope class's have
since P4.6b.

Such a class's defs are built when the def ENCLOSING the class is built, and
memoized by id for the session (importlib ___irSharedMethodTable___): the
class statement runs on every call of that def and installs the memoized
builds on the new class (``memo'').  A session that did not compile the
module -- a committed one, warm-bound, called again -- has no memo; until
P4.6c every install there compiled the statement's text literal, on every
call.  Now the first install rebuilds the enclosing top-level statement from
the module's source (importlib ___irRebuildMemoIdsFor___:..., design §2.4),
which makes the memo again for every class below it (``rebuilt''), and the
later ones find the memo.  These tests forget the memo in-session to stand
for that later session; tests/scripts/runDirectInstallTest.gs session 3 does
it across a commit.

The fixture is tests/python/method_local_class_rebuild.py, copied to this
checkout's tmp directory so a test can change it.
"
Class {
	#name : 'MethodLocalClassRebuildTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'registrySnapshot',
		'path',
		'savedTotals'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
MethodLocalClassRebuildTestCase >> ___call___: aName of: aModule with: args [
	^ (aModule @env1:___pyAttrLoad___: aName asSymbol) @env1:value: args value: nil

]

{ #category : 'Grail-Private' }
MethodLocalClassRebuildTestCase >> ___disagreementsIn___: aModule [
	^ ((self ___call___: 'disagreements' of: aModule with: #()) @env1:__repr__) asString

]

{ #category : 'Grail-Private' }
MethodLocalClassRebuildTestCase >> ___forgetMemo___ [
	"What a later session starts with: no memo, no cached builder."

	SessionTemps current removeKey: #'___grailIRSharedMethods___' ifAbsent: [].
	importlib ___irBuilderCacheReset___.
	importlib ___irStatsReset___

]

{ #category : 'Grail-Private' }
MethodLocalClassRebuildTestCase >> ___idsOf___: aClass [
	"selector -> def id, for every IR-built class-body method of aClass on
	both sides (``class>>'' before a class-side selector)."

	| out |
	out := Dictionary new.
	{ aClass. aClass class } do: [:c |
		(c methodDictForEnv: 1) keysAndValuesDo: [:sel :meth |
			(importlib ___irDefIdOf___: meth) ifNotNil: [:id |
				(BaseException ___classBodyHelperClassNameFor___: sel) isNil ifTrue: [
					out at: (c isMeta ifTrue: ['class>>'] ifFalse: ['']) , sel put: id]]]].
	^ out

]

{ #category : 'Grail-Private' }
MethodLocalClassRebuildTestCase >> ___load___: irBoolean [
	"A fresh import of a private copy of the fixture."

	| src |
	path := self tmp: 'method_local_class_rebuild_copy.py'.
	src := (GsFile openReadOnServer: importlib grailDir , '/tests/python/method_local_class_rebuild.py') contents.
	(GsFile openWriteOnServer: path) nextPutAll: src; close.
	SessionTemps current removeKey: #'GrailSourceHashNow' ifAbsent: [].
	(importlib @env1:modules) removeKey: self ___moduleName___ asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: self ___moduleName___.
	registrySnapshot ifNil: [registrySnapshot := importlib ___canonicalRegistrySnapshot___].
	importlib ___irCodegenForce___: irBoolean.
	importlib ___irStatsReset___.
	^ importlib loadModuleFromPath: path name: self ___moduleName___

]

{ #category : 'Grail-Private' }
MethodLocalClassRebuildTestCase >> ___memoIds___ [
	"The memo's ids for the fixture's module, sorted."

	| prefix |
	prefix := self ___moduleName___ , '|'.
	^ (importlib ___irSharedMethodTable___ keys select: [:id |
		(id asString indexOfSubCollection: prefix) = 1])
			asSortedCollection: [:a :b | a <= b]

]

{ #category : 'Grail-Private' }
MethodLocalClassRebuildTestCase >> ___methodsIn___: aMethod into: aCollection [
	"aMethod and every method below it: its blocks', and the class helpers
	it performs, which it holds as literals."

	aCollection add: aMethod.
	aMethod literals do: [:lit |
		| m |
		m := (lit isKindOf: ExecBlock) ifTrue: [lit method] ifFalse: [lit].
		((m isKindOf: GsNMethod) and: [(aCollection includesIdentical: m) not])
			ifTrue: [self ___methodsIn___: m into: aCollection]].
	^ aCollection

]

{ #category : 'Grail-Private' }
MethodLocalClassRebuildTestCase >> ___moduleName___ [
	^ 'method_local_class_rebuild_copy'

]

{ #category : 'Grail-Private' }
MethodLocalClassRebuildTestCase >> ___shapeClassesOf___: aModule [
	"name -> a class each shape's maker makes now."

	| host out |
	host := (aModule @env1:___pyAttrLoad___: #'Host') @env1:value: #() value: nil.
	out := Dictionary new.
	out at: 'InMethod' put: ((host @env1:___pyAttrLoad___: #'make') @env1:value: { 1 } value: nil).
	out at: 'InClassMethod' put: (((aModule @env1:___pyAttrLoad___: #'Host')
		@env1:___pyAttrLoad___: #'cmake') @env1:value: { 1 } value: nil).
	out at: 'InDef' put: (self ___call___: 'in_def' of: aModule with: { 1 }).
	out at: 'Deep' put: (self ___call___: 'two_deep' of: aModule with: { 1 }).
	out at: 'Box' put: (self ___call___: 'generic' of: aModule with: { 1 }).
	out at: 'Inner' put: ((self ___call___: 'nested_in_body' of: aModule with: { 1 })
		@env1:___pyAttrLoad___: #'Inner').
	^ out

]

{ #category : 'Grail-Private' }
MethodLocalClassRebuildTestCase >> ___signatureOf___: aMethod depth: anInteger [
	"Everything a generated method holds, its block methods compared the same
	way rather than by identity (as IRRebuildByIdTestCase compares them)."

	| out |
	out := OrderedCollection new.
	out add: aMethod sourceString; add: aMethod numArgs; add: aMethod size.
	1 to: aMethod size do: [:i |
		| e |
		e := aMethod at: i.
		(e isKindOf: ExecBlock) ifTrue: [e := e method].
		((e isKindOf: GsNMethod) and: [anInteger < 60])
			ifTrue: [e := self ___signatureOf___: e depth: anInteger + 1].
		out add: e].
	^ out asArray

]

{ #category : 'Grail-Setup' }
MethodLocalClassRebuildTestCase >> setUp [
	"Two tests make a generation fail on purpose, and run_tests.sh fails a
	strict run whose shards report any fallback: keep the counts they add out
	of the shard's session tallies (as DirectClassInstallTestCase does)."

	| temps |
	super setUp.
	temps := SessionTemps current.
	savedTotals := {
		temps at: #'___grailIRFallbackTotal___' otherwise: nil.
		temps at: #'___grailIRInvariantTotal___' otherwise: nil }

]

{ #category : 'Grail-Setup' }
MethodLocalClassRebuildTestCase >> tearDown [
	| temps |
	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irStrictForce___: nil.
	importlib ___irFailInstallGenerationsOf___: nil.
	importlib ___irBuilderCacheReset___.
	"The memo is the session's: a load's entries for the fixture would
	answer the next test's (P4.6c)."
	self ___memoIds___ do: [:id |
		importlib ___irSharedMethodTable___ removeKey: id ifAbsent: []].
	(importlib @env1:modules) removeKey: self ___moduleName___ asSymbol ifAbsent: [].
	registrySnapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		registrySnapshot := nil].
	self ___forgetCanonicalModule___: self ___moduleName___.
	(path notNil and: [(GsFile existsOnServer: path) == true])
		ifTrue: [GsFile removeServerFile: path].
	temps := SessionTemps current.
	temps removeKey: #'GrailSourceHashNow' ifAbsent: [].
	#(#'___grailIRFallbackTotal___' #'___grailIRInvariantTotal___') doWithIndex: [:k :i |
		(savedTotals at: i)
			ifNil: [temps removeKey: k ifAbsent: []]
			ifNotNil: [:v | temps at: k put: v]].
	super tearDown

]

{ #category : 'Grail-Tests' }
MethodLocalClassRebuildTestCase >> testAChangedSourceRaisesImportError [
	"D4, the behaviour change D5 accepts: with no memo, a class built by code
	whose file has changed since it was compiled cannot be rebuilt, and its
	install raises ImportError naming the method, the module and the remedy,
	counted as a refusal -- where it compiled the old literal before."

	| mod src raised installs |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___: true.
	self ___forgetMemo___.
	src := (GsFile openReadOnServer: path) contents.
	(GsFile openWriteOnServer: path)
		nextPutAll: (src copyReplaceAll: '(''in_def'', k)' with: '(''edited'', k)');
		close.
	SessionTemps current removeKey: #'GrailSourceHashNow' ifAbsent: [].
	raised := nil.
	[self ___call___: 'in_def' of: mod with: { 4 }]
		on: BaseException do: [:ex | raised := ex. ex return: nil].
	self assert: raised notNil description: 'a class from a changed file was built anyway'.
	self assert: raised class == ImportError description: raised class name.
	#('hash-mismatch' 'method_local_class_rebuild_copy' 'get' 'importlib.reload') do: [:s |
		self assert: (raised messageText asString includesString: s) description: raised messageText].
	installs := importlib ___irStats___ at: #installs.
	self assert: (installs at: 'rebuild-refused:hash-mismatch' otherwise: 0) equals: 1

]

{ #category : 'Grail-Tests' }
MethodLocalClassRebuildTestCase >> testAFailedGenerationCompilesTextGeneratedThen [
	"D4b.  Without strict mode, a memo id whose method cannot be generated
	compiles the text generated then -- the def and its context come from a
	rebuild of its enclosing def, as there is no literal -- counted as a
	fallback, and it is the text the text arm compiles."

	| mod cls installs irText textText |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: false.
	mod := self ___load___: true.
	self ___forgetMemo___.
	importlib ___irFailInstallGenerationsOf___: #('get').
	cls := self ___call___: 'in_def' of: mod with: { 4 }.
	installs := importlib ___irStats___ at: #installs.
	self assert: (installs at: 'fallback-text' otherwise: 0) equals: 1 description: installs printString.
	self deny: ((self ___idsOf___: cls) includesKey: 'get').
	self assert: ((self ___idsOf___: cls) includesKey: 'twice').
	self assert: ((cls @env1:value: #() value: nil) @env1:___pyAttrLoad___: #'get')
			@env1:__call__ @env1:__repr__ asString
		equals: '(''in_def'', 4)'.
	irText := (cls compiledMethodAt: #'get' environmentId: 1) sourceString asString.
	importlib ___irFailInstallGenerationsOf___: nil.
	mod := self ___load___: false.
	textText := ((self ___call___: 'in_def' of: mod with: { 4 })
		compiledMethodAt: #'get' environmentId: 1) sourceString asString.
	self assert: irText equals: textText

]

{ #category : 'Grail-Tests' }
MethodLocalClassRebuildTestCase >> testAFailedGenerationRaisesInStrictMode [
	"D4b in strict mode: the failed generation raises, naming the method."

	| mod raised |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___: true.
	self ___forgetMemo___.
	importlib ___irStrictForce___: true.
	importlib ___irFailInstallGenerationsOf___: #('get').
	raised := nil.
	[self ___call___: 'in_def' of: mod with: { 4 }]
		on: BaseException do: [:ex | raised := ex messageText asString. ex return: nil].
	self assert: raised notNil description: 'strict mode let a failed generation through'.
	self assert: (raised includesString: 'strict mode') description: raised.
	self assert: (raised includesString: 'get') description: raised

]

{ #category : 'Grail-Tests' }
MethodLocalClassRebuildTestCase >> testAForgottenMemoIsRebuiltFromTheEnclosingDef [
	"With no memo, each enclosing top-level statement is rebuilt ONCE, at its
	first install (``rebuilt''): a local class in an instance method and one in
	a @classmethod (both under Host), in a top-level def, two defs deep, a PEP
	695 class in a function, a class nested in a function's class, a class in
	a method of a local class (factory).  Every
	other install finds the memo that rebuild made.  Nothing is counted as
	compiled, every method carries its def id, and the values are CPython's."

	| mod compiled installs classes cached |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___: true.
	self ___forgetMemo___.
	compiled := importlib ___irStats___ at: #compiled.
	self ___call___: 'run' of: mod with: #().
	installs := importlib ___irStats___ at: #installs.
	self assert: (installs at: 'rebuilt' otherwise: 0) equals: 6 description: installs printString.
	self assert: (installs keys allSatisfy: [:k | #('rebuilt' 'memo') includes: k])
		description: installs printString.
	self assert: (importlib ___irStats___ at: #compiled) equals: compiled.
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 0.
	self assert: (self ___disagreementsIn___: mod) equals: '[]'.
	"The six statements were rebuilt from ONE parse of the file
	(importlib ___irRebuildAstOf___:name:at:)."
	cached := SessionTemps current at: #'___grailIRRebuildAst___' otherwise: nil.
	self assert: cached notNil.
	self assert: (cached at: 5) size equals: 6.
	importlib ___irStatsReset___.
	classes := self ___shapeClassesOf___: mod.
	installs := importlib ___irStats___ at: #installs.
	self assert: (installs keys allSatisfy: [:k | k = 'memo']) description: installs printString.
	classes keysAndValuesDo: [:n :cls |
		self assert: (self ___idsOf___: cls) notEmpty description: n].
	self assert: (((self ___idsOf___: (classes at: 'InDef')) keys) asSortedCollection asArray)
		equals: #('class>>add:_:' 'get' 'twice')

]

{ #category : 'Grail-Tests' }
MethodLocalClassRebuildTestCase >> testConsecutiveRebuildsShareOneParse [
	"A rebuild reuses the last file's parse for another of its statements, and
	parses again for a statement already built from it, or once the file
	reads differently."

	| name ids offsets first second again |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	self ___load___: true.
	ids := self ___memoIds___ asArray.
	self ___forgetMemo___.
	name := self ___moduleName___.
	offsets := (ids collect: [:id | Integer fromString: ((id asString subStrings: '|') at: 2)]) asSet asSortedCollection asArray.
	first := importlib ___irRebuildAstOf___: path name: name at: offsets first.
	second := importlib ___irRebuildAstOf___: path name: name at: offsets last.
	self assert: first notNil.
	self assert: second notNil.
	self deny: (first at: 2) == (second at: 2).
	self assert: (first at: 1) == (second at: 1) description: 'two statements, two parses'.
	again := importlib ___irRebuildAstOf___: path name: name at: offsets first.
	self deny: (again at: 1) == (first at: 1) description: 'one statement built twice from one parse'.
	(GsFile openAppendOnServer: path) nextPutAll: (String with: Character lf); close.
	second := importlib ___irRebuildAstOf___: path name: name at: offsets last.
	self deny: (second at: 1) == (again at: 1) description: 'a changed file kept its old parse'

]

{ #category : 'Grail-Tests' }
MethodLocalClassRebuildTestCase >> testEveryShapeInstallsDirectly [
	"Every memo id names its module, so every install statement of a
	method-local, nested or PEP 695 class is the direct one: no method of the
	module, of its classes or below them -- the class helpers included --
	sends the literal statement, and none holds a memo def's method source."

	| mod methods literalSends directSends ids |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___: true.
	ids := self ___memoIds___.
	"InMethod (2), InClassMethod, InDef (3), Deep, Deeper, Box, Inner, Case, C,
	ModInner, ModGenericInner, ModGeneric.  ModInner, a plain class nested in a
	module-level class, registered nothing before P4.6e: it compiled from text.
	And Box's method annotations table, ``get(self, x: T) -> T'', which compiled
	from text before #2852."
	self assert: ids size equals: 16 description: ids printString.
	methods := IdentitySet new.
	{ mod class.
	  mod @env1:___pyAttrLoad___: #'Host'.
	  mod @env1:___pyAttrLoad___: #'ModOuter'.
	  mod @env1:___pyAttrLoad___: #'ModGeneric'.
	  "A Case, whose make holds C's class helper."
	  self ___call___: 'factory_case' of: mod with: #() } do: [:c |
		{ c. c class } do: [:side |
			(side methodDictForEnv: 1) do: [:m | self ___methodsIn___: m into: methods]]].
	literalSends := methods select: [:m | m _selectorPool includes: #'___irInstallDef:on:or:category:'].
	directSends := methods select: [:m |
		m _selectorPool includes: #'___irInstallDef:on:check:module:file:category:'].
	self assert: literalSends isEmpty
		description: (literalSends collect: [:m | m selector]) asArray printString.
	self assert: directSends notEmpty.
	"A memo id's statement names its module by the module CLASS, a literal,
	and the file it was compiled from -- never by the module's name.  One the
	text emitter writes binds the class the way text does, through its
	association."
	self assert: (directSends allSatisfy: [:m |
		(m literals anySatisfy: [:lit |
			lit == mod class
				or: [(lit isKindOf: Association) and: [lit value == mod class]]])
			and: [m literals anySatisfy: [:lit | lit = path]]])
		description: (directSends collect: [:m | m selector]) asArray printString.
	self deny: (methods anySatisfy: [:m |
		m literals anySatisfy: [:lit |
			(lit isKindOf: String) and: [(lit isKindOf: Symbol) not
				and: [(lit includesString: '<grailPython>')
				and: [lit includesString: '''in_def''']]]]])

]

{ #category : 'Grail-Tests' }
MethodLocalClassRebuildTestCase >> testRebuiltMethodsAreTheOnesTheLoadBuilt [
	"For every memo id -- the shapes a later call re-runs and the ones only the
	module body runs (a PEP 695 class at module level, and a plain and a PEP
	695 class nested in a module-level class's body) -- the rebuild by id generates the method the load's build
	generated, literal for literal and block for block."

	| mod standIn before after bad |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___: true.
	standIn := importlib ___irShareStandInClass___.
	before := Dictionary new.
	self ___memoIds___ do: [:id |
		| b |
		b := (importlib ___irSharedMethodTable___ at: id) at: 2.
		before at: id put: (self ___signatureOf___:
			(b ___irGenerateFor___: ((id asString endsWith: '|c') ifTrue: [standIn class] ifFalse: [standIn]) definer: nil)
			depth: 0)].
	self assert: before size equals: 16.
	self ___forgetMemo___.
	after := Dictionary new.
	bad := OrderedCollection new.
	before keysAndValuesDo: [:id :sig |
		| why b |
		why := nil.
		b := importlib ___irBuilderForId___: id check: nil ifRefused: [:r | why := r. nil].
		b isNil
			ifTrue: [bad add: id asString , ' refused: ' , why printString]
			ifFalse: [
				(self ___signatureOf___:
					(b ___irGenerateFor___: ((id asString endsWith: '|c') ifTrue: [standIn class] ifFalse: [standIn]) definer: nil)
					depth: 0) = sig
						ifFalse: [bad add: id asString , ' differs']]].
	self assert: bad isEmpty description: bad asArray printString

]

{ #category : 'Grail-Tests' }
MethodLocalClassRebuildTestCase >> testTheModuleIsFoundByItsClassNotItsName [
	"Committed code that defines a local class runs in sessions where its
	module's NAME finds another module or none: one that never joined the
	app, one whose __main__ is another file.  So a memo id's install finds the
	module by the statement's module class, else reads the file it names --
	never by name.  Here, with the memo forgotten, the module gone from
	sys.modules and the canonical registry, and ANOTHER module registered
	under its name, every enclosing statement is still rebuilt from this
	module's own file, and the values are CPython's."

	| mod impostor installs |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___: true.
	(importlib @env1:modules) removeKey: self ___moduleName___ asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: self ___moduleName___.
	impostor := importlib ___instance___.
	(importlib @env1:modules) at: self ___moduleName___ asSymbol put: impostor.
	self assert: (importlib ___irModuleNamed___: self ___moduleName___) == impostor.
	self ___forgetMemo___.
	self ___call___: 'run' of: mod with: #().
	installs := importlib ___irStats___ at: #installs.
	self assert: (installs at: 'rebuilt' otherwise: 0) equals: 6 description: installs printString.
	self assert: (installs keys allSatisfy: [:k | #('rebuilt' 'memo') includes: k])
		description: installs printString.
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 0.
	self assert: (self ___disagreementsIn___: mod) equals: '[]'

]

{ #category : 'Grail-Tests' }
MethodLocalClassRebuildTestCase >> testTheTextArmRegistersNothing [
	"With codegen off at load, a method-local class keeps its text path: no
	memo, no install statement, no def ids, and CPython's values."

	| mod classes |
	mod := self ___load___: false.
	self assert: (self ___disagreementsIn___: mod) equals: '[]'.
	self assert: self ___memoIds___ isEmpty.
	self assert: (importlib ___irStats___ at: #installs) isEmpty.
	classes := self ___shapeClassesOf___: mod.
	classes keysAndValuesDo: [:n :cls |
		self assert: (self ___idsOf___: cls) isEmpty description: n]

]

{ #category : 'Grail-Tests' }
MethodLocalClassRebuildTestCase >> testValuesAgreeWithCPythonUnderIR [
	| mod installs |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___: true.
	self assert: (self ___disagreementsIn___: mod) equals: '[]'.
	installs := importlib ___irStats___ at: #installs.
	self assert: (installs keys allSatisfy: [:k | #('deferred' 'memo' 'id-cache') includes: k])
		description: installs printString

]

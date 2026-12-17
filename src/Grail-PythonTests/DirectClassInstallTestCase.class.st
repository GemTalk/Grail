"
P4.6b of the IR-only codegen plan: a MODULE-SCOPE class's IR defs install
directly.  Its build runs, per def, ``importlib ___irInstallDef: #'<id>' on:
<cls> check: <n> category: ...'' -- the def's id and check value, and no
source literal (ClassDefAst >> emitIRDirectInstallOn:...).  So the committed
class helper no longer carries a text twin of every method it installs.

At run time importlib resolves the id (___irResolveInstall___:...): this
session's deferred registration, the id cache for a statement run again, or a
rebuild from the module's source by id -- whatever GRAIL_IR_CODEGEN now says
(P4.6 D6).  A build that fails compiles text generated then from the def
(D4b), counted as a fallback and raised in strict mode; an id that cannot be
rebuilt raises ImportError (D4).

The fixture is tests/python/direct_class_install.py.  Method-local, nested and
PEP 695 classes install directly too since P4.6c (MethodLocalClassRebuildTestCase).
"
Class {
	#name : 'DirectClassInstallTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'registrySnapshot',
		'savedTotals'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
DirectClassInstallTestCase >> ___class___: aName of: aModule [
	^ aModule @env1:___pyAttrLoad___: aName asSymbol

]

{ #category : 'Grail-Private' }
DirectClassInstallTestCase >> ___disagreementsIn___: aModule [
	"Every EXPECTED key whose recorded value differs, as readable strings."

	| bad expected r |
	bad := OrderedCollection new.
	expected := aModule @env1:___pyAttrLoad___: #'EXPECTED'.
	r := aModule @env1:___pyAttrLoad___: #'r'.
	#('plain' 'sides' 'fragile' 'looped') do: [:k |
		| got want |
		got := (r @env1:__getitem__: k) @env0:asString.
		want := (expected @env1:__getitem__: k) @env0:asString.
		got = want ifFalse: [bad add: k , ': ' , got , ' vs ' , want]].
	^ bad

]

{ #category : 'Grail-Private' }
DirectClassInstallTestCase >> ___helpersOf___: aModule for: classNames [
	"The class helpers on aModule's class (either side) of the classes named."

	| out |
	out := OrderedCollection new.
	{ aModule class. aModule class class } do: [:c |
		(c methodDictForEnv: 1) keysAndValuesDo: [:sel :meth |
			((BaseException ___classBodyHelperClassNameFor___: sel)
				ifNil: [false] ifNotNil: [:n | classNames includes: n asString])
					ifTrue: [out add: meth]]].
	^ out

]

{ #category : 'Grail-Private' }
DirectClassInstallTestCase >> ___idsOf___: aClass [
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
DirectClassInstallTestCase >> ___load___: aModuleName ir: irBoolean [
	| mods |
	mods := importlib @env1:modules.
	mods removeKey: aModuleName asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: aModuleName.
	registrySnapshot ifNil: [registrySnapshot := importlib ___canonicalRegistrySnapshot___].
	importlib ___irCodegenForce___: irBoolean.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/direct_class_install.py'
		name: aModuleName

]

{ #category : 'Grail-Private' }
DirectClassInstallTestCase >> ___methodsIn___: aMethod into: aCollection [
	"aMethod and every block method below it."

	aCollection add: aMethod.
	aMethod literals do: [:lit |
		| m |
		m := (lit isKindOf: ExecBlock) ifTrue: [lit method] ifFalse: [lit].
		((m isKindOf: GsNMethod) and: [(aCollection includesIdentical: m) not])
			ifTrue: [self ___methodsIn___: m into: aCollection]].
	^ aCollection

]

{ #category : 'Grail-Private' }
DirectClassInstallTestCase >> ___sends___: aSelector in: aHelper [
	^ (self ___methodsIn___: aHelper into: IdentitySet new)
		anySatisfy: [:m | m _selectorPool includes: aSelector]

]

{ #category : 'Grail-Private' }
DirectClassInstallTestCase >> ___sourceSelectorOf___: aString [
	"The selector a Smalltalk method source declares on its first line --
	``hello: x'' -> #hello:, ``a: x b: y'' -> #a:b:, ``m'' -> #m -- or nil when
	aString is not a method source."

	| line toks sel |
	(aString includesString: '<grailPython>') ifFalse: [^ nil].
	line := (aString subStrings: (String with: Character lf)) first.
	toks := line subStrings: ' 	'.
	toks isEmpty ifTrue: [^ nil].
	(toks first last == $:) ifFalse: [^ toks first asSymbol].
	sel := WriteStream on: String new.
	1 to: toks size by: 2 do: [:i | sel nextPutAll: (toks at: i)].
	^ sel contents asSymbol

]

{ #category : 'Grail-Private' }
DirectClassInstallTestCase >> ___sourcesIn___: aHelper [
	"The method sources among aHelper's String literals, its blocks' included,
	as the selectors they declare."

	| out |
	out := Set new.
	(self ___methodsIn___: aHelper into: IdentitySet new) do: [:m |
		m literals do: [:lit |
			((lit isKindOf: String) and: [(lit isKindOf: Symbol) not]) ifTrue: [
				(self ___sourceSelectorOf___: lit) ifNotNil: [:s | out add: s]]]].
	^ out

]

{ #category : 'Grail-Setup' }
DirectClassInstallTestCase >> setUp [
	"Two tests make a build fail on purpose, and run_tests.sh fails a strict
	run whose shards report any fallback: keep the counts they add out of the
	shard's session tallies (as IRStrictModeTestCase does)."

	| temps |
	super setUp.
	temps := SessionTemps current.
	savedTotals := {
		temps at: #'___grailIRFallbackTotal___' otherwise: nil.
		temps at: #'___grailIRInvariantTotal___' otherwise: nil }

]

{ #category : 'Grail-Setup' }
DirectClassInstallTestCase >> tearDown [
	| temps |
	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irStrictForce___: nil.
	importlib ___irFailInstallBuildsOf___: nil.
	importlib ___irBuilderCacheReset___.
	#('direct_class_install_ir' 'direct_class_install_text') do: [:n |
		(importlib @env1:modules) removeKey: n asSymbol ifAbsent: [].
		self ___forgetCanonicalModule___: n].
	registrySnapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		registrySnapshot := nil].
	temps := SessionTemps current.
	#(#'___grailIRFallbackTotal___' #'___grailIRInvariantTotal___') doWithIndex: [:k :i |
		(savedTotals at: i)
			ifNil: [temps removeKey: k ifAbsent: []]
			ifNotNil: [:v | temps at: k put: v]].
	super tearDown

]

{ #category : 'Grail-Tests' }
DirectClassInstallTestCase >> testAClassInALoopFindsTheIdCache [
	"The loop runs the class statement three times in one load: the first run
	builds from the registration, the next two regenerate from that build."

	| mod installs made |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___: 'direct_class_install_ir' ir: true.
	installs := importlib ___irStats___ at: #installs.
	self assert: (installs at: 'id-cache' otherwise: 0) equals: 2.
	made := mod @env1:___pyAttrLoad___: #'made'.
	0 to: 2 do: [:i |
		self assert: ((self ___idsOf___: (made @env1:__getitem__: i)) includesKey: 'v')]

]

{ #category : 'Grail-Tests' }
DirectClassInstallTestCase >> testAFailedBuildCompilesTextGeneratedThen [
	"D4b.  Without strict mode, a def whose IR build fails at install compiles
	the text generated from its registration then -- there is no literal --
	counted as a fallback, and it is the text the text arm compiles."

	| mod fragile installs irText textText |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: false.
	importlib ___irFailInstallBuildsOf___: #('broken').
	mod := self ___load___: 'direct_class_install_ir' ir: true.
	installs := importlib ___irStats___ at: #installs.
	self assert: (installs at: 'fallback-text' otherwise: 0) equals: 1.
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 1.
	fragile := self ___class___: 'Fragile' of: mod.
	self deny: ((self ___idsOf___: fragile) includesKey: 'broken:').
	self assert: ((self ___idsOf___: fragile) includesKey: 'fine').
	self assert: (self ___disagreementsIn___: mod) asArray equals: #().
	irText := (fragile compiledMethodAt: #'broken:' environmentId: 1) sourceString.
	importlib ___irFailInstallBuildsOf___: nil.
	mod := self ___load___: 'direct_class_install_ir' ir: false.
	textText := ((self ___class___: 'Fragile' of: mod)
		compiledMethodAt: #'broken:' environmentId: 1) sourceString.
	self assert: irText asString equals: textText asString

]

{ #category : 'Grail-Tests' }
DirectClassInstallTestCase >> testAFailedBuildRaisesInStrictMode [
	"D4b in strict mode: the failed build raises SystemError naming the def."

	| raised |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: true.
	importlib ___irFailInstallBuildsOf___: #('broken').
	raised := nil.
	[self ___load___: 'direct_class_install_ir' ir: true]
		on: BaseException do: [:ex | raised := ex messageText asString. ex return: nil].
	self assert: raised notNil description: 'strict mode let a failed build through'.
	self assert: (raised includesString: 'strict mode') description: raised.
	self assert: (raised includesString: 'broken') description: raised

]

{ #category : 'Grail-Tests' }
DirectClassInstallTestCase >> testAFlagOffSessionInstallsThroughIR [
	"D6.  The direct statement is IR-arm code, so it builds through IR whatever
	this session's flag says: with codegen off, an id this session never
	registered is rebuilt from the module's source, with the statement's check,
	and installed with its def id."

	| mod plain id check installs |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___: 'direct_class_install_ir' ir: true.
	plain := self ___class___: 'Plain' of: mod.
	id := (self ___idsOf___: plain) at: 'hello:'.
	importlib ___irBuilderCacheReset___.
	self assert: (importlib ___irBuilderForId___: id) notNil.
	check := ((importlib ___irRebuiltClasses___ values
		detect: [:built | built includesKey: id asString]) at: id asString) at: 2.
	importlib ___irBuilderCacheReset___.
	plain removeSelector: #'hello:' environmentId: 1.
	importlib ___irCodegenForce___: false.
	importlib ___irStatsReset___.
	importlib ___irInstallDef: id asSymbol on: plain check: check category: 'Grail-Class Methods'.
	installs := importlib ___irStats___ at: #installs.
	self assert: (installs at: 'rebuilt' otherwise: 0) equals: 1.
	self assert: (importlib ___irDefIdOf___: (plain compiledMethodAt: #'hello:' environmentId: 1))
		equals: id asString.
	self assert: (self eval: 'P().hello(7)' with: { #P -> plain }) printString
		equals: (self eval: '(''hello'', 7)') printString

]

{ #category : 'Grail-Tests' }
DirectClassInstallTestCase >> testAnIdOfASessionOnlyModuleIsRebuilt [
	"A module that is neither canonical nor in sys.modules, only this session's
	own singleton of its class, is still found by a rebuild by id
	(importlib ___irModuleNamed___:).  That is the module ``module class >>
	instance'' mints when committed code reaches a dependency's global with no
	import of it in the session: its body's direct statements found no
	deferred registration and were refused ``no-module'' (itertools' chain,
	under AnIdIsUniqueAmongLiveObjectsTestCase in run_tests.sh).  Matched first
	by the instance's __name__, then, as a minted instance has none, by its
	class's name."

	| mod plain id check installs |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___: 'direct_class_install_ir' ir: true.
	plain := self ___class___: 'Plain' of: mod.
	id := (self ___idsOf___: plain) at: 'hello:'.
	importlib ___irBuilderCacheReset___.
	self assert: (importlib ___irBuilderForId___: id) notNil.
	check := ((importlib ___irRebuiltClasses___ values
		detect: [:built | built includesKey: id asString]) at: id asString) at: 2.
	(importlib @env1:modules) removeKey: #'direct_class_install_ir' ifAbsent: [].
	self ___forgetCanonicalModule___: 'direct_class_install_ir'.
	self assert: ((module ___sessionInstances___) at: mod class otherwise: nil) == mod.
	#(true false) do: [:named |
		named ifFalse: [mod removeKey: #'__name__' ifAbsent: []].
		importlib ___irBuilderCacheReset___.
		plain removeSelector: #'hello:' environmentId: 1.
		importlib ___irStatsReset___.
		importlib ___irInstallDef: id asSymbol on: plain check: check category: 'Grail-Class Methods'.
		installs := importlib ___irStats___ at: #installs.
		self assert: (installs at: 'rebuilt' otherwise: 0) equals: 1
			description: installs printString.
		self assert: (importlib ___irDefIdOf___: (plain compiledMethodAt: #'hello:' environmentId: 1))
			equals: id asString.
		self assert: (self eval: 'P().hello(7)' with: { #P -> plain }) printString
			equals: (self eval: '(''hello'', 7)') printString]

]

{ #category : 'Grail-Tests' }
DirectClassInstallTestCase >> testAnIdThatCannotBeRebuiltRaises [
	"D4.  An id no build can serve raises ImportError naming the method, the
	module and why, counted as a refusal: a wrong check (the def at the id's
	position is not the one compiled) and a module that is not loaded."

	| mod plain id raised installs |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___: 'direct_class_install_ir' ir: true.
	plain := self ___class___: 'Plain' of: mod.
	id := (self ___idsOf___: plain) at: 'hello:'.
	importlib ___irBuilderCacheReset___.
	importlib ___irStatsReset___.
	raised := nil.
	[importlib ___irInstallDef: id asSymbol on: plain check: 12345 category: 'Grail-Class Methods']
		on: BaseException do: [:ex | raised := ex. ex return: nil].
	self assert: raised notNil.
	self assert: raised class == ImportError.
	self assert: (raised messageText asString includesString: 'check-mismatch') description: raised messageText.
	self assert: (raised messageText asString includesString: 'direct_class_install_ir') description: raised messageText.
	self assert: (raised messageText asString includesString: 'importlib.reload') description: raised messageText.
	raised := nil.
	[importlib ___irInstallDef: #'direct_class_no_such_module|1|2|f|i' on: plain check: nil
		category: 'Grail-Class Methods']
		on: BaseException do: [:ex | raised := ex. ex return: nil].
	self assert: raised class == ImportError.
	self assert: (raised messageText asString includesString: 'no-module') description: raised messageText.
	installs := importlib ___irStats___ at: #installs.
	self assert: (installs at: 'rebuild-refused:check-mismatch' otherwise: 0) equals: 1.
	self assert: (installs at: 'rebuild-refused:no-module' otherwise: 0) equals: 1

]

{ #category : 'Grail-Tests' }
DirectClassInstallTestCase >> testModuleClassesInstallDirectly [
	"Every IR def of a module-scope class -- instance methods, a keyword form,
	a @classmethod, a @staticmethod, a property's getter and setter -- carries
	its def id, every install resolved from this session's builds, and the
	values are CPython's."

	| mod installs sides plainIds |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___: 'direct_class_install_ir' ir: true.
	self assert: (self ___disagreementsIn___: mod) asArray equals: #().
	installs := importlib ___irStats___ at: #installs.
	installs keysDo: [:k |
		self assert: (#('deferred' 'id-cache') includes: k)
			description: 'an install ran as ' , k , ': ' , installs printString].
	plainIds := self ___idsOf___: (self ___class___: 'Plain' of: mod).
	self assert: (plainIds includesKey: 'hello:').
	sides := self ___idsOf___: (self ___class___: 'Sides' of: mod).
	#('p' '___propSetter_p:') do: [:s | self assert: (sides includesKey: s) description: s].
	self assert: (sides keys select: [:k | (k indexOfSubCollection: 'class>>') = 1]) size >= 2
		description: sides printString

]

{ #category : 'Grail-Tests' }
DirectClassInstallTestCase >> testModuleClassHelpersCarryNoMethodSource [
	"The helper of each module-scope class installs its IR defs by id: none of
	the String literals of the helper or its blocks is the source of an IR
	def, and it never sends the literal statement."

	| mod helpers |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___: 'direct_class_install_ir' ir: true.
	helpers := self ___helpersOf___: mod for: #('Plain' 'Sides' 'Fragile' 'Looped').
	self assert: helpers size equals: 4.
	helpers do: [:h |
		| cls irSels |
		cls := self ___class___: (BaseException ___classBodyHelperClassNameFor___: h selector) of: mod.
		irSels := (self ___idsOf___: cls) keys collect: [:k |
			((k indexOfSubCollection: 'class>>') = 1
				ifTrue: [k copyFrom: 8 to: k size] ifFalse: [k]) asSymbol].
		self assert: irSels notEmpty.
		self assert: ((self ___sourcesIn___: h) select: [:s | irSels includes: s]) isEmpty
			description: h selector , ' carries the source of an IR def'.
		self deny: (self ___sends___: #'___irInstallDef:on:or:category:' in: h)
			description: h selector , ' sends the literal install'.
		self assert: (self ___sends___: #'___irInstallDef:on:check:category:' in: h)
			description: h selector , ' does not install directly']

]

{ #category : 'Grail-Tests' }
DirectClassInstallTestCase >> testTheTextArmEmitsNoInstallStatement [
	"With codegen off at load, a module-scope class keeps its text path: no def
	is registered, no install statement runs, no method carries a def id."

	| mod |
	mod := self ___load___: 'direct_class_install_text' ir: false.
	self assert: (self ___disagreementsIn___: mod) asArray equals: #().
	self assert: (importlib ___irStats___ at: #installs) isEmpty.
	#('Plain' 'Sides' 'Fragile') do: [:n |
		self assert: (self ___idsOf___: (self ___class___: n of: mod)) isEmpty description: n]

]

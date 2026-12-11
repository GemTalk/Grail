"
``super'' and ``__class__'' as a class body reads them (#2375, #2376), on both
codegen arms.

tests/python/class_body_binds_super_or_class.py: a class body that binds
either name reads its binding, before which ``super'' is the builtin and
``__class__'' a NameError; a zero-argument super() whose frame is a class body
raises ``super(): no arguments''; the header of a def a class body builds as a
value reads ``__class__'' as the body does.

tests/python/super_bound_later_in_module.py: a module that binds ``super'' gets
the builtin from a zero-argument super() until the binding runs, and again
after ``del super''.

Both fixtures are self-running and checked against CPython 3.14.8
(scripts/check_python_fixtures.sh); these tests compare every key of their
EXPECTED tables, under IR and on the text path.
"
Class {
	#name : 'ClassBodySuperAndClassTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'registrySnapshot',
		'loaded'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
ClassBodySuperAndClassTestCase >> ___check___: aFixture ir: irBoolean [
	| bad stats |
	bad := self ___disagreementsIn___: (self ___load___: aFixture ir: irBoolean).
	self assert: bad isEmpty description: bad asArray printString.
	irBoolean ifTrue: [
		stats := importlib ___irStats___.
		self assert: (stats at: #fallbacks) = 0
			description: 'IR fell back to text: ' , (stats at: #lastError) printString]

]

{ #category : 'Grail-Private' }
ClassBodySuperAndClassTestCase >> ___disagreementsIn___: aModule [
	"Every EXPECTED key whose recorded value differs, as readable strings."

	| bad expected r |
	bad := OrderedCollection new.
	expected := aModule @env1:___pyAttrLoad___: #'EXPECTED'.
	r := aModule @env1:___pyAttrLoad___: #'r'.
	(aModule @env1:___pyAttrLoad___: #'CHECKS') do: [:k |
		| got want |
		got := (r @env1:__getitem__: k) @env0:asString.
		want := (expected @env1:__getitem__: k) @env0:asString.
		got = want ifFalse: [bad add: k @env0:asString , ': ' , got , ' vs ' , want]].
	^ bad

]

{ #category : 'Grail-Private' }
ClassBodySuperAndClassTestCase >> ___load___: aFixture ir: irBoolean [
	"Load tests/python/<aFixture>.py fresh, through IR or the text path, under
	a module name of its own per arm."

	| mods name |
	name := aFixture , (irBoolean ifTrue: ['_ir'] ifFalse: ['_text']).
	mods := importlib @env1:modules.
	mods removeKey: name asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: name.
	registrySnapshot ifNil: [registrySnapshot := importlib ___canonicalRegistrySnapshot___].
	loaded add: name.
	importlib ___irCodegenForce___: irBoolean.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/' , aFixture , '.py'
		name: name

]

{ #category : 'Grail-Setup' }
ClassBodySuperAndClassTestCase >> setUp [
	super setUp.
	loaded := OrderedCollection new

]

{ #category : 'Grail-Setup' }
ClassBodySuperAndClassTestCase >> tearDown [
	importlib ___irCodegenEnabledInvalidate___.
	loaded do: [:n | (importlib @env1:modules) removeKey: n asSymbol ifAbsent: []].
	registrySnapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		registrySnapshot := nil].
	loaded do: [:n | self ___forgetCanonicalModule___: n].
	super tearDown

]

{ #category : 'Grail-Tests' }
ClassBodySuperAndClassTestCase >> testAClassBodyReadsItsOwnSuperAndClassOnTheTextPath [
	self ___check___: 'class_body_binds_super_or_class' ir: false

]

{ #category : 'Grail-Tests' }
ClassBodySuperAndClassTestCase >> testAClassBodyReadsItsOwnSuperAndClassUnderIR [
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	self ___check___: 'class_body_binds_super_or_class' ir: true

]

{ #category : 'Grail-Tests' }
ClassBodySuperAndClassTestCase >> testSuperBeforeTheModuleBindsItIsTheBuiltinOnTheTextPath [
	self ___check___: 'super_bound_later_in_module' ir: false

]

{ #category : 'Grail-Tests' }
ClassBodySuperAndClassTestCase >> testSuperBeforeTheModuleBindsItIsTheBuiltinUnderIR [
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	self ___check___: 'super_bound_later_in_module' ir: true

]

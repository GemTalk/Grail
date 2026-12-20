"
P4.5 of the IR-only codegen plan: ClassDefAst keys a class-body method's IR
install by the selector it carries beside the method's source, answered from
the def (FunctionDefAst >> ___methodSourceSelector___ and
___moduleMethodSourceSelector___) where it used to be parsed off the generated
text.  P4.6e added the heads a class build still compiled from translated
text: a property's setter and deleter under their private selectors (whose
frames still read the property's name), a private @staticmethod (#2447), and
every method of a class nested in a module-level class's body.

A carried selector that drifts from the one the source compiles under raises
nothing: the lookup misses and the method compiles from text, every value
still right.  So the fixture, tests/python/class_method_selectors.py, names
one method per selector head in IR_METHODS, and these tests check that each
was installed THROUGH IR (it carries a def id), that the text companions in
TEXT_METHODS were compiled beside them, and that both arms give CPython's
values (its EXPECTED table, which scripts/check_python_fixtures.sh measures).
"
Class {
	#name : 'ClassMethodSelectorsIRTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'registrySnapshot'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
ClassMethodSelectorsIRTestCase >> ___disagreementsIn___: aModule [
	"Every EXPECTED key whose recorded value differs, as readable strings."

	| bad expected r |
	bad := OrderedCollection new.
	expected := aModule @env1:___pyAttrLoad___: #'EXPECTED'.
	r := aModule @env1:___pyAttrLoad___: #'r'.
	#('instance' 'private' 'operators' 'property' 'classmethod' 'staticmethod'
	  'private_static' 'frames' 'pep695' 'method_local' 'nested' 'testcase') do: [:k |
		| got want |
		got := (r @env1:__getitem__: k) @env0:asString.
		want := (expected @env1:__getitem__: k) @env0:asString.
		got = want ifFalse: [bad add: k , ': ' , got , ' vs ' , want]].
	^ bad

]

{ #category : 'Grail-Private' }
ClassMethodSelectorsIRTestCase >> ___load___: aModuleName ir: irBoolean [
	| mods |
	mods := importlib @env1:modules.
	mods removeKey: aModuleName asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: aModuleName.
	registrySnapshot ifNil: [registrySnapshot := importlib ___canonicalRegistrySnapshot___].
	importlib ___irCodegenForce___: irBoolean.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/class_method_selectors.py'
		name: aModuleName

]

{ #category : 'Grail-Private' }
ClassMethodSelectorsIRTestCase >> ___methodsNamed___: aListName in: aModule [
	"{ label. method or nil } for each (class, side, selector) in the fixture's
	list aListName; side 'c' is the metaclass.  A dotted class name is a class
	nested in a class body (``O.N'')."

	| out |
	out := OrderedCollection new.
	(aModule @env1:___pyAttrLoad___: aListName asSymbol) do: [:t |
		| clsName side sel cls |
		clsName := (t @env1:__getitem__: 0) @env0:asString.
		side := (t @env1:__getitem__: 1) @env0:asString.
		sel := (t @env1:__getitem__: 2) @env0:asString.
		cls := aModule.
		(clsName subStrings: '.') do: [:part |
			cls := cls @env1:___pyAttrLoad___: part asSymbol].
		side = 'c' ifTrue: [cls := cls class].
		out add: { clsName , (side = 'c' ifTrue: [' class>>'] ifFalse: ['>>']) , sel.
		  cls compiledMethodAt: sel asSymbol environmentId: 1 otherwise: nil }].
	^ out

]

{ #category : 'Grail-Private' }
ClassMethodSelectorsIRTestCase >> ___moduleNames___ [
	^ #('class_method_selectors_ir' 'class_method_selectors_text')

]

{ #category : 'Grail-Setup' }
ClassMethodSelectorsIRTestCase >> tearDown [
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
ClassMethodSelectorsIRTestCase >> testEveryHeadIsInstalledThroughIR [
	"Each selector head's method carries a def id: its carried selector found
	its registration, and the IR build is what landed.  The companions beside
	them are there too, under their own selectors."

	| mod missing notIR stats |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	mod := self ___load___: 'class_method_selectors_ir' ir: true.
	stats := importlib ___irStats___.
	missing := OrderedCollection new.
	notIR := OrderedCollection new.
	(self ___methodsNamed___: 'IR_METHODS' in: mod) do: [:each |
		(each at: 2) isNil
			ifTrue: [missing add: (each at: 1)]
			ifFalse: [(importlib ___irDefIdOf___: (each at: 2)) isNil
				ifTrue: [notIR add: (each at: 1)]]].
	(self ___methodsNamed___: 'TEXT_METHODS' in: mod) do: [:each |
		(each at: 2) isNil ifTrue: [missing add: (each at: 1)]].
	self assert: missing isEmpty description: 'no such method: ' , missing asArray printString.
	self assert: notIR isEmpty description: 'compiled from text: ' , notIR asArray printString.
	self assert: (stats at: #fallbacks) = 0
		description: 'IR fell back to text: ' , (stats at: #lastError) printString

]

{ #category : 'Grail-Tests' }
ClassMethodSelectorsIRTestCase >> testValuesAgreeWithCPythonOnTheTextPath [
	| bad |
	bad := self ___disagreementsIn___: (self ___load___: 'class_method_selectors_text' ir: false).
	self assert: bad isEmpty description: bad asArray printString

]

{ #category : 'Grail-Tests' }
ClassMethodSelectorsIRTestCase >> testValuesAgreeWithCPythonUnderIR [
	| bad |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	bad := self ___disagreementsIn___: (self ___load___: 'class_method_selectors_ir' ir: true).
	self assert: bad isEmpty description: bad asArray printString

]

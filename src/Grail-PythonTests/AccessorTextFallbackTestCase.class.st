"
A property accessor whose IR build fails compiles as text under its private
selector (importlib class >> ___irTextOfDef___:, #3569).

A setter, a deleter and a decorated property's getter must not claim the plain
name, so the class body compiles them as ``___propSetter_x:'' and so on.  The
text a failed build falls back to took the plain name: a setter's body was
never found, and storing to the property recursed until RecursionError; a
deleter replaced the getter.

The fixture is tests/python/accessor_text_fallback.py.  No def is known to fail
its IR build, so the test hooks DirectClassInstallTestCase and
MethodLocalClassRebuildTestCase use make them fail here.
"
Class {
	#name : 'AccessorTextFallbackTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'registrySnapshot',
		'savedTotals'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
AccessorTextFallbackTestCase >> ___accessorSourcesOf___: aModule [
	"'Class selector' -> source, for every method of the fixture's classes whose
	selector names the property."

	| out |
	out := Dictionary new.
	#('Plain' 'Defaults' 'Decorated' 'Child') do: [:name |
		| cls |
		cls := aModule @env1:___pyAttrLoad___: name asSymbol.
		(cls methodDictForEnv: 1) keysAndValuesDo: [:sel :meth |
			(sel asString includesString: 'value') ifTrue: [
				out at: name , ' ' , sel put: meth sourceString asString]]].
	^ out

]

{ #category : 'Grail-Private' }
AccessorTextFallbackTestCase >> ___load___: irBoolean [
	(importlib @env1:modules) removeKey: self ___moduleName___ asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: self ___moduleName___.
	registrySnapshot ifNil: [registrySnapshot := importlib ___canonicalRegistrySnapshot___].
	importlib ___irCodegenForce___: irBoolean.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/accessor_text_fallback.py'
		name: self ___moduleName___

]

{ #category : 'Grail-Private' }
AccessorTextFallbackTestCase >> ___mismatchesIn___: aModule [
	^ (aModule @env1:___pyAttrLoad___: #'mismatches') @env1:value: #() value: nil

]

{ #category : 'Grail-Private' }
AccessorTextFallbackTestCase >> ___moduleName___ [
	^ 'accessor_text_fallback'

]

{ #category : 'Grail-Setup' }
AccessorTextFallbackTestCase >> setUp [
	"These tests make builds fail on purpose, and run_tests.sh fails a strict
	run whose shards report any fallback: keep the counts they add out of the
	shard's session tallies (as DirectClassInstallTestCase does)."

	| temps |
	super setUp.
	temps := SessionTemps current.
	savedTotals := {
		temps at: #'___grailIRFallbackTotal___' otherwise: nil.
		temps at: #'___grailIRInvariantTotal___' otherwise: nil }

]

{ #category : 'Grail-Setup' }
AccessorTextFallbackTestCase >> tearDown [
	| temps prefix |
	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irStrictForce___: nil.
	importlib ___irFailInstallBuildsOf___: nil.
	importlib ___irFailInstallGenerationsOf___: nil.
	importlib ___irBuilderCacheReset___.
	prefix := self ___moduleName___ , '|'.
	(importlib ___irSharedMethodTable___ keys select: [:id |
		(id asString indexOfSubCollection: prefix) = 1])
			do: [:id | importlib ___irSharedMethodTable___ removeKey: id ifAbsent: []].
	(importlib @env1:modules) removeKey: self ___moduleName___ asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: self ___moduleName___.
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
AccessorTextFallbackTestCase >> testAFailedAccessorCompilesTheTextArmsMethods [
	"With every accessor's build failed, the module-level classes hold the
	methods the text arm gives them: the same selectors, the same source."

	| failed text |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: false.
	importlib ___irFailInstallBuildsOf___: #('value').
	failed := self ___accessorSourcesOf___: (self ___load___: true).
	self assert: ((importlib ___irStats___ at: #installs) at: 'fallback-text' otherwise: 0) equals: 10.
	importlib ___irFailInstallBuildsOf___: nil.
	text := self ___accessorSourcesOf___: (self ___load___: false).
	self assert: (failed keys asSortedCollection: [:a :b | a <= b]) asArray
		equals: (text keys asSortedCollection: [:a :b | a <= b]) asArray.
	text keysAndValuesDo: [:k :src |
		self assert: (failed at: k) equals: src]

]

{ #category : 'Grail-Tests' }
AccessorTextFallbackTestCase >> testAFailedAccessorRunsAsCPythons [
	"Reads, stores and deletes answer what CPython's do when every accessor
	compiled as text: the module-level classes' builds fail as the module
	loads, and the method-local class's as each of its methods is installed."

	| mod installs |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: false.
	importlib ___irFailInstallBuildsOf___: #('value').
	mod := self ___load___: true.
	importlib ___irFailInstallGenerationsOf___:
		#('value' '___propSetter_value:' '___propDeleter_value').
	self assert: (self ___mismatchesIn___: mod) @env1:__repr__ asString equals: '[]'.
	installs := importlib ___irStats___ at: #installs.
	self assert: (installs at: 'fallback-text' otherwise: 0) equals: 13
		description: installs printString

]

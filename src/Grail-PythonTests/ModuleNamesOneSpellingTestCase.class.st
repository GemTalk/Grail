"Two module names one Smalltalk class name would spell, such as pkg.sub and
pkg_sub, are two modules with a class each (#2747).  They shared one class, and
a module that imported its twin stopped partway through its body.

testTheFixtureAgreesWithCPython loads tests/python/module_names_one_spelling.py
and compares every check with CPython's answer; the others ask importlib for the
class names themselves, in a dictionary of their own."
Class {
	#name : 'ModuleNamesOneSpellingTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleNamesOneSpellingTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
ModuleNamesOneSpellingTestCase >> fixtureModuleName [

	^ 'module_names_one_spelling'

]

{ #category : 'Grail-Fixture' }
ModuleNamesOneSpellingTestCase >> fixturePath [

	^ 'tests/python/module_names_one_spelling.py'

]

{ #category : 'Grail-Private' }
ModuleNamesOneSpellingTestCase >> keyFor: aName in: classes [

	^ importlib
		___moduleClassKeyFor___: aName
		spelled: (importlib ___asSmalltalkModuleName___: aName)
		in: classes

]

{ #category : 'Grail-Private' }
ModuleNamesOneSpellingTestCase >> moduleClassFor: aName in: classes [
	"A module class made as ___buildModuleClass:name: makes one."

	| cls |
	cls := module subclass: (self keyFor: aName in: classes)
		instVarNames: #()
		classVars: #()
		classInstVars: #()
		poolDictionaries: #()
		inDictionary: classes
		options: #().
	cls _extraDictAt: #'GrailModuleName' put: aName.
	^ cls

]

{ #category : 'Grail-Tests' }
ModuleNamesOneSpellingTestCase >> testAClassKeepsItsNameOnceItsTwinIsGone [
	"The second module keeps its own class after the first is forgotten: a
	committed instance is of that class."

	| classes second |
	classes := SymbolDictionary new.
	self moduleClassFor: 'mnos9.sub' in: classes.
	second := self moduleClassFor: 'mnos9_sub' in: classes.
	classes removeKey: #'mnos9_sub'.
	self assert: (self keyFor: 'mnos9_sub' in: classes) equals: second name asSymbol.
	self assert: (self keyFor: 'mnos9.sub' in: classes) equals: #'mnos9_sub'

]

{ #category : 'Grail-Tests' }
ModuleNamesOneSpellingTestCase >> testAClassWithNoRecordedModuleIsItsOwn [
	"A class from before classes recorded their module, which no module here is
	an instance of, is taken for the module that asks, as it was then."

	| classes |
	classes := SymbolDictionary new.
	module subclass: 'mnos9_sub'
		instVarNames: #()
		classVars: #()
		classInstVars: #()
		poolDictionaries: #()
		inDictionary: classes
		options: #().
	self assert: (self keyFor: 'mnos9_sub' in: classes) equals: #'mnos9_sub'.
	self assert: (self keyFor: 'mnos9.sub' in: classes) equals: #'mnos9_sub'

]

{ #category : 'Grail-Tests' }
ModuleNamesOneSpellingTestCase >> testTheFirstModuleHasThePlainSpelling [
	"Whichever comes first, and the second takes the escaped spelling of its
	own name.  A module with no twin is spelled as it always was."

	#(#('mnos9.sub' 'mnos9_sub' #'__grail_mnos9__sub')
		#('mnos9_sub' 'mnos9.sub' #'__grail_mnos9_x2e_sub')) do: [:each |
			| classes |
			classes := SymbolDictionary new.
			self assert: (self keyFor: (each at: 1) in: classes) equals: #'mnos9_sub'.
			self moduleClassFor: (each at: 1) in: classes.
			self assert: (self keyFor: (each at: 1) in: classes) equals: #'mnos9_sub'.
			self assert: (self keyFor: (each at: 2) in: classes) equals: (each at: 3).
			self moduleClassFor: (each at: 2) in: classes.
			self assert: (self keyFor: (each at: 2) in: classes) equals: (each at: 3).
			self assert: (self keyFor: (each at: 1) in: classes) equals: #'mnos9_sub']

]

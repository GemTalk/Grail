"__subclasses__() and a failed isinstance against an ABC scanned every class in
the database, at 4 ms a scan (#3923).  importlib class >>
___kernelSubclassesOf___: keeps the kernel's hierarchy for the session.

The fixture, tests/python/subclasses_after_changes.py, checks what Python sees
as classes come and go, against CPython's answers.  The other test checks the
kept hierarchy against the kernel."
Class {
	#name : 'SubclassesWithoutAScanTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SubclassesWithoutAScanTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
SubclassesWithoutAScanTestCase >> fixtureModuleName [

	^ 'subclasses_after_changes'

]

{ #category : 'Grail-Fixture' }
SubclassesWithoutAScanTestCase >> fixturePath [

	^ 'tests/python/subclasses_after_changes.py'

]

{ #category : 'Grail-Fixture' }
SubclassesWithoutAScanTestCase >> fixtureResultsName [

	^ #'r'

]

{ #category : 'Grail-Tests' }
SubclassesWithoutAScanTestCase >> testTheKeptHierarchyIsTheKernels [
	"The same classes as Class >> subclasses, for a class with many, some and
	none, and again after a class is added to the symbol list and removed."

	| name same new |
	same := [:class | | kept kernels |
		kept := importlib ___kernelSubclassesOf___: class.
		kernels := class subclasses.
		self assert: kept size equals: kernels size.
		kernels do: [:each | self assert: (kept includesIdentical: each)]].
	{ Object . AbstractException . Collection . module . Boolean } do: same.
	name := #'GrailKernelHierarchyTestClass'.
	[new := Association
		subclass: name
		instVarNames: #()
		classVars: #()
		classInstVars: #()
		poolDictionaries: #()
		inDictionary: UserGlobals.
	self assert: ((importlib ___kernelSubclassesOf___: Association) includesIdentical: new).
	same value: Association]
		ensure: [UserGlobals removeKey: name ifAbsent: []].
	self deny: ((importlib ___kernelSubclassesOf___: Association) includesIdentical: new).
	same value: Association

]

"Python numbers.Number - root of the numeric hierarchy (PEP 3141).

This is an Abstract Base Class. Use isinstance(x, Number) to check
if an argument x is a number, without caring what kind.

Class instance variable:
  registeredTypes - Set of classes registered with this ABC

"
Class {
	#name : 'numbers_Number',
	#superclass : 'PythonInstance',
	#classInstVars : [
		'registeredTypes'
	],
	#category : 'Grail-Numbers-ABC'
}

{ #category : 'Grail-ABC' }
numbers_Number class >> ___hasRegistered___: aClass [
	"Is aClass registered as a virtual subclass of this ABC: did this one, or an
	ABC below it, register aClass or a class aClass inherits from?

	CPython's ABCMeta.__subclasscheck__ walks down the ABC's subclasses.  This
	goes over the ABCs that have registrations instead, a handful, because
	Behavior >> subclasses scans every class in the image: 3 ms for each ABC,
	16 for an isinstance(x, numbers.Number) that is False, and ``Fraction(1, 2)
	== 1.5'' asks two of them.  Nor does that scan find an ABC written in
	Python, so what one of those registered was unknown to the ABCs above it."

	| registry lineage own nested |
	registry := SessionTemps current at: #GrailNumbersRegistry otherwise: nil.
	registry == nil ifTrue: [^ false].
	"The superclass chain of a built-in is its MRO, for a tenth of the cost."
	lineage := (aClass isKindOf: Behavior)
		ifTrue: [aClass @env1:___grailIsPythonClass___
			ifTrue: [importlib ___mroOf___: aClass]
			ifFalse: [{ aClass } , aClass allSuperClasses]]
		ifFalse: [{ aClass }].
	"This ABC's own first: isinstance(1, numbers.Integral) is the common case."
	own := registry at: self otherwise: #().
	lineage do: [:each | (own includes: each) ifTrue: [^ true]].
	registry keysAndValuesDo: [:abc :types |
		(self ___isOrIsAbove___: abc) ifTrue: [
			lineage do: [:each | (types includes: each) ifTrue: [^ true]]]].
	"A registered class that is itself an ABC has virtual subclasses of its own."
	nested := SessionTemps current at: #GrailNumbersRegisteredAbcs otherwise: nil.
	nested == nil ifTrue: [^ false].
	^ nested asArray anySatisfy: [:each |
		(self ___isOrIsAbove___: each key)
			and: [(builtins @env1:instance @env1:issubclass: aClass _: each value) == true]]

]

{ #category : 'Grail-ABC' }
numbers_Number class >> ___isOrIsAbove___: anAbc [
	"Is anAbc this class, or a subclass of it?  The superclass chain misses
	this class as the second base of a Python one: ``class A(Plain,
	numbers.Real)''."

	^ anAbc == self
		or: [(anAbc inheritsFrom: self)
		or: [anAbc @env1:___grailIsPythonClass___
			and: [(importlib ___mroOf___: anAbc) includesIdentical: self]]]

]

{ #category : 'Grail-ABC' }
numbers_Number class >> ___noteRegistered___: aClass [
	"aClass has just been registered with this ABC.  Record it when it is an ABC
	itself (___hasRegistered___:), and, as CPython's ABCMeta.register does, move
	abc's cache token, so that no answer cached before this outlives it: an
	ABCMeta class's, or functools.singledispatch's."

	| abcModule |
	(aClass @env1:___grailIsPythonClass___
		and: [(aClass @env1:___metaclassCheckHook___: #'__subclasscheck__') ~~ nil
			or: [aClass inheritsFrom: numbers_Number]]) ifTrue: [
				(SessionTemps current at: #GrailNumbersRegisteredAbcs
					ifAbsentPut: [OrderedCollection new]) add: self -> aClass].
	abcModule := importlib @env1:modules at: 'abc' otherwise: nil.
	abcModule == nil ifTrue: [^ self].
	"A test may have put a stand-in there, which keeps no token."
	[(abcModule @env1:___pyAttrLoad___: #'_bump_invalidation_counter')
		@env1:___pyCallValue___: #() kw: nil]
			on: AbstractException do: [:ex | ex return: nil]

]

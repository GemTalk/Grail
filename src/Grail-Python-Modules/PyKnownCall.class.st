"
What ``recv.m'' in ``recv.m(...)'' comes to when recv's class is known to answer
m with a plain method (#3379).  It lives from the load of the callee to the call
of it, so no Python code ever holds one.

Loading a method as a value walks the class and metaclass chains and makes a
BoundMethod, which looks its selectors up again: 5 us for a call whose send
costs 0.2.  The session keeps, per class, what the last full load of a name came
to (the plan), and object >> ___pyMethodToCall___: answers one of these from it.

THE TABLE is in session-state slot 29: an Array whose first element is a dictionary
class -> attribute name -> plan, and #names -> the names it has plans for.  The
Array is what a call holds, and is emptied with the table: a call that is still
running, ``app.run()'', would otherwise keep every class of the table it was
loaded from.  A plan is an Array:

    1 to 4   the selector for a call with 0 to 3 positional arguments
    5        the ``_m:kw:'' selector, which a call with keywords takes
    6 to 10  the class each of those is found in
    11       the name
    12       whether 5 serves a call with more than three arguments
    13       when the bound method was made (BoundMethod >> pinGeneration)

with nil for a form the method does not have.  A call of such a form is made by
the bound method this stands for, which raises its TypeError.  So is a call
whose table is no longer the session's: evaluating the arguments changed what
the name means, and Python calls what it loaded before them.

WHAT KEEPS A PLAN TRUE.  It is made only from a full load that has just answered
a plain bound method (noteLoad:of:name:).  A value of the instance's own is
asked for at each load.  A store on any class under the name empties the table
(forget:), and so do a store to __bases__ or __getattribute__, a pin
(BoundMethod class >> ___grailPinSelector___:in:, which every dispatcher and
deletion makes) and gc.collect(), since the table holds its classes.  And the
call checks that the VM still finds the selector where the plan says.

A FUNCTION OF A MODULE called through its handle, as after ``from m import f'',
is in the Array's second element (#3999): the BoundMethod -> an Array of the
selectors its calls with 0 to 3 arguments came to, then the class each was found
in.  A handle is one object for the session, and no store changes the function
it means, so only a pin or a collection ends what is known of it.
"
Class {
	#name : 'PyKnownCall',
	#superclass : 'Object',
	#instVars : [
		'receiver',
		'plan',
		'table'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> forget: aName [
	"A class is getting or losing a value of its own under aName.  Every class's
	plans go, for a subclass may have inherited the method."

	| table sym |
	table := System __sessionStateAt: 29.
	table == nil ifTrue: [^ self].
	sym := aName asString asSymbol.
	((sym == #'__bases__' or: [sym == #'__getattribute__'])
		or: [((table at: 1) at: #names) includes: sym])
		ifTrue: [self forgetAll]

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> forgetAll [

	| table |
	table := System __sessionStateAt: 29.
	table == nil ifTrue: [^ self].
	System __sessionStateAt: 29 put: nil.
	table at: 1 put: nil.
	table at: 2 put: nil

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> noteLoad: aBoundMethod of: anObject name: aSym [
	"A full load of anObject's attribute aSym has just answered aBoundMethod.
	When that is a plain method of anObject's class, make the plan.

	None for a class or a module, whose attributes are not their class's
	methods; for a class that takes attribute reads over; for a name the
	instance may hold in a slot; or for a method something has been stored
	over."

	| cls varargs varargsHome unaryHome plan known byName |
	(aBoundMethod receiver == anObject
		and: [aBoundMethod definingClass == nil
		and: [aBoundMethod selector == aSym]]) ifFalse: [^ self].
	((anObject isKindOf: Behavior) or: [anObject isKindOf: module]) ifTrue: [^ self].
	cls := anObject class.
	(cls whichClassIncludesSelector: #'___pyAttrLoad___:' environmentId: 1) == Object
		ifFalse: [^ self].
	(anObject @env1:___pySlotIndexFor___: aSym) = 0 ifFalse: [^ self].
	varargs := ('_' , aSym asString , ':kw:') asSymbol.
	varargsHome := cls whichClassIncludesSelector: varargs environmentId: 1.
	"A nearer def that takes no parameter has no _m:kw: form, and hides this one."
	unaryHome := cls whichClassIncludesSelector: aSym environmentId: 1.
	(varargsHome ~~ nil and: [unaryHome ~~ nil and: [unaryHome inheritsFrom: varargsHome]])
		ifTrue: [^ self].
	plan := Array new: 13.
	plan at: 5 put: (varargsHome == nil ifTrue: [nil] ifFalse: [varargs]).
	plan at: 10 put: varargsHome.
	plan at: 11 put: aSym.
	"A Python class's def has its _m:kw: form beside any other.  A built-in's may
	have a method for just this many arguments, which is not in the plan."
	plan at: 12 put: (varargsHome ~~ nil
		and: [(varargsHome @env1:___grailIsPythonClass___) == true]).
	plan at: 13 put: aBoundMethod pinGeneration.
	"As BoundMethod >> value:value: chooses: the form for this many arguments,
	unless a nearer class has the name in its _m:kw: form."
	0 to: 3 do: [:nargs | | sel home |
		sel := aBoundMethod _selectorForArgCount: nargs.
		home := sel == nil
			ifTrue: [nil]
			ifFalse: [cls whichClassIncludesSelector: sel environmentId: 1].
		(home == nil or: [varargsHome ~~ nil and: [varargsHome inheritsFrom: home]])
			ifTrue: [sel := plan at: 5. home := varargsHome]
			ifFalse: [
				(nargs > 0 and: [aBoundMethod @env1:___unaryDefShadows___: home in: cls])
					ifTrue: [sel := nil]].
		plan at: nargs + 1 put: sel.
		plan at: nargs + 6 put: home].
	1 to: 5 do: [:i | | sel |
		sel := plan at: i.
		(sel ~~ nil and: [(plan at: i + 5)
			includesSelector: ('___grailOrig_' , sel asString) asSymbol environmentId: 1])
				ifTrue: [^ self]].
	known := self tableToFill at: 1.
	(known at: #names) add: aSym.
	byName := known at: cls otherwise: nil.
	byName == nil ifTrue: [
		byName := IdentityKeyValueDictionary new.
		known at: cls put: byName].
	byName at: aSym put: plan

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> on: anObject plan: aPlan table: aTable [

	^ self basicNew _on: anObject plan: aPlan table: aTable

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> rememberHandle: aBoundMethod count: nargs selector: aSelector home: aClass [
	"A call of the module function aBoundMethod with nargs arguments and no
	keyword has come to aSelector, which aClass holds.  None for the builtins,
	whose functions are replaced in a way of their own."

	| table handles found |
	(nargs > 3 or: [aBoundMethod receiver class == builtins]) ifTrue: [^ self].
	table := self tableToFill.
	handles := table at: 2.
	(handles == nil or: [handles size > 2000]) ifTrue: [
		handles := IdentityKeyValueDictionary new.
		table at: 2 put: handles].
	found := handles at: aBoundMethod otherwise: nil.
	found == nil ifTrue: [
		found := Array new: 8.
		handles at: aBoundMethod put: found].
	found at: nargs + 1 put: aSelector.
	found at: nargs + 5 put: aClass

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> tableToFill [
	"The session's table, or a new one when there is none or it is full."

	| table known |
	table := System __sessionStateAt: 29.
	(table ~~ nil and: [(table at: 1) size <= 1000]) ifTrue: [^ table].
	self forgetAll.
	known := IdentityKeyValueDictionary new.
	known at: #names put: IdentitySet new.
	table := { known. nil }.
	System __sessionStateAt: 29 put: table.
	^ table

]

{ #category : 'Grail-Known Calls' }
PyKnownCall >> _on: anObject plan: aPlan table: aTable [

	receiver := anObject.
	plan := aPlan.
	table := aTable

]

{ #category : 'Grail-Known Calls' }
PyKnownCall >> boundMethod [
	"The bound method the full load would have answered, made when it would have
	been: a pin empties the table, so none has come between the plan and me."

	^ (BoundMethod new _setReceiver: receiver selector: (plan at: 11))
		_setPinGeneration: (plan at: 13)

]

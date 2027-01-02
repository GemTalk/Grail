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
    14       that bound method without its receiver, which reading ``recv.m'' as a
             value copies (object >> ___grailBuiltinTypeRead___:)

with nil for a form the method does not have.  A call of such a form is made by
the bound method this stands for, which raises its TypeError.  So is a call
whose table is no longer the session's: evaluating the arguments changed what
the name means, and Python calls what it loaded before them.

A @classmethod or @staticmethod called on an instance has for its plan the handle
the full load answered, which is bound to the class and the same for each
instance (#3999).

A METHOD READ OFF A PYTHON CLASS, ``Base.m'', is in the table too, under the
metaclass, which no plan above is made for: the UnboundMethod the full load
answered, or false for a name that came to something else (#2809).  A
@classmethod or @staticmethod read off its class, ``C.make'', is there as the
BoundMethod that each read of it answers.

So is WHERE ANOTHER NAME'S READ ENDS.  #classAttribute says that the class body's
``x = v'' has it, which a read asks for the value each time: for an instance's
read under its class, for ``C.x'' under the metaclass.  #property says that an
instance's read runs a @property's getter, and #guardedProperty that its class
has a __getattr__ too, for the getter's AttributeError.  #absent says that an
instance has no such attribute, nor its class a __getattr__.  These are in #marks
too, name -> the classes marked, and not in #names: a store under the name takes
them away and leaves the rest.

So is WHAT A super() CALL FINDS, under #super: the class it starts from -> the
receiver's class -> name -> the Array a GrailSuperLookup puts its answers in.

So is HOW AN INSTANCE OF A PLAIN PYTHON CLASS IS MADE (#4069), which the class is
asked for each: under #plain, the classes whose instances object.__new__ makes
and no __del__ watches -> whether it takes arguments; under #noInit, those that
no program has assigned an __init__ to.

So is WHERE ``o.x = v'' PUTS ITS VALUE, under #stores: name -> class -> true for
an instance that takes it itself, #noMethod when the class has no method of the
name either, the selector of a property's ``@x.setter'' def, and false where
another property, a descriptor or a refusal may have a say, which the store asks
each time.

So is WHAT isinstance(o, C) ANSWERS, under #instances: C -> o's class -> true,
false, or #ask where it is not the same for every instance, or for good.

WHAT KEEPS A PLAN TRUE.  It is made only from a full load that has just answered
a plain bound method (noteLoad:of:name:).  A value of the instance's own is
asked for at each load.  A store on any class under the name empties the table
(forget:), and so do a store to __bases__, __class__ or
__getattribute__, a __set__ or __delete__ given to a descriptor's class, a pin
(BoundMethod class >> ___grailPinSelector___:in:, which every dispatcher and
deletion makes) and gc.collect(), since the table holds its classes.  And the
call checks that the VM still finds the selector where the plan says.

A FUNCTION OF A MODULE called through its handle, as after ``from m import f'',
is in the Array's second element (#3999): the BoundMethod -> an Array of the
selectors its calls with 0 to 3 arguments came to, then the class each was found
in.  A handle is one object for the session, and no store changes the function
it means, so only a pin or a collection ends what is known of it.  The handle of a
@classmethod or @staticmethod, bound to its class, is there too.

So is A METHOD OF A PYTHON CLASS called unbound, as in ``Base.__init__(self, a)''
(#3999): the UnboundMethod -> an Array of the compiled methods its calls on an
instance of the class came to, with 0 to 3 arguments after self and then with
keywords, and last which of them takes its arguments packed.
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
PyKnownCall class >> answerFor: aClass isInstanceOf: anotherClass [
	"What isinstance(o, anotherClass) came to for an o of aClass: true, false, #ask
	or nil (note:for:isInstanceOf:)."

	| table answers byClass |
	table := System __sessionStateAt: 29.
	table == nil ifTrue: [^ nil].
	answers := (table at: 1) at: #instances otherwise: nil.
	answers == nil ifTrue: [^ nil].
	byClass := answers at: anotherClass otherwise: nil.
	byClass == nil ifTrue: [^ nil].
	^ byClass at: aClass otherwise: nil

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> forget: aName [
	"A class is getting or losing a value of its own under aName.  Every class's
	plans go, for a subclass may have inherited the method.  When the name is only
	marked, as a class attribute or as absent, the marks of that name are all that
	goes: a program may store on a class attribute, ``C.count += 1'', any number
	of times."

	| table sym marks |
	table := System __sessionStateAt: 29.
	table == nil ifTrue: [^ self].
	sym := aName asString asSymbol.
	((table at: 1) at: #stores otherwise: nil)
		ifNotNil: [:stores | stores removeKey: sym otherwise: nil].
	marks := (table at: 1) at: #marks otherwise: nil.
	marks == nil ifFalse: [
		(marks removeKey: sym otherwise: nil) ifNotNil: [:classes |
			classes do: [:each |
				((table at: 1) at: each otherwise: nil)
					ifNotNil: [:byName | byName removeKey: sym otherwise: nil]]]].
	((#( #'__bases__' #'__class__' #'__getattribute__' #'__set__' #'__delete__' ) includesIdentical: sym)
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
PyKnownCall class >> mark: aName of: aClass as: aMark [

	| known byName marks |
	known := self tableToFill at: 1.
	byName := known at: aClass otherwise: nil.
	byName == nil ifTrue: [
		byName := IdentityKeyValueDictionary new.
		known at: aClass put: byName].
	byName size > 500 ifTrue: [^ self].
	byName at: aName put: aMark.
	marks := known at: #marks otherwise: nil.
	marks == nil ifTrue: [
		marks := IdentityKeyValueDictionary new.
		known at: #marks put: marks].
	(marks at: aName otherwise: nil)
		ifNil: [marks at: aName put: (IdentitySet with: aClass)]
		ifNotNil: [:classes | classes add: aClass]

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> markReadOf: aClass name: aSym [
	"Note that aClass's attribute aSym is being read in full, and answer the
	table noted in; or nil when aClass has as many names as it may.

	The name does not go in #names: false is true of any name, and a class
	attribute a program stores over and over would empty the table each time."

	| table known byName |
	table := self tableToFill.
	known := table at: 1.
	byName := known at: aClass class otherwise: nil.
	byName == nil ifTrue: [
		byName := IdentityKeyValueDictionary new.
		known at: aClass class put: byName].
	byName size > 500 ifTrue: [^ nil].
	byName at: aSym put: false.
	^ table

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> metaclassOf: aClass leaves: aSym [
	"Does the metaclass of aClass leave a read of its attribute aSym to the class?"

	| meta |
	meta := aClass @env1:___grailMetaclass___.
	^ meta == nil
		or: [(object @env1:___grailMetaclassDefinesGetattribute___: meta) not
			and: [(aClass @env1:___grailMetaclassPropertyEntry___: aSym) == nil
			and: [(meta @env1:___classChainRawLookup___: aSym) == nil
			and: [(meta @env1:___grailMetaclassClassAttr___: aSym) == nil]]]]

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> note: aBoolean for: anObject isInstanceOf: aClass [
	"isinstance(anObject, aClass) has just come to aBoolean.  Remember it when all
	instances of anObject's class get that answer: it is a plain Python class that
	says nothing of __class__, and aClass has no metaclass to ask, nor a check of
	its own but int's and float's, which look at the class alone."

	| cls owner fixed answers byClass |
	cls := anObject class.
	(cls inheritsFrom: PythonInstance) ifFalse: [^ self].
	(aClass isKindOf: Behavior) ifFalse: [^ self].
	owner := aClass class whichClassIncludesSelector: #'__instancecheck__:' environmentId: 1.
	fixed := (self takesMarks: cls name: #'__class__')
		and: [(owner == nil or: [owner == Integer class or: [owner == Float class]])
		and: [(aClass @env1:___grailMetaclass___) == nil
		and: [(anObject @env1:___declaresOwnClassAttr___: #'__class__') not
		and: [#( #'__class__' #'__getattribute__:' ) allSatisfy: [:sel | | home |
			home := cls whichClassIncludesSelector: sel environmentId: 1.
			home == nil or: [(home @env1:___grailIsPythonClass___) ~~ true]]]]]].
	answers := (self tableToFill at: 1) at: #instances otherwise: nil.
	(answers == nil or: [answers size > 1000]) ifTrue: [
		answers := IdentityKeyValueDictionary new.
		(self tableToFill at: 1) at: #instances put: answers].
	byClass := answers at: aClass otherwise: nil.
	(byClass == nil or: [byClass size > 500]) ifTrue: [
		byClass := IdentityKeyValueDictionary new.
		answers at: aClass put: byClass].
	byClass at: cls put: (fixed ifTrue: [aBoolean] ifFalse: [#ask])

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> noteAbsent: aSym in: anObject [
	"The full read of anObject's attribute aSym has found nothing, and its class
	has no __getattr__.

	Only for a plain Python object, whose own attributes the next read looks at
	before this."

	| cls |
	cls := anObject class.
	(self takesMarks: cls name: aSym) ifFalse: [^ self].
	self mark: aSym of: cls as: #absent.
	((self tableToFill at: 1) at: #names) add: #'__getattr__'

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> noteClassAttribute: aSym of: anObject in: aClass [
	"The full read of anObject's attribute aSym is about to end at what aClass
	answers to aSym, the getter of a class body's ``x = v''.  anObject is an
	instance of aClass, or aClass.

	Not for a class whose metaclass is not type's: the metaclass is asked about
	a read of the class."

	(self takesMarks: aClass name: aSym) ifFalse: [^ self].
	(anObject == aClass and: [(aClass @env1:___grailMetaclass___) ~~ nil]) ifTrue: [^ self].
	self mark: aSym of: anObject class as: #classAttribute

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> noteClassSideLoad: aBoundMethod of: anObject name: aSym [
	"A full load of anObject's attribute aSym has answered aBoundMethod, which is
	bound to anObject's class or to one it inherits from.  Remember it when it is a @classmethod or
	@staticmethod that a Python class defines with a def: not a function stored
	under the name, nor anything of a class that takes attribute reads over, nor a
	name the instance may hold in a slot.

	Not for a dunder, which a call of an instance's looks up on the type, nor for
	a class whose statement is still running."

	| cls sel owner |
	cls := anObject class.
	(aBoundMethod selector == aSym and: [(anObject isKindOf: Behavior) not]) ifFalse: [^ self].
	(aSym size > 2 and: [(aSym at: 1) == $_ and: [(aSym at: 2) == $_]]) ifTrue: [^ self].
	(cls whichClassIncludesSelector: #'___pyAttrLoad___:' environmentId: 1) == Object
		ifFalse: [^ self].
	(anObject @env1:___pySlotIndexFor___: aSym) = 0 ifFalse: [^ self].
	(cls @env1:___classBodyBindingRecord___) == nil ifFalse: [^ self].
	((cls @env1:___classChainRawLookup___: aSym) == nil
		and: [(cls @env1:___classAttrOverlayLookup___: cls name: aSym) == nil])
			ifFalse: [^ self].
	sel := ('_' , aSym asString , ':kw:') asSymbol.
	owner := cls class whichClassIncludesSelector: sel environmentId: 1.
	(owner ~~ nil and: [(owner thisClass @env1:___grailIsPythonClass___) == true])
		ifFalse: [^ self].
	self putPlan: aBoundMethod for: cls name: aSym

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> noteClassSideRead: aHandle of: aClass name: aSym in: aTable [
	"The full read of aClass's attribute aSym, which began with aTable in place,
	has answered the BoundMethod aHandle.  Remember it when it is a @classmethod
	or @staticmethod that a Python class defines with a def, which every read
	answers with this one handle; noteRead:of:name:in: says what is left out, and
	why.  Nor a dunder, some of which the full read makes up."

	| sel owner |
	(System __sessionStateAt: 29) == aTable ifFalse: [^ self].
	(aClass @env1:___classBodyBindingRecord___) == nil ifFalse: [^ self].
	(aHandle selector == aSym
		and: [aHandle receiver == aClass
			or: [(aHandle receiver isKindOf: Behavior)
				and: [aClass inheritsFrom: aHandle receiver]]]) ifFalse: [^ self].
	(aSym size > 2 and: [(aSym at: 1) == $_ and: [(aSym at: 2) == $_]]) ifTrue: [^ self].
	(aClass class whichClassIncludesSelector: #'___pyAttrLoad___:' environmentId: 1) == Object
		ifFalse: [^ self].
	((aClass @env1:___classChainRawLookup___: aSym) == nil
		and: [(aClass @env1:___classAttrOverlayLookup___: aClass name: aSym) == nil])
			ifFalse: [^ self].
	sel := ('_' , aSym asString , ':kw:') asSymbol.
	owner := aClass class whichClassIncludesSelector: sel environmentId: 1.
	(owner ~~ nil and: [(owner thisClass @env1:___grailIsPythonClass___) == true])
		ifFalse: [^ self].
	(self metaclassOf: aClass leaves: aSym) ifFalse: [^ self].
	((aTable at: 1) at: #names) add: aSym.
	((aTable at: 1) at: aClass class) at: aSym put: aHandle

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> noteLoad: aBoundMethod of: anObject name: aSym [
	"A full load of anObject's attribute aSym has just answered aBoundMethod.
	When that is a plain method of anObject's class, make the plan.

	None for a class or a module, whose attributes are not their class's
	methods; for a class that takes attribute reads over; for a name the
	instance may hold in a slot; or for a method something has been stored
	over.  Nor for a dunder any form of which is a built-in type's: the full load
	answers many of those itself, and may answer differently for the next
	instance.  Nor for the three dunders whose def binds the class, called from an
	instance or not."

	| cls varargs varargsHome unaryHome plan |
	"An inherited @staticmethod's handle is bound to the class that defines it."
	(aBoundMethod receiver == anObject class
		or: [(aBoundMethod receiver isKindOf: Behavior)
			and: [anObject class inheritsFrom: aBoundMethod receiver]])
		ifTrue: [^ self noteClassSideLoad: aBoundMethod of: anObject name: aSym].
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
	plan := Array new: 14.
	plan at: 5 put: (varargsHome == nil ifTrue: [nil] ifFalse: [varargs]).
	plan at: 10 put: varargsHome.
	plan at: 11 put: aSym.
	"A Python class's def has its _m:kw: form beside any other.  A built-in's may
	have a method for just this many arguments, which is not in the plan."
	plan at: 12 put: (varargsHome ~~ nil
		and: [(varargsHome @env1:___grailIsPythonClass___) == true]).
	plan at: 13 put: aBoundMethod pinGeneration.
	plan at: 14 put: (aBoundMethod boundTo: nil).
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
	(aSym size > 2 and: [(aSym at: 1) == $_ and: [(aSym at: 2) == $_]]) ifTrue: [
		(aSym == #'__new__' or: [aSym == #'__init_subclass__' or: [aSym == #'__class_getitem__']])
			ifTrue: [^ self].
		6 to: 10 do: [:i | | home |
			home := plan at: i.
			(home == nil or: [(home @env1:___grailIsPythonClass___) == true])
				ifFalse: [^ self]]].
	self putPlan: plan for: cls name: aSym

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> noteNoStoredInit: aClass [
	"No __init__ has been assigned to aClass or a base of it, so the one to run is
	what its instance finds.  Only for a class noted plain."

	| known classes |
	(known := System __sessionStateAt: 29) == nil ifTrue: [^ self].
	known := known at: 1.
	classes := known at: #plain otherwise: nil.
	(classes == nil or: [(classes at: aClass otherwise: nil) == nil]) ifTrue: [^ self].
	classes := known at: #noInit otherwise: nil.
	classes == nil ifTrue: [known at: #noInit put: (classes := IdentitySet new)].
	classes add: aClass

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> notePlain: aClass [
	"An instance of aClass has just been made by ``new'' alone, after Object >>
	___allocateInstance___:kw: found no __new__, nor a built-in type that fills its
	instances.  Remember it for the next one, and whether an argument is refused.

	Not for a class with a __del__, whose instances are watched; an abstract base
	class, whose abstract methods are counted each time; one a program may still be
	defining; or one that is not a plain Python instance's."

	| known classes |
	(aClass inheritsFrom: PythonInstance) ifFalse: [^ self].
	((aClass whichClassIncludesSelector: #'__del__' environmentId: 1) == nil
		and: [(aClass whichClassIncludesSelector: #'___grailFillNew___' environmentId: 1) == nil
		and: [(aClass @env1:___classBodyBindingRecord___) == nil
		and: [(aClass @env1:___dynamicClassAttr___: #'__del__') == nil
		and: [(aClass @env1:___grailAbcMetaclassInChain___) not]]]]) ifFalse: [^ self].
	known := self tableToFill at: 1.
	classes := known at: #plain otherwise: nil.
	(classes == nil or: [classes size > 1000]) ifTrue: [
		known at: #plain put: (classes := IdentityKeyValueDictionary new).
		(known at: #names) add: #'__new__'; add: #'__init__'; add: #'__del__'].
	classes at: aClass put: (aClass @env1:___grailInheritsObjectInitAndNew___) not

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> noteProperty: aSym of: anObject [
	"The full read of anObject's attribute aSym is about to run the getter of a
	@property, which is what the name is for every instance of its class.  Its
	AttributeError goes to the class's __getattr__, if there is one."

	(self takesMarks: anObject class name: aSym) ifFalse: [^ self].
	self mark: aSym of: anObject class as:
		(anObject @env1:___pyAttrHasGetattr___ ifTrue: [#guardedProperty] ifFalse: [#property]).
	((self tableToFill at: 1) at: #names) add: #'__getattr__'

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> notePropertyStore: aSym of: anObject [
	"object.__setattr__ is about to store anObject's attribute aSym through the
	setter of a @property.  Remember the selector of the ``@x.setter'' def, when
	the class whose ``x:'' the store runs has that def too; otherwise that the
	store has to be looked at."

	| cls def home |
	cls := anObject class.
	(anObject isKindOf: Behavior) ifTrue: [^ self].
	def := ('___propSetter_' , aSym asString , ':') asSymbol.
	home := cls whichClassIncludesSelector: def environmentId: 1.
	self noteStoreOf: aSym in: cls as: ((home ~~ nil
		and: [home == (cls whichClassIncludesSelector: (aSym asString , ':') asSymbol environmentId: 1)
		and: [(self takesMarks: cls name: aSym)
		and: [(anObject @env1:___grailPairEntry___: aSym setter: (aSym asString , ':') asSymbol) == #property]]])
			ifTrue: [def] ifFalse: [false])

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> noteRead: aHandle of: aClass name: aSym in: aTable [
	"The full read of aClass's attribute aSym, which began with aTable in place,
	has answered the UnboundMethod aHandle.  Remember it when it is what the
	class's own def, or a base's, reads as: not a function stored under the
	name, nor one a descriptor or the metaclass answered, which the next read
	has to ask again.

	Nor anything of a class whose statement is still running: the metaclass reads
	it, as ABCMeta does to find what is abstract, before the class has all that
	its body gives it."

	| owner |
	(System __sessionStateAt: 29) == aTable ifFalse: [^ self].
	(aClass @env1:___classBodyBindingRecord___) == nil ifFalse: [^ self].
	(aHandle selector == aSym
		and: [aHandle definingClass == aClass
			or: [aClass inheritsFrom: aHandle definingClass]]) ifFalse: [^ self].
	((aClass @env1:___classChainRawLookup___: aSym) == nil
		and: [(aClass @env1:___classAttrOverlayLookup___: aClass name: aSym) == nil])
			ifFalse: [^ self].
	owner := aClass class whichClassIncludesSelector: aSym environmentId: 1.
	(owner ~~ nil and: [object @env1:___grailIsClassAttrAccessorCategory___:
			(owner categoryOfSelector: aSym environmentId: 1)])
		ifTrue: [^ self].
	(self metaclassOf: aClass leaves: aSym) ifFalse: [^ self].
	((aTable at: 1) at: #names) add: aSym.
	((aTable at: 1) at: aClass class) at: aSym put: aHandle

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> noteStore: aSym of: anObject [
	"object.__setattr__ has just stored anObject's attribute aSym.  Note for its
	class whether the value went into the object and nothing else had a say: no
	property, no data descriptor, no name of Python's own."

	| cls plain |
	cls := anObject class.
	plain := (self takesMarks: cls name: aSym)
		and: [aSym size > 0
		and: [(aSym size > 2 and: [(aSym at: 1) == $_ and: [(aSym at: 2) == $_]]) not
		and: [((anObject @env1:___respondsTo___: aSym)
				and: [anObject @env1:___respondsTo___: (aSym asString , ':') asSymbol]) not
		and: [(anObject @env1:___instanceDataDescriptorFor___: aSym) == nil
		and: [(anObject @env1:___pySlotIndexFor___: aSym) ~= 0
			or: [(anObject dynamicInstVarAt: aSym) ~~ nil]]]]]].
	"#noMethod: the value cannot stand over a method either, for there is none."
	self noteStoreOf: aSym in: cls as: (plain and: [
		((cls ___grailAttributeHidesMethod___: aSym)
			or: [((Array with: aSym) , (cls @env1:___selectorFamilyFor___: aSym string: aSym asString))
				anySatisfy: [:sel | (cls class whichClassIncludesSelector: sel environmentId: 1) ~~ nil]])
				ifTrue: [true] ifFalse: [#noMethod]])

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> noteStoreOf: aSym in: aClass as: aMark [
	"Keep aMark for ___pyStoreAsBefore___:value: to find."

	| stores classes |
	stores := (self tableToFill at: 1) at: #stores otherwise: nil.
	(stores == nil or: [stores size > 1000]) ifTrue: [
		stores := IdentityKeyValueDictionary new.
		(self tableToFill at: 1) at: #stores put: stores].
	classes := stores at: aSym otherwise: nil.
	(classes == nil or: [classes size > 500]) ifTrue: [
		classes := IdentityKeyValueDictionary new.
		stores at: aSym put: classes].
	classes at: aClass put: aMark

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> noteSuper: pairs from: aClass of: anObject name: aSym [
	"``super().aSym'' in a method of aClass, on anObject, has just come to a
	compiled method.  The next one for an object of anObject's class starts with
	pairs, which the calls fill.

	An object that is a class is found under its metaclass, which no instance has.
	Not for __init_subclass__, whose lookup also asks for an assigned one; for a
	class whose statement is still running; or for a class over a C type, whose
	lookup goes on in C."

	| known byStart byReceiver byName receiver |
	(aSym == #'__init_subclass__' or: [anObject isKindOf: ShimForeignSubclass]) ifTrue: [^ self].
	receiver := (anObject isKindOf: Behavior) ifTrue: [anObject] ifFalse: [anObject class].
	(receiver @env1:___classBodyBindingRecord___) == nil ifFalse: [^ self].
	(receiver inheritsFrom: ShimForeignSubclass) ifTrue: [^ self].
	known := self tableToFill at: 1.
	byStart := known at: #super otherwise: nil.
	(byStart == nil or: [byStart size > 500]) ifTrue: [
		byStart := IdentityKeyValueDictionary new.
		known at: #super put: byStart].
	byReceiver := byStart at: aClass otherwise: nil.
	(byReceiver == nil or: [byReceiver size > 500]) ifTrue: [
		byReceiver := IdentityKeyValueDictionary new.
		byStart at: aClass put: byReceiver].
	byName := byReceiver at: anObject class otherwise: nil.
	byName == nil ifTrue: [
		byName := IdentityKeyValueDictionary new.
		byReceiver at: anObject class put: byName].
	(known at: #names) add: aSym.
	byName at: aSym put: pairs

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> on: anObject plan: aPlan table: aTable [

	^ self basicNew _on: anObject plan: aPlan table: aTable

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> putPlan: aPlan for: aClass name: aSym [

	| known byName |
	known := self tableToFill at: 1.
	(known at: #names) add: aSym.
	byName := known at: aClass otherwise: nil.
	byName == nil ifTrue: [
		byName := IdentityKeyValueDictionary new.
		known at: aClass put: byName].
	byName at: aSym put: aPlan

]

{ #category : 'Grail-Known Calls' }
PyKnownCall class >> rememberHandle: aBoundMethod count: nargs selector: aSelector home: aClass [
	"A call of the module or class function aBoundMethod with nargs arguments and no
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
PyKnownCall class >> rememberUnbound: aHandle of: aClass on: anObject count: nargs keywords: hasKeywords method: aMethod packed: isPacked [
	"The call of aHandle, an UnboundMethod of aClass, on anObject with nargs more
	arguments has come to aMethod, found without regard to anObject but that it is
	an instance of aClass.

	Only for a class of plain Python instances.  A built-in's method may refuse
	the object or take what it boxes, which is looked at on each call."

	| table handles found |
	(nargs > 3
		or: [(anObject isKindOf: aClass) not
		or: [aClass == PythonInstance or: [(aClass inheritsFrom: PythonInstance) not]]]) ifTrue: [^ self].
	table := self tableToFill.
	handles := table at: 2.
	(handles == nil or: [handles size > 2000]) ifTrue: [
		handles := IdentityKeyValueDictionary new.
		table at: 2 put: handles].
	found := handles at: aHandle otherwise: nil.
	found == nil ifTrue: [
		found := Array new: 6.
		handles at: aHandle put: found].
	found at: (hasKeywords ifTrue: [5] ifFalse: [nargs + 1]) put: aMethod.
	isPacked ifTrue: [found at: 6 put: aMethod]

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
PyKnownCall class >> takesMarks: aClass name: aSym [
	"May a read of the attribute aSym of aClass or its instances be marked?  For a
	plain Python class that is whole, and takes no attribute reads over."

	^ (aSym isKindOf: Symbol)
		and: [(aClass inheritsFrom: PythonInstance)
		and: [(aClass whichClassIncludesSelector: #'___pyAttrLoad___:' environmentId: 1) == Object
		and: [(aClass @env1:___classBodyBindingRecord___) == nil
		and: [(aClass inheritsFrom: ShimForeignSubclass) not
		and: [(Enum @env1:___grailRecordFor: aClass) == nil]]]]]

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

	^ (plan at: 14) boundTo: receiver

]

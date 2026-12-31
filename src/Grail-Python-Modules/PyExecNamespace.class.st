"What keeps a namespace and the scope its code is compiled against in step
(#3023, #3530, #3784, #2767).

exec() compiles source against a scope, a SymbolDictionary, and the code reads
and stores a global through its SymbolAssociation there.  That is as fast as
Smalltalk gets, and why the code does not go to the namespace the caller gave:
a dict (PyExecGlobals) or a module made by hand (PyExecModule).  In CPython that
IS the namespace, so a store on either side has to be seen from the other,
whenever it is made.

THE ASSOCIATION IS THE TRUTH for a name that has one, a ``slot'' here:
  * the owner's stores and deletes change the slot as well;
  * its reads of one name ask the slot;
  * its reads of all of them first take over what the compiled code has bound or
    deleted since (sync).
A name with no slot is in the owner alone, where compiled code finds it
(NameError class >> ___resolveDoitGlobal___:scope:).  The next exec gives it one.

CODE CALLS A BUILTIN DIRECTLY as long as no global has its name (#3794).  The
scope's ``___pyShadows___'' is nil until one may have, and this namespace from then
on; compiled code tests it at each use of a builtin's name.

The owner answers ___ownGlobalAt___:, ___ownGlobalAt___:put: and
___ownGlobalRemove___:, which work on its own storage and on nothing here.

slots, names and values run in step: the association, the Python name it stands
for, and the value it had when the owner last agreed with it.  collected is the
scope's size when the slots were last collected."
Class {
	#name : 'PyExecNamespace',
	#superclass : 'Object',
	#instVars : [
		'owner',
		'scope',
		'slots',
		'names',
		'values',
		'collected',
		'syncing',
		'seenVersion'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
PyExecNamespace class >> of: anOwner globals: aMapping [
	"globals() in the scope answers aMapping, which is anOwner or its
	``__dict__''."

	^ self new ___setOwner___: anOwner globals: aMapping

]

{ #category : 'Grail-Shadowed Builtins' }
PyExecNamespace >> ___calleeNamed___: aSymbol else: aBuiltinReceiver [
	"What a call of the builtin aSymbol is sent to: aBuiltinReceiver, unless a
	global has the name now."

	| value |
	value := self ___globalNamed___: aSymbol.
	value == nil ifTrue: [^ aBuiltinReceiver].
	^ PyShadowCallee on: value

]

{ #category : 'Grail-Shadowed Builtins' }
PyExecNamespace >> ___globalNamed___: aSymbol [
	"The global that hides the builtin aSymbol, or nil."

	| slot |
	slot := scope associationAt: (NameAst doitScopeNameFor: aSymbol) otherwise: nil.
	slot == nil ifFalse: [^ slot value].
	^ owner ___ownGlobalAt___: aSymbol asString

]

{ #category : 'Grail-Shadowed Builtins' }
PyExecNamespace >> ___noteBound___: aSymbol [
	"A global of the Python name aSymbol may be bound from now on."

	((builtins ___builtinNamespaceNames___) includes: aSymbol)
		ifTrue: [scope at: #'___pyShadows___' put: self]

]

{ #category : 'Grail-Private' }
PyExecNamespace >> ___setOwner___: anOwner globals: aMapping [

	owner := anOwner.
	scope := SymbolDictionary new.
	scope dynamicInstVarAt: #'___grailExecGlobals___' put: aMapping.
	scope dynamicInstVarAt: #'___grailNamespace___' put: self.
	scope at: #'___pyShadows___' put: nil.
	slots := OrderedCollection new.
	names := OrderedCollection new.
	values := OrderedCollection new.
	collected := scope size.
	syncing := false

]

{ #category : 'Grail-Slots' }
PyExecNamespace >> clear [
	"The owner is losing every name."

	self sync.
	1 to: slots size do: [:i |
		(slots at: i) value: nil.
		values at: i put: nil]

]

{ #category : 'Grail-Slots' }
PyExecNamespace >> collect [
	"Note the slots the scope has gained: compiling source makes one for each
	name it binds.  The ones the source binds come in its order (ModuleAst >>
	ensureModuleScope:), which is the order the owner gets them in."

	| known |
	known := IdentitySet withAll: slots.
	(scope dynamicInstVarAt: #'___grailBindingOrder___') ifNotNil: [:order |
		order do: [:key | | assoc |
			assoc := scope associationAt: key otherwise: nil.
			(assoc == nil or: [known includes: assoc]) ifFalse: [
				known add: assoc.
				self note: assoc value: nil]].
		scope dynamicInstVarAt: #'___grailBindingOrder___' put: nil].
	scope associationsDo: [:assoc |
		(known includes: assoc) ifFalse: [
			"The handles the compiler parks in the scope are no bindings."
			(NameAst ___isDoitHandle___: assoc key)
				ifFalse: [self note: assoc value: nil]]].
	collected := scope size

]

{ #category : 'Grail-Slots' }
PyExecNamespace >> note: anAssociation value: aValue [
	"anAssociation is a slot, and aValue is what the owner has under its name,
	nil when it has nothing."

	slots add: anAssociation.
	names add: (NameAst doitScopeNameToPythonName: anAssociation key).
	values add: aValue

]

{ #category : 'Grail-Accessing' }
PyExecNamespace >> scope [
	^ scope

]

{ #category : 'Grail-Slots' }
PyExecNamespace >> seed: aName value: aValue [
	"The owner has aName: give it a slot, unless it has one.

	Without a slot a name is still read, but more slowly, so one that Python
	source cannot spell gets none.  Judged by the first character and the length,
	since a slot too many does no harm."

	| c key assoc |
	(aName size between: 1 and: 255) ifFalse: [^ self].
	c := aName at: 1.
	(c == $_ or: [c isLetter]) ifFalse: [^ self].
	key := NameAst doitScopeNameFor: aName asSymbol.
	(scope associationAt: key otherwise: nil) == nil ifFalse: [^ self].
	scope at: key put: aValue.
	assoc := scope associationAt: key.
	self note: assoc value: aValue.
	self ___noteBound___: aName asSymbol.
	collected := collected + 1

]

{ #category : 'Grail-Accessing' }
PyExecNamespace >> seenVersion [
	"The owner's version when every name it had last got its slot, or nil."

	^ seenVersion

]

{ #category : 'Grail-Accessing' }
PyExecNamespace >> seenVersion: anInteger [
	seenVersion := anInteger

]

{ #category : 'Grail-Slots' }
PyExecNamespace >> slotToRead: aSymbol [
	"The slot to read aSymbol, a Python name, from.  nil when the owner has the
	answer itself, up to date.

	``_'' is read from the owner: the parser spells it several ways, each with a
	slot of its own (NameAst class >> ___isUnderscoreBinding___:)."

	| slot |
	syncing ifTrue: [^ nil].
	aSymbol == #'_' ifTrue: [self sync. ^ nil].
	slot := scope associationAt: aSymbol otherwise: nil.
	slot == nil ifFalse: [^ slot].
	(NameAst isReservedSmalltalkIdentifier: aSymbol) ifFalse: [^ nil].
	^ scope associationAt: (NameAst doitScopeNameFor: aSymbol) otherwise: nil

]

{ #category : 'Grail-Slots' }
PyExecNamespace >> slotToStore: aSymbol [
	"The slot a store under aSymbol, a Python name, changes as well, or nil."

	| slot |
	slot := scope associationAt: aSymbol otherwise: nil.
	slot == nil ifFalse: [^ slot].
	self ___noteBound___: aSymbol.
	(aSymbol == #'_' or: [NameAst isReservedSmalltalkIdentifier: aSymbol]) ifFalse: [^ nil].
	^ scope associationAt: (NameAst doitScopeNameFor: aSymbol) otherwise: nil

]

{ #category : 'Grail-Synchronizing' }
PyExecNamespace >> sync [
	"Hand the owner what compiled code has bound and deleted since the last time.

	The slots are compared with the values they had then: a test for each, and no
	lookup.  A store the owner made changed the slot and left the old value noted
	here, so it is looked at once more and found to be there."

	| changed |
	"One at a time: the owner's stores can ask for another."
	syncing ifTrue: [^ self].
	scope size == collected ifFalse: [self collect].
	1 to: slots size do: [:i |
		(slots at: i) value == (values at: i) ifFalse: [
			changed == nil ifTrue: [changed := OrderedCollection new].
			changed add: i]].
	changed == nil ifTrue: [^ self].
	self whileSyncing: [
		changed do: [:i | | name value |
			name := names at: i.
			value := (slots at: i) value.
			values at: i put: value.
			value == nil
				ifTrue: [owner ___ownGlobalRemove___: name]
				ifFalse: [
					(owner ___ownGlobalAt___: name) == value
						ifFalse: [owner ___ownGlobalAt___: name put: value]]]]

]

{ #category : 'Grail-Synchronizing' }
PyExecNamespace >> takeFromOwner [
	"The owner's storage was just changed under a key only it can match with a
	name: bring the slots into line."

	1 to: slots size do: [:i | | stored |
		(slots at: i) value == nil ifFalse: [
			stored := owner ___ownGlobalAt___: (names at: i).
			stored == (slots at: i) value ifFalse: [
				(slots at: i) value: stored.
				values at: i put: stored]]]

]

{ #category : 'Grail-Synchronizing' }
PyExecNamespace >> whileSyncing: aBlock [
	"Evaluate aBlock with no slot answering a read, so that the owner's methods
	work on its own storage alone."

	| was |
	was := syncing.
	syncing := true.
	^ aBlock ensure: [syncing := was]

]

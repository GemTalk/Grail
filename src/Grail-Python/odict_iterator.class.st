"CPython's odict_iterator: iter() and reversed() of an OrderedDict and of its
three views.  A port of odictiter_iternext (Objects/odictobject.c).

It walks the dict's own order list, PyDict's ``order'', and not a copy of it:
any change of the keys or of their order, move_to_end() included, makes the
next step raise ``OrderedDict mutated during iteration'', so the positions
cannot shift unseen.  As in CPython the next entry is found while the last one
is answered, and a change after the last entry goes unnoticed.

Instance variables:
  dict -- the OrderedDict, or nil once the iteration has ended or failed
  index -- 1-based position in the order list of the next entry, or nil when
          there is none
  kind -- 1 added for a reversed walk, 2 for the keys, 4 for the values
  startVersion -- the dict's ___version___ when this was made"
Class {
	#name : 'odict_iterator',
	#superclass : 'iterator',
	#instVars : [
		'dict',
		'index',
		'kind',
		'startVersion'
	],
	#category : 'Grail-Collections-Iterators'
}

{ #category : 'Grail-Instance Creation' }
odict_iterator class >> ___on: aPyDict kind: anInteger [
	^ self @env1:___new___ ___initOn: aPyDict kind: anInteger

]

{ #category : 'Grail-Iteration' }
odict_iterator >> ___advanceFrom___: aPosition [
	"Find the next entry at aPosition or beyond it."

	| order i step |
	order := dict ___order___.
	i := aPosition.
	step := (kind bitAnd: 1) == 1 ifTrue: [-1] ifFalse: [1].
	[i < 1 or: [i > order size]] whileFalse: [
		(order at: i) == nil ifFalse: [index := i. ^ self].
		i := i + step].
	index := nil

]

{ #category : 'Grail-Initialization' }
odict_iterator >> ___initOn: aPyDict kind: anInteger [
	dict := aPyDict.
	kind := anInteger.
	startVersion := aPyDict ___version___.
	self ___advanceFrom___: ((kind bitAnd: 1) == 1 ifTrue: [aPyDict ___order___ size] ifFalse: [1]).
	^ self

]

{ #category : 'Grail-Iterator Protocol' }
odict_iterator >> ___nextOrDrained___ [
	"See Object >> ___nextOrDrained___."

	^ self @env1:___next___: PythonLoopDrained

]

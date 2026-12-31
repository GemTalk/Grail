Extension { #name : 'dict_valueiterator' }

{ #category : 'Grail-Instance Creation' }
dict_valueiterator class >> ___on: aDict [
	"Create a new dict_valueiterator for the given dictionary"

	| iter valuesArray |
	iter := self ___new___.
	valuesArray := list ___new___.
	aDict @env0:valuesDo: [:value |
		valuesArray append: value
	].
	iter ___dict: aDict.
	iter ___values: valuesArray.
	iter ___position: 0.
	iter ___startVersion: ((aDict @env0:respondsTo: #'___version___')
		ifTrue: [aDict @env0:___version___] ifFalse: [nil]).
	^ iter

]

{ #category : 'Grail-Instance Creation' }
dict_valueiterator class >> _new_from: aDict _: pos [
	"Reconstruct a dict_valueiterator over aDict, resuming after `pos' consumed
	values.  Used by the pickle round-trip (see pickle.py's iterator tags): the
	values snapshot is re-derived from aDict (insertion order is stable) and the
	mutation-guard version re-baselined, so only (dict, position) round-trips.
	A single-underscore (Python-visible) name so pickle.py can call it."

	| iter |
	iter := self ___on: aDict.
	iter ___position: pos.
	^ iter

]

{ #category : 'Grail-Internal' }
dict_valueiterator >> ___dict: aDict [
	"Set the dictionary being iterated over"
	dict := aDict

]

{ #category : 'Grail-Iterator Protocol' }
dict_valueiterator >> ___next___: anEndClass [
	"Return the next value from the dictionary.  At the end, drop the
	dictionary as CPython does: a spent iterator does not keep it alive
	(#3694), and does not mind it changing."

	| size nextValue |
	dict @env0:== nil ifTrue: [anEndClass @env0:___signalEnd___].
	"The size of a dict exec() ran in is worth asking only now and then: it
	first looks at every global the running code may have bound (PyExecGlobals >>
	size).  So it is asked after 0, 1, 3, 7, ... steps and at the end.  A change
	made through the dict itself shows in the version at once."
	((startVersion @env0:== nil
		@env0:or: [(position @env0:bitAnd: position @env0:+ 1) @env0:== 0
		@env0:or: [position @env0:== (values @env0:size)]])
		@env0:and: [((dict @env0:size) @env0:= (values @env0:size)) @env0:not]) ifTrue: [
		RuntimeError ___signal___: 'dictionary changed size during iteration'].
	(startVersion @env0:notNil @env0:and: [((dict @env0:___version___) @env0:= startVersion) @env0:not]) ifTrue: [
		RuntimeError ___signal___: 'dictionary changed size during iteration'].
	size := values @env0:size.
	position := position @env0:+ 1.
	
	(position @env0:> size) ifTrue: [
		dict := values := nil.
		anEndClass @env0:___signalEnd___
	].
	
	nextValue := values @env0:at: position.
	^ nextValue

]

{ #category : 'Grail-Internal' }
dict_valueiterator >> ___position: anInteger [
	"Set the current position in the iteration"
	position := anInteger

]

{ #category : 'Grail-Internal' }
dict_valueiterator >> ___startVersion: anIntegerOrNil [
	"Snapshot of the dict's structural-mutation version at creation (nil for
	a non-PyDict dict that has no version counter)."
	startVersion := anIntegerOrNil

]

{ #category : 'Grail-Internal' }
dict_valueiterator >> ___values: valuesArray [
	"Set the values array (snapshot of values at iterator creation)"
	values := valuesArray

]

{ #category : 'Grail-Type' }
dict_valueiterator >> __class__ [
	"Return the Python type for dict_valueiterator"
	^ dict_valueiterator

]

{ #category : 'Grail-Iterator Protocol' }
dict_valueiterator >> __iter__ [
	"Return self (iterators are their own iterators)"
	^ self

]

{ #category : 'Grail-Iterator Protocol' }
dict_valueiterator >> __length_hint__ [
	"Values not yet produced -- CPython's dictiter_len; see
	dict_keyiterator>>__length_hint__ for why a size change zeroes it
	permanently and why the same-size version guard is not consulted."

	dict @env0:== nil ifTrue: [^ 0].
	((dict @env0:size) @env0:= (values @env0:size)) ifFalse: [^ 0].
	^ ((values @env0:size) @env0:- position) @env0:max: 0

]

{ #category : 'Grail-Iterator Protocol' }
dict_valueiterator >> __next__ [
	"The next item.  See ___next___:."

	^ self ___next___: StopIteration

]

{ #category : 'Grail-Pickle Support' }
dict_valueiterator >> __reduce__ [
	"CPython's dictiter_reduce: iter() over a list of the values still to come."

	^ self ___reduceOver___: self @env0:___remaining___

]

{ #category : 'Grail-Internal' }
dict_valueiterator >> _getstate [
	"Answer (dict, position) for pickling -- see pickle.py's iterator tags.
	A single-underscore (Python-visible) name so pickle.py can call it."

	dict @env0:== nil ifTrue: [
		^ tuple @env0:withAll: { PyDict ___new___. 0 }].
	^ tuple @env0:withAll: { dict. position }

]

Extension { #name : 'range_iterator' }

{ #category : 'Grail-Instance Creation' }
range_iterator class >> ___on: aCollection [
	"Create a new range_iterator for the given range (Interval).
	This is a Grail-internal method (triple underscore).
	Position starts at 0 (Python 0-based indexing)."

	| instance |
	instance := self ___new___.
	instance ___collection: aCollection.
	instance ___position: 0.
	^ instance

]

{ #category : 'Grail-Instance Creation' }
range_iterator class >> _new_from: aRange _: pos [
	"Reconstruct a range_iterator over aRange resuming at position `pos' --
	the pickle round-trip (pickle.py's ``G'' tag).  `pos' may point at or past
	the end, in which case the next __next__ stops immediately (position >=
	size), matching CPython's spent-iterator __reduce__ == (iter, (range,), n)."

	| instance |
	instance := self ___new___.
	instance ___collection: aRange.
	instance ___position: pos.
	^ instance

]

{ #category : 'Grail-Private' }
range_iterator >> ___collection: aCollection [
	"Set the collection being iterated over.
	This is a Grail-internal method (triple underscore)."

	collection := aCollection

]

{ #category : 'Grail-Iterator Protocol' }
range_iterator >> ___next___: anEndClass [
	"Return the next item from the range.
	If there are no further items, raise StopIteration.

	A range's next item is found from its three numbers.  Its size, which the
	general way below asks for twice, is a division."

	| size item |
	collection @env0:class == Interval ifTrue: [
		size := collection @env0:increment.
		item := collection @env0:begin @env0:+ (position @env0:* size).
		(size @env0:> 0
			ifTrue: [item @env0:> collection @env0:end]
			ifFalse: [item @env0:< collection @env0:end]) ifTrue: [
				anEndClass @env0:___signalEnd___].
		position := position @env0:+ 1.
		^ item].
	size := collection @env0:size.

	"Check if we've reached the end"
	(position @env0:>= size) ifTrue: [
		anEndClass @env0:___signalEnd___
	].

	"Get the item at current position (convert to 1-based Smalltalk index)"
	item := collection @env0:at: (position @env0:+ 1).

	"Increment position"
	position := position @env0:+ 1.

	^ item

]

{ #category : 'Grail-Private' }
range_iterator >> ___position: anInteger [
	"Set the current position.
	This is a Grail-internal method (triple underscore)."

	position := anInteger

]

{ #category : 'Grail-Iterator Protocol' }
range_iterator >> __length_hint__ [
	"Items not yet produced -- CPython's rangeiter_len.  operator.length_hint
	presizes with it, and the invariant it must satisfy is
	len(it) == len(list(it)), so the hint has to DECREASE with every __next__.
	len() on the underlying range is NOT the same thing: it stays at the
	original size forever (test_iterlen TestXrange/TestList test_invariant
	reported 0 here, because with no __length_hint__ at all
	operator.length_hint fell through to its default)."

	^ (collection @env0:size @env0:- position) @env0:max: 0

]

{ #category : 'Grail-Iterator Protocol' }
range_iterator >> __next__ [
	"The next item.  See ___next___:."

	^ self ___next___: StopIteration

]

{ #category : 'Grail-Pickle Support' }
range_iterator >> __reduce__ [
	"CPython's rangeiter_reduce: a range of the items still to come, and None
	for the state."

	| step first |
	step := collection step.
	first := collection start @env0:+ (position @env0:* step).
	^ self
		___reduceOver___: (range
			__new__: first
			_: first @env0:+ (((collection @env0:size @env0:- position) @env0:max: 0) @env0:* step)
			_: step)
		state: None

]

{ #category : 'Grail-Pickle Protocol' }
range_iterator >> __setstate__: state [
	"CPython's rangeiter_setstate: skip ``state'' more items, clipped to what
	is left -- it is RELATIVE to the current position (``next(it);
	it.__setstate__(2)'' leaves the iterator 3 items in), a negative value
	skips nothing, and a value past the end exhausts it.  ``state'' goes
	through __index__, so a float or str is CPython's TypeError.

	Unpickling an iterator is a BUILD with this state; without the method the
	state was dropped, and test_range's test_iterator_unpickle_compat, whose
	ranges start at -2**65, then walked ~2**65 items and timed out (#1380)."

	| n remaining |
	n := state ___asIndex___.
	remaining := (collection @env0:size @env0:- position) @env0:max: 0.
	n := (n @env0:max: 0) @env0:min: remaining.
	position := position @env0:+ n.
	^ None

]

{ #category : 'Grail-Pickle Protocol' }
range_iterator >> _getstate [
	"Answer (start, stop, step, position) for pickling -- see pickle.py's
	range-iterator ``G'' tag.  CPython's range_iterator __reduce__ is
	(iter, (range(start, stop, step),), index); the four Smalltalk Integers
	let pickle.py rebuild range(start, stop, step) and resume at `position'.
	A plain Python-visible method (no ___ prefix) so pickle.py can call it,
	the same convention as list_iterator/seq_iterator _getstate."

	^ tuple @env0:withAll: { collection start. collection stop. collection step. position }

]

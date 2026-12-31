Extension { #name : 'list_iterator' }

{ #category : 'Grail-Instance Creation' }
list_iterator class >> ___on: aCollection [
	"Create a FORWARD list_iterator over the collection (position 0)."

	^ self _new_from: aCollection _: 0 _: false _: false

]

{ #category : 'Grail-Instance Creation' }
list_iterator class >> ___onReverse: aCollection [
	"Create a REVERSE list_iterator over the collection, sharing it (so a
	later mutation of the list is reflected, matching CPython's
	list_reverseiterator).  Position starts at the last index."

	^ self _new_from: aCollection _: (aCollection @env0:size @env0:- 1)
		_: true _: (aCollection @env0:size @env0:= 0)

]

{ #category : 'Grail-Instance Creation' }
list_iterator class >> _new_from: aCollection _: pos _: rev _: exh [
	"Reconstruct a list_iterator with an explicit state (used by iter()/
	reversed() and by pickle round-trip -- see pickle.py's iterator tags)."

	| instance |
	instance := self ___new___.
	instance ___setState: aCollection _: pos _: rev _: exh.
	^ instance

]

{ #category : 'Grail-Iterator Protocol' }
list_iterator >> ___next___: anEndClass [
	"Return the next item; StopIteration at the end.  At the end it drops the
	list, as CPython clears it_seq, so a spent iterator does not keep the list
	alive (#3694), and sets exhausted: once spent it stays spent, so appending
	to the list afterwards does not revive it (list_tests test_exhausted_iterator,
	test_tier2_invalidates_iterator).  Reverse iteration walks the shared
	collection from the last index down (list_reverseiterator)."

	| item |
	exhausted ifTrue: [anEndClass @env0:___signalEnd___].
	reverse
		ifTrue: [
			"CPython's listreviter_next yields only while the index is BOTH
			non-negative AND still inside the shared list.  The upper bound is
			not redundant: the list can SHRINK under a reverse iterator, and
			then indexing it is an OffsetError (error 2003) escaping as a
			Smalltalk error rather than a StopIteration -- ``it = reversed(d);
			next(it); next(it); d[1:] = []; list(it)'' (test_iterlen
			TestListReversed test_mutation).  It is the same predicate
			__length_hint__ uses, so a hint of 0 and an immediate stop always
			agree."
			((position @env0:< 0)
				or: [position @env0:>= (collection @env0:size)]) ifTrue: [
				exhausted := true.
				collection := nil.
				anEndClass @env0:___signalEnd___].
			item := collection @env0:at: (position @env0:+ 1).
			position := position @env0:- 1.
			^ item]
		ifFalse: [
			(position @env0:>= (collection @env0:size)) ifTrue: [
				self ___spent___.
				anEndClass @env0:___signalEnd___].
			item := collection @env0:at: (position @env0:+ 1).
			position := position @env0:+ 1.
			^ item]

]

{ #category : 'Grail-Private' }
list_iterator >> ___setState: aCollection _: pos _: rev _: exh [
	"Set the full iterator state (collection, 0-based next index, reverse
	flag, exhausted flag)."

	collection := aCollection.
	position := pos.
	reverse := rev.
	exhausted := exh

]

{ #category : 'Grail-Private' }
list_iterator >> ___spent___ [
	"Nothing is left of a forward walk.  Lets the collection go, and keeps in its
	place the one thing __reduce__ still asks: that it was a bytearray."

	exhausted := true.
	collection := (collection @env0:isKindOf: bytearray)
		ifTrue: [#'___bytearray___']
		ifFalse: [nil]

]

{ #category : 'Grail-Iterator Protocol' }
list_iterator >> __length_hint__ [
	"Count of items not yet produced (operator.length_hint presizes with it).
	Zero for a spent iterator.

	Forward (CPython listiter_len): collection size - position.

	Reverse (CPython listreviter_len): position + 1, but ONLY while position is
	still WITHIN the shared -- and possibly shrunken -- collection; once the
	list has been truncated past the current position there is nothing left to
	produce.  ``d = list(range(10)); it = reversed(d); next(it); next(it);
	d[1:] = []'' must report 0, not 8 (test_iterlen TestListReversed
	test_mutation), and that is also what keeps len(it) == len(list(it))."

	exhausted ifTrue: [^ 0].
	reverse ifTrue: [
		(position @env0:< (collection @env0:size)) ifFalse: [^ 0].
		^ (position @env0:+ 1) @env0:max: 0].
	^ (collection @env0:size @env0:- position) @env0:max: 0

]

{ #category : 'Grail-Iterator Protocol' }
list_iterator >> __next__ [
	"The next item.  See ___next___:."

	^ self ___next___: StopIteration

]

{ #category : 'Grail-Pickle Support' }
list_iterator >> __reduce__ [
	"CPython's listiter_reduce / listreviter_reduce.  Measured on 3.14.6:

	    iter([1,2]).__reduce__()        -> (iter, ([1, 2],), 0)
	    it = iter([1,2,3]); next(it)    -> (iter, ([1, 2, 3],), 1)
	    a spent forward iterator        -> (iter, ([],))
	    reversed([1,2,3]).__reduce__()  -> (reversed, ([1, 2, 3],), 2)
	    a spent reverse iterator        -> (reversed, ([],))

	THREE THINGS THE SHAPE SAYS.  The callable differs by direction -- iter
	for forward, reversed for backward.  A SPENT iterator answers a
	two-element tuple over an EMPTY list and no position at all, which is how
	CPython pickles ``there is nothing left'' without having to encode an
	index that would be wrong after the list changed.  And a live one hands
	back the WHOLE collection plus the index, not the remainder, so the
	reconstructed iterator shares the list's identity semantics.

	A bytearray's iterator is one of these too, and its spent form is over an
	empty TUPLE (bytearrayiter_reduce)."

	| source |
	(exhausted or: [reverse and: [position @env0:< 0]]) ifTrue: [
		source := collection @env0:== #'___bytearray___'
			ifTrue: [tuple @env0:new]
			ifFalse: [list ___new___].
		reverse ifFalse: [^ self ___reduceOver___: source].
		^ tuple @env0:withAll: {
			self ___builtinNamed___: #'reversed'.
			tuple @env0:withAll: { source } }].
	reverse ifFalse: [^ self ___reduceOver___: collection state: position].
	^ tuple @env0:withAll: {
		self ___builtinNamed___: #'reversed'.
		tuple @env0:withAll: { collection }.
		position }

]

{ #category : 'Grail-Pickle Support' }
list_iterator >> __setstate__: aState [
	"CPython's listiter_setstate and listreviter_setstate: the next index.  Past
	the end is the end; before the start leaves nothing, forward and reverse
	alike.  A spent iterator stays spent."

	| index |
	index := self ___stateIndex___: aState.
	exhausted ifTrue: [^ None].
	reverse
		ifTrue: [position := (index @env0:max: -1) @env0:min: collection @env0:size @env0:- 1]
		ifFalse: [
			index @env0:< 0
				ifTrue: [self ___spent___]
				ifFalse: [position := index @env0:min: collection @env0:size]].
	^ None

]

{ #category : 'Grail-Private' }
list_iterator >> _getstate [
	"Answer this iterator's state as a tuple (collection, position, reverse,
	exhausted) for pickling -- see pickle.py's iterator tags.  A plain
	Python-visible method (no ``___'' prefix) so pickle.py can call it."

	^ tuple @env0:withAll: {
		exhausted ifTrue: [list ___new___] ifFalse: [collection].
		position. reverse. exhausted }

]

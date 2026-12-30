"Python zip type: the LAZY iterator returned by zip(*iterables).

Each __next__ pulls one item from every source iterator and yields the
tuple; the first exhausted source stops the whole zip.  Laziness
matters: zip(count(), count(1)) over infinite sources must not
materialize (test_itertools OOM-killed the session when zip was eager).

Instance variables:
  sources - Array of underlying iterators (already __iter__-ed)
  strict  - true when zip(..., strict=True) demands equal lengths

"
Class {
	#name : 'zip_iterator',
	#superclass : 'iterator',
	#instVars : [
		'sources',
		'strict'
	],
	#category : 'Grail-Collections-Iterators'
}

{ #category : 'Grail-Iterator Protocol' }
zip_iterator >> ___nextOrDrained___ [
	"See Object >> ___nextOrDrained___.  A subclass may override __next__, and
	``strict=True'' has to know which source ran out: both take the default."

	| items |
	(self class == zip_iterator and: [strict ~~ true]) ifFalse: [
		^ super ___nextOrDrained___].
	sources isEmpty ifTrue: [PythonLoopDrained ___signal___].
	items := Array new: sources size.
	1 to: sources size do: [:i |
		items at: i put: (sources at: i) ___nextOrDrained___].
	^ tuple withAll: items

]

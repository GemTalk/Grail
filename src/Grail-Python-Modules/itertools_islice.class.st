"Python itertools.islice (islice_next).

count is how many items were read and next the place of the one to answer; stop
is nil for none.  source is nil once the slice has ended, which lets go of the
iterator it read."
Class {
	#name : 'itertools_islice',
	#superclass : 'itertools_iterator',
	#instVars : [
		'count',
		'next',
		'source',
		'step',
		'stop'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools_islice class >> ___construct___: positional kw: keywords [
	| arguments start stop step instance |
	arguments := self ___arguments___: positional kw: keywords atLeast: 2 atMost: 4.
	start := 0.
	step := 1.
	arguments size = 2
		ifTrue: [stop := self ___stop___: (arguments at: 2)]
		ifFalse: [
			(arguments at: 2) == None ifFalse: [start := self ___place___: (arguments at: 2)].
			stop := self ___stop___: (arguments at: 3)].
	(start < 0 or: [stop ~~ nil and: [stop < 0]]) ifTrue: [
		^ ValueError @env1:___signal___:
			'Indices for islice() must be None or an integer: 0 <= x <= sys.maxsize.'].
	(arguments size = 4 and: [(arguments at: 4) ~~ None]) ifTrue: [
		step := self ___place___: (arguments at: 4)].
	step < 1 ifTrue: [
		^ ValueError @env1:___signal___: 'Step for islice() must be a positive integer or None.'].
	instance := self @env1:___new___.
	instance ___source___: (self ___iter___: (arguments at: 1)) start: start stop: stop step: step.
	^ instance

]

{ #category : 'Grail-Introspection' }
itertools_islice class >> ___docText___ [
	^ 'islice(iterable, stop) --> islice object
islice(iterable, start, stop[, step]) --> islice object

Return an iterator whose next() method returns selected values from an
iterable.  If start is specified, will skip all preceding elements;
otherwise, start defaults to zero.  Step defaults to one.  If
specified as another value, step determines how many values are
skipped between successive calls.  Works like a slice() on a list
but returns an iterator.'

]

{ #category : 'Grail-Arguments' }
itertools_islice class >> ___place___: anObject [
	"anObject as an index, or -1 for what is not one: CPython drops the error and
	reports its own."

	anObject class == SmallInteger ifTrue: [^ anObject].
	^ [self ___ssize___: anObject] on: BaseException do: [:ex | ex return: -1]

]

{ #category : 'Grail-Arguments' }
itertools_islice class >> ___stop___: anObject [
	"The stop argument, nil for None."

	| stop |
	anObject == None ifTrue: [^ nil].
	stop := self ___place___: anObject.
	stop = -1 ifTrue: [
		^ ValueError @env1:___signal___:
			'Stop argument for islice() must be None or an integer: 0 <= x <= sys.maxsize.'].
	^ stop

]

{ #category : 'Grail-Iterator Protocol' }
itertools_islice >> ___advance___ [
	| from item |
	source == nil ifTrue: [PythonLoopDrained ___signal___].
	from := source.
	[[count < next] whileTrue: [
		from ___nextOrDrained___.
		count := count + 1].
	(stop ~~ nil and: [count >= stop]) ifTrue: [PythonLoopDrained ___signal___].
	item := from ___nextOrDrained___]
		on: BaseException do: [:ex |
			source := nil.
			ex pass].
	count := count + 1.
	next := next + step.
	(stop ~~ nil and: [next > stop]) ifTrue: [next := stop].
	^ item

]

{ #category : 'Grail-Initialization' }
itertools_islice >> ___source___: anIterator start: aStart stop: aStopOrNil step: aStep [
	source := anIterator.
	next := aStart.
	stop := aStopOrNil.
	step := aStep.
	count := 0

]

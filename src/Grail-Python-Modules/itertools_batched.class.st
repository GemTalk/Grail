"Python itertools.batched: tuples of up to n items (batched_next)."
Class {
	#name : 'itertools_batched',
	#superclass : 'itertools_iterator',
	#instVars : [
		'size',
		'source',
		'strict'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
itertools_batched class >> ___construct___: positional kw: keywords [
	"strict is keyword-only, which TypeError's reader of a signature does not
	know: a third positional argument is refused before it.  n is checked
	before the iterable."

	| arguments size strict instance |
	(positional size = 3 and: [keywords isNil or: [keywords isEmpty]]) ifTrue: [
		^ TypeError @env1:___signal___: 'batched() takes exactly 2 positional arguments (3 given)'].
	arguments := TypeError ___argumentsOf___: positional keywords: keywords
		named: #('iterable' 'n' 'strict') positionalOnly: 0 required: 2 for: 'batched'.
	size := self ___ssize___: (arguments at: 2).
	strict := (arguments at: 3) ~~ nil and: [(arguments at: 3) @env1:___isTruthy___].
	size < 1 ifTrue: [^ ValueError @env1:___signal___: 'n must be at least one'].
	instance := self @env1:___new___.
	instance ___source___: (self ___iter___: (arguments at: 1)) size: size strict: strict.
	^ instance

]

{ #category : 'Grail-Introspection' }
itertools_batched class >> ___docText___ [
	^ 'Batch data into tuples of length n. The last batch may be shorter than n.

Loops over the input iterable and accumulates data into tuples
up to size n.  The input is consumed lazily, just enough to
fill a batch.  The result is yielded as soon as a batch is full
or when the input iterable is exhausted.

    >>> for batch in batched(''ABCDEFG'', 3):
    ...     print(batch)
    ...
    (''A'', ''B'', ''C'')
    (''D'', ''E'', ''F'')
    (''G'',)

If "strict" is True, raises a ValueError if the final batch is shorter
than n.'

]

{ #category : 'Grail-Iterator Protocol' }
itertools_batched >> ___advance___ [
	"The batch grows as items arrive when n is large, for n may be sys.maxsize.
	A source that raises, or a short batch when strict, ends the iterator for
	good; a short last batch does not, and the next call asks the source again."

	| batch count from |
	source == nil ifTrue: [PythonLoopDrained ___signal___].
	from := source.
	batch := tuple new: (size min: 1000).
	count := 0.
	[[count < size] whileTrue: [ | item |
		item := from ___nextOrDrained___.
		count := count + 1.
		batch at: count put: item]]
			on: BaseException do: [:ex |
				(count > 0 and: [ex class == PythonLoopDrained]) ifFalse: [
					source := nil.
					ex pass].
				strict ifTrue: [
					source := nil.
					ValueError @env1:___signal___: 'batched(): incomplete batch'].
				ex return: nil].
	count < batch size ifTrue: [batch size: count].
	^ batch immediateInvariant

]

{ #category : 'Grail-Initialization' }
itertools_batched >> ___source___: anIterator size: anInteger strict: aBoolean [
	source := anIterator.
	size := anInteger.
	strict := aBoolean

]

Extension { #name : 'itertools' }

{ #category : 'Grail-Docstrings' }
itertools class >> ___methodDocTable___ [
	"CPython 3.14's __doc__ for the module's one function; the other names are
	types."

	^ (KeyValueDictionary @env0:new)
		@env0:at: 'tee' put: 'Returns a tuple of n independent iterators.';
		@env0:yourself

]

{ #category : 'Grail-Built-in Functions' }
itertools >> _tee: positional kw: keywords [
	"tee(...) with any other number of arguments."

	TypeError @env0:___refuseKeywordsIn___: keywords for: 'itertools.tee'.
	positional @env0:size @env0:= 0 ifTrue: [
		^ TypeError ___signal___: 'tee expected at least 1 argument, got 0'].
	positional @env0:size @env0:> 2 ifTrue: [
		^ TypeError ___signal___: 'tee expected at most 2 arguments, got '
			@env0:, positional @env0:size @env0:printString].
	^ positional @env0:size @env0:= 1
		ifTrue: [self tee: (positional @env0:at: 1)]
		ifFalse: [self tee: (positional @env0:at: 1) _: (positional @env0:at: 2)]

]

{ #category : 'Grail-Initialization' }
itertools >> initialize [
	self @env0:at: #'__doc__' put: 'Functional tools for creating and using iterators.

Infinite iterators:
count(start=0, step=1) --> start, start+step, start+2*step, ...
cycle(p) --> p0, p1, ... plast, p0, p1, ...
repeat(elem [,n]) --> elem, elem, elem, ... endlessly or up to n times

Iterators terminating on the shortest input sequence:
accumulate(p[, func]) --> p0, p0+p1, p0+p1+p2
batched(p, n) --> [p0, p1, ..., p_n-1], [p_n, p_n+1, ..., p_2n-1], ...
chain(p, q, ...) --> p0, p1, ... plast, q0, q1, ...
chain.from_iterable([p, q, ...]) --> p0, p1, ... plast, q0, q1, ...
compress(data, selectors) --> (d[0] if s[0]), (d[1] if s[1]), ...
dropwhile(predicate, seq) --> seq[n], seq[n+1], starting when predicate fails
groupby(iterable[, keyfunc]) --> sub-iterators grouped by value of keyfunc(v)
filterfalse(predicate, seq) --> elements of seq where predicate(elem) is False
islice(seq, [start,] stop [, step]) --> elements from
       seq[start:stop:step]
pairwise(s) --> (s[0],s[1]), (s[1],s[2]), (s[2], s[3]), ...
starmap(fun, seq) --> fun(*seq[0]), fun(*seq[1]), ...
tee(it, n=2) --> (it1, it2 , ... itn) splits one iterator into n
takewhile(predicate, seq) --> seq[0], seq[1], until predicate fails
zip_longest(p, q, ...) --> (p[0], q[0]), (p[1], q[1]), ...

Combinatoric generators:
product(p, q, ... [repeat=1]) --> cartesian product
permutations(p[, r])
combinations(p, r)
combinations_with_replacement(p, r)
'.
	self @env0:at: #'_grouper' put: itertools__grouper.
	self @env0:at: #'_tee' put: itertools__tee.
	self @env0:at: #'_tee_dataobject' put: itertools__tee_dataobject.
	self @env0:at: #'accumulate' put: itertools_accumulate.
	self @env0:at: #'batched' put: itertools_batched.
	self @env0:at: #'chain' put: itertools_chain.
	self @env0:at: #'combinations' put: itertools_combinations.
	self @env0:at: #'combinations_with_replacement' put: itertools_combinations_with_replacement.
	self @env0:at: #'compress' put: itertools_compress.
	self @env0:at: #'count' put: itertools_count.
	self @env0:at: #'cycle' put: itertools_cycle.
	self @env0:at: #'dropwhile' put: itertools_dropwhile.
	self @env0:at: #'filterfalse' put: itertools_filterfalse.
	self @env0:at: #'groupby' put: itertools_groupby.
	self @env0:at: #'islice' put: itertools_islice.
	self @env0:at: #'pairwise' put: itertools_pairwise.
	self @env0:at: #'permutations' put: itertools_permutations.
	self @env0:at: #'product' put: itertools_product.
	self @env0:at: #'repeat' put: itertools_repeat.
	self @env0:at: #'starmap' put: itertools_starmap.
	self @env0:at: #'takewhile' put: itertools_takewhile.
	self @env0:at: #'zip_longest' put: itertools_zip_longest

]

{ #category : 'Grail-Built-in Functions' }
itertools >> tee: anIterable [
	^ self tee: anIterable _: 2

]

{ #category : 'Grail-Built-in Functions' }
itertools >> tee: anIterable _: n [
	"tee(iterable, n=2): n independent iterators over iterable, as a tuple
	(itertools_tee_impl)."

	| count result |
	count := itertools_iterator @env0:___ssize___: n.
	count @env0:< 0 ifTrue: [^ ValueError ___signal___: 'n must be >= 0'].
	count @env0:= 0 ifTrue: [^ tuple @env0:new].
	result := Array @env0:new: count.
	result @env0:at: 1 put: (itertools__tee @env0:___on: (itertools_iterator @env0:___iter___: anIterable)).
	2 @env0:to: count do: [:i |
		result @env0:at: i put: (result @env0:at: i @env0:- 1) @env0:___copy___].
	^ tuple @env0:withAll: result

]

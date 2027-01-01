Extension { #name : 'iterator' }

{ #category : 'Grail-Instance Creation' }
iterator class >> value: positional value: keywords [
	"``type(iter([]))()'' -- CPython's iterator types cannot be constructed
	from Python: ``cannot create 'list_iterator' instances''.  Grail's used to
	build an empty, unusable object instead.  test_struct's
	test_uninstantiable asks exactly this of the unpack iterator, which Grail
	backs with a list_iterator.  Grail builds its iterators from Smalltalk,
	never through this call.

	NAMED, not every subclass: ``enumerate'' is an iterator here too and is a
	real, constructible type, as are the map/filter/zip stand-ins.  Anything
	not listed is called the ordinary way."

	(#(#'list_iterator' #'tuple_iterator' #'str_iterator' #'set_iterator'
		#'range_iterator' #'dict_keyiterator' #'dict_valueiterator'
		#'dict_itemiterator' #'seq_iterator' #'callable_iterator'
		#'odict_iterator')
			@env0:includes: self @env0:name) ifFalse: [
				^ super value: positional value: keywords].
	^ TypeError ___signal___: ('cannot create ''' @env0:,
		(self @env1:__name__) @env0:asString @env0:, ''' instances')

]

{ #category : 'Grail-Pickle Support' }
iterator >> ___builtinNamed___: aSymbol [
	"The builtins callable that RECONSTRUCTS this iterator, for __reduce__.

	CPython names the TYPE -- ``(<class 'map'>, (func, it))'' -- because in
	CPython map IS the type and builtins.map resolves to it. In Grail the two
	are separate: map() is a BoundMethod on the builtins module and the instance
	it answers is a map_iterator. Naming the class here would not pickle, because
	pickle saves a class by module+name and there is no builtins.map_iterator to
	resolve on the way back in; that is exactly the failure this fixes, reported
	as ``Can't pickle <class 'map_iterator'>: module '__main__' not found''.

	So the CALLABLE is named instead, which is the same object CPython ends up
	calling and pickles by reference as builtins.map. Reconstruction re-enters
	map()/filter()/zip() with the SOURCE ITERATORS, and iter() answers an
	iterator unchanged, so a partially consumed position survives the round trip
	-- which is what check_iter_pickle resumes and compares.

	A RUNNING exec()/eval() MAY HAVE REPLACED BUILTINS, and then this has to
	read the replacement: CPython's list_iterator.__reduce__ calls
	_PyEval_GetBuiltin on the name, which looks in the FRAME's builtins, so
	``eval('x.__reduce__()', {'__builtins__': {}, 'x': iter([1,2])})'' raises
	AttributeError for the missing name rather than answering the real iter.
	The AttributeError carries the bare name, which is what CPython's
	_PyEval_GetBuiltin produces and what the test matches on."

	| b override |
	b := importlib @env0:___builtinsModuleOrNil___.
	override := (Python @env0:at: #builtins) @env1:instance
		@env1:___grailBuiltinsOverride___.
	override @env0:isNil ifFalse: [
		^ (Python @env0:at: #builtins) @env1:instance
			@env1:___lookUpInBuiltinsOverride___: aSymbol @env0:asString
			ifAbsent: [AttributeError @env1:___signal___: aSymbol @env0:asString]].
	^ b @env1:___pyAttrLoad___: aSymbol

]

{ #category : 'Grail-Pickle Support' }
iterator >> ___reduceOver___: aSource [
	"``(iter, (aSource,))'', the reduction of an iterator with no index to
	restore: iter() called on aSource again."

	^ tuple @env0:withAll: {
		self ___builtinNamed___: #'iter'.
		tuple @env0:withAll: { aSource } }

]

{ #category : 'Grail-Pickle Support' }
iterator >> ___reduceOver___: aSource state: aState [
	"``(iter, (aSource,), aState)'': iter() called on aSource again, and
	__setstate__ with aState on what it answers."

	^ tuple @env0:withAll: {
		self ___builtinNamed___: #'iter'.
		tuple @env0:withAll: { aSource }.
		aState }

]

{ #category : 'Grail-Pickle Support' }
iterator >> ___stateIndex___: aState [
	"The index an iterator's __setstate__ is given, as CPython's
	PyLong_AsSsize_t reads it: an int, bool or int subclass, and nothing else --
	it does not ask for __index__."

	| index |
	((aState @env0:isKindOf: Integer) @env0:or: [(aState @env0:isKindOf: Boolean)
		@env0:or: [aState @env0:isKindOf: AbstractPyInt]]) ifFalse: [
			^ TypeError ___signal___: 'an integer is required'].
	index := aState ___asIndex___.
	(index @env0:between: -16r8000000000000000 and: 16r7FFFFFFFFFFFFFFF) ifFalse: [
		^ OverflowError ___signal___: 'Python int too large to convert to C ssize_t'].
	^ index

]

{ #category : 'Grail-Private' }
iterator >> ___strictExhausted___: anIndex sources: srcs name: aName [
	"CPython's ``check:'' label in zip_next (bltinmodule.c), shared by zip
	and map -- both grew a ``strict='' keyword and both implement it the
	same way.  anIndex is the 1-based position of the source that just
	raised StopIteration.

	If it is NOT the first source, the earlier ones supplied an item this
	round, so this one is short.  If it IS the first, the zip may simply be
	over -- but only if every OTHER source is also exhausted, so each is
	pulled once to find out.  Anything that is not StopIteration (a source
	raising its own error) propagates untouched, which is what
	test_builtin''s test_zip_strict_error_handling checks: it interleaves a
	deliberately-raising iterator with short ones and pins which exception
	wins at each length.

	Answers nothing -- every path signals."

	| stopped |
	anIndex @env0:> 1 ifTrue: [
		ValueError ___signal___:
			(self ___strictMessage___: aName argument: anIndex relation: 'shorter')].
	2 @env0:to: srcs @env0:size do: [:j |
		stopped := false.
		[(srcs @env0:at: j) @env0:___nextOrDrained___] @env0:on: PythonLoopDrained do: [:ex |
			stopped := true.
			ex @env0:return: nil].
		stopped ifFalse: [
			ValueError ___signal___:
				(self ___strictMessage___: aName argument: j relation: 'longer')]].
	StopIteration @env0:___signalEnd___

]

{ #category : 'Grail-Private' }
iterator >> ___strictMessage___: aName argument: anIndex relation: aRelation [
	"CPython's wording, down to the singular/plural of the reference
	argument: ``zip() argument 2 is shorter than argument 1'' but
	``zip() argument 3 is shorter than arguments 1-2''."

	| prev |
	prev := anIndex @env0:- 1.
	^ aName @env0:, '() argument ' @env0:, anIndex @env0:printString
		@env0:, ' is ' @env0:, aRelation @env0:, ' than argument'
		@env0:, (prev @env0:= 1 ifTrue: [' '] ifFalse: ['s 1-'])
		@env0:, prev @env0:printString

]

{ #category : 'Grail-Type Information' }
iterator >> __class__ [
	"Return the class of this iterator."

	^ self @env0:class

]

{ #category : 'Grail-Iterator Protocol' }
iterator >> __iter__ [
	"Return the iterator object itself.
	This is required to allow iterators to be used with the for statement."

	^ self

]

{ #category : 'Grail-Iterator Protocol' }
iterator >> __next__ [
	"Return the next item from the iterator.
	If there are no further items, raise StopIteration.
	This is an abstract method that must be overridden by subclasses."

	self @env0:error: 'Subclass must implement __next__'

]

{ #category : 'Grail-String Representation' }
iterator >> __repr__ [
	<grailStandsForObjects>
	"Return a string representation of the iterator, named by its class's
	Python __name__: ``<map object at ...>'' for map_iterator, which builtins
	binds as map."

	| className stream |
	className := self @env0:class __name__ @env0:asString.
	stream := AppendStream @env0:on: (Unicode7 ___new___).
	stream @env0:nextPut: $<.
	stream @env0:nextPutAll: className.
	stream @env0:nextPutAll: ' object at 0x'.
	stream @env0:nextPutAll: ((self ___pyId___ @env0:printStringRadix: 16) @env0:asLowercase).
	stream @env0:nextPut: $>.
	^ stream @env0:contents

]

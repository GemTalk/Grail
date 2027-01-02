Class {
	#name : 'TypeError',
	#superclass : 'Exception',
	#category : 'Grail-Exceptions'
}

{ #category : 'Grail-Arity Checks' }
TypeError class >> ___argumentsOf___: positional keywords: keywords named: parameterNames positionalOnly: aPositionalOnlyCount required: aRequiredCount for: aFunctionName [
	"A built-in's arguments bound to its parameters, by position and then by
	name, and refused as Argument Clinic refuses them and in its order
	(Python/getargs.c:2376-2541, _PyArg_UnpackKeywords): too many in all, too
	few positionally, a required one missing, one given both ways, and last a
	keyword that names no parameter after the positional-only ones.  Answers
	one value per parameter, nil where the call supplied none.

	For a signature with no keyword-only parameter, which is property()'s,
	int()'s and mappingproxy()'s."

	| values unconsumed |
	self ___checkCountOf___: positional keywords: keywords named: parameterNames
		positionalOnly: aPositionalOnlyCount required: aRequiredCount for: aFunctionName.
	values := Array new: parameterNames size.
	positional doWithIndex: [:each :index | values at: index put: each].
	unconsumed := self ___bind___: keywords into: values named: parameterNames
		from: (positional size max: aPositionalOnlyCount) + 1
		required: aRequiredCount for: aFunctionName.
	unconsumed > 0 ifTrue: [
		self ___refuseUnboundKeywordsIn___: keywords given: positional size named: parameterNames
			positionalOnly: aPositionalOnlyCount for: aFunctionName].
	^ values

]

{ #category : 'Grail-Arity Checks' }
TypeError class >> ___badArgumentNameOf___: anObject [

	"What _PyArg_BadArgument calls an argument of the wrong type
	(Python/getargs.c:622-628): None by itself, anything else by its type."

	anObject == None ifTrue: [^ 'None'].
	^ ((Python at: #bytes) @env1:___pyTypeNameOf___: anObject) asString

]

{ #category : 'Grail-Arity Checks' }
TypeError class >> ___bind___: keywords into: values named: parameterNames from: aFirstIndex required: aRequiredCount for: aFunctionName [
	"Fill the parameters from aFirstIndex on by name, refusing a required one
	no keyword supplies.  Once every keyword is consumed only the required
	parameters are still looked at.  Answers how many keywords were left
	unconsumed."

	| unconsumed |
	unconsumed := keywords isNil ifTrue: [0] ifFalse: [keywords size].
	aFirstIndex to: parameterNames size do: [:index |
		(unconsumed = 0 and: [index > aRequiredCount]) ifTrue: [^ 0].
		(unconsumed > 0 and: [keywords includesKey: (parameterNames at: index)])
			ifTrue: [
				values at: index put: (keywords at: (parameterNames at: index)).
				unconsumed := unconsumed - 1]
			ifFalse: [
				index <= aRequiredCount ifTrue: [
					^ self @env1:___signal___: aFunctionName , '() missing required argument '''
						, (parameterNames at: index) , ''' (pos ' , index printString , ')']]].
	^ unconsumed

]

{ #category : 'Grail-Arity Checks' }
TypeError class >> ___checkCountOf___: positional keywords: keywords named: parameterNames positionalOnly: aPositionalOnlyCount required: aRequiredCount for: aFunctionName [
	"Too many arguments in all -- counted with the keywords, and said to be
	keyword arguments when every one was (bpo-31229) -- or too few given
	positionally for the positional-only parameters that are required."

	| given minimum |
	given := positional size + (keywords isNil ifTrue: [0] ifFalse: [keywords size]).
	given > parameterNames size ifTrue: [
		^ self @env1:___signal___: aFunctionName , '() takes at most '
			, parameterNames size printString , ' '
			, (positional isEmpty ifTrue: ['keyword '] ifFalse: [''])
			, (parameterNames size = 1 ifTrue: ['argument'] ifFalse: ['arguments'])
			, ' (' , given printString , ' given)'].
	minimum := aPositionalOnlyCount min: aRequiredCount.
	positional size < minimum ifTrue: [
		^ self @env1:___signal___: aFunctionName , '() takes '
			, (minimum < parameterNames size ifTrue: ['at least'] ifFalse: ['exactly'])
			, ' ' , minimum printString
			, (minimum = 1 ifTrue: [' positional argument'] ifFalse: [' positional arguments'])
			, ' (' , positional size printString , ' given)']

]

{ #category : 'Grail-Arity Checks' }
TypeError class >> ___checkTernaryWrapperArguments___: positional keywords: keywords for: aWrapperName [
	"The refusals of CPython's slot wrapper for a ternary dunder -- __pow__ and
	__rpow__ take the exponent and an optional modulus, by position only
	(Objects/typeobject.c:9329-9368, wrap_ternaryfunc and wrap_ternaryfunc_r,
	through wrapper_call's keyword check)."

	(keywords isNil or: [keywords isEmpty]) ifFalse: [
		^ self @env1:___signal___: (self ___wrapperTakesNoKeywordsMessageFor: aWrapperName)].
	(positional size between: 1 and: 2) ifFalse: [
		^ self @env1:___signal___: (self ___ternaryWrapperArityMessageFor: positional size)]

]

{ #category : 'Grail-Error Messages' }
TypeError class >> ___closestNameTo___: aName among: names [
	"The one of names a mistyped aName was probably meant to be, or nil:
	CPython's _Py_CalculateSuggestions (Python/suggestions.c).  The nearest
	by edit distance, the first of equals, and only when about a third of the
	letters or fewer differ.  Lengths are those of the UTF-8 encodings."

	| best nearest text |
	names size >= 750 ifTrue: [^ nil].
	text := aName encodeAsUTF8 asByteArray.
	names do: [:each | | other limit cost |
		each = aName ifFalse: [
			other := each encodeAsUTF8 asByteArray.
			limit := (text size + other size + 3) * 2 // 6.
			best isNil ifFalse: [limit := limit min: best - 1].
			cost := self ___editCostFrom___: text to: other atMost: limit.
			cost <= limit ifTrue: [
				best := cost.
				nearest := each]]].
	^ nearest

]

{ #category : 'Grail-Error Messages' }
TypeError class >> ___editCostFrom___: first to: second atMost: limit [
	"The Levenshtein distance between two byte strings as CPython measures it
	(Python/suggestions.c, levenshtein_distance): 2 for each letter added,
	dropped or changed, 1 for a change of case.  More than limit when the
	strings are further apart than that, or, without what they begin and end
	with in common, longer than 40 bytes."

	| start endA endB a b row |
	start := 1.
	endA := first size.
	endB := second size.
	[start <= endA and: [start <= endB and: [(first at: start) = (second at: start)]]]
		whileTrue: [start := start + 1].
	[endA >= start and: [endB >= start and: [(first at: endA) = (second at: endB)]]]
		whileTrue: [endA := endA - 1. endB := endB - 1].
	a := first copyFrom: start to: endA.
	b := second copyFrom: start to: endB.
	(a isEmpty or: [b isEmpty]) ifTrue: [^ (a size + b size) * 2].
	(a size > 40 or: [b size > 40]) ifTrue: [^ limit + 1].
	(a size - b size) abs * 2 > limit ifTrue: [^ limit + 1].
	row := Array new: a size.
	1 to: a size do: [:i | row at: i put: i * 2].
	1 to: b size do: [:j | | diagonal left |
		diagonal := j - 1 * 2.
		left := j * 2.
		1 to: a size do: [:i | | above |
			above := row at: i.
			left := ((left min: above) + 2)
				min: diagonal + (self ___editCostOf___: (b at: j) as: (a at: i)).
			diagonal := above.
			row at: i put: left]].
	^ row last

]

{ #category : 'Grail-Error Messages' }
TypeError class >> ___editCostOf___: byte as: other [
	"0 for the same byte, 1 for an ASCII letter in the other case, else 2."

	| lower |
	byte = other ifTrue: [^ 0].
	lower := [:each | (each between: 65 and: 90) ifTrue: [each + 32] ifFalse: [each]].
	^ (lower value: byte) = (lower value: other) ifTrue: [1] ifFalse: [2]

]

{ #category : 'Grail-Arity Checks' }
TypeError class >> ___grailCheckKeywords___: keywords pos: positional names: names skip: skip accepted: accepted posonly: posonly name: qualname [
	"CPython's keyword pass over one call (initialize_locals, Python/ceval.c).
	It copies the positional arguments, then binds the keywords IN CALL
	ORDER, and only then counts the positional ones -- so the first keyword
	at fault decides the message, ahead of any positional-count error:

	  * one naming a parameter already bound positionally: ``got multiple
	    values for argument 'a''' (#1477).  names holds the call site's
	    positional-OR-keyword parameters in order, the first of them at
	    positional index skip + 1;
	  * one no parameter takes by keyword, when the def has no **kwargs to
	    collect it (accepted is nil when it has): ``got an unexpected keyword
	    argument 'k''', with ``Did you mean 'key'?'' when a parameter is spelled
	    nearly so (#3149) -- unless some positional-only parameter was passed
	    by keyword too, which CPython reports instead, every such name in
	    parameter order inside ONE pair of quotes (``'a, b''').

	Grail used to raise these in fixed kinds -- every duplicate in parameter
	order, then too many positional, then the unknown keywords -- so
	``f(1, 2, 3, c=4)'' for ``def f(a, b)'' said ``takes 2 positional
	arguments'' and ``f(1, c=3, a=2)'' said ``multiple values for argument
	'a''', where CPython names 'c' both times (test_inspect's
	TestGetcallargs*.test_errors compare the two).

	Answers nil when the keywords bind.  A method, not code emitted at each
	def, for the reasons ___grailCheckMultipleValues___:pos:kw:skip:name:
	gives; called only when the call passed keywords.

	The loop ahead of that pass answers for a call with nothing wrong, each of its
	keywords a parameter no positional argument has taken, and decides nothing
	about any other: a name it does not find, a str subclass's or a Symbol's, is
	looked for again below."

	| bound text order fine |
	bound := ((positional size - skip) max: 0) min: names size.
	keywords class == PyDict ifTrue: [
		order := keywords ___order___.
		fine := true.
		1 to: order size do: [:j | | k at |
			fine ifTrue: [
				k := order at: j.
				at := 0.
				1 to: names size do: [:i | (names at: i) = k ifTrue: [at := i]].
				fine := at = 0
					ifTrue: [(k class == Unicode7 or: [k class == String])
						and: [accepted == nil or: [accepted includes: k]]]
					ifFalse: [at > bound]]].
		fine ifTrue: [^ nil]].
	keywords keysDo: [:k | | s i |
		text isNil ifTrue: [
			s := k asString.
			i := names indexOf: s.
			i > 0
				ifTrue: [
					i <= bound ifTrue: [
						text := '() got multiple values for argument ''' , s , '''']]
				ifFalse: [
					(accepted notNil and: [(accepted includes: s) not]) ifTrue: [ | po |
						po := posonly select: [:p | keywords includesKey: p].
						po isEmpty
							ifTrue: [
								text := '() got an unexpected keyword argument ''' , s , ''''.
								(self ___closestNameTo___: s among: accepted) ifNotNil: [:near |
									text := text , '. Did you mean ''' , near , '''?']]
							ifFalse: [ | ws |
								ws := WriteStream on: String new.
								po do: [:p | ws nextPutAll: p] separatedBy: [ws nextPutAll: ', '].
								text := '() got some positional-only arguments passed as keyword arguments: '''
									, ws contents , '''']]]]].
	"Raised here and not in the block: the walk for the function's name knows
	this class's frames, not those of keysDo:."
	text isNil ifTrue: [^ nil].
	^ self @env1:___signalArgumentError___: text of: qualname

]

{ #category : 'Grail-Arity Checks' }
TypeError class >> ___grailCheckMultipleValues___: names pos: positional kw: keywords skip: skip name: qualname [
	"CPython's ``got multiple values for argument'' check for one call (#1477):
	names holds the call site's positional-OR-keyword parameters in order,
	the first of them at positional index skip + 1, and one bound positionally
	must not also arrive in keywords.  Signals for the first such name, in
	parameter order; answers nil otherwise.

	No longer emitted: ___grailCheckKeywords___:pos:names:skip:accepted:posonly:name:
	does this in CPython's order.  Kept for methods compiled before it, which
	a database keeps until their module is rebuilt.

	A METHOD rather than code emitted at each def, for two reasons.  A def
	can declare hundreds of parameters -- test_call's TestFunctionWithManyArgs
	builds one with 1000 -- and a check per parameter made such a method too
	large to run.  And an emitted LOOP would be a block reading the
	positional Array and the keyword dict, which on the IR arm moves both
	into a context the def's other blocks share: a generator's body then
	kept every argument alive for the generator's life
	(test_contextlib's test_nokeepref).  Passed here as arguments, they are
	captured by nothing.  Called only when the call passed keywords."

	| n param |
	n := (positional size - skip) min: names size.
	1 to: n do: [:i |
		param := names at: i.
		(keywords includesKey: param) ifTrue: [
			^ self @env1:___signal___: qualname , '() got multiple values for argument ''' , param , '''']].
	^ nil

]

{ #category : 'Grail-Error Messages' }
TypeError class >> ___integerOrNoneMessageFor: anObject [
	"A size argument that may be None refuses anything else in these words
	(Python/modsupport.c:28, _Py_convert_optional_to_ssize_t)."

	^ 'argument should be integer or None, not ''' , (anObject @env1:___pyTypeNameForError___) asString , ''''

]

{ #category : 'Grail-Error Messages' }
TypeError class >> ___notIterableAfterStarMessageFor: aValue [
	^ 'Value after * must be an iterable, not ' , (aValue @env1:___pyTypeNameForError___) asString

]

{ #category : 'Grail-Error Messages' }
TypeError class >> ___notIterableArgumentAfterStarMessageFor: aValue prefix: aCalleePrefix [
	^ aCalleePrefix asString , 'argument after * must be an iterable, not '
		, (aValue @env1:___pyTypeNameForError___) asString

]

{ #category : 'Grail-Arity Checks' }
TypeError class >> ___refuseKeywordsIn___: keywords for: aFunctionName [
	"The refusal of a built-in that takes no keyword at all, whatever its name:
	CPython's vectorcall for a METH_FASTCALL function without METH_KEYWORDS
	(Objects/methodobject.c:407-419, cfunction_check_kwargs)."

	(keywords isNil or: [keywords isEmpty]) ifTrue: [^ self].
	^ self @env1:___signal___: aFunctionName , '() takes no keyword arguments'

]

{ #category : 'Grail-Arity Checks' }
TypeError class >> ___refuseKeywordsIn___: keywords otherThan: acceptedNames for: aFunctionName [
	"The refusal of a keyword the built-in's signature does not name, by its
	name: Python/getargs.c:1492-1540, error_unexpected_keyword_arg.  The varargs
	entries read the keywords they know, and every other keyword used to be
	DROPPED -- ``sum([], x=1)'' answered 0 and ``print(x=1)'' printed an empty
	line -- so a misspelt keyword was a silently ignored argument."

	(keywords isNil or: [keywords isEmpty]) ifTrue: [^ self].
	keywords keysDo: [:each |
		(acceptedNames includes: each asString) ifFalse: [
			^ self @env1:___signal___: aFunctionName
				, '() got an unexpected keyword argument ''' , each asString , '''']].
	^ self

]

{ #category : 'Grail-Arity Checks' }
TypeError class >> ___refuseUnboundKeywordsIn___: keywords given: aPositionalCount named: parameterNames positionalOnly: aPositionalOnlyCount for: aFunctionName [
	"A keyword left over after binding either repeats a parameter already given
	by position or names none that may be given by name."

	aPositionalOnlyCount + 1 to: aPositionalCount do: [:index |
		(keywords includesKey: (parameterNames at: index)) ifTrue: [
			^ self @env1:___signal___: 'argument for ' , aFunctionName , '() given by name ('''
				, (parameterNames at: index) , ''') and position (' , index printString , ')']].
	^ self
		___refuseKeywordsIn___: keywords
		otherThan: (parameterNames copyFrom: aPositionalOnlyCount + 1 to: parameterNames size)
		for: aFunctionName

]

{ #category : 'Grail-Error Messages' }
TypeError class >> ___requiredSliceIndexMessage___ [

	"A start or stop that may not be None refuses in these words
	(Python/ceval.c:3109, _PyEval_SliceIndexNotNone)."

	^ 'slice indices must be integers or have an __index__ method'

]

{ #category : 'Grail-Arity Checks' }
TypeError class >> ___requireStr___: anObject argument: aName of: aFunctionName [
	"A built-in's str parameter, converted as Argument Clinic converts one to a
	C string, answering the plain str to go on with.  Anything but a str is
	``encode() argument 'encoding' must be str, not int'' (_PyArg_BadArgument,
	Python/getargs.c).  A str subclass or a StrEnum member is a str, and
	answers its value; a str holding lone surrogates raises what its UTF-8
	encoding raises (PyUnicode_AsUTF8AndSize).  Both used to be refused as no
	str, which read ``must be str, not str''.  None is named as itself, not
	as NoneType (getargs.c:622-628)."

	(anObject isKindOf: CharacterCollection) ifTrue: [^ anObject].
	(anObject isKindOf: PyStrSurrogate) ifTrue: [^ anObject @env1:encode: 'utf-8'].
	(anObject isKindOf: AbstractPyStr) ifTrue: [^ anObject value].
	^ self @env1:___signal___: aFunctionName , '() argument ''' , aName , ''' must be str, not '
		, (self ___badArgumentNameOf___: anObject)

]

{ #category : 'Grail-Error Messages' }
TypeError class >> ___sliceIndexMessage___ [

	"A slice bound that is not an int, None or an __index__ object refuses in
	these words (Python/ceval.c:3088, _PyEval_SliceIndex)."

	^ 'slice indices must be integers or None or have an __index__ method'

]

{ #category : 'Grail-Error Messages' }
TypeError class >> ___ternaryWrapperArityMessageFor: anArgumentCount [
	^ 'expected 1 or 2 arguments, got ' , anArgumentCount printString

]

{ #category : 'Grail-Error Messages' }
TypeError class >> ___wrapperTakesNoKeywordsMessageFor: aWrapperName [
	^ 'wrapper ' , aWrapperName , '() takes no keyword arguments'

]

"One call of a _json Encoder (PyJsonEncoder): obj's whole JSON text,
following Modules/_json.c's encoder_listencode_obj, _list, _dict and
encoder_encode_key_value -- the same order of type tests, the same errors,
and the same notes on an exception that escapes (``when serializing list
item 0'', ``when serializing dict item 'a''', ``when serializing type
object''), innermost first.

The notes are not added level by level as the exception unwinds, which
would cost a handler per item.  Each level records what it is serializing
in a slot at its depth (kinds, containers, keys) and the one handler, in
encode:level:, writes the notes from the slots when an exception escapes.
A dict's slot is blank (kind nil) while its key is converted, since an
error there is not ``when serializing'' that item.

``markers'' is an IdentitySet of the lists, dicts and default() arguments
being serialized when check_circular is on: _json.c keys its dict by id()
and never shows it to Python.  ``out'' is a WriteStream until the text has to
hold a lone surrogate, then a PyJsonCodePoints.  The class side quotes a
string for encode_basestring and encode_basestring_ascii."
Class {
	#name : 'PyJsonEncode',
	#superclass : 'Object',
	#instVars : [
		'encoder',
		'fast',
		'indent',
		'itemSeparator',
		'markers',
		'out',
		'newlines',
		'separators',
		'depth',
		'kinds',
		'containers',
		'keys',
		'deepest'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
PyJsonEncode class >> on: anEncoder [
	"One encoding with anEncoder's settings."

	^ self new setEncoder: anEncoder; yourself

]

{ #category : 'Grail-Quoting' }
PyJsonEncode class >> quoted: aStr ascii: ascii [
	"encode_basestring_ascii(aStr) when ascii, else encode_basestring(aStr)."

	(aStr ___isPyStr___) ifFalse: [
		^ TypeError @env1:___signal___: 'first argument must be a string, not '
			, aStr @env1:___pyTypeNameForError___].
	^ self new setOut; quote: aStr ascii: ascii; contents

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> annotate: anException [
	"Add a note to anException for each level being serialized when it was
	raised, innermost first, as the levels of _json.c add them while it
	unwinds; then forget them, so a re-signal adds none."

	| kind c |
	depth to: 1 by: -1 do: [:d |
		kind := kinds at: d.
		kind == nil ifFalse: [
			c := containers at: d.
			anException @env1:add_note: (kind == #object
				ifTrue: ['when serializing ' , (self typeName: c) , ' object']
				ifFalse: [
					'when serializing ' , (self typeName: c) , ' item '
						, (kind == #list
							ifTrue: [((keys at: d) - 1) printString]
							ifFalse: [(keys at: d) @env1:__repr__])])]].
	depth := 0

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> checkStack [
	"Refuse to call Python from a stack that is nearly used up, as _json.c's
	_Py_EnterRecursiveCall does: a RecursionError, with a note for each level.

	Asked before each call to Python that a runaway recursion makes on its way
	down: default(), a mapping's items(), the sort of a dict's items, and a
	string encoder that is not _json's own.  Without it the VM's stack overflow
	ends the recursion, and that did not always work: in a CI run, under native
	code, test_json's test_endless_recursion ran on through the reserve and the
	session died (#3324; why is not known).  Refused here, it never reaches the
	overflow.  Lists and exact dicts recurse in this class alone and are not
	checked, so they keep all of the stack.

	The VM's limit is in bytes and stackDepth counts frames.  Measured at
	limits of 1000 and 74000, a nested list overflows at 1.05 frames for each
	one of stackLimit and a nested dict, whose frames are larger, at 0.78, both
	after about 900 more.  deepest is under both.  stackDepth walks the
	stack, so it is not for every level of a list: about 50 microseconds at
	40,000 frames."

	deepest == nil ifTrue: [deepest := System stackLimit * 7 // 10 + 900].
	System stackDepth > deepest ifTrue: [
		^ RecursionError @env1:___signal___:
			'maximum recursion depth exceeded while encoding a JSON object']

]

{ #category : 'Grail-Accessing' }
PyJsonEncode >> contents [
	"The text written so far."

	^ out contents

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> dictSize: aDict [

	^ (aDict isKindOf: KeyValueDictionary)
		ifTrue: [aDict size]
		ifFalse: [aDict @env1:__len__]

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> encode: obj level: level [
	"encoder_call: obj's whole JSON text, indented from level when indent is
	not None."

	self setOut.
	depth := 0.
	kinds := OrderedCollection new.
	containers := OrderedCollection new.
	keys := OrderedCollection new.
	encoder checkCircular ifTrue: [markers := IdentitySet new].
	indent == None ifFalse: [self setIndentFrom: level].
	^ [self put: obj level: 0.
		out contents]
			on: BaseException
			do: [:ex |
				self annotate: ex.
				ex pass]

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> enter: aContainer kind: aSymbol [
	"Start serializing aContainer's contents one level down: kind #list
	(items by index), #dict (items by key) or #object (default()'s result)."

	depth := depth + 1.
	kinds size < depth ifTrue: [
		kinds add: nil.
		containers add: nil.
		keys add: nil].
	kinds at: depth put: aSymbol.
	containers at: depth put: aContainer

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> floatText: aFloat for: obj [
	"encoder_encode_float: aFloat, which is obj's value, as JSON."

	(aFloat _isNaN or: [aFloat = PlusInfinity or: [aFloat = MinusInfinity]]) ifTrue: [
		encoder allowNan ifFalse: [
			^ ValueError @env1:___signal___:
				'Out of range float values are not JSON compliant: ' , obj @env1:__repr__].
		aFloat _isNaN ifTrue: [^ 'NaN'].
		^ aFloat > 0 ifTrue: ['Infinity'] ifFalse: ['-Infinity']].
	^ aFloat @env1:__repr__

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> foreignFloatText: obj [
	"The JSON of a C extension's float subtype instance, numpy.float64(1.5),
	or nil for anything else (#2684)."

	| value |
	((obj isKindOf: ShimForeignObject) or: [obj isKindOf: ShimForeignSubclass]) ifFalse: [^ nil].
	value := obj @env1:___foreignNumberValue___.
	^ (value isKindOf: Float) ifTrue: [self floatText: value for: obj] ifFalse: [nil]

]

{ #category : 'Grail-Quoting' }
PyJsonEncode >> hex4: anInteger [
	"anInteger, below 16r10000, as \u and four lowercase hex digits."

	| digits |
	digits := '0123456789abcdef'.
	out nextPut: $\; nextPut: $u.
	12 to: 0 by: -4 do: [:shift |
		out nextPut: (digits at: ((anInteger bitShift: shift negated) bitAnd: 15) + 1)]

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> intText: anInteger [
	"int.__repr__ of anInteger: the long ones through Python, for its digit
	limit."

	^ (anInteger class == SmallInteger)
		ifTrue: [anInteger printString]
		ifFalse: [anInteger @env1:__repr__]

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> isDict: obj [
	"PyDict_Check: a dict, of any class Grail gives one -- a module is a
	SymbolDictionary in Smalltalk and no mapping in Python."

	^ ((obj isKindOf: KeyValueDictionary) and: [(obj isKindOf: module) not])
		or: [obj isKindOf: PyInstanceDict]

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> isExactDict: anObject [
	"Is anObject a dict itself, and no instance of a subclass?  A dict exec()
	has run in has a class of its own, which Python does not see."

	^ anObject class == PyDict or: [anObject class == PyExecGlobals]

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> itemsOf: aDict [
	"PyMapping_Items: aDict.items() as a list, or the list itself when it
	answers one, as CPython does; with sort_keys, sorted by list.sort."

	| items |
	self checkStack.
	(self isExactDict: aDict)
		ifTrue: [
			items := list new.
			aDict keysAndValuesDo: [:k :v | items add: (tuple with: k with: v)]]
		ifFalse: [
			items := (aDict @env1:___pyAttrLoad___: #items) @env1:___pyCallValue___: #() kw: nil.
			items class == list ifFalse: [
				items := list @env1:___pyCallValue___: { items } kw: nil]].
	encoder sortKeys ifTrue: [items @env1:sort].
	^ items

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> leave [
	"Back up one level."

	depth := depth - 1

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> mark: obj [
	"With check_circular, refuse obj while it is being serialized already."

	markers == nil ifTrue: [^ self].
	(markers includes: obj) ifTrue: [
		^ ValueError @env1:___signal___: 'Circular reference detected'].
	markers add: obj

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> newlineAt: level [
	"A newline and the indent for level, levels counted from the call's
	_current_indent_level: _json.c's indent cache."

	[newlines size <= level] whileTrue: [
		newlines add: (newlines last @env1:__add__: indent).
		separators add: (itemSeparator @env1:__add__: newlines last)].
	^ newlines at: level + 1

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> put: obj level: level [
	"encoder_listencode_obj: write obj's JSON."

	obj == None ifTrue: [^ out nextPutAll: 'null'].
	obj == true ifTrue: [^ out nextPutAll: 'true'].
	obj == false ifTrue: [^ out nextPutAll: 'false'].
	obj ___isPyStr___ ifTrue: [^ self putString: obj].
	(obj isKindOf: Integer) ifTrue: [^ out nextPutAll: (self intText: obj)].
	(obj isKindOf: Float) ifTrue: [^ out nextPutAll: (self floatText: obj for: obj)].
	((obj isKindOf: OrderedCollection) or: [obj isKindOf: Array]) ifTrue: [
		^ self putList: obj level: level].
	(self isDict: obj) ifTrue: [^ self putDict: obj level: level].
	(obj isKindOf: AbstractPyInt) ifTrue: [^ out nextPutAll: (self intText: obj value)].
	(obj isKindOf: AbstractPyFloat) ifTrue: [
		^ out nextPutAll: (self floatText: obj value for: obj)].
	(self foreignFloatText: obj) ifNotNil: [:text | ^ out nextPutAll: text].
	^ self putOther: obj level: level

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> putDict: aDict level: level [
	"encoder_listencode_dict.  An exact dict without sort_keys is walked in
	place, and one with sort_keys whose keys are all exact strs in their
	sorted order (sortedKeysOf:); anything else through its items()."

	| separator inner first items i item order key names |
	(self dictSize: aDict) = 0 ifTrue: [^ out nextPutAll: '{}'].
	self mark: aDict.
	out nextPut: ${.
	separator := itemSeparator.
	inner := level.
	indent == None ifFalse: [
		inner := level + 1.
		separator := self separatorAt: inner].
	self enter: aDict kind: nil.
	first := true.
	(encoder sortKeys not and: [(self isExactDict: aDict)])
		ifTrue: [
			"PyDict >> keysAndValuesDo:'s walk, inlined: its blocks cost frames at
			every level of a nested document, so the depth it could encode was a
			third of a list's."
			order := aDict ___order___.
			i := 1.
			[i <= order size] whileTrue: [
				key := order at: i.
				key == nil ifFalse: [
					(self putKey: key value: (aDict at: key) first: first
							separator: separator level: inner)
						ifTrue: [first := false]].
				i := i + 1]]
		ifFalse: [(names := self sortedKeysOf: aDict) == nil
			ifTrue: [
				items := self itemsOf: aDict.
				i := 1.
				[i <= items size] whileTrue: [
					item := items at: i.
					((item isKindOf: tuple) and: [item size = 2]) ifFalse: [
						^ ValueError @env1:___signal___: 'items must return 2-tuples'].
					(self putKey: (item at: 1) value: (item at: 2) first: first
							separator: separator level: inner)
						ifTrue: [first := false].
					i := i + 1]]
			ifFalse: [
				i := 1.
				[i <= names size] whileTrue: [
					key := names at: i.
					(self putKey: key value: (aDict at: key) first: first
							separator: separator level: inner)
						ifTrue: [first := false].
					i := i + 1]]].
	self leave.
	markers == nil ifFalse: [markers remove: aDict].
	(indent ~~ None and: [first not]) ifTrue: [self write: (self newlineAt: level)].
	out nextPut: $}

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> putKey: key value: value first: first separator: separator level: level [
	"encoder_encode_key_value: write one item of the dict at this depth, and
	answer whether it was written -- skipkeys skips a key of another type."

	| text |
	kinds at: depth put: nil.
	key ___isPyStr___
		ifTrue: [text := key]
		ifFalse: [
			(key isKindOf: Float)
				ifTrue: [text := self floatText: key for: key]
				ifFalse: [
					(key isKindOf: AbstractPyFloat)
						ifTrue: [text := self floatText: key value for: key]
						ifFalse: [
							key == true
								ifTrue: [text := 'true']
								ifFalse: [
									key == false
										ifTrue: [text := 'false']
										ifFalse: [
											key == None
												ifTrue: [text := 'null']
												ifFalse: [
													(key isKindOf: Integer)
														ifTrue: [text := self intText: key]
														ifFalse: [
															(key isKindOf: AbstractPyInt)
																ifTrue: [text := self intText: key value]
																ifFalse: [
																	(text := self foreignFloatText: key) == nil ifTrue: [
																		encoder skipkeys ifTrue: [^ false].
																		^ TypeError @env1:___signal___:
																			'keys must be str, int, float, bool or None, not '
																				, key @env1:___pyTypeNameForError___]]]]]]]]].
	first
		ifTrue: [indent == None ifFalse: [self write: (self newlineAt: level)]]
		ifFalse: [self write: separator].
	self putString: text.
	self write: encoder keySeparator.
	keys at: depth put: key.
	kinds at: depth put: #dict.
	self put: value level: level.
	^ true

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> putList: aSequence level: level [
	"encoder_listencode_list.  The size is read again for each item, as
	_json.c reads it: a default() that empties the list ends the walk."

	| separator inner i |
	aSequence size = 0 ifTrue: [^ out nextPutAll: '[]'].
	self mark: aSequence.
	out nextPut: $[.
	separator := itemSeparator.
	inner := level.
	indent == None ifFalse: [
		inner := level + 1.
		separator := self separatorAt: inner.
		self write: (self newlineAt: inner)].
	self enter: aSequence kind: #list.
	i := 1.
	[i <= aSequence size] whileTrue: [
		i > 1 ifTrue: [self write: separator].
		keys at: depth put: i.
		self put: (aSequence at: i) level: inner.
		i := i + 1].
	self leave.
	markers == nil ifFalse: [markers remove: aSequence].
	indent == None ifFalse: [self write: (self newlineAt: level)].
	out nextPut: $]

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> putOther: obj level: level [
	"Anything else is default(obj), serialized in obj's place."

	| replacement |
	self checkStack.
	self mark: obj.
	replacement := encoder defaultFn @env1:___pyCallValue___: { obj } kw: nil.
	self enter: obj kind: #object.
	self put: replacement level: level.
	self leave.
	markers == nil ifFalse: [markers remove: obj]

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> putString: aStr [
	"encoder_encode_string: aStr quoted, by encoder(aStr), which must answer a
	str, or here when that is _json's own."

	| encoded |
	fast == nil ifFalse: [^ self quote: aStr ascii: fast].
	self checkStack.
	encoded := encoder encoderFn @env1:___pyCallValue___: { aStr } kw: nil.
	encoded ___isPyStr___ ifFalse: [
		^ TypeError @env1:___signal___: 'encoder() must return a string, not '
			, encoded @env1:___pyTypeNameForError___].
	self write: encoded

]

{ #category : 'Grail-Quoting' }
PyJsonEncode >> quote: aStr ascii: ascii [
	"Write aStr as a JSON string literal: ascii_escape_unicode when ascii,
	escaping every character outside printable ASCII, else escape_unicode,
	escaping only the quote, the backslash and the control characters.  The
	runs between escapes are copied whole."

	| text n start v |
	text := self textOf: aStr.
	n := text size.
	out nextPut: $".
	start := 1.
	1 to: n do: [:k |
		v := (text at: k) asInteger.
		(v < 32 or: [v == 34 or: [v == 92 or: [ascii and: [v > 126]]]]) ifTrue: [
			k > start ifTrue: [self write: (text copyFrom: start to: k - 1)].
			self quoteCode: v.
			start := k + 1]].
	n >= start ifTrue: [
		self write: (start = 1 ifTrue: [text] ifFalse: [text copyFrom: start to: n])].
	out nextPut: $"

]

{ #category : 'Grail-Quoting' }
PyJsonEncode >> quoteCode: v [
	"Write the escape for the code point v."

	v == 34 ifTrue: [^ out nextPut: $\; nextPut: $"].
	v == 92 ifTrue: [^ out nextPut: $\; nextPut: $\].
	v == 10 ifTrue: [^ out nextPut: $\; nextPut: $n].
	v == 13 ifTrue: [^ out nextPut: $\; nextPut: $r].
	v == 9 ifTrue: [^ out nextPut: $\; nextPut: $t].
	v == 8 ifTrue: [^ out nextPut: $\; nextPut: $b].
	v == 12 ifTrue: [^ out nextPut: $\; nextPut: $f].
	v >= 16r10000 ifTrue: [
		self hex4: 16rD800 + ((v - 16r10000) bitShift: -10).
		^ self hex4: 16rDC00 + ((v - 16r10000) bitAnd: 16r3FF)].
	self hex4: v

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> separatorAt: level [
	"item_separator, a newline and the indent for level."

	self newlineAt: level.
	^ separators at: level + 1

]

{ #category : 'Grail-Initialization' }
PyJsonEncode >> setEncoder: anEncoder [

	encoder := anEncoder.
	fast := anEncoder fast.
	indent := anEncoder indent.
	itemSeparator := anEncoder itemSeparator

]

{ #category : 'Grail-Initialization' }
PyJsonEncode >> setIndentFrom: level [
	"create_indent_cache: the newline for the call's own level is '\n' and
	indent repeated _current_indent_level times (none for a negative one)."

	newlines := OrderedCollection with:
		((String with: Character lf) @env1:__add__: (indent @env1:__mul__: level)).
	separators := OrderedCollection with: nil

]

{ #category : 'Grail-Initialization' }
PyJsonEncode >> setOut [

	out := WriteStream on: Unicode7 new

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> sortedKeysOf: aDict [
	"With sort_keys, an exact dict's keys in the order list.sort gives its
	items, when every key is an exact str: code-point order, since distinct
	keys never leave a tie for the values to settle.  nil for any other dict,
	whose items() list.sort orders (itemsOf:), with its TypeError for keys
	that do not compare."

	| names order key |
	(encoder sortKeys and: [(self isExactDict: aDict)]) ifFalse: [^ nil].
	names := OrderedCollection new.
	order := aDict ___order___.
	1 to: order size do: [:i |
		key := order at: i.
		key == nil ifFalse: [
			((key isKindOf: CharacterCollection) and: [key ___isExactPyStr___])
				ifFalse: [^ nil].
			names add: key]].
	^ (names asSortedCollection: [:a :b |
		(a @env1:___codePointCompare___: b) <= 0]) asArray

]

{ #category : 'Grail-Quoting' }
PyJsonEncode >> textOf: aStr [
	"aStr's characters, readable with at: -- a str subclass's through its
	value."

	((aStr isKindOf: CharacterCollection) or: [aStr isKindOf: PyStrSurrogate])
		ifTrue: [^ aStr].
	^ aStr ___strValue___

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> typeName: obj [
	"%T: obj's type as module.qualname, the module left out when it is builtins
	or __main__."

	| type moduleName qualname |
	type := obj @env1:___pyAttrLoad___: #__class__.
	moduleName := type @env1:___pyAttrLoad___: #__module__.
	qualname := type @env1:___pyAttrLoad___: #__qualname__.
	((moduleName ___isPyStr___) and: [moduleName ~= 'builtins' and: [moduleName ~= '__main__']])
		ifTrue: [^ moduleName , '.' , qualname].
	^ qualname

]

{ #category : 'Grail-Encoding' }
PyJsonEncode >> write: aStr [
	"Write aStr, a str; the first that holds a lone surrogate turns out into
	code points."

	(aStr isKindOf: CharacterCollection) ifTrue: [^ out nextPutAll: aStr].
	(aStr isKindOf: PyStrSurrogate)
		ifTrue: [
			out class == PyJsonCodePoints ifFalse: [
				out := PyJsonCodePoints from: out contents]]
		ifFalse: [^ out nextPutAll: aStr ___strValue___].
	out nextPutAll: aStr

]

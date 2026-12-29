"One parse by Python's _json: a scan_once call of a Scanner
(PyJsonScanner), or a scanstring call.  It follows Modules/_json.c's
scan_once_unicode, scanstring_unicode, _parse_object_unicode,
_parse_array_unicode and _match_number_unicode: the same errors, raised as
json.decoder.JSONDecodeError at the same positions, and StopIteration(idx)
where no value starts, which JSONDecoder.raw_decode turns into ``Expecting
value''.

Positions are Smalltalk's, one-based, everywhere inside; the two entry
points (scanOnceAt:, scanStringAt:) take Python's zero-based index, and
fail:at: and stopAt: convert back.  ``next'' is the index just after the
value the last parse read, the C code's next_idx_ptr.

The text is read in place.  A str subclass is narrowed to the exact str
first, so a string the parse slices out of it is a plain str, as CPython's
substrings are.  A str holding a lone surrogate (PyStrSurrogate) answers an
Integer rather than a Character for that code point, so every character
test here compares with ==, or with asInteger, which both answer; a decoded
string that has to hold a surrogate is built as code points (PyJsonCodePoints)."
Class {
	#name : 'PyJsonParse',
	#superclass : 'Object',
	#instVars : [
		'doc',
		'src',
		'size',
		'next',
		'memo',
		'out',
		'strict',
		'objectHook',
		'objectPairsHook',
		'parseFloat',
		'parseInt',
		'parseConstant',
		'whole'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Testing' }
PyJsonParse class >> isStr: anObject [
	"PyUnicode_Check: is anObject a str, or an instance of a subclass?"

	^ anObject ___isPyStr___

]

{ #category : 'Grail-Instance Creation' }
PyJsonParse class >> on: aStr scanner: aScanner [
	"A parse of aStr, a str, with aScanner's settings: one scan_once call."

	^ self new setDoc: aStr; setScanner: aScanner; yourself

]

{ #category : 'Grail-Instance Creation' }
PyJsonParse class >> on: aStr strict: aBoolean [
	"A parse of aStr, a str, for scanstring."

	^ self new setDoc: aStr; setStrict: aBoolean; yourself

]

{ #category : 'Grail-Parsing' }
PyJsonParse >> arrayAt: start [
	"_parse_array_unicode: the array whose '[' is just before start."

	| result i comma |
	result := list new.
	i := self skipWhitespaceFrom: start.
	(i <= size and: [(src at: i) == $]]) ifTrue: [
		next := i + 1.
		^ result].
	[true] whileTrue: [
		result add: (self valueAt: i).
		i := self skipWhitespaceFrom: next.
		(i <= size and: [(src at: i) == $]]) ifTrue: [
			next := i + 1.
			^ result].
		(i <= size and: [(src at: i) == $,]) ifFalse: [
			^ self fail: 'Expecting '','' delimiter' at: i].
		comma := i.
		i := self skipWhitespaceFrom: i + 1.
		(i <= size and: [(src at: i) == $]]) ifTrue: [
			^ self fail: 'Illegal trailing comma before end of array' at: comma]]

]

{ #category : 'Grail-Parsing' }
PyJsonParse >> constant: aName at: i [
	"_parse_constant: parse_constant(aName) for NaN, Infinity or -Infinity at i."

	next := i + aName size.
	^ parseConstant @env1:___pyCallValue___: { aName } kw: nil

]

{ #category : 'Grail-Parsing' }
PyJsonParse >> decodeDocument [
	"JSONDecoder.decode(doc) in one call: the JSON value after any leading
	JSON whitespace, which only more whitespace may follow.  The same
	values and errors at the same positions: ``Expecting value'' where no
	value starts, from stopAt:, and ``Extra data'' after the value."

	| obj end |
	whole := true.
	memo := dict new.
	obj := self valueAt: (self skipWhitespaceFrom: 1).
	end := self skipWhitespaceFrom: next.
	end <= size ifTrue: [^ self fail: 'Extra data' at: end].
	^ obj

]

{ #category : 'Grail-Parsing' }
PyJsonParse >> digitAt: i [
	"Is the character at i an ASCII digit?  _json.c tests code points, so a
	digit from another script is not one."

	| v |
	i > size ifTrue: [^ false].
	v := (src at: i) asInteger.
	^ v >= 48 and: [v <= 57]

]

{ #category : 'Grail-Parsing' }
PyJsonParse >> escaped: c [
	"The character a backslash and c stand for, or nil when that is not one of
	JSON's escapes.  \u is the caller's."

	c == $" ifTrue: [^ $"].
	c == $\ ifTrue: [^ $\].
	c == $/ ifTrue: [^ $/].
	c == $b ifTrue: [^ Character codePoint: 8].
	c == $f ifTrue: [^ Character codePoint: 12].
	c == $n ifTrue: [^ Character lf].
	c == $r ifTrue: [^ Character cr].
	c == $t ifTrue: [^ Character tab].
	^ nil

]

{ #category : 'Grail-Errors' }
PyJsonParse >> fail: aMessage at: i [
	"raise_errmsg: raise json.decoder.JSONDecodeError(aMessage, doc, pos), pos
	being i's zero-based index.  Looked up at each raise, as _json.c does, so
	the class is the one the package defines (test_json's C tests rebind it)."

	| decoder |
	decoder := importlib ___instance___ @env1:import_module: 'json.decoder'.
	^ (decoder @env1:___pyAttrLoad___: #JSONDecodeError)
		@env1:___signalNew___: { aMessage. doc. i - 1 } kw: nil

]

{ #category : 'Grail-Parsing' }
PyJsonParse >> hex4At: i [
	"The value of the four hex digits from i, or nil if one is not a hex digit.
	The caller has checked that there are four characters."

	| value v |
	value := 0.
	i to: i + 3 do: [:k |
		v := (src at: k) asInteger.
		(v >= 48 and: [v <= 57])
			ifTrue: [v := v - 48]
			ifFalse: [
				(v >= 97 and: [v <= 102])
					ifTrue: [v := v - 87]
					ifFalse: [
						(v >= 65 and: [v <= 70])
							ifTrue: [v := v - 55]
							ifFalse: [^ nil]]].
		value := value * 16 + v].
	^ value

]

{ #category : 'Grail-Parsing' }
PyJsonParse >> numberAt: start [
	"_match_number_unicode: the number at start, or StopIteration(start) when
	there is none.  The longest match of
	    -?(0|[1-9][0-9]*)(\.[0-9]+)?([eE][-+]?[0-9]+)?
	backing off a '.' or an exponent that has no digit after it.  parse_int and
	parse_float, when they are not int and float themselves, get the text."

	| i v int negative isFloat eStart c hook text value |
	i := start.
	negative := (src at: i) == $-.
	negative ifTrue: [
		i := i + 1.
		i > size ifTrue: [^ self stopAt: start]].
	v := (src at: i) asInteger.
	(v >= 49 and: [v <= 57])
		ifTrue: [
			int := v - 48.
			i := i + 1.
			"Only a number of 18 characters or fewer is answered from int, and
			accumulating every digit of a long one built an Integer past the
			kernel's limit (130,144 bits) before int() or float() could read it."
			[i <= size and: [(v := (src at: i) asInteger) >= 48 and: [v <= 57]]] whileTrue: [
				i - start < 18 ifTrue: [int := int * 10 + (v - 48)].
				i := i + 1]]
		ifFalse: [
			v == 48 ifFalse: [^ self stopAt: start].
			int := 0.
			i := i + 1].
	isFloat := false.
	(i < size and: [(src at: i) == $. and: [self digitAt: i + 1]]) ifTrue: [
		isFloat := true.
		i := i + 2.
		[self digitAt: i] whileTrue: [i := i + 1]].
	(i < size and: [(c := src at: i) == $e or: [c == $E]]) ifTrue: [
		eStart := i.
		i := i + 1.
		(i < size and: [(c := src at: i) == $- or: [c == $+]]) ifTrue: [i := i + 1].
		[self digitAt: i] whileTrue: [i := i + 1].
		(self digitAt: i - 1)
			ifTrue: [isFloat := true]
			ifFalse: [i := eStart]].
	next := i.
	hook := isFloat ifTrue: [parseFloat] ifFalse: [parseInt].
	hook == nil ifFalse: [
		^ hook @env1:___pyCallValue___: { self slice: start to: i - 1 } kw: nil].
	isFloat ifFalse: [
		"Up to 18 digits the value accumulated above is exact and small.  A
		longer one goes through int()'s reader, for its digit limit."
		i - start <= 18 ifTrue: [^ negative ifTrue: [int negated] ifFalse: [int]].
		text := self slice: start to: i - 1.
		^ Integer @env1:___fromText: text literal: text].
	value := Float @env1:___floatFromNumeral___:
		(self slice: (negative ifTrue: [start + 1] ifFalse: [start]) to: i - 1).
	^ negative ifTrue: [value negated] ifFalse: [value]

]

{ #category : 'Grail-Parsing' }
PyJsonParse >> objectAt: start [
	"_parse_object_unicode: the object whose '{' is just before start, as
	object_pairs_hook(pairs), object_hook(dict) or the dict."

	| result pairs i key value comma done |
	objectPairsHook == nil
		ifTrue: [result := dict new]
		ifFalse: [pairs := list new].
	i := self skipWhitespaceFrom: start.
	(i <= size and: [(src at: i) == $}]) ifFalse: [
		done := false.
		[done] whileFalse: [
			(i <= size and: [(src at: i) == $"]) ifFalse: [
				^ self fail: 'Expecting property name enclosed in double quotes' at: i].
			key := self stringAt: i + 1.
			key := memo @env1:setdefault: key _: key.
			i := self skipWhitespaceFrom: next.
			(i <= size and: [(src at: i) == $:]) ifFalse: [
				^ self fail: 'Expecting '':'' delimiter' at: i].
			value := self valueAt: (self skipWhitespaceFrom: i + 1).
			pairs == nil
				ifTrue: [result @env1:__setitem__: key _: value]
				ifFalse: [pairs add: (tuple with: key with: value)].
			i := self skipWhitespaceFrom: next.
			(i <= size and: [(src at: i) == $}])
				ifTrue: [done := true]
				ifFalse: [
					(i <= size and: [(src at: i) == $,]) ifFalse: [
						^ self fail: 'Expecting '','' delimiter' at: i].
					comma := i.
					i := self skipWhitespaceFrom: i + 1.
					(i <= size and: [(src at: i) == $}]) ifTrue: [
						^ self fail: 'Illegal trailing comma before end of object' at: comma]]]].
	next := i + 1.
	pairs == nil ifFalse: [
		^ objectPairsHook @env1:___pyCallValue___: { pairs } kw: nil].
	objectHook == nil ifFalse: [
		^ objectHook @env1:___pyCallValue___: { result } kw: nil].
	^ result

]

{ #category : 'Grail-Building' }
PyJsonParse >> put: c [
	"Add c, a Character or the Integer code point of a lone surrogate, to the
	string being decoded.  The first surrogate turns the builder into code
	points, since no kernel string can hold one."

	(c class == Character or: [out class == PyJsonCodePoints]) ifFalse: [
		out := PyJsonCodePoints from: out contents].
	out nextPut: c

]

{ #category : 'Grail-Building' }
PyJsonParse >> putCodePoint: anInteger [
	"Add the character a \u escape decoded to."

	(anInteger >= 16rD800 and: [anInteger <= 16rDFFF])
		ifTrue: [self put: anInteger]
		ifFalse: [self put: (Character codePoint: anInteger)]

]

{ #category : 'Grail-Building' }
PyJsonParse >> putFrom: first to: last [
	"Add the text from first to last unchanged."

	first > last ifTrue: [^ self].
	(src isKindOf: PyStrSurrogate)
		ifTrue: [first to: last do: [:k | self put: (src at: k)]]
		ifFalse: [out nextPutAll: (src copyFrom: first to: last)]

]

{ #category : 'Grail-Parsing' }
PyJsonParse >> scanOnceAt: idx [
	"scan_once(string, idx) -> (value, end): the JSON value starting at the
	zero-based idx, and the index just after it."

	idx < 0 ifTrue: [^ ValueError @env1:___signal___: 'idx cannot be negative'].
	memo := dict new.
	^ tuple with: (self valueAt: idx + 1) with: next - 1

]

{ #category : 'Grail-Parsing' }
PyJsonParse >> scanStringAt: end [
	"scanstring(string, end, strict) -> (str, end): the string literal whose
	quote is just before the zero-based end, decoded, and the index just after
	its closing quote."

	(end < 0 or: [end > size]) ifTrue: [
		^ ValueError @env1:___signal___: 'end is out of bounds'].
	^ tuple with: (self stringAt: end + 1) with: next - 1

]

{ #category : 'Grail-Initialization' }
PyJsonParse >> setDoc: aStr [
	"aStr is the text, and the doc every JSONDecodeError carries.  A str
	subclass is read through its exact str, so what is sliced out of it is a
	plain str."

	doc := aStr.
	(aStr isKindOf: CharacterCollection)
		ifTrue: [
			src := aStr ___isExactPyStr___
				ifTrue: [aStr]
				ifFalse: [aStr @env1:___asExactStr___]]
		ifFalse: [
			src := (aStr isKindOf: PyStrSurrogate)
				ifTrue: [aStr]
				ifFalse: [aStr ___strValue___]].
	size := src size

]

{ #category : 'Grail-Initialization' }
PyJsonParse >> setScanner: aScanner [
	"A Scanner's settings, in the form the parse tests them: nil for a hook
	that is None, and for a parse_float or parse_int that is float or int
	itself, whose values the parse makes without calling them."

	| v |
	strict := aScanner strict.
	v := aScanner objectHook.
	objectHook := v == None ifTrue: [nil] ifFalse: [v].
	v := aScanner objectPairsHook.
	objectPairsHook := v == None ifTrue: [nil] ifFalse: [v].
	v := aScanner parseFloat.
	parseFloat := v == float ifTrue: [nil] ifFalse: [v].
	v := aScanner parseInt.
	parseInt := v == int ifTrue: [nil] ifFalse: [v].
	parseConstant := aScanner parseConstant

]

{ #category : 'Grail-Initialization' }
PyJsonParse >> setStrict: aBoolean [

	strict := aBoolean

]

{ #category : 'Grail-Parsing' }
PyJsonParse >> skipWhitespaceFrom: i [
	"The index of the first character from i that is not JSON whitespace."

	| j v |
	j := i.
	[j <= size
		and: [(v := (src at: j) asInteger) == 32
			or: [v == 10 or: [v == 13 or: [v == 9]]]]]
				whileTrue: [j := j + 1].
	^ j

]

{ #category : 'Grail-Parsing' }
PyJsonParse >> slice: first to: last [
	"The text from first to last, as a str."

	^ src copyFrom: first to: last

]

{ #category : 'Grail-Errors' }
PyJsonParse >> stopAt: i [
	"raise_stop_iteration: no value starts at i.  Parsing a whole document
	(decodeDocument), raise what JSONDecoder.raw_decode makes of that
	StopIteration, at the same position."

	whole == true ifTrue: [^ self fail: 'Expecting value' at: i].
	^ StopIteration @env1:___signalNew___: { i - 1 } kw: nil

]

{ #category : 'Grail-Parsing' }
PyJsonParse >> stringAt: start [
	"scanstring_unicode: the string literal whose opening quote is just before
	start, decoded.  A literal with no escape is a slice of the text."

	| begin i c hi lo chunk |
	begin := start - 1.
	i := start.
	[i <= size and: [(c := src at: i) ~~ $" and: [c ~~ $\]]] whileTrue: [
		(strict and: [c asInteger < 32]) ifTrue: [
			^ self fail: 'Invalid control character at' at: i].
		i := i + 1].
	i > size ifTrue: [^ self fail: 'Unterminated string starting at' at: begin].
	c == $" ifTrue: [
		next := i + 1.
		^ self slice: start to: i - 1].
	out := WriteStream on: Unicode7 new.
	self putFrom: start to: i - 1.
	[c == $"] whileFalse: [
		"c is the backslash at i."
		i := i + 1.
		i > size ifTrue: [^ self fail: 'Unterminated string starting at' at: begin].
		c := src at: i.
		c == $u
			ifTrue: [
				i + 4 > size ifTrue: [^ self fail: 'Invalid \uXXXX escape' at: i].
				hi := self hex4At: i + 1.
				hi == nil ifTrue: [^ self fail: 'Invalid \uXXXX escape' at: i].
				i := i + 5.
				"A high surrogate escape followed by another escape is a pair when
				the second is a low surrogate; _json.c looks only when a character
				follows the second escape."
				((hi >= 16rD800 and: [hi <= 16rDBFF])
					and: [i + 5 < size
					and: [(src at: i) == $\ and: [(src at: i + 1) == $u]]]) ifTrue: [
						lo := self hex4At: i + 2.
						lo == nil ifTrue: [^ self fail: 'Invalid \uXXXX escape' at: i + 1].
						(lo >= 16rDC00 and: [lo <= 16rDFFF]) ifTrue: [
							hi := 16r10000 + ((hi - 16rD800) bitShift: 10) + (lo - 16rDC00).
							i := i + 6]].
				self putCodePoint: hi]
			ifFalse: [
				hi := self escaped: c.
				hi == nil ifTrue: [^ self fail: 'Invalid \escape' at: i - 1].
				self put: hi.
				i := i + 1].
		chunk := i.
		[i <= size and: [(c := src at: i) ~~ $" and: [c ~~ $\]]] whileTrue: [
			(strict and: [c asInteger < 32]) ifTrue: [
				^ self fail: 'Invalid control character at' at: i].
			i := i + 1].
		i > size ifTrue: [^ self fail: 'Unterminated string starting at' at: begin].
		self putFrom: chunk to: i - 1].
	next := i + 1.
	^ out contents

]

{ #category : 'Grail-Parsing' }
PyJsonParse >> valueAt: i [
	"scan_once_unicode: the JSON value starting at i, or StopIteration(i)."

	| c |
	i > size ifTrue: [^ self stopAt: i].
	c := src at: i.
	c == $" ifTrue: [^ self stringAt: i + 1].
	c == ${ ifTrue: [^ self objectAt: i + 1].
	c == $[ ifTrue: [^ self arrayAt: i + 1].
	c == $n ifTrue: [
		(self word: 'null' at: i) ifTrue: [
			next := i + 4.
			^ None]].
	c == $t ifTrue: [
		(self word: 'true' at: i) ifTrue: [
			next := i + 4.
			^ true]].
	c == $f ifTrue: [
		(self word: 'false' at: i) ifTrue: [
			next := i + 5.
			^ false]].
	c == $N ifTrue: [
		(self word: 'NaN' at: i) ifTrue: [^ self constant: 'NaN' at: i]].
	c == $I ifTrue: [
		(self word: 'Infinity' at: i) ifTrue: [^ self constant: 'Infinity' at: i]].
	c == $- ifTrue: [
		(self word: '-Infinity' at: i) ifTrue: [^ self constant: '-Infinity' at: i]].
	^ self numberAt: i

]

{ #category : 'Grail-Parsing' }
PyJsonParse >> word: aString at: i [
	"Is aString, the whole of it, at i?"

	| n |
	n := aString size.
	i + n - 1 > size ifTrue: [^ false].
	2 to: n do: [:k |
		(src at: i + k - 1) == (aString at: k) ifFalse: [^ false]].
	^ true

]

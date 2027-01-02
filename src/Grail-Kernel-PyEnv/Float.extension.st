Extension { #name : 'Float' }

{ #category : 'Grail-Class Methods' }
Float class >> ___asciiDigitValue___: ch radix: radix [
	"Strict ASCII-only digit value in [0, radix), nil otherwise --
	float.fromhex is ASCII-only throughout (mantissa hex digits AND
	the decimal exponent), unlike float()'s decimal literal parser
	(___consumeDigitRun___:from:into:), which deliberately accepts any
	Unicode decimal digit.  fromhex must NOT (test_invalid_inputs:
	fullwidth Unicode digits are rejected, e.g. '0x1p０')."

	| d |
	((ch @env0:>= $0) and: [ch @env0:<= $9])
		ifTrue: [d := ch @env0:asInteger @env0:- $0 @env0:asInteger]
		ifFalse: [
			((ch @env0:>= $a) and: [ch @env0:<= $f])
				ifTrue: [d := (ch @env0:asInteger @env0:- $a @env0:asInteger) @env0:+ 10]
				ifFalse: [
					((ch @env0:>= $A) and: [ch @env0:<= $F])
						ifTrue: [d := (ch @env0:asInteger @env0:- $A @env0:asInteger) @env0:+ 10]
						ifFalse: [^ nil]]].
	(d @env0:>= radix) ifTrue: [^ nil].
	^ d

]

{ #category : 'Grail-Initialization' }
Float class >> ___boundedExponent___: aString [
	"The integer aString spells, an optionally signed run of ASCII digits,
	or plus or minus 10 ** 18 for one past that.  An exponent may have any
	number of digits, and one that large decides the result whatever digits
	precede it, so do not build an integer LargeInteger may not hold."

	| i size sign |
	size := aString @env0:size.
	i := 1.
	sign := 1.
	((i @env0:<= size) and: [(aString @env0:at: i) @env0:== $-]) ifTrue: [sign := -1. i := 2].
	((i @env0:<= size) and: [(aString @env0:at: i) @env0:== $+]) ifTrue: [i := 2].
	[(i @env0:<= size) and: [(aString @env0:at: i) @env0:== $0]] @env0:whileTrue: [i := i @env0:+ 1].
	(i @env0:> size) ifTrue: [^ 0].
	((size @env0:- i) @env0:>= 18) ifTrue: [^ sign @env0:* 1000000000000000000].
	^ sign @env0:* ((aString @env0:copyFrom: i to: size) @env0:asInteger)

]

{ #category : 'Grail-Error Messages' }
Float class >> ___cannotConvertMessageFor: anObject [

	^ 'could not convert string to float: ' @env0:, anObject __repr__

]

{ #category : 'Grail-Initialization' }
Float class >> ___coerceFloatResult___: result from: dunderName [
	"CPython's float() protocol: __float__ must return a float.  A
	strict float SUBCLASS instance is accepted too but DEPRECATED
	(warns, then coerces to the plain wrapped value); anything else
	(including a plain int, e.g. Foo4.__float__ returning 42) is
	TypeError (test_float.py's test_floatconversion)."

	| warningsMod |
	(result isKindOf: float) ifTrue: [^ result].
	(result isKindOf: AbstractPyFloat) ifTrue: [
		warningsMod := (importlib @env1:modules) @env0:at: #warnings ifAbsent: [nil].
		warningsMod ifNotNil: [
			warningsMod warn: (dunderName @env0:,
				' returned non-float (type ' @env0:, (result @env0:class @env0:name @env0:asString)
				@env0:, ').  The ability to return an instance of a strict subclass of float '
				@env0:, 'is deprecated, and may be removed in a future version of Python.')
				_: DeprecationWarning].
		^ result @env0:value].
	TypeError ___signal___: (dunderName @env0:, ' returned non-float (type '
		@env0:, (self ___pyTypeNameFor___: result) @env0:, ')')

]

{ #category : 'Grail-Type Conversion' }
Float class >> ___consumeAsciiDigitRun___: str from: startIdx into: ws radix: radix [
	"Consume a run of plain ASCII digits (radix 10 or 16 -- no PEP 515
	underscores, float.fromhex has none) starting at startIdx, writing
	them verbatim to ws.  Returns {digitCount. nextIndex}; stops
	(without erroring) at the first non-matching character, same
	contract as ___consumeDigitRun___:from:into: but without the
	underscore handling."

	| i size count |
	size := str @env0:size.
	i := startIdx.
	count := 0.
	[(i @env0:<= size) and: [(self ___asciiDigitValue___: (str @env0:at: i) radix: radix) @env0:notNil]] @env0:whileTrue: [
		ws @env0:nextPut: (str @env0:at: i).
		count := count @env0:+ 1.
		i := i @env0:+ 1].
	^ Array @env0:with: count with: i

]

{ #category : 'Grail-Initialization' }
Float class >> ___consumeDigitRun___: str from: startIdx into: ws [
	"Consume a PEP 515 digit run (digit (['_'] digit)*) from str
	starting at startIdx, writing ASCII-normalized ('0'-'9') digits to
	ws -- any Unicode decimal digit is accepted per character, via
	Character>>digitValue, matching CPython's float('١٢٣.٤٥') support.
	Stops at the first character that is neither a digit nor an
	underscore (or at end of string) WITHOUT consuming it.  Signals
	(via self error:, caught by the caller) on a misplaced underscore --
	leading (first char of THIS run), trailing (last char of the whole
	string, or not immediately followed by a digit), or doubled --
	mirroring int's ___parseInt:radix:.  Returns {digitCount. nextIndex}."

	| i size count ch d |
	size := str @env0:size.
	i := startIdx.
	count := 0.
	[i @env0:<= size] @env0:whileTrue: [
		ch := str @env0:at: i.
		(ch @env0:== $_)
			ifTrue: [
				(i @env0:== startIdx) ifTrue: [self @env0:error: 'leading underscore'].
				((i @env0:+ 1) @env0:> size) ifTrue: [self @env0:error: 'trailing underscore'].
				(((str @env0:at: i @env0:+ 1) @env0:digitValue) @env0:isNil) ifTrue: [self @env0:error: 'bad underscore'].
				i := i @env0:+ 1]
			ifFalse: [
				d := ch @env0:digitValue.
				d @env0:isNil ifTrue: [^ Array @env0:with: count with: i].
				ws @env0:nextPut: (Character @env0:codePoint: 48 @env0:+ d).
				count := count @env0:+ 1.
				i := i @env0:+ 1]].
	^ Array @env0:with: count with: i

]

{ #category : 'Grail-Instance Creation' }
Float class >> ___emptyInstanceOf___: aSubclass [
	"See Object class >> ___emptyInstanceOf___:."

	^ self __new__: aSubclass _: 0.0

]

{ #category : 'Grail-String Representation' }
Float class >> ___fixExponentSign___: str [
	"GemStone's native Float>>printString omits the '+' on a POSITIVE
	scientific exponent ('1e16') where CPython's repr always shows an
	explicit sign ('1e+16'); negative exponents already agree ('1e-05'
	both sides).  Insert the missing '+' when present."

	| ePos |
	(str @env0:includes: $e) ifFalse: [^ str].
	ePos := str @env0:indexOf: $e.
	((ePos @env0:< str @env0:size) and: [(str @env0:at: ePos @env0:+ 1) @env0:~= $-])
		ifTrue: [^ (str @env0:copyFrom: 1 to: ePos) @env0:, '+'
			@env0:, (str @env0:copyFrom: ePos @env0:+ 1 to: str @env0:size)].
	^ str

]

{ #category : 'Grail-Initialization' }
Float class >> ___floatFromLongNumeral___: aString [
	"The Float for an unsigned decimal numeral of any length.  See
	___floatFromNumeral___: for its form.

	The kernel's reader rounds correctly, but it clips the exponent at about
	16,260 without counting the digits that offset it, so '1', 20,000 zeros and
	'e-20000' read as inf rather than 1.0; and an integer part of more than
	39,177 digits overflows LargeInteger.  So hand it an equal numeral it can
	read: 0.DDDe<point>, with no leading zeros and at most 801 digits.  No
	double, and no midpoint between two, has more than 768 significant digits,
	so the digits past 800 matter only as zero or not zero, which the last one
	records."

	| ePos mantissa exponent dotPos intCount digits size first last point ws |
	ePos := aString @env0:indexOf: $e.
	(ePos @env0:== 0) ifTrue: [ePos := aString @env0:indexOf: $E].
	(ePos @env0:== 0)
		ifTrue: [
			mantissa := aString.
			exponent := 0]
		ifFalse: [
			mantissa := aString @env0:copyFrom: 1 to: ePos @env0:- 1.
			exponent := self ___boundedExponent___:
				(aString @env0:copyFrom: ePos @env0:+ 1 to: aString @env0:size)].
	dotPos := mantissa @env0:indexOf: $. .
	(dotPos @env0:== 0)
		ifTrue: [
			digits := mantissa.
			intCount := mantissa @env0:size]
		ifFalse: [
			digits := (mantissa @env0:copyFrom: 1 to: dotPos @env0:- 1)
				@env0:, (mantissa @env0:copyFrom: dotPos @env0:+ 1 to: mantissa @env0:size).
			intCount := dotPos @env0:- 1].
	size := digits @env0:size.
	first := 1.
	[(first @env0:<= size) and: [(digits @env0:at: first) @env0:== $0]] @env0:whileTrue: [first := first @env0:+ 1].
	(first @env0:> size) ifTrue: [^ 0.0].
	point := ((intCount @env0:- first) @env0:+ 1) @env0:+ exponent.
	"The largest double is 0.17...e309; half the smallest is 0.24...e-323."
	(point @env0:> 309) ifTrue: [^ PlusInfinity @env0:shallowCopy].
	(point @env0:< -323) ifTrue: [^ 0.0].
	last := (first @env0:+ 799) @env0:min: size.
	ws := WriteStream @env0:on: String @env0:new.
	ws @env0:nextPutAll: '0.'.
	ws @env0:nextPutAll: (digits @env0:copyFrom: first to: last).
	[(last @env0:< size) and: [(digits @env0:at: last @env0:+ 1) @env0:== $0]] @env0:whileTrue: [last := last @env0:+ 1].
	(last @env0:< size) ifTrue: [ws @env0:nextPut: $1].
	ws @env0:nextPut: $e.
	ws @env0:nextPutAll: (point @env0:printString).
	^ self ___floatFromNumeral___: ws @env0:contents

]

{ #category : 'Grail-Initialization' }
Float class >> ___floatFromNumeral___: aString [
	"The Float nearest an unsigned decimal numeral: digits, an optional '.'
	and digits, an optional 'e' or 'E' with an optionally signed exponent, all
	ASCII with no underscores.  float() and the parser's float literals both
	come here.  In a numeral this short an exponent the kernel's reader clips
	already means inf or zero; ___floatFromLongNumeral___: has the rest."

	(aString @env0:size @env0:> 1000) ifTrue: [^ self ___floatFromLongNumeral___: aString].
	^ (Number @env0:fromStream: (ReadStreamPortable @env0:on: aString)) @env0:asFloat

]

{ #category : 'Grail-Class Methods' }
Float class >> ___fromNumberValue___: obj [
	"Shared plain-float extraction for from_number: -- usable by both
	float itself and AbstractPyFloat subclasses, which delegate here
	instead of duplicating the numeric-only rules."

	(obj isKindOf: float) ifTrue: [^ obj].
	"A class: its metaclass's."
	(obj isKindOf: Behavior) ifTrue: [
		(obj ___grailMetaclassSpecial___: #'__float__' with: #()) @env0:ifNotNil: [:answer |
			^ self ___coerceFloatResult___: answer @env0:value from: '__float__']].
	((obj @env0:class @env0:whichClassIncludesSelector: #'___float__:kw:' environmentId: 1) @env0:notNil) ifTrue: [
		^ self ___coerceFloatResult___: (obj ___float__: { } kw: nil) from: '__float__'
	].
	((obj @env0:class @env0:whichClassIncludesSelector: #__float__ environmentId: 1) @env0:notNil) ifTrue: [
		^ self ___coerceFloatResult___: obj __float__ from: '__float__'
	].
	"...or held as a CLASS ATTRIBUTE (``__float__ = f'', ``Cls.__float__ = f''): the send
	reaches PythonInstance >> doesNotUnderstand:, which calls it as CPython's
	slot lookup does (issue #1218)."
	((obj @env0:isKindOf: PythonInstance) and: [(obj ___typeDunder___: #'__float__') ~~ nil]) ifTrue: [
		^ self ___coerceFloatResult___: obj __float__ from: '__float__'
	].
	(obj isKindOf: Integer) ifTrue: [^ obj @env0:asFloat].
	(obj ___hasIndexDunder___) ifTrue: [
		^ (obj __index__) @env0:asFloat
	].
	TypeError ___signal___: ('must be real number, not '
		@env0:, (self ___pyTypeNameFor___: obj))

]

{ #category : 'Grail-Initialization' }
Float class >> ___intToFloatChecked___: anInteger [
	"Integer -> Float, but raise (matching CPython) rather than silently
	overflow to Infinity when the integer is too large to represent."

	| result |
	result := anInteger @env0:asFloat.
	((result @env0:_getKind) @env0:== 3) ifTrue: [
		OverflowError ___signal___: 'int too large to convert to float'].
	^ result

]

{ #category : 'Grail-Initialization' }
Float class >> ___new__: positional kw: kwargs [
	"``float.__new__(cls, *args, **kwargs)'' -- the target class first, then
	float()'s own arguments: the twin of Integer class >> ___new__:kw:.  A
	call with keywords or a second argument reached object's, which made an
	instance with no value or read the class as the value."

	| cls v inst nm |
	positional @env0:isEmpty ifTrue: [
		TypeError ___signal___: 'float.__new__(): not enough arguments'].
	cls := positional @env0:at: 1.
	(cls isKindOf: Behavior) ifFalse: [
		TypeError ___signal___: 'float.__new__(X): X is not a type object ('
			@env0:, cls ___pyTypeNameForError___ @env0:, ')'].
	"An enum over float is on Enum's chain, so only the MRO shows it is one."
	(cls == Float or: [(cls @env0:inheritsFrom: AbstractPyFloat)
		or: [(importlib @env0:___visibleMroOf___: cls) @env0:includesIdentical: Float]]) ifFalse: [
			nm := (cls ___pyAttrLoad___: #'__name__') @env0:asString.
			TypeError ___signal___: 'float.__new__(' @env0:, nm @env0:, '): '
				@env0:, nm @env0:, ' is not a subtype of float'].
	v := self _new: (positional @env0:copyFrom: 2 to: positional @env0:size) kw: kwargs.
	"float itself holds its value in the object, with no slot to store in."
	cls == Float ifTrue: [^ v].
	inst := cls @env0:new.
	inst @env0:dynamicInstVarAt: #'___builtinValue___' put: v.
	^ inst

]

{ #category : 'Grail-Initialization' }
Float class >> ___newFromBytes___: byteObj original: original [
	"float(b) for a bytes-like object.  Bytes are parsed byte-wise, NOT
	as Unicode text, so only ASCII whitespace is stripped here -- e.g.
	the byte 0xA0 is Unicode NBSP (a whitespace char) when it's part of
	a STR, but as a raw BYTE it must NOT be trimmed: float(b'123\xa0')
	raises ValueError while float('123\xa0') (a real NBSP character)
	returns 123.0 (verified against real CPython; test_float.py's
	test_error_message)."

	| str |
	str := String @env0:new: byteObj @env0:size.
	1 @env0:to: byteObj @env0:size do: [:i |
		str @env0:at: i put: (Character @env0:codePoint: (byteObj @env0:at: i))].
	^ self ___parseFloatBody___:
		(str @env0:trimBoth: [:c | (c @env0:asInteger @env0:== 32) @env0:or: [c @env0:asInteger @env0:between: 9 and: 13]])
		original: original

]

{ #category : 'Grail-Initialization' }
Float class >> ___newFromString___: str [
	"float(s) for a str -- CPython strips full Unicode whitespace here."

	^ self ___newFromString___: str original: str

]

{ #category : 'Grail-Initialization' }
Float class >> ___newFromString___: aString original: anObject [
	"float() of aString, a str's text, with full Unicode whitespace stripped,
	a bad one reported as anObject, which is what float() was given."

	^ self ___parseFloatBody___: (aString @env0:trimBoth: [:c | c @env0:unicodeIsWhitespace]) original: anObject

]

{ #category : 'Grail-Initialization' }
Float class >> ___parseFloatBody___: trimmed original: original [
	"Convert the (already whitespace-trimmed) body of a float()
	argument per CPython's float literal grammar:
	    sign? ( digitpart ['.' [digitpart]] | '.' digitpart )
	          [('e'|'E') sign? digitpart]
	    | sign? ('inf'|'infinity'|'nan')          (case-insensitive)
	where digitpart ::= digit (['_'] digit)*  (PEP 515).  Builds an
	ASCII-clean numeral (underscores stripped, digits normalized,
	always at least one digit on each side of a written '.') and hands
	it to ___floatFromNumeral___:, which leaves the actual IEEE-754
	rounding to the vendor reader.

	An infinity or NaN is a COPY of the kernel's constant, as everywhere a
	Python operation makes a new float (#3302).  CPython's float('nan')
	is a new object each time, and a NaN is unequal even to itself, so
	only identity makes two references to one NaN compare equal: the
	shared PlusQuietNaN made [float('nan')] == [float('nan')] True and
	{float('nan'), float('nan')} one element.  A copy, not arithmetic
	(inf - inf), because the default NaN an invalid operation makes on
	x86 has its sign bit set; and shallowCopy, not copy, because
	Float >> copy signals for a NaN when FloatingPointError traps
	invalid operations.  math.nan, math.inf and json's NaN stay the
	single objects they are in CPython."

	| idx size sign lower ws r1 r2 r3 intCount fracCount expCount hasDot cleaned |
	^ [ | v |
		size := trimmed @env0:size.
		(size @env0:== 0) ifTrue: [self @env0:error: 'empty'].
		idx := 1.
		sign := 1.
		((trimmed @env0:at: 1) @env0:== $-) ifTrue: [sign := -1. idx := 2].
		((trimmed @env0:at: 1) @env0:== $+) ifTrue: [idx := 2].
		(idx @env0:> size) ifTrue: [self @env0:error: 'sign only'].
		lower := (trimmed @env0:copyFrom: idx to: size) @env0:asLowercase.
		(lower @env0:= 'inf' or: [lower @env0:= 'infinity']) ifTrue: [
			^ sign @env0:> 0 ifTrue: [PlusInfinity @env0:shallowCopy] ifFalse: [MinusInfinity @env0:shallowCopy]].
		(lower @env0:= 'nan') ifTrue: [
			^ sign @env0:> 0 ifTrue: [PlusQuietNaN @env0:shallowCopy] ifFalse: [MinusQuietNaN @env0:shallowCopy]].

		ws := WriteStream @env0:on: String @env0:new.
		r1 := self ___consumeDigitRun___: trimmed from: idx into: ws.
		intCount := r1 @env0:at: 1. idx := r1 @env0:at: 2.
		(intCount @env0:== 0) ifTrue: [ws @env0:nextPut: $0].
		hasDot := false. fracCount := 0.
		((idx @env0:<= size) and: [(trimmed @env0:at: idx) @env0:== $.]) ifTrue: [
			hasDot := true.
			ws @env0:nextPut: $..
			idx := idx @env0:+ 1.
			r2 := self ___consumeDigitRun___: trimmed from: idx into: ws.
			fracCount := r2 @env0:at: 1. idx := r2 @env0:at: 2.
			(fracCount @env0:== 0) ifTrue: [ws @env0:nextPut: $0]].
		(intCount @env0:== 0) ifTrue: [
			(hasDot @env0:and: [fracCount @env0:> 0]) ifFalse: [self @env0:error: 'no digits']].
		expCount := 0.
		((idx @env0:<= size) and: [(trimmed @env0:at: idx) @env0:asLowercase @env0:== $e]) ifTrue: [
			ws @env0:nextPut: $e.
			idx := idx @env0:+ 1.
			((idx @env0:<= size) and: [(trimmed @env0:at: idx) @env0:== $-])
				ifTrue: [ws @env0:nextPut: $-. idx := idx @env0:+ 1]
				ifFalse: [((idx @env0:<= size) and: [(trimmed @env0:at: idx) @env0:== $+]) ifTrue: [idx := idx @env0:+ 1]].
			r3 := self ___consumeDigitRun___: trimmed from: idx into: ws.
			expCount := r3 @env0:at: 1. idx := r3 @env0:at: 2.
			(expCount @env0:== 0) ifTrue: [self @env0:error: 'bad exponent']].
		(idx @env0:<= size) ifTrue: [self @env0:error: 'trailing garbage'].
		cleaned := ws @env0:contents.
		"The sign is applied by NEGATION, not by handing the reader a signed
		numeral.  ``-0'' has no written '.' or exponent, so Number>>fromStream:
		reads it as the INTEGER 0 and #asFloat then answers +0.0 -- float('-0')
		lost its sign bit where float('-0.0') kept it, and complex('-0j'), which
		is what repr(complex(0.0, -0.0)) produces, could not round-trip
		(test_repr_roundtrip).  inf/nan have already returned above, so v is a
		finite magnitude here and negating it is exact."
		v := self ___floatFromNumeral___: cleaned.
		sign @env0:< 0 ifTrue: [v := v @env0:negated].
		v
	] @env0:on: Error do: [:ex |
		BaseException @env0:___passStackOverflow___: ex.
		ValueError ___signal___: ('could not convert string to float: ' @env0:, (original __repr__))]

]

{ #category : 'Grail-Type Conversion' }
Float class >> ___parseHex___: hexString [
	"Create a float from a hexadecimal string (CPython float.fromhex):
	    sign? ( '0x' hexdigit* ['.' hexdigit*] ['p'|'P' sign? decdigit+]
	          | 'inf' | 'infinity' | 'nan' )               (case-insensitive)
	ASCII-only throughout, no PEP 515 underscores, and NO internal
	whitespace anywhere (only the string's outer ends are trimmed) --
	a single left-to-right scan (mirroring ___parseFloatBody___:) is
	what makes rejecting all of that free: any unconsumed character
	anywhere just falls out as 'trailing garbage' at the end.  All the
	significant hex digits are gathered into one integer M with a
	count f of fractional digits; the value is then the EXACT rational
	M * 2**(p - 4f), converted through Fraction/Integer asFloat so the
	final rounding is correct (round-half-even).  A magnitude beyond
	the float range is an OverflowError, matching CPython."

	| trimmed idx size sign lower mant intCount fracCount hasDot binExp expIdx expSign r1 r2 r3 digits first last m shift top mag |
	trimmed := hexString @env0:trimBoth.
	^ [ | v |
		size := trimmed @env0:size.
		(size @env0:== 0) ifTrue: [self @env0:error: 'invalid hexadecimal floating-point string'].
		idx := 1.
		sign := 1.
		((trimmed @env0:at: 1) @env0:== $-) ifTrue: [sign := -1. idx := 2].
		((trimmed @env0:at: 1) @env0:== $+) ifTrue: [idx := 2].
		(idx @env0:> size) ifTrue: [self @env0:error: 'invalid hexadecimal floating-point string'].
		lower := (trimmed @env0:copyFrom: idx to: size) @env0:asLowercase.
		(lower @env0:= 'inf' or: [lower @env0:= 'infinity']) ifTrue: [
			^ sign @env0:> 0 ifTrue: [PlusInfinity @env0:shallowCopy] ifFalse: [MinusInfinity @env0:shallowCopy]].
		(lower @env0:= 'nan') ifTrue: [^ PlusQuietNaN @env0:shallowCopy].

		"The '0x'/'0X' prefix is OPTIONAL (float.fromhex('1') == 1.0,
		no leading 0x needed) -- consume it only when it's actually
		there; otherwise fall straight into digit parsing below."
		(((idx @env0:+ 1) @env0:<= size) and: [(trimmed @env0:at: idx) @env0:== $0
			and: [((trimmed @env0:at: idx @env0:+ 1) @env0:asLowercase) @env0:== $x]])
			ifTrue: [idx := idx @env0:+ 2].

		mant := WriteStream @env0:on: String @env0:new.
		r1 := self ___consumeAsciiDigitRun___: trimmed from: idx into: mant radix: 16.
		intCount := r1 @env0:at: 1. idx := r1 @env0:at: 2.
		hasDot := false. fracCount := 0.
		((idx @env0:<= size) and: [(trimmed @env0:at: idx) @env0:== $.]) ifTrue: [
			hasDot := true.
			idx := idx @env0:+ 1.
			r2 := self ___consumeAsciiDigitRun___: trimmed from: idx into: mant radix: 16.
			fracCount := r2 @env0:at: 1. idx := r2 @env0:at: 2].
		((intCount @env0:+ fracCount) @env0:== 0) ifTrue: [self @env0:error: 'invalid hexadecimal floating-point string'].

		binExp := 0.
		((idx @env0:<= size) and: [(trimmed @env0:at: idx) @env0:asLowercase @env0:== $p]) ifTrue: [
			idx := idx @env0:+ 1.
			expSign := 1.
			((idx @env0:<= size) and: [(trimmed @env0:at: idx) @env0:== $-])
				ifTrue: [expSign := -1. idx := idx @env0:+ 1]
				ifFalse: [((idx @env0:<= size) and: [(trimmed @env0:at: idx) @env0:== $+]) ifTrue: [idx := idx @env0:+ 1]].
			expIdx := idx.
			r3 := self ___consumeAsciiDigitRun___: trimmed from: idx into: (AppendStream @env0:on: String @env0:new) radix: 10.
			((r3 @env0:at: 1) @env0:== 0) ifTrue: [self @env0:error: 'invalid hexadecimal floating-point string'].
			idx := r3 @env0:at: 2.
			binExp := expSign @env0:* (self ___boundedExponent___: (trimmed @env0:copyFrom: expIdx to: idx @env0:- 1))].
		(idx @env0:<= size) ifTrue: [self @env0:error: 'invalid hexadecimal floating-point string'].

		"The digits may number more than a LargeInteger can hold, and only the
		leading ones can matter: keep 32 (128 bits), then a 1 if any digit
		dropped was not zero, which is all that rounding needs from the rest."
		digits := mant @env0:contents.
		size := digits @env0:size.
		first := 1.
		[(first @env0:<= size) and: [(digits @env0:at: first) @env0:== $0]] @env0:whileTrue: [first := first @env0:+ 1].
		(first @env0:> size) ifTrue: [^ sign @env0:> 0 ifTrue: [0.0] ifFalse: [0.0 @env0:negated]].
		shift := binExp @env0:- (4 @env0:* fracCount).
		last := (first @env0:+ 31) @env0:min: size.
		m := self ___parseHexInt___: (digits @env0:copyFrom: first to: last).
		(last @env0:< size) ifTrue: [
			shift := shift @env0:+ (4 @env0:* ((size @env0:- last) @env0:- 1)).
			[(last @env0:< size) and: [(digits @env0:at: last @env0:+ 1) @env0:== $0]] @env0:whileTrue: [last := last @env0:+ 1].
			m := (m @env0:* 16) @env0:+ ((last @env0:< size) ifTrue: [1] ifFalse: [0])].
		"The value is in [2 ** (top - 1), 2 ** top).  Decide one outside the
		double range here: the exponent may have any number of digits
		(test_from_hex: '0X1p123456789123456789' must OverflowError), and
		``2 raisedTo: shift'' must stay below GemStone's ~130144-bit
		LargeInteger ceiling.  The digits have to be counted in: '0x1.'
		and 600 zeros is 1.0, though its shift is -2400."
		top := m @env0:highBit @env0:+ shift.
		(top @env0:> 1024) ifTrue: [
			OverflowError ___signal___: 'hexadecimal value too large to represent as a float'].
		(top @env0:< -1074) ifTrue: [^ sign @env0:> 0 ifTrue: [0.0] ifFalse: [0.0 @env0:negated]].
		mag := shift @env0:>= 0
			ifTrue: [(m @env0:* (2 @env0:raisedTo: shift)) @env0:asFloat]
			ifFalse: [(m @env0:/ (2 @env0:raisedTo: shift @env0:negated)) @env0:asFloat].
		((mag @env0:_getKind) @env0:== 3) ifTrue: [
			OverflowError ___signal___: 'hexadecimal value too large to represent as a float'].
		v := sign @env0:> 0 ifTrue: [mag] ifFalse: [mag @env0:negated].
		v
	] @env0:on: Error do: [:ex |
		(ex isKindOf: OverflowError) ifTrue: [ex @env0:pass].
		ValueError ___signal___: 'invalid hexadecimal floating-point string'
	]

]

{ #category : 'Grail-Type Conversion' }
Float class >> ___parseHexInt___: s [
	"Parse a run of hexadecimal digits into an integer (the combined
	integer+fraction significand of a hex float).  Character>>digitValue
	returns nil for lowercase hex letters, so decode by range instead."

	| n |
	n := 0.
	s @env0:asUppercase @env0:do: [:ch |
		| d |
		((ch @env0:>= $0) and: [ch @env0:<= $9])
			ifTrue: [d := ch @env0:asInteger @env0:- $0 @env0:asInteger]
			ifFalse: [
				((ch @env0:>= $A) and: [ch @env0:<= $F])
					ifTrue: [d := (ch @env0:asInteger @env0:- $A @env0:asInteger) @env0:+ 10]
					ifFalse: [ValueError ___signal___: 'invalid hexadecimal floating-point string']].
		n := (n @env0:* 16) @env0:+ d].
	^ n

]

{ #category : 'Grail-Initialization' }
Float class >> ___pyTypeNameFor___: obj [
	"The PYTHON type name of obj for an error message: ``type(obj).__name__''.
	This used to map two Smalltalk class names (PyDict, OrderedCollection) and
	answer the raw class name for everything else, so ``float(object())'' named
	``'Object''', a function ``'BoundMethod''' and a module the module itself."

	^ obj ___pyTypeNameForError___

]

{ #category : 'Grail-Class Methods' }
Float class >> __getformat__: typestr [
	"float.__getformat__('double'|'float') -- Grail always runs on an
	IEEE-754 host, so both report the platform's native byte order
	(GemStone/the underlying hardware is little-endian on every
	platform Grail currently supports; a genuinely portable answer
	would need a runtime endianness probe, not worth it for a
	diagnostic-only classmethod)."

	(typestr isKindOf: CharacterCollection) ifFalse: [
		TypeError ___signal___: '__getformat__() argument must be str, not '
			@env0:, (self ___pyTypeNameFor___: typestr)].
	((typestr @env0:= 'double') @env0:or: [typestr @env0:= 'float']) ifFalse: [
		ValueError ___signal___: ('__getformat__() argument 1 must be ''double'' or '
			@env0:, '''float''')].
	^ 'IEEE, little-endian' @env0:asUnicodeString

]

{ #category : 'Grail-Protocol Refusal' }
Float class >> __getitem__: index [
	<grailProtocolRefusal>
	"``float[x]'' raises CPython's catchable TypeError.  A refusal, so a read of
	``__getitem__'' that reaches the class side is not an attribute (#1632)."

	^ TypeError ___signal___: 'type ''float'' is not subscriptable'

]

{ #category : 'Grail-Initialization' }
Float class >> __instancecheck__: anObject [
	"``float.__instancecheck__(x)'' -- what isinstance(x, float) answers: a Float
	(SmallDouble included) or an AbstractPyFloat wrapper (a float subclass).  As
	with int's twin hook, isinstance asks it only after its own ``isKindOf: Float''
	has failed, and a direct ``float.__instancecheck__(1.5)'' was False."

	^ (anObject isKindOf: Float) or: [anObject isKindOf: AbstractPyFloat]

]

{ #category : 'Grail-Instance Creation' }
Float class >> __new__ [
	"Create a new float instance with default value 0.0.
	In Python: float() or float.__new__(float)"

	^ 0.0

]

{ #category : 'Grail-Initialization' }
Float class >> __new__: obj [
	"Create a new float instance from an object.
	In Python: float(obj) or float.__new__(float, obj)"

	obj ifNil: [ ^ 0.0 ].

	"If already a float, return it"
	(obj isKindOf: float) ifTrue: [
		^ obj
	].

	"Try __float__ (varargs form first, mirroring int's __int__ probe --
	a vendored Fraction-shaped __float__ can carry defaulted params)."
	"A class: its metaclass's."
	(obj isKindOf: Behavior) ifTrue: [
		(obj ___grailMetaclassSpecial___: #'__float__' with: #()) @env0:ifNotNil: [:answer |
			^ self ___coerceFloatResult___: answer @env0:value from: '__float__']].
	((obj @env0:class @env0:whichClassIncludesSelector: #'___float__:kw:' environmentId: 1) @env0:notNil) ifTrue: [
		^ self ___coerceFloatResult___: (obj ___float__: { } kw: nil) from: '__float__'
	].
	((obj @env0:class @env0:whichClassIncludesSelector: #__float__ environmentId: 1) @env0:notNil) ifTrue: [
		^ self ___coerceFloatResult___: obj __float__ from: '__float__'
	].
	"...or held as a CLASS ATTRIBUTE (``__float__ = f'', ``Cls.__float__ = f''): the send
	reaches PythonInstance >> doesNotUnderstand:, which calls it as CPython's
	slot lookup does (issue #1218)."
	((obj @env0:isKindOf: PythonInstance) and: [(obj ___typeDunder___: #'__float__') ~~ nil]) ifTrue: [
		^ self ___coerceFloatResult___: obj __float__ from: '__float__'
	].

	"Try to convert from integer"
	(obj isKindOf: Integer) ifTrue: [
		^ self ___intToFloatChecked___: obj
	].

	"No __float__: fall back to __index__ (PEP 357), same as int()
	(test_float.py: float(MyIndex(42)) == 42.0, and MyIndex(2**2000)
	must OverflowError just like a literal 2**2000 would)."
	(obj ___hasIndexDunder___) ifTrue: [
		^ self ___intToFloatChecked___: obj __index__
	].

	"A str holding lone surrogates: see Integer class >> __new__:."
	(obj isKindOf: PyStrSurrogate) ifTrue: [
		^ ValueError ___signal___: (self ___cannotConvertMessageFor: obj)].
	"Try to convert from string"
	(obj isKindOf: CharacterCollection) ifTrue: [
		^ self ___newFromString___: obj
	].
	"A str Grail boxes -- a StrEnum member: see Integer class >> __new__:."
	(obj isKindOf: AbstractPyStr) ifTrue: [
		^ self ___newFromString___: obj @env0:___pyPlainStr___ original: obj].

	"Bytes-like objects parse the same as the equivalent str (test_float.py
	test_non_numeric_input_types, test_float_memoryview) -- but see
	___newFromBytes___:original: for why the whitespace rule differs."
	(obj isKindOf: ByteArray) ifTrue: [
		^ self ___newFromBytes___: obj original: obj
	].

	"Any other buffer: a Python class whose own __buffer__ exports one,
	released once copied (#2815) -- array.array is one -- or an object
	answering tobytes(), as a memoryview does.  Integer class >> __new__:
	is the twin."
	(memoryview ___definesPythonHook___: #'__buffer__:' for: obj) ifTrue: [
		^ self ___newFromBytes___: (memoryview ___bytesExportedBy___: obj) original: obj].
	((obj @env0:class @env0:whichClassIncludesSelector: #tobytes environmentId: 1) @env0:notNil) ifTrue: [
		^ self ___newFromBytes___: obj tobytes original: obj
	].

	"Otherwise, error"
	TypeError ___signal___: ('float() argument must be a string or a real number, not '''
		@env0:, (self ___pyTypeNameFor___: obj) @env0:, '''')

]

{ #category : 'Grail-Initialization' }
Float class >> __new__: obj _: value [
	"CPython ``float.__new__(cls, value)'': Python's __new__ always takes the
	target CLASS as its first positional, so a hand-written float-subclass /
	data-mixed-enum __new__ forwarding to its base -- ``obj = float.__new__(
	cls, v)'' in an enum member's __new__ (test_dir_on_sub for float variants)
	-- lands here with obj = the class and value = the float value, NOT two
	numeric args.  float() never takes 2 positionals, so a leading Behavior is
	unambiguously the allocation form: build a cls instance carrying
	float(value).  Mirrors int.__new__: obj _: base."

	(obj isKindOf: Behavior) ifTrue: [^ self ___new__: { obj. value } kw: nil].
	^ TypeError ___signal___: 'float expected at most 1 argument, got 2'

]

{ #category : 'Grail-Initialization' }
Float class >> _new: positional kw: kwargs [
	"Kwargs constructor entry: float(x) -- the generic class-call
	(Object class>>value:value:) forwards keyword calls here.
	CPython's float() takes NO keyword arguments at all (unlike int(),
	which at least has 'base')."

	(kwargs @env0:notNil and: [kwargs @env0:notEmpty]) ifTrue: [
		TypeError ___signal___: 'float() takes no keyword arguments'
	].
	(positional @env0:isEmpty) ifTrue: [^ self __new__].
	(positional @env0:size @env0:= 1) ifTrue: [^ self __new__: (positional @env0:at: 1)].
	TypeError ___signal___: ('float expected at most 1 argument, got '
		@env0:, positional @env0:size @env0:printString)

]

{ #category : 'Grail-Class Methods' }
Float class >> from_number [
	"float.from_number() with no argument -- CPython raises TypeError
	rather than defaulting to 0.0 the way float() does."

	TypeError ___signal___: 'from_number() missing required argument: ''x'' (pos 1)'

]

{ #category : 'Grail-Class Methods' }
Float class >> from_number: obj [
	"CPython 3.14's float.from_number(x): a STRICTLY NUMERIC variant of
	float(x) -- accepts a float, an int, or anything with __float__/
	__index__, but (unlike float(x)) rejects str/bytes outright.  Usable
	on a subclass (Cls.from_number(x) returns a Cls instance) the same
	way the plain constructor is."

	| v |
	v := float ___fromNumberValue___: obj.
	self @env0:== float ifTrue: [^ v].
	^ self value: (Array @env0:with: v) value: nil

]

{ #category : 'Grail-Class Methods' }
Float class >> fromhex: hexString [
	"CPython's float.fromhex is usable on a subclass too, and -- like
	calling the subclass directly -- runs the parsed value through the
	subclass's own __new__/__init__ (test_float.py's HexFloatTestCase
	test_subclass: ``class F(float): def __new__(cls, v): return
	float.__new__(cls, v + 1)''; F.fromhex(...) must add 1 too)."

	| v |
	v := self ___parseHex___: hexString.
	self @env0:== float ifTrue: [^ v].
	^ self value: (Array @env0:with: v) value: nil

]

{ #category : 'Grail-Arithmetic' }
Float >> ___checkedOperand___: other [
	"An arithmetic operand, with an integer too large for a float turned into
	CPython's OverflowError instead of an infinity.

	GemStone coerces silently, so ``1.0 + 10**1000'' answered inf where CPython
	raises ``int too large to convert to float''.  An inf is the shape of
	failure that TRAVELS: it propagates through every later operation and is
	reported far from the addition that produced it, and sum() is the common
	way to reach it -- test_builtin test_sum adds a float to 10**1000 and
	expects the raise.

	float(x) has always raised here (float class >> ___intToFloatChecked___);
	it was only MIXED ARITHMETIC that coerced, so the same conversion answered
	two different things depending on whether the caller spelled it out.  This
	is that method, applied to the operand.

	Only an Integer is checked.  A Fraction or a ScaledDecimal is left to
	GemStone's own coercion, which is what it was before; widening this is a
	separate question about those types rather than about int."

	(other @env0:isKindOf: Integer) ifTrue: [
		^ float ___intToFloatChecked___: other].
	^ other

]

{ #category : 'Grail-Conversion' }
Float >> ___checkIntConvertible___ [
	"Raise CPython's error when this float has no int value: ValueError for a
	NaN, OverflowError for an infinity -- what PyLong_FromDouble raises for
	int(), math.trunc(), math.floor(), math.ceil() and round() alike
	(Objects/longobject.c:435).  int(float('inf')) reached the kernel's
	truncated, which answers the infinity itself, and the result check then
	said ``__int__ returned non-int (type Float)''."

	| kind |
	kind := self @env0:_getKind.
	(kind @env0:> 4) ifTrue: [ValueError ___signal___: 'cannot convert float NaN to integer'].
	(kind @env0:== 3) ifTrue: [OverflowError ___signal___: 'cannot convert float infinity to integer']

]

{ #category : 'Grail-Comparison' }
Float >> ___comparandFor___: aNumber [
	"The value aNumber is compared with this float as.  CPython's
	float_richcompare compares an int with an INFINITY as if the int were 0,
	since the infinity's magnitude exceeds any int (Objects/floatobject.c:
	396-405).  The kernel converts the int to a float first, and from 2**1024
	up that is an infinity too, so ``float('inf') == 2**2000'' was True and
	``-float('inf') < -2**2000'' False.  A NaN already compares False either
	way, and every finite comparison is exact."

	((aNumber @env0:isKindOf: Integer) and: [(self @env0:_getKind) @env0:== 3])
		ifTrue: [^ 0].
	^ aNumber

]

{ #category : 'Grail-Arithmetic' }
Float >> ___fabs___ [
	"C's fabs: the receiver with its sign bit clear, which is what CPython's
	float_abs answers (Objects/floatobject.c:825).  The kernel's abs compares
	with zero instead, so it answered -0.0 for -0.0 -- abs(-0.0), math.fabs
	and math.copysign (which builds on the magnitude) all inherited it, and
	cmath's sign-of-zero results came out wrong."

	^ (self @env0:signBit) @env0:== 1
		ifTrue: [self @env0:negated]
		ifFalse: [self]

]

{ #category : 'Grail-Arithmetic' }
Float >> ___pyDivModPair___: other [
	"CPython's float_divmod (Objects/floatobject.c), answering the Array
	{ floordiv. mod }.

	Upstream DERIVES both // and % from this one routine, and deriving them
	here too is the point: Grail computed each separately and they disagreed
	with CPython in different places.  The quotient never took the ``div -= 1''
	that accompanies the remainder's sign adjustment, so ``0.1 // -inf'' was
	0.0 where CPython says -1.0; and neither produced the signed zero quotient,
	so ``0.0 // -1.0'' was 0.0 where CPython says -0.0.

	The caller has already rejected a zero divisor and a non-numeric operand.

	Note the zero-divisor MESSAGE is a plain 'division by zero' for all three
	entry points.  CPython's C source carries distinct strings ('float floor
	division by zero', 'float modulo', 'float divmod()'), and writing those in
	from memory cost a test_builtin regression: 3.14 unified them, and
	test_divmod pins the unified wording.  Measure the message, do not recall
	it."

	| vx wx mod div floordiv |
	vx := self @env0:asFloat.
	wx := other @env0:asFloat.
	"NaN anywhere, or an INFINITE DIVIDEND: fmod is NaN and everything derived
	from it is NaN.  An infinite DIVISOR is deliberately NOT special-cased --
	fmod(x, +-inf) is x, and it is the sign adjustment below that turns
	``0.1 // -inf'' into -1.0 rather than any infinity rule."
	(((vx @env0:_getKind) @env0:> 4)
		@env0:or: [((wx @env0:_getKind) @env0:> 4)
		@env0:or: [(vx @env0:_getKind) @env0:== 3]]) ifTrue: [
			^ Array @env0:with: (PlusQuietNaN @env0:shallowCopy) with: (PlusQuietNaN @env0:shallowCopy)].
	"fmod, with the two operands asFraction cannot express."
	((wx @env0:_getKind) @env0:== 3)
		ifTrue: [mod := vx]
		ifFalse: [(vx @env0:= 0.0)
			ifTrue: [mod := vx]
			ifFalse: [mod := vx ___pyFmod___: wx]].
	div := (vx @env0:- mod) @env0:/ wx.
	(mod @env0:= 0.0)
		ifTrue: [
			"A zero remainder takes the DIVISOR's sign, which is the half
			GemStone's \\ does not do reliably."
			mod := (wx @env0:signBit) @env0:== 1
				ifTrue: [0.0 @env0:negated] ifFalse: [0.0]]
		ifFalse: [
			"A non-zero remainder must take the divisor's sign too; when it does
			not, shift it one divisor up AND drop the quotient by one.  Dropping
			the quotient is what Grail was missing."
			((wx @env0:< 0) @env0:~~ (mod @env0:< 0)) ifTrue: [
				mod := mod @env0:+ wx.
				div := div @env0:- 1.0]].
	((div @env0:_getKind) @env0:== 3)
		ifTrue: [floordiv := div]
		ifFalse: [(div @env0:= 0.0)
			ifTrue: [
				"A zero quotient carries the sign of the TRUE quotient vx/wx."
				floordiv := ((vx @env0:signBit) @env0:== (wx @env0:signBit))
					ifTrue: [0.0] ifFalse: [0.0 @env0:negated]]
			ifFalse: [
				floordiv := div @env0:floor @env0:asFloat.
				"fp division leaves div very slightly off an integral value;
				upstream snaps it to the nearer one."
				((div @env0:- floordiv) @env0:> 0.5) ifTrue: [
					floordiv := floordiv @env0:+ 1.0]]].
	^ Array @env0:with: floordiv with: mod

]

{ #category : 'Grail-Arithmetic' }
Float >> ___pyFmod___: other [
	"C fmod(self, other): self - n*other with n = trunc(self/other), computed
	EXACTLY.

	GemStone's rem: and \\ take n from the ROUNDED double quotient, and that is
	a DIFFERENT n whenever the true quotient sits just below an integer.  The
	standard case is a divisor of 0.1: the stored double is slightly MORE than
	a tenth, so the true 1.0/0.1 is 9.999..., fmod's n is 9 and the remainder
	is 0.09999999999999995 -- while the rounded quotient is exactly 10.0, n is
	10, and ``1.0 rem: 0.1'' answers 0.0.  Every disagreement Grail's float //,
	% and divmod had with CPython on a 0.1-like divisor came from that one
	substitution, and so did math.fmod.

	asFraction is the float's exact binary value, so the quotient and the
	product are exact.  fmod's result is always exactly representable in the
	format, so the closing asFloat is a conversion and not a second rounding.

	The caller handles a zero, infinite or NaN operand: asFraction has no
	meaning for those."

	| n |
	"|self| < |other| means n is 0 and the remainder is self -- sound, and it
	skips the Fraction arithmetic entirely for the commonest shape (a value
	reduced modulo a larger period).  There is no cheap SOUND test for the
	general case: the whole defect is that a rounded quotient can look correct,
	so ``the double answer passes a plausibility check'' does not license it."
	(self @env0:abs @env0:< other @env0:abs) ifTrue: [^ self].
	n := (self @env0:asFraction @env0:/ other @env0:asFraction) @env0:truncated.
	^ (self @env0:asFraction @env0:- (n @env0:* other @env0:asFraction)) @env0:asFloat

]

{ #category : 'Grail-Arithmetic - Reverse' }
Float >> ___reflectedOperand___: other [
	"``other'' as the float a REFLECTED operator computes with, or nil.

	CPython's float methods take an int or a float on either side and answer
	NotImplemented for anything else, so these do too -- which also lets
	___binOpFallback___, which now finds them, go on to its own TypeError.

	Grail's float had no reflected methods at all, so ``super().__rtruediv__(x)''
	in a float subclass raised AttributeError ('super' object has no attribute
	'__rtruediv__').  test_statistics' MyFloat is written exactly that way."

	(other @env0:isKindOf: Float) ifTrue: [^ other].
	(other @env0:isKindOf: Integer) ifTrue: [^ float ___intToFloatChecked___: other].
	(other @env0:isKindOf: Boolean) ifTrue: [^ other ifTrue: [1.0] ifFalse: [0.0]].
	((other @env0:isKindOf: AbstractPyFloat) or: [other @env0:isKindOf: AbstractPyInt])
		ifTrue: [^ other @env0:asFloat].
	^ nil

]

{ #category : 'Grail-Arithmetic' }
Float >> __abs__ [
	"Return absolute value: fabs, so abs(-0.0) is 0.0."

	^ self ___fabs___

]

{ #category : 'Grail-Arithmetic' }
Float >> __add__: other [
	"Add two floats or float and other number."

	"A Python subclass of int or float may claim the operation first
	(object >> ___numericReflectedFirst___:selector:)."
	(other @env0:isSpecial) ifFalse: [ | pri |
		pri := self ___numericReflectedFirst___: other selector: #'__radd__:'.
		pri == nil ifFalse: [^ pri]].
	(other isKindOf: Number) ifTrue: [^ self @env0:+ (self ___checkedOperand___: other)].
	(self ___isPyIntOperand___: other) ifTrue: [^ self @env0:+ (other __index__)].
	^ self ___binOpFallback___: other op: '+' reflected: #'__radd__:'

]

{ #category : 'Grail-Conversion' }
Float >> __bool__ [
	"Return True if float is non-zero."

	^ (self @env0:~= 0.0)

]

{ #category : 'Grail-Rounding' }
Float >> __ceil__ [
	"Return ceiling (smallest integer >= self).  NaN/Infinity have no
	integer ceiling -- CPython raises ValueError/OverflowError rather
	than let a NaN/inf SmallDouble>>ceiling do something ill-defined
	(test_float.py's test_float_ceil)."

	self ___checkIntConvertible___.
	^ self @env0:ceiling

]

{ #category : 'Grail-Type' }
Float >> __class__ [
	"Python ``type(x)'' is ``float'' for every float.  GemStone's concrete
	representations (immediate SmallDouble, heap Float) are an
	implementation detail; without this override ``type(5.0)'' answers
	SmallDouble and ``type(5.0) is float'' — and test_math test_prod's
	``type(prod([1, 2.0, ...])) == float'' — are False.  Mirrors
	int>>__class__ (SmallInteger/LargeInteger → int)."

	^ float

]

{ #category : 'Grail-Arithmetic' }
Float >> __divmod__: other [
	"Return (quotient, remainder) as a tuple.

	One call to ___pyDivModPair___ rather than one each to __floordiv__ and
	__mod__: upstream divmod IS that routine, and calling it once also means
	the exact fmod behind it runs once instead of twice.

	The operand guard stays here, ahead of it, because __floordiv__ declines by
	RAISING and names ``//'' -- a divmod() call must report divmod()."

	| d |
	"A Python subclass of int or float may claim the operation first
	(object >> ___numericReflectedFirst___:selector:)."
	(other @env0:isSpecial) ifFalse: [ | pri |
		pri := self ___numericReflectedFirst___: other selector: #'__rdivmod__:'.
		pri == nil ifFalse: [^ pri]].
	d := nil.
	(other isKindOf: Number) ifTrue: [d := other]
	ifFalse: [
		(self ___isPyIntOperand___: other) ifTrue: [d := other __index__]].
	d == nil ifTrue: [
		^ self ___binOpFallback___: other op: 'divmod()' reflected: #'__rdivmod__:'].
	(ZeroDivisionError @env0:___isZeroDivisor___: d) ifTrue: [
		ZeroDivisionError ___signal___: 'division by zero'].
	^ tuple @env0:withAll: (self ___pyDivModPair___: d)

]

{ #category : 'Grail-Documentation' }
Float >> __doc__ [

	"An instance's docstring is its type's, as in CPython, where an instance
	finds ``__doc__'' in its type's dict: builtin types answer CPython's
	text (Object >> ___builtinTypeDocstring___), and an instance of a Python
	subclass answers its own class's docstring or None.  This answered a
	hand-written copy of float's text."

	^ self ___docstringOfClass___: self __class__

]

{ #category : 'Grail-Comparison' }
Float >> __eq__: other [
	"Equality comparison.  complex first: kernel env-0 = would try
	GemStone Number coercion and send #_getKind to complex (DNU).  For a
	Python object carrying its OWN __eq__ (Fraction/Decimal/user Rational),
	mirror CPython's reflected == and defer to it -- kernel = cannot compare
	a Float to such a PythonInstance and just answers false, so
	0.40625 == Fraction(13, 32) was wrongly False.  A plain object with only
	the inherited identity __eq__ keeps the kernel = (identity) answer."

	(other isKindOf: complex) ifTrue: [^ other __eq__: self].
	"bool is an int subclass in Python (True == 1.0, False == 0.0), but Grail's
	bool maps to the kernel Boolean (not a Number), so ``self = other'' would
	answer false.  Defer to bool>>__eq__, which compares as an integer -- WITHOUT
	this, equality is non-transitive (1 == 1.0, 1 == True, but 1.0 != True),
	which corrupts a set/dict bucket where 1 / 1.0 / True collapse together."
	(other isKindOf: Boolean) ifTrue: [^ other @env1:__eq__: self].
	"A wheel's own object -- numpy.float64, a C type's instance -- compares by
	its C slot: the reflected == that CPython makes once this side answers
	NotImplemented.  It answered false outright, so ``3 == box'' was False
	where ``box == 3'' was True."
	(other isKindOf: ShimForeignObject) ifTrue: [^ other __eq__: self].
	"...and so does a Python class over a kernel container, ``class C(list)''
	with its own __eq__, which is not a PythonInstance (test_descr
	test_rich_comparisons)."
	(self ___cmpOperandOwnsEq___: other)
		ifTrue: [^ other @env0:perform: #'__eq__:' env: 1 withArguments: { self }].
	^ self @env0:= (self ___comparandFor___: other)

]

{ #category : 'Grail-Conversion' }
Float >> __float__ [
	"Return self (already a float)."

	^ self

]

{ #category : 'Grail-Rounding' }
Float >> __floor__ [
	"Return floor (largest integer <= self).  NaN/Infinity have no
	integer floor -- see __ceil__'s twin guard."

	self ___checkIntConvertible___.
	^ self @env0:floor

]

{ #category : 'Grail-Arithmetic' }
Float >> __floordiv__: other [
	"Floor division.  Python ``float // x'' always yields a FLOAT (``0.1 //
	1.0'' is 0.0, not 0).

	The value comes from ___pyDivModPair___, which is CPython's float_divmod:
	// and % are two halves of ONE routine upstream, and computing them apart
	is what let them drift.  See that method for the two families this fixed.

	The operand TYPE is checked BEFORE the divisor's value, as CPython does:
	``1.0 // 0j'' is a TypeError -- complex has no floor division -- and NOT a
	ZeroDivisionError."

	| d |
	"A Python subclass of int or float may claim the operation first
	(object >> ___numericReflectedFirst___:selector:)."
	(other @env0:isSpecial) ifFalse: [ | pri |
		pri := self ___numericReflectedFirst___: other selector: #'__rfloordiv__:'.
		pri == nil ifFalse: [^ pri]].
	d := nil.
	(other isKindOf: Number) ifTrue: [d := self ___checkedOperand___: other]
	ifFalse: [
		(self ___isPyIntOperand___: other) ifTrue: [d := other __index__]].
	d == nil ifTrue: [
		^ self ___binOpFallback___: other op: '//' reflected: #'__rfloordiv__:'].
	(ZeroDivisionError @env0:___isZeroDivisor___: d) ifTrue: [
		ZeroDivisionError ___signal___: 'division by zero'].
	^ (self ___pyDivModPair___: d) @env0:at: 1

]

{ #category : 'Grail-String Representation' }
Float >> __format__: formatSpec [
	"Format the float per the full format-spec mini-language
	(f/F/e/E/g/G/% types, precision, sign, width, grouping) — see the
	shared engine in builtins ___formatValue___:spec:.  Previously
	float had NO __format__, so ``'{:.2f}'.format(x)`` died in the
	DNU path with an uncatchable MessageNotUnderstood.

	The engine answers str() for an empty spec itself, and checks that the
	spec IS a str first; a preamble here asked a None spec for #isEmpty."

	^ (builtins instance) ___formatValue___: self spec: formatSpec

]

{ #category : 'Grail-Comparison' }
Float >> __ge__: other [
	"Greater than or equal comparison."

	(other isKindOf: Number) ifTrue: [^ self @env0:>= (self ___comparandFor___: other)].
	(self ___isPyIntOperand___: other) ifTrue: [
		^ self @env0:>= (self ___comparandFor___: other __index__)
	].
	^ self ___cmpFallback___: other op: '>=' reflected: #'__le__:'

]

{ #category : 'Grail-Pickle Support' }
Float >> __getnewargs__ [
	"CPython's float.__getnewargs__: (float(self),) (Objects/floatobject.c:
	1673-1677).  AbstractPyFloat answers it for a Python subclass of float; a
	plain float had none."

	| tupleClass |
	tupleClass := Python @env0:at: #tuple otherwise: Array.
	^ tupleClass @env0:withAll: { self }

]

{ #category : 'Grail-Comparison' }
Float >> __gt__: other [
	"Greater than comparison."

	(other isKindOf: Number) ifTrue: [^ self @env0:> (self ___comparandFor___: other)].
	(self ___isPyIntOperand___: other) ifTrue: [
		^ self @env0:> (self ___comparandFor___: other __index__)
	].
	^ self ___cmpFallback___: other op: '>' reflected: #'__lt__:'

]

{ #category : 'Grail-Hashing' }
Float >> __hash__ [
	"CPython numeric hash for a finite double.  The value is exactly the
	dyadic rational numer/den (den a power of two), so its hash is
	(|numer| * inverse(den)) mod P with the sign of numer, P = 2**61 - 1
	(sys.hash_info.modulus).  This makes hash agree across numeric types:
	hash(2.0) == hash(2) == hash(Fraction(2)) and hash(2.5) ==
	hash(Fraction(5, 2)) (test_fractions testHash; mixed int/float/Fraction
	dict and set lookups).  Because 2**61 == 1 (mod P), the inverse of
	2**k is simply 2**((61 - k mod 61) mod 61) — no extended-gcd needed.
	Infinity hashes to +/-314159 (sys.hash_info.inf); NaN keeps its
	identity-based hash."

	| kind fr numer den p dinv h |
	p := 2305843009213693951.
	kind := self @env0:_getKind.
	(kind @env0:> 4) ifTrue: [^ self @env0:hash].
	(kind @env0:== 3) ifTrue: [
		^ (self @env0:< 0) ifTrue: [-314159] ifFalse: [314159]].
	(self @env0:= 0.0) ifTrue: [^ 0].
	fr := self @env0:asFraction.
	numer := fr @env0:numerator.
	den := fr @env0:denominator.
	dinv := 2 @env0:raisedTo: ((61 @env0:- (((den @env0:highBit) @env0:- 1) @env0:\\ 61)) @env0:\\ 61).
	h := ((numer @env0:abs @env0:\\ p) @env0:* dinv) @env0:\\ p.
	(numer @env0:< 0) ifTrue: [h := h @env0:negated].
	(h @env0:= -1) ifTrue: [^ -2].
	^ h

]

{ #category : 'Grail-Conversion' }
Float >> __int__ [
	"Convert float to int by truncating."

	self ___checkIntConvertible___.
	^ self @env0:truncated

]

{ #category : 'Grail-Comparison' }
Float >> __le__: other [
	"Less than or equal comparison."

	(other isKindOf: Number) ifTrue: [^ self @env0:<= (self ___comparandFor___: other)].
	(self ___isPyIntOperand___: other) ifTrue: [
		^ self @env0:<= (self ___comparandFor___: other __index__)
	].
	^ self ___cmpFallback___: other op: '<=' reflected: #'__ge__:'

]

{ #category : 'Grail-Comparison' }
Float >> __lt__: other [
	"Less than comparison."

	(other isKindOf: Number) ifTrue: [^ self @env0:< (self ___comparandFor___: other)].
	(self ___isPyIntOperand___: other) ifTrue: [
		^ self @env0:< (self ___comparandFor___: other __index__)
	].
	^ self ___cmpFallback___: other op: '<' reflected: #'__gt__:'

]

{ #category : 'Grail-Arithmetic' }
Float >> __mod__: other [
	"Modulo.  Python's float % takes the DIVISOR's sign, including the sign of
	a zero result, and an infinite divisor returns self (finite self
	same-signed as the infinity) or the infinity (opposite sign).

	The value comes from ___pyDivModPair___, which is CPython's float_divmod;
	see it for why // and % must be derived from one routine.  Both the
	infinite-divisor rule and the divisor-signed zero live there now, so this
	method is the guard and nothing else.

	The operand TYPE is checked BEFORE the divisor's value, as CPython does:
	``1.0 % 0j'' is a TypeError -- complex has no modulo -- and NOT a
	ZeroDivisionError."

	| d |
	"A Python subclass of int or float may claim the operation first
	(object >> ___numericReflectedFirst___:selector:)."
	(other @env0:isSpecial) ifFalse: [ | pri |
		pri := self ___numericReflectedFirst___: other selector: #'__rmod__:'.
		pri == nil ifFalse: [^ pri]].
	d := nil.
	(other isKindOf: Number) ifTrue: [d := self ___checkedOperand___: other]
	ifFalse: [
		(self ___isPyIntOperand___: other) ifTrue: [d := other __index__]].
	d == nil ifTrue: [
		^ self ___binOpFallback___: other op: '%' reflected: #'__rmod__:'].
	(ZeroDivisionError @env0:___isZeroDivisor___: d) ifTrue: [
		ZeroDivisionError ___signal___: 'division by zero'].
	^ (self ___pyDivModPair___: d) @env0:at: 2

]

{ #category : 'Grail-Arithmetic' }
Float >> __mul__: other [
	"Multiply two floats or float and other number."

	"A Python subclass of int or float may claim the operation first
	(object >> ___numericReflectedFirst___:selector:)."
	(other @env0:isSpecial) ifFalse: [ | pri |
		pri := self ___numericReflectedFirst___: other selector: #'__rmul__:'.
		pri == nil ifFalse: [^ pri]].
	(other isKindOf: Number) ifTrue: [^ self @env0:* (self ___checkedOperand___: other)].
	(self ___isPyIntOperand___: other) ifTrue: [^ self @env0:* (other __index__)].
	^ self ___binOpFallback___: other op: '*' reflected: #'__rmul__:'

]

{ #category : 'Grail-Comparison' }
Float >> __ne__: other [
	"Not equal comparison.  Delegates to __eq__: (not a raw native ~=)
	so it shares its __index__/complex/PythonInstance fallback logic --
	see Int.gs's twin __ne__: comment for the concrete Boolean case
	this fixes (0.0 != False must be False).

	Punts where __eq__: punts, and see that same twin for why negating
	the singleton instead is an UNCATCHABLE error rather than a
	Python-level one.  __eq__: forwards to a PythonInstance carrying its
	own __eq__, so the punt arrives through that forward -- nothing here
	spells NotImplemented, which is what made this hard to see."

	| equal |
	"An operand that __eq__: hands the comparison to -- a complex, a wheel's
	object, a Python object with its own __eq__ (___cmpOperandOwnsEq___:) --
	gets its REFLECTED __ne__ instead, as in CPython, where this type's own
	comparison answers NotImplemented for it: ___cmpNe___ then asks that
	operand's __ne__, which is object.__ne__ negating the TRUTH of its
	__eq__ unless it has one of its own.  Negating its __eq__ here skipped
	such a __ne__ (``1 != E()'') and sent Smalltalk #not to whatever the
	__eq__ answered, a str or an array: an uncatchable MessageNotUnderstood."
	(other @env0:isKindOf: Number) ifFalse: [
		((other isKindOf: complex) or: [(other isKindOf: ShimForeignObject)
				or: [self ___cmpOperandOwnsEq___: other]])
			ifTrue: [^ NotImplemented].
		"Any other non-number is what __eq__: answers after those same checks:
		a bool through bool's __eq__, anything else by the kernel's =.
		Answered here so that ``1.5 != None'' does not ask
		___cmpOperandOwnsEq___: twice."
		(other isKindOf: Boolean) ifTrue: [^ (other @env1:__eq__: self) @env0:not].
		^ (self @env0:= other) @env0:not].
	equal := self __eq__: other.
	(equal @env0:== NotImplemented) ifTrue: [^ equal].
	^ equal @env0:not

]

{ #category : 'Grail-Arithmetic' }
Float >> __neg__ [
	"Negate the float."

	^ self @env0:negated

]

{ #category : 'Grail-Arithmetic' }
Float >> __pos__ [
	"Unary plus (return self)."

	^ self

]

{ #category : 'Grail-Arithmetic' }
Float >> __pow__: other [
	"Raise self to the power of other.  A FINITE NEGATIVE base to a
	FINITE non-integer power is COMPLEX in Python (``(-1.0) ** 0.5`` is
	~1j, not NaN): the angle of a negative real is pi, so the result
	is |self|**other * (cos + i*sin)(other*pi).  Both operands must be
	finite for this rule -- ``(-inf) ** -0.5`` is the real 0.0 and
	``pow(x, NAN)`` for any real x (including negative x) is the real
	NAN, neither goes through the complex branch (C99 F.9.4.4 special
	cases; test_float.py's test_float_pow: isnan(pow(-INF, NAN)) calls
	math.isnan() on the result, which raises TypeError on a complex)."

	"A Python subclass of int or float may claim the operation first
	(object >> ___numericReflectedFirst___:selector:)."
	(other @env0:isSpecial) ifFalse: [ | pri |
		pri := self ___numericReflectedFirst___: other selector: #'__rpow__:'.
		pri == nil ifFalse: [^ pri]].
	(other isKindOf: Number) ifTrue: [
		"(+-0)**y is a ZeroDivisionError for y finite and negative
		(whatever its parity/integerness) -- GemStone's raisedTo:
		instead returns Infinity, matching C's pow() but not Python's
		explicit divide-by-zero guard (C99 F.9.4.4; test_float_pow)."
		((self @env0:= 0.0) and: [(other @env0:< 0)
			and: [(((other @env0:_getKind) @env0:== 3) or: [(other @env0:_getKind) @env0:> 4]) @env0:not]])
			ifTrue: [ZeroDivisionError ___signal___: 'zero to a negative power'].
		"CPython converts the exponent to a double before anything else
		(float_pow's CONVERT_TO_DOUBLE, Objects/floatobject.c), so an int
		exponent too large for a float is OverflowError: ``1.0 ** 2**30000''
		answered 1.0.  The exact Integer stays the exponent below, so the
		raisedTo: result is unchanged for every exponent that fits."
		(other @env0:isKindOf: Integer) ifTrue: [float ___intToFloatChecked___: other].
		((self @env0:< 0) and: [((self @env0:_getKind) @env0:<= 2)
			and: [(other @env0:isKindOf: Integer) @env0:not
			and: [(((other @env0:_getKind) @env0:== 3) or: [(other @env0:_getKind) @env0:> 4]) @env0:not
			and: [(other @env0:fractionPart) @env0:~= 0]]]]) ifTrue: [
				| mag angle |
				mag := (self @env0:abs) @env0:raisedTo: other.
				angle := other @env0:* (Float @env0:pi).
				^ complex __new__: (mag @env0:* (angle @env0:cos))
					_: (mag @env0:* (angle @env0:sin))].
		^ self @env0:raisedTo: other].
	(self ___isPyIntOperand___: other) ifTrue: [^ self @env0:raisedTo: (other __index__)].
	^ self ___binOpFallback___: other op: '**' reflected: #'__rpow__:'

]

{ #category : 'Grail-Arithmetic' }
Float >> __pow__: other _: modulo [
	"Raise self to the power of other, modulo modulo.
	Not supported for floats, and refused in CPython's words; a None modulus
	is the 2-argument form (Objects/floatobject.c:702-706)."

	modulo == None ifTrue: [^ self __pow__: other].
	^ TypeError ___signal___: 'pow() 3rd argument not allowed unless all arguments are integers'

]

{ #category : 'Grail-Arithmetic - Reverse' }
Float >> __radd__: other [
	"Reverse + (other + self) -- see
	___reflectedOperand___:."

	| x |
	x := self ___reflectedOperand___: other.
	x == nil ifTrue: [^ NotImplemented].
	^ x __add__: self

]

{ #category : 'Grail-Arithmetic - Reverse' }
Float >> __rdivmod__: other [
	"Reverse divmod: divmod(other, self) -- see
	___reflectedOperand___:."

	| x |
	x := self ___reflectedOperand___: other.
	x == nil ifTrue: [^ NotImplemented].
	^ x __divmod__: self

]

{ #category : 'Grail-String Representation' }
Float >> __repr__ [
	"Return the official string representation of the float.  Non-finite
	values use CPython's spellings (inf / -inf / nan), not GemStone's
	PlusInfinity / MinusInfinity / *QuietNaN; -0.0 keeps its sign."

	| str |
	str := self @env0:printString.
	(str @env0:endsWith: 'NaN') ifTrue: [ ^ 'nan' @env0:asUnicodeString ].
	(str @env0:= 'PlusInfinity') ifTrue: [ ^ 'inf' @env0:asUnicodeString ].
	(str @env0:= 'MinusInfinity') ifTrue: [ ^ '-inf' @env0:asUnicodeString ].
	((self @env0:= 0.0) @env0:and: [ (self @env0:signBit) == 1 ])
		ifTrue: [ ^ '-0.0' @env0:asUnicodeString ].
	^ (float ___fixExponentSign___: str) @env0:asUnicodeString

]

{ #category : 'Grail-Arithmetic - Reverse' }
Float >> __rfloordiv__: other [
	"Reverse // (other // self) -- see
	___reflectedOperand___:."

	| x |
	x := self ___reflectedOperand___: other.
	x == nil ifTrue: [^ NotImplemented].
	^ x __floordiv__: self

]

{ #category : 'Grail-Arithmetic - Reverse' }
Float >> __rmod__: other [
	"Reverse % (other % self) -- see
	___reflectedOperand___:."

	| x |
	x := self ___reflectedOperand___: other.
	x == nil ifTrue: [^ NotImplemented].
	^ x __mod__: self

]

{ #category : 'Grail-Arithmetic - Reverse' }
Float >> __rmul__: other [
	"Reverse * (other * self) -- see
	___reflectedOperand___:."

	| x |
	x := self ___reflectedOperand___: other.
	x == nil ifTrue: [^ NotImplemented].
	^ x __mul__: self

]

{ #category : 'Grail-Rounding' }
Float >> __round__ [
	"Round to nearest integer.  NaN/Infinity have no integer rounding --
	CPython raises ValueError/OverflowError rather than a bogus result
	from an inf/nan SmallDouble>>rounded (test_float.py's test_inf_nan)."

	self ___checkIntConvertible___.
	"TIES TO EVEN, which ``rounded'' does not do -- see
	object>>___roundHalfToEven___.  The sibling __round__: below has always
	been right, by its own exact-rational route, so ``round(2.5)'' answered 3
	while ``round(2.5, 0)'' answered 2.0: one function, two tie rules,
	depending on whether the caller passed a second argument."
	^ self @env1:___roundHalfToEven___

]

{ #category : 'Grail-Rounding' }
Float >> __round__: ndigits [
	"Round to n digits after decimal point.  Uses EXACT rational
	(Fraction) arithmetic throughout -- the previous ``multiply by
	10**ndigits, round, divide back'' approach introduces its OWN
	floating-point error in the multiply/divide steps, which is
	exactly why round(56294995342131.5, 3) came back
	56294995342131.51 instead of unchanged (test_previous_round_bugs).
	ndigits can be Python None (checked explicitly -- it is a distinct
	object, NOT Smalltalk nil, so ``ifNil:'' alone misses it and falls
	through to arithmetic on None, an ArgumentTypeError:
	test_None_ndigits) or an arbitrarily huge/negative int
	(test_large_n / test_small_n), which must NOT be handed to
	``10 raisedTo: ndigits'' directly -- that would try to build a
	10**(2**100)-sized integer, blowing GemStone's ~130144-bit
	LargeInteger ceiling."

	| kind fr num den scaledNum scaledDen q r resultFrac resultFloat neg nd |
	((ndigits @env0:== None) or: [ndigits @env0:isNil]) ifTrue: [^ self __round__].

	"ndigits must be an int (or __index__-able) REGARDLESS of self --
	even round(inf, 0.0) is a TypeError, not a no-op (test_inf_nan).
	nd (not the ndigits argument itself) carries the coerced value --
	GemStone does not allow assignment to a method argument."
	nd := ndigits.
	(nd @env0:isKindOf: Integer) ifFalse: [
		(nd ___hasIndexDunder___)
			ifTrue: [nd := nd __index__]
			ifFalse: [TypeError ___signal___: ('''' @env0:, (float ___pyTypeNameFor___: nd)
				@env0:, ''' object cannot be interpreted as an integer')]].

	kind := self @env0:_getKind.
	(kind @env0:== 3 or: [kind @env0:> 4]) ifTrue: [^ self]. "inf/nan: round(x, n) is a no-op"
	(self @env0:= 0.0) ifTrue: [^ self]. "+-0.0 unchanged regardless of n"

	"nd large enough that no double has that many significant
	fractional digits (the smallest subnormal is 2**-1074, i.e. never
	more than ~323 decimal fractional digits matter) -- self is
	returned untouched, matching CPython."
	(nd @env0:> 323) ifTrue: [^ self].
	"nd negative enough that even the LARGEST double (~1.8e308,
	309 integer digits) rounds to zero -- chosen with a wide safety
	margin below the boundary test_overflow actually exercises (-308,
	which must still go through the exact path below since it can
	OVERFLOW rather than zero for a value near DBL_MAX)."
	(nd @env0:< -400) ifTrue: [
		^ (self @env0:< 0) ifTrue: [0.0 @env0:negated] ifFalse: [0.0]].

	neg := self @env0:< 0.
	fr := self @env0:abs @env0:asFraction.
	num := fr @env0:numerator.
	den := fr @env0:denominator.
	nd @env0:>= 0
		ifTrue: [scaledNum := num @env0:* (10 @env0:raisedTo: nd). scaledDen := den]
		ifFalse: [scaledNum := num. scaledDen := den @env0:* (10 @env0:raisedTo: nd @env0:negated)].

	"round-half-to-even the exact rational scaledNum/scaledDen to an integer"
	q := scaledNum @env0:// scaledDen.
	r := scaledNum @env0:- (q @env0:* scaledDen).
	((r @env0:* 2) @env0:> scaledDen) ifTrue: [q := q @env0:+ 1]
		ifFalse: [((r @env0:* 2) @env0:= scaledDen) ifTrue: [(q @env0:even) ifFalse: [q := q @env0:+ 1]]].

	resultFrac := nd @env0:>= 0
		ifTrue: [q @env0:asFraction @env0:/ (10 @env0:raisedTo: nd)]
		ifFalse: [q @env0:* (10 @env0:raisedTo: nd @env0:negated)].
	resultFloat := resultFrac @env0:asFloat.
	((resultFloat @env0:_getKind) @env0:== 3) ifTrue: [
		OverflowError ___signal___: 'rounded value too large to represent'].
	^ neg ifTrue: [resultFloat @env0:negated] ifFalse: [resultFloat]

]

{ #category : 'Grail-Arithmetic - Reverse' }
Float >> __rpow__: other [
	"Reverse ** (other ** self) -- see
	___reflectedOperand___:."

	| x |
	x := self ___reflectedOperand___: other.
	x == nil ifTrue: [^ NotImplemented].
	^ x __pow__: self

]

{ #category : 'Grail-Arithmetic - Reverse' }
Float >> __rsub__: other [
	"Reverse - (other - self) -- see
	___reflectedOperand___:."

	| x |
	x := self ___reflectedOperand___: other.
	x == nil ifTrue: [^ NotImplemented].
	^ x __sub__: self

]

{ #category : 'Grail-Arithmetic - Reverse' }
Float >> __rtruediv__: other [
	"Reverse / (other / self) -- see
	___reflectedOperand___:."

	| x |
	x := self ___reflectedOperand___: other.
	x == nil ifTrue: [^ NotImplemented].
	^ x __truediv__: self

]

{ #category : 'Grail-String Representation' }
Float >> __str__ [
	<grailStandsForObjects>
	"Return the informal string representation of the float.  CPython
	spellings for non-finite (inf / -inf / nan) and signed zero."

	| str x y |
	str := self @env0:printString.
	(str @env0:endsWith: 'NaN') ifTrue: [ ^ 'nan' @env0:asUnicodeString ].
	(str @env0:= 'PlusInfinity') ifTrue: [ ^ 'inf' @env0:asUnicodeString ].
	(str @env0:= 'MinusInfinity') ifTrue: [ ^ '-inf' @env0:asUnicodeString ].
	"Handle -0.0 specially"
	x := self @env0:= 0.0.
	y := (self @env0:signBit) == 1.
	(x @env0:and: [y]) ifTrue: [
		str := '-0.0'.
	].
	^ (float ___fixExponentSign___: str) @env0:asUnicodeString

]

{ #category : 'Grail-Arithmetic' }
Float >> __sub__: other [
	"Subtract other from self."

	"A Python subclass of int or float may claim the operation first
	(object >> ___numericReflectedFirst___:selector:)."
	(other @env0:isSpecial) ifFalse: [ | pri |
		pri := self ___numericReflectedFirst___: other selector: #'__rsub__:'.
		pri == nil ifFalse: [^ pri]].
	(other isKindOf: Number) ifTrue: [^ self @env0:- (self ___checkedOperand___: other)].
	(self ___isPyIntOperand___: other) ifTrue: [^ self @env0:- ((other __index__))].
	^ self ___binOpFallback___: other op: '-' reflected: #'__rsub__:'

]

{ #category : 'Grail-Arithmetic' }
Float >> __truediv__: other [
	"True division (always returns float).

	IEEE 754 says x/0.0 is an infinity and GemStone obliges, so this answered
	``inf'' for ``1.0 / 0'' where Python raises.  Python's ``/'' is not IEEE
	division: it checks the divisor first, whatever the operand types."

	"A Python subclass of int or float may claim the operation first
	(object >> ___numericReflectedFirst___:selector:)."
	(other @env0:isSpecial) ifFalse: [ | pri |
		pri := self ___numericReflectedFirst___: other selector: #'__rtruediv__:'.
		pri == nil ifFalse: [^ pri]].
	(ZeroDivisionError @env0:___isZeroDivisor___: other) ifTrue: [
		ZeroDivisionError ___signal___: 'division by zero'].
	(other isKindOf: Number) ifTrue: [^ self @env0:/ (self ___checkedOperand___: other)].
	(self ___isPyIntOperand___: other) ifTrue: [
			| idx |
			idx := other __index__.
			(ZeroDivisionError @env0:___isZeroDivisor___: idx) ifTrue: [
				ZeroDivisionError ___signal___: 'division by zero'].
			^ self @env0:/ idx].
	^ self ___binOpFallback___: other op: '/' reflected: #'__rtruediv__:'

]

{ #category : 'Grail-Rounding' }
Float >> __trunc__ [
	"Truncate to integer."

	self ___checkIntConvertible___.
	^ self @env0:truncated

]

{ #category : 'Grail-Float Methods' }
Float >> as_integer_ratio [
	"Return (numerator, denominator) pair.  Infinity/NaN have no integer
	ratio: raise the same exceptions CPython does (bug 16469) so
	Fraction(float('inf'))/from_float(nan) surface OverflowError/ValueError
	instead of a bogus ratio."

	| kind frac |
	kind := self @env0:_getKind.
	(kind @env0:> 4) ifTrue: [
		^ ValueError ___signal___: 'cannot convert NaN to integer ratio'].
	(kind @env0:== 3) ifTrue: [
		^ OverflowError ___signal___: 'cannot convert Infinity to integer ratio'].
	frac := self @env0:asFraction.
	^ tuple @env0:with: (frac @env0:numerator) with: (frac @env0:denominator)

]

{ #category : 'Grail-Float Methods' }
Float >> conjugate [
	"Return the complex conjugate (for float, just return self)."

	^ self

]

{ #category : 'Grail-Float Methods' }
Float >> hex [
	"CPython float.hex(): [-]0x1.{13 hex digits}p{signed exp} for a normal,
	[-]0x0.{13 hex digits}p-1022 for a subnormal, plus the inf/nan keywords
	and [-]0x0.0p+0, with ONE fraction digit, for zero.  The significand is recovered from the
	EXACT binary Fraction (frexp is unusable: GemStone's Float>>exponent pins
	subnormals at -1022), normalised into [1, 2) to read the leading digit."

	| kind neg ax fr mant e leadDigit expVal frac52 hexDigits sign |
	kind := self @env0:_getKind.
	(kind @env0:> 4) ifTrue: [^ 'nan' @env0:asUnicodeString].
	(kind == 3) ifTrue: [
		^ ((self @env0:< 0) ifTrue: ['-inf'] ifFalse: ['inf']) @env0:asUnicodeString].
	(self @env0:= 0.0) ifTrue: [
		^ (((1.0 @env0:/ self) @env0:< 0)
			ifTrue: ['-0x0.0p+0']
			ifFalse: ['0x0.0p+0']) @env0:asUnicodeString].
	neg := self @env0:< 0.
	ax := self @env0:abs.
	"normalise the exact value into mant in [1, 2), ax = mant * 2**e"
	fr := ax @env0:asFraction.
	e := fr @env0:numerator @env0:highBit @env0:- (fr @env0:denominator @env0:highBit).
	mant := fr @env0:/ (2 @env0:raisedTo: e).
	[mant @env0:>= 2] @env0:whileTrue: [mant := mant @env0:/ 2. e := e @env0:+ 1].
	[mant @env0:< 1] @env0:whileTrue: [mant := mant @env0:* 2. e := e @env0:- 1].
	e @env0:>= -1022
		ifTrue: [
			leadDigit := '1'.
			expVal := e.
			frac52 := ((mant @env0:- 1) @env0:* (2 @env0:raisedTo: 52)) @env0:truncated]
		ifFalse: [
			"subnormal: 0x0.{k}p-1022 where ax = k * 2**-1074"
			leadDigit := '0'.
			expVal := -1022.
			frac52 := (mant @env0:* (2 @env0:raisedTo: (e @env0:+ 1074))) @env0:truncated].
	hexDigits := (frac52 @env0:printStringRadix: 16) @env0:asLowercase.
	[hexDigits @env0:size @env0:< 13] @env0:whileTrue: [hexDigits := '0' @env0:, hexDigits].
	sign := neg ifTrue: ['-'] ifFalse: [''].
	^ (sign @env0:, '0x' @env0:, leadDigit @env0:, '.' @env0:, hexDigits @env0:, 'p'
		@env0:, (expVal @env0:>= 0 ifTrue: ['+'] ifFalse: ['-'])
		@env0:, expVal @env0:abs @env0:printString) @env0:asUnicodeString

]

{ #category : 'Grail-Properties' }
Float >> imag [
	"Return the imaginary part (for float, always 0.0)."

	^ 0.0

]

{ #category : 'Grail-Float Methods' }
Float >> is_integer [
	"Return True if float value is an integer.  Infinity/NaN are never
	integers -- self truncated on an infinite/NaN SmallDouble does not
	raise (unlike as_integer_ratio's explicit guard) and can come back
	equal to self, which would wrongly say True (test_float.py's
	test_is_integer)."

	| kind |
	kind := self @env0:_getKind.
	((kind @env0:== 3) or: [kind @env0:> 4]) ifTrue: [^ false].
	^ self @env0:= ((self @env0:truncated) @env0:asFloat)

]

{ #category : 'Grail-Properties' }
Float >> real [
	"Return the real part (for float, just return self)."

	^ self

]

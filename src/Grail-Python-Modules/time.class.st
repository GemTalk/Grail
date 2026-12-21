"Python time module - wall-clock, monotonic, and sleep primitives
backed by GemStone DateTime + Delay.

Notes:
  * Smalltalk DateTime stores year + dayOfYear + msAfterMidnight, so
    sub-second resolution comes through.
  * time.time() and time.monotonic() are both wall-clock derived; the
    distinction CPython draws (monotonic guarantees no rewind) is not
    enforced here.  Fine for itsdangerous timestamping and Werkzeug
    request timing; if you depend on strict monotonicity, sample once
    and compare deltas only.
  * sleep() uses GemStone Delay, which schedules at the VM level."
Class {
	#name : 'time',
	#superclass : 'NativeModule',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Formatting' }
time class >> ___centuryDirective___: aCharacter year: aYear month: aMonth day: aDay [

	"The directive %aCharacter as wrap_strftime rewrites it for a year before
	1000, or unchanged when it is no year directive.  %G's is the ISO year,
	which may be the year before or after."

	| padded |

	padded := self ___fourDigits___: aYear.
	aCharacter = $Y ifTrue: [^ padded].
	aCharacter = $G ifTrue: [
		^ self ___fourDigits___: (self @env1:instance @env1:___isoYear___: aYear month: aMonth day: aDay)].
	aCharacter = $F ifTrue: [^ padded , '-%m-%d'].
	aCharacter = $C ifTrue: [^ padded copyFrom: 1 to: padded size - 2].
	^ String with: $% with: aCharacter

]

{ #category : 'Grail-Private' }
time class >> ___civilFromEpochDays___: someDays [
	"{year. month. day. day of the year} of the date someDays after
	1970-01-01 in the proleptic Gregorian calendar, for any integer --
	Howard Hinnant's civil_from_days, whose ``//'' and ``\\'' floor, so a
	day before the epoch needs no case of its own.  The inverse of
	___epochDaysForYear___:_month:_day:, whose Date is proleptic Gregorian
	too, and unlike DateTime it has no first or last year (#2895)."

	| z era doe yoe doy mp day month year leap |
	z := someDays + 719468.
	era := z // 146097.
	doe := z - (era * 146097).
	yoe := (doe - (doe // 1460) + (doe // 36524) - (doe // 146096)) // 365.
	doy := doe - ((365 * yoe) + (yoe // 4) - (yoe // 100)).
	mp := ((5 * doy) + 2) // 153.
	day := doy - (((153 * mp) + 2) // 5) + 1.
	month := mp < 10 ifTrue: [mp + 3] ifFalse: [mp - 9].
	year := yoe + (era * 400) + (month <= 2 ifTrue: [1] ifFalse: [0]).
	leap := (year \\ 4 = 0) and: [(year \\ 100 ~= 0) or: [year \\ 400 = 0]].
	^ {
		year.
		month.
		day.
		(#(0 31 59 90 120 151 181 212 243 273 304 334) at: month) + day
			+ ((leap and: [month > 2]) ifTrue: [1] ifFalse: [0])
	}

]

{ #category : 'Grail-Private' }
time class >> ___epochDaysForYear___: y _month: m _day: d [
	"Days since 1970-01-01 for a civil date; timezone-free."

	^ (Date newDay: d monthNumber: m year: y) asDays - time ___unixEpochDays___

]

{ #category : 'Grail-Private' }
time class >> ___epochDaysOfYear___: aYear month: aMonth day: aDay [
	"Days from 1970-01-01 to aYear-aMonth-aDay in the proleptic Gregorian
	calendar, for any year: Howard Hinnant's days_from_civil, the inverse of
	___civilFromEpochDays___:.  ___epochDaysForYear___:_month:_day: answers
	the same through Date, which holds fewer years."

	| y era yoe doy doe |
	y := aMonth <= 2 ifTrue: [aYear - 1] ifFalse: [aYear].
	era := y // 400.
	yoe := y - (era * 400).
	doy := (((153 * (aMonth > 2 ifTrue: [aMonth - 3] ifFalse: [aMonth + 9])) + 2) // 5) + aDay - 1.
	doe := (yoe * 365) + (yoe // 4) - (yoe // 100) + doy.
	^ (era * 146097) + doe - 719468

]

{ #category : 'Grail-Private' }
time class >> ___epochSecondsFromGmtOf___: dt [
	"Whole Unix-epoch seconds for the instant `dt`, read through its *Gmt
	accessors and converted with pure civil-calendar arithmetic (see
	___unixEpochDays___ for why not asSeconds)."

	^ (time ___epochDaysForYear___: dt yearGmt _month: dt monthGmt _day: dt dayOfMonthGmt)
		* 86400
		+ (dt hourGmt * 3600)
		+ (dt minuteGmt * 60)
		+ dt secondGmt

]

{ #category : 'Grail-Formatting' }
time class >> ___fourDigits___: aYear [

	"aYear, a date's, as C's ``%04ld'' prints it."

	| digits |

	digits := aYear printString.
	[digits size < 4] whileTrue: [digits := '0' , digits].
	^ digits

]

{ #category : 'Grail-Formatting' }
time class >> ___normalizingCenturyOf___: aFormat year: aYear month: aMonth day: aDay [

	"aFormat with the %Y, %G, %F and %C of a date before the year 1000 written
	out with the year padded to four digits, as _datetimemodule.c's
	wrap_strftime writes them (Modules/_datetimemodule.c:1959-2010), so that a
	C library that does not pad it -- glibc does not -- still answers
	date(1, 1, 1).strftime('%Y') as '0001'.  The scan steps over whole
	directives, so ``%%Y'' stays a literal."

	| stream index |

	aYear >= 1000 ifTrue: [^ aFormat].
	stream := WriteStream on: Unicode7 new.
	index := 1.
	[index <= aFormat size] whileTrue: [
		((aFormat at: index) = $% and: [index < aFormat size])
			ifTrue: [
				stream nextPutAll: (self
					___centuryDirective___: (aFormat at: index + 1)
					year: aYear
					month: aMonth
					day: aDay).
				index := index + 2]
			ifFalse: [
				stream nextPut: (aFormat at: index).
				index := index + 1]].
	^ stream contents

]

{ #category : 'Grail-Time zones' }
time class >> ___posixTzDateRuleFrom___: aStream [
	"The start or the end of daylight time in a POSIX TZ string -- Mm.w.d
	(day d of week w of month m, Sunday 0, week 5 the last), Jn (day n of
	the year, 1 to 365, never counting 29 February) or n (0 to 365,
	counting it) -- with an optional /time, as { kind. a. b. c. seconds },
	or nil when the text is not one.  The time is local and defaults to
	02:00; it may be negative or run past 24 hours (RFC 8536)."

	| kind a b c seconds |
	aStream peek = $M
		ifTrue: [
			aStream next.
			kind := $M.
			a := self ___posixTzIntegerFrom___: aStream.
			aStream peek = $. ifFalse: [^ nil].
			aStream next.
			b := self ___posixTzIntegerFrom___: aStream.
			aStream peek = $. ifFalse: [^ nil].
			aStream next.
			c := self ___posixTzIntegerFrom___: aStream.
			((a notNil and: [a between: 1 and: 12])
				and: [(b notNil and: [b between: 1 and: 5])
				and: [c notNil and: [c between: 0 and: 6]]]) ifFalse: [^ nil]]
		ifFalse: [
			aStream peek = $J
				ifTrue: [
					aStream next.
					kind := $J.
					a := self ___posixTzIntegerFrom___: aStream.
					(a notNil and: [a between: 1 and: 365]) ifFalse: [^ nil]]
				ifFalse: [
					kind := $n.
					a := self ___posixTzIntegerFrom___: aStream.
					(a notNil and: [a between: 0 and: 365]) ifFalse: [^ nil]]].
	seconds := 7200.
	aStream peek = $/ ifTrue: [
		aStream next.
		seconds := self ___posixTzSecondsFrom___: aStream maxHours: 167.
		seconds == nil ifTrue: [^ nil]].
	^ { kind. a. b. c. seconds }

]

{ #category : 'Grail-Time zones' }
time class >> ___posixTzDayOf___: aDateRule year: aYear [
	"Days from 1970-01-01 to the day aDateRule (___posixTzDateRuleFrom___:)
	names in aYear."

	| kind first day last leap |
	kind := aDateRule at: 1.
	kind = $M ifTrue: [
		first := self ___epochDaysOfYear___: aYear month: (aDateRule at: 2) day: 1.
		"The first such weekday of the month, Sunday 0; 1970-01-01 was a
		Thursday.  Week 5 is the last, so step back into the month."
		day := first + (((aDateRule at: 4) - ((first + 4) \\ 7)) \\ 7)
			+ (((aDateRule at: 3) - 1) * 7).
		last := (aDateRule at: 2) = 12
			ifTrue: [(self ___epochDaysOfYear___: aYear + 1 month: 1 day: 1) - 1]
			ifFalse: [(self ___epochDaysOfYear___: aYear month: (aDateRule at: 2) + 1 day: 1) - 1].
		[day > last] whileTrue: [day := day - 7].
		^ day].
	first := self ___epochDaysOfYear___: aYear month: 1 day: 1.
	kind = $J ifTrue: [
		leap := (aYear \\ 4 = 0) and: [(aYear \\ 100 ~= 0) or: [aYear \\ 400 = 0]].
		^ first + (aDateRule at: 2) - 1
			+ ((leap and: [(aDateRule at: 2) >= 60]) ifTrue: [1] ifFalse: [0])].
	^ first + (aDateRule at: 2)

]

{ #category : 'Grail-Time zones' }
time class >> ___posixTzEntryAt___: someSeconds rule: aRule [
	"{ offset east of UTC. isdst. abbreviation } that aRule
	(___posixTzRuleFor___:) gives the instant someSeconds after the epoch --
	what ___tzEntryAt___: answers from a zone file.  As the C library
	decides it (glibc's __tz_compute): both changes are found in the UTC
	year of the instant, and when the end comes before the start, as in
	the southern hemisphere, daylight time is the part of the year outside
	them."

	| year bounds dst |
	(aRule at: 3) == nil ifTrue: [^ { aRule at: 2. 0. aRule at: 1 }].
	year := (self ___civilFromEpochDays___: someSeconds // 86400) at: 1.
	bounds := self ___posixTzTransitionsOf___: aRule year: year.
	dst := (bounds at: 1) < (bounds at: 2)
		ifTrue: [someSeconds >= (bounds at: 1) and: [someSeconds < (bounds at: 2)]]
		ifFalse: [someSeconds < (bounds at: 2) or: [someSeconds >= (bounds at: 1)]].
	^ dst
		ifTrue: [{ aRule at: 4. 1. aRule at: 3 }]
		ifFalse: [{ aRule at: 2. 0. aRule at: 1 }]

]

{ #category : 'Grail-Time zones' }
time class >> ___posixTzIntegerFrom___: aStream [
	"The decimal digits next in aStream as an Integer, or nil when there
	are none."

	| n |
	(aStream atEnd not and: [aStream peek isDigit]) ifFalse: [^ nil].
	n := 0.
	[aStream atEnd not and: [aStream peek isDigit]]
		whileTrue: [n := (n * 10) + aStream next digitValue].
	^ n

]

{ #category : 'Grail-Time zones' }
time class >> ___posixTzNameFrom___: aStream [
	"A zone abbreviation in a POSIX TZ string -- three or more letters, or
	<...> holding three or more letters, digits, + and - (``<+03>'') -- or
	nil when the text is not one."

	| abbreviation |
	abbreviation := WriteStream on: String new.
	aStream peek = $<
		ifTrue: [
			aStream next.
			[aStream atEnd not and: [aStream peek ~= $>]] whileTrue: [
				| c |
				c := aStream next.
				(c isLetter or: [c isDigit or: [c = $+ or: [c = $-]]]) ifFalse: [^ nil].
				abbreviation nextPut: c].
			aStream atEnd ifTrue: [^ nil].
			aStream next]
		ifFalse: [
			[aStream atEnd not and: [aStream peek isLetter]]
				whileTrue: [abbreviation nextPut: aStream next]].
	abbreviation := abbreviation contents.
	^ abbreviation size < 3 ifTrue: [nil] ifFalse: [abbreviation]

]

{ #category : 'Grail-Time zones' }
time class >> ___posixTzRuleFor___: aString [
	"A POSIX TZ string -- std offset [dst [offset] [,start[/time],end[/time]]]
	-- as { stdName. stdOffset. dstName. dstOffset. startRule. endRule }, or
	nil when aString is not one.  Offsets are seconds EAST of UTC: POSIX
	writes them west-positive (``EST+05'' is UTC-5), so the sign is turned
	over.  dstName is nil for a zone with no daylight time; a daylight
	offset left out is an hour ahead of standard time, and rules left out
	are the C library's default, the United States' since 2007.

	This is what lets ``time.tzset()'' take a rule the zone database does
	not name, as the C library under CPython does (#2898):
	``AEST-10AEDT-11,M10.5.0,M3.5.0'' is Victoria's, with daylight time
	across the new year."

	| in stdName stdOffset dstName dstOffset west startRule endRule |
	in := ReadStream on: aString asString.
	stdName := self ___posixTzNameFrom___: in.
	stdName == nil ifTrue: [^ nil].
	west := self ___posixTzSecondsFrom___: in maxHours: 24.
	west == nil ifTrue: [^ nil].
	stdOffset := west negated.
	in atEnd ifTrue: [^ { stdName. stdOffset. nil. stdOffset. nil. nil }].
	dstName := self ___posixTzNameFrom___: in.
	dstName == nil ifTrue: [^ nil].
	dstOffset := stdOffset + 3600.
	(in atEnd not and: [in peek ~= $,]) ifTrue: [
		west := self ___posixTzSecondsFrom___: in maxHours: 24.
		west == nil ifTrue: [^ nil].
		dstOffset := west negated].
	in atEnd
		ifTrue: [
			startRule := #($M 3 2 0 7200).
			endRule := #($M 11 1 0 7200)]
		ifFalse: [
			in peek = $, ifFalse: [^ nil].
			in next.
			startRule := self ___posixTzDateRuleFrom___: in.
			startRule == nil ifTrue: [^ nil].
			in peek = $, ifFalse: [^ nil].
			in next.
			endRule := self ___posixTzDateRuleFrom___: in.
			(endRule == nil or: [in atEnd not]) ifTrue: [^ nil]].
	^ { stdName. stdOffset. dstName. dstOffset. startRule. endRule }

]

{ #category : 'Grail-Time zones' }
time class >> ___posixTzSecondsFrom___: aStream maxHours: aLimit [
	"[+|-]hh[:mm[:ss]] next in aStream as signed seconds, or nil when the
	text is not one or its hours exceed aLimit."

	| sign h m s |
	sign := 1.
	(aStream peek = $+ or: [aStream peek = $-]) ifTrue: [
		aStream next = $- ifTrue: [sign := -1]].
	h := self ___posixTzIntegerFrom___: aStream.
	(h == nil or: [h > aLimit]) ifTrue: [^ nil].
	m := 0.
	s := 0.
	aStream peek = $: ifTrue: [
		aStream next.
		m := self ___posixTzIntegerFrom___: aStream.
		(m == nil or: [m > 59]) ifTrue: [^ nil].
		aStream peek = $: ifTrue: [
			aStream next.
			s := self ___posixTzIntegerFrom___: aStream.
			(s == nil or: [s > 59]) ifTrue: [^ nil]]].
	^ sign * ((h * 3600) + (m * 60) + s)

]

{ #category : 'Grail-Time zones' }
time class >> ___posixTzTransitionsOf___: aRule year: aYear [
	"{ start. end } of aRule's daylight time in aYear, in seconds from the
	epoch.  The start is written in standard local time and the end in
	daylight local time, so each is moved by its own offset."

	| start end |
	start := aRule at: 5.
	end := aRule at: 6.
	^ {
		((self ___posixTzDayOf___: start year: aYear) * 86400) + (start at: 5) - (aRule at: 2).
		((self ___posixTzDayOf___: end year: aYear) * 86400) + (end at: 5) - (aRule at: 4) }

]

{ #category : 'Grail-Private' }
time class >> ___substituteMicroseconds___: fmt _: micros [
	"Expand the %f directive to 6-digit zero-padded microseconds BEFORE
	handing the format to the struct_time formatter.  struct_time has no
	sub-second field, so %f cannot be resolved there -- CPython's
	datetime.strftime runs the same pre-pass.  The scan steps over whole
	directives so an escaped ``%%f'' keeps its literal ``f'', and a lone
	trailing ``%'' is passed through untouched.

	(Named `fmt', not `format': ``format'' is already declared as a
	global -- Python's builtin -- and shadowing it is a compile error.)"

	| ws i sz us c |
	us := micros printString.
	[us size < 6] whileTrue: [us := '0' , us].
	ws := WriteStream on: Unicode7 new.
	i := 1.
	sz := fmt size.
	[i <= sz] whileTrue: [
		c := fmt at: i.
		((c = $%) and: [i < sz])
			ifTrue: [
				(fmt at: i + 1) = $f
					ifTrue: [ws nextPutAll: us]
					ifFalse: [ws nextPut: c; nextPut: (fmt at: i + 1)].
				i := i + 2]
			ifFalse: [
				ws nextPut: c.
				i := i + 1]].
	^ ws contents

]

{ #category : 'Grail-Time zones' }
time class >> ___timeZoneForPosixRule___: aRule [
	"A GemStone TimeZone keeping aRule (___posixTzRuleFor___:), for the
	session: datetime reads local time through it.  GemStone builds a zone
	from a TZif file's transitions, so it is given one written from the
	rule (___tzifBytesForPosixRule___:)."

	^ TimeZone fromStream: (ReadStreamPortable on: (self ___tzifBytesForPosixRule___: aRule))

]

{ #category : 'Grail-Time zones' }
time class >> ___tzifBytesForPosixRule___: aRule [
	"A version 1 TZif file (RFC 8536) holding aRule's changes as
	transitions: type 0 standard time, type 1 daylight time, every change
	32-bit seconds hold (December 1901 to January 2038), which is all of a
	file GemStone's TimeZone reads.  A rule with no daylight time has no
	transitions and one type."

	| changes out put nul abbreviations |
	changes := SortedCollection sortBlock: [:a :b | (a at: 1) <= (b at: 1)].
	(aRule at: 3) == nil ifFalse: [
		1901 to: 2038 do: [:year |
			| bounds |
			bounds := self ___posixTzTransitionsOf___: aRule year: year.
			((bounds at: 1) between: -2147483648 and: 2147483647)
				ifTrue: [changes add: { bounds at: 1. 1 }].
			((bounds at: 2) between: -2147483648 and: 2147483647)
				ifTrue: [changes add: { bounds at: 2. 0 }]]].
	nul := String with: (Character codePoint: 0).
	abbreviations := (aRule at: 3) == nil
		ifTrue: [(aRule at: 1) , nul]
		ifFalse: [(aRule at: 1) , nul , (aRule at: 3) , nul].
	out := WriteStream on: ByteArray new.
	put := [:anInteger |
		24 to: 0 by: -8 do: [:shift | out nextPut: ((anInteger bitShift: shift negated) bitAnd: 255)]].
	'TZif' do: [:each | out nextPut: each codePoint].
	"Version 1, then 15 reserved bytes."
	16 timesRepeat: [out nextPut: 0].
	"isutcnt, isstdcnt, leapcnt, timecnt, typecnt, charcnt."
	put value: 0; value: 0; value: 0; value: changes size.
	put value: ((aRule at: 3) == nil ifTrue: [1] ifFalse: [2]).
	put value: abbreviations size.
	changes do: [:each | put value: (each at: 1)].
	changes do: [:each | out nextPut: (each at: 2)].
	put value: (aRule at: 2).
	out nextPut: 0; nextPut: 0.
	(aRule at: 3) == nil ifFalse: [
		put value: (aRule at: 4).
		out nextPut: 1; nextPut: (aRule at: 1) size + 1].
	abbreviations do: [:each | out nextPut: each codePoint].
	^ out contents

]

{ #category : 'Grail-Private' }
time class >> ___unixEpochDays___ [
	"Date>>asDays for 1970-01-01, the anchor for all epoch<->civil
	conversions here.

	Epoch math deliberately goes through Date (pure civil-calendar day
	counting, no timezone) rather than DateTime>>asSeconds.  asSeconds
	bakes in the gem's STANDARD UTC offset, so the difference between two
	asSeconds values that straddle a DST boundary is off by the DST shift
	-- e.g. with the default US/Pacific zone, `DateTime now asSeconds -
	(DateTime newGmtWithYear: 1970 ...) asSeconds' ran a full hour ahead
	of the true Unix epoch every summer, which is what made time.time()
	(and everything derived from it) wrong half the year."

	^ 25202

]

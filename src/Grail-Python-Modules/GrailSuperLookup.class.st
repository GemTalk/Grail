"
What a method read off a super() proxy asks for its compiled method, once the
number of arguments is known (Super >> ___pyAttrLoadCompiled___:).

What it finds is the same for every receiver of one class, so PyKnownCall keeps
the Array the answers go in, and the next such read starts with them.  Only
methods are kept there, never the proxy or the receiver.
"
Class {
	#name : 'GrailSuperLookup',
	#superclass : 'Object',
	#instVars : [
		'proxy',
		'name',
		'pairs'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Private' }
GrailSuperLookup class >> of: aSuper name: aString pairs: anArray [
	"anArray's elements 1 to 5 are for a call with 0 to 4 positional arguments and
	no keywords, and 6 to 10 for the same with keywords."

	^ self basicNew _of: aSuper name: aString pairs: anArray

]

{ #category : 'Grail-Private' }
GrailSuperLookup >> _lookupNargs: nargs kwOk: kwOk [
	"{ method. cameFromTheClassSide }, or nil: see
	Super >> _lookupMethodAndSideFirstOf:metaSelectors:."

	| fixedSel instSel symVA |
	"Resolve the fixed-arity selector for the call-site arity.

	BUILT, not enumerated.  This used to stop at three positional arguments
	and leave fixedSel nil beyond that, so ``super().m(a, b, c, d)'' could
	only ever reach a VARARGS method and silently missed a fixed-arity one.

	The case that exposed it is the standard metaclass idiom:
	``super().__new__(cls, name, bases, namespace)'' is FOUR positional
	arguments, so it never tried __new__:_:_:_:, fell through to the generic
	allocation path, and answered an INSTANCE of the metaclass where CPython
	answers the class.  Nothing about that was specific to metaclasses --
	any four-argument super() call had it."
	fixedSel := proxy _fixedSelectorFor: name nargs: nargs.
	"``__new__'' IS THE ONE NAME WHOSE TWO SIDES DISAGREE ABOUT ARITY.
	CPython makes __new__ an implicit staticmethod, so the target class is
	an ordinary first POSITIONAL argument and ``super().__new__(cls, a, b)''
	is a three-argument call.  Grail's built-in __new__ methods are compiled
	CLASS-side and written to exactly that convention -- ``object class >>
	__new__: cls'', ``type class >> __new__: mcls _: name _: bases _: ns''.
	But a class-body ``def __new__(cls, a, b)'' compiles INSTANCE-side with
	``cls'' as the Smalltalk receiver, i.e. ``__new__:_:'': one argument
	FEWER than the call site wrote.

	So the same three-argument call must look for ``__new__:_:_:'' on the
	class side and ``__new__:_:'' on the instance side.  Searching both with
	the class-side arity is what made ``super().__new__(cls, a, b)'' reach a
	user-written parent __new__ as ``(cls, cls, a, b)'' -- the leading class
	bound twice, reported as ``A.__new__() takes 2 positional arguments but
	3 were given''.  Searching both with the INSTANCE arity would have
	broken the metaclass idiom instead, which resolves class-side onto
	type >> __new__:_:_:_: and needs all four.  Neither single family can be
	right for both, which is why the lookup takes two.

	The varargs form ``___new__:kw:'' sits at the same position in both
	families and needs no shift: the instance-side one is a generated
	forwarder that expects the arguments AFTER cls, and the class-side one
	(object class >> ___new__:kw:) expects cls included -- each already
	agrees with the side it is found on.

	SuperBoundMethod completes the story: an instance-side hit is invoked
	with the leading class stripped back off and used as the receiver."
	instSel := ((name = '__new__') and: [nargs > 0])
		ifTrue: [proxy _fixedSelectorFor: name nargs: nargs - 1]
		ifFalse: [fixedSel].
	"Per-class probe of both forms — the NEAREST parent class
	defining either form wins (Python MRO semantics; see
	_lookupMethodFirstOf:).  With no kwargs prefer the fixed
	form at each class; with kwargs present prefer varargs
	``_<name>:kw:`` (a fixed-arity method would silently drop
	them — typically Object>>__init__, the env-1 default no-op)."
	symVA := ('_' , name , ':kw:') asSymbol.
	^ kwOk
		ifTrue: [proxy _lookupMethodAndSideFirstOf: { instSel. symVA }
			metaSelectors: { fixedSel. symVA }]
		ifFalse: [proxy _lookupMethodAndSideFirstOf: { symVA. instSel }
			metaSelectors: { symVA. fixedSel }]

]

{ #category : 'Grail-Private' }
GrailSuperLookup >> _of: aSuper name: aString pairs: anArray [

	proxy := aSuper.
	name := aString.
	pairs := anArray

]

{ #category : 'Grail-Private' }
GrailSuperLookup >> pairs [

	^ pairs

]

{ #category : 'Grail-Calling' }
GrailSuperLookup >> value: nargs value: kwOk [
	"The pair for a call with nargs positional arguments, and keywords unless
	kwOk."

	| i pair |
	nargs > 4 ifTrue: [^ self _lookupNargs: nargs kwOk: kwOk].
	i := nargs + (kwOk ifTrue: [1] ifFalse: [6]).
	pair := pairs at: i.
	pair == nil ifTrue: [
		pair := self _lookupNargs: nargs kwOk: kwOk.
		pairs at: i put: pair].
	^ pair

]

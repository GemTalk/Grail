Extension { #name : 'DoubleByteSymbol' }

{ #category : 'Grail-Interning' }
DoubleByteSymbol >> ___pyInternedAs___: aString [
	"As Symbol >> ___pyInternedAs___:, whose table this shares.  sys.intern of
	a str with a character above U+00FF and none above U+FFFF ended the
	program here, because only Symbol understood this (#3389)."

	| table |
	table := Symbol ___pyInternTable___.
	^ table at: self ifAbsent: [table at: self put: aString]

]

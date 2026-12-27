Extension { #name : 'QuadByteSymbol' }

{ #category : 'Grail-Interning' }
QuadByteSymbol >> ___pyInternedAs___: aString [
	"As Symbol >> ___pyInternedAs___:, whose table this shares.  sys.intern of
	a str with a character above U+FFFF ended the program here,
	because only Symbol understood this (#3389)."

	| table |
	table := Symbol ___pyInternTable___.
	^ table at: self ifAbsent: [table at: self put: aString]

]

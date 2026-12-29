"A str under construction as code points, for _json's parser and encoder
once the str has to hold a lone surrogate, which no kernel string can.  It
answers the WriteStream messages they use (nextPut:, nextPutAll:,
contents), so either can switch to it mid-string: PyJsonParse >> put: and
PyJsonEncode >> put:.  contents is a PyStrSurrogate."
Class {
	#name : 'PyJsonCodePoints',
	#superclass : 'Object',
	#instVars : [
		'codes'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
PyJsonCodePoints class >> from: aStr [
	"A builder holding aStr's characters so far."

	^ self new setCodes; nextPutAll: aStr; yourself

]

{ #category : 'Grail-Accessing' }
PyJsonCodePoints >> contents [
	"The str built so far."

	^ PyStrSurrogate ___fromCodePoints___: codes asArray

]

{ #category : 'Grail-Writing' }
PyJsonCodePoints >> nextPut: c [
	"Add c, a Character or the Integer code point of a lone surrogate."

	codes add: c asInteger

]

{ #category : 'Grail-Writing' }
PyJsonCodePoints >> nextPutAll: aStr [
	"Add each character of aStr, a str or a PyStrSurrogate."

	1 to: aStr size do: [:k | codes add: (aStr at: k) asInteger]

]

{ #category : 'Grail-Initialization' }
PyJsonCodePoints >> setCodes [

	codes := OrderedCollection new

]

"Python _json.Encoder, which json.encoder imports as c_make_encoder:
``make_encoder(markers, default, encoder, indent, key_separator,
item_separator, sort_keys, skipkeys, allow_nan)'' keeps its settings, and
calling the encoder, ``_iterencode(obj, _current_indent_level)'', answers a
1-tuple of obj's whole JSON text.  JSONEncoder.iterencode makes one per
encode when it is called with _one_shot, which JSONEncoder.encode (so
json.dumps) and Grail's json.dump do.  The encoding is PyJsonEncode.

When ``encoder'' is _json's own encode_basestring_ascii or
encode_basestring, as JSONEncoder passes, strings are quoted here without
calling it (Modules/_json.c's fast_encode); ``fast'' is then true or false
for ensure_ascii, and nil otherwise."
Class {
	#name : 'PyJsonEncoder',
	#superclass : 'Object',
	#instVars : [
		'checkCircular',
		'defaultFn',
		'encoderFn',
		'fast',
		'indent',
		'keySeparator',
		'itemSeparator',
		'sortKeys',
		'skipkeys',
		'allowNan'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Arguments' }
PyJsonEncoder class >> arguments: positional kw: kwargs names: names function: fname [
	"The arguments of a call to fname, which takes the parameters names, all
	required and each positional or keyword, in order: PyArg_ParseTupleAndKeywords,
	with its errors."

	| given args k |
	given := positional == nil ifTrue: [#()] ifFalse: [positional].
	k := given size + (kwargs == nil ifTrue: [0] ifFalse: [kwargs size]).
	k > names size ifTrue: [
		^ TypeError @env1:___signal___: fname , '() takes at most '
			, names size printString , ' '
			, (given isEmpty ifTrue: ['keyword '] ifFalse: [''])
			, (names size = 1 ifTrue: ['argument'] ifFalse: ['arguments'])
			, ' (' , k printString , ' given)'].
	args := Array new: names size.
	1 to: given size do: [:i | args at: i put: (given at: i)].
	kwargs == nil ifFalse: [
		kwargs keysAndValuesDo: [:key :value |
			k := names indexOf: key asString.
			k = 0 ifTrue: [
				^ TypeError @env1:___signal___: fname
					, '() got an unexpected keyword argument ''' , key asString , ''''].
			k <= given size ifTrue: [
				^ TypeError @env1:___signal___: 'argument for ' , fname
					, '() given by name (''' , key asString , ''') and position ('
					, k printString , ')'].
			args at: k put: value]].
	1 to: names size do: [:i |
		(args at: i) == nil ifTrue: [
			^ TypeError @env1:___signal___: fname , '() missing required argument '''
				, (names at: i) , ''' (pos ' , i printString , ')']].
	^ args

]

{ #category : 'Grail-Introspection' }
PyJsonEncoder class >> fastFor: aFunction [
	"true or false when aFunction is _json's encode_basestring_ascii or
	encode_basestring, else nil."

	| selector |
	((aFunction isKindOf: BoundMethod) and: [aFunction receiver isKindOf: _json])
		ifFalse: [^ nil].
	selector := aFunction selector.
	(selector == #encode_basestring_ascii or: [selector == #encode_basestring_ascii:])
		ifTrue: [^ true].
	(selector == #encode_basestring or: [selector == #encode_basestring:])
		ifTrue: [^ false].
	^ nil

]

{ #category : 'Grail-Arguments' }
PyJsonEncoder class >> ssize: anInteger [
	"anInteger, an index argument, as the C Py_ssize_t its ``n'' format
	converts it to: OverflowError beyond that range."

	(anInteger > 9223372036854775807 or: [anInteger < -9223372036854775808]) ifTrue: [
		^ OverflowError @env1:___signal___: 'Python int too large to convert to C ssize_t'].
	^ anInteger

]

{ #category : 'Grail-Accessing' }
PyJsonEncoder >> allowNan [

	^ allowNan

]

{ #category : 'Grail-Accessing' }
PyJsonEncoder >> checkCircular [

	^ checkCircular

]

{ #category : 'Grail-Accessing' }
PyJsonEncoder >> defaultFn [

	^ defaultFn

]

{ #category : 'Grail-Accessing' }
PyJsonEncoder >> encoderFn [

	^ encoderFn

]

{ #category : 'Grail-Accessing' }
PyJsonEncoder >> fast [

	^ fast

]

{ #category : 'Grail-Accessing' }
PyJsonEncoder >> indent [

	^ indent

]

{ #category : 'Grail-Accessing' }
PyJsonEncoder >> itemSeparator [

	^ itemSeparator

]

{ #category : 'Grail-Accessing' }
PyJsonEncoder >> keySeparator [

	^ keySeparator

]

{ #category : 'Grail-Initialization' }
PyJsonEncoder >> setArguments: args [
	"encoder_new's settings from make_encoder's nine arguments, checked as it
	checks them: the separators must be str (its U format), the three flags are
	taken by their truth (p), and markers must be a dict or None."

	| markers |
	5 to: 6 do: [:i |
		((args at: i) ___isPyStr___) ifFalse: [
			^ TypeError @env1:___signal___: 'make_encoder() argument ' , i printString
				, ' must be str, not ' , (args at: i) @env1:___pyTypeNameForError___]].
	sortKeys := (args at: 7) @env1:___isTruthy___.
	skipkeys := (args at: 8) @env1:___isTruthy___.
	allowNan := (args at: 9) @env1:___isTruthy___.
	markers := args at: 1.
	(markers == None or: [markers isKindOf: KeyValueDictionary]) ifFalse: [
		^ TypeError @env1:___signal___:
			'make_encoder() argument 1 must be dict or None, not '
				, markers @env1:___pyTypeNameForError___].
	checkCircular := markers ~~ None.
	defaultFn := args at: 2.
	encoderFn := args at: 3.
	fast := self class fastFor: encoderFn.
	indent := args at: 4.
	keySeparator := args at: 5.
	itemSeparator := args at: 6

]

{ #category : 'Grail-Accessing' }
PyJsonEncoder >> skipkeys [

	^ skipkeys

]

{ #category : 'Grail-Accessing' }
PyJsonEncoder >> sortKeys [

	^ sortKeys

]

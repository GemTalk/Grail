Extension { #name : 'PyJsonScanner' }

{ #category : 'Grail-Constructors' }
PyJsonScanner class >> __new__ [
	^ self _new: #() kw: nil

]

{ #category : 'Grail-Constructors' }
PyJsonScanner class >> __new__: context [
	^ self _new: { context } kw: nil

]

{ #category : 'Grail-Constructors' }
PyJsonScanner class >> _new: positional kw: kwargs [
	"make_scanner(context): scanner_new."

	| args scanner |
	args := PyJsonEncoder @env0:arguments: positional kw: kwargs
		names: #('context') function: 'make_scanner'.
	scanner := self @env0:new.
	scanner @env0:readContext: (args @env0:at: 1).
	^ scanner

]

{ #category : 'Grail-Calling' }
PyJsonScanner >> ___call__: positional kw: kwargs [
	"``scanner.__call__(s, idx)'' is ``scanner(s, idx)''."

	^ self value: positional value: kwargs

]

{ #category : 'Grail-Members' }
PyJsonScanner >> object_hook [
	^ self @env0:objectHook

]

{ #category : 'Grail-Members' }
PyJsonScanner >> object_pairs_hook [
	^ self @env0:objectPairsHook

]

{ #category : 'Grail-Members' }
PyJsonScanner >> parse_constant [
	^ self @env0:parseConstant

]

{ #category : 'Grail-Members' }
PyJsonScanner >> parse_float [
	^ self @env0:parseFloat

]

{ #category : 'Grail-Members' }
PyJsonScanner >> parse_int [
	^ self @env0:parseInt

]

{ #category : 'Grail-Members' }
PyJsonScanner >> strict [
	^ self @env0:strict

]

{ #category : 'Grail-Calling' }
PyJsonScanner >> value: positional value: kwargs [
	"scan_once(string, idx) -> (value, end): scanner_call.  idx is converted
	before the string is checked, as PyArg_ParseTupleAndKeywords converts it."

	| args s idx |
	args := PyJsonEncoder @env0:arguments: positional kw: kwargs
		names: #('string' 'idx') function: 'scan_once'.
	s := args @env0:at: 1.
	idx := PyJsonEncoder @env0:ssize: (args @env0:at: 2) ___asIndex___.
	(PyJsonParse @env0:isStr: s) ifFalse: [
		^ TypeError ___signal___: 'first argument must be a string, not '
			@env0:, s ___pyTypeNameForError___].
	^ (PyJsonParse @env0:on: s scanner: self) @env0:scanOnceAt: idx

]

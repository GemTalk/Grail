"Python _json.Scanner, which json.scanner imports as c_make_scanner and
json.decoder's JSONDecoder builds as its scan_once:
``make_scanner(context)'' reads the context's strict, object_hook,
object_pairs_hook, parse_float, parse_int and parse_constant once, as
Modules/_json.c's scanner_new does, and calling the scanner,
``scan_once(string, idx)'', answers (value, end).  The parse is PyJsonParse."
Class {
	#name : 'PyJsonScanner',
	#superclass : 'Object',
	#instVars : [
		'strict',
		'objectHook',
		'objectPairsHook',
		'parseFloat',
		'parseInt',
		'parseConstant'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Introspection' }
PyJsonScanner class >> ___pythonValueAttrs___ [
	"The scanner's read-only members, scanner_members in _json.c."

	^ IdentitySet new
		add: #strict;
		add: #object_hook;
		add: #object_pairs_hook;
		add: #parse_float;
		add: #parse_int;
		add: #parse_constant;
		yourself

]

{ #category : 'Grail-Accessing' }
PyJsonScanner >> objectHook [

	^ objectHook

]

{ #category : 'Grail-Accessing' }
PyJsonScanner >> objectPairsHook [

	^ objectPairsHook

]

{ #category : 'Grail-Accessing' }
PyJsonScanner >> parseConstant [

	^ parseConstant

]

{ #category : 'Grail-Accessing' }
PyJsonScanner >> parseFloat [

	^ parseFloat

]

{ #category : 'Grail-Accessing' }
PyJsonScanner >> parseInt [

	^ parseInt

]

{ #category : 'Grail-Initialization' }
PyJsonScanner >> readContext: aContext [
	"scanner_new: each setting is an attribute of aContext, read here once;
	strict is kept as its truth (a __bool__ that raises raises now)."

	strict := (aContext @env1:___pyAttrLoad___: #strict) @env1:___isTruthy___.
	objectHook := aContext @env1:___pyAttrLoad___: #object_hook.
	objectPairsHook := aContext @env1:___pyAttrLoad___: #object_pairs_hook.
	parseFloat := aContext @env1:___pyAttrLoad___: #parse_float.
	parseInt := aContext @env1:___pyAttrLoad___: #parse_int.
	parseConstant := aContext @env1:___pyAttrLoad___: #parse_constant

]

{ #category : 'Grail-Accessing' }
PyJsonScanner >> strict [

	^ strict

]

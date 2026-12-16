"
The frame-size build guard (IR-only codegen plan P4.6d, decision D9):
importlib >> ___checkFrameLimitOf___:kind:label:.

A traceback cannot place a frame paused at an ip of 65,536 or more: the
kernel's _previousStepPointForIp: raises error 2258 there and the frame is
dropped.  Whether a method can get there is known when it is built, from its
last step point's ip, and a block method has its own.  The guard checks every
method Grail builds, on both arms, and over the limit it raises a SystemError
in strict mode (GRAIL_IR_STRICT, IR arm) or else counts the method
(___irStats___ #frameLimit) and gives one RuntimeWarning per def.  A
module-body statement over the limit, and code compiled by exec or eval, is
only counted (#frameLimitCountOnly): a large data display, as _ssl_data's
ERR_CODES, until displays are split, and code generated at run time.

Each test generates a module whose ``body'' has N statements of P0.7's
``code'' shape (experiments/ir/15_module_body_scale.tpz), the arm forced:

  * 900 statements: past the limit on both arms (last ip about 85k on IR,
    90k on text);
  * 900 inside a ``try'': the home method is tiny, the try body's BLOCK
    method is past the limit;
  * a 1,500-entry dict display: its accumulator block is past the limit on
    both arms, as a module-body statement (counted only) and in a def (D9);
  * a def of 600 parameters (its argument binding is past the limit), exec'd
    (counted only) and in a file (D9);
  * 660 statements: over the 8,000-word pre-filter, so the last ip is read,
    and under the limit (about 50k) -- no error, and the frame is in the
    traceback.
"
Class {
	#name : 'FrameLimitGuardTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'irRegistrySnapshot',
		'loadedNames',
		'files',
		'savedTotals'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
FrameLimitGuardTestCase >> ___displaySource___: n inDef: defBoolean [
	"A module with a dict display of n entries in the shape of _ssl_data's
	ERR_CODES, ``(3, i): 'Ei''', either as a module-body statement (``ERR =
	{...}'') or returned by ``def table()''.  Both arms build a display as one
	accumulator block, so 1,500 entries put that block past the limit on
	both.  ``n_entries()'' answers the dict's length."

	| ws ind |
	ws := WriteStream on: String new.
	ind := defBoolean ifTrue: ['    '] ifFalse: [''].
	defBoolean
		ifTrue: [ws nextPutAll: 'def table():'; lf; nextPutAll: '    return {'; lf]
		ifFalse: [ws nextPutAll: 'ERR = {'; lf].
	1 to: n do: [:i |
		ws nextPutAll: ind , '    (3, '; print: i; nextPutAll: '): ''E'; print: i; nextPutAll: ''','; lf].
	ws nextPutAll: ind , '}'; lf; lf;
		nextPutAll: 'def n_entries():'; lf;
		nextPutAll: (defBoolean ifTrue: ['    return len(table())'] ifFalse: ['    return len(ERR)']); lf.
	^ ws contents

]

{ #category : 'Grail-Private' }
FrameLimitGuardTestCase >> ___failureOf___: aBlock [
	"The description of the SystemError aBlock raises, or nil if it raises none."

	^ [aBlock value. nil] on: SystemError do: [:ex | ex return: ex description]

]

{ #category : 'Grail-Private' }
FrameLimitGuardTestCase >> ___lineOf___: aString in: aSource [
	"The 1-based line of aSource holding the first occurrence of aString."

	^ ((aSource copyFrom: 1 to: (aSource indexOfSubCollection: aString)) occurrencesOf: Character lf) + 1

]

{ #category : 'Grail-Private' }
FrameLimitGuardTestCase >> ___load___: aSource as: aName ir: irBoolean strict: strictBoolean [
	"Write aSource to a fixture file and import it fresh as aName, with the
	arm and strict mode forced; answer the module."

	| path |
	path := self tmp: aName , '.py'.
	(GsFile openWriteOnServer: path) nextPutAll: aSource; close.
	files add: path.
	^ self ___loadPath___: path as: aName ir: irBoolean strict: strictBoolean

]

{ #category : 'Grail-Private' }
FrameLimitGuardTestCase >> ___loadPath___: aPath as: aName ir: irBoolean strict: strictBoolean [
	(importlib @env1:modules) removeKey: aName asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: aName.
	irRegistrySnapshot ifNil: [irRegistrySnapshot := importlib ___canonicalRegistrySnapshot___].
	loadedNames add: aName.
	importlib ___irCodegenForce___: irBoolean.
	importlib ___irStrictForce___: strictBoolean.
	^ importlib loadModuleFromPath: aPath name: aName

]

{ #category : 'Grail-Private' }
FrameLimitGuardTestCase >> ___manyParametersDef___ [
	"``def many(a0, ..., a599, last=0): return a0 + a599'', as
	tests/python/duplicate_argument_binding.py execs it: binding 600
	parameters puts the def past the limit on both arms (IR, in a file: last
	ip about 116k).  A def of more than 255 parameters is a block, not a
	method, so it is called through ``call()''."

	| ws |
	ws := WriteStream on: String new.
	ws nextPutAll: 'def many('.
	0 to: 599 do: [:i | ws nextPutAll: 'a'; print: i; nextPutAll: ', '].
	ws nextPutAll: 'last=0):'; lf; nextPutAll: '    return a0 + a599'; lf.
	^ ws contents

]

{ #category : 'Grail-Private' }
FrameLimitGuardTestCase >> ___recordWarningsOf___: aBlock [
	"The messages of the RuntimeWarnings raised while aBlock runs, through
	Python's own ``warnings.catch_warnings(record=True)'', entered and left
	around aBlock."

	| driver messages |
	driver := self ___load___: 'import warnings

_cm = None
_log = None

def begin():
    global _cm, _log
    _cm = warnings.catch_warnings(record=True)
    _log = _cm.__enter__()
    warnings.simplefilter(''always'')

def end():
    global _cm
    _cm.__exit__(None, None, None)
    _cm = None
    return [str(x.message) for x in _log if issubclass(x.category, RuntimeWarning)]
' as: 'flg_driver' ir: true strict: false.
	driver perform: #begin env: 1.
	[aBlock value] ensure: [messages := driver perform: #end env: 1].
	^ messages asArray collect: [:m | m asString]

]

{ #category : 'Grail-Private' }
FrameLimitGuardTestCase >> ___source___: n wrap: wrapBoolean inClass: classBoolean [
	"A module whose ``body'' runs n statements of P0.7's ``code'' shape and
	then divides by zero when asked to, either as the statements themselves
	or inside a ``try'' (so they are a block method), either at module level
	or as a method of class C.  ``tb()'' answers the traceback of that
	division."

	| ws ind call |
	ws := WriteStream on: String new.
	ws nextPutAll: 'import traceback'; lf; lf;
		nextPutAll: 'def reg(*a):'; lf; nextPutAll: '    return a'; lf; lf.
	call := classBoolean ifTrue: ['C().body(True)'] ifFalse: ['body(True)'].
	ws nextPutAll: 'def tb():'; lf; nextPutAll: '    try:'; lf;
		nextPutAll: '        ' , call; lf;
		nextPutAll: '    except ZeroDivisionError:'; lf;
		nextPutAll: '        return traceback.format_exc()'; lf; lf.
	ind := classBoolean ifTrue: ['    '] ifFalse: [''].
	classBoolean ifTrue: [ws nextPutAll: 'class C:'; lf].
	ws nextPutAll: ind , 'def body(' , (classBoolean ifTrue: ['self, '] ifFalse: ['']) , 'boom):'; lf;
		nextPutAll: ind , '    a0 = 1'; lf.
	wrapBoolean ifTrue: [ws nextPutAll: ind , '    try:'; lf. ind := ind , '    '].
	ind := ind , '    '.
	1 to: n do: [:i | | prevA |
		prevA := 'a' , ((i - 1) - ((i - 1) \\ 4)) printString.
		(i \\ 4) = 0 ifTrue: [ws nextPutAll: ind , 'a'; print: i; nextPutAll: ' = ' , prevA , ' + '; print: i; lf].
		(i \\ 4) = 1 ifTrue: [ws nextPutAll: ind , 'b'; print: i; nextPutAll: ' = [' , prevA , ', '; print: i;
			nextPutAll: ', ''s'; print: i; nextPutAll: ''']'; lf].
		(i \\ 4) = 2 ifTrue: [ws nextPutAll: ind , 'if ' , prevA , ' > 3:'; lf;
			nextPutAll: ind , '    c'; print: i; nextPutAll: ' = reg(''c'; print: i; nextPutAll: ''', ''k'', '; print: i; nextPut: $); lf].
		(i \\ 4) = 3 ifTrue: [ws nextPutAll: ind , 'd'; print: i; nextPutAll: ' = reg(' , prevA , ', ''d'; print: i;
			nextPutAll: ''', '; print: i; nextPut: $); lf]].
	ws nextPutAll: ind , 'if boom:'; lf; nextPutAll: ind , '    1/0'; lf.
	wrapBoolean ifTrue: [
		ind := ind copyFrom: 1 to: ind size - 4.
		ws nextPutAll: ind , 'except KeyError:'; lf; nextPutAll: ind , '    pass'; lf].
	ws nextPutAll: ind , 'return 7'; lf.
	^ ws contents

]

{ #category : 'Grail-Private' }
FrameLimitGuardTestCase >> ___strictOverLimit___: wrapBoolean inClass: classBoolean as: aName [
	"Load an over-limit body on the IR arm in strict mode; answer the error's
	description and the source."

	| src msg |
	src := self ___source___: 900 wrap: wrapBoolean inClass: classBoolean.
	importlib ___irStatsReset___.
	msg := self ___failureOf___: [self ___load___: src as: aName ir: true strict: true].
	^ { msg. src }

]

{ #category : 'Grail-Setup' }
FrameLimitGuardTestCase >> setUp [
	"The guard warns once per def per session; forget which it has warned
	about, so each test sees its own.  The session's fallback tallies are
	what run_tests.sh fails a strict run on: keep whatever these loads add
	out of the shard's."

	| temps |
	super setUp.
	loadedNames := OrderedCollection new.
	files := OrderedCollection new.
	temps := SessionTemps current.
	temps removeKey: #'___grailIRFrameLimitWarned___' ifAbsent: [].
	savedTotals := {
		temps at: #'___grailIRFallbackTotal___' otherwise: nil.
		temps at: #'___grailIRInvariantTotal___' otherwise: nil }

]

{ #category : 'Grail-Setup' }
FrameLimitGuardTestCase >> tearDown [
	| temps |
	importlib ___irStrictForce___: nil.
	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irStatsReset___.
	loadedNames do: [:n |
		(importlib @env1:modules) removeKey: n asSymbol ifAbsent: [].
		self ___forgetCanonicalModule___: n].
	irRegistrySnapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		irRegistrySnapshot := nil].
	files do: [:f | [GsFile removeServerFile: f] on: Error do: [:ex | ex return: nil]].
	temps := SessionTemps current.
	temps removeKey: #'___grailIRFrameLimitWarned___' ifAbsent: [].
	#(#'___grailIRFallbackTotal___' #'___grailIRInvariantTotal___') doWithIndex: [:k :i |
		(savedTotals at: i)
			ifNil: [temps removeKey: k ifAbsent: []]
			ifNotNil: [:v | temps at: k put: v]].
	super tearDown

]

{ #category : 'Grail-Tests' }
FrameLimitGuardTestCase >> testADefOfManyParametersInAFileKeepsTheGuard [
	"The def the exec test runs, written in a file instead: it is a def, so
	it keeps D9.  IR strict raises naming it; without strict mode the module
	imports, the def runs, and one RuntimeWarning names it; the text arm
	counts it under #frameLimit."

	| src msg mod warnings stats |
	src := self ___manyParametersDef___ , '
def call():
    return many(*range(600))
'.
	importlib ___irStatsReset___.
	msg := self ___failureOf___: [self ___load___: src as: 'flg_many_file_strict' ir: true strict: true].
	self assert: msg notNil description: 'strict mode did not raise for a def of 600 parameters'.
	self assert: (msg includesString: 'def ''many'' (' , (self tmp: 'flg_many_file_strict.py') , ', line 1)')
		description: msg.
	importlib ___irStatsReset___.
	warnings := self ___recordWarningsOf___: [
		mod := self ___load___: src as: 'flg_many_file_ir' ir: true strict: false].
	stats := importlib ___irStats___.
	self assert: (stats at: #frameLimit) equals: 1.
	self assert: (stats at: #frameLimitCountOnly) equals: 0.
	self assert: (stats at: #fallbacks) equals: 0.
	self assert: (warnings select: [:w | w includesString: 'def ''many'' (']) size equals: 1
		description: warnings printString.
	self assert: (mod perform: #call env: 1) equals: 599.
	importlib ___irStatsReset___.
	self ___load___: src as: 'flg_many_file_text' ir: false strict: true.
	self assert: (importlib ___irStats___ at: #frameLimit) equals: 1

]

{ #category : 'Grail-Tests' }
FrameLimitGuardTestCase >> testAnExecdDefIsOnlyCounted [
	"Code compiled by exec or eval is only counted: the same def of 600
	parameters, exec'd, raises nothing even in strict mode and warns
	nothing, on IR, IR strict and text, and runs.  A def inside exec'd code is
	a block of the exec, so it is counted as one."

	| src |
	src := 'SRC = """' , self ___manyParametersDef___ , '"""
ns = {}
exec(SRC, ns)

def call():
    return ns[''many''](*range(600))
'.
	#( #(true false 'flg_exec_ir') #(true true 'flg_exec_ir_strict') #(false true 'flg_exec_text') ) do: [:arm |
		| ir strict name mod msg warnings stats |
		ir := arm at: 1.
		strict := arm at: 2.
		name := arm at: 3.
		importlib ___irStatsReset___.
		SessionTemps current removeKey: #'___grailIRFrameLimitWarned___' ifAbsent: [].
		warnings := self ___recordWarningsOf___: [
			msg := self ___failureOf___: [mod := self ___load___: src as: name ir: ir strict: strict]].
		self assert: msg isNil description: name , ': ' , msg printString.
		stats := importlib ___irStats___.
		self assert: (stats at: #frameLimitCountOnly) >= 1
			description: name , ': not counted ' , (stats at: #frameLimitLog) printString.
		self assert: ((stats at: #frameLimitCountOnlyLog) anySatisfy: [:m | m includesString: 'a block in the exec of '])
			description: name , ': ' , (stats at: #frameLimitCountOnlyLog) printString.
		self assert: (stats at: #frameLimit) equals: 0.
		self assert: (warnings select: [:w | w includesString: 'is too large']) isEmpty
			description: name , ': ' , warnings printString.
		self assert: (mod perform: #call env: 1) equals: 599]

]

{ #category : 'Grail-Tests' }
FrameLimitGuardTestCase >> testBlockOverLimitRaisesInStrictMode [
	"The try body is a block method of its own, past the limit, inside a
	home method of a few words: the error says it is a block of the def."

	| r msg |
	r := self ___strictOverLimit___: true inClass: false as: 'flg_strict_block'.
	msg := r at: 1.
	self assert: msg notNil description: 'strict mode did not raise for an oversized block'.
	self assert: (msg includesString: 'a block in def ''body'' (') description: msg.
	self assert: (msg includesString: 'is too large for GemStone''s debug info') description: msg

]

{ #category : 'Grail-Tests' }
FrameLimitGuardTestCase >> testClassMethodOverLimitOnBothArms [
	"A def in a class body is checked where it is built: by
	PyMethodIRBuilder >> generatedMethod on the IR arm (strict: raises), and
	by Behavior >> ___compileMethod:category:scope: on the text arm, at class
	build time (counted, one warning naming C.body)."

	| src msg warnings stats |
	src := self ___source___: 900 wrap: false inClass: true.
	importlib ___irStatsReset___.
	msg := self ___failureOf___: [self ___load___: src as: 'flg_class_ir' ir: true strict: true].
	self assert: msg notNil description: 'strict mode did not raise for an oversized class method'.
	self assert: (msg includesString: 'def ''body'' (') description: msg.
	importlib ___irStatsReset___.
	warnings := self ___recordWarningsOf___: [
		self ___load___: src as: 'flg_class_text' ir: false strict: false].
	stats := importlib ___irStats___.
	self assert: (stats at: #frameLimit) >= 1 description: (stats at: #frameLimitLog) printString.
	self assert: (warnings select: [:w | w includesString: 'C.body']) size equals: 1.
	self assert: ((warnings detect: [:w | w includesString: 'C.body']) includesString: 'flg_class_text.py')
		description: warnings printString

]

{ #category : 'Grail-Tests' }
FrameLimitGuardTestCase >> testDefOverLimitRaisesInStrictMode [
	"The error names the def, its file and line, the ip and the size."

	| r msg src |
	r := self ___strictOverLimit___: false inClass: false as: 'flg_strict_def'.
	msg := r at: 1.
	src := r at: 2.
	self assert: msg notNil description: 'strict mode did not raise for an oversized def'.
	self assert: (msg beginsWith: 'SystemError: Grail IR strict mode (GRAIL_IR_STRICT)') description: msg.
	self assert: (msg includesString: 'def ''body'' (' , (self tmp: 'flg_strict_def.py') , ', line '
			, (self ___lineOf___: 'def body(' in: src) printString , ')')
		description: msg.
	self assert: (msg includesString: 'its last step is at ip ') description: msg.
	self assert: (msg includesString: ' words)') description: msg.
	self deny: (msg includesString: 'a block in') description: msg.
	self assert: (importlib ___irStats___ at: #frameLimit) equals: 1

]

{ #category : 'Grail-Tests' }
FrameLimitGuardTestCase >> testDefOverLimitWarnsOnceWithoutStrictMode [
	"Without strict mode the module imports and runs, the method is counted,
	and ONE RuntimeWarning names it: a second import of the same file counts
	again and does not warn again."

	| src path mod warnings again stats |
	src := self ___source___: 900 wrap: false inClass: false.
	path := self tmp: 'flg_warn_def.py'.
	(GsFile openWriteOnServer: path) nextPutAll: src; close.
	files add: path.
	importlib ___irStatsReset___.
	warnings := self ___recordWarningsOf___: [
		mod := self ___loadPath___: path as: 'flg_warn_def' ir: true strict: false].
	self assert: (warnings select: [:w | w includesString: 'def ''body''']) size equals: 1.
	self assert: ((warnings detect: [:w | w includesString: 'def ''body''']) beginsWith: 'Grail: def ''body'' (')
		description: warnings printString.
	self assert: (mod perform: #'body:' env: 1 withArguments: { false }) equals: 7.
	stats := importlib ___irStats___.
	self assert: (stats at: #frameLimit) equals: 1.
	self assert: (stats at: #fallbacks) equals: 0.
	again := self ___recordWarningsOf___: [
		self ___loadPath___: path as: 'flg_warn_def2' ir: true strict: false].
	self assert: (again select: [:w | w includesString: 'def ''body''']) isEmpty
		description: again printString.
	self assert: (importlib ___irStats___ at: #frameLimit) equals: 2

]

{ #category : 'Grail-Tests' }
FrameLimitGuardTestCase >> testDisplayInDefKeepsTheGuard [
	"The display that is only counted as a module-body statement keeps D9
	inside a def: IR strict raises naming the def, and the text arm counts
	it under #frameLimit and warns once."

	| src msg warnings stats |
	src := self ___displaySource___: 1500 inDef: true.
	importlib ___irStatsReset___.
	msg := self ___failureOf___: [self ___load___: src as: 'flg_disp_def_ir' ir: true strict: true].
	self assert: msg notNil description: 'strict mode did not raise for an oversized display in a def'.
	self assert: (msg includesString: 'def ''table'' (') description: msg.
	importlib ___irStatsReset___.
	warnings := self ___recordWarningsOf___: [
		self ___load___: src as: 'flg_disp_def_text' ir: false strict: false].
	stats := importlib ___irStats___.
	self assert: (stats at: #frameLimit) equals: 1.
	self assert: (stats at: #frameLimitCountOnly) equals: 0.
	self assert: (warnings select: [:w | w includesString: 'def ''table'' (']) size equals: 1
		description: warnings printString

]

{ #category : 'Grail-Tests' }
FrameLimitGuardTestCase >> testJustUnderTheLimitKeepsItsFrame [
	"660 statements: over the pre-filter, so the last ip is read, and under
	the limit on both arms.  Strict mode raises nothing, nothing is counted,
	and the traceback through the body has the frame and its line."

	| src line |
	src := self ___source___: 660 wrap: false inClass: false.
	line := self ___lineOf___: '1/0' in: src.
	{ true. 'flg_under_ir'. false. 'flg_under_text' } pairsDo: [:ir :name |
		| mod msg tb |
		importlib ___irStatsReset___.
		msg := self ___failureOf___: [mod := self ___load___: src as: name ir: ir strict: true].
		self assert: msg isNil description: name , ': ' , msg printString.
		self assert: (importlib ___irStats___ at: #frameLimit) equals: 0.
		self assert: (mod class compiledMethodAt: #'body:' environmentId: 1) basicSize
				>= importlib ___frameLimitPrefilterWords___
			description: name , ': the body does not reach the pre-filter'.
		tb := (mod perform: #tb env: 1) asString.
		self assert: (tb includesString: 'line ' , line printString , ', in body')
			description: name , ': ' , tb]

]

{ #category : 'Grail-Tests' }
FrameLimitGuardTestCase >> testModuleBodyStatementIsOnlyCounted [
	"A module-body statement over the limit (a 1,500-entry dict display, the
	shape of _ssl_data's ERR_CODES) is counted under #frameLimitCountOnly and
	nothing else: no SystemError even in strict mode, no RuntimeWarning,
	nothing under #frameLimit, and the module runs.  On IR, not strict and
	strict; on text."

	| src |
	src := self ___displaySource___: 1500 inDef: false.
	#( #(true false 'flg_mod_ir') #(true true 'flg_mod_ir_strict') #(false true 'flg_mod_text') ) do: [:arm |
		| ir strict name mod msg warnings stats |
		ir := arm at: 1.
		strict := arm at: 2.
		name := arm at: 3.
		importlib ___irStatsReset___.
		SessionTemps current removeKey: #'___grailIRFrameLimitWarned___' ifAbsent: [].
		warnings := self ___recordWarningsOf___: [
			msg := self ___failureOf___: [mod := self ___load___: src as: name ir: ir strict: strict]].
		self assert: msg isNil description: name , ': ' , msg printString.
		stats := importlib ___irStats___.
		self assert: (stats at: #frameLimitCountOnly) >= 1
			description: name , ': not counted ' , (stats at: #frameLimitLog) printString.
		self assert: ((stats at: #frameLimitCountOnlyLog) reject: [:m | m includesString: 'is too large']) isEmpty
			description: name , ': ' , (stats at: #frameLimitCountOnlyLog) printString.
		self assert: (stats at: #frameLimit) equals: 0.
		self assert: (warnings select: [:w | w includesString: 'is too large']) isEmpty
			description: name , ': ' , warnings printString.
		self assert: (mod perform: #n_entries env: 1) equals: 1500]

]

{ #category : 'Grail-Tests' }
FrameLimitGuardTestCase >> testTextArmCountsAndWarns [
	"The text arm has the guard too, for a def and for a block.  Strict mode
	is an IR-arm switch (importlib ___irStrict___), so on the text arm an
	oversized method is counted and warned about even with it forced on."

	| src warnings stats |
	src := self ___source___: 900 wrap: false inClass: false.
	importlib ___irStatsReset___.
	warnings := self ___recordWarningsOf___: [
		self ___load___: src as: 'flg_text_def' ir: false strict: true].
	stats := importlib ___irStats___.
	self assert: (stats at: #frameLimit) equals: 1.
	self assert: (warnings select: [:w | w includesString: 'def ''body'' (']) size equals: 1.
	src := self ___source___: 900 wrap: true inClass: false.
	importlib ___irStatsReset___.
	warnings := self ___recordWarningsOf___: [
		self ___load___: src as: 'flg_text_block' ir: false strict: false].
	self assert: (importlib ___irStats___ at: #frameLimit) equals: 1.
	self assert: (warnings select: [:w | w includesString: 'a block in def ''body'' (']) size equals: 1
		description: warnings printString

]

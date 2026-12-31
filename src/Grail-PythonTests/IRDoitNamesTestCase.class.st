"The names of a doit built through IR (plan P5.1).

exec / eval / compile code is compiled from text on both arms until plan P5.2,
which builds it through IR.  P5.1 teaches the IR emitters what a doit's names
are: the doit's scope names are literal-variable leaves on the scope's own
associations (PyMethodIRBuilder >> withDoitScopeDo:); any other free name is
resolved at run time through the exec's scope, its globals and builtins
(NameAst's ``#doitGlobal'' kind); a name a def in the doit declares ``global''
is the exec's to read, write and delete; an empty slot raises NameError; a
decorator nothing binds is looked up when it is applied; and a def or lambda
carries the exec's ``__module__'' and ``__globals__''.

Nothing runs a doit through IR yet except these tests, which turn on the
test-only route (ModuleAst class >> ___irDoitRunForTesting:) around one exec
and check that the census counted it built (``ir:doit:built'') and refused
nothing -- so a value here was computed by the IR method, not a text fallback.
Every expected value is CPython 3.14's."
Class {
	#name : 'IRDoitNamesTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
IRDoitNamesTestCase >> ___assertBuilt___: aCount in: counts [
	"The census counted aCount doits built through IR and refused none."

	| refused |
	refused := counts keys select: [:k | k asString beginsWith: 'ir:doit:refused:'].
	self assert: refused isEmpty
		description: 'doit refused: ' , (refused collect: [:k | k -> (counts at: k)]) asArray printString.
	self assert: (counts at: #'ir:doit:built' otherwise: 0) equals: aCount

]

{ #category : 'Grail-Helpers' }
IRDoitNamesTestCase >> ___exec___: aSource in: aGlobals [
	"exec(aSource, aGlobals) with the IR doit route on and the census
	counting; answer the census counts."

	^ self ___exec___: aSource in: aGlobals locals: nil

]

{ #category : 'Grail-Helpers' }
IRDoitNamesTestCase >> ___exec___: aSource in: aGlobals locals: aLocalsOrNil [
	"exec(aSource, aGlobals[, aLocalsOrNil]) with the IR doit route on and the
	census counting; answer the census counts."

	importlib ___irCensusReset___.
	importlib ___irCensusOn: true.
	ModuleAst ___irDoitRunForTesting: true.
	[((Python at: #builtins) @env1:instance)
		@env1:_exec: (aLocalsOrNil isNil
			ifTrue: [{ aSource. aGlobals }]
			ifFalse: [{ aSource. aGlobals. aLocalsOrNil }])
		kw: nil]
		ensure: [
			ModuleAst ___irDoitRunForTesting: false.
			importlib ___irCensusOn: false].
	^ (importlib ___irCensus___ at: #counts) copy

]

{ #category : 'Grail-Helpers' }
IRDoitNamesTestCase >> ___reprOf___: aKey in: aDict [
	^ ((aDict @env1:__getitem__: aKey) @env1:__repr__) @env0:asString

]

{ #category : 'Grail-Setup' }
IRDoitNamesTestCase >> tearDown [

	ModuleAst ___irDoitRunForTesting: false.
	importlib ___irCensusOn: false.
	importlib ___irCensusReset___.
	importlib ___irStrictForce___: nil.
	importlib ___irStatsReset___.
	super tearDown

]

{ #category : 'Grail-Tests' }
IRDoitNamesTestCase >> testADecoratorNothingBindsIsLookedUpWhenApplied [
	"A bare decorator name nothing binds raises NameError when the decorator is
	applied, not when the doit compiles (it used to refuse the doit,
	``nestedDef:decorator-doitLookup''); one the exec's globals supply, or the
	doit binds, is applied."

	| g |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	g := self eval: '{''deco'': lambda fn: (lambda: fn() + 10)}'.
	self ___assertBuilt___: 1 in: (self ___exec___: 'try:
    @undef_deco
    def f(): pass
    missing = None
except NameError as e:
    missing = str(e)
@deco
def g(): return 1
def d(fn):
    return lambda: fn() * 3
@d
def h(): return 2
res = (missing, g(), h())
' in: g).
	self assert: (self ___reprOf___: 'res' in: g)
		equals: '("name ''undef_deco'' is not defined", 11, 6)'

]

{ #category : 'Grail-Tests' }
IRDoitNamesTestCase >> testADoitRunsThroughIRAndIsCounted [
	"On the IR doit path (plan P5.2; forced here, so the test runs on either
	arm) a doit that builds runs the IR method and nothing else: ___irStats___
	counts it ``built'', the census ``ir:doit:built'' and no ``tx:doit'' -- a
	class statement too, since plan P5.4.  One that is refused -- a
	``globals()'' call, plan P5.5's -- runs as text, whole: ``text'' and
	``text:<why>'', and the text's own census rows."

	| g counts doits |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	g := self eval: '{}'.
	importlib ___irStatsReset___.
	importlib ___irCensusReset___.
	importlib ___irCensusOn: true.
	ModuleAst ___irDoitsForce: true.
	[((Python at: #builtins) @env1:instance) @env1:_exec: { 'x = 1'. g } kw: nil.
	 ((Python at: #builtins) @env1:instance) @env1:_exec: { 'class C: pass'. g } kw: nil.
	 ((Python at: #builtins) @env1:instance) @env1:_exec: { 'y = globals()'. g } kw: nil]
		ensure: [
			ModuleAst ___irDoitsForce: nil.
			importlib ___irCensusOn: false].
	doits := importlib ___irStats___ at: #doit.
	self assert: (doits at: 'built' otherwise: 0) equals: 2.
	self assert: (doits at: 'text' otherwise: 0) equals: 1.
	self assert: (doits at: 'text:CallAst:frameSensitive-globals' otherwise: 0) equals: 1.
	counts := importlib ___irCensus___ at: #counts.
	self assert: (counts at: #'ir:doit:built' otherwise: 0) equals: 2.
	self assert: (counts at: #'ir:doit:refused:CallAst:frameSensitive-globals' otherwise: 0) equals: 1.
	self assert: (counts at: #'tx:doit' otherwise: 0) equals: 1.
	self assert: (self ___reprOf___: 'x' in: g) equals: '1'

]

{ #category : 'Grail-Tests' }
IRDoitNamesTestCase >> testADoitTakesItsScopeNamesWhicheverWayTheyAreFound [
	"The names a doit can reach are found two ways (ModuleAst >>
	___irDoitNamesIn___:): read off the source, or every key of a scope that is
	small beside the source, or under a source that is not plain ASCII.  Each
	way builds through IR and reads and binds the right slots -- a way that
	raised was counted as a predicate's failure and ran the text instead."

	| g long doits |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	g := self eval: '{''k1'': 1, ''k2'': 2}'.
	long := (1 to: 40) inject: '' into: [:acc :n |
		acc , 'v' , n printString , ' = k1 + ' , n printString , (String with: Character lf)].
	importlib ___irStatsReset___.
	ModuleAst ___irDoitsForce: true.
	[((Python at: #builtins) @env1:instance) @env1:_exec: { 'a = k1 + k2'. g } kw: nil.
	 ((Python at: #builtins) @env1:instance) @env1:_exec: { long. g } kw: nil.
	 ((Python at: #builtins) @env1:instance) @env1:_exec: { 'caf', (String with: (Character codePoint: 233)), ' = k2 * 10
b = caf', (String with: (Character codePoint: 233)), ' + 1'. g } kw: nil]
		ensure: [ModuleAst ___irDoitsForce: nil].
	doits := importlib ___irStats___ at: #doit.
	self assert: (doits at: 'built' otherwise: 0) equals: 3.
	self assert: (doits at: 'text' otherwise: 0) equals: 0.
	self assert: (self ___reprOf___: 'a' in: g) equals: '3'.
	self assert: (self ___reprOf___: 'v40' in: g) equals: '41'.
	self assert: (self ___reprOf___: 'b' in: g) equals: '21'

]

{ #category : 'Grail-Tests' }
IRDoitNamesTestCase >> testAFreeNameIsResolvedAsTheDoitRuns [
	"A name the doit does not bind: a builtin, a resolvable global, and one
	only the exec's globals hold -- bound there AFTER the def that reads it was
	compiled, by a later exec (``#doitGlobal'', NameError class >>
	___resolveDoitGlobal___:scope:).  A free name in a branch that never runs
	compiles and raises nothing."

	| g |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	g := self eval: '{}'.
	self ___assertBuilt___: 1 in: (self ___exec___: 'def f():
    return later
r1 = (len([1, 2, 3]), abs(-2), int(''7'') + 1, undefined_xyz if False else ''ok'')
f2 = len
r2 = f2(''abc'')
try:
    r3 = nothing_here
except NameError as e:
    r3 = str(e)
' in: g).
	g @env1:__setitem__: 'later' _: 9.
	self ___assertBuilt___: 1 in: (self ___exec___: 'res = (r1, r2, r3, f())' in: g).
	self assert: (self ___reprOf___: 'res' in: g)
		equals: '((3, 2, 8, ''ok''), 3, "name ''nothing_here'' is not defined", 9)'

]

{ #category : 'Grail-Tests' }
IRDoitNamesTestCase >> testAGlobalAnEarlierExecDeletedReadsTheBuiltinAgain [
	"An exec that deletes a global that shadowed a builtin leaves the scope's
	key empty; a later exec that reads the name reads the builtin, as on the
	text path (test_descrtut's ``del property'').  The empty key is no slot of
	the later doit: it is not one of that doit's leaves."

	| g |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	g := self eval: '{}'.
	ModuleAst ___irDoitsForce: true.
	[((Python at: #builtins) @env1:instance) @env1:_exec: { 'len = 5'. g } kw: nil.
	 ((Python at: #builtins) @env1:instance) @env1:_exec: { 'del len'. g } kw: nil.
	 ((Python at: #builtins) @env1:instance) @env1:_exec: { 'r = len(''abc'')
s = repr(len)'. g } kw: nil]
		ensure: [ModuleAst ___irDoitsForce: nil].
	self assert: (self ___reprOf___: 'r' in: g) equals: '3'.
	self assert: (self ___reprOf___: 's' in: g) equals: '''<built-in function len>'''

]

{ #category : 'Grail-Tests' }
IRDoitNamesTestCase >> testAGlobalInADefIsTheExecs [
	"A def the doit holds that declares a name ``global'' reads, writes,
	augments and deletes the exec's binding -- the dict, not only the doit's
	scope, so a call made after the exec is over is seen -- and a ``global''
	reads past an enclosing def's local of the same name; a walrus binds it
	too.  It used to refuse the doit (``nestedDef:body'')."

	| g |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	g := self eval: '{}'.
	self ___assertBuilt___: 1 in: (self ___exec___: 'a = 10
c = 1
def store():
    global a
    a = 20
def aug():
    global a
    a += 5
    return a
def read():
    global b
    return b
def read_builtin():
    global len
    return len(''ab'')
def delete():
    global c
    del c
def fresh():
    global new
    new = ''new''
def walrus():
    global w
    return (w := 40) + 2
g = ''global''
def outer():
    g = ''local''
    def inner():
        global g
        return g
    return inner()
b = 7
store()
r = (a, aug(), a, read(), read_builtin(), outer())
delete()
fresh()
rw = walrus()
' in: g).
	self assert: (self ___reprOf___: 'r' in: g) equals: '(20, 25, 25, 7, 2, ''global'')'.
	self assert: (self ___reprOf___: 'new' in: g) equals: '''new'''.
	self assert: (self ___reprOf___: 'rw' in: g) equals: '42'.
	self assert: (self ___reprOf___: 'w' in: g) equals: '40'.
	self deny: ((g @env1:__contains__: 'c') == true).
	"A call after the exec is over writes the dict."
	self ___assertBuilt___: 1 in: (self ___exec___: 'r2 = aug()' in: g).
	self assert: (self ___reprOf___: 'r2' in: g) equals: '30'.
	self assert: (self ___reprOf___: 'a' in: g) equals: '30'

]

{ #category : 'Grail-Tests' }
IRDoitNamesTestCase >> testALiveMappingIsReadAsTheDoitRuns [
	"exec with a locals mapping that is not a plain dict reads a free name
	through it as the code runs (NameError class >> ___resolveDoitName___:),
	its __missing__ included; a separate plain locals dict takes the bindings."

	| g l m |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	m := self eval: 'class LiveMap(dict):
    def __missing__(self, k):
        if k == ''magic'':
            return 42
        raise KeyError(k)
LiveMap()'.
	g := self eval: '{}'.
	self ___assertBuilt___: 1 in: (self ___exec___: 'res = magic + 1' in: g locals: m).
	self assert: (self ___reprOf___: 'res' in: m) equals: '43'.
	l := self eval: '{}'.
	self ___assertBuilt___: 1 in: (self ___exec___: 'a = 1
b = a + 1' in: g locals: l).
	self assert: (self ___reprOf___: 'b' in: l) equals: '2'.
	self deny: ((g @env1:__contains__: 'b') == true)

]

{ #category : 'Grail-Tests' }
IRDoitNamesTestCase >> testAnIRDoitIsOnlyCountedByTheFrameGuard [
	"A def of 600 parameters exec'd is over the frame-size limit (P4.6d), and
	exec'd code is only counted (importlib ___frameLimitCountOnlyKinds___):
	built through IR in strict mode, the doit and its blocks -- the def is one
	-- raise nothing, warn nothing, are named as the text names them, ``a
	block in the exec of ...'', and run."

	| g stats warned |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	importlib ___irStatsReset___.
	importlib ___irStrictForce___: true.
	SessionTemps current removeKey: #'___grailIRFrameLimitWarned___' ifAbsent: [].
	g := self eval: '{}'.
	self ___assertBuilt___: 1 in: (self ___exec___:
		FrameLimitGuardTestCase new ___manyParametersDef___ , '
res = many(*range(600))
' in: g).
	stats := importlib ___irStats___.
	warned := SessionTemps current at: #'___grailIRFrameLimitWarned___' otherwise: nil.
	self assert: (stats at: #frameLimitCountOnly) >= 1
		description: 'not counted: ' , (stats at: #frameLimitLog) printString.
	self assert: ((stats at: #frameLimitCountOnlyLog)
			anySatisfy: [:msg | msg includesString: 'a block in the exec of '])
		description: (stats at: #frameLimitCountOnlyLog) printString.
	self assert: (stats at: #frameLimit) equals: 0.
	"A warning is given once per label, which records it: none was."
	self assert: (warned isNil or: [warned isEmpty]) description: warned printString.
	self assert: (self ___reprOf___: 'res' in: g) equals: '599'

]

{ #category : 'Grail-Tests' }
IRDoitNamesTestCase >> testAnUnboundScopeNameRaisesNameError [
	"An empty slot of the doit's scope is a name that is not defined, read at
	the top of the doit or from a def in it, and deleting one is NameError too:
	the doit's own unbound-read signal, not a local's UnboundLocalError."

	| g |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	g := self eval: '{}'.
	self ___assertBuilt___: 1 in: (self ___exec___: 'q = 1
del q
try:
    q
except NameError as e:
    r1 = str(e)
try:
    del never
except NameError as e:
    r2 = str(e)
v = 1
def reads_v():
    return v
del v
try:
    reads_v()
except NameError as e:
    r3 = str(e)
res = (r1, r2, r3)
' in: g).
	self assert: (self ___reprOf___: 'res' in: g)
		equals: '("name ''q'' is not defined", "name ''never'' is not defined", "name ''v'' is not defined")'

]

{ #category : 'Grail-Tests' }
IRDoitNamesTestCase >> testDefsAndLambdasCarryTheExecsModuleAndGlobals [
	"A def's and a lambda's ``__module__'' is the exec's globals' ``__name__'',
	and their ``__globals__'' is the exec's globals dict itself (#2783)."

	| g |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	g := self eval: 'g = {''__name__'': ''mymod''}
g[''G''] = g
g'.
	self ___assertBuilt___: 1 in: (self ___exec___: 'def f(): pass
h = lambda: 1
res = (f.__module__, h.__module__, f.__globals__ is G, h.__globals__ is G)
' in: g).
	self assert: (self ___reprOf___: 'res' in: g) equals: '(''mymod'', ''mymod'', True, True)'

]

{ #category : 'Grail-Tests' }
IRDoitNamesTestCase >> testScopeNamesAreTheScopesAssociations [
	"A name the doit binds or the exec's globals supply is a slot of its scope,
	read and written there and reflected back into the dict -- a Smalltalk
	pseudo-variable's spelling and ``_'' included -- and a def, a lambda and a
	comprehension inside the doit read it there too."

	| g |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	g := self eval: '{''seeded'': 21}'.
	self ___assertBuilt___: 1 in: (self ___exec___: 'x = 1
y = x + 2
self = 3
_ = 5
def f(n):
    return n * k
k = 3
m = lambda v: v + seeded
res = (y, seeded * 2, self + 1, _ * 2, f(5), m(1), [i * k for i in range(3)])
' in: g).
	self assert: (self ___reprOf___: 'res' in: g) equals: '(3, 42, 4, 10, 15, 22, [0, 3, 6])'.
	self assert: (self ___reprOf___: 'y' in: g) equals: '3'.
	self assert: (self ___reprOf___: 'self' in: g) equals: '3'.
	self assert: (self ___reprOf___: '_' in: g) equals: '5'

]

{ #category : 'Grail-Tests' }
IRDoitNamesTestCase >> testTheCensusProbeBuildsADoitAndRunsTheText [
	"With the census on and doits on the TEXT path (the text arm, or forced
	as here so the test runs on either), a doit is built through IR as well as
	text and the text runs: ``ir:doit:built'' for one that builds -- a class
	statement too, since plan P5.4 -- ``ir:doit:refused:<why>'' for one that
	does not (a ``globals()'' call is plan P5.5's), and ``tx:doit'' for each
	text compile."

	| g counts |
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	g := self eval: '{}'.
	importlib ___irCensusReset___.
	importlib ___irCensusOn: true.
	ModuleAst ___irDoitsForce: false.
	[((Python at: #builtins) @env1:instance) @env1:_exec: { 'x = 1'. g } kw: nil.
	 ((Python at: #builtins) @env1:instance) @env1:_exec: { 'class C: pass'. g } kw: nil.
	 ((Python at: #builtins) @env1:instance) @env1:_exec: { 'y = globals()'. g } kw: nil]
		ensure: [
			ModuleAst ___irDoitsForce: nil.
			importlib ___irCensusOn: false].
	counts := importlib ___irCensus___ at: #counts.
	self assert: (counts at: #'ir:doit:built' otherwise: 0) equals: 2.
	self assert: (counts at: #'ir:doit:refused:CallAst:frameSensitive-globals' otherwise: 0) equals: 1.
	self assert: (counts at: #'tx:doit' otherwise: 0) equals: 3.
	self assert: (self ___reprOf___: 'x' in: g) equals: '1'

]

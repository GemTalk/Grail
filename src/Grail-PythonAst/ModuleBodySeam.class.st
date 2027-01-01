"The module body as several methods: the STATEMENT SEAM, steps P4.1 and P4.2
of the IR-only codegen plan.

A module's env-1 ``initialize'' used to be one text method holding every
module statement.  Under the seam it is built through PyMethodIRBuilder and
is nothing but a list of sends, ``self ___irModStmt_<offset>___'', one per
HELPER; each helper holds a run of consecutive statements, and each class
statement has a helper of its own.  A method cannot mix IR and text, but a
module can mix methods.

IR HELPERS AND TEXT HELPERS (P4.2).  A statement the IR path can build at
module scope -- an expression, a plain, augmented or annotated assignment, an
import (a star import too), a del, an if / for / while over such statements,
pass, raise, assert, global, (P4.3a) a def or async def, top level or in an
if or a loop, (P4.3b) a try or a with over such statements, and (P4.3c) a
match or a ``type X = ...'', and any of them holding a lambda, a
comprehension or a call that reads the calling scope (irRefusalOf:) -- is
built through IR, and a run of them is an IR
helper: its statements' own IR emitters (___emitIRStatementOn___:) on one
PyMethodIRBuilder, with the module source of the run attached as its Python,
exactly as a def's IR method is built.  Every other statement -- a class, a
statement holding a class (P4.4), or one whose own IR predicate refuses it at
module scope -- is text, and a run of those is a text helper, cut from the text
emit as in P4.1.  A run is ONE KIND: the two alternate in source order.

A top-level def's STATEMENT is not its function: the function is the module
class's method, compiled before the body runs, and the statement records what
the method cannot carry (annotate function, signature, defaults) and applies
the decorators (FunctionDefAst >> ___emitIRModuleDefStatementOn___:).  Only the
statement's header is judged at module scope (___irRefusalInDefHeader___:).

WHY SEVERAL METHODS, AND WHY FOR GOOD.  P0.7 measured two limits that are per
METHOD: past about 12k words of code a method loses its traceback frame (the
kernel cannot read its debug info), and an IR method holds at most 8,192
string-literal slots.  The largest module bodies are 13k-46k words.  So the
split is the end state, and every group is checked against a BUDGET on the
method actually generated -- words (basicSize), step points
(_numSourceOffsets) and string literals in its literal frame, which in 4.0 its
blocks share -- and split in half when it is over, an IR group as much as a
text one.  One statement over budget cannot be split here; it is kept (it was
in the one big method before) and counted, ``mh:overBudget''.  A class
statement's build is in a helper of its own (P4.4b) and mostly in that
helper's blocks, which are GsNMethods of their own in 4.0: it is measured
with them (budgetWithBlocksOf:), and counted the same way when over.

EMITTED ONCE.  A statement is emitted by ONE backend.  The text statements are
written into one stream by ModuleAst >> ___emitSeamChunksOn___:skipping:,
which records each one's text range and position-map range, and leaves the IR
statements' chunks empty; a text helper is a slice of that text under its own
header, with its own slice of the map, so splitting a text group re-cuts and
never re-runs the text codegen, whose side effects (def ids, sequence numbers)
must happen once.  An IR group is built from the AST, and a split builds each
half again: the statements it admits are the ones whose IR build registers
nothing (no class), which is what makes that safe.  A lambda or a
comprehension registers nothing either (P4.3c): it is blocks of the helper,
its default temps are named by its own line and column, and its qualname is
read off the compile scope stack, which its build pushes and pops.
A def statement registers nothing either: a top-level def's records are sends
made when the statement RUNS, and a def in an if, a loop, a try or a with
builds its closure's IR again for each half.  Nor does a try or a with
(P4.3b): its handlers, except* clauses and context-manager blocks are blocks
of the helper being built, and its try-site token is a Symbol named by path
and line, the same for each build.  An IR group whose build FAILS is written
as text then, at the end of the stream (___emitTextFrom:to:), and compiled as a text helper -- a counted
fallback, and a raise in strict mode.  A method may therefore take its text
from pieces of the stream that are not adjacent (sourceFor:chunks:).

THE FRAMES.  CPython has one ``<module>'' frame.  The helper running a
statement knows its line -- a text helper from its ``___curPos___'' stores, an
IR helper from its step points and position map, as an IR def does -- so a
helper is the ``<module>'' frame, and the dispatcher is not a frame at all:
BaseException names a helper ``<module>'' and skips the dispatcher
(___isModuleSeamDispatcher___:), in the traceback walk and the live one
alike.  A text helper names its file by its ``___pyFile___'' stamp; an IR
helper's source is Python, which has none, so it is named by the module class,
as every def of the module is: the dispatcher carries a real ``___pyFile___''
store, in code and in its attached source, which
___pythonFileForClassOf___: reads."
Class {
	#name : 'ModuleBodySeam',
	#superclass : 'Object',
	#instVars : [
		'moduleAst',
		'moduleClass',
		'stream',
		'text',
		'chunks',
		'moduleTemps',
		'helpers',
		'splits',
		'overBudget',
		'traceIR',
		'irSnapshots',
		'dispatcherSource',
		'irStatements',
		'refusals',
		'annotateAlone',
		'irFallbacks',
		'annotateIR',
		'annotateRefusal'
	],
	#category : 'Grail-Parser'
}

{ #category : 'eligibility' }
ModuleBodySeam class >> ___admitsStatement___: aStatement nested: aBoolean [
	"Is aStatement of a kind P4.2 builds through IR at module scope?  break and
	continue only inside a loop it builds (aBoolean), where they can be."

	(self irStatementClasses includes: aStatement class) ifTrue: [^ true].
	^ aBoolean and: [{ BreakAst. ContinueAst } includes: aStatement class]

]

{ #category : 'private' }
ModuleBodySeam class >> ___earliestNodeIn: aStatement [
	"The node of aStatement that starts EARLIEST in the module source, when that
	is before the statement itself, or nil.  A PEP 695 generic def's or
	class's synthesised assignment has one -- the decorator it calls precedes
	the def or class it is placed at (P4.3a, P4.4e) -- and so does a decorated
	CLASS (P4.4b), which starts at its ``class'' keyword while its decorators,
	applied by its statement at their own lines, come before it.

	And so does a decorated DEF, for the same reason (#3020).  Its decorators
	are read from the parser's side table, ``decoratorNodes'' (as
	AbstractLocationNode >> ___decoratorNodeAt___: reads it), and not from its
	decorator_list, which holds a bare ``@name'' as a Symbol.  Without this, a
	group that STARTS with one -- the module's first statement, or the one
	after a class statement, whose helper is its own -- attached Python that
	began at the ``def''.  Each decorator's call was stamped before the slice
	and clamped to its first line, so a traceback through it, and the caller's
	f_lineno inside it, read the wrong line."

	| best walk |
	(aStatement isKindOf: FunctionDefAst) ifTrue: [
		aStatement beginPosition isNil ifTrue: [^ nil].
		best := nil.
		((aStatement dynamicInstVarAt: #decoratorNodes) ifNil: [#()]) do: [:d |
			((d respondsTo: #beginPosition) and: [d beginPosition notNil
				and: [d beginLine notNil
				and: [d beginPosition < aStatement beginPosition
				and: [best isNil or: [d beginPosition < best beginPosition]]]]])
					ifTrue: [best := d]].
		^ best].
	(aStatement isKindOf: ClassDefAst) ifTrue: [
		(aStatement beginPosition isNil or: [aStatement decorator_list isNil]) ifTrue: [^ nil].
		best := nil.
		aStatement decorator_list do: [:d |
			((d respondsTo: #beginPosition) and: [d beginPosition notNil
				and: [d beginLine notNil
				and: [d beginPosition < aStatement beginPosition
				and: [best isNil or: [d beginPosition < best beginPosition]]]]])
					ifTrue: [best := d]].
		^ best].
	(aStatement isKindOf: AssignAst) ifFalse: [^ nil].
	aStatement beginPosition isNil ifTrue: [^ nil].
	best := nil.
	walk := nil.
	walk := [:v |
		(v isKindOf: SequenceableCollection)
			ifTrue: [v isString ifFalse: [v do: [:e | walk value: e]]]
			ifFalse: [
				(v isKindOf: AbstractNode) ifTrue: [
					((v respondsTo: #beginPosition) and: [v beginPosition notNil
						and: [v beginPosition < aStatement beginPosition
						and: [best isNil or: [v beginPosition < best beginPosition]]]])
							ifTrue: [best := v].
					v class allInstVarNames doWithIndex: [:nm :i |
						nm == #parent ifFalse: [walk value: (v instVarAt: i)]]]]].
	walk value: aStatement value.
	(best notNil and: [best beginLine isNil]) ifTrue: [^ nil].
	^ best

]

{ #category : 'eligibility' }
ModuleBodySeam class >> ___irRefusalBelow___: aNode [
	"The first construct beneath aNode that keeps its statement on text at
	module scope, or nil.  Depth-first over aNode's instVars, skipping the
	parent back-pointer, as FunctionDefAst >> ___irFirstRefusedChildOf___:locals:
	walks."

	"``parent'' is every node's FIRST instVar (AbstractNode's only one, on
	Object), so the walk starts at the second and allocates no name array:
	a doit is judged each time it runs, often in a loop (plan P5.2)."
	(aNode isKindOf: AbstractNode) ifTrue: [
		2 to: aNode class instSize do: [:i |
			(self ___irRefusalInValue___: (aNode instVarAt: i)) ifNotNil: [:r | ^ r]].
		^ nil].
	aNode class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			(self ___irRefusalInValue___: (aNode instVarAt: i)) ifNotNil: [:r | ^ r]]].
	^ nil

]

{ #category : 'eligibility' }
ModuleBodySeam class >> ___irRefusalInClassHeader___: aClassDef [
	"___irRefusalBelow___: for a top-level class STATEMENT (P4.4b): only the
	parts the statement evaluates in the module's scope -- the decorators, the
	bases and the keyword values, as ___irRefusalInDefHeader___: judges a
	def's.  The body is the class helper's."

	{ aClassDef decorator_list. aClassDef bases.
	  (aClassDef keywords ifNil: [#()]) collect: [:k | k value] } do: [:each |
		(self ___irRefusalInValue___: each) ifNotNil: [:r | ^ r]].
	^ nil

]

{ #category : 'eligibility' }
ModuleBodySeam class >> ___irRefusalInDefHeader___: aDef [
	"___irRefusalBelow___: for a def STATEMENT: only the parts its statement
	evaluates in the module's scope -- the decorators, and the parameter
	list's defaults and annotations, and the return annotation (plan P4.3a).
	The BODY is not a module-scope construct: a top-level def's body is the
	module class's method, a def nested in an if or a loop is a closure, and
	each is judged by its own predicate.  A lambda or a comprehension in it is
	in a function's scope, not the module's."

	{ aDef decorator_list. aDef args. aDef returns } do: [:each |
		(self ___irRefusalInValue___: each) ifNotNil: [:r | ^ r]].
	^ nil

]

{ #category : 'eligibility' }
ModuleBodySeam class >> ___irRefusalInValue___: aValue [
	"___irRefusalBelow___:'s step.  What keeps a module statement on text,
	beyond its own predicate, is what P4.4 owns:

	  * a nested statement of a kind not built here (``nested:<Kind>''); a
	    class in an ``if'', a ``try'', a ``with'', a loop or a ``match'' case
	    is built here since P4.4c, unless the class's own predicate refuses
	    it (``class:<why>'');
	  * yield and await, which module scope rejects anyway (``yield'').

	A LAMBDA, a COMPREHENSION and a call that reads the calling scope --
	globals(), locals(), vars(), dir() with no argument, eval(), exec(),
	super() -- are no longer refused here (P4.3c).  Each is judged by its own
	IR predicate, the one a def's body is judged by, at module scope: the
	statement's ___irEligibleStatementLocals___: with no locals, so a name the
	lambda or comprehension does not bind itself is a module global.  What
	that predicate cannot spell at module scope (a locals() inside a
	comprehension, say) it refuses, and the census names it.  A lambda's BODY
	is its own scope -- a ``yield'' there makes a generator lambda, which is
	legal -- so only its parameter list, whose defaults the module evaluates,
	is walked here."

	| cls |
	aValue isNil ifTrue: [^ nil].
	aValue isString ifTrue: [^ nil].
	(aValue isKindOf: SequenceableCollection) ifTrue: [
		aValue do: [:each | (self ___irRefusalInValue___: each) ifNotNil: [:r | ^ r]].
		^ nil].
	(aValue isKindOf: AbstractNode) ifFalse: [^ nil].
	cls := aValue class.
	(aValue isKindOf: StatementAst) ifTrue: [
		"A class INSIDE a module-level compound statement -- an if, a try, a
		with, a loop or a match case -- is built as one at the top of the body
		is (P4.4c): judged by its header at module scope and the class's own
		predicate, so a class the helper cannot build keeps its own census
		reason (``class:<why>'') there too.  The walk does not go
		into the class: its body is its helper's."
		(aValue isKindOf: ClassDefAst) ifTrue: [
			^ (self ___irRefusalInClassHeader___: aValue)
				ifNil: [aValue ___irModuleClassReason___]].
		(self ___admitsStatement___: aValue nested: true) ifFalse: [
			^ ('nested:' , (importlib ___irCensusKindOf___: aValue)) asSymbol].
		(aValue isKindOf: FunctionDefAst) ifTrue: [
			^ self ___irRefusalInDefHeader___: aValue]].
	"A PEP 695 ``class C[T]'', ``def f[T]'' or ``type A[T] = V'' is rewritten
	by the parser into a scope def, ``C = deco(___generic_parameters_of_C___())''
	and a del (PythonParser >> ___rewriteTypeParamStatement___).  All three are
	built through IR: the def as any top-level def is (P4.3a), the class it
	holds as a method-local class (P3), and the assignment and the del as
	plain statements (P4.4e).  The assignment's decorator call is at the
	decorator's line, which the helper's slice reaches back to
	(___earliestNodeIn:); the call of the scope function is at the class's."
	cls == LambdaAst ifTrue: [^ self ___irRefusalInValue___: aValue args].
	(cls == YieldAst or: [cls == YieldFromAst or: [cls == AwaitAst]]) ifTrue: [^ #'yield'].
	^ self ___irRefusalBelow___: aValue

]

{ #category : 'private' }
ModuleBodySeam class >> ___latestEndIn: aStatement [
	"The end offset of the node of aStatement that ends LATEST in the module
	source, when that is after the statement's own end, or nil.  A statement
	the parser synthesised for a PEP 695 class or alias -- the scope def, the
	assignment, the del -- is placed at the ``class'' (or ``type'') keyword,
	so a compound statement whose LAST statement is one of them ends there,
	while the class it builds goes on past it: in a module-level ``if'' the
	scope def is a closure of this helper, whose code has positions up to the
	end of the class (P4.4e)."

	| best walk |
	aStatement endPosition isNil ifTrue: [^ nil].
	best := nil.
	walk := nil.
	walk := [:v |
		(v isKindOf: SequenceableCollection)
			ifTrue: [v isString ifFalse: [v do: [:e | walk value: e]]]
			ifFalse: [
				(v isKindOf: AbstractNode) ifTrue: [
					((v respondsTo: #endPosition) and: [v endPosition notNil
						and: [v endPosition > (best ifNil: [aStatement endPosition])]])
							ifTrue: [best := v endPosition].
					v class allInstVarNames doWithIndex: [:nm :i |
						nm == #parent ifFalse: [walk value: (v instVarAt: i)]]]]].
	aStatement class allInstVarNames doWithIndex: [:nm :i |
		nm == #parent ifFalse: [walk value: (aStatement instVarAt: i)]].
	^ best

]

{ #category : 'budget' }
ModuleBodySeam class >> ___limit: anIndex default: anInteger [
	"The budget figure at anIndex of the session's forced limits, or
	anInteger.  See limitsForce:."

	| forced |
	forced := SessionTemps current at: #'GrailModuleSeamLimits' otherwise: nil.
	forced isNil ifTrue: [^ anInteger].
	^ (forced at: anIndex) ifNil: [anInteger]

]

{ #category : 'private' }
ModuleBodySeam class >> ___moduleClassesIn___: aStatement [
	"The class statements of MODULE scope that aStatement, a statement of a
	module body, holds: itself when it is a class (P4.4b), and every class
	nested in it -- in an if, a try, a with, a loop or a match case, at any
	depth (P4.4c) -- in source order.  Built through IR, each is a module
	class statement with an IR helper of its own on the module class, which
	its build files and whose defs it registers.

	Not a class inside a def or a lambda (a method-local class, P3), nor one
	inside another class's body (that class's helper builds it): the walk
	stops at both."

	| found walk |
	found := OrderedCollection new.
	walk := nil.
	walk := [:v |
		(v isKindOf: SequenceableCollection)
			ifTrue: [v isString ifFalse: [v do: [:e | walk value: e]]]
			ifFalse: [
				(v isKindOf: ClassDefAst)
					ifTrue: [found add: v]
					ifFalse: [
						((v isKindOf: AbstractNode)
							and: [((v isKindOf: FunctionDefAst) or: [v isKindOf: LambdaAst]) not])
								ifTrue: [
									v class allInstVarNames doWithIndex: [:nm :i |
										nm == #parent ifFalse: [walk value: (v instVarAt: i)]]]]]].
	walk value: aStatement.
	^ found

]

{ #category : 'budget' }
ModuleBodySeam class >> budgetOf: aMethod [
	"{ words. step points. string literals } of aMethod, the three numbers the
	budget limits.  String literals are counted in the method's literal frame,
	which in 4.0 holds its blocks' literals too, and exclude Symbols (selectors
	are not the slots the 8,192 limit counts)."

	| strings |
	strings := 0.
	aMethod literals do: [:lit |
		((lit isKindOf: CharacterCollection) and: [lit isSymbol not])
			ifTrue: [strings := strings + 1]].
	^ { aMethod basicSize. aMethod _numSourceOffsets. strings }

]

{ #category : 'budget' }
ModuleBodySeam class >> budgetWithBlocksOf: aMethod [
	"budgetOf: over aMethod AND every block method below it: { words.  step
	points.  string literals.  total words.  methods } -- the words and step
	points of the LARGEST single GsNMethod among them, the string literals of
	the shared literal frame, the words of all of them together, and how many
	there are.  In 4.0 a block is a GsNMethod of its own, so budgetOf: of the
	home method does not see the code in its blocks; a class helper's home
	method is mostly a value block (P4.4b).  The limits P0.7 measured are per
	method, so the largest single one is what withinBudgetWithBlocks: checks;
	the total is reported beside it.  A home method's blockLiterals lists its
	nested blocks too, so each method is counted once."

	| todo seen words steps total |
	todo := OrderedCollection with: aMethod.
	seen := IdentitySet new.
	words := 0.
	steps := 0.
	total := 0.
	[todo isEmpty] whileFalse: [
		| m |
		m := todo removeFirst.
		(seen includes: m) ifFalse: [
			seen add: m.
			words := words max: m basicSize.
			steps := steps max: m _numSourceOffsets.
			total := total + m basicSize.
			m blockLiterals do: [:blk | todo add: blk method]]].
	^ { words. steps. (self budgetOf: aMethod) at: 3. total. seen size }

]

{ #category : 'testing' }
ModuleBodySeam class >> failIRBuildsForce: aBoolean [
	"A TEST SEAM: true makes every IR group build of this session raise, so a
	test can watch the group fall back to a text helper written late
	(ModuleBodySeam >> ___installIR:to:); false forgets it."

	aBoolean == true
		ifTrue: [SessionTemps current at: #'GrailModuleSeamFailIR' put: true]
		ifFalse: [SessionTemps current removeKey: #'GrailModuleSeamFailIR' ifAbsent: []]

]

{ #category : 'naming' }
ModuleBodySeam class >> helperPrefix [
	^ '___irModStmt_'

]

{ #category : 'budget' }
ModuleBodySeam class >> irPackFactor [
	"How many characters of generated text one character of a statement's
	Python is counted as, when an IR group is PACKED (plan).  A first guess
	only, as packChars is: the budget check on the generated method holds the
	limit, and a group over it is split."

	^ self ___limit: 6 default: 8

]

{ #category : 'eligibility' }
ModuleBodySeam class >> irRefusalOf: aStatement [
	"nil when aStatement, a statement directly in a module body, is built
	through IR (P4.2); else WHY it is text, as a Symbol: #text for a kind P4.2
	does not build at all (a def, a class, a try...), otherwise the reason a
	statement of a P4.2 kind stays on text -- ___irRefusalInValue___:'s rows,
	then the statement's own IR predicate judged at module scope, with no
	locals, named by the census walk the defs use (FunctionDefAst >>
	___irRefusalIn___:locals:, which reads no state of its receiver).

	Asked in the module body's emit context (ModuleAst >> ___withSeamContextDo:),
	where functionBeingCompiled and classBeingCompiled are nil, so every
	predicate answers for module scope.  Guarded: eligibility never raises."

	(self ___admitsStatement___: aStatement nested: false) ifFalse: [^ #text].
	(aStatement beginPosition isNil
		or: [aStatement endPosition isNil
		or: [aStatement beginLine isNil]]) ifTrue: [^ #'noPosition'].
	"A top-level class (P4.4b): its header, judged at module scope as a def's
	is, then the class's own predicate (ClassDefAst >> ___irModuleClassReason___).
	The BODY is not a module-scope construct: it is the class helper's, judged
	there."
	(aStatement isKindOf: ClassDefAst) ifTrue: [
		^ [(self ___irRefusalInClassHeader___: aStatement)
			ifNil: [aStatement ___irModuleClassReason___]]
				on: Error do: [:ex |
					(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
					ex return: #'invariant:predicateRaised']].
	"A top-level def: its header, then its own predicate (plan P4.3a)."
	(aStatement isKindOf: FunctionDefAst) ifTrue: [
		^ [(self ___irRefusalInDefHeader___: aStatement)
			ifNil: [aStatement isModuleLevelDef
				ifTrue: [aStatement ___irModuleDefStatementReason___]
				"A def a later one of its name replaces is a closure, as a def
				in an if is (#2166): judged as that one is."
				ifFalse: [aStatement ___irNestedDefReason___: Set new]]]
			on: Error do: [:ex |
				(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
				ex return: #'invariant:predicateRaised']].
	^ [(self ___irRefusalBelow___: aStatement) ifNil: [
		(aStatement ___irEligibleStatementLocals___: Set new)
			ifTrue: [nil]
			ifFalse: [(FunctionDefAst new ___irRefusalIn___: aStatement locals: Set new)
				ifNil: [('shape:' , aStatement class name asString) asSymbol]]]]
		on: Error do: [:ex |
			(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
			ex return: #'invariant:predicateRaised']

]

{ #category : 'eligibility' }
ModuleBodySeam class >> irStatementClasses [
	"The statement kinds built through IR at module scope: P4.2's, the def
	statement (P4.3a), top level or in an if or a loop, and try -- except,
	except*, else, finally -- and with (P4.3b), and match and ``type X = ...''
	(P4.3c), and a class at the top of the body (P4.4b; one nested in an if,
	a loop, a try, a with or a match stays text, ___irRefusalInValue___:).
	``async with'' is not one: at module scope it is a SyntaxError, as in
	CPython (ModuleAst)."

	^ { AnnAssignAst. AssertAst. AssignAst. AsyncFunctionDefAst. AugAssignAst.
		ClassDefAst. DeleteAst. ExprAst. ForAst. FunctionDefAst. GlobalAst. IfAst.
		ImportAst. ImportFromAst. MatchAst. PassAst. RaiseAst. TryAst.
		TypeAliasAst. WhileAst. WithAst }

]

{ #category : 'naming' }
ModuleBodySeam class >> isHelperSelector: aSelectorOrNil [
	"Is this a statement helper's selector, ``___irModStmt_<offset>___''?"

	| s |
	aSelectorOrNil isNil ifTrue: [^ false].
	s := aSelectorOrNil asString.
	^ (s beginsWith: self helperPrefix)
		and: [(s endsWith: '___') and: [s size > (self helperPrefix size + 3)]]

]

{ #category : 'budget' }
ModuleBodySeam class >> limitsForce: anArrayOrNil [
	"A TEST SEAM: { maxWords. maxSteps. maxStrings. packChars. packStatements.
	irPackFactor } for this session, each nil for its default (a shorter Array
	leaves the rest at theirs); nil forgets them.  A test sets small limits to
	make an ordinary fixture split over budget."

	| limits |
	anArrayOrNil isNil ifTrue: [
		^ SessionTemps current removeKey: #'GrailModuleSeamLimits' ifAbsent: []].
	limits := Array new: 6.
	anArrayOrNil doWithIndex: [:each :i | limits at: i put: each].
	SessionTemps current at: #'GrailModuleSeamLimits' put: limits

]

{ #category : 'budget' }
ModuleBodySeam class >> maxSteps [
	"Step points per generated method.  P0.7's frame loss came between 3,727 and
	4,000-odd steps on its code-shaped body; half of that leaves room."

	^ self ___limit: 2 default: 2000

]

{ #category : 'budget' }
ModuleBodySeam class >> maxStrings [
	"String literals per literal frame: half of IR's hard 8,192 (P0.7)."

	^ self ___limit: 3 default: 4000

]

{ #category : 'budget' }
ModuleBodySeam class >> maxWords [
	"Words (basicSize) per generated method: P0.7 lost the frame past about 12k."

	^ self ___limit: 1 default: 8000

]

{ #category : 'instance creation' }
ModuleBodySeam class >> module: aModuleAst class: aModuleClass [
	^ self new setModule: aModuleAst class: aModuleClass

]

{ #category : 'budget' }
ModuleBodySeam class >> packChars [
	"How much generated text a group is first PACKED to, before the budget is
	checked on the method it compiles to.  Only a first guess: the check on the
	generated method is what holds the limit, and a group over it is split."

	^ self ___limit: 4 default: 32000

]

{ #category : 'budget' }
ModuleBodySeam class >> packStatements [
	^ self ___limit: 5 default: 400

]

{ #category : 'budget' }
ModuleBodySeam class >> withinBudget: aMethod [
	| b |
	b := self budgetOf: aMethod.
	^ (b at: 1) <= self maxWords
		and: [(b at: 2) <= self maxSteps
		and: [(b at: 3) <= self maxStrings]]

]

{ #category : 'budget' }
ModuleBodySeam class >> withinBudgetWithBlocks: aMethod [
	"withinBudget: for aMethod with its blocks (budgetWithBlocksOf:): every
	single GsNMethod among them, and their shared literal frame."

	| b |
	b := self budgetWithBlocksOf: aMethod.
	^ (b at: 1) <= self maxWords
		and: [(b at: 2) <= self maxSteps
		and: [(b at: 3) <= self maxStrings]]

]

{ #category : 'private' }
ModuleBodySeam >> ___annotateRefusal___ [
	"Why the module's annotate store cannot be built through IR, as a census
	row's tail, or nil when it can (___buildAnnotateIR:).  Asked in the module
	body's emit context.  The PEP 563 dict evaluates nothing; a PEP 649
	annotate function holds each annotation's expression, judged at module
	scope as a statement's value is (___irRefusalInValue___:, then the
	expression's own IR predicate with no locals).  Guarded: eligibility never
	raises."

	CallAst futureAnnotations ifTrue: [^ nil].
	^ [moduleAst ___scopeAnnotations___ do: [:each |
			| expr |
			expr := each annotation.
			(self class ___irRefusalInValue___: expr) ifNotNil: [:r | ^ r].
			((expr isKindOf: ConstantAst) or: [expr ___irEligibleValueLocals___: Set new])
				ifFalse: [^ ('shape:' , expr class name asString) asSymbol]].
		nil]
			on: Error do: [:ex |
				(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
				ex return: #'invariant:predicateRaised']

]

{ #category : 'private' }
ModuleBodySeam >> ___blankBodyOf: aStatement in: aSlice from: aBegin [
	"aSlice is the module source from offset aBegin on.  When aStatement is a
	top-level def whose body lies in aSlice, overwrite that body's characters
	with spaces, keeping its line breaks: the offsets and line numbers of
	everything after it are unchanged, and the body's lines are blank.

	The same for the body of every class NESTED in aStatement -- in an if, a
	try, a with, a loop or a match case (P4.4c): built through IR, that body
	is its class helper's, a method of its own with its own slice, and the
	statement holds only the class's header, as for a class at the top of
	the body.

	A PEP 695 scope def ENDS at the keyword of the class or def it builds
	(its own last statements are synthesised there), so the body runs to the
	latest end beneath it (___latestEndIn:), not to the def's own end."

	self ___blankFrom: (self ___bodyStartOf: aStatement)
		to: ((self class ___latestEndIn: aStatement) ifNil: [aStatement endPosition])
		in: aSlice from: aBegin.
	(self class ___moduleClassesIn___: aStatement) do: [:each |
		each == aStatement ifFalse: [
			self ___blankFrom: (self ___bodyStartIn: each) to: each endPosition
				in: aSlice from: aBegin]]

]

{ #category : 'private' }
ModuleBodySeam >> ___blankFrom: aFirst to: aLast in: aSlice from: aBegin [
	"Overwrite the module source's characters aFirst..aLast, as they lie in
	aSlice (the module source from offset aBegin on), with spaces, keeping
	the line breaks.  Nothing when either end is unknown."

	| last |
	(aFirst isNil or: [aLast isNil]) ifTrue: [^ self].
	last := aLast - aBegin + 1 min: aSlice size.
	((aFirst - aBegin + 1) max: 1) to: last do: [:i |
		| c |
		c := aSlice at: i.
		(c == Character lf or: [c == Character cr]) ifFalse: [aSlice at: i put: Character space]]

]

{ #category : 'private' }
ModuleBodySeam >> ___bodyStartIn: aStatement [
	"The module offset where the body of aStatement, a def or a class
	wherever it is, begins, or nil when it has none of its own text
	(___bodyStartOf:)."

	| stmts |
	aStatement body isNil ifTrue: [^ nil].
	stmts := aStatement body body ifNil: [#()].
	stmts isEmpty ifTrue: [^ nil].
	"A def the parser SYNTHESISED -- a PEP 695 scope function -- has its own
	statements at its own offset (each token it adds is placed at the class
	or def it stands for), but the class or def it builds keeps the source's
	tokens: its body is that one's.  The scope's header and the class's or
	def's own header line stay, as a top-level class's do (P4.4e)."
	(CallAst ___isTypeParamScope___: aStatement) ifTrue: [
		^ (stmts reverse detect: [:each |
				(each isKindOf: ClassDefAst) or: [each isKindOf: FunctionDefAst]]
			ifNone: [nil]) ifNotNil: [:built | self ___bodyStartIn: built]].
	(stmts first beginPosition isNil
		or: [aStatement beginPosition isNil
		or: [stmts first beginPosition <= aStatement beginPosition]]) ifTrue: [^ nil].
	^ stmts first beginPosition

]

{ #category : 'private' }
ModuleBodySeam >> ___bodyStartOf: aStatement [
	"The module offset where a TOP-LEVEL def's or class's body begins, or nil
	for any other statement (a def nested in an if or a loop is a closure this
	helper builds, whose body is its own code).  A class's body is its IR
	helper's, a method of its own with its own slice (P4.4b): the statement
	holds only the header, as CPython's module code object does."

	(aStatement isKindOf: ClassDefAst)
		ifTrue: [aStatement isModuleLevelClassDef ifFalse: [^ nil]]
		ifFalse: [
			(aStatement isKindOf: FunctionDefAst) ifFalse: [^ nil].
			aStatement isModuleLevelDef ifFalse: [^ nil]].
	^ self ___bodyStartIn: aStatement

]

{ #category : 'private' }
ModuleBodySeam >> ___buildAnnotateIR: aSelector [
	"Build the module's annotate store -- its PEP 649 ``__annotate__'', or under
	``from __future__ import annotations'' its PEP 563 dict -- as ONE IR
	method, install it under aSelector in category 'Grail-Module Body', and
	answer it.  It runs first, before any statement, as the store ran at the
	head of the one big method.

	The store is written through ModuleAst >> ___emitModuleAnnotationsWith___:,
	the description the text is written from, on a module-scope IR emitter
	(ClassBuildIREmitter class >> forModuleOn:), as a class body's annotate
	function is built through IR (ClassDefAst): each annotation's expression
	by its own IR emitter, its names read as a module statement's are.

	The attached Python is the module source from the first annotation to the
	last with everything outside the annotations blanked, line breaks kept:
	the position map records each expression where it is in the file, so a
	traceback from the annotate function reads its line, and the helper
	answers no line that belongs to a statement."

	| b src spans begin end line slice cursor path meth |
	(SessionTemps current at: #'GrailModuleSeamFailIR' otherwise: false) == true
		ifTrue: [Error signal: 'ModuleBodySeam failIRBuildsForce: a forced IR build failure'].
	src := moduleAst source.
	spans := OrderedCollection new.
	moduleAst ___scopeAnnotations___ do: [:each |
		| expr |
		expr := each annotation.
		(expr beginPosition notNil and: [expr endPosition notNil and: [expr beginLine notNil]])
			ifTrue: [spans add: { expr beginPosition. expr endPosition min: src size. expr beginLine }]].
	spans := spans asSortedCollection: [:x :y | (x at: 1) <= (y at: 1)].
	spans isEmpty
		ifTrue: [begin := 1. end := 0. line := 1]
		ifFalse: [
			begin := spans first at: 1.
			line := spans first at: 3.
			end := spans inject: 0 into: [:acc :each | acc max: (each at: 2)]].
	slice := src copyFrom: begin to: end.
	cursor := begin.
	spans do: [:each |
		(each at: 1) > cursor ifTrue: [
			self ___blankFrom: cursor to: (each at: 1) - 1 in: slice from: begin].
		cursor := cursor max: (each at: 2) + 1].
	(slice isEmpty or: [slice last ~~ Character lf]) ifTrue: [slice lf].
	path := moduleAst path ifNil: [AbstractNode ___sourceFilename___].
	slice add: '# line '; add: line asString; add: ' file '; add: path asString; lf.
	b := PyMethodIRBuilder class: moduleClass selector: aSelector asSymbol env: 1.
	b sourceString: slice fileName: AbstractNode ___sourceFilename___ line: line.
	b sourceBase: begin.
	moduleAst ___withSeamContextDo: [
		moduleAst ___emitModuleAnnotationsWith___: (ClassBuildIREmitter forModuleOn: b)].
	b add: (b return: b selfNode).
	meth := b install.
	[moduleClass addCategory: 'Grail-Module Body' environmentId: 1]
		on: Error do: [:ex | ex return: nil].
	moduleClass moveMethod: aSelector asSymbol toCategory: 'Grail-Module Body' environmentId: 1.
	traceIR == true ifTrue: [
		irSnapshots add: aSelector -> ('built through IR from ' , slice)].
	^ meth

]

{ #category : 'private' }
ModuleBodySeam >> ___buildIR: aSelector from: firstStmt to: lastStmt [
	"Build statements firstStmt..lastStmt as ONE IR method, install it under
	aSelector in category 'Grail-Module Body', and answer it.

	The method is built as an IR def is (FunctionDefAst >>
	___irMethodBodyCoreOn___:install:): the module source from the first
	statement's first character to the last one's last, verbatim, with the
	``# line <n> file <path>'' trailer the readers of an IR method's slice
	expect, rebased at the first statement's offset, so the position map
	records each node's absolute line and a traceback or f_lineno reads it as
	it reads a def's.  The statements' own emitters do the rest: at module
	scope a name is no local of the builder's, so every load and store goes to
	the module instance, as the text's do."

	| b stmts src begin end slice path meth line |
	(SessionTemps current at: #'GrailModuleSeamFailIR' otherwise: false) == true
		ifTrue: [Error signal: 'ModuleBodySeam failIRBuildsForce: a forced IR build failure'].
	stmts := (firstStmt to: lastStmt) collect: [:k | (chunks at: k + 1) at: 1].
	src := moduleAst source.
	begin := stmts first beginPosition.
	end := (stmts last endPosition ifNil: [src size]) min: src size.
	"The statements the parser synthesises for a PEP 695 class all END at its
	``class'' keyword -- the del last, so a group ending with it stops at the
	keyword -- and so does a compound statement whose last statement is one,
	while the class goes on past it.  The slice reaches the latest end in the
	group, so the helper's Python holds the class's header line and every line
	its code has positions for; a body is blanked or cut off below."
	stmts do: [:each |
		(self class ___latestEndIn: each) ifNotNil: [:p | end := end max: (p min: src size)]].
	"A TOP-LEVEL DEF'S BODY IS NOT THIS METHOD'S (P4.3a): it is the module
	class's method, which carries it already.  Attached here, its lines would
	be this helper's positions (BaseException class >> pythonPositionsForMethod:
	answers every non-blank line of an IR method's slice) -- the module body
	answering positions that belong to its functions, which #1137 removed --
	and every module would carry its functions' source twice.  So a group
	ENDING in a def stops before the body, and a def inside the group keeps
	its body's offsets and line breaks but no text (___blankBodyOf:in:from:)."
	(self ___bodyStartOf: stmts last) ifNotNil: [:p | end := (p - 1) min: end].
	"A generic def's synthesised ``f = deco(___generic_parameters_of_f___())''
	starts at the def, and its decorator, which it calls, BEFORE it: the slice
	has to reach back to the decorator, or the call's offset falls outside it
	and its frame reads the wrong line.  Only a group that starts with such a
	statement needs it -- a split can make one."
	line := stmts first beginLine.
	stmts do: [:each |
		(self class ___earliestNodeIn: each) ifNotNil: [:n |
			n beginPosition < begin ifTrue: [begin := n beginPosition. line := n beginLine]]].
	b := PyMethodIRBuilder class: moduleClass selector: aSelector asSymbol env: 1.
	slice := src copyFrom: begin to: end.
	stmts do: [:each | self ___blankBodyOf: each in: slice from: begin].
	slice last == Character lf ifFalse: [slice lf].
	path := moduleAst path ifNil: [AbstractNode ___sourceFilename___].
	slice add: '# line '; add: line asString; add: ' file '; add: path asString; lf.
	b sourceString: slice fileName: AbstractNode ___sourceFilename___ line: line.
	b sourceBase: begin.
	moduleAst ___withSeamContextDo: [
		stmts do: [:each | each ___emitIRStatementOn___: b]].
	b add: (b return: b selfNode).
	meth := b install.
	[moduleClass addCategory: 'Grail-Module Body' environmentId: 1]
		on: Error do: [:ex | ex return: nil].
	moduleClass moveMethod: aSelector asSymbol toCategory: 'Grail-Module Body' environmentId: 1.
	traceIR == true ifTrue: [
		irSnapshots add: aSelector -> ('built through IR from ' , slice)].
	^ meth

]

{ #category : 'private' }
ModuleBodySeam >> ___chunkIndicesFrom: firstStmt to: lastStmt [
	"Chunk indices for statements firstStmt..lastStmt (1-based); 0..0 is the
	annotate store alone.  Chunk 1, the annotate store, rides with the FIRST
	statement when that is text: it has to run before the body, as it did at
	the head of the one big method.  When the first statement is built through
	IR the store has a helper of its own, first (plan): through IR, or as text
	from this chunk when it cannot be (___installAnnotateIR)."

	firstStmt = 0 ifTrue: [^ #(1)].
	^ ((firstStmt = 1 and: [annotateAlone ~~ true]) ifTrue: [1] ifFalse: [firstStmt + 1])
		to: lastStmt + 1

]

{ #category : 'private' }
ModuleBodySeam >> ___classOverBudget: firstStmt to: lastStmt [
	"Is the IR helper of a class among statements firstStmt..lastStmt over
	budget?  A class statement's build is not in the group's method but in a
	method of its own on the module class (P4.4b), which no group measures,
	and most of it is in blocks, which budgetOf: of a home method does not
	see; so it is measured here with its blocks (budgetWithBlocksOf:).  It
	cannot be split: like any statement over budget it is kept and counted.
	A class nested in a statement (P4.4c) has a helper of its own as well."

	firstStmt < 1 ifTrue: [^ false].
	^ (firstStmt to: lastStmt) anySatisfy: [:k |
		(self class ___moduleClassesIn___: ((chunks at: k + 1) at: 1)) anySatisfy: [:cls |
			| meth |
			meth := moduleClass
				compiledMethodAt: cls ___irModuleHelperSelector___
				environmentId: 1
				otherwise: nil.
			meth notNil and: [(self class withinBudgetWithBlocks: meth) not]]]

]

{ #category : 'private' }
ModuleBodySeam >> ___compile: aSelector from: firstStmt to: lastStmt [
	"Compile the TEXT helper for statements firstStmt..lastStmt under aSelector
	and answer { source. method }."

	| src meth |
	src := self sourceFor: aSelector from: firstStmt to: lastStmt.
	importlib ___irCensusOn___ ifTrue: [
		importlib ___irCensusText: src kind: 'moduleBody'].
	[moduleClass compileMethod: src
		dictionaries: importlib ___grailCompileSymbolList___
		category: 'Grail-Module Body'
		environmentId: 1]
			on: CompileWarning do: [:ex | ex resume].
	meth := moduleClass compiledMethodAt: aSelector environmentId: 1 otherwise: nil.
	meth isNil ifTrue: [
		Error signal: 'module statement helper did not compile: ' , aSelector asString].
	traceIR == true ifTrue: [
		irSnapshots add: aSelector -> (System __sessionStateAt: 19) printString].
	"The frame-size guard, for a text helper (P4.6d); an IR one is checked
	where it is generated, PyMethodIRBuilder >> generatedMethod.  A
	module-body statement over the limit is only counted, never raised
	(importlib ___frameLimitExceeded___:kind:label:)."
	importlib ___checkFrameLimitOf___: meth kind: 'moduleBody' label: [
		| line |
		line := firstStmt >= 1
			ifTrue: [[((chunks at: firstStmt + 1) at: 1) beginLine] on: Error do: [:ex | ex return: nil]]
			ifFalse: [nil].
		'module statements ('
			, (moduleAst path ifNil: [AbstractNode ___sourceFilename___]) asString
			, (line isNil ifTrue: [''] ifFalse: [', line ' , line printString]) , ')'].
	^ { src. meth }

]

{ #category : 'private' }
ModuleBodySeam >> ___emitAnnotateText [
	"Write the annotate store, which the first emit left to IR (annotateIR), as
	text at the end of the stream -- its IR build failed, or the seam fell back
	to one text method -- and make chunk 1 its text, as ___emitTextFrom:to:
	does for a statement."

	| base late |
	annotateIR == true ifFalse: [^ self].
	annotateIR := false.
	base := text size.
	moduleAst ___withSeamContextDo: [
		| start mapStart |
		start := stream position.
		mapStart := stream positionMapSize.
		moduleAst ___emitModuleAnnotationsOn___: stream.
		chunks at: 1 put: { nil. start + base. stream position + base.
			mapStart. stream positionMapSize. base }].
	late := stream contents.
	late isEmpty ifFalse: [text := text , late]

]

{ #category : 'private' }
ModuleBodySeam >> ___emitTextFrom: firstStmt to: lastStmt [
	"Write statements firstStmt..lastStmt, which were left to IR, as text at
	the end of the stream, in order, and make them text statements: an IR
	build that failed, or the one text method a failed seam falls back to."

	| base late |
	base := text size.
	moduleAst ___withSeamContextDo: [
		firstStmt to: lastStmt do: [:k |
			| stmt c |
			stmt := (chunks at: k + 1) at: 1.
			(irStatements includes: stmt) ifTrue: [
				c := moduleAst ___emitSeamStatement___: stmt on: stream.
				chunks at: k + 1 put: { c at: 1. (c at: 2) + base. (c at: 3) + base.
					c at: 4. c at: 5. base }.
				irStatements remove: stmt]]].
	"AppendStream >> contents answers the collection WITHOUT copying and starts
	the stream on a new, empty one, so what this wrote begins at position 0 of
	it -- text and map offsets alike.  The text is appended to what the first
	emit answered, and each chunk carries the BIAS its map entries need
	(sourceFor:chunks:)."
	late := stream contents.
	late isEmpty ifFalse: [text := text , late]

]

{ #category : 'private' }
ModuleBodySeam >> ___holdsClass: firstStmt to: lastStmt [
	"Is one of statements firstStmt..lastStmt (1-based) a class, or a
	statement holding one at module scope (P4.4c: in an if, a try, a with, a
	loop or a match case)?"

	firstStmt < 1 ifTrue: [^ false].
	^ (firstStmt to: lastStmt) anySatisfy: [:k |
		(self class ___moduleClassesIn___: ((chunks at: k + 1) at: 1)) notEmpty]

]

{ #category : 'private' }
ModuleBodySeam >> ___install: firstStmt to: lastStmt [
	"Compile one group, and split it in half while the method it compiles to is
	over budget.  The first half reuses the group's selector, so the over-budget
	method is replaced rather than left behind.  A group of IR statements is
	built through IR (___installIR:to:)."

	| sel pair mid |
	(firstStmt > 0 and: [self ___isIR: firstStmt]) ifTrue: [
		^ self ___installIR: firstStmt to: lastStmt].
	(firstStmt = 0 and: [annotateIR == true]) ifTrue: [
		^ self ___installAnnotateIR].
	sel := self selectorForStatement: firstStmt.
	pair := self ___compile: sel from: firstStmt to: lastStmt.
	(self class withinBudget: (pair at: 2)) ifFalse: [
		firstStmt < lastStmt ifTrue: [
			splits := splits + 1.
			mid := firstStmt + ((lastStmt - firstStmt + 1) // 2) - 1.
			self ___install: firstStmt to: mid.
			^ self ___install: mid + 1 to: lastStmt].
		overBudget := overBudget + 1].
	helpers add: { sel. pair at: 1. pair at: 2. firstStmt. lastStmt. #text }

]

{ #category : 'private' }
ModuleBodySeam >> ___installAnnotateIR [
	"___install:to: for the annotate store's own group, { 0. 0 }, built through
	IR (___buildAnnotateIR:).  A build that raises is a FALLBACK, as a
	statement group's is (___installIR:to:): the store is written as text and
	compiled as a text helper, counted, and in strict mode the error goes on
	to the seam's own handler, which raises.  It cannot be split; over budget
	it is kept and counted, as one statement is."

	| sel meth |
	sel := self selectorForStatement: 0.
	meth := [self ___buildAnnotateIR: sel]
		on: Error do: [:ex |
			(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
			importlib ___irStrict___ ifTrue: [ex pass].
			irFallbacks := irFallbacks + 1.
			importlib ___irNoteModuleStatementsFallback___: moduleClass name error: ex.
			ex return: nil].
	meth isNil ifTrue: [
		self ___emitAnnotateText.
		^ self ___install: 0 to: 0].
	(self class withinBudgetWithBlocks: meth) ifFalse: [overBudget := overBudget + 1].
	helpers add: { sel. nil. meth. 0. 0. #ir }

]

{ #category : 'private' }
ModuleBodySeam >> ___installIR: firstStmt to: lastStmt [
	"___install:to: for a group of IR statements: build it, and split it in
	half while the generated method is over budget.  A build that raises is a
	FALLBACK for the group alone: its statements are written as text and
	compiled as a text helper, counted (importlib >>
	___irNoteModuleStatementsFallback___:error:), and in strict mode the error
	goes on to the seam's own handler, which raises."

	| sel meth mid |
	sel := self selectorForStatement: firstStmt.
	meth := [self ___buildIR: sel from: firstStmt to: lastStmt]
		on: Error do: [:ex |
			(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
			importlib ___irStrict___ ifTrue: [ex pass].
			"A CLASS statement's failure is the whole seam's (P4.4b): its build
			has registered its defs and filed its helper, and writing it as text
			here would emit it a second time beside them.  The seam's handler
			compiles the one text method instead, a counted fallback too."
			(self ___holdsClass: firstStmt to: lastStmt) ifTrue: [ex pass].
			irFallbacks := irFallbacks + 1.
			importlib ___irNoteModuleStatementsFallback___: moduleClass name error: ex.
			ex return: nil].
	meth isNil ifTrue: [
		self ___emitTextFrom: firstStmt to: lastStmt.
		^ self ___install: firstStmt to: lastStmt].
	(self class withinBudget: meth) ifFalse: [
		firstStmt < lastStmt ifTrue: [
			splits := splits + 1.
			mid := firstStmt + ((lastStmt - firstStmt + 1) // 2) - 1.
			self ___installIR: firstStmt to: mid.
			^ self ___installIR: mid + 1 to: lastStmt].
		overBudget := overBudget + 1].
	(self ___classOverBudget: firstStmt to: lastStmt) ifTrue: [
		overBudget := overBudget + 1].
	helpers add: { sel. nil. meth. firstStmt. lastStmt. #ir }

]

{ #category : 'private' }
ModuleBodySeam >> ___isIR: k [
	"Is statement k (1-based) built through IR?"

	^ irStatements includes: ((chunks at: k + 1) at: 1)

]

{ #category : 'private' }
ModuleBodySeam >> ___temps: aString mentions: aTemp [
	"Does aString use the helper temp aTemp (``___t_N'') -- as itself, not as the
	prefix of ``___t_N0''?"

	| i next |
	i := 1.
	[i := aString indexOfSubCollection: aTemp startingAt: i.
	 i > 0] whileTrue: [
		next := i + aTemp size.
		(next > aString size or: [(aString at: next) isDigit not]) ifTrue: [^ true].
		i := i + 1].
	^ false

]

{ #category : 'accessing' }
ModuleBodySeam >> annotateRefusal [
	"Why the annotate store stayed text although the first statement was built
	through IR (___annotateRefusal___), or nil."

	^ annotateRefusal

]

{ #category : 'building' }
ModuleBodySeam >> dispatcherSource [
	"The Smalltalk the IR ``initialize'' was built from, attached to it as its
	source: what a reader of the method sees, and the ``___pyFile___'' stamp
	BaseException class >> ___pythonFileForClassOf___: reads every def's file
	from."

	^ dispatcherSource

]

{ #category : 'building' }
ModuleBodySeam >> emit [
	"Judge every statement (irRefusalOf:), then write the TEXT ones once
	(ModuleAst >> ___emitSeamChunksOn___:skipping:).  The IR ones are built
	when their group is installed."

	| stmts |
	stmts := moduleAst body body.
	refusals := Array new: stmts size.
	irStatements := IdentitySet new.
	importlib ___irModuleStatementsEnabled___ ifTrue: [
		moduleAst ___withSeamContextDo: [
			stmts doWithIndex: [:each :k |
				| r |
				r := self class irRefusalOf: each.
				refusals at: k put: r.
				r isNil ifTrue: [irStatements add: each]]]].
	"The annotate store is built through IR when the first statement is: it
	is then a helper of its own, run first (plan), and otherwise it rides
	with that first text statement.  Only a module class's body stores one
	(ModuleAst >> ___emitModuleAnnotationsOn___:)."
	annotateIR := false.
	annotateRefusal := nil.
	(stmts notEmpty
		and: [(irStatements includes: stmts first)
		and: [moduleAst ___scopeAnnotations___ notEmpty
		and: [ModuleAst compilingDoitScope isNil
		and: [CallAst moduleClassBeingCompiled notNil]]]]) ifTrue: [
			moduleAst ___withSeamContextDo: [annotateRefusal := self ___annotateRefusal___].
			annotateIR := annotateRefusal isNil].
	stream := PrettyWriteStream on: Unicode7 new.
	stream markStartOfMethod.
	chunks := moduleAst ___emitSeamChunksOn___: stream skipping: irStatements
		annotations: annotateIR not.
	text := stream contents.
	moduleTemps := (moduleAst body variables ifNil: [#()])
		select: [:each | each beginsWith: '___t_'].
	moduleTemps := (moduleTemps asSortedCollection: [:a :b | a asString <= b asString]) asArray.
	^ self

]

{ #category : 'accessing' }
ModuleBodySeam >> helpers [
	"{ selector. source. method. firstStatement. lastStatement. kind } per
	helper, in the order ``initialize'' sends them.  kind is #text or #ir; an
	IR helper's source is nil (its method's attached source is its Python)."

	^ helpers

]

{ #category : 'building' }
ModuleBodySeam >> installDispatcher [
	"Build ``initialize'' through IR: the seam's marker temp, the ``___pyFile___''
	stamp, a send per helper in order, ``^ self''.  No position map and no
	Python line, by design -- the helpers are the frame (see the class comment)."

	| b seamLeaf fileLeaf file src lf marks |
	file := AbstractNode ___sourceFilename___.
	lf := String with: Character lf.
	src := PrettyWriteStream on: Unicode7 new.
	src nextPutAll: 'initialize'; nextPutAll: lf;
		nextPutAll: '	"The module body''s statement seam (ModuleBodySeam): built through IR."'; nextPutAll: lf;
		nextPutAll: '	| ___grailModuleSeam___ ___pyFile___ |'; nextPutAll: lf;
		nextPutAll: '	___grailModuleSeam___ := true.'; nextPutAll: lf;
		nextPutAll: '	___pyFile___ := '.
	AbstractNode emitSourceFilenameLiteralOn: src.
	src nextPut: $.; nextPutAll: lf.
	b := PyMethodIRBuilder class: moduleClass selector: #initialize env: 1.
	seamLeaf := b tempNamed: #'___grailModuleSeam___'.
	b add: (b assign: seamLeaf from: b trueLit).
	fileLeaf := b tempNamed: #'___pyFile___'.
	b add: (b assign: fileLeaf from: (b obj: file)).
	"No top-level def name is bound before its def statement runs (#2166):
	module >> ___markDefsUnbound___:, ModuleAst >> ___emitUnboundDefMarksOn___:."
	marks := moduleAst ___unboundDefMarkNames___.
	marks isEmpty ifFalse: [
		src nextPut: Character tab.
		moduleAst ___emitUnboundDefMarksOn___: src.
		b add: (b send: #'___markDefsUnbound___:' to: b selfNode
			with: { b obj: (marks collect: [:each | each asSymbol]) immediateInvariant }
			env: 0).
		marks := moduleAst ___reboundDefNames___.
		marks isEmpty ifFalse: [
			b add: (b send: #'___divertReboundDefs___:' to: b selfNode
				with: { b obj: (marks collect: [:each | each asSymbol]) immediateInvariant }
				env: 0)]].
	helpers do: [:h |
		src nextPutAll: '	self '; nextPutAll: (h at: 1); nextPut: $.; nextPutAll: lf.
		b add: (b send: (h at: 1) asSymbol to: b selfNode with: #())].
	src nextPutAll: '	^ self'; nextPutAll: lf.
	b add: (b return: b selfNode).
	dispatcherSource := src contents.
	b sourceString: dispatcherSource fileName: file line: 1.
	b install.
	[moduleClass addCategory: 'Grail-Module Body' environmentId: 1]
		on: Error do: [:ex | ex return: nil].
	moduleClass moveMethod: #initialize toCategory: 'Grail-Module Body' environmentId: 1.
	^ self

]

{ #category : 'building' }
ModuleBodySeam >> installHelpers [
	"Pack the statements into groups, then compile or build each under the
	budget."

	self plan do: [:range | self ___install: (range at: 1) to: (range at: 2)].
	^ self

]

{ #category : 'accessing' }
ModuleBodySeam >> irFallbacks [
	"How many IR groups failed to build and were compiled as text instead."

	^ irFallbacks

]

{ #category : 'accessing' }
ModuleBodySeam >> irSnapshots [
	"selector -> the compiled IR of that helper, when traceIR: was set."

	^ irSnapshots

]

{ #category : 'accessing' }
ModuleBodySeam >> moduleStatements [
	"The module body's statements, in order: statement k is chunk k + 1."

	^ moduleAst body body

]

{ #category : 'building' }
ModuleBodySeam >> monolithicSource [
	"The whole body as ONE text ``initialize'', from the same emit -- what a
	failed seam falls back to, so a text statement is never emitted twice.  The
	statements left to IR are written as text first, at the end of the stream,
	and the method takes every statement's text in source order."

	self ___emitAnnotateText.
	chunks size <= 1 ifTrue: [^ self sourceFor: 'initialize' chunks: (1 to: chunks size)].
	self ___emitTextFrom: 1 to: chunks size - 1.
	^ self sourceFor: 'initialize' chunks: (1 to: chunks size)

]

{ #category : 'accessing' }
ModuleBodySeam >> overBudget [
	^ overBudget

]

{ #category : 'building' }
ModuleBodySeam >> plan [
	"The first grouping, as { firstStatement. lastStatement } pairs: every class
	statement alone, and every IR statement holding a class (P4.4c); the other statements in runs of ONE kind -- built through
	IR, or text -- packed under packChars of generated text and packStatements
	statements (an IR statement counted as irPackFactor characters per
	character of its Python).  The budget check in ___install:to: is what holds
	the limit; this only keeps the number of rebuilds low.

	When the first statement is built through IR and the module stores an
	annotate function or an annotations dict before its body (chunk 1), that
	store is a helper of its own, first: { 0. 0 } -- built through IR
	(___buildAnnotateIR:), or text when its annotations refuse
	(___annotateRefusal___) or its build fails."

	| groups n start size count kind flush anno |
	groups := OrderedCollection new.
	n := chunks size - 1.
	anno := chunks at: 1.
	annotateAlone := n >= 1 and: [(self ___isIR: 1)
		and: [annotateIR == true or: [(anno at: 3) > (anno at: 2)]]].
	annotateAlone ifTrue: [groups add: #(0 0)].
	start := nil.
	size := 0.
	count := 0.
	kind := nil.
	flush := [:last |
		start notNil ifTrue: [groups add: { start. last }].
		start := nil. size := 0. count := 0. kind := nil].
	1 to: n do: [:k |
		| chunk stmt len thisKind |
		chunk := chunks at: k + 1.
		stmt := chunk at: 1.
		(self ___isIR: k)
			ifTrue: [
				thisKind := #ir.
				len := (stmt endPosition - stmt beginPosition + 1) * self class irPackFactor]
			ifFalse: [
				thisKind := #text.
				len := (chunk at: 3) - (chunk at: 2)].
		"Alone in its group (decision D6): a class, and a statement built
		through IR that holds one (P4.4c).  Its build files the class helper
		and registers its defs, so it must never be in a group a split
		rebuilds."
		((stmt isKindOf: ClassDefAst)
			or: [thisKind == #ir and: [(self class ___moduleClassesIn___: stmt) notEmpty]])
			ifTrue: [
				flush value: k - 1.
				groups add: { k. k }]
			ifFalse: [
				(start notNil and: [thisKind ~~ kind
					or: [size + len > self class packChars
					or: [count >= self class packStatements]]])
						ifTrue: [flush value: k - 1].
				start isNil ifTrue: [start := k. kind := thisKind].
				size := size + len.
				count := count + 1]].
	flush value: n.
	^ groups

]

{ #category : 'accessing' }
ModuleBodySeam >> refusals [
	"Per statement, in order: nil when it was judged buildable through IR, else
	why not (ModuleBodySeam class >> irRefusalOf:).  nil throughout when the
	module statements are not built through IR at all."

	^ refusals

]

{ #category : 'building' }
ModuleBodySeam >> removeHelpers [
	"Remove every helper this build compiled: a seam that failed after its emit
	leaves the class as it found it, and importlib compiles the one text method
	(monolithicSource) instead."

	helpers isNil ifTrue: [^ self].
	helpers do: [:h |
		[moduleClass @env1:___removeSelector: (h at: 1) asSymbol environmentId: 1]
			on: Error do: [:ex | ex return: nil]].
	^ self

]

{ #category : 'naming' }
ModuleBodySeam >> selectorForStatement: k [
	"``___irModStmt_<offset>___'', the offset being statement k's position in the
	module source -- unique within the module, and stable for a statement no
	edit moved, so an unchanged module rebuilds the same selectors.  k = 0 is
	the annotate store's own helper, ``___irModStmt_0___'': no statement
	starts before the first character."

	| stmt pos sel |
	k = 0 ifTrue: [^ self class helperPrefix , '0___'].
	stmt := (chunks at: k + 1) at: 1.
	pos := [stmt beginPosition] on: Error do: [:ex | ex return: nil].
	pos isNil ifTrue: [pos := 'n' , k printString].
	sel := self class helperPrefix , pos asString , '___'.
	"Statements the parser SYNTHESISES share their statement's offset: a PEP 695
	``class C[T]'' is a def, an assignment and a del, all at the class's.  When
	two of them start helpers -- an IR one after a text one (P4.2), or the two
	halves of a split group -- the later one is told apart by its index, or it
	would replace the earlier helper and the dispatcher would run it twice.
	The first half of a split is not yet a helper when the second is named, so
	it keeps the plain selector it replaces."
	(helpers anySatisfy: [:h | (h at: 1) = sel]) ifTrue: [
		sel := self class helperPrefix , pos asString , '_' , k printString , '___'].
	^ sel

]

{ #category : 'initialization' }
ModuleBodySeam >> setModule: aModuleAst class: aModuleClass [
	moduleAst := aModuleAst.
	moduleClass := aModuleClass.
	helpers := OrderedCollection new.
	splits := 0.
	overBudget := 0.
	irFallbacks := 0.
	irSnapshots := OrderedCollection new.
	irStatements := IdentitySet new.
	^ self

]

{ #category : 'building' }
ModuleBodySeam >> sourceFor: aSelector chunks: someIndices [
	"The text method for the chunks at someIndices, in that order: the header
	the one big ``initialize'' had -- selector, ``<grailPython>'', the temps,
	the ``___pyFile___'' stamp -- then the chunks' text, then their position map
	moved to this method's offsets.  The temps are ``___curPos___'',
	``___pyFile___'' and the module's helper temps (``___t_N'') the text
	mentions.

	Chunks next to each other in the stream are one piece, so a group whose
	statements were all written in the first emit is ONE slice and one map
	range, as in P4.1; a statement written later (___emitTextFrom:to:) is a
	piece of its own, with its own shift: its chunk's sixth element is the bias
	its map entries need, since they count from where the later write began."

	| runs body hdr lf temps segments acc |
	runs := OrderedCollection new.
	someIndices do: [:i |
		| c bias |
		c := chunks at: i.
		bias := c size >= 6 ifTrue: [c at: 6] ifFalse: [0].
		(runs notEmpty and: [(runs last at: 2) = (c at: 2) and: [(runs last at: 5) = bias]])
			ifTrue: [runs last at: 2 put: (c at: 3); at: 4 put: (c at: 5)]
			ifFalse: [runs add: { c at: 2. c at: 3. c at: 4. c at: 5. bias }]].
	body := nil.
	runs do: [:r |
		| piece |
		piece := text copyFrom: (r at: 1) + 1 to: (r at: 2).
		body := body isNil ifTrue: [piece] ifFalse: [body , piece]].
	body isNil ifTrue: [body := ''].
	lf := Character lf.
	temps := (moduleTemps select: [:t | self ___temps: body mentions: t]) asOrderedCollection.
	temps add: '___curPos___'; add: '___pyFile___'.
	hdr := PrettyWriteStream on: Unicode7 new.
	hdr nextPutAll: aSelector asString; nextPut: lf.
	moduleAst ___emitPythonPragmaOn___: hdr.
	hdr nextPut: $|.
	temps do: [:each | hdr space; nextPutAll: each].
	hdr nextPutAll: ' |'; nextPut: lf.
	hdr nextPutAll: '___pyFile___ := '.
	AbstractNode emitSourceFilenameLiteralOn: hdr.
	hdr nextPutAll: '.'; nextPut: lf.
	"The whole body as one text method (monolithicSource) starts as the
	dispatcher does: no top-level def bound before its statement (#2166)."
	aSelector asString = 'initialize' ifTrue: [moduleAst ___emitUnboundDefMarksOn___: hdr].
	hdr := hdr contents.
	segments := OrderedCollection new.
	acc := hdr size.
	runs do: [:r |
		segments add: { (r at: 3) + 1. r at: 4. acc - (r at: 1) + (r at: 5) }.
		acc := acc + ((r at: 2) - (r at: 1))].
	^ hdr , body , (stream mapCommentSegments: segments)

]

{ #category : 'building' }
ModuleBodySeam >> sourceFor: aSelector from: firstStmt to: lastStmt [
	"The text method for statements firstStmt..lastStmt (sourceFor:chunks:)."

	^ self sourceFor: aSelector chunks: (self ___chunkIndicesFrom: firstStmt to: lastStmt)

]

{ #category : 'accessing' }
ModuleBodySeam >> splits [
	^ splits

]

{ #category : 'accessing' }
ModuleBodySeam >> traceIR: aBoolean [
	traceIR := aBoolean

]

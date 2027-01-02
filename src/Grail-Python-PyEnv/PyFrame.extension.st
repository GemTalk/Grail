Extension { #name : 'PyFrame' }

{ #category : 'Grail-Tracebacks' }
PyFrame >> ___adoptSuspendedGenerator___ [
	"Make this a LIVE frame of its generator's suspended body, if it has one;
	answer whether it now is.

	gi_frame is a carrier built from what the generator knows -- its code and
	first line -- with no identity on any stack, so its f_locals answered {} for
	a generator parked inside its body (test_generators' test_frame_outlives_-
	generator).  The body is on the generator's own process, and the identity a
	live frame records -- process, level from the outer end, method -- can be
	read off it there; f_locals then re-reads that stack like any other live
	frame.  Recorded only while suspended: once it finishes there is nothing
	to read.

	BEFORE THE FIRST NEXT there is no body frame either, but there are
	variables: the ones the body block captured, which is where the generator
	function's arguments are (PyGeneratorBase >> ___unstartedLocals___).  The
	frame is live from then on -- ___liveLocalsNow___ asks the generator which
	of the two it is each time -- so the view made now keeps reading
	correctly once the body runs."

	| gen where locals |
	gen := self ___frameGenerator___.
	gen isNil ifTrue: [^ false].
	gen ___pyHasStarted___ ifFalse: [
		self @env0:dynamicInstVarAt: #'___liveLocals___' put: gen ___unstartedLocals___.
		^ true].
	where := gen ___suspendedBodyLevel___.
	where isNil ifTrue: [^ false].
	self @env0:dynamicInstVarAt: #'___liveProcess___' put: (where @env0:at: 1).
	self @env0:dynamicInstVarAt: #'___liveOuterLevel___' put: (where @env0:at: 2).
	self @env0:dynamicInstVarAt: #'___liveLevelMethod___' put: (where @env0:at: 3).
	self @env0:dynamicInstVarAt: #'___liveMethod___' put: (where @env0:at: 3).
	locals := self ___liveLocalsFromLevels___.
	self @env0:dynamicInstVarAt: #'___liveLocals___'
		put: (locals ifNil: [PyFrame @env0:___pyDictFrom___: Dictionary @env0:new]).
	^ true

]

{ #category : 'Grail-Tracebacks' }
PyFrame >> ___classBodyClassNamed___: aName [
	"The class whose body this class-body frame is running, or nil when it
	cannot be told.  Kept once found, so a later read does not have to find it
	again.

	The candidates are the classes whose body is running: every class body
	records itself in the binding record table (Object >>
	___classBodyOpenBindingRecord___), keyed by the class, and the one wanted
	has the frame's name.  The name alone is not enough.  A body that raises
	leaves its record behind (___classBodyCloseBindingRecord___), so an earlier
	``class K'' that failed is still a candidate when the next ``class K'' runs,
	and two bodies of one name can be running at once.  So the frame's own
	activation decides: the candidate held by one of its levels' variables
	(___liveLevelRun___), which reads every temp, including the one a
	method-local class is built in, which f_locals does not report.  When the
	levels cannot be read, a lone candidate is taken; otherwise nil, and the
	frame keeps the answer it had rather than guess."

	| kept table found run held |
	kept := [self @env0:dynamicInstVarAt: #'___classBodyClass___']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	kept isNil ifFalse: [^ kept].
	table := SessionTemps @env0:current @env0:at: #'GrailClassBodyBindings' otherwise: nil.
	table isNil ifTrue: [^ nil].
	found := OrderedCollection @env0:new.
	table @env0:keysDo: [:cls | | nm |
		nm := [cls __name__] @env0:on: Error do: [:e |
			(e @env0:isKindOf: AlmostOutOfStackError) ifTrue: [e @env0:pass].
			e @env0:return: nil].
		(nm ~~ nil and: [(nm @env0:asString @env0:= aName) == true])
			ifTrue: [found @env0:add: cls]].
	found @env0:isEmpty ifTrue: [^ nil].
	run := [self ___liveLevelRun___] @env0:on: Error do: [:e |
		(e @env0:isKindOf: AlmostOutOfStackError) ifTrue: [e @env0:pass].
		e @env0:return: nil].
	run isNil ifFalse: [
		"Layout: 10 is the receiver, 11.. the argument and temp values
		(PyFrame class >> ___tempsFromFrameContents___:)."
		held := IdentitySet @env0:new.
		run @env0:do: [:fc |
			11 @env0:to: fc @env0:size do: [:j | | v |
				v := fc @env0:at: j.
				v == nil ifFalse: [held @env0:add: v]]].
		found := found @env0:select: [:cls | held @env0:includes: cls]].
	(found @env0:size @env0:= 1) ifFalse: [^ nil].
	self @env0:dynamicInstVarAt: #'___classBodyClass___' put: (found @env0:at: 1).
	^ found @env0:at: 1

]

{ #category : 'Grail-Tracebacks' }
PyFrame >> ___classBodyNamespace___ [
	"f_locals for a CLASS BODY's frame (#2410), or nil when this is not one or
	its class cannot be found.

	On the IR arm a class body runs in a method of its own, the class's helper
	``___irClassDef_<n>_<C>___'', and its temps are not the body's names: those
	are bindings of the class being built.  CPython's f_locals there IS the
	class namespace, and so is what locals(), vars() and dir() read from the
	frame (builtins >> locals).  So the answer is the mapping the class body's
	own locals() answers (builtins >> ___classBodyLocals___:forClass:): the names
	the body has bound so far, in order, and writes through it bind the class.

	It has no compiled read of each name, as a locals() written in the body
	does, so each value is read off the class: the body's dynamic binding
	(Object >> ___classBodyDynamicRead___:), else the class's own attribute
	(Object >> ___classDict___).

	Rebuilt on every read while the body runs, as it grows; once the body has
	finished, the last answer is kept.  Only for the frame named for the class:
	a lambda in the body runs as a block of the same method and is a frame of
	its own."

	| meth name code cls order dict thunks answer |
	meth := [self @env0:dynamicInstVarAt: #'___liveMethod___']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	meth isNil ifTrue: [^ nil].
	name := BaseException @env0:___classBodyHelperClassNameFor___: meth @env0:selector.
	name isNil ifTrue: [^ nil].
	code := [self @env0:dynamicInstVarAt: #'f_code']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	code isNil ifTrue: [^ nil].
	(([code @env0:dynamicInstVarAt: #'co_name']
		@env0:on: AbstractException do: [:e | e @env0:return: nil]) @env0:= name) == true
			ifFalse: [^ nil].
	answer := [self @env0:dynamicInstVarAt: #'___classBodyLocals___']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	cls := self ___classBodyClassNamed___: name.
	cls isNil ifTrue: [^ answer].
	order := cls ___classBodyBindingOrder___.
	order isNil ifTrue: [^ answer].
	dict := nil.
	thunks := order @env0:collect: [:sym |
		{ sym. [(cls ___classBodyDynamicRead___: sym) ifNil: [
			dict isNil ifTrue: [
				dict := [cls ___classDict___] @env0:on: Error do: [:e |
					(e @env0:isKindOf: AlmostOutOfStackError) ifTrue: [e @env0:pass].
					e @env0:return: PyDict @env0:new]].
			dict @env0:at: sym @env0:asString otherwise: nil]] }].
	answer := ((Python @env0:at: #builtins) @env0:___instance___)
		___classBodyLocals___: thunks forClass: cls.
	self @env0:dynamicInstVarAt: #'___classBodyLocals___' put: answer.
	^ answer

]

{ #category : 'Grail-Tracebacks' }
PyFrame >> ___frameGenerator___ [
	"The generator this frame is the gi_frame of, while that generator is
	alive; nil otherwise.  Held weakly -- see PyGeneratorBase >> ___genFrame___."

	| ref |
	ref := [self @env0:dynamicInstVarAt: #'___generator___']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	ref isNil ifTrue: [^ nil].
	^ ref @env0:value

]

{ #category : 'Grail-Live Frames' }
PyFrame >> ___grailPositions___ [
	"(lineno, end_lineno, col_offset, end_col_offset) of the position this frame
	is at -- the call it is making -- as CPython's co_positions() answers for
	f_lasti, and what inspect's FrameInfo and Traceback records carry as
	``positions''.  All None where the frame cannot say: one no live walk built,
	or whose ip has no span.

	Derived only when asked, from the method and ip the walk recorded as having
	supplied the frame's line, so a sys._getframe that nobody asks for positions
	costs no span lookup.  ___liveSpanAt___ holds the ip alone when the method is
	the frame's own (___liveMethod___), and { method. ip } for a block's.  The span
	is used only when its line is the frame's, the agreement the traceback walk
	asks of a span before it trusts one: a wrong span would point at code that
	is not running, which is worse than no columns."

	| at meth ip line span |
	at := self @env0:dynamicInstVarAt: #'___liveSpanAt___'.
	(at @env0:isKindOf: Array)
		ifTrue: [
			meth := at @env0:at: 1.
			ip := at @env0:at: 2]
		ifFalse: [
			meth := self @env0:dynamicInstVarAt: #'___liveMethod___'.
			ip := at].
	line := self @env0:dynamicInstVarAt: #'f_lineno'.
	(meth == nil or: [ip == nil]) ifTrue: [^ tuple @env0:withAll: { None. None. None. None }].
	span := [BaseException @env0:___pythonSpanForMethod___: meth ip: ip]
		@env0:on: Error do: [:e |
			(e @env0:isKindOf: AlmostOutOfStackError) ifTrue: [e @env0:pass].
			e @env0:return: nil].
	(span == nil or: [((span @env0:at: 1) @env0:= line) not or: [(span @env0:at: 2) == nil]])
		ifTrue: [^ tuple @env0:withAll: { None. None. None. None }].
	^ tuple @env0:withAll: {
		span @env0:at: 1.
		(span @env0:at: 3) ifNil: [span @env0:at: 1].
		span @env0:at: 2.
		(span @env0:at: 4) ifNil: [None] }

]

{ #category : 'Grail-Private' }
PyFrame >> ___isReadOnlyField___: aString [
	"Is aString a field of a frame that Python code can only read?"

	^ #('f_back' 'f_builtins' 'f_code' 'f_generator' 'f_globals' 'f_lasti' 'f_locals')
		@env0:includesValue: aString

]

{ #category : 'Grail-Tracebacks' }
PyFrame >> ___liveLevelRun___ [
	"The _frameContentsAt: levels that make up this frame, read from a fresh
	sweep, innermost first; nil when its level cannot be found and confirmed.
	What ___liveLocalsFromLevels___ reads the locals from.

	The sweep is the same one BaseException class >> ___liveFrameChain___ takes
	for its locals, and it needs no raise -- ``GsProcess class >>
	_frameContentsAt:'' reads the running process directly.  What the chain walk
	adds is names, lines and ip arithmetic, none of which a locals re-read wants.

	FINDING THE FRAME: the distance from the OUTER end of the sweep, recorded when
	the frame was built, then CONFIRMED by the method running there.  The outer end
	does not move while a frame is alive, so the distance names the same level; the
	confirmation is what turns ``the frame returned'' into a nil rather than into
	some other frame's variables read under this frame's name.

	COLLECTING THE REST: one Python frame is often several Smalltalk ones -- a
	method plus the zero-argument blocks its body compiles into -- so the levels
	INSIDE the method's own are taken while they are still blocks belonging to it.
	A two-argument block ends the run: that is a nested def, a Python frame of its
	own, and its temps are not this frame's.  The same rule
	___liveFramePairsFrom___ accumulates by, applied to the one frame being asked
	about instead of to the whole stack.

	The list is handed over INNERMOST FIRST, which is the order
	___pyLocalsFromFrameContentsList___ resolves collisions in."

	| lvl levels mine home fc list i scanning owner |
	mine := [self @env0:dynamicInstVarAt: #'___liveLevelMethod___']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	mine isNil ifTrue: [^ nil].
	owner := [self @env0:dynamicInstVarAt: #'___liveProcess___']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	"The HOME is what the blocks of one Python frame share -- for a nested def,
	which is itself a block, that is the enclosing method and not the def."
	home := [mine @env0:homeMethod]
		@env0:on: Error do: [:e |
			(e @env0:isKindOf: AlmostOutOfStackError) ifTrue: [e @env0:pass].
			e @env0:return: nil].
	home isNil ifTrue: [home := mine].
	lvl := [self @env0:dynamicInstVarAt: #'___liveOuterLevel___']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	lvl isNil ifTrue: [^ nil].
	"ANOTHER PROCESS'S FRAME IS READ OFF THAT PROCESS.  A generator body's frame
	lives on the generator's process, which is suspended at a yield whenever
	anyone else is running -- so reading the RUNNING stack found nothing, and
	the frame fell back to the snapshot taken when it was built, before the body
	had bound anything since (test_generators' GeneratorDeallocTest).  A
	suspended process's levels are numbered from its own top, and the distance
	from the outer end means the same level either way."
	levels := [(owner isNil or: [owner == GsProcess @env0:_current])
			ifTrue: [PyFrame @env0:___liveFrameContentsByLevel___]
			ifFalse: [PyFrame @env0:___liveFrameContentsByLevelOf___: owner]]
		@env0:on: Error do: [:e |
			(e @env0:isKindOf: AlmostOutOfStackError) ifTrue: [e @env0:pass].
			e @env0:return: nil].
	levels isNil ifTrue: [^ nil].
	lvl := levels @env0:size @env0:- lvl.
	((lvl @env0:< 1) or: [lvl @env0:> levels @env0:size]) ifTrue: [^ nil].
	fc := levels @env0:atOrNil: lvl.
	fc isNil ifTrue: [^ nil].
	(fc @env0:atOrNil: 1) == mine ifFalse: [^ nil].
	list := OrderedCollection @env0:new.
	i := lvl @env0:- 1.
	scanning := true.
	[scanning and: [i @env0:>= 1]] @env0:whileTrue: [
		| each m env |
		each := levels @env0:atOrNil: i.
		m := each isNil ifTrue: [nil] ifFalse: [each @env0:atOrNil: 1].
		env := m isNil ifTrue: [0] ifFalse: [m @env0:environmentId].
		"AN ENV-0 LEVEL IS SKIPPED, NOT A STOP.  Generated Python is threaded with
		Smalltalk runtime frames -- ``on:do:'' around every statement's traceback
		push, ``value'' around a comprehension's source block -- so the levels of
		ONE Python frame are not contiguous: a doit's comprehension measured as
		block, on:do:, block, block, on:do:, block, doit.  Stopping at the first
		env-0 level found the method and none of its blocks, which is
		``inside-in -> False'' where the target is plainly in scope.
		___liveFramePairsFrom___ has the same property for the same reason -- it
		walks every triple and simply matches neither branch on an env-0 one."
		(env @env0:= 1) @env0:not
			ifTrue: [i := i @env0:- 1]
			ifFalse: [
				"An env-1 level ends the run unless it is a zero-argument block of this
				same home: a method with a selector is the next Python frame out of this
				one's way, and a two-argument block is a nested def with a frame of its
				own."
				((m @env0:selector isNil)
					and: [([m @env0:numArgs] @env0:on: Error do: [:e | e @env0:return: -1]) @env0:= 0
					and: [([m @env0:homeMethod] @env0:on: Error do: [:e | e @env0:return: nil]) == home]])
						ifTrue: [
							"addFirst:, so walking outward-to-inward leaves the innermost level
							at the front -- the order ___pyLocalsFromFrameContentsList___
							resolves collisions in."
							list @env0:addFirst: each.
							i := i @env0:- 1]
						ifFalse: [scanning := false]]].
	list @env0:addLast: fc.
	^ list

]

{ #category : 'Grail-Tracebacks' }
PyFrame >> ___liveLocalsAtOuterIndex___: anIndex [
	"This frame's locals off a FRESH walk of the stack, or nil when the frame
	cannot be found there.

	Walks in from the innermost frame of a new chain to the one anIndex hops from
	the OUTER end -- the end that does not move, since a later read is deeper and
	never shallower -- then insists that it is running the same method this frame
	recorded.  Without that check a returned frame would silently report whichever
	frame now occupies its position: the same misattribution
	BaseException class >> ___liveFrameContentsFor___ guards the level arithmetic
	against, and just as undetectable downstream.

	RE-WALKS rather than re-reading levels directly.  Locating this frame needs the
	rule that decides which Smalltalk frames make up one Python frame -- a method
	plus its zero-argument blocks, but a two-argument block is a nested def and a
	frame of its own -- and a second implementation of that rule would be a second
	thing to keep right.  The walk costs ~6 us on a ten-frame stack, paid only by a
	reader of f_locals: exactly the trade the eager attachment could not make,
	because sys._getframe cannot know whether the locals will be wanted and the
	attribute read can.

	Reads the found frame's snapshot slot DIRECTLY, not through its f_locals, so
	this cannot recurse."

	| chain depth f mine theirs |
	mine := [self @env0:dynamicInstVarAt: #'___liveMethod___']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	mine isNil ifTrue: [^ nil].
	chain := [BaseException @env0:___liveFrameChain___]
		@env0:on: Error do: [:e |
			(e @env0:isKindOf: AlmostOutOfStackError) ifTrue: [e @env0:pass].
			e @env0:return: nil].
	(chain isNil or: [chain == None]) ifTrue: [^ nil].
	depth := 0.
	f := chain.
	[(f isNil) not and: [(f == None) not]] whileTrue: [
		depth := depth @env0:+ 1.
		f := [f @env0:dynamicInstVarAt: #'f_back']
			@env0:on: AbstractException do: [:e | e @env0:return: nil]].
	(anIndex @env0:>= depth) ifTrue: [^ nil].
	f := chain.
	(depth @env0:- 1 @env0:- anIndex) @env0:timesRepeat: [
		f := [f @env0:dynamicInstVarAt: #'f_back']
			@env0:on: AbstractException do: [:e | e @env0:return: nil]].
	(f isNil or: [f == None]) ifTrue: [^ nil].
	theirs := [f @env0:dynamicInstVarAt: #'___liveMethod___']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	theirs == mine ifFalse: [^ nil].
	"AN EMPTY DICT, NOT NIL, when the frame is there and has nothing to report.
	The two answers mean opposite things to the caller -- nil is ``I could not
	find it, keep what you had'' and empty is ``it has no variables now'' -- and
	collapsing them is what made a comprehension's target survive the loop in
	exactly the frames that had no OTHER bound local: a module body, and a
	function whose first statement is the comprehension.  Both read True for
	``'a' in f_locals'' while a function with one earlier local read False, which
	is as arbitrary as it sounds and was the last thing wrong here."
	^ ([f @env0:dynamicInstVarAt: #'___liveLocals___']
		@env0:on: AbstractException do: [:e | e @env0:return: nil])
			ifNil: [PyFrame @env0:___pyDictFrom___: Dictionary @env0:new]

]

{ #category : 'Grail-Tracebacks' }
PyFrame >> ___liveLocalsFromLevels___ [
	"This frame's locals read straight out of a fresh _frameContentsAt: sweep, or
	nil when its level cannot be found and confirmed.  ___liveLevelRun___ finds
	the levels and says how."

	| list locals |
	list := self ___liveLevelRun___.
	list isNil ifTrue: [^ nil].
	"AN EMPTY DICT AND NOT NIL once the level is confirmed: the frame is on the
	stack and has nothing, which is a fact about it.  Nil here means only ``I
	could not find it'', and the caller reads the two differently -- see
	___liveLocalsAtOuterIndex___ for the case that made the distinction
	load-bearing."
	locals := (PyFrame @env0:___pyLocalsFromFrameContentsList___: list @env0:asArray)
		ifNil: [PyFrame @env0:___pyDictFrom___: Dictionary @env0:new].
	^ PyFrame @env0:___addGeneratorLocalsTo___: locals
		method: (self @env0:dynamicInstVarAt: #'___liveLevelMethod___')
		process: ([self @env0:dynamicInstVarAt: #'___liveProcess___']
			@env0:on: AbstractException do: [:e | e @env0:return: nil])

]

{ #category : 'Grail-Tracebacks' }
PyFrame >> ___liveLocalsNow___ [
	"This frame's locals READ OFF THE STACK AS IT IS NOW, or nil when the frame is
	no longer on it.  PyFrameLocals calls this on every access.

	Nil means ``keep what you had'': a frame that has returned still answers the
	locals it last had, which is what CPython's proxy does for a frame whose
	execution finished."

	| idx byLevels gen |
	"A GENERATOR'S FRAME follows its generator: captured variables before the
	first next, the parked body's levels while suspended -- adopted the first
	time it is found parked, since a frame made before the body started has
	no level recorded -- and what it last had once the body has finished."
	gen := self ___frameGenerator___.
	gen isNil ifFalse: [
		gen ___pyHasStarted___ ifFalse: [^ gen ___unstartedLocals___].
		([self @env0:dynamicInstVarAt: #'___liveLevelMethod___']
			@env0:on: AbstractException do: [:e | e @env0:return: nil]) isNil
				ifTrue: [self ___adoptSuspendedGenerator___ ifFalse: [^ nil]]].
	"THE CHEAP ROUTE FIRST.  ___liveLocalsAtOuterIndex___ re-walks the whole live
	chain, which means RAISING to get the VM's stack capture, converting its
	native ips, and building a PyFrame and a PyCode per frame -- all of it thrown
	away except one frame's locals.  Measured, that took a three-frame
	``StackSummary.extract(..., capture_locals=True)'' from 2.1 ms to 9.9 ms.
	Reading the levels directly needs no raise and no ips, and answers the same
	thing whenever the frame's own level can be found and confirmed."
	byLevels := self ___liveLocalsFromLevels___.
	byLevels isNil ifFalse: [^ byLevels].
	idx := [self @env0:dynamicInstVarAt: #'___liveOuterIndex___']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	idx isNil ifTrue: [^ nil].
	^ self ___liveLocalsAtOuterIndex___: idx

]

{ #category : 'Grail-Tracebacks' }
PyFrame >> ___liveLocalsSnapshot___ [
	"The locals recorded when this frame was built, or nil.  What a live view
	starts from and falls back to."

	^ [self @env0:dynamicInstVarAt: #'___liveLocals___']
		@env0:on: AbstractException do: [:e | e @env0:return: nil]

]

{ #category : 'Grail-Tracebacks' }
PyFrame >> ___liveLocalsSnapshotOrEmpty___ [
	"The snapshot taken when this frame was built, or -- when there is none -- an
	EMPTY dict, made once and kept so ``f.f_locals is f.f_locals'' holds.

	This used to raise AttributeError instead, deliberately: absent kept ``this
	frame has no variables'' apart from ``Grail could not read them'', and
	traceback.py asks ``getattr(frame, 'f_locals', None)'', so absent was a
	shape it handled.  pytest does not ask that way.  TracebackEntry.ishidden
	reads ``frame.f_locals'' directly on EVERY entry of a failure's traceback --
	looking for __tracebackhide__ -- and Grail snapshots locals only for the
	innermost frame, so every failing test whose traceback had an outer frame,
	or whose own frame bound nothing, ended pytest with an INTERNALERROR.
	CPython's frames always have the mapping, so the distinction is given up in
	favour of the shape (decided 2026-10-12).  What it costs: a frame Grail could
	not read reports no variables, and pytest cannot see a __tracebackhide__
	set in an outer frame."

	| snap empty dictClass |
	snap := [self @env0:dynamicInstVarAt: #'___liveLocals___']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	snap isNil ifFalse: [^ snap].
	empty := [self @env0:dynamicInstVarAt: #'___emptyLocals___']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	empty isNil ifFalse: [^ empty].
	"Looked up at run time: PyDict is filed after this class (see
	___pyLocalsFromFrameContentsList___)."
	dictClass := System @env0:myUserProfile @env0:symbolList @env0:objectNamed: #PyDict.
	empty := dictClass @env0:new.
	self @env0:dynamicInstVarAt: #'___emptyLocals___' put: empty.
	^ empty

]

{ #category : 'Grail-Tracebacks' }
PyFrame >> ___liveLocalsViewNow___ [
	"Make this frame's PyFrameLocals view, keep it, and answer it -- the snapshot
	when no view can be made.  Kept so ``f.f_locals is f.f_locals'' holds; see
	f_locals for who gets one."

	| proxy |
	proxy := [(Python @env0:at: #'PyFrameLocals') @env0:onFrame: self]
		@env0:on: Error do: [:e |
			(e @env0:isKindOf: AlmostOutOfStackError) ifTrue: [e @env0:pass].
			e @env0:return: nil].
	proxy isNil ifTrue: [^ self ___liveLocalsSnapshotOrEmpty___].
	self @env0:dynamicInstVarAt: #'___liveLocalsView___' put: proxy.
	^ proxy

]

{ #category : 'Grail-Tracebacks' }
PyFrame >> ___storeLocal___: aName value: aValue [
	"Write aValue into this frame's variable aName -- ``f_locals[name] =
	value'', PEP 667 -- and answer whether the frame had one to write.

	Only a generator's frame can be written, unstarted or parked: its
	variables are in a captured context or on a suspended process, and both
	hold still while they are changed.  Any other frame is running, or is a
	traceback's record of one that has unwound, and its view keeps the
	assignment to itself as before."

	| gen |
	gen := self ___frameGenerator___.
	gen isNil ifTrue: [^ false].
	gen ___pyHasStarted___ ifFalse: [^ gen ___setUnstartedLocal___: aName to: aValue].
	^ gen ___setSuspendedLocal___: aName to: aValue

]

{ #category : 'Grail-Tracebacks' }
PyFrame >> ___tracebackLiveFrame___ [
	"For a traceback's CATCHING frame: the live frame of the same activation,
	with its callers on f_back, while that activation is still on its stack;
	nil once it has returned, or for any other frame.

	Recorded by BaseException >> ___noteCatcherPosition___:capture:code:, and
	resolved by BaseException class >> ___liveFrameOf___:outerDepth:method:,
	which reads another thread's stack as readily as this one's -- what
	sys._current_exceptions() hands back is a frame whose thread is blocked
	in the handler.  Any failure reads as gone: an attribute read on a frame
	must not raise."

	| proc |
	proc := self @env0:dynamicInstVarAt: #'___tbProcess___'.
	proc isNil ifTrue: [^ nil].
	^ [BaseException @env0:___liveFrameOf___: proc
			outerDepth: (self @env0:dynamicInstVarAt: #'___tbDepth___')
			method: (self @env0:dynamicInstVarAt: #'___tbMethod___')]
		@env0:on: Error do: [:e |
			(e @env0:isKindOf: AlmostOutOfStackError) ifTrue: [e @env0:pass].
			e @env0:return: nil]

]

{ #category : 'Grail-Attribute Access' }
PyFrame >> __delattr__: name [
	"Deleting a frame's trace function sets it to None; no other field of a
	frame can be deleted."

	| key |
	key := name @env0:asString.
	(key @env0:= 'f_trace') ifTrue: [
		^ self @env0:dynamicInstVarAt: #'f_trace' put: None].
	(key @env0:= 'f_trace_lines') ifTrue: [
		^ TypeError ___signal___: 'can''t delete numeric/char attribute'].
	((key @env0:= 'f_lineno') or: [key @env0:= 'f_trace_opcodes']) ifTrue: [
		^ AttributeError ___signal___: 'attribute ''' @env0:, key @env0:, ''' of ''frame'' objects cannot be deleted'].
	(self ___isReadOnlyField___: key) ifTrue: [
		^ AttributeError ___signal___: 'attribute ''' @env0:, key @env0:, ''' of ''frame'' objects is not writable'].
	^ super @env1:__delattr__: name

]

{ #category : 'Grail-Comparison' }
PyFrame >> __eq__: other [
	"Two frames are equal when they describe the same frame: same code, same
	line, same caller chain.

	CPython compares frames by IDENTITY, and Grail cannot -- 9.47.  A live stack
	is read by RAISING and reading the VM's captured (method, ip, receiver)
	triples, so every walk RECONSTRUCTS its frames and two walks of one unchanged
	stack yield equal-valued but distinct objects.  Real identity would need a
	cache keyed to a physical frame, and the measurement in 9.47 says no such key
	exists: one activation walked twice and three separate activations of the
	same method on the same receiver at the same depth produce byte-identical
	(method, ip, receiver), while CPython answers one frame object for the first
	and three for the second.  Claiming identity would therefore assert something
	unverifiable, and would silently report a loop's repeated calls as a single
	frame that moved.

	So equality states what Grail can actually know.  BoundMethod settled the
	same question the same way and for the same reason -- every attribute access
	mints a fresh handle -- and this follows it exactly, including defining ONLY
	the Python-level __eq__/__hash__: Smalltalk =/hash are untouched, so
	Grail-internal collections that key frames by identity are unaffected.

	``f_back'' is compared RECURSIVELY, and it is what keeps this from
	over-matching.  Two frames that share a code object -- a recursive function's
	activations, say -- still differ in their caller chains, so only frames at the
	same depth of the same stack compare equal.  The chain terminates at None (see
	live_frames.py's the_chain_ends_rather_than_looping), so the recursion does.

	``f_lineno'' is deliberately NOT compared, which was measured rather than
	assumed.  A frame's line is mutable STATE -- in CPython it advances while the
	frame object stays the same -- so including it makes two readings of one frame
	taken at different lines unequal, where CPython (holding one object) says
	equal.  And it buys nothing against the case it looks like it should catch:
	two separate activations of the same function at the same depth return from
	the SAME line, so they compared equal with the line included too.  It is a
	false-negative source with no offsetting discrimination.  Consumers that care
	about the line read it directly, and traceback.walk_stack yields it alongside
	the frame as its own tuple element, so it is still compared there."

	| mine theirs myBack itsBack |
	(other @env0:isKindOf: PyFrame) ifFalse: [^ false].
	mine := self @env0:dynamicInstVarAt: #'f_code'.
	theirs := other @env0:dynamicInstVarAt: #'f_code'.
	(mine @env0:== theirs) ifFalse: [
		((mine @env0:isKindOf: PyCode) and: [theirs @env0:isKindOf: PyCode])
			ifFalse: [^ false].
		(mine __eq__: theirs) ifFalse: [^ false]].
	myBack := self @env0:dynamicInstVarAt: #'f_back'.
	itsBack := other @env0:dynamicInstVarAt: #'f_back'.
	(myBack @env0:== itsBack) ifTrue: [^ true].
	((myBack @env0:isNil or: [myBack @env0:== None])
		or: [itsBack @env0:isNil or: [itsBack @env0:== None]]) ifTrue: [^ false].
	^ myBack __eq__: itsBack

]

{ #category : 'Grail-Comparison' }
PyFrame >> __hash__ [
	"Consistent with __eq__, and deliberately NOT over the f_back chain.
	Equal frames agree on their code, so hashing that alone keeps equal objects
	equal-hashing -- all a hash must promise -- without walking a stack that may
	be hundreds deep on every lookup."

	| code |
	code := self @env0:dynamicInstVarAt: #'f_code'.
	^ (code @env0:isKindOf: PyCode) ifTrue: [code __hash__] ifFalse: [0]

]

{ #category : 'Grail-Comparison' }
PyFrame >> __ne__: other [
	^ (self __eq__: other) @env0:not

]

{ #category : 'Grail-String Representation' }
PyFrame >> __repr__ [
	| stream |
	stream := AppendStream @env0:on: (String ___new___).
	stream @env0:nextPutAll: '<frame at 0x'.
	stream @env0:nextPutAll: ((self ___pyId___ @env0:printStringRadix: 16) @env0:asLowercase).
	stream @env0:nextPutAll: ', line '.
	stream @env0:nextPutAll: (self @env1:___pyAttrLoad___: #'f_lineno') @env0:printString.
	stream @env0:nextPut: $>.
	^ stream @env0:contents

]

{ #category : 'Grail-Attribute Access' }
PyFrame >> __setattr__: name _: value [
	"The fields of a frame that can be set, and CPython's refusals for the rest.
	Any other name takes the ordinary store."

	| key |
	key := name @env0:asString.
	(key @env0:= 'f_trace') ifTrue: [
		^ self @env0:dynamicInstVarAt: #'f_trace' put: value].
	((key @env0:= 'f_trace_lines') or: [key @env0:= 'f_trace_opcodes']) ifTrue: [
		(value == true or: [value == false]) ifFalse: [
			^ TypeError ___signal___: 'attribute value type must be bool'].
		^ self @env0:dynamicInstVarAt: key @env0:asSymbol put: value].
	(key @env0:= 'f_lineno') ifTrue: [
		^ ValueError ___signal___: ((value @env0:isKindOf: Integer)
			ifTrue: ['f_lineno can only be set in a trace function']
			ifFalse: ['lineno must be an integer'])].
	(self ___isReadOnlyField___: key) ifTrue: [
		^ AttributeError ___signal___: 'attribute ''' @env0:, key @env0:, ''' of ''frame'' objects is not writable'].
	^ super @env1:__setattr__: name _: value

]

{ #category : 'Grail-Tracebacks' }
PyFrame >> clear [
	"CPython's frame.clear(): drop the frame's references to its local variables.
	traceback.clear_frames() walks a traceback calling it.

	Grail's traceback frames hold a raise-time SNAPSHOT of the innermost frame's
	locals rather than a live frame, so there is no execution state to unwind here
	-- releasing the mapping releases exactly the references the snapshot added,
	which is the whole purpose of the method.

	REPLACED with an empty dict rather than emptied in place, because Grail's dict
	has no ``clear'' of its own yet (a gap in PyDict, not here).  The observable
	contract is that f_locals stays readable and answers len() == 0 -- which is what
	test_clear asserts, and it re-reads the attribute afterwards, so identity does
	not enter into it.

	CPython raises RuntimeError for a frame that is still EXECUTING.  A Grail
	traceback frame never is: it is built after the stack has unwound.

	A generator's or coroutine's frame (gi_frame / cr_frame) is different: it
	belongs to its generator, reached through a weak link, and clearing it is
	the generator's business -- refused while it runs or is suspended, and
	otherwise a finalization, which for an unstarted coroutine is the
	never-awaited warning (PythonGenerator>>___clearFromFrame___)."

	| ref gen |
	ref := self @env0:dynamicInstVarAt: #'___generator___'.
	ref @env0:notNil ifTrue: [
		gen := ref @env0:value.
		gen @env0:notNil ifTrue: [gen ___clearFromFrame___]].
	self @env0:dynamicInstVarAt: #'___pendingLocals___' put: nil.
	self @env0:dynamicInstVarAt: #'f_locals'
		put: (PyFrame @env0:___pyDictFrom___: Dictionary @env0:new).
	^ None

]

{ #category : 'Grail-Tracebacks' }
PyFrame >> f_back [
	"The caller's frame, or None.  Reached only when no f_back is stored --
	___pyAttrLoad___ answers a stored one before any method -- which is a
	traceback's CATCHING frame (BaseException >> ___noteCatcherPosition___:
	capture:code:).  Its caller is not in the traceback, so it is read off the
	live stack the first time it is asked for, and kept: CPython's frame holds
	its caller for as long as the frame lives, whatever has returned since.
	Asked only after the catcher has returned, it is None, as it was before."

	| live back |
	live := self ___tracebackLiveFrame___.
	back := live isNil
		ifTrue: [None]
		ifFalse: [(live @env0:dynamicInstVarAt: #'f_back') ifNil: [None]].
	self @env0:dynamicInstVarAt: #'f_back' put: back.
	^ back

]

{ #category : 'Grail-Attribute Access' }
PyFrame >> f_code [
	"The code object this frame runs, which every frame stores."

	^ (self @env0:dynamicInstVarAt: #'f_code') ifNil: [None]

]

{ #category : 'Grail-Attribute Access' }
PyFrame >> f_generator [
	"The generator, coroutine or async generator whose body this frame is, or
	None.  A suspended one's gi_frame knows it (___frameGenerator___); a live
	frame has it from the walk that built it, as weakly."

	| ref gen |
	gen := self ___frameGenerator___.
	gen isNil ifTrue: [
		ref := self @env0:dynamicInstVarAt: #'___runningGenerator___'.
		ref isNil ifFalse: [gen := ref @env0:value]].
	^ gen ifNil: [None]

]

{ #category : 'Grail-Tracebacks' }
PyFrame >> f_globals [
	"The module globals this frame was executing in, as the LIVE PyModuleDict view
	-- the same object semantics as ``globals()'' inside that module.

	Derived rather than captured.  Grail has no real interpreter frames: a
	traceback frame is reconstructed from the VM's (method, ip, receiver) triples,
	and threading a namespace through that walk would mean touching the most
	delicate code in the traceback path.  The frame's PyCode already carries
	``co_filename'', which identifies the module unambiguously -- one entry in
	sys.modules has that __file__ -- so the namespace is resolved on demand
	instead.

	Answers None when the module cannot be identified (a synthesised frame, or
	code with no file), which is what a consumer must tolerate anyway.

	This is what lets traceback.py suggest a name for a NameError: its candidates
	are the frame's locals, globals and builtins, and with globals absent there
	was nothing to match a misspelled module-level name against.

	A NAMESPACE THE FRAME WAS BUILT WITH COMES FIRST.  A doit's frame -- code
	exec() runs -- is handed its globals (PyFrame class >>
	code:lineno:back:globals:), and has no file to derive one from.
	``frame.f_globals'' in Python finds that slot before this method
	(___pyAttrLoad___ probes dynamic instVars first), but a Smalltalk send
	reached this method directly and answered None:
	sys._getframemodulename named no module for an exec'd caller, so doctest's
	testfile() and DocFileSuite() found no calling module and read their
	files from the wrong directory (test_doctest test_testfile,
	test_DocFileSuite), and globals() called through a variable answered None
	there."

	| stored code fname found |
	stored := [self @env0:dynamicInstVarAt: #'f_globals']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	(stored isNil or: [stored == None]) ifFalse: [^ stored].
	code := [self @env0:dynamicInstVarAt: #'f_code']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	(code isNil or: [code == None]) ifTrue: [^ None].
	fname := [code @env0:dynamicInstVarAt: #'co_filename']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	(fname isNil or: [fname == None]) ifTrue: [^ None].
	found := nil.
	"sys.modules is a SymbolDictionary, so this is a Smalltalk iteration over its
	VALUES -- not a Python mapping walk."
	[(importlib @env1:modules) @env0:do: [:mod |
		(found isNil and: [(mod isKindOf: module)
			and: [((importlib @env0:___moduleCodeFilename___: mod)
				@env0:= fname) == true]])
				ifTrue: [found := mod]]]
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	"THEN THE SESSION'S MODULE INSTANCES, which do not depend on sys.modules.
	A module that has left sys.modules -- popped, replaced by a stand-in, or
	cleared by ``mock.patch.dict(sys.modules, clear=True)'' -- is still the
	namespace its functions run in, and CPython's f_globals is that namespace
	whatever sys.modules says.  Matching sys.modules only, every frame of such
	a module answered None, and pytest's unittest support, which filters a
	failing test's traceback with ``x.frame.f_globals.get('__unittest')'',
	ended the whole session with an INTERNALERROR: s3transfer,
	opentelemetry-api and pyparsing each lost every test after the first
	such failure.  This is the registry generated code reaches a method's
	module through (``<module class> ___instance___''), so it pins nothing
	that is not pinned already.  sys.modules is still asked FIRST, so a
	module that is registered answers exactly as before."
	found isNil ifTrue: [
		[(module @env0:___sessionInstances___) @env0:do: [:mod |
			(found isNil and: [(mod isKindOf: module)
				and: [((importlib @env0:___moduleCodeFilename___: mod)
					@env0:= fname) == true]])
					ifTrue: [found := mod]]]
			@env0:on: AbstractException do: [:e | e @env0:return: nil]].
	"LAST, A DEPLOYED MODULE THIS SESSION HAS NOT TOUCHED.  A warm bind binds
	a module's committed globals without running its imports, so a module
	whose functions arrived through ``from X import f'' is in neither table
	above -- while f runs on X's committed instance (importlib >>
	___committedModuleWithFile___:, which says why this cost pytest whole
	sessions)."
	found isNil ifTrue: [
		found := [importlib @env0:___committedModuleWithFile___: fname]
			@env0:on: AbstractException do: [:e | e @env0:return: nil]].
	found isNil ifTrue: [^ None].
	^ (Python @env0:at: #'PyModuleDict') @env0:on: found

]

{ #category : 'Grail-Attribute Access' }
PyFrame >> f_lasti [
	"CPython's offset of the last instruction.  Grail has none; -1 is what
	CPython answers for a frame that has not run, and a traceback's tb_lasti here."

	^ -1

]

{ #category : 'Grail-Tracebacks' }
PyFrame >> f_lineno [
	"The line this frame is at.  Reached only when none is stored, which is a
	traceback's CATCHING frame: CPython's is the frame itself, so while the
	handler runs its f_lineno is the handler's line, not the one the exception
	entered on (that is tb_lineno).  So it is read live while the activation is
	still on its stack, and is the line the traceback recorded once it has
	gone."

	| live |
	live := self ___tracebackLiveFrame___.
	live isNil ifFalse: [^ live @env0:dynamicInstVarAt: #'f_lineno'].
	^ (self @env0:dynamicInstVarAt: #'___tbLineno___') ifNil: [None]

]

{ #category : 'Grail-Tracebacks' }
PyFrame >> f_locals [
	"The frame's local variables.  For a LIVE frame -- one sys._getframe built --
	a PyFrameLocals VIEW, which re-reads the stack on every access; for a
	traceback frame, the snapshot taken when the exception was raised.

	The distinction is not a refinement.  CPython's f_locals is a proxy (PEP 667)
	and a copy answers differently the moment a name's lifetime ends inside the
	frame -- see the PyFrameLocals class comment for the comprehension case that
	makes it observable.  A traceback frame cannot have a view at all: its stack
	unwound, and the snapshot is the only thing left.

	MADE ONCE AND KEPT, so ``f.f_locals is f.f_locals'' holds and repeated reads
	share one object rather than one walk each.

	A frame with a STORED f_locals -- one read before, or one frame.clear()
	emptied -- never reaches here: ___pyAttrLoad___ probes dynamic instVars before
	the method chain.  The probe below is for that same slot being set after this
	method was found, and for a traceback frame, whose dict is made here, the
	first time it is asked for (PyPendingLocals)."

	| stored cached classNs |
	stored := [self @env0:___storedLocals___]
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	stored isNil ifFalse: [^ stored].
	"A CLASS BODY's frame answers the class namespace, not its helper method's
	temps (#2410)."
	classNs := self ___classBodyNamespace___.
	classNs isNil ifFalse: [^ classNs].
	cached := [self @env0:dynamicInstVarAt: #'___liveLocalsView___']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	cached isNil ifFalse: [^ cached].
	"No recorded identity means this frame was not built by the live walk, so
	there is nothing to re-read it from."
	(([self @env0:dynamicInstVarAt: #'___liveMethod___']
		@env0:on: AbstractException do: [:e | e @env0:return: nil]) isNil
			and: [self ___adoptSuspendedGenerator___ not])
				ifTrue: [^ self ___liveLocalsSnapshotOrEmpty___].
	"NO TEMPS TO SHOW: fall back to this frame's GLOBALS, which for a module-level
	frame is not a fallback at all but the right answer -- CPython's module frame
	has no fast locals, so its f_locals IS its globals mapping.  Measured against
	3.14.6, and the pair is what makes the two halves consistent:

	    exec module scope, plain            keys = the exec namespace
	    exec module scope, in a comprehension   keys = ['a']

	because PEP 709 gives the module code object fast locals for the inlined
	comprehension's target and the proxy reports those while the loop runs.  Grail
	lands on the same two answers by the same split: a live snapshot means temps,
	and no snapshot means the namespace.

	Scoped to LIVE frames (``___liveMethod___'' is set only by the live walk), so a
	traceback frame with no readable locals answers an empty mapping rather than
	growing a rendered traceback by a module's whole namespace."
	([self @env0:dynamicInstVarAt: #'___liveLocals___']
		@env0:on: AbstractException do: [:e | e @env0:return: nil]) isNil
			ifTrue: [
				| g nm |
				"MODULE-LEVEL FRAMES ONLY.  A function frame with no bound locals
				answers an EMPTY mapping, as CPython's does (see
				___liveLocalsSnapshotOrEmpty___); handing it the module
				namespace instead would be a wrong answer -- an unrelated
				mapping under the name of that function's variables."
				nm := [(self @env0:dynamicInstVarAt: #'f_code')
					@env0:dynamicInstVarAt: #'co_name']
					@env0:on: AbstractException do: [:e | e @env0:return: nil].
				"...unless it can be RE-READ.  No snapshot means nothing was bound
				when the frame was built, not that nothing will be: a frame taken
				before its function's first assignment -- ``fr = sys._getframe()''
				as a generator body's first line -- read {} for good, while
				CPython's proxy shows what the function binds afterwards.  A
				frame with a level to re-read gets the view like any other."
				(nm @env0:= '<module>') == true ifFalse: [
					([self @env0:dynamicInstVarAt: #'___liveLevelMethod___']
						@env0:on: AbstractException do: [:e | e @env0:return: nil]) isNil
							ifTrue: [^ self ___liveLocalsSnapshotOrEmpty___].
					^ self ___liveLocalsViewNow___].
				"THE STORED SLOTS FIRST.  A doit's namespace is handed to the
				constructor and parked in dynamic instVars (see BaseException
				class >> ___doitNamespacesFor___:); the f_globals METHOD derives one
				from co_filename instead, and a doit has no file -- so calling the
				method directly answered None for exactly the frames this exists
				for.  The module-level locals come first: the same mapping as
				f_globals, except for a three-argument exec, whose scope merges
				its locals over its globals."
				g := [self @env0:dynamicInstVarAt: #'___doitModuleLocals___']
					@env0:on: AbstractException do: [:e | e @env0:return: nil].
				g isNil ifTrue: [
					g := [self @env0:dynamicInstVarAt: #'f_globals']
						@env0:on: AbstractException do: [:e | e @env0:return: nil]].
				(g isNil or: [g == None]) ifTrue: [
					g := [self f_globals]
						@env0:on: Error do: [:e |
							(e @env0:isKindOf: AlmostOutOfStackError) ifTrue: [e @env0:pass].
							e @env0:return: None]].
				(g isNil or: [g == None]) ifTrue: [^ self ___liveLocalsSnapshotOrEmpty___].
				^ g].
	^ self ___liveLocalsViewNow___

]

{ #category : 'Grail-Attribute Access' }
PyFrame >> f_trace [
	"The frame's trace function: None until one is stored."

	^ None

]

{ #category : 'Grail-Attribute Access' }
PyFrame >> f_trace_lines [
	"Whether a trace function gets line events: True until stored."

	^ true

]

{ #category : 'Grail-Attribute Access' }
PyFrame >> f_trace_opcodes [
	"Whether a trace function gets opcode events: False until stored."

	^ false

]

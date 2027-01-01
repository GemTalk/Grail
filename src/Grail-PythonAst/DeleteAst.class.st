"https://docs.python.org/3/library/ast.html#ast.Del

Expression context for deletion (del statement).

Used as the ctx field in Name, Attribute, and Subscript nodes when they appear in a del statement.

Example:
>>> print(ast.dump(ast.parse('del x'), indent=4))
Module(
    body=[
        Delete(
            targets=[Name(id='x', ctx=Del())])])

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode(beginLine beginColumn endLine endColumn)
      ExpressionContextAst
        DeleteAst

"
Class {
	#name : 'DeleteAst',
	#superclass : 'StatementAst',
	#instVars : [
		'targets'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-Code Generation' }
DeleteAst >> ___collectModuleScopeDefsNamed___: aSymbol in: aValue into: aCollection [
	"Every def of aSymbol at MODULE scope beneath aValue -- top level, or inside
	an if / try / with / loop -- into aCollection.  A def's own body, a class
	body and a lambda are other scopes and are not entered.  Walks instVars,
	skipping the parent back-pointer, as ___nameNodesIn___:anySatisfy: does."

	(aValue isKindOf: FunctionDefAst) ifTrue: [
		aValue name asSymbol == aSymbol ifTrue: [aCollection add: aValue].
		^ self].
	((aValue isKindOf: ClassDefAst) or: [aValue isKindOf: LambdaAst]) ifTrue: [^ self].
	(aValue isKindOf: AbstractNode) ifTrue: [
		2 to: aValue class instSize do: [:i |
			self ___collectModuleScopeDefsNamed___: aSymbol in: (aValue instVarAt: i)
				into: aCollection].
		^ self].
	((aValue isKindOf: SequenceableCollection)
		and: [(aValue isKindOf: CharacterCollection) not]) ifTrue: [
			aValue do: [:each |
				self ___collectModuleScopeDefsNamed___: aSymbol in: each into: aCollection]]

]

{ #category : 'Grail-Code Generation' }
DeleteAst >> ___deletesOwnTopLevelDef___: aNameAst [
	"Does this module-scope ``del name'' delete the module's OWN top-level def,
	so the emit should unfile it (module >> ___deleteOwnDef___:) rather than only
	remove a slot?

	A top-level def is a METHOD on the module's generated class and emits
	nothing when its statement runs, so the slot removal every other delete
	does found nothing to remove: ``def f(): ...; f(); del f'' left f in
	globals(), dir() and vars(), and still callable -- pickletools'
	``del assure_pickle_consistency'' is the one test__all__ caught.

	Only where unfiling is exactly CPython's result:
	  * the statement is in the module BODY, not in a function or class.  A
	    ``global f; del f'' in a function runs whenever it is called, and for a
	    deployed module that would change a class every session shares; it
	    keeps the slot removal.
	  * the body defines the name with exactly ONE def, on an earlier line.
	    The class holds one method per name whatever the body says, so with
	    two defs, or a def after the del, the method is also a LATER binding,
	    and unfiling it would delete that too.

	Code an exec() compiled has no module: its def stored the function in the
	exec's globals, and the delete removes it from there (PyDoitGlobals)."

	| node module sym defs |
	self ___storesInDoitGlobals___ ifTrue: [^ false].
	node := parent.
	[node notNil] whileTrue: [
		((node isKindOf: FunctionDefAst) or: [(node isKindOf: LambdaAst)
			or: [node isKindOf: ClassDefAst]]) ifTrue: [^ false].
		(node isKindOf: ModuleAst) ifTrue: [module := node].
		node := node parent].
	module isNil ifTrue: [^ false].
	"A ``def _'' is no method (FunctionDefAst >> isModuleLevelDef, #2854): its
	statement stored it in ``_'', and the delete removes that like any slot."
	(NameAst ___isUnderscoreBinding___: aNameAst id) ifTrue: [^ false].
	sym := aNameAst id asSymbol.
	defs := OrderedCollection new.
	self ___collectModuleScopeDefsNamed___: sym in: module body into: defs.
	^ defs size = 1 and: [(defs first line ifNil: [0]) < (self line ifNil: [0])]

]

{ #category : 'Grail-IR Codegen' }
DeleteAst >> ___emitIRStatementOn___: aBuilder [
	"printSmalltalkOn:'s shapes, one statement per target:
	  del x[k]  -> (x) __delitem__: (k).
	  del o.a   -> (o) @env1:__delattr__: 'a'.   [a Smalltalk String: user
	               __delattr__ overrides compare name == 'a' str-vs-str]
	  del name  -> name ifNil: [<a read's error>]. name := nil.
	               [the local's temp; a deleted parameter lives in a temp
	               too, like a reassigned one]
	  del <module name> -> <module> @env1:___deleteGlobal___: #name."

	self deletedTargets do: [:t |
		(t isKindOf: NameAst)
			ifTrue: [
				"Stamped at the target, where CPython blames DELETE_NAME and its
				kin (#2359)."
				aBuilder atNode: t.
				"``del x'' in a CLASS BODY (P3.4): DELETE_NAME on the class's own
				namespace -- printSmalltalkOn:'s ``<cls> @env1:
				___classBodyDefinitionalDelete___: #x'', which it takes for every
				name target while classBodyRuntimeClass is set."
				(CallAst classBodyRuntimeClass notNil
					and: [(t ___classBodyScopeDeclares___: t id) not]) ifTrue: [
					aBuilder add: (aBuilder
						send: #'___classBodyDefinitionalDelete___:'
						to: (self ___emitIRClassBodyRuntimeClassOn___: aBuilder)
						with: { aBuilder obj: t ___mangledId___ asSymbol } env: 1)]
				ifFalse: [
				"``nonlocal __class__; del __class__'' EMPTIES the shared cell
				rather than unbinding anything -- the twin of the text's
				``<class object> @env1:___grailClearClassCell___''.  Tested
				first: ``__class__'' is a local temp here (popScope exempts the
				declared name), so the local branch below would otherwise claim
				it and nil a temp nobody reads, which is the silent no-op the
				text branch was written to end."
				(self ___irIsClassCellDelete___: t ifTrue: [true])
					ifTrue: [
						aBuilder add: (aBuilder
							send: #'___grailClearClassCell___'
							to: (self ___emitIRClassObjectOn___: aBuilder)
							with: { } env: 1)]
					ifFalse: [
				"``nonlocal x; del x'' inside a method of a METHOD-LOCAL class: the
				twin of the text's ``(self @env1:___classCellSetter___:
				#'___cellSetter_x___') value: nil''.  The name is an enclosing
				function's local reached past the class, so there is no temp here to
				nil; the store goes through the setter block the enclosing frame
				handed the class, and nil is what an unbound local holds, so the
				enclosing read guard raises UnboundLocalError afterwards.
				``value:'' is env 0 for AssignAst's reason: the setter is a Smalltalk
				one-argument block and an env-1 value: cannot exist on ExecBlock.
				The cell is READ first, and the value dropped: deleting a name that
				is already unbound is CPython's DELETE_DEREF NameError, which the
				read raises (#2583)."
				(self ___irIsClosureCellDelete___: t)
					ifTrue: [
						| setter |
						CallAst addCapturedClassName: t id.
						CallAst addCapturedWriteName: t id.
						aBuilder add: (aBuilder classCell: t id).
						setter := aBuilder classCellSetter: t id.
						aBuilder add: (aBuilder
							send: #value: to: setter with: { aBuilder nilLit } env: 0)]
					ifFalse: [
				"``del <module name>'' REMOVES the binding, where ``del <local>''
				only nils a temp -- a later read then raises NameError rather
				than UnboundLocalError, and every other function sees it gone."
				"``global x; del x'' in a def a DOIT holds: the exec's scope and
				globals dict, the text's ``NameError @env0:___deleteDoitGlobal___:
				'x' scope: ___pyGlobals___'' (plan P5.1)."
				(t ___nameStoreRoutesToDoitGlobals___: t id)
					ifTrue: [
						aBuilder add: (t ___storesInDoitNames___
							ifTrue: [aBuilder
								send: #'___deleteGlobal___:' to: aBuilder doitNamesVar
								with: { aBuilder obj: (NameAst ___bindingKeyFor___: t id) } env: 1]
							ifFalse: [aBuilder
								send: #'___deleteDoitGlobal___:scope:'
								to: (aBuilder globalNamed: #NameError)
								with: { aBuilder obj: (NameAst ___bindingKeyFor___: t id) asString.
									aBuilder doitGlobalsVar } env: 0])]
					ifFalse: [
				(self isModuleScopeTarget: t)
					ifTrue: [
						"The module's own top-level def is unfiled, not merely
						unslotted -- see ___deletesOwnTopLevelDef___:."
						(self ___deletesOwnTopLevelDef___: t)
							ifTrue: [aBuilder add: (aBuilder
								send: #'___deleteOwnDef___:'
								to: (self ___emitIRModuleReceiverOn___: aBuilder)
								with: { aBuilder obj: t id asSymbol } env: 1)]
							ifFalse: [aBuilder add: (aBuilder
								send: #'___deleteGlobal___:'
								to: (self ___emitIRModuleReceiverOn___: aBuilder)
								with: { aBuilder obj: (NameAst ___bindingKeyFor___: t id) } env: 1)]]
					ifFalse: [
						| leaf |
						leaf := aBuilder leafFor: t id asSymbol.
						leaf isNil ifTrue: [
							"Eligibility judged this a local under a compile
							context the emit no longer has.  Refuse loudly: a
							silent miss here would drop the delete entirely."
							Error signal: 'IR codegen: no local temp for del '
								, t id printString].
						"The text's guard: an already empty temp raises a
						read's error (___unboundDeleteSignalSourceFor___:)."
						aBuilder add: (aBuilder
							ifNilValue: (aBuilder localVar: t id asSymbol)
							then: [aBuilder add: (t ___irUnboundReadSignalWith___: aBuilder)]).
						aBuilder add: (self
							___emitIRLocalStoreOf___: t id from: aBuilder nilLit on: aBuilder)]]]]]]
			ifFalse: [
				| objV |
				objV := t value ___emitIRValueOn___: aBuilder.
				(t isKindOf: SubscriptAst)
					ifTrue: [
						| idxV |
						idxV := t slice ___emitIRValueOn___: aBuilder.
						"Stamped at the TARGET, where CPython blames DELETE_SUBSCR
						and DELETE_ATTR; at the statement it underlined the
						``del'' too (#3086)."
						aBuilder atNode: t.
						aBuilder add: (aBuilder send: #'__delitem__:' to: objV with: { idxV } env: 1)]
					ifFalse: [
						aBuilder atNode: t.
						aBuilder add: (aBuilder
							send: #'__delattr__:' to: objV
							with: { aBuilder obj: t ___mangledAttr___ asString } env: 1)]]].
	^ self

]

{ #category : 'Grail-IR Codegen' }
DeleteAst >> ___irEligibleStatementLocals___: localNames [
	"``del x[k]'' and ``del o.a'' with emittable pieces, and ``del name'' for a
	body local or parameter: the text's function-local branch, ``name := nil''.
	The read a later ``name'' would need the unbound guard for is what the flow
	analysis refuses (___irFlowBound___:locals: drops the name), so such a def
	stays on text and its guard.  In a module def none of the text's other
	name branches (module-scope, class-body, the ``__class__'' cell) apply."

	"``del ()'' and ``del []'' are legal and delete nothing -- an empty target
	list, which CPython compiles to no instruction at all.  The emit's loop
	then adds no statement, which is the text's empty output too.  Refusing it
	was the census's ``DeleteAst:target'' (test_grammar test_del_stmt)."
	^ self deletedTargets allSatisfy: [:t |
		((t isKindOf: SubscriptAst)
			and: [(t value ___irEligibleValueLocals___: localNames)
			and: [t slice ___irEligibleValueLocals___: localNames]])
		or: [((t isKindOf: AttributeAst)
			and: [t value ___irEligibleValueLocals___: localNames])
		or: [(t isKindOf: NameAst)
			and: [self ___irNameTargetEligible___: t locals: localNames]]]]

]

{ #category : 'Grail-IR Codegen' }
DeleteAst >> ___irFlowBound___: boundIn locals: localSet [
	"The subscript / attribute pieces are reads; a bare name leaves the bound
	set, so a later read of it makes the def ineligible and the text path's
	unbound guard raises the UnboundLocalError CPython would."

	| reads out |
	reads := Set new.
	self ___irReadLocalNamesInto___: reads locals: localSet.
	(reads allSatisfy: [:r | boundIn includes: r]) ifFalse: [^ nil].
	out := boundIn copy.
	self deletedTargets do: [:t |
		(t isKindOf: NameAst) ifTrue: [out remove: t id asString ifAbsent: []]].
	^ out

]

{ #category : 'Grail-IR Codegen' }
DeleteAst >> ___irIsClassCellDelete___: aNameAst ifTrue: aBlock [
	"printSmalltalkOn:'s ``nonlocal __class__; del __class__'' guard, spelled
	once so the refusal and the emit cannot disagree about which targets it
	claims."

	^ (aNameAst id asSymbol == #'__class__'
		and: [CallAst classBodyRuntimeClass == nil
		and: [CallAst classBeingCompiled notNil
		and: [CallAst inClassBodyValueEmit ~~ true
		and: [CallAst ___functionDeclaresNonlocal___: #'__class__']]]])
			ifTrue: [aBlock value]
			ifFalse: [false]

]

{ #category : 'Grail-IR Codegen' }
DeleteAst >> ___irIsClosureCellDelete___: aNameAst [
	"Is this ``del name'' a write to an ENCLOSING FUNCTION'S local reached
	past a class -- the shape AssignAst stores through
	___classCellSetter___?  One predicate, read by the eligibility test and
	by the emit, so the two cannot disagree about which branch a target
	takes.  ``__class__'' is NOT this: it is the class's own implicit cell
	and is claimed first, by ___irIsClassCellDelete___:ifTrue:.

	A CLASS BODY's ``nonlocal x; del x'' is this too when x is a local of a
	function beyond the class whose method holds the class statement (#2434)."

	^ (aNameAst id asSymbol ~~ #'__class__')
		and: [(CallAst classBeingCompiled notNil
			and: [CallAst classBodyRuntimeClass == nil
			and: [CallAst inClassBodyValueEmit ~~ true
			and: [aNameAst ___enclosingFunctionLocalBeyondClass___: aNameAst id]]])
		or: [aNameAst ___classBodyNonlocalBeyondClass___: aNameAst id]]

]

{ #category : 'Grail-IR Codegen' }
DeleteAst >> ___irNameTargetEligible___: aNameAst locals: localNames [
	"Which of printSmalltalkOn:'s FOUR ``del name'' branches this target takes,
	and whether the IR path can spell it.

	Two it can.  A body local or parameter is the temp nilled below.  A MODULE
	name -- which is what ``global x; del x'' makes it, and what test_global is
	built out of -- is ``removeDynamicInstVar:'' on the module instance, the
	exact undo of the store ___emitIRModuleScopeStoreOf___:from:on: emits, now
	through a shared receiver helper so the two cannot name different objects.

	Two it cannot, each keeping its own census row rather than hiding in this
	one:

	  * a CLASS BODY target, which is
	    ``___classBodyDefinitionalDelete___:'' on the class being built
	    (``DeleteAst:classBody'');
	  * ``nonlocal __class__; del __class__'' inside a method, which EMPTIES the
	    class cell every method of the class shares rather than unbinding
	    anything (``DeleteAst:classCell'').  Getting that one wrong is not a
	    compile failure but a silent no-op -- which is what Grail did before the
	    text branch existed, leaving a later super() with a working proxy."

	"The class-cell delete is EMITTABLE now (___grailClearClassCell___ against
	the class object, the twin of the text branch), so it no longer refuses."
	self ___irIsClassCellDelete___: aNameAst ifTrue: [^ true].
	"...and so is the ORDINARY closure-cell delete beside it: ``nonlocal x;
	del x'' in a method of a method-local class, which stores nil through
	the same setter block AssignAst's store branch uses.  It was refused
	here (cm:DeleteAst:name, test_dict's ClearOnDelete.__del__) and the
	TEXT could not spell it either -- see printSmalltalkOn:."
	(self ___irIsClosureCellDelete___: aNameAst) ifTrue: [^ true].
	"A class-body ``del x'' unbinds the class attribute (P3.4) -- unless the
	body declared x ``global'' or ``nonlocal'' (#2353), whose delete is the
	module's or the enclosing function's, below."
	(CallAst classBodyRuntimeClass notNil
		and: [(aNameAst ___classBodyScopeDeclares___: aNameAst id) not]) ifTrue: [^ true].
	"A DOIT's ``global'' name is the exec's to delete (plan P5.1)."
	(aNameAst ___nameStoreRoutesToDoitGlobals___: aNameAst id) ifTrue: [^ true].
	(self isModuleScopeTarget: aNameAst) ifTrue: [^ true].
	^ localNames includes: aNameAst id asString

]

{ #category : 'Grail-IR Codegen' }
DeleteAst >> ___irReadLocalNamesInto___: aSet locals: localSet [
	"A bare-name target is neither read nor written here -- it is UNBOUND, which
	___irFlowBound___:locals: accounts for."

	self deletedTargets do: [:t |
		(t isKindOf: NameAst) ifFalse: [
			t value ___irReadLocalNamesInto___: aSet locals: localSet.
			(t isKindOf: SubscriptAst) ifTrue: [
				t slice ___irReadLocalNamesInto___: aSet locals: localSet]]].
	^ self

]

{ #category : 'Grail-IR Codegen' }
DeleteAst >> ___irRefusalDetail___: localSet [
	"Census: which ``del'' target refused, by name rather than as one
	`shape:DeleteAst' bucket.  The two name branches the IR path cannot spell
	are different cuts -- one wants the class-body definitional store, the other
	the class cell -- and a single row cannot say which the next cut is about."

	"Only the class-body row is a shape (P3).  The other two are INVARIANTS
	for a def body (P1.3).  ``del x'' makes x a local, and every non-local
	spelling -- a ``global'', the ``nonlocal __class__'' cell, a ``nonlocal''
	reached past a method-local class -- has an admitted branch in
	___irNameTargetEligible___:locals:.  ``del ()'' is admitted (P1.2a), a
	tuple or list target is flattened by deletedTargets, an attribute or
	subscript whose pieces refuse is named by the walk first (a Del-context
	target is walked through), and every other target class is the parser's
	``cannot delete ...''."
	self deletedTargets do: [:t |
		(t isKindOf: NameAst) ifTrue: [
			(CallAst classBodyRuntimeClass notNil
				and: [(t ___classBodyScopeDeclares___: t id) not])
					ifTrue: [^ #'DeleteAst:classBody'].
			(self ___irNameTargetEligible___: t locals: localSet)
				ifFalse: [^ #'invariant:DeleteAst-name']]].
	^ #'invariant:DeleteAst-target'

]

{ #category : 'Grail-other' }
DeleteAst >> ___unboundDeleteSignalSourceFor___: aNameAst [
	"The source of the error a ``del'' of aNameAst raises when the temp it
	empties is already empty: a read's (NameAst >> ___unboundReadSignal___)
	for a function's local or free variable, and DELETE_NAME's NameError for a
	name no function binds -- the top of an exec()'s code."

	^ (aNameAst ___pythonLocalInEnclosingFunctions___: aNameAst id)
		ifTrue: [aNameAst ___unboundReadSignal___]
		ifFalse: ['NameError @env0:___signalUndefined___: ''' , aNameAst id , '''']

]

{ #category : 'Grail-Accessing' }
DeleteAst >> deletedTargets [
	"Each name, attribute and subscript the statement deletes, left to right.
	``del (a, [b, c])'' is ``del a, b, c'': a tuple or list target deletes its
	elements.  targets keeps the parsed shape, which is what ast.parse reports
	-- CPython's tree holds the Tuple too -- so every emit reads this instead."

	| leaves |
	leaves := OrderedCollection new.
	targets do: [:each | each ___addDeletedTargetsTo___: leaves].
	^ leaves

]

{ #category : 'Grail-other' }
DeleteAst >> isModuleScopeTarget: aNameAst [
	"Phase A: true if this `del` target is a module-scope name —
	we're compiling inside a module body or top-level def (not a
	user class method), the name was declared in the module body's
	scope, and no enclosing function shadows it as a local."

	"The rule is AbstractNode >> ___nameStoreRoutesToModule___:'s, which says
	why there is one copy of it (#2353)."

	^ aNameAst ___nameStoreRoutesToModule___: aNameAst id asSymbol

]

{ #category : 'Grail-other' }
DeleteAst >> printSmalltalkOn: aStream [
	"Generate Smalltalk for `del target1, target2, ...`.

	For each target:
	  * SubscriptAst (del x[key]) → (x) __delitem__: (key)
	  * NameAst (del name) → name := nil, raising first when the name is
	    already unbound, as CPython's DELETE_* do
	  * AttributeAst (del obj.attr) → not yet supported, raises error

	See https://docs.python.org/3/reference/simple_stmts.html#the-del-statement"

	self deletedTargets do: [:target |
		(target isKindOf: SubscriptAst) ifTrue: [
			"del x[key] → (x) __delitem__: (key), recorded against the target,
			where CPython blames DELETE_SUBSCR (AbstractNode >>
			___mapOperationOn___:during:, #3086)."
			target ___mapOperationOn___: aStream during: [
				aStream nextPut: $(.
				target value printSmalltalkWithParenthesisOn: aStream.
				aStream nextPutAll: ') __delitem__: ('.
				target slice printSmalltalkOn: aStream.
				aStream nextPutAll: ')'].
			aStream nextPut: $..
		] ifFalse: [
			(target isKindOf: AttributeAst) ifTrue: [
				"del obj.attr → obj @env1:__delattr__: 'attr'.
				Routes through the ``__delattr__'' protocol so user
				overrides intercept; default ``object>>__delattr__:''
				falls through to ``___pyAttrDelete___:'' which raises
				AttributeError on miss and removes the slot otherwise.
				Name passed as a Smalltalk String (Python ``str''), not
				a Symbol — user override checks like ``name == 'x'''
				are str-vs-str in Python.  Recorded against the target, as
				the subscript's is."
				target ___mapOperationOn___: aStream during: [
					target value printSmalltalkWithParenthesisOn: aStream.
					aStream nextPutAll: ' @env1:__delattr__: ''';
						nextPutAll: target ___mangledAttr___;
						nextPutAll: ''''].
				aStream nextPut: $..
			] ifFalse: [
				(target isKindOf: NameAst) ifTrue: [target ___mapOperationOn___: aStream during: [
					"Recorded against the target, as the others are (#2359).

					``nonlocal __class__; del __class__'' inside a METHOD.
					CPython's ``__class__'' is a cell every method of the class
					SHARES, so this empties that cell rather than unbinding
					anything local: afterwards every method's ``__class__'' read
					raises NameError and every zero-argument ``super()'' in the
					class reports ``empty __class__ cell'' -- in methods that did
					no deleting, and on every later call.

					Grail compiled it as a local delete, declaring a fresh
					``__class__'' temp and nilling it, which no read ever
					consulted: the statement was a no-op and a following
					``super()'' handed back a working proxy (test_super's
					test_obscure_super_errors).

					The ``nonlocal'' declaration is required and is not a
					formality -- without it CPython makes the name local to the
					def, so the delete raises UnboundLocalError and the cell is
					untouched.  Guarded on the class context as well, since a
					``__class__'' outside a class has no cell to empty and keeps
					the ordinary local branch below."
					(target id asSymbol == #'__class__'
						and: [CallAst classBodyRuntimeClass == nil
						and: [CallAst classBeingCompiled notNil
						and: [CallAst inClassBodyValueEmit ~~ true
						and: [CallAst ___functionDeclaresNonlocal___: #'__class__']]]])
						ifTrue: [
							CallAst ___printClassObjectOn___: aStream.
							aStream nextPutAll: ' @env1:___grailClearClassCell___.'
						] ifFalse: [
					"``nonlocal x; del x'' inside a method of a METHOD-LOCAL class:
					x is an ENCLOSING FUNCTION'S local reached past the class, so it
					has no temp here to nil -- the local branch below emitted
					``x := nil'' against an undeclared identifier, the whole method
					failed to compile, and ___compileMethodCatchingErrors___ turned
					it into a stub raising ``codegen gap'' when CALLED.  Measured on
					``def f(): class C: def clear(self): nonlocal x; del x'' followed
					by a read of x: NameError on both arms where CPython raises
					UnboundLocalError.

					The write half already knows the answer: a store to such a name
					goes through the setter block the enclosing frame handed the
					class (AssignAst's ___classCellSetter___ branch).  A DELETE is
					that store with nil -- and nil is what an unbound local holds, so
					the enclosing scope's own read guard (``ifNil: [UnboundLocalError
					___signalUnbound___: #x]'') raises the right error afterwards
					without a second mechanism.  Checked BEFORE the class-body and
					module branches, exactly as the assignment checks it.

					The cell is READ before the nil goes in, and the value dropped.
					Deleting a name that is already unbound is an error in CPython
					(DELETE_DEREF's ``cannot access free variable''), and the read
					raises exactly that; writing nil alone let ``del x'' succeed
					twice (#2583)."
					(((CallAst classBeingCompiled notNil)
						and: [CallAst classBodyRuntimeClass == nil
						and: [CallAst inClassBodyValueEmit ~~ true
						and: [target ___enclosingFunctionLocalBeyondClass___: target id]]])
						or: [target ___classBodyNonlocalBeyondClass___: target id])
						ifTrue: [
							CallAst addCapturedClassName: target id.
							CallAst addCapturedWriteName: target id.
							aStream
								nextPutAll: (CallAst ___classCellReadOf___: target id);
								nextPutAll: '. ';
								nextPutAll: (CallAst ___classCellSetterOf___: target id);
								nextPutAll: ' value: nil.'
						] ifFalse: [
					"``del x'' in a CLASS BODY.  CPython's is DELETE_NAME on the
					body's own namespace: it unbinds the class attribute, raises
					NameError when nothing there is bound, and never reaches the
					enclosing function local or module global of the same name.

					Grail compiles a class body structurally, and a DeleteAst
					yields no attribute pair, so the whole statement used to be
					DROPPED -- ``class C: x = 1; del x'' left C.x == 1 and
					reported nothing.  Nor could the branches below stand in: the
					module one binds the wrong scope, and the function-local one
					(``x := nil'') would nil an ENCLOSING def's temp, which is
					precisely the binding CPython leaves alone
					(testClassNamespaceOverridesClosure asserts the outer x is
					still 42 after the class body deletes its own).

					classBodyRuntimeClass is set by ClassDefAst only around
					class-body-level statements, which is exactly the scope this
					applies to; a ``del'' inside a method compiles under no such
					flag and keeps the local branch.

					A name the body declared ``global'' or ``nonlocal'' is not the
					class's to unbind (#2353): it takes the module or local branch,
					as the store of it does."
					((CallAst classBodyRuntimeClass notNil
						and: [(target ___classBodyScopeDeclares___: target id) not])
							ifTrue: [CallAst classBodyRuntimeClass]
							ifFalse: [nil]) ifNil: [
					(self isModuleScopeTarget: target) ifTrue: [
						"Phase A: `del name` at module scope truly removes
						the binding from the module instance's dynamic-
						instVar storage.  A subsequent read probes
						``self dynamicInstVarAt: ifAbsent: [NameError]''
						and raises Python's NameError on miss — matching
						CPython's module-scope semantics for ``del x''.  So
						does the delete itself when nothing binds the name
						(module >> ___deleteGlobal___:)."
						aStream nextPutAll: self ___moduleStoreReceiverExpr___;
							nextPutAll: ((self ___deletesOwnTopLevelDef___: target)
								ifTrue: [' @env1:___deleteOwnDef___: #''']
								ifFalse: [' @env1:___deleteGlobal___: #''']);
							nextPutAll: (NameAst ___bindingKeyFor___: target id);
							nextPutAll: '''.'.
					] ifFalse: [
						"Function-local `del name` → nil the Smalltalk
						temp.  NameAst wraps subsequent reads in an
						``ifNil: [UnboundLocalError
						___signalUnbound___: #name]'' guard, so a
						post-del read raises UnboundLocalError naming
						the variable.

						A RESERVED name is nilled under its TRANSPORT
						identifier (``_self''), the temp the parameter lives in
						once the body rebinds it -- ``self := nil'' is not
						Smalltalk, and the whole method failed to compile.
						anyio's TaskHandle._run_coro ends ``del self  # Break the
						reference cycle'', so no anyio task could be spawned.

						The temp is checked first: CPython's DELETE_FAST and
						DELETE_DEREF raise when the binding is already empty
						(Python/bytecodes.c:1856-1867, 1883-1893), with a read's
						error (Python/ceval.c:3485-3499) -- so the guard is a
						read's.  At the top of an exec()'s code the temp is the
						exec's scope slot, and DELETE_NAME's NameError applies.
						A ``global'' declaration there reaches the scope through
						its handle, as the store does (AssignAst, NameError class
						>> ___storeDoitGlobal___:value:scope:)."
						(ModuleAst compilingDoitScope notNil
							and: [target ___nearestEnclosingScopeDeclaresGlobal___: target id])
							ifTrue: [
								aStream
									nextPutAll: 'NameError @env0:___deleteDoitGlobal___: ''';
									nextPutAll: (NameAst ___bindingKeyFor___: target id);
									nextPutAll: ''' scope: ___pyGlobals___.']
							ifFalse: [
								| identifier |
								identifier := (FunctionDefAst isSmalltalkReservedIdentifier: target id)
									ifTrue: [NameAst ___transportIdentifierFor___: target id]
									ifFalse: [target id].
								aStream
									nextPutAll: identifier;
									nextPutAll: ' ifNil: [';
									nextPutAll: (self ___unboundDeleteSignalSourceFor___: target);
									nextPutAll: ']. ';
									nextPutAll: identifier;
									nextPutAll: ' := nil.']
					]] ifNotNil: [:clsName |
						aStream nextPutAll: clsName;
							nextPutAll: ' @env1:___classBodyDefinitionalDelete___: #''';
							nextPutAll: target ___mangledId___;
							nextPutAll: '''.']]]]
				] ifFalse: [
					self error: 'del for ', target class name, ' is not yet supported'
				]
			]
		].
		aStream lf.
	].

]

{ #category : 'Grail-Accessing' }
DeleteAst >> targets [
	^ targets

]

{ #category : 'Grail-other' }
DeleteAst >> targets: newValue [
	targets := newValue

]

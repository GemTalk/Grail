Extension { #name : 'PyAnnotate' }

{ #category : 'Grail-Annotations' }
PyAnnotate class >> ___annotateFormat___: positional kw: kwargs name: aQualname [
	"The prologue of every compiler-generated annotate function: CPython's
	argument binding for its signature ``(format, /)'', then its
	``if format > VALUE_WITH_FAKE_GLOBALS: raise NotImplementedError''
	(Python/codegen.c, codegen_setup_annotations_scope).  Answers the format.

	So FORWARDREF (3) and STRING (4) are refused, as CPython's generated
	function refuses them, and a format that does not compare with 2 raises
	the comparison's own TypeError (``annotate(None)'').  Anything that
	compares as not greater -- VALUE, VALUE_WITH_FAKE_GLOBALS, 0, True --
	evaluates.  test_type_annotations' test_module and
	test_generated_annotate call the function directly and check both.

	Grail's generated functions CAN answer FORWARDREF and STRING themselves
	(___annotationValue___:source:format:names:), which CPython's cannot: it
	re-runs their code under fake globals instead, and Grail has no code
	object to re-run.  Only annotationlib and functools.singledispatch ask for
	that, with the private stand-ins ___nativeFormatFor___:format: hands out,
	and those pass here untouched.

	In ONE place at the top, not per annotation: an annotate function under
	``from __future__ import annotations'' holds source strings and never
	reaches ___annotationValue___:..., and CPython's refuses there too.
	aQualname is the function's, for the messages, which CPython words with
	it."

	| count fmt |
	count := positional @env0:size.
	count @env0:> 1 ifTrue: [
		^ TypeError ___signal___: (aQualname @env0:, '() takes 1 positional argument but '
			@env0:, count @env0:printString @env0:, ' were given')].
	kwargs @env0:== nil ifFalse: [
		kwargs @env0:keysDo: [:k |
			^ TypeError ___signal___: ((k @env0:asString @env0:= 'format')
				ifTrue: [aQualname @env0:, '() got some positional-only arguments passed as keyword arguments: ''format''']
				ifFalse: [aQualname @env0:, '() got an unexpected keyword argument '''
					@env0:, k @env0:asString @env0:, ''''])]].
	count @env0:= 0 ifTrue: [
		^ TypeError ___signal___: aQualname
			@env0:, '() missing 1 required positional argument: ''format'''].
	fmt := positional @env0:at: 1.
	(self ___isNativeFormat___: fmt) ifTrue: [^ fmt].
	(fmt ___cmpGt___: 2) ___isTruthy___ ifTrue: [^ NotImplementedError ___signal___: ''].
	^ fmt

]

{ #category : 'Grail-Annotations' }
PyAnnotate class >> ___annotationRan___: anIndex in: aRecord [
	"Did the annotation numbered anIndex run?  The annotate function asks
	``anIndex in __conditional_annotations__'' (Python/codegen.c, CONTAINS_OP),
	so the record need not be a set by then: a list holding the index
	answers true, and an int raises ``argument of type 'int' is not a
	container or iterable''."

	^ (aRecord ___pyContains___: anIndex) ___isTruthy___

]

{ #category : 'Grail-Annotations' }
PyAnnotate class >> ___annotationValue___: aBlock source: aString format: aFormat [
	"___annotationValue___:source:format:names:, for an annotation that reads no
	enclosing function's names."

	^ self ___annotationValue___: aBlock source: aString format: aFormat names: #()

]

{ #category : 'Grail-Annotations' }
PyAnnotate class >> ___annotationValue___: aBlock source: aString format: aFormat names: namePairs [
	"ONE annotation, rendered in one of PEP 649's formats.  The annotate
	functions FunctionDefAst emits call this per annotated parameter, and
	per return annotation.

	aBlock evaluates the annotation EXPRESSION in the def's enclosing
	scope; aString is the same expression's source text, computed at
	codegen by ___annotationSourceString___.

	aFormat is what the function's prologue (___annotateFormat___:kw:name:)
	let through: a private stand-in, or a format CPython's function evaluates.

	  VALUE, and anything     evaluate.  A name bound nowhere raises
	  the prologue passes     NameError, which is what CPython reports for
	                          ``def f() -> nonexistent'' when the
	                          annotations are read.
	  STRING's stand-in       the source text, never evaluated -- so this
	                          format works for any annotation at all.
	  FORWARDREF's stand-in   evaluate, but a failed evaluation yields the
	                          marker ``('__grail_forwardref__', source,
	                          block)'' rather than raising.  The block rides
	                          along as the ForwardRef's evaluator -- Grail's
	                          stand-in for CPython's __cell__, so a closure
	                          variable bound after the def still resolves.
	                          annotationlib.get_annotations turns each marker
	                          into a ForwardRef; doing the substitution THERE
	                          keeps ForwardRef a plain Python class and keeps
	                          this method from having to build Python objects
	                          from Smalltalk.

	The stand-ins are compared by IDENTITY, so a Format member -- a Python int
	subclass, which a Smalltalk ``='' with 4 answers false for -- needs no
	normalising here any more: a caller's Format.STRING never arrives, since the
	prologue refuses it.

	namePairs alternates a name the annotation reads from an ENCLOSING FUNCTION
	with a block reading it (FunctionDefAst >> ___annotationEnclosingNamesIn___:).
	A failed FORWARDREF evaluation carries them as a fourth element, a callable
	answering the ones bound now, which annotationlib binds when it partially
	evaluates the source -- CPython reads them from the annotate function's
	closure cells.

	Evaluating per-annotation rather than per-dict is what gives
	FORWARDREF its per-KEY granularity: ``def f(a: int) -> nonexistent''
	must answer a resolved ``int'' alongside a ForwardRef for the return,
	which a single dict-building block that raised partway could not do."

	aFormat == self ___stringFormat___ ifTrue: [^ aString].
	aFormat == self ___forwardRefFormat___ ifTrue: [
		"ANY Python exception, not only NameError: CPython's FORWARDREF answers a
		 ForwardRef for an annotation whose evaluation fails for any reason --
		 ``obj.missing'' (AttributeError), ``1 + int'' (TypeError) -- because its
		 fake globals turn every name, closure cells included, into a stringifier
		 that cannot fail.  Catching NameError alone let the others escape
		 (test_annotationlib test_partial_evaluation_cell)."
		^ [aBlock @env0:value]
			@env0:on: (Python @env0:at: #'Exception')
			do: [:ex |
				ex @env0:return:
					(tuple @env0:withAll:
						({ '__grail_forwardref__' . aString .
							"The def-closure shape, so Python can CALL it: a bare
							 zero-argument block is not a Python callable."
							[:positional :kwargs | aBlock @env0:value] }
						@env0:, (namePairs @env0:isEmpty
							ifTrue: [#()]
							ifFalse: [{ [:positional :kwargs |
								self ___enclosingNamesFrom___: namePairs] }])))]].
	^ aBlock @env0:value

]

{ #category : 'Grail-Annotations' }
PyAnnotate class >> ___enclosingNamesFrom___: namePairs [
	"A dict of the enclosing functions' names an annotation reads that are
	bound now: each block of namePairs that answers.  One still unbound raises
	(NameError, ``cannot access free variable'') and is left out, so it stays
	a ForwardRef in the partial evaluation, as an empty cell does in CPython."

	| d |
	d := dict @env0:new.
	1 @env0:to: namePairs @env0:size by: 2 do: [:i |
		[d @env1:__setitem__: (namePairs @env0:at: i)
			_: (namePairs @env0:at: i @env0:+ 1) @env0:value]
			@env0:on: (Python @env0:at: #'Exception')
			do: [:ex | ex @env0:return: nil]].
	^ d

]

{ #category : 'Grail-Annotations' }
PyAnnotate class >> ___forwardRefFormat___ [
	"The private stand-in for Format.FORWARDREF that a generated annotate
	function answers natively (___nativeFormatFor___:format:).  A Symbol, so
	identity tells it from any int, enum member or str a caller passes."

	^ #'___grailAnnotateForwardRef___'

]

{ #category : 'Grail-Annotations' }
PyAnnotate class >> ___isNativeFormat___: aFormat [
	"Is aFormat one of the private stand-ins for FORWARDREF and STRING?"

	^ (aFormat == self ___forwardRefFormat___) @env0:or: [aFormat == self ___stringFormat___]

]

{ #category : 'Grail-Annotations' }
PyAnnotate class >> ___nativeFormatFor___: anAnnotate format: aFormat [
	"What to call anAnnotate with to have it answer aFormat itself: the private
	stand-in for FORWARDREF or STRING when anAnnotate is a compiler-generated
	annotate function (ExecBlock >> ___pyAnnotateNamed___: marks those) and
	aFormat is one of the two.  nil for anything else, which the caller then
	calls with aFormat as it is.

	A hand-written annotate function never gets a stand-in: it is handed the
	format it was asked for, as CPython hands it."

	| fmt |
	(anAnnotate @env0:isKindOf: ExecBlock) ifFalse: [^ nil].
	((ExecBlockAttrs @env0:slotAt: anAnnotate attr: '___generatedAnnotate___') == true)
		ifFalse: [^ nil].
	fmt := [aFormat __index__] @env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	fmt @env0:= 3 ifTrue: [^ self ___forwardRefFormat___].
	fmt @env0:= 4 ifTrue: [^ self ___stringFormat___].
	^ nil

]

{ #category : 'Grail-Annotations' }
PyAnnotate class >> ___recordAnnotation___: anIndex in: aRecord [
	"Note that the annotation numbered anIndex ran, in aRecord: a scope's
	``__conditional_annotations__'', which user code can rebind.  CPython's
	SET_ADD checks for an exact set (gh-154902, 3.14.8) and raises ``'int'
	object is not a set'', naming the type as %T does; a set subclass is
	refused too.  Grail sent the record add: unchecked, and a rebound one
	stopped the program with a MessageNotUnderstood no except could catch.

	An index already there is not added again.  That is an app's re-run over
	committed globals, where the record outlives the run (module >>
	___storeAnnotate___:, docs/App_Namespaces_Design.md section 5.2)."

	(aRecord @env0:class @env0:== set) @env0:ifFalse: [
		^ TypeError ___signal___: ('''' @env0:, (ByteArray ___pyQualifiedTypeNameOf___: aRecord)
			@env0:, ''' object is not a set')].
	(aRecord @env0:includes: anIndex) @env0:ifFalse: [aRecord @env0:add: anIndex]

]

{ #category : 'Grail-Annotations' }
PyAnnotate class >> ___stringFormat___ [
	"The private stand-in for Format.STRING -- see ___forwardRefFormat___."

	^ #'___grailAnnotateString___'

]

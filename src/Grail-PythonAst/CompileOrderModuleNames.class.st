"
The names a compile() result's code takes by name -- its ``co_names'' (#4148).

Such code is a module's: nothing in it is a fast local, a cell or a free
variable, so every name it mentions is taken by name, the target of an
inlined comprehension excepted (PEP 709).  The walk is CompileOrderNames' over
the whole of the source, and adds what CPython's compiler puts into a module's
code itself (Python/codegen.c, _PyCodegen_Module, codegen_body and
codegen_annassign):

  * ``__conditional_annotations__'' before anything else, when the module
    annotates any target outside a def or a class;
  * ``__doc__'', the store of an exec source's docstring, unless the optimize
    level drops docstrings;
  * ``__annotate__'' after everything else, when a simple name is annotated;
  * ``__annotations__'' at each annotation of a simple name, in place of
    ``__annotate__'', under ``from __future__ import annotations''.

The walk needs the tree the parser answers for a tree
(ModuleAst class >> parseSourceForAst:evalInput:), not the one Grail compiles:
there a generic def, class or type alias is rewritten, and an f-string's
format spec is a call.

A name is loaded with LOAD_NAME here, which is neither of the two operations
inspect.getclosurevars reads, so its kind is 0; an attribute's load is 2 as in
a function.

Instance variables:
annotated  - has the module annotated a target outside a def or a class?
deferred   - is one of those a simple name, so that the module has an
             ``__annotate__''?
future     - does ``from __future__ import annotations'' begin the module?
captures   - the names the pattern being walked captures, which a case stores
             once the whole pattern has matched; nil outside a pattern
"
Class {
	#name : 'CompileOrderModuleNames',
	#superclass : 'CompileOrderNames',
	#instVars : [
		'annotated',
		'deferred',
		'future',
		'captures'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-co_names' }
CompileOrderModuleNames class >> namesOfSource: aText mode: aMode optimize: aLevel [
	"The co_names of the code compile() made from aText in aMode -- #exec,
	#eval or #single -- at aLevel, and how it loads each: a pair as
	CompileOrderNames class >> namesOf: answers.

	The text is parsed again, which is why PyCode >> ___namesPair___ asks only
	when co_names is read.  It compiled before, and warned then, so this parse
	is quiet; and it can run in the middle of another compile, so what the
	parse leaves in the session is put back."

	| temps builtin savedSource savedLevel savedForAst module |
	temps := SessionTemps current.
	builtin := (Python at: #'builtins') @env1:instance.
	savedSource := AbstractNode ___currentModuleSource___.
	savedLevel := builtin @env1:___grailOptimizeLevel___.
	savedForAst := temps at: #'GrailParsingForAst' otherwise: nil.
	^ [
		temps at: #'GrailParsingForAst' put: true.
		temps at: #'GrailParsingQuietly' put: true.
		builtin @env1:___grailOptimizeLevel___: aLevel.
		module := ModuleAst parseSourceForAst: aText evalInput: aMode asSymbol == #'eval'.
		module setParent: nil.
		self new namesOfModule: module mode: aMode asSymbol]
			ensure: [
				temps removeKey: #'GrailParsingQuietly' ifAbsent: [nil].
				savedForAst isNil
					ifTrue: [temps removeKey: #'GrailParsingForAst' ifAbsent: [nil]]
					ifFalse: [temps at: #'GrailParsingForAst' put: savedForAst].
				builtin @env1:___grailOptimizeLevel___: savedLevel.
				AbstractNode ___currentModuleSource___: savedSource]

]

{ #category : 'Grail-co_names' }
CompileOrderModuleNames >> isGlobal: anId [
	"Every name is, but an inlined comprehension's target while it runs."

	^ (claimed includes: anId) not

]

{ #category : 'Grail-co_names' }
CompileOrderModuleNames >> name: anId spelled: aString load: isLoad [
	"A module takes a name with LOAD_NAME or STORE_NAME: kind 0."

	super name: anId spelled: aString load: false

]

{ #category : 'Grail-co_names' }
CompileOrderModuleNames >> namesOfModule: aModuleAst mode: aMode [
	"See the class-side namesOfSource:mode:optimize:.  Interactive code keeps
	a leading string as an expression to display, and an eval source is one
	expression, so only #exec has a docstring."

	scope := aModuleAst.
	names := OrderedCollection new.
	kinds := Dictionary new.
	claimed := IdentitySet new.
	annotated := false.
	deferred := false.
	future := aModuleAst ___hasFutureAnnotations___.
	(aMode == #'exec' and: [aModuleAst ___docString___ notNil
			and: [aModuleAst ___grailOptimizeLevel___ < 2]])
		ifTrue: [self record: '__doc__' kind: 0].
	self visit: aModuleAst body body.
	annotated ifTrue: [
		names remove: '__conditional_annotations__' ifAbsent: [nil].
		names addFirst: '__conditional_annotations__'.
		kinds at: '__conditional_annotations__' put: 0].
	deferred ifTrue: [self record: '__annotate__' kind: 0].
	^ { names asArray. (names collect: [:n | kinds at: n]) asArray }

]

{ #category : 'Grail-co_names' }
CompileOrderModuleNames >> noteSymbol: aSymbol [
	"A name a pattern captures is stored once the whole pattern has matched,
	after the names the rest of the pattern loads
	(Python/codegen.c, codegen_pattern_helper_store_name)."

	captures isNil ifTrue: [^ super noteSymbol: aSymbol].
	aSymbol isNil ifFalse: [captures add: aSymbol]

]

{ #category : 'Grail-co_names' }
CompileOrderModuleNames >> visit: aNode [
	"CompileOrderNames' walk, with the two nodes a module treats differently: a
	case, whose captures come after its pattern; and a generic class, whose
	bases are evaluated in its type parameters' scope rather than here."

	(aNode isKindOf: MatchCaseAst) ifTrue: [ | captured |
		captures := OrderedCollection new.
		self visit: aNode pattern.
		captured := captures.
		captures := nil.
		captured do: [:each | self noteSymbol: each].
		^ self visit: aNode guard; visit: aNode body].
	((aNode isKindOf: ClassDefAst)
			and: [(aNode type_params ifNil: [#()]) isEmpty not]) ifTrue: [
		self visitDecorators: aNode decorator_list.
		^ self noteSymbol: aNode name].
	^ super visit: aNode

]

{ #category : 'Grail-co_names' }
CompileOrderModuleNames >> visitAnnAssign: aNode [
	"The assignment as anywhere, then the annotation.  Of a simple name it is
	kept for ``__annotate__'', or under the annotations future stored in
	``__annotations__'' here; of any other target it is not evaluated at all."

	super visitAnnAssign: aNode.
	annotated := true.
	aNode ___isSimpleAnnotation___ ifFalse: [^ self].
	future
		ifTrue: [self record: '__annotations__' kind: 0]
		ifFalse: [deferred := true]

]

"The names a module body binds, in the order it binds them: the order in which
CPython's ``exec'' adds them to the dict it was given (#3789).

The walk is CompileOrderLocals', in compile order and within the one scope, but
only a store counts.  It follows the source, not the run: names bound in the two
branches of an ``if'' are listed in the order they are written, and a loop's
second pass adds nothing new.  A name that only a function binds, which it
declares ``global'', comes after those, in the order of the declarations."
Class {
	#name : 'CompileOrderBindings',
	#superclass : 'CompileOrderLocals',
	#category : 'Grail-Parser'
}

{ #category : 'Grail-Order' }
CompileOrderBindings class >> bindingsOf: aModuleAst [
	"The names in aModuleAst body variables, an Array of Symbols."

	^ self new bindingsOf: aModuleAst

]

{ #category : 'Grail-Order' }
CompileOrderBindings >> bindingsOf: aModuleAst [

	| left out take |
	left := IdentitySet withAll: aModuleAst body variables.
	left size < 2 ifTrue: [^ left asArray].
	order := OrderedCollection new.
	spelling := IdentityDictionary new.
	comprehensionTargets := IdentitySet new.
	plainNames := IdentitySet new.
	self visit: aModuleAst body body.
	out := OrderedCollection new.
	take := [:id | (left includes: id) ifTrue: [left remove: id. out add: id]].
	order do: [:meeting | take value: meeting key].
	left isEmpty ifFalse: [ | declared |
		declared := OrderedCollection new.
		ModuleAst collectGlobalNamesFrom: aModuleAst into: declared.
		declared do: take].
	out addAll: left.
	^ out asArray

]

{ #category : 'Grail-co_varnames' }
CompileOrderBindings >> noteName: aNameAst [
	"Only a store binds."

	(aNameAst ctx isKindOf: StoreAst) ifTrue: [super noteName: aNameAst]

]

{ #category : 'Grail-co_varnames' }
CompileOrderBindings >> noteTargetNamesIn: aTarget [
	"A comprehension's target is no name of the module's."

]

{ #category : 'Grail-co_varnames' }
CompileOrderBindings >> visitComprehension: aComprehension elements: elements [
	"A walrus in a comprehension binds the module's name; the targets do not."

	aComprehension generators do: [:g | self visit: g iter; visit: g ifs].
	self visit: elements

]

"What a module slot holds for a top-level ``def'' whose statement has not run
yet (#2166): the name is NOT BOUND, as in CPython, where a def is an ordinary
statement that binds its name when it executes.

A top-level def's FUNCTION is a method of the module class, compiled before
the body runs, and an absent slot means ``call or wrap that method'' -- so
without this the name existed from the first line of the body.  The module
body's first act stores one of these in the slot of every top-level def
name (module >> ___markDefsUnbound___:), and each def statement removes it
(module >> ___bindModuleDef___:).  After the body the slots are as they were
before, so a module-function call costs nothing extra.

* A bare CALL reads the slot, finds it not nil, and calls it
  (CallAst >> printModuleSelfSendOn:): ___pyCallValue___:kw: resolves the
  name as a builtin, or raises NameError, as CPython's LOAD_NAME /
  LOAD_GLOBAL would.  So ``len(x)'' above a later ``def len'' still calls
  the builtin, and ``f()'' above ``def f'' raises.
* A READ that finds one treats the name as unbound: ___globalAt___:otherwise:,
  a module attribute load, globals(), dir() and the rest (docs in each).

ONE CLASS, AN INSTANCE PER NAME: the call is all the marker sees, so it has to
know whose name it stands for.  Readers ask ___isGrailUnboundDef___ (Object
answers false), one send on a slot hit.

Instance variables:
* ``name'' -- the Symbol of the def it stands for."
Class {
	#name : 'GrailUnboundDef',
	#superclass : 'Object',
	#instVars : [
		'name'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
GrailUnboundDef class >> named: aSymbol [
	^ self new ___setName___: aSymbol

]

{ #category : 'Grail-Testing' }
GrailUnboundDef >> ___isGrailUnboundDef___ [
	^ true

]

{ #category : 'Grail-Accessing' }
GrailUnboundDef >> ___name___ [
	^ name

]

{ #category : 'Grail-Resolution' }
GrailUnboundDef >> ___resolvedGlobal___ [
	"What the name means while its def has not run: the builtin of that name
	when there is one (a ``def len'' lower in the file does not change what
	``len'' means above it), else CPython's NameError, ``name 'f' is not
	defined''.  Object answers itself: what a read of a module slot found
	is the value, unless it is one of these (NameAst >>
	___emitModuleFunctionReadWith___:)."

	^ NameError ___resolveBuiltinOrSignal___: name asString

]

{ #category : 'Grail-Accessing' }
GrailUnboundDef >> ___setName___: aSymbol [
	name := aSymbol

]

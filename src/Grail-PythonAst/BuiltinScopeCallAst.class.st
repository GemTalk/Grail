"A zero-argument call of the BUILTIN ``globals'' or ``locals'' that the
source did not write: the namespace arguments ___classBodyEvalExecCall___ gives
a bare ``eval(src)'' / ``exec(src)'' in a class body, which CPython reads from
the frame whatever the program has bound to those names.

So it is always the builtin's rewrite: a binding of ``globals'' or ``locals''
in the class body or the module does not make it an ordinary call
(___scopeCallNameIsBound___), and no module slot is probed for it
(___scopeCallProbeName___), as it would be for a call the source wrote (#2374).

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode(beginLine beginColumn endLine endColumn)
      ExpressionAst
        CallAst(func args keywords)
          BuiltinScopeCallAst
"
Class {
	#name : 'BuiltinScopeCallAst',
	#superclass : 'CallAst',
	#category : 'Grail-Parser'
}

{ #category : 'Grail-scoping' }
BuiltinScopeCallAst >> ___scopeCallNameIsBound___ [
	"Never: the frame's own namespace, not whatever the name holds."

	^ false

]

{ #category : 'Grail-scoping' }
BuiltinScopeCallAst >> ___scopeCallProbeName___ [
	"None: no module binding can stand in for the frame's namespace."

	^ nil

]

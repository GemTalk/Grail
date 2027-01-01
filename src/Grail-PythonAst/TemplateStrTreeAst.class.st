"https://docs.python.org/3/library/ast.html#ast.TemplateStr

A t-string as ast.parse answers it: its literal text as Constants, and an
InterpolationAst per field.  Only a parse for a tree builds one; compiled code
has a TemplateStrAst, the call that makes the template.

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode(beginLine beginColumn endLine endColumn)
      ExpressionAst
        JoinedStrAst(values)
          TemplateStrTreeAst

"
Class {
	#name : 'TemplateStrTreeAst',
	#superclass : 'JoinedStrAst',
	#category : 'Grail-Parser'
}

{ #category : 'Grail-node construction' }
TemplateStrTreeAst class >> from: aJoinedStr [
	^ self new
		values: aJoinedStr values;
		from: aJoinedStr to: aJoinedStr;
		yourself

]

{ #category : 'Grail-ast' }
TemplateStrTreeAst >> ___pythonAstClassName___ [
	^ 'TemplateStr'

]

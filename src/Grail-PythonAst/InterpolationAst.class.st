"https://docs.python.org/3/library/ast.html#ast.Interpolation

A field of a t-string, as ast.parse answers it: a FormattedValue with the
field's source text.  Only a parse for a tree builds one (TemplateStrTreeAst).

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode(beginLine beginColumn endLine endColumn)
      ExpressionAst
        FormattedValueAst(value conversion format_spec)
          InterpolationAst(str)

"
Class {
	#name : 'InterpolationAst',
	#superclass : 'FormattedValueAst',
	#instVars : [
		'str'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-node construction' }
InterpolationAst class >> from: aFormattedValue source: aString [
	"aFormattedValue as the field of a t-string whose expression is written
	aString."

	^ self new
		value: aFormattedValue value;
		conversion: aFormattedValue conversion;
		format_spec: aFormattedValue format_spec;
		str: aString;
		from: aFormattedValue to: aFormattedValue;
		yourself

]

{ #category : 'Grail-accessing' }
InterpolationAst >> str [
	^ str

]

{ #category : 'Grail-accessing' }
InterpolationAst >> str: aString [
	str := aString

]

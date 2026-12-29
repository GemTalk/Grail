"Which class-body defs #2840's rule binds as values (ClassDefAst >>
___classBodySeesItsLocals___, ___classBodyValueBindings___).

Every top-level def of a body that calls locals(), a no-argument vars(), or a
one-argument eval() or exec() in its own scope, dunder and sunder ones
included (#3035).
Nothing else changes: a plain body, a method's own locals(), a lambda's, a
comprehension's, one in a def's header, an exec() given its own namespace,
vars(x) and a metaclass keyword leave every def a method of the class."
Class {
	#name : 'ClassBodySeesItsLocalsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
ClassBodySeesItsLocalsTestCase >> testABodyCallingThemBindsItsDefsAsValues [

	#('exec(''del f'')' 'eval(''1'')' 'locals()' 'ns = locals()'
	  'locals().pop(''f'')' 'vars()' 'del vars()[''f'']') do: [:call |
		self
			assert: (self valueBoundDefsOf: 'class C:
    def f(self): pass
    def g(self): pass
    ' , call , '
')
			equals: #('f' 'g')]

]

{ #category : 'Grail-Tests' }
ClassBodySeesItsLocalsTestCase >> testADunderOrSunderDefIsAValueToo [
	"An enum finds its __new__ or _missing_ as a value too (#3035), so a
	dunder or sunder def is no exception."

	self
		assert: (self valueBoundDefsOf: 'class C:
    def __init__(self): pass
    def __new__(cls): pass
    def _missing_(cls, v): pass
    def __p(self): pass
    def f(self): pass
    locals()
')
		equals: #('__init__' '__new__' '__p' '_missing_' 'f')

]

{ #category : 'Grail-Tests' }
ClassBodySeesItsLocalsTestCase >> testOtherBodiesAreUnchanged [

	#('x = 1'
	  'def h(self): return locals()'
	  'k = lambda: locals()'
	  'x = [locals() for i in range(1)]'
	  'def g(self, k=eval(''1'')): pass'
	  '@deco(locals())
    def g(self): pass'
	  'exec(''pass'', {})'
	  'exec(''pass'', globals=None)'
	  'y = vars(object)'
	  'class D:
        locals()') do: [:stmt |
		self
			assert: (self valueBoundDefsOf: 'class C:
    def f(self): pass
    ' , stmt , '
')
			equals: #()].
	self
		assert: (self valueBoundDefsOf: 'class C(metaclass=type):
    def f(self): pass
')
		equals: #()

]

{ #category : 'Grail-Helpers' }
ClassBodySeesItsLocalsTestCase >> valueBoundDefsOf: aSource [
	"The names of the defs the first class of aSource binds as values,
	sorted."

	| tree cls |
	tree := PythonParser parse: aSource.
	tree setParent: nil.
	cls := tree body body detect: [:s | s isKindOf: ClassDefAst].
	^ (cls ___classBodyValueBindings___ collect: [:d | d name asString])
		asSortedCollection asArray

]

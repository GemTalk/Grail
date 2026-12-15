"tests/python/local_class_cell.py: ``__class__'' and zero-argument super() in
the methods of a METHOD-LOCAL class -- in a function, or in another class's
body -- read the class the class statement built, while the class's name
follows its decorators.  Each check agrees with CPython 3.14.

The class statement stores its own cell, keyed by the statement
(CallAst class >> localClassCellKey); it used to share the name-binding cell,
which a decorator's result reached."
Class {
	#name : 'LocalClassCellTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'results'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
LocalClassCellTestCase >> assertAll: names [

	names do: [:name | | result |
		result := results @env1:__getitem__: name.
		self assert: result == true description: name , ' -> ' , result printString]

]

{ #category : 'Grail-Setup' }
LocalClassCellTestCase >> setUp [

	| module |
	importlib @env1:modules removeKey: #'local_class_cell' ifAbsent: [].
	module := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/local_class_cell.py')
		name: 'local_class_cell'.
	results := (module @env1:___pyAttrLoad___: #results) @env1:value: #() value: nil

]

{ #category : 'Grail-Setup' }
LocalClassCellTestCase >> tearDown [

	importlib @env1:modules removeKey: #'local_class_cell' ifAbsent: [].
	results := nil

]

{ #category : 'Grail-Tests' }
LocalClassCellTestCase >> testADecoratorReturningASubclassLeavesDunderClassTheOriginal [
	"A class decorator that answers a subclass W: the class's own methods
	still read the class for ``__class__'', so zero-argument super() in them,
	run on a W instance, goes on to the base instead of back into the method
	it was called from (it recursed until RecursionError).  The class's NAME
	is W, as in CPython."

	self assertAll: #('a_subclassing_decorator_keeps_zero_arg_super_working'
		'a_subclassing_decorator_leaves_dunder_class_the_original'
		'the_class_name_follows_the_decorator' 'the_decorated_result_is_the_subclass'
		'a_class_nested_in_a_class_body_keeps_zero_arg_super_working'
		'a_class_nested_in_a_class_body_reads_its_own_class')

]

{ #category : 'Grail-Tests' }
LocalClassCellTestCase >> testAMetaclassStillDecidesDunderClass [
	"While the metaclass runs, a method it calls reads the class being built;
	a metaclass that answers None leaves ``__class__'' to the class a later
	type() call builds from the namespace, as before (test_super's
	test___class___delayed)."

	self assertAll: #('a_method_run_by_the_metaclass_reads_the_class_being_built'
		'a_metaclass_answering_none_leaves_dunder_class_to_type')

]

{ #category : 'Grail-Tests' }
LocalClassCellTestCase >> testASlotsClassFromAnExistingOneReadsItselfAndTheEnclosingName [
	"``B = dataclass(slots=True)(A)'' in a function: dataclasses re-points the
	cell at B, which B's methods read for ``__class__'' (Object class >>
	___grailRepointClassCell___:to:), while their read of the name A is the
	enclosing function's variable, which still holds A.  The two used to share
	one cell, so the re-point made the name answer B too."

	self assertAll: #('a_slots_class_built_from_an_existing_one_reads_itself'
		'its_methods_still_read_the_enclosing_name')

]

{ #category : 'Grail-Tests' }
LocalClassCellTestCase >> testTwoClassesOfOneNameEachReadTheirOwn [
	"``class B(B)'' in a function: the two classes share a name, and the
	name-keyed cell found through the receiver's chain handed the first B's
	methods the second B.  The statement key tells them apart."

	self assertAll: #('class_b_of_b_each_reads_its_own_class')

]

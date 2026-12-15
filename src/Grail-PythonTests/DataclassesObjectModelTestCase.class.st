"tests/python/dataclasses_object_model.py: the parts of the object model
test_dataclasses reaches -- a property deleter's fdel, the name a
missing-argument error gives, a __setattr__ assigned after the class exists,
built-in callables without annotations, pickling a class type() built, the
__class__ of a slots class built from an existing one, its property
accessors' included, and the class cell dataclasses re-points, found through
a wrapped method or a property's setter or deleter.  Each check in RESULTS agrees with CPython 3.14; each in
GRAIL_ONLY is a deliberate difference CPython is expected to disagree with."
Class {
	#name : 'DataclassesObjectModelTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'testModule'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
DataclassesObjectModelTestCase >> assertAll: names [

	| results |
	results := testModule @env1:___pyAttrLoad___: #RESULTS.
	names do: [:name | | result |
		result := results @env1:__getitem__: name.
		self assert: result == true description: name , ' -> ' , result printString]

]

{ #category : 'Grail-Helpers' }
DataclassesObjectModelTestCase >> assertOnTheIRArmOnly: names [
	"Each check in names agrees with CPython on the IR arm and disagrees on the
	text arm, which reads a module-level class's __class__ by NAME off the
	module (decision D3 of the P4.4 design; ModuleClassesIRTestCase >>
	testClassCellOnTheTextArm).  Pinned per arm, so a text arm that starts
	reading the cell says so."

	| results ir |
	results := testModule @env1:___pyAttrLoad___: #RESULTS.
	ir := importlib ___irCodegenEnabled___.
	names do: [:name | | result |
		result := results @env1:__getitem__: name.
		self assert: (result == true) == ir
			description: name , ' -> ' , result printString , ' with IR ' , ir printString]

]

{ #category : 'Grail-Setup' }
DataclassesObjectModelTestCase >> setUp [

	importlib @env1:modules removeKey: #'dataclasses_object_model' ifAbsent: [].
	testModule := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/dataclasses_object_model.py')
		name: 'dataclasses_object_model'

]

{ #category : 'Grail-Tests' }
DataclassesObjectModelTestCase >> testABuiltinCallableHasNoAnnotations [
	"A wrapper or method descriptor, a builtin function or method and a method
	wrapper have neither __annotate__ nor __annotations__ (BoundMethod and
	UnboundMethod >> ___lacksAnnotations___), so object.__init__ left on a
	``slots=True, init=False'' dataclass has none either."

	self assertAll: #('no_annotate_on_wrapper_descriptor' 'no_annotations_on_wrapper_descriptor'
		'no_annotate_on_builtin_function' 'no_annotations_on_builtin_function'
		'no_annotate_on_method_descriptor' 'no_annotations_on_method_descriptor'
		'no_annotate_on_builtin_method' 'no_annotations_on_builtin_method'
		'no_annotate_on_method_wrapper' 'no_annotations_on_method_wrapper'
		'a_function_keeps_its_annotations' 'slots_init_false_leaves_object_init')

]

{ #category : 'Grail-Tests' }
DataclassesObjectModelTestCase >> testAMissingArgumentErrorNamesTheLiveQualname [
	"A nested def renamed after it is made is reported by its new __qualname__
	(BaseException class >> ___liveQualifiedName___:), as dataclasses' renamed
	__init__ is; one that was not renamed keeps the name its def gave it."

	self assertAll: #('missing_positional_names_the_live_qualname'
		'missing_keyword_only_names_the_live_qualname'
		'an_unrenamed_function_keeps_its_qualname' 'dataclass_init_is_named_for_its_class')

]

{ #category : 'Grail-Tests' }
DataclassesObjectModelTestCase >> testAnAssignedSetattrSeesTheClassesOwnStores [
	"``self.x = v'' in a class's methods goes through a __setattr__ assigned to
	the class later (object >> ___grailForwardSlotSettersToSetattr___:), so a
	frozen dataclass's __post_init__ cannot assign; a hook that stores through
	object.__setattr__ still stores."

	self assertAll: #('assigned_setattr_sees_a_method_store'
		'assigned_setattr_sees_an_augmented_store' 'assigned_setattr_stores_through_object'
		'frozen_post_init_cannot_assign')

]

{ #category : 'Grail-Tests' }
DataclassesObjectModelTestCase >> testAPropertyAccessorAnswersTheSlotsClassAtModuleScope [
	"``B = dataclass(slots=True)(A)'' at module scope: a property's deleter,
	and a decorated property's setter, answer B for __class__ as its getter
	does.  Each compiles under a private selector, the getter's name being
	taken (ClassDefAst >> ___redirectedAccessorNameFor___:), and that kept it
	off the IR path, so it read __class__ by name off the module, where A is.
	The IR build now installs under the same private selector (FunctionDefAst
	>> privateAccessorName).  The text arm still reads by name (D3)."

	self assertOnTheIRArmOnly: #('a_property_deleter_answers_the_slots_class_at_module_scope'
		'a_decorated_property_setter_answers_the_slots_class_at_module_scope')

]

{ #category : 'Grail-Tests' }
DataclassesObjectModelTestCase >> testAPropertyDeleterIsTheDeleterFunction [
	"``foo = property()'' then ``@foo.deleter'' hands the property the method
	the deleter compiled to (FunctionDefAst >> ___decoratorBaseName___): its
	fdel has its own code and runs when called, and a slots dataclass over it
	can be built."

	self assertAll: #('deleter_has_its_code' 'deleter_called_directly'
		'deleter_is_named_for_the_property' 'deleter_code_is_not_the_getters'
		'slots_dataclass_with_a_deleter')

]

{ #category : 'Grail-Tests' }
DataclassesObjectModelTestCase >> testASlotsClassBuiltFromAnExistingClassAnswersItself [
	"``B = dataclass(slots=True)(A)'' in a function: dataclasses re-points the
	methods' __class__ cell at B, and B now holds the cell A's class statement
	stored, under that statement's key (Object class >>
	___grailRepointClassCell___:to:), so B's methods and its property answer B
	and zero-argument super() works in them, as at module scope and in the
	decorator form.  Their reads of the NAME A go through a different cell,
	which the re-point leaves alone (tests/python/local_class_cell.py).

	A's methods keep answering A, where CPython's answer B (its two classes
	share one cell).  That is the side effect test_remembered_class's own
	comment calls undesirable, kept deliberately: GRAIL_ONLY, and the
	test_remembered_class entry in scripts/cpython_suite_skips.txt.

	At module scope B answers itself on the IR arm only.  The text arm reads
	a module-level class's __class__ by NAME off the module (decision D3 of
	the P4.4 design; ModuleClassesIRTestCase >> testClassCellOnTheTextArm
	lists the same disagreement for ``repoint_by_hand''), and ``_ModuleA''
	still names A, so B's methods answer A there.  Pinned per arm
	(assertOnTheIRArmOnly:)."

	| grailOnly |
	self assertAll: #('manual_slots_class_answers_itself_in_a_function'
		'manual_slots_class_has_zero_arg_super_in_a_function'
		'manual_slots_property_answers_itself_in_a_function'
		'manual_slots_class_has_zero_arg_super_at_module_scope'
		'decorated_slots_class_answers_itself_in_a_function'
		'decorated_slots_class_has_zero_arg_super_in_a_function').
	self assertOnTheIRArmOnly: #('manual_slots_class_answers_itself_at_module_scope').
	grailOnly := testModule @env1:___pyAttrLoad___: #GRAIL_ONLY.
	#('the_original_class_keeps_answering_itself_in_a_function'
		'the_original_class_keeps_answering_itself_at_module_scope') do: [:name |
			self assert: (grailOnly @env1:__getitem__: name) == true description: name]

]

{ #category : 'Grail-Tests' }
DataclassesObjectModelTestCase >> testATypeBuiltClassPickles [
	"A class make_dataclass or dataclass(slots=True) builds through type()
	pickles at every protocol (_grail_copyreg's and pickle's
	``___pyTypeBuiltClass___''), and one bound under a name other than its own
	is a PicklingError (pickle._grail_name_is_inherited)."

	| names |
	(testModule @env1:___pyAttrLoad___: #'pickling_checks') @env1:value: #() value: nil.
	names := OrderedCollection new.
	0 to: 5 do: [:proto |
		names
			add: 'make_dataclass_pickles_at_protocol_' , proto printString;
			add: 'frozen_slots_pickles_at_protocol_' , proto printString;
			add: 'misnamed_class_is_a_pickling_error_at_protocol_' , proto printString].
	names add: 'type_built_instance_pickles_at_protocol_0'.
	self assertAll: names asArray

]

{ #category : 'Grail-Tests' }
DataclassesObjectModelTestCase >> testTheClassCellIsFoundThroughAWrapperASetterAndADeleter [
	"dataclass(slots=True) re-points the cell it finds through a method's
	co_freevars and __closure__.  A functools.wraps decorator in the class
	body built the class's code table before its class-cell names existed,
	and the table was memoized without the stamp (Behavior >>
	___grailMethodCodeTable___); a property's setter and deleter were recorded
	under the def's name, not their own selectors (CallAst class >>
	___recordClassCellMethod___).  Either way the slots class's methods
	answered the old class: test_dataclasses' test_wrapped and
	test_slots_dunder_class_property_deleter."

	self assertAll: #('a_method_beside_a_wrapped_one_has_the_class_cell'
		'a_wrapped_method_has_the_class_cell' 'a_property_setter_has_the_class_cell'
		'a_property_deleter_has_the_class_cell'
		'decorated_slots_class_reaches_a_wrapped_method_in_a_function'
		'decorated_slots_class_reaches_a_deleter_in_a_function')

]

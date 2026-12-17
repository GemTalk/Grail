Class {
	#name : 'ClosureVariablesBelongToTheFunctionTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
ClosureVariablesBelongToTheFunctionTestCase >> fixtureSummary [
	"Load tests/python/closure_variables_belong_to_the_function.py and answer its summary."

	^ ((importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/closure_variables_belong_to_the_function.py')
		name: 'closure_variables_belong_to_the_function') @env1:___pyAttrLoad___: #SUMMARY) asString

]

{ #category : 'Grail-Tests' }
ClosureVariablesBelongToTheFunctionTestCase >> testAMethodReadsItsOwnVariablesWhateverItRunsOn [
	"A method's closure variables, its parameter defaults and its ``__class__''
	are those of the def statement that made it.  Grail found them from the
	receiver's class up, so a subclass, or the other base of a joined class,
	that had a variable of the same name answered for it.  Each check agrees
	with CPython 3.14.

	Twice: the second load builds each class over the one the first left
	behind."

	importlib @env1:modules removeKey: #'closure_variables_belong_to_the_function' ifAbsent: [].
	2 timesRepeat: [
		self assert: self fixtureSummary equals: '12 checks, 0 disagreeing []'.
		importlib @env1:modules removeKey: #'closure_variables_belong_to_the_function' ifAbsent: []]

]

{ #category : 'Grail-Tests' }
ClosureVariablesBelongToTheFunctionTestCase >> testTheTextArmAgrees [
	"The same on the text arm, where the method names its class through the
	dictionary its compile is given (Behavior >>
	___grailRuntimeCompileDictionaries___:)."

	[importlib ___irCodegenForce___: false.
	self testAMethodReadsItsOwnVariablesWhateverItRunsOn]
		ensure: [importlib ___irCodegenEnabledInvalidate___]

]

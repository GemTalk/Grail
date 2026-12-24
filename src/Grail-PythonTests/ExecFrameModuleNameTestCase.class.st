"A frame that exec() or eval() runs names the module of its globals:
sys._getframemodulename answered None there, because the f_globals method
Smalltalk callers send derived globals from the code's file and ignored the
namespace stored on the frame.  doctest's testfile() and DocFileSuite() then
found no calling module (test_doctest test_testfile, test_DocFileSuite).

The test loads tests/python/exec_frame_module_name.py and compares every
check with CPython's answer."
Class {
	#name : 'ExecFrameModuleNameTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecFrameModuleNameTestCase >> fixtureCheckCount [

	^ 9

]

{ #category : 'Grail-Fixture' }
ExecFrameModuleNameTestCase >> fixtureModuleName [

	^ 'exec_frame_module_name'

]

{ #category : 'Grail-Fixture' }
ExecFrameModuleNameTestCase >> fixturePath [

	^ 'tests/python/exec_frame_module_name.py'

]

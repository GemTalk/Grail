"An import searches the sys.path a program rebound, not the one it replaced.

sys's initialisation seeds sys.path, sys.meta_path, sys.path_hooks and
sys.path_importer_cache as dictionary entries of the sys module, but a
Python assignment such as sys.path = [...] stores a dynamic instVar, which
Python's own read finds first.  The native search read the entries, so a
directory put on a rebound sys.path was never searched, one taken off it
still was, and a rebound sys.path_importer_cache was never filled.
importlib.test.util.import_state, which test_importlib's namespace-package
tests run under, rebinds all four.

The test loads tests/python/sys_path_rebinding.py and compares every check
with CPython's answer."
Class {
	#name : 'SysPathRebindingTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SysPathRebindingTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
SysPathRebindingTestCase >> fixtureModuleName [

	^ 'sys_path_rebinding'

]

{ #category : 'Grail-Fixture' }
SysPathRebindingTestCase >> fixturePath [

	^ 'tests/python/sys_path_rebinding.py'

]

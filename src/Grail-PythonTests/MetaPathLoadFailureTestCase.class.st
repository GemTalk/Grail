"A meta-path loader whose exec_module raises takes its module out of
sys.modules again, that name only, and the binding on its package with it,
as CPython's _load_unlocked does: a package that imported a submodule and
then failed leaves the submodule, and importing the submodule again runs the
package's body again.  importlib.reload() checks its argument as CPython's
does: a TypeError for a non-module, an ImportError for a module sys.modules
does not hold, and a ModuleNotFoundError for a spec-less module no finder
finds.

The test loads tests/python/meta_path_load_failure.py and compares every
check with CPython's answer."
Class {
	#name : 'MetaPathLoadFailureTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MetaPathLoadFailureTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
MetaPathLoadFailureTestCase >> fixtureModuleName [

	^ 'meta_path_load_failure'

]

{ #category : 'Grail-Fixture' }
MetaPathLoadFailureTestCase >> fixturePath [

	^ 'tests/python/meta_path_load_failure.py'

]

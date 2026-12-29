"After a submodule's body runs, the import binds it on the package
sys.modules holds for its parent at that moment, as CPython's
_find_and_load_unlocked does (#3507).  Grail bound it only at registration,
before the body ran, so a body that popped its parent from sys.modules and
imported it again left the new parent without the attribute (test_import's
test_import_from_unloaded_package).  A parent that refuses the attribute now
gives CPython's ImportWarning (test_unwritable_module), where registration
swallowed the error.  Both binds use the setattr builtin on a parent that is
not a module, so a __setattr__ of its class runs: its AttributeError is the
warning, and any other exception propagates.

The test loads tests/python/submodule_binds_on_current_parent.py and compares
every check with CPython's answer: a namespace and a regular package popped by
their submodule, a parent that refuses the attribute, a parent object that
accepts it, parents whose __setattr__ raises AttributeError or TypeError, a
package that replaces itself with an object refusing attributes, a submodule
that replaces itself, and an ordinary submodule."
Class {
	#name : 'SubmoduleBindsOnCurrentParentTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SubmoduleBindsOnCurrentParentTestCase >> fixtureCheckCount [

	^ 9

]

{ #category : 'Grail-Fixture' }
SubmoduleBindsOnCurrentParentTestCase >> fixtureModuleName [

	^ 'submodule_binds_on_current_parent'

]

{ #category : 'Grail-Fixture' }
SubmoduleBindsOnCurrentParentTestCase >> fixturePath [

	^ 'tests/python/submodule_binds_on_current_parent.py'

]

"Four small pieces of CPython's file import machinery that Grail lacked:
FileFinder.invalidate_caches resets _path_mtime to -1; FileFinder.path_hook
takes '' as the current directory; importlib._bootstrap_external._write_atomic
writes a file through a temporary file and os.replace; and
importlib.machinery's deprecated DEBUG_BYTECODE_SUFFIXES and
OPTIMIZED_BYTECODE_SUFFIXES warn and answer BYTECODE_SUFFIXES.  And an
AttributeError escaping a module's __getattr__ gets the name and obj it did not
supply (AttributeError class >> ___callGetattrHook___:name:obj:), as one
escaping a class's __getattr__ already did, so it still suggests a near name.

The test loads tests/python/importlib_finder_gaps.py and compares every check
with CPython's answer."
Class {
	#name : 'ImportlibFinderGapsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ImportlibFinderGapsTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
ImportlibFinderGapsTestCase >> fixtureModuleName [

	^ 'importlib_finder_gaps'

]

{ #category : 'Grail-Fixture' }
ImportlibFinderGapsTestCase >> fixturePath [

	^ 'tests/python/importlib_finder_gaps.py'

]

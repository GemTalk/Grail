"``import os'' puts os.path, posixpath and genericpath in sys.modules, as
CPython's os.py does while it is imported (#3388).  Grail's os is native and
seeded, so they were registered only when os.path was first read.

The test loads tests/python/os_import_registers_os_path.py and compares every
check with CPython's answer.  Run as a script (the fixture gate), its first
import is genericpath, which is the order the registration must not start
posixpath in."
Class {
	#name : 'OsImportRegistersOsPathTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsImportRegistersOsPathTestCase >> fixtureCheckCount [

	^ 8

]

{ #category : 'Grail-Fixture' }
OsImportRegistersOsPathTestCase >> fixtureModuleName [

	^ 'os_import_registers_os_path'

]

{ #category : 'Grail-Fixture' }
OsImportRegistersOsPathTestCase >> fixturePath [

	^ 'tests/python/os_import_registers_os_path.py'

]

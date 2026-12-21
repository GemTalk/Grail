"os.umask sets the file-mode creation mask and answers the previous one
(#2903), and os.mkdir's default mode is CPython's 0o777 (#2913): files and
directories made every way the standard library makes them have the modes
CPython's have under four masks.

The test loads tests/python/os_umask_and_mkdir_mode.py and compares every
check with CPython's answer."
Class {
	#name : 'OsUmaskAndMkdirModeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsUmaskAndMkdirModeTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
OsUmaskAndMkdirModeTestCase >> fixtureModuleName [

	^ 'os_umask_and_mkdir_mode'

]

{ #category : 'Grail-Fixture' }
OsUmaskAndMkdirModeTestCase >> fixturePath [

	^ 'tests/python/os_umask_and_mkdir_mode.py'

]

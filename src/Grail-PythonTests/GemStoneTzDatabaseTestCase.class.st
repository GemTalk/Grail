"The tz database that ships with GemStone is the last place zoneinfo and the
time module look, for a host that has none of its own (#1453)."
Class {
	#name : 'GemStoneTzDatabaseTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
GemStoneTzDatabaseTestCase >> testTimeReadsIt [
	"time looks in the directories zoneinfo's TZPATH names, and a file from the
	last of them, the product's, parses: New York went to daylight time,
	4 hours behind UTC, at 07:00 UTC on 2024-03-10."

	| timeModule roots file bytes table index |
	timeModule := self eval: 'import time
time'.
	roots := timeModule @env1:___tzRoots___.
	self
		assert: (roots collect: [:each | (each copyFrom: 1 to: each size - 1) asString]) asArray
		equals: ((self eval: 'import sysconfig
sysconfig.get_config_var(''TZPATH'')') asString subStrings: ':') asArray.
	file := GsFile openReadOnServer: roots last , 'America/New_York'.
	self assert: file notNil description: 'no America/New_York in ' , roots last.
	bytes := file contents.
	file close.
	table := timeModule @env1:___parseTzFile___: bytes.
	index := (table at: 1) indexOf: 1710054000.
	self assert: index > 0 description: 'no transition at 2024-03-10 07:00 UTC'.
	index := ((table at: 2) at: index) + 1.
	self assert: (((table at: 3) at: 1) at: index) equals: -4 * 3600.
	self assert: (((table at: 3) at: 3) at: index) asString equals: 'EDT'

]

{ #category : 'Grail-Tests' }
GemStoneTzDatabaseTestCase >> testZoneinfoReadsIt [
	"tests/python/gemstone_tz_database.py, with that directory alone on the
	search path."

	| mod bad |
	importlib @env1:modules removeKey: #'gemstone_tz_database' ifAbsent: [].
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/gemstone_tz_database.py'
		name: 'gemstone_tz_database'.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self assert: bad @env1:__repr__ asString equals: '[]'

]

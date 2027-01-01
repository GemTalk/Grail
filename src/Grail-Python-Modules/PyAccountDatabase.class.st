"The system's users and groups, read through libc for the pwd and grp modules.

libc's getpwnam and its kin answer a pointer to a record of their own, which the
next such call fills again, so each record is copied into a struct sequence as
soon as it is answered.  Names and paths are bytes there, decoded as os.fsdecode
decodes them."
Class {
	#name : 'PyAccountDatabase',
	#superclass : 'Object',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Calls' }
PyAccountDatabase class >> ___all___: aNextName rewind: aRewindName close: aCloseName do: aBlock [
	"A list of what aBlock makes of each record of a database."

	| result record |
	result := list new.
	self ___call___: aRewindName with: #().
	[[record := self ___call___: aNextName with: #().
	  record == nil or: [record isNull]] whileFalse: [result add: (aBlock value: record)]]
		ensure: [self ___call___: aCloseName with: #()].
	^ result

]

{ #category : 'Grail-Calls' }
PyAccountDatabase class >> ___call___: aName with: anArray [
	^ (self ___callouts___ at: aName) callWith: anArray

]

{ #category : 'Grail-Calls' }
PyAccountDatabase class >> ___callouts___ [
	"A CCallout wraps per-process C state, so the table lives in SessionTemps,
	as os's descriptor callouts' does."

	^ SessionTemps current
		at: #'Grail_account_callouts'
		ifAbsentPut: [ | lib d |
			lib := CLibrary named: os @env1:___libcName.
			d := SymbolKeyValueDictionary new.
			#(#getpwnam #getgrnam) do: [:each |
				d at: each put: (CCallout library: lib name: each asString
					result: #'ptr' args: #(#'ptr'))].
			#(#getpwuid #getgrgid) do: [:each |
				d at: each put: (CCallout library: lib name: each asString
					result: #'ptr' args: #(#'uint32'))].
			#(#getpwent #getgrent) do: [:each |
				d at: each put: (CCallout library: lib name: each asString
					result: #'ptr' args: #())].
			#(#setpwent #endpwent #setgrent #endgrent) do: [:each |
				d at: each put: (CCallout library: lib name: each asString
					result: #'void' args: #())].
			d]

]

{ #category : 'Grail-Groups' }
PyAccountDatabase class >> ___groupFrom___: aPointer [
	"The struct_group of a struct group, which Linux and macOS lay out alike:
	name, password, gid, and a null-terminated array of the members' names."

	| record members address where |
	record := CByteArray fromCPointer: aPointer numBytes: 32.
	members := list new.
	where := record uint64At: 24.
	where = 0 ifFalse: [
		[address := (CByteArray fromCPointer: (CPointer forAddress: where) numBytes: 8) uint64At: 0.
		 address = 0] whileFalse: [
			members add: (self ___textAt___: address).
			where := where + 8]].
	^ PyStructGroup
		___sequence___: {
			self ___textAt___: (record uint64At: 0).
			self ___textAt___: (record uint64At: 8).
			self ___idFrom___: (record uint32At: 16).
			members }
		named: nil

]

{ #category : 'Grail-Groups' }
PyAccountDatabase class >> ___groupNamed___: bytes [
	"The group of that name, or nil."

	| found |
	found := self ___call___: #getgrnam with: { CByteArray withAll: bytes nullTerminate: true }.
	(found == nil or: [found isNull]) ifTrue: [^ nil].
	^ self ___groupFrom___: found

]

{ #category : 'Grail-Groups' }
PyAccountDatabase class >> ___groupNumbered___: gid [
	"The group with that id, or nil."

	| found |
	found := self ___call___: #getgrgid with: { gid }.
	(found == nil or: [found isNull]) ifTrue: [^ nil].
	^ self ___groupFrom___: found

]

{ #category : 'Grail-Groups' }
PyAccountDatabase class >> ___groups___ [
	^ self ___all___: #getgrent rewind: #setgrent close: #endgrent
		do: [:record | self ___groupFrom___: record]

]

{ #category : 'Grail-Values' }
PyAccountDatabase class >> ___idFrom___: aNumber [
	"A uid_t or gid_t as Python's int for it: the largest one is -1
	(_PyLong_FromUid)."

	^ aNumber = 16rFFFFFFFF ifTrue: [-1] ifFalse: [aNumber]

]

{ #category : 'Grail-Values' }
PyAccountDatabase class >> ___nameBytes___: aName [
	"The bytes of a name to look up, and ValueError for one that holds a NUL,
	which would end it early."

	| bytes |
	bytes := (os @env1:instance) @env1:fsencode: aName.
	(bytes includes: 0) ifTrue: [^ ValueError @env1:___signal___: 'embedded null byte'].
	^ bytes

]

{ #category : 'Grail-Values' }
PyAccountDatabase class >> ___textAt___: anAddress [
	"The str of the C string at anAddress, and None for a null pointer."

	anAddress = 0 ifTrue: [^ None].
	^ (os @env1:instance) @env1:fsdecode:
		(CPointer forAddress: anAddress) stringFromCharStar asByteArray

]

{ #category : 'Grail-Users' }
PyAccountDatabase class >> ___userFrom___: aPointer [
	"The struct_passwd of a struct passwd.  macOS has two more fields, a time and
	a class, between the group id and the real name."

	| record offsets |
	offsets := (os @env1:___isDarwin) ifTrue: [#(40 48 56)] ifFalse: [#(24 32 40)].
	record := CByteArray fromCPointer: aPointer numBytes: offsets last + 8.
	^ PyStructPasswd
		___sequence___: {
			self ___textAt___: (record uint64At: 0).
			self ___textAt___: (record uint64At: 8).
			self ___idFrom___: (record uint32At: 16).
			self ___idFrom___: (record uint32At: 20) }
			, (offsets collect: [:each | self ___textAt___: (record uint64At: each)])
		named: nil

]

{ #category : 'Grail-Users' }
PyAccountDatabase class >> ___userNamed___: bytes [
	"The user of that name, or nil."

	| found |
	found := self ___call___: #getpwnam with: { CByteArray withAll: bytes nullTerminate: true }.
	(found == nil or: [found isNull]) ifTrue: [^ nil].
	^ self ___userFrom___: found

]

{ #category : 'Grail-Users' }
PyAccountDatabase class >> ___userNumbered___: uid [
	"The user with that id, or nil."

	| found |
	found := self ___call___: #getpwuid with: { uid }.
	(found == nil or: [found isNull]) ifTrue: [^ nil].
	^ self ___userFrom___: found

]

{ #category : 'Grail-Users' }
PyAccountDatabase class >> ___users___ [
	^ self ___all___: #getpwent rewind: #setpwent close: #endpwent
		do: [:record | self ___userFrom___: record]

]

"The object ``os.stat()' / ``os.lstat()' answer -- CPython's os.stat_result.

os.stat used to hand back the raw GsFileStat.  That carries every field, but
under GemStone names (``size', ``mtimeUtcSeconds', ``mode', ...), so Python
code reading the documented ``st_size' / ``st_mtime' got an AttributeError.
It is not a theoretical gap: linecache.updatecache does

    size, mtime = stat.st_size, stat.st_mtime

on every source-file lookup, and django's session and file-storage backends
read st_mtime / st_gid.

CPython does not expose an OS struct either -- os.stat answers its own
stat_result -- so wrapping is the faithful shape as well as the compatible one.
Fields are stored as dynamic instVars named exactly as the Python attributes and
registered in ___pythonValueAttrs___, so ``st.st_size' reads the VALUE rather
than a BoundMethod wrapping an accessor.

It is a STRUCT SEQUENCE, as CPython's is: a tuple of the ten POSIX fields
(st_mode, st_ino, st_dev, st_nlink, st_uid, st_gid, st_size, then the three
times as ints), so ``st[stat.ST_MTIME]', unpacking, equality with a tuple and
pickling all work, with the named-only fields -- the float times, the _ns
triple, st_blksize / st_blocks / st_rdev -- as attributes beside it.  macOS
adds st_flags / st_gen / st_birthtime.  It used to be a plain object
with attributes only, which could not be indexed, compared or pickled
(test_pickle's test_structseq).

One is made from the system call's own struct, onDarwinStat: or onStatx:, whose
times have nanoseconds (#3719).  on: makes one from a GsFileStat, which has whole
seconds, for a system where neither can be asked.

"
Class {
	#name : 'PyStatResult',
	#superclass : 'PyStructSequence',
	#category : 'Grail-Filesystem'
}

{ #category : 'Instance Creation' }
PyStatResult class >> ___deviceMajor___: major minor: minor [
	"glibc's makedev."

	^ (((major bitAnd: 16rFFF) bitShift: 8) bitOr: ((major bitAnd: 16rFFFFF000) bitShift: 32))
		bitOr: ((minor bitAnd: 16rFF) bitOr: ((minor bitAnd: 16rFFFFFF00) bitShift: 12))

]

{ #category : 'Grail-Fields' }
PyStatResult class >> ___fieldDocs___ [
	"CPython's docstring of each named field."

	^ #(
		#(#'st_mode' 'protection bits')
		#(#'st_ino' 'inode')
		#(#'st_dev' 'device')
		#(#'st_nlink' 'number of hard links')
		#(#'st_uid' 'user ID of owner')
		#(#'st_gid' 'group ID of owner')
		#(#'st_size' 'total size, in bytes')
		#(#'st_atime' 'time of last access')
		#(#'st_mtime' 'time of last modification')
		#(#'st_ctime' 'time of last change')
		#(#'st_atime_ns' 'time of last access in nanoseconds')
		#(#'st_mtime_ns' 'time of last modification in nanoseconds')
		#(#'st_ctime_ns' 'time of last change in nanoseconds')
		#(#'st_blksize' 'blocksize for filesystem I/O')
		#(#'st_blocks' 'number of blocks allocated')
		#(#'st_rdev' 'device type (if inode device)')
		#(#'st_flags' 'user defined flags for file')
		#(#'st_gen' 'generation number')
		#(#'st_birthtime' 'time of creation'))

]

{ #category : 'Instance Creation' }
PyStatResult class >> ___mode___: mode ino: ino dev: dev nlink: nlink uid: uid gid: gid size: size atime: atime atimeNs: atimeNs mtime: mtime mtimeNs: mtimeNs ctime: ctime ctimeNs: ctimeNs blksize: blksize blocks: blocks rdev: rdev [
	"A result from a system call's fields, each time as seconds and nanoseconds.
	The float times are CPython's sum (fill_time, Modules/posixmodule.c)."

	| inst |
	inst := self withAll: { mode. ino. dev. nlink. uid. gid. size. atime. mtime. ctime }.
	inst
		dynamicInstVarAt: #'st_atime' put: atime asFloat + (1.0e-9 * atimeNs);
		dynamicInstVarAt: #'st_mtime' put: mtime asFloat + (1.0e-9 * mtimeNs);
		dynamicInstVarAt: #'st_ctime' put: ctime asFloat + (1.0e-9 * ctimeNs);
		dynamicInstVarAt: #'st_atime_ns' put: atime * 1000000000 + atimeNs;
		dynamicInstVarAt: #'st_mtime_ns' put: mtime * 1000000000 + mtimeNs;
		dynamicInstVarAt: #'st_ctime_ns' put: ctime * 1000000000 + ctimeNs;
		dynamicInstVarAt: #'st_blksize' put: blksize;
		dynamicInstVarAt: #'st_blocks' put: blocks;
		dynamicInstVarAt: #'st_rdev' put: rdev.
	^ inst

]

{ #category : 'Instance Creation' }
PyStatResult class >> ___namedOnlyFields___ [
	"The fields past the tuple, in CPython's order.  The last three are macOS's."

	^ (os @env1:___isDarwin)
		ifTrue: [#(#'st_atime' #'st_mtime' #'st_ctime' #'st_atime_ns' #'st_mtime_ns'
			#'st_ctime_ns' #'st_blksize' #'st_blocks' #'st_rdev'
			#'st_flags' #'st_gen' #'st_birthtime')]
		ifFalse: [#(#'st_atime' #'st_mtime' #'st_ctime' #'st_atime_ns' #'st_mtime_ns'
			#'st_ctime_ns' #'st_blksize' #'st_blocks' #'st_rdev')]

]

{ #category : 'Grail-Python Attribute Hook' }
PyStatResult class >> ___pythonValueAttrs___ [
	"Every st_* field is a VALUE attribute, so a read answers the number rather
	than a BoundMethod wrapping the selector."

	^ IdentitySet new
		addAll: self ___sequenceNames___;
		addAll: self ___namedOnlyFields___;
		"Inherited from tuple, which lists it -- see struct_time's copy."
		add: #'__dict__';
		yourself

]

{ #category : 'Instance Creation' }
PyStatResult class >> ___sequence___: anArray named: aDictOrNil [
	"CPython's structseq_new, for an Array already checked to hold between
	n_sequence_fields and n_fields items.  The first ten are the tuple; any
	more fill the named-only fields in order, then aDictOrNil fills the rest by
	name, and a field still unset is None -- except the three float times,
	which posixmodule's statresult_new fills from their int slots, so
	``os.stat_result(range(10)).st_mtime'' is 8, not None."

	| inst names none |
	inst := self withAll: (anArray copyFrom: 1 to: 10).
	names := self ___namedOnlyFields___.
	none := System myUserProfile symbolList objectNamed: #'None'.
	names doWithIndex: [:name :i | | v |
		v := anArray size >= (10 + i)
			ifTrue: [anArray at: 10 + i]
			ifFalse: [(aDictOrNil isNil or: [aDictOrNil == none])
				ifTrue: [none]
				ifFalse: [aDictOrNil @env1:get: name asString _: none]].
		(i <= 3 and: [v == none]) ifTrue: [v := inst at: 7 + i].
		inst dynamicInstVarAt: name put: v].
	^ inst

]

{ #category : 'Instance Creation' }
PyStatResult class >> ___sequenceNames___ [
	"The NAMED tuple fields; the three int times after them are unnamed, as in
	CPython, and read by index only."

	^ #(#'st_mode' #'st_ino' #'st_dev' #'st_nlink' #'st_uid' #'st_gid' #'st_size')

]

{ #category : 'Grail-Fields' }
PyStatResult class >> ___typeName___ [
	^ 'os.stat_result'

]

{ #category : 'Grail-Fields' }
PyStatResult class >> ___unnamedFieldCount___ [
	"The three int times, read by index only."

	^ 3

]

{ #category : 'Instance Creation' }
PyStatResult class >> on: aGsFileStat [
	"Wrap a GsFileStat, translating each field to its CPython attribute name.
	Answers nil for nil so a caller can pass a failed stat straight through."

	| inst |
	aGsFileStat isNil ifTrue: [^ nil].
	inst := self ___sequence___: {
			aGsFileStat mode. aGsFileStat ino. aGsFileStat dev. aGsFileStat nlink.
			aGsFileStat uid. aGsFileStat gid. aGsFileStat size.
			aGsFileStat atimeUtcSeconds. aGsFileStat mtimeUtcSeconds. aGsFileStat ctimeUtcSeconds.
			aGsFileStat atimeUtcSeconds asFloat. aGsFileStat mtimeUtcSeconds asFloat.
			aGsFileStat ctimeUtcSeconds asFloat.
			"CPython also exposes the _ns triple; whole seconds scaled is honest
			and keeps arithmetic on them integral."
			aGsFileStat atimeUtcSeconds * 1000000000.
			aGsFileStat mtimeUtcSeconds * 1000000000.
			aGsFileStat ctimeUtcSeconds * 1000000000.
			aGsFileStat blksize. aGsFileStat blocks. aGsFileStat rdev }
		named: nil.
	"Kept so Smalltalk callers that already have a GsFileStat in hand are not
	forced to re-stat; not a Python attribute."
	inst dynamicInstVarAt: #'___gsFileStat___' put: aGsFileStat.
	^ inst

]

{ #category : 'Instance Creation' }
PyStatResult class >> onDarwinStat: aBuffer [
	"From macOS's struct stat, with 64-bit inodes (<sys/stat.h>)."

	| inst dev |
	dev := [:offset | | n |
		n := aBuffer int32At: offset.
		n < -1 ifTrue: [n + 16r10000000000000000] ifFalse: [n]].
	inst := self
		___mode___: (aBuffer uint16At: 4) ino: (aBuffer uint64At: 8)
		dev: (dev value: 0) nlink: (aBuffer uint16At: 6)
		uid: (aBuffer uint32At: 16) gid: (aBuffer uint32At: 20) size: (aBuffer int64At: 96)
		atime: (aBuffer int64At: 32) atimeNs: (aBuffer int64At: 40)
		mtime: (aBuffer int64At: 48) mtimeNs: (aBuffer int64At: 56)
		ctime: (aBuffer int64At: 64) ctimeNs: (aBuffer int64At: 72)
		blksize: (aBuffer int32At: 112) blocks: (aBuffer int64At: 104)
		rdev: (dev value: 24).
	inst
		dynamicInstVarAt: #'st_flags' put: (aBuffer uint32At: 116);
		dynamicInstVarAt: #'st_gen' put: (aBuffer uint32At: 120);
		dynamicInstVarAt: #'st_birthtime'
			put: (aBuffer int64At: 80) asFloat + (1.0e-9 * (aBuffer int64At: 88)).
	^ inst

]

{ #category : 'Instance Creation' }
PyStatResult class >> onStatx: aBuffer [
	"From Linux's struct statx (<linux/stat.h>)."

	^ self
		___mode___: (aBuffer uint16At: 28) ino: (aBuffer uint64At: 32)
		dev: (self ___deviceMajor___: (aBuffer uint32At: 136) minor: (aBuffer uint32At: 140))
		nlink: (aBuffer uint32At: 16)
		uid: (aBuffer uint32At: 20) gid: (aBuffer uint32At: 24) size: (aBuffer uint64At: 40)
		atime: (aBuffer int64At: 64) atimeNs: (aBuffer uint32At: 72)
		mtime: (aBuffer int64At: 112) mtimeNs: (aBuffer uint32At: 120)
		ctime: (aBuffer int64At: 96) ctimeNs: (aBuffer uint32At: 104)
		blksize: (aBuffer uint32At: 4) blocks: (aBuffer uint64At: 48)
		rdev: (self ___deviceMajor___: (aBuffer uint32At: 128) minor: (aBuffer uint32At: 132))

]

Extension { #name : 'os_DirEntry' }

{ #category : 'Grail-Callable' }
os_DirEntry class >> value: positional value: kwargs [
	"Only os.scandir makes one."

	^ TypeError ___signal___: 'cannot create ''posix.DirEntry'' instances'

]

{ #category : 'Grail-Filesystem' }
os_DirEntry >> ___dirFd___ [
	"The descriptor of the directory os.scandir listed, or nil if it was given
	a path."

	^ self @env0:dynamicInstVarAt: #'___dirFd___'

]

{ #category : 'Grail-Filesystem' }
os_DirEntry >> ___isType___: aType follow: follow [
	"Is the entry of aType, a d_type?  Only a link that is to be followed, or an
	entry the listing gave no type for, needs asking about.  One that is gone,
	or whose target is, is of no type."

	| type stat |
	type := self @env0:dynamicInstVarAt: #'___type___'.
	(type @env0:= 0 or: [follow and: [type @env0:= 10]]) ifFalse: [^ type @env0:= aType].
	stat := [self ___statFollowing___: follow]
		@env0:on: FileNotFoundError do: [:ex | ex @env0:return: nil].
	stat == nil ifTrue: [^ false].
	"st_mode, whose S_IFMT bits are d_type's."
	^ ((stat @env0:at: 1) @env0:bitShift: -12) @env0:= aType

]

{ #category : 'Grail-Filesystem' }
os_DirEntry >> ___statFollowing___: follow [
	"The entry's os.stat_result, asked for once and kept, as CPython's is.  It is
	found through its directory's descriptor when os.scandir was given one."

	| name result |
	name := (follow and: [self is_symlink]) ifTrue: [#'___stat___'] ifFalse: [#'___lstat___'].
	result := self @env0:dynamicInstVarAt: name.
	result == nil ifFalse: [^ result].
	result := self ___dirFd___ == nil
		ifTrue: [name == #'___stat___'
			ifTrue: [(os instance) stat: self path]
			ifFalse: [(os instance) lstat: self path]]
		ifFalse: [(os instance) ___statOfPath___: self name in: self ___dirFd___
			follow: name == #'___stat___' for: 'stat'].
	self @env0:dynamicInstVarAt: name put: result.
	^ result

]

{ #category : 'Grail-Introspection' }
os_DirEntry >> __class_getitem__: item [
	"``os.DirEntry[int]'' -- a types.GenericAlias, as CPython's os.DirEntry
	answers through its own __class_getitem__.  Grail answered the class
	unchanged.  Run with the CLASS as receiver by Metaclass3 >>
	___grailClassGetitemDispatch___:, as set's is."

	^ (Python @env0:at: #'PyGenericAlias') ___fromSubscript___: item origin: self

]

{ #category : 'Grail-Filesystem' }
os_DirEntry >> __fspath__ [
	"DirEntry is path-like (PEP 519), so it can be passed straight to open()
	or any os function -- which is most of the point of scandir."

	^ self path

]

{ #category : 'Grail-Copy Protocol' }
os_DirEntry >> __reduce_ex__: aProtocol [
	^ TypeError ___signal___: 'cannot pickle ''posix.DirEntry'' object'

]

{ #category : 'Grail-Filesystem' }
os_DirEntry >> __repr__ [
	"CPython renders <DirEntry 'name'> -- the NAME, not the path."

	^ '<DirEntry ' @env0:, ((((Python @env0:at: #builtins) instance) repr: self name) @env0:asString) @env0:, '>'

]

{ #category : 'Grail-Filesystem' }
os_DirEntry >> _is_dir: positional kw: kwargs [
	"entry.is_dir(follow_symlinks=False) -- with following off, a symlink is
	never a directory, whatever it points at."

	| follow |
	follow := (os instance) ___scandirFollowArg___: positional kw: kwargs
		for: 'is_dir'.
	^ self ___isType___: 4 follow: follow

]

{ #category : 'Grail-Filesystem' }
os_DirEntry >> _is_file: positional kw: kwargs [
	"entry.is_file(follow_symlinks=False).  A symlink is not a regular file
	when following is off, even one pointing at a regular file."

	| follow |
	follow := (os instance) ___scandirFollowArg___: positional kw: kwargs
		for: 'is_file'.
	^ self ___isType___: 8 follow: follow

]

{ #category : 'Grail-Filesystem' }
os_DirEntry >> _stat: positional kw: kwargs [
	"entry.stat(follow_symlinks=False) -- lstat, so a symlink reports itself."

	| follow |
	follow := (os instance) ___scandirFollowArg___: positional kw: kwargs
		for: 'stat'.
	^ self ___statFollowing___: follow

]

{ #category : 'Grail-Filesystem' }
os_DirEntry >> inode [
	"entry.inode() -- the inode number the listing gave, a link's own."

	^ (self @env0:dynamicInstVarAt: #'___inode___')
		@env0:ifNil: [(self ___statFollowing___: false) @env1:___pyAttrLoad___: #'st_ino']

]

{ #category : 'Grail-Filesystem' }
os_DirEntry >> is_dir [
	"entry.is_dir() -- follow_symlinks defaults to TRUE, so a symlink to a
	directory answers true."

	^ self ___isType___: 4 follow: true

]

{ #category : 'Grail-Filesystem' }
os_DirEntry >> is_file [
	"entry.is_file() -- follow_symlinks defaults to true."

	^ self ___isType___: 8 follow: true

]

{ #category : 'Grail-Filesystem' }
os_DirEntry >> is_junction [
	"Junctions are a Windows concept; Grail's os reports ``posix''."

	^ false

]

{ #category : 'Grail-Filesystem' }
os_DirEntry >> is_symlink [
	"entry.is_symlink() -- no follow_symlinks argument in CPython either;
	asking whether something IS a link cannot follow it."

	^ self ___isType___: 10 follow: false

]

{ #category : 'Grail-Filesystem' }
os_DirEntry >> name [
	^ self @env0:dynamicInstVarAt: #'name'

]

{ #category : 'Grail-Filesystem' }
os_DirEntry >> path [
	^ self @env0:dynamicInstVarAt: #'path'

]

{ #category : 'Grail-Filesystem' }
os_DirEntry >> stat [
	"entry.stat() -- follow_symlinks defaults to true, so a symlink reports
	its TARGET's stat."

	^ self ___statFollowing___: true

]

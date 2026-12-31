"One entry from ``os.scandir()' -- CPython's DirEntry.

Carries the entry's ``name' and full ``path' and answers the type questions
about it: is_dir / is_file / is_symlink / stat / inode, each with the
follow_symlinks argument where CPython has one.

It keeps the inode and the type the listing gave, as CPython's does, so
is_dir, is_file and is_symlink ask the file system only about a link that is to
be followed.  It keeps the answer of stat too, so a second call does not see a
change made since the first; os.stat(entry.path) does.

is_junction is always false: junctions are a Windows concept, and Grail's os
reports ``posix'.

"
Class {
	#name : 'os_DirEntry',
	#superclass : 'object',
	#category : 'Grail-Filesystem'
}

{ #category : 'Grail-Python Attribute Hook' }
os_DirEntry class >> ___pythonValueAttrs___ [
	"name and path are DATA; everything else about an entry is a method call,
	exactly as in CPython (``e.name'' but ``e.is_dir()'')."

	^ IdentitySet new add: #'name'; add: #'path'; yourself

]

{ #category : 'Instance Creation' }
os_DirEntry class >> name: aName in: aDescriptor inode: aNumber type: aType [
	"An entry of the directory open as aDescriptor, from os.scandir(fd).  Its
	path is its name alone, as in CPython, so it asks about itself through the
	descriptor, which the caller must keep open."

	| inst |
	inst := self name: aName path: aName inode: aNumber type: aType.
	inst dynamicInstVarAt: #'___dirFd___' put: aDescriptor.
	^ inst

]

{ #category : 'Instance Creation' }
os_DirEntry class >> name: aName path: aPath inode: aNumber type: aType [
	"Fields are dynamic instVars named exactly as the Python attributes, so
	``entry.name'' reads the VALUE rather than a BoundMethod wrapping an
	accessor -- the same arrangement PyStatResult uses for its st_* fields.

	aType is d_type, what the listing said the entry is: 4 a directory, 8 a
	file, 10 a link, and 0 unknown.  aNumber is nil when the listing did not
	give the inode."

	| inst |
	inst := self new.
	inst dynamicInstVarAt: #'name' put: aName.
	inst dynamicInstVarAt: #'path' put: aPath.
	inst dynamicInstVarAt: #'___inode___' put: aNumber.
	inst dynamicInstVarAt: #'___type___' put: aType.
	^ inst

]

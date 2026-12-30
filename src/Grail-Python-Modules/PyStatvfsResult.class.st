"
os.statvfs_result: what os.statvfs answers about a filesystem, a struct
sequence (Modules/posixmodule.c, StatVFSResultType).
"
Class {
	#name : 'PyStatvfsResult',
	#superclass : 'PyStructSequence',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Fields' }
PyStatvfsResult class >> ___namedOnlyFields___ [
	^ #(#'f_fsid')

]

{ #category : 'Grail-Fields' }
PyStatvfsResult class >> ___sequenceNames___ [
	^ #(#'f_bsize' #'f_frsize' #'f_blocks' #'f_bfree' #'f_bavail' #'f_files' #'f_ffree' #'f_favail' #'f_flag' #'f_namemax')

]

{ #category : 'Grail-Fields' }
PyStatvfsResult class >> ___typeName___ [
	^ 'os.statvfs_result'

]

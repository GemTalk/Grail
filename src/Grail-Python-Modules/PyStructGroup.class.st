"
grp.struct_group: one group of the group database, a struct sequence
(Modules/grpmodule.c).
"
Class {
	#name : 'PyStructGroup',
	#superclass : 'PyStructSequence',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Fields' }
PyStructGroup class >> ___sequenceNames___ [
	^ #(#'gr_name' #'gr_passwd' #'gr_gid' #'gr_mem')

]

{ #category : 'Grail-Fields' }
PyStructGroup class >> ___typeName___ [
	^ 'grp.struct_group'

]

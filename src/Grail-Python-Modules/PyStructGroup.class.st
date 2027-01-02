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
PyStructGroup class >> ___fieldDocs___ [
	"CPython's docstring of each named field."

	^ #(
		#(#'gr_name' 'group name')
		#(#'gr_passwd' 'password')
		#(#'gr_gid' 'group id')
		#(#'gr_mem' 'group members'))

]

{ #category : 'Grail-Fields' }
PyStructGroup class >> ___sequenceNames___ [
	^ #(#'gr_name' #'gr_passwd' #'gr_gid' #'gr_mem')

]

{ #category : 'Grail-Fields' }
PyStructGroup class >> ___typeName___ [
	^ 'grp.struct_group'

]

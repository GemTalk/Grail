"
pwd.struct_passwd: one user of the password database, a struct sequence
(Modules/pwdmodule.c).
"
Class {
	#name : 'PyStructPasswd',
	#superclass : 'PyStructSequence',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Fields' }
PyStructPasswd class >> ___fieldDocs___ [
	"CPython's docstring of each named field."

	^ #(
		#(#'pw_name' 'user name')
		#(#'pw_passwd' 'password')
		#(#'pw_uid' 'user id')
		#(#'pw_gid' 'group id')
		#(#'pw_gecos' 'real name')
		#(#'pw_dir' 'home directory')
		#(#'pw_shell' 'shell program'))

]

{ #category : 'Grail-Fields' }
PyStructPasswd class >> ___sequenceNames___ [
	^ #(#'pw_name' #'pw_passwd' #'pw_uid' #'pw_gid' #'pw_gecos' #'pw_dir' #'pw_shell')

]

{ #category : 'Grail-Fields' }
PyStructPasswd class >> ___typeName___ [
	^ 'pwd.struct_passwd'

]

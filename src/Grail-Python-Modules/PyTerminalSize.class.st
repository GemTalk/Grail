"
os.terminal_size: what os.get_terminal_size answers, a struct sequence
(Modules/posixmodule.c, TerminalSizeType).
"
Class {
	#name : 'PyTerminalSize',
	#superclass : 'PyStructSequence',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Fields' }
PyTerminalSize class >> ___sequenceNames___ [
	^ #(#'columns' #'lines')

]

{ #category : 'Grail-Fields' }
PyTerminalSize class >> ___typeName___ [
	^ 'os.terminal_size'

]

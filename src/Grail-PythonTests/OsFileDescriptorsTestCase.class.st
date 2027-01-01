Class {
	#name : 'OsFileDescriptorsTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'testModule'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
OsFileDescriptorsTestCase >> assertAll: names [

	names do: [:name | | result |
		result := self results @env1:__getitem__: name.
		self assert: result == true description: name , ' -> ' , result printString]

]

{ #category : 'Grail-Helpers' }
OsFileDescriptorsTestCase >> results [

	^ testModule @env1:___pyAttrLoad___: #RESULTS

]

{ #category : 'Grail-Setup' }
OsFileDescriptorsTestCase >> setUp [

	importlib @env1:modules removeKey: #'os_file_descriptors' ifAbsent: [].
	testModule := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/os_file_descriptors.py')
		name: 'os_file_descriptors'

]

{ #category : 'Grail-Tests - abc' }
OsFileDescriptorsTestCase >> testAbstractCheckIsCachedWithoutChangingItsAnswer [

	self assertAll: #('an_abstract_class_is_refused_every_time'
		'a_concrete_subclass_constructs_every_time')

]

{ #category : 'Grail-Tests - os' }
OsFileDescriptorsTestCase >> testChmodTakesABytesPath [

	"dbm.dumb names its files in bytes, and os.chmod on one raised
	PermissionError for a file the caller owned: the shell command named it by
	Smalltalk's asString of the bytes rather than by os.fsdecode."

	self assertAll: #('chmod_takes_a_bytes_path')

]

{ #category : 'Grail-Tests - os' }
OsFileDescriptorsTestCase >> testDupLeavesTheGemsDescriptorsAlone [
	"The same divergence for os.dup and os.dup2: a copy of the gem's stdout
	would be a way round it, and dup2 onto a descriptor the gem has open would
	close the gem's -- its connection to the stone, at worst.  The dup2 probe
	is descriptor 1 onto itself first, so a missing guard is seen before
	anything is closed."

	self assert: (self eval:
'import os
r, w = os.pipe()
out = []
for call in (lambda: os.dup(1), lambda: os.dup2(1, 1), lambda: os.dup2(w, 1),
             lambda: os.set_blocking(1, True)):
    try:
        call()
        out.append("no error")
        break
    except OSError as e:
        out.append(e.errno)
os.close(r)
os.close(w)
repr((out, os.get_blocking(1) in (True, False)))
') equals: '([9, 9, 9, 9], True)'

]

{ #category : 'Grail-Tests - os' }
OsFileDescriptorsTestCase >> testEveryPlatformRowOfTheOpenFlags [
	"Every row, from whichever machine runs this -- so the Linux rows are
	executed on a Mac and the Darwin row on Linux.  The first version could
	only compute its own platform's row, and the Linux branch no Mac run ever
	reached held a precedence slip (an unparenthesised ifTrue:ifFalse: fused
	into at:put:) that stopped os initialising on the first Linux install.

	Darwin's row is what CPython 3.14's os reports on macOS; the Linux rows are
	asm-generic/fcntl.h, with arm64's own O_NOFOLLOW (0100000)."

	| row installed |
	row := [:isDarwin :arch | | d |
		d := os @env1:___openFlagsDarwin: isDarwin arch: arch.
		#(#O_APPEND #O_CREAT #O_TRUNC #O_EXCL #O_NOFOLLOW #O_CLOEXEC #O_NONBLOCK)
			collect: [:k | d at: k]].
	self assert: (row value: true value: 'arm64')
		equals: #(8 512 1024 2048 256 16777216 4).
	self assert: (row value: false value: 'x86_64')
		equals: #(1024 64 512 128 131072 524288 2048).
	self assert: (row value: false value: 'aarch64')
		equals: #(1024 64 512 128 32768 524288 2048).
	row := [:arch | | d |
		d := os @env1:___openFlagsDarwin: false arch: arch.
		#(#O_DIRECTORY #O_DIRECT #O_TMPFILE) collect: [:k | d at: k]].
	self assert: (row value: 'x86_64') equals: #(65536 16384 4259840).
	self assert: (row value: 'aarch64') equals: #(16384 65536 4210688).
	self assert: ((os @env1:___openFlagsDarwin: true arch: 'arm64') at: #O_DIRECTORY) equals: 1048576.
	"And the row this machine installed is the one its platform asks for."
	installed := os @env1:___openFlags.
	self assert: (self eval:
'import os
repr([os.O_APPEND, os.O_CREAT, os.O_TRUNC, os.O_EXCL, os.O_NOFOLLOW, os.O_CLOEXEC, os.O_NONBLOCK])
')
		equals: '[' , ((#(#O_APPEND #O_CREAT #O_TRUNC #O_EXCL #O_NOFOLLOW #O_CLOEXEC #O_NONBLOCK)
			collect: [:k | (installed at: k) printString])
				inject: '' into: [:acc :each | acc isEmpty ifTrue: [each] ifFalse: [acc , ', ' , each]]) , ']'

]

{ #category : 'Grail-Tests - os' }
OsFileDescriptorsTestCase >> testFdopenWrapsADescriptorAsCPythonDoes [

	"os.fdopen was missing.  CPython's wraps the descriptor in open() and
	refuses one that is not an int."

	self assertAll: #('fdopen_wraps_a_descriptor_in_a_file'
		'fdopen_refuses_a_descriptor_that_is_not_an_int')

]

{ #category : 'Grail-Tests - os' }
OsFileDescriptorsTestCase >> testFlagsMeanWhatTheySayOnThisPlatform [
	"Judged by what the file looks like afterwards, not by the numbers -- the
	numbers were Darwin's everywhere, which on Linux made O_CREAT mean O_TRUNC."

	self assertAll: #('flags_mean_what_they_say')

]

{ #category : 'Grail-Tests - os' }
OsFileDescriptorsTestCase >> testFstatReadsAPythonFilesOwnDescriptor [
	"``os.fstat(f.fileno())'' for a file open() opened, which os.open never saw.
	http.server's send_head does exactly this for every file it serves, and the
	ownership guard answered EBADF."

	self assert: (self eval:
'import os, tempfile
fd, p = tempfile.mkstemp()
os.write(fd, b"12345")
os.close(fd)
with open(p, "rb") as f:
    size = os.fstat(f.fileno()).st_size
os.remove(p)
repr(size)
') equals: '5'

]

{ #category : 'Grail-Tests - os' }
OsFileDescriptorsTestCase >> testGrailDivergesOnADescriptorItDidNotOpen [
	"DELIBERATE DIVERGENCE (os.gs, the file-descriptor section): the gem's own
	descriptors -- stone and NetLDI sockets, its log -- share the process with
	Grail, so only a descriptor os.open handed out in this session is usable.
	Every other number answers what CPython answers for a closed one.  write is
	a probe because, were the guard missing, it would do no harm: descriptor 1
	is the gem's own stdout.  In a script that ./grail runs 0, 1 and 2 are the
	program's, and usable (os class >> ___isStandardDescriptor___:,
	tests/scripts/test_grail_launcher.sh).  fstat is NOT guarded -- it only reads, and a
	Python file's own fileno() is a descriptor os.open never saw -- see
	testFstatReadsAPythonFilesOwnDescriptor."

	self assert: (self eval:
'import os
out = []
for call in (lambda: os.write(1, b"x"), lambda: os.read(0, 1),
             lambda: os.lseek(2, 0, 0)):
    try:
        call()
        out.append("no error")
    except OSError as e:
        out.append(e.errno)
repr((out, os.isatty(0), os.isatty(1)))
') equals: '([9, 9, 9], False, False)'

]

{ #category : 'Grail-Tests - os' }
OsFileDescriptorsTestCase >> testOpenWriteSeekStatAndClose [

	self assertAll: #('open_answers_an_int' 'write_answers_the_count'
		'lseek_reports_the_position' 'fstat_describes_the_open_file'
		'isatty_is_false_for_a_file' 'close_answers_none' 'the_bytes_reach_the_file'
		'mode_and_flags_by_keyword')

]

{ #category : 'Grail-Tests - os' }
OsFileDescriptorsTestCase >> testPyioFilesWork [

	self assertAll: #('pyio_files_work' 'pyio_refuses_a_directory')

]

{ #category : 'Grail-Tests - os' }
OsFileDescriptorsTestCase >> testReadReadintoAndFtruncate [

	self assertAll: #('read_answers_at_most_n_bytes' 'readinto_a_bytearray'
		'readinto_a_memoryview_slice_lands_at_its_offset'
		'read_at_end_of_file_is_empty' 'ftruncate_shortens_the_file'
		'a_directory_opens_but_does_not_read')

]

{ #category : 'Grail-Tests - os' }
OsFileDescriptorsTestCase >> testRefusalsMatchCPython [

	self assertAll: #('negative_read_is_einval' 'readinto_refuses_bytes'
		'write_refuses_a_str' 'a_closed_descriptor_is_ebadf' 'ebadf_names_no_file'
		'isatty_of_a_closed_descriptor_is_false' 'open_of_a_missing_file_names_it'
		'open_refuses_an_embedded_nul')

]

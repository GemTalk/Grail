Extension { #name : 'os' }

{ #category : 'Grail-Filesystem' }
os class >> ___atCwd___ [
	"AT_FDCWD: the descriptor that means the current directory."

	^ self ___isDarwin ifTrue: [-2] ifFalse: [-100]

]

{ #category : 'Grail-Filesystem' }
os class >> ___atSymlinkFollow___ [

	^ self ___isDarwin ifTrue: [16r40] ifFalse: [16r400]

]

{ #category : 'Grail-Error Messages' }
os class >> ___boolAsDescriptorWarning [

	^ 'bool is used as a file descriptor'

]

{ #category : 'Grail-Error Messages' }
os class >> ___cIntOverflowMessage [
	"CPython says ``too large'' on both sides of the range."

	^ 'Python int too large to convert to C int'

]

{ #category : 'Grail-Process Times' }
os class >> ___clockTicksSysconfName [
	"_SC_CLK_TCK, the sysconf(3) name of the clock-tick rate times(2) counts
	in: 3 in Darwin's unistd.h, 2 in glibc's."

	^ self ___isDarwin ifTrue: [3] ifFalse: [2]

]

{ #category : 'Grail-File Descriptors' }
os class >> ___closedStandardFds___ [
	"Which of 0, 1 and 2 were closed when ./grail was started.  Topaz has
	/dev/null open there, and it stays: were the number free, the next thing the
	gem opened for itself, a socket or a file of the database, would have it, and
	pass for the program's.  So os says that it is not open, until the program
	puts something there with dup2."

	^ SessionTemps @env0:current @env0:at: #'GrailClosedStandardFds' otherwise: #()

]

{ #category : 'Grail-Initialization' }
os class >> ___constants___ [
	"This platform's row of ___constantsDarwin___:."

	^ self ___constantsDarwin___: self ___isDarwin

]

{ #category : 'Grail-Initialization' }
os class >> ___constantsDarwin___: isDarwin [
	"The constants CPython's os takes from the C headers, apart from the ones
	os.open and os.waitpid read (___openFlagsDarwin:arch:,
	___waitNumbersDarwin___:).  The values are CPython 3.14's, measured on macOS
	(arm64) and on Linux (x86_64).  The platform is an ARGUMENT, so a test can ask
	for either row."

	| d add |
	d := SymbolKeyValueDictionary @env0:new.
	add := [:pairs |
		1 @env0:to: pairs @env0:size by: 2 do: [:i |
			d @env0:at: (pairs @env0:at: i) put: (pairs @env0:at: i @env0:+ 1)]].
	add @env0:value: #(
		#CLD_CONTINUED 6 #CLD_DUMPED 3 #CLD_EXITED 1 #CLD_KILLED 2 #CLD_STOPPED 5
		#CLD_TRAPPED 4 #EX_CANTCREAT 73 #EX_CONFIG 78 #EX_DATAERR 65 #EX_IOERR 74
		#EX_NOHOST 68 #EX_NOINPUT 66 #EX_NOPERM 77 #EX_NOUSER 67 #EX_OK 0 #EX_OSERR 71
		#EX_OSFILE 72 #EX_PROTOCOL 76 #EX_SOFTWARE 70 #EX_TEMPFAIL 75 #EX_UNAVAILABLE 69
		#EX_USAGE 64 #F_LOCK 1 #F_TEST 3 #F_TLOCK 2 #F_ULOCK 0 #O_ACCMODE 3
		#POSIX_SPAWN_CLOSE 1 #POSIX_SPAWN_DUP2 2 #POSIX_SPAWN_OPEN 0 #PRIO_PGRP 1
		#PRIO_PROCESS 0 #PRIO_USER 2 #P_ALL 0 #P_NOWAIT 1 #P_NOWAITO 1 #P_PGID 2 #P_PID 1
		#P_WAIT 0 #RTLD_LAZY 1 #RTLD_NOW 2 #SCHED_RR 2 #ST_NOSUID 2 #ST_RDONLY 1).
	isDarwin
		ifTrue: [add @env0:value: #(
		#'_COPYFILE_ACL' 1 #'_COPYFILE_DATA' 8 #'_COPYFILE_STAT' 2 #'_COPYFILE_XATTR' 4
		#NGROUPS_MAX 16 #O_ASYNC 64 #O_DSYNC 4194304 #O_EVTONLY 32768 #O_EXEC 1073741824
		#O_EXLOCK 32 #O_FSYNC 128 #O_NDELAY 4 #O_NOCTTY 131072 #O_NOFOLLOW_ANY 536870912
		#O_SEARCH 1074790400 #O_SHLOCK 16 #O_SYMLINK 2097152 #O_SYNC 128
		#PRIO_DARWIN_BG 4096 #PRIO_DARWIN_NONUI 4097 #PRIO_DARWIN_PROCESS 4
		#PRIO_DARWIN_THREAD 3 #RTLD_GLOBAL 8 #RTLD_LOCAL 4 #RTLD_NODELETE 128
		#RTLD_NOLOAD 16 #SCHED_FIFO 4 #SCHED_OTHER 1 #SEEK_DATA 4 #SEEK_HOLE 3
		#TMP_MAX 308915776)]
		ifFalse: [add @env0:value: #(
		#CLONE_FILES 1024 #CLONE_FS 512 #CLONE_NEWCGROUP 33554432 #CLONE_NEWIPC 134217728
		#CLONE_NEWNET 1073741824 #CLONE_NEWNS 131072 #CLONE_NEWPID 536870912
		#CLONE_NEWTIME 128 #CLONE_NEWUSER 268435456 #CLONE_NEWUTS 67108864
		#CLONE_SIGHAND 2048 #CLONE_SYSVSEM 262144 #CLONE_THREAD 65536 #CLONE_VM 256
		#EFD_CLOEXEC 524288 #EFD_NONBLOCK 2048 #EFD_SEMAPHORE 1 #GRND_NONBLOCK 1
		#GRND_RANDOM 2 #MFD_ALLOW_SEALING 2 #MFD_CLOEXEC 1 #MFD_HUGETLB 4
		#MFD_HUGE_16GB 2281701376 #MFD_HUGE_16MB 1610612736 #MFD_HUGE_1GB 2013265920
		#MFD_HUGE_1MB 1342177280 #MFD_HUGE_256MB 1879048192 #MFD_HUGE_2GB 2080374784
		#MFD_HUGE_2MB 1409286144 #MFD_HUGE_32MB 1677721600 #MFD_HUGE_512KB 1275068416
		#MFD_HUGE_512MB 1946157056 #MFD_HUGE_64KB 1073741824 #MFD_HUGE_8MB 1543503872
		#MFD_HUGE_MASK 63 #MFD_HUGE_SHIFT 26 #NGROUPS_MAX 65536 #O_ASYNC 8192 #O_DSYNC 4096
		#O_FSYNC 1052672 #O_LARGEFILE 0 #O_NDELAY 2048 #O_NOATIME 262144 #O_NOCTTY 256
		#O_PATH 2097152 #O_RSYNC 1052672 #O_SYNC 1052672 #POSIX_FADV_DONTNEED 4
		#POSIX_FADV_NOREUSE 5 #POSIX_FADV_NORMAL 0 #POSIX_FADV_RANDOM 1
		#POSIX_FADV_SEQUENTIAL 2 #POSIX_FADV_WILLNEED 3 #POSIX_SPAWN_CLOSEFROM 3 #P_PIDFD 3
		#RTLD_DEEPBIND 8 #RTLD_GLOBAL 256 #RTLD_LOCAL 0 #RTLD_NODELETE 4096 #RTLD_NOLOAD 4
		#RWF_APPEND 16 #RWF_DSYNC 2 #RWF_HIPRI 1 #RWF_NOWAIT 8 #RWF_SYNC 4 #SCHED_BATCH 3
		#SCHED_DEADLINE 6 #SCHED_FIFO 1 #SCHED_IDLE 5 #SCHED_NORMAL 0 #SCHED_OTHER 0
		#SCHED_RESET_ON_FORK 1073741824 #SEEK_DATA 3 #SEEK_HOLE 4 #SPLICE_F_MORE 4
		#SPLICE_F_MOVE 1 #SPLICE_F_NONBLOCK 2 #ST_APPEND 256 #ST_MANDLOCK 64
		#ST_NOATIME 1024 #ST_NODEV 4 #ST_NODIRATIME 2048 #ST_NOEXEC 8 #ST_RELATIME 4096
		#ST_SYNCHRONOUS 16 #ST_WRITE 128 #TFD_CLOEXEC 524288 #TFD_NONBLOCK 2048
		#TFD_TIMER_ABSTIME 1 #TFD_TIMER_CANCEL_ON_SET 2 #TMP_MAX 238328 #XATTR_CREATE 1
		#XATTR_REPLACE 2 #XATTR_SIZE_MAX 65536)].
	^ d

]

{ #category : 'Grail-Error Messages' }
os class >> ___descriptorAboveMaximumMessage [

	^ 'fd is greater than maximum'

]

{ #category : 'Grail-Error Messages' }
os class >> ___descriptorBelowMinimumMessage [

	^ 'fd is less than minimum'

]

{ #category : 'Grail-Error Messages' }
os class >> ___directoryNotChangedMessage: path [

	^ 'Cannot change directory to: ' @env0:, path @env0:printString

]

{ #category : 'Grail-Error Messages' }
os class >> ___directoryNotCreatedMessage: path [
	"NOT CALLED any more: a failed mkdir now always has an errno, from
	mkdir(2) if nothing else (see ___signalDirectoryNotCreated:).  Kept
	because an incremental install cannot remove an env-1 method (Rowan
	deletes it through an env-0 lookup and fails with LookupError 2021)."

	^ 'Cannot create directory: ' @env0:, path @env0:printString

]

{ #category : 'Grail-Error Messages' }
os class >> ___dirFdUnavailableMessage: aFunctionName [

	^ aFunctionName @env0:, ': dir_fd unavailable on this platform'

]

{ #category : 'Grail-Error Messages' }
os class >> ___errnoOfADirectoryNotEmpty [
	"ENOTEMPTY, which Darwin numbers 66 and Linux 39.  It has no OSError
	subclass of its own on either."

	^ self ___isDarwin ifTrue: [66] ifFalse: [39]

]

{ #category : 'Grail-Error Messages' }
os class >> ___errnoOfUnlinkingADirectory [
	"unlink(2) of a directory: EPERM on Darwin (PermissionError), EISDIR on
	Linux (IsADirectoryError).  CPython reports whichever the platform gives."

	^ self ___isDarwin ifTrue: [1] ifFalse: [21]

]

{ #category : 'Grail-Error Messages' }
os class >> ___errorClassForErrno: anErrno [
	"The OSError subclass CPython raises for an errno.  OSError owns the map,
	because CPython's OSError.__new__ consults the same one -- so an errno
	names the same class whether it arrives from here or from
	``OSError(errno, strerror)'' written in Python."

	^ OSError ___classForErrno: anErrno

]

{ #category : 'Grail-File Descriptors' }
os class >> ___fdCallouts [
	"The libc callouts behind the descriptor functions.  A CCallout wraps
	per-process C state, so the table lives in SessionTemps, as strerror's does.

	open(2) is VARIADIC, and it has to be declared so: on Apple arm64 a
	variadic argument travels on the stack rather than in a register, so a
	fixed three-argument declaration would hand open() a garbage mode.

	The key is VERSIONED, and bumped when a callout is added (v2: fsync, v3:
	times and sysconf, v4: uname, v5: umask, v6: fcntl, v7: rename, v8: recv
	and recvfrom, v9: pipe, dup2
	and poll, v10: kill, killpg, waitpid, waitid, getppid, getpgrp, getpgid
	and getsid, v11: confstr, pathconf and fpathconf, v12: chdir and getcwd,
	v13: the ones from chflags to ttyname_r below, v14: the ones from getgroups
	to tcgetpgrp, v15: stat, statx and utimensat, v16: the ones that take a
	directory's descriptor, v17: fcopyfile, v18: the ones only Linux has,
	v19: sendfile, v20: sendto and bind, v21: abort), so a session that cached the older
	table does not answer nil for the new one."

	^ SessionTemps @env0:current
		@env0:at: #'Grail_os_fd_callouts_v21'
		ifAbsentPut: [ | lib d more |
			lib := CLibrary @env0:named: self ___libcName.
			d := SymbolKeyValueDictionary @env0:new.
			d @env0:at: #open put: (CCallout @env0:library: lib name: 'open'
				result: #'int32' args: #(#'ptr' #'int32') varArgsAfter: 2).
			d @env0:at: #close put: (CCallout @env0:library: lib name: 'close'
				result: #'int32' args: #(#'int32')).
			d @env0:at: #read put: (CCallout @env0:library: lib name: 'read'
				result: #'int64' args: #(#'int32' #'ptr' #'uint64')).
			d @env0:at: #write put: (CCallout @env0:library: lib name: 'write'
				result: #'int64' args: #(#'int32' #'ptr' #'uint64')).
			d @env0:at: #lseek put: (CCallout @env0:library: lib name: 'lseek'
				result: #'int64' args: #(#'int32' #'int64' #'int32')).
			d @env0:at: #ftruncate put: (CCallout @env0:library: lib name: 'ftruncate'
				result: #'int32' args: #(#'int32' #'int64')).
			d @env0:at: #abort put: (CCallout @env0:library: lib name: 'abort'
				result: #'void' args: #()).
			d @env0:at: #isatty put: (CCallout @env0:library: lib name: 'isatty'
				result: #'int32' args: #(#'int32')).
			d @env0:at: #fsync put: (CCallout @env0:library: lib name: 'fsync'
				result: #'int32' args: #(#'int32')).
			d @env0:at: #unlink put: (CCallout @env0:library: lib name: 'unlink'
				result: #'int32' args: #(#'ptr')).
			d @env0:at: #chdir put: (CCallout @env0:library: lib name: 'chdir'
				result: #'int32' args: #(#'ptr')).
			d @env0:at: #getcwd put: (CCallout @env0:library: lib name: 'getcwd'
				result: #'uint64' args: #(#'ptr' #'uint64')).
			"macOS answers os.statvfs from statfs(2), whose counts are 64 bits
			wide, and Linux has no chflags, lchflags or lchmod."
			more := (self ___isDarwin
				ifTrue: [#(
					#chflags #int32 #(#ptr #uint32)
					#fcopyfile #int32 #(#int32 #int32 #ptr #uint32)
					#fstatfs #int32 #(#int32 #ptr)
					#lchflags #int32 #(#ptr #uint32)
					#lchmod #int32 #(#ptr #uint32)
					#mknod #int32 #(#ptr #uint32 #int32)
					#select #int32 #(#int32 #ptr #ptr #ptr #ptr)
					#sendfile #int32 #(#int32 #int32 #int64 #ptr #ptr #int32)
					#statfs #int32 #(#ptr #ptr))]
				ifFalse: [#(
					#fdopendir #uint64 #(#int32)
					#fstatvfs #int32 #(#int32 #ptr)
					#mkfifoat #int32 #(#int32 #ptr #uint32)
					#mknodat #int32 #(#int32 #ptr #uint32 #uint64)
					#readdir_r #int32 #(#uint64 #ptr #ptr)
					#mknod #int32 #(#ptr #uint32 #uint64)
					#preadv2 #int64 #(#int32 #ptr #int32 #int64 #int32)
					#pwritev2 #int64 #(#int32 #ptr #int32 #int64 #int32)
					#sendfile #int64 #(#int32 #int32 #ptr #uint64)
					#statx #int32 #(#int32 #ptr #int32 #uint32 #ptr)
					#statvfs #int32 #(#ptr #ptr))])
				@env0:, #(
					#chown #int32 #(#ptr #uint32 #uint32)
					#ctermid #uint64 #(#ptr)
					#closedir #int32 #(#uint64)
					#faccessat #int32 #(#int32 #ptr #int32 #int32)
					#fchmodat #int32 #(#int32 #ptr #uint32 #int32)
					#fchownat #int32 #(#int32 #ptr #uint32 #uint32 #int32)
					#mkdirat #int32 #(#int32 #ptr #uint32)
					#readlinkat #int64 #(#int32 #ptr #ptr #uint64)
					#renameat #int32 #(#int32 #ptr #int32 #ptr)
					#rewinddir #void #(#uint64)
					#symlinkat #int32 #(#ptr #int32 #ptr)
					#unlinkat #int32 #(#int32 #ptr #int32)
					#fchdir #int32 #(#int32)
					#fchmod #int32 #(#int32 #uint32)
					#fchown #int32 #(#int32 #uint32 #uint32)
					#lchown #int32 #(#ptr #uint32 #uint32)
					#linkat #int32 #(#int32 #ptr #int32 #ptr #int32)
					#lockf #int32 #(#int32 #int32 #int64)
					#mkfifo #int32 #(#ptr #uint32)
					#sync #void #()
					#truncate #int32 #(#ptr #int64)
					#ttyname_r #int32 #(#int32 #ptr #uint64)
					#getgroups #int32 #(#int32 #ptr)
					#getgrouplist #int32 #(#ptr #uint32 #ptr #ptr)
					#getloadavg #int32 #(#ptr #int32)
					#getlogin_r #int32 #(#ptr #uint64)
					#getpriority #int32 #(#int32 #uint32)
					#pread #int64 #(#int32 #ptr #uint64 #int64)
					#pwrite #int64 #(#int32 #ptr #uint64 #int64)
					#sched_get_priority_max #int32 #(#int32)
					#sched_get_priority_min #int32 #(#int32)
					#sched_yield #int32 #()
					#tcgetpgrp #int32 #(#int32)
					#futimens #int32 #(#int32 #ptr)
					#utimensat #int32 #(#int32 #ptr #ptr #int32)).
			"An Intel Mac's plain stat and readdir_r have older layouts."
			(self ___isDarwin and: [(System @env0:gemVersionAt: #cpuArchitecture)
					@env0:asLowercase @env0:includesString: 'arm']) ifTrue: [
				more := more @env0:, #(
					#fdopendir #uint64 #(#int32)
					#fstat #int32 #(#int32 #ptr)
					#fstatat #int32 #(#int32 #ptr #ptr #int32)
					#readdir_r #int32 #(#uint64 #ptr #ptr)
					#lstat #int32 #(#ptr #ptr)
					#stat #int32 #(#ptr #ptr))].
			1 @env0:to: more @env0:size by: 3 do: [:i |
				d @env0:at: (more @env0:at: i) put: (CCallout @env0:library: lib
					name: (more @env0:at: i) @env0:asString
					result: (more @env0:at: i @env0:+ 1)
					args: (more @env0:at: i @env0:+ 2))].
			"macOS has these two from version 13, and an older Linux may lack
			some of the others."
			(self ___isDarwin
				ifTrue: [#(#(#mkfifoat #int32 #(#int32 #ptr #uint32))
					#(#mknodat #int32 #(#int32 #ptr #uint32 #int32)))]
				ifFalse: [#(#(#copy_file_range #int64 #(#int32 #ptr #int32 #ptr #uint64 #uint32))
					#(#eventfd #int32 #(#uint32 #int32))
					#(#eventfd_read #int32 #(#int32 #ptr))
					#(#eventfd_write #int32 #(#int32 #uint64))
					#(#fdatasync #int32 #(#int32))
					#(#fgetxattr #int64 #(#int32 #ptr #ptr #uint64))
					#(#flistxattr #int64 #(#int32 #ptr #uint64))
					#(#fremovexattr #int32 #(#int32 #ptr))
					#(#fsetxattr #int32 #(#int32 #ptr #ptr #uint64 #int32))
					#(#getrandom #int64 #(#ptr #uint64 #uint32))
					#(#getresgid #int32 #(#ptr #ptr #ptr))
					#(#getresuid #int32 #(#ptr #ptr #ptr))
					#(#getxattr #int64 #(#ptr #ptr #ptr #uint64))
					#(#lgetxattr #int64 #(#ptr #ptr #ptr #uint64))
					#(#listxattr #int64 #(#ptr #ptr #uint64))
					#(#llistxattr #int64 #(#ptr #ptr #uint64))
					#(#lremovexattr #int32 #(#ptr #ptr))
					#(#lsetxattr #int32 #(#ptr #ptr #ptr #uint64 #int32))
					#(#memfd_create #int32 #(#ptr #uint32))
					#(#pipe2 #int32 #(#ptr #int32))
					#(#posix_fadvise #int32 #(#int32 #int64 #int64 #int32))
					#(#posix_fallocate #int32 #(#int32 #int64 #int64))
					#(#removexattr #int32 #(#ptr #ptr))
					#(#sched_getaffinity #int32 #(#int32 #uint64 #ptr))
					#(#sched_getparam #int32 #(#int32 #ptr))
					#(#sched_getscheduler #int32 #(#int32))
					#(#sched_rr_get_interval #int32 #(#int32 #ptr))
					#(#sched_setaffinity #int32 #(#int32 #uint64 #ptr))
					#(#sched_setparam #int32 #(#int32 #ptr))
					#(#sched_setscheduler #int32 #(#int32 #int32 #ptr))
					#(#setxattr #int32 #(#ptr #ptr #ptr #uint64 #int32))
					#(#splice #int64 #(#int32 #ptr #int32 #ptr #uint64 #uint32))
					#(#syscall #int64 #(#int64 #int32 #uint32)))]) @env0:do: [:each |
					[d @env0:at: (each @env0:at: 1) put: (CCallout @env0:library: lib
						name: (each @env0:at: 1) @env0:asString
						result: (each @env0:at: 2) args: (each @env0:at: 3))]
							@env0:on: Error do: [:ex | ex @env0:return: nil]].
			d @env0:at: #openat put: (CCallout @env0:library: lib name: 'openat'
				result: #'int32' args: #(#'int32' #'ptr' #'int32') varArgsAfter: 3).
			d @env0:at: #ioctl put: (CCallout @env0:library: lib name: 'ioctl'
				result: #'int32' args: #(#'int32' #'uint64') varArgsAfter: 2).
			d @env0:at: #rmdir put: (CCallout @env0:library: lib name: 'rmdir'
				result: #'int32' args: #(#'ptr')).
			d @env0:at: #access put: (CCallout @env0:library: lib name: 'access'
				result: #'int32' args: #(#'ptr' #'int32')).
			d @env0:at: #chmod put: (CCallout @env0:library: lib name: 'chmod'
				result: #'int32' args: #(#'ptr' #'uint32')).
			d @env0:at: #utimes put: (CCallout @env0:library: lib name: 'utimes'
				result: #'int32' args: #(#'ptr' #'ptr')).
			d @env0:at: #lutimes put: (CCallout @env0:library: lib name: 'lutimes'
				result: #'int32' args: #(#'ptr' #'ptr')).
			d @env0:at: #readlink put: (CCallout @env0:library: lib name: 'readlink'
				result: #'int64' args: #(#'ptr' #'ptr' #'uint64')).
			d @env0:at: #symlink put: (CCallout @env0:library: lib name: 'symlink'
				result: #'int32' args: #(#'ptr' #'ptr')).
			d @env0:at: #mkdir put: (CCallout @env0:library: lib name: 'mkdir'
				result: #'int32' args: #(#'ptr' #'uint32')).
			d @env0:at: #rename put: (CCallout @env0:library: lib name: 'rename'
				result: #'int32' args: #(#'ptr' #'ptr')).
			d @env0:at: #times put: (CCallout @env0:library: lib name: 'times'
				result: #'int64' args: #(#'ptr')).
			d @env0:at: #sysconf put: (CCallout @env0:library: lib name: 'sysconf'
				result: #'int64' args: #(#'int32')).
			d @env0:at: #confstr put: (CCallout @env0:library: lib name: 'confstr'
				result: #'uint64' args: #(#'int32' #'ptr' #'uint64')).
			d @env0:at: #pathconf put: (CCallout @env0:library: lib name: 'pathconf'
				result: #'int64' args: #(#'ptr' #'int32')).
			d @env0:at: #fpathconf put: (CCallout @env0:library: lib name: 'fpathconf'
				result: #'int64' args: #(#'int32' #'int32')).
			d @env0:at: #kill put: (CCallout @env0:library: lib name: 'kill'
				result: #'int32' args: #(#'int32' #'int32')).
			d @env0:at: #killpg put: (CCallout @env0:library: lib name: 'killpg'
				result: #'int32' args: #(#'int32' #'int32')).
			d @env0:at: #waitpid put: (CCallout @env0:library: lib name: 'waitpid'
				result: #'int32' args: #(#'int32' #'ptr' #'int32')).
			d @env0:at: #waitid put: (CCallout @env0:library: lib name: 'waitid'
				result: #'int32' args: #(#'int32' #'uint32' #'ptr' #'int32')).
			d @env0:at: #getppid put: (CCallout @env0:library: lib name: 'getppid'
				result: #'int32' args: #()).
			d @env0:at: #getpgrp put: (CCallout @env0:library: lib name: 'getpgrp'
				result: #'int32' args: #()).
			d @env0:at: #getpgid put: (CCallout @env0:library: lib name: 'getpgid'
				result: #'int32' args: #(#'int32')).
			d @env0:at: #getsid put: (CCallout @env0:library: lib name: 'getsid'
				result: #'int32' args: #(#'int32')).
			d @env0:at: #uname put: (CCallout @env0:library: lib name: 'uname'
				result: #'int32' args: #(#'ptr')).
			"mode_t is 16 bits on Darwin and 32 on Linux; umask: masks both ways."
			d @env0:at: #umask put: (CCallout @env0:library: lib name: 'umask'
				result: #'uint32' args: #(#'uint32')).
			"fcntl(2) is variadic too: its third argument goes as a type and a
			value, { fd . cmd . #'int32' . arg }."
			d @env0:at: #fcntl put: (CCallout @env0:library: lib name: 'fcntl'
				result: #'int32' args: #(#'int32' #'int32') varArgsAfter: 2).
			"A socket's descriptor, for what GsSocket cannot do: MSG_PEEK and
			reading a datagram (PyRawSocket >> ___recvWith___:flags:), and
			sending an empty one (___sendEmptyDatagram___:to:), and bind()
			without SO_REUSEADDR (bind:)."
			d @env0:at: #bind put: (CCallout @env0:library: lib name: 'bind'
				result: #'int32' args: #(#'int32' #'ptr' #'uint32')).
			d @env0:at: #recv put: (CCallout @env0:library: lib name: 'recv'
				result: #'int64' args: #(#'int32' #'ptr' #'uint64' #'int32')).
			d @env0:at: #recvfrom put: (CCallout @env0:library: lib name: 'recvfrom'
				result: #'int64' args: #(#'int32' #'ptr' #'uint64' #'int32' #'ptr' #'ptr')).
			d @env0:at: #sendto put: (CCallout @env0:library: lib name: 'sendto'
				result: #'int64' args: #(#'int32' #'ptr' #'uint64' #'int32' #'ptr' #'uint32')).
			d @env0:at: #pipe put: (CCallout @env0:library: lib name: 'pipe'
				result: #'int32' args: #(#'ptr')).
			d @env0:at: #dup2 put: (CCallout @env0:library: lib name: 'dup2'
				result: #'int32' args: #(#'int32' #'int32')).
			"nfds_t is 32 bits on Darwin and 64 on Linux; a small count passed as
			64 is right for both."
			d @env0:at: #poll put: (CCallout @env0:library: lib name: 'poll'
				result: #'int32' args: #(#'ptr' #'uint64' #'int32')).
			d]

]

{ #category : 'Grail-Process Ids' }
os class >> ___idCallouts [
	"getuid, geteuid, getgid and getegid.  A CCallout wraps per-process C state,
	so the table lives in SessionTemps, as the descriptor callouts' does.
	uid_t and gid_t are unsigned 32-bit on both Darwin and Linux."

	^ SessionTemps @env0:current
		@env0:at: #'Grail_os_id_callouts'
		ifAbsentPut: [ | lib d |
			lib := CLibrary @env0:named: self ___libcName.
			d := SymbolKeyValueDictionary @env0:new.
			#('getuid' 'geteuid' 'getgid' 'getegid') @env0:do: [:each |
				d @env0:at: each @env0:asSymbol
					put: (CCallout @env0:library: lib name: each
						result: #'uint32' args: #())].
			d]

]

{ #category : 'Grail-File Descriptors' }
os class >> ___inheritableFds___ [
	"The descriptors os.set_inheritable has made inheritable in this session.
	A file or a socket is not in ___openFds, and a child is to have it only when
	it is here (PyProcessSpawner class >> ___keepFromChildren___).  One of these
	may have been closed since."

	^ SessionTemps @env0:current
		@env0:at: #'Grail_os_inheritable_fds'
		ifAbsentPut: [IdentitySet @env0:new]

]

{ #category : 'Grail-File Descriptors' }
os class >> ___isClosedStandardFd___: n [
	"Whether n was closed when ./grail was started and the program has put
	nothing there since (___closedStandardFds___)."

	^ (self ___closedStandardFds___ @env0:includes: n)
		and: [(self ___openFds @env0:includes: n) @env0:not]

]

{ #category : 'Grail-Error Messages' }
os class >> ___isDarwin [
	"Which platform's errno numbering and libc naming applies.  The errnos a
	FILE operation reports agree on Darwin and Linux except where a method
	below says otherwise."

	^ (System @env0:gemVersionAt: #osName) @env0:= 'Darwin'

]

{ #category : 'Grail-File Descriptors' }
os class >> ___isStandardDescriptor___: n [
	"Whether n is 0, 1 or 2 and stands for this program's own standard input,
	output or error, as it does in a script that ./grail runs.  Elsewhere the
	numbers are the gem's: the log of one a NetLDI started, or the standard
	streams of the application a linked gem runs in, and os refuses them.

	Whoever installs the console says so, in the third slot of its box: the
	descriptor the sink writes to (scripts/grail.tpz).  The sink is never asked,
	since a ClientForwarder forwards every send (builtins >>
	___consoleWrite___:)."

	| key box |
	(n @env0:between: 0 and: 2) ifFalse: [^ false].
	(self ___closedStandardFds___ @env0:includes: n) ifTrue: [^ false].
	key := n @env0:= 2 ifTrue: [#'GrailConsoleErr'] ifFalse: [#'GrailConsole'].
	box := SessionTemps @env0:current @env0:at: key otherwise: nil.
	^ box ~~ nil
		and: [box @env0:size @env0:> 2
		and: [(box @env0:at: 3) == (n @env0:max: 1)]]

]

{ #category : 'Grail-Error Messages' }
os class >> ___libcName [
	"By the soname the loader resolves, as zlib names libz: glibc's runtime
	soname on Linux."

	^ self ___isDarwin
		ifTrue: ['libc.dylib']
		ifFalse: ['libc.so.6']

]

{ #category : 'Grail-Error Messages' }
os class >> ___listingFailedMessage: path [

	^ 'Cannot list directory: ' @env0:, path @env0:printString

]

{ #category : 'Grail-File Descriptors' }
os class >> ___maySessionUse___: n [
	"Whether os may read, write, copy or close descriptor n: one this session
	opened (___openFds), or one of the program's own standard streams."

	^ (self ___openFds @env0:includes: n) or: [self ___isStandardDescriptor___: n]

]

{ #category : 'Grail-Error Messages' }
os class >> ___missingArgumentMessage: aName at: anIndex for: aFunctionName [

	^ aFunctionName @env0:, '() missing required argument ''' @env0:, aName
		@env0:, ''' (pos ' @env0:, anIndex @env0:printString @env0:, ')'

]

{ #category : 'Grail-Initialization' }
os class >> ___nameTables___ [
	"This platform's row of ___nameTablesDarwin___:."

	^ self ___nameTablesDarwin___: self ___isDarwin

]

{ #category : 'Grail-Initialization' }
os class >> ___nameTablesDarwin___: isDarwin [
	"os.confstr_names, os.pathconf_names and os.sysconf_names, as name, number
	pairs in CPython's order: what confstr(3), pathconf(3) and sysconf(3) are
	asked for by number.  Measured as ___constantsDarwin___:'s values were."

	| d |
	d := SymbolKeyValueDictionary @env0:new.
	isDarwin
		ifTrue: [
			d @env0:at: #confstr_names put: #(
				'CS_PATH' 1 'CS_XBS5_ILP32_OFF32_CFLAGS' 20
				'CS_XBS5_ILP32_OFF32_LDFLAGS' 21 'CS_XBS5_ILP32_OFF32_LIBS' 22
				'CS_XBS5_ILP32_OFF32_LINTFLAGS' 23 'CS_XBS5_ILP32_OFFBIG_CFLAGS' 24
				'CS_XBS5_ILP32_OFFBIG_LDFLAGS' 25 'CS_XBS5_ILP32_OFFBIG_LIBS' 26
				'CS_XBS5_ILP32_OFFBIG_LINTFLAGS' 27 'CS_XBS5_LP64_OFF64_CFLAGS' 28
				'CS_XBS5_LP64_OFF64_LDFLAGS' 29 'CS_XBS5_LP64_OFF64_LIBS' 30
				'CS_XBS5_LP64_OFF64_LINTFLAGS' 31 'CS_XBS5_LPBIG_OFFBIG_CFLAGS' 32
				'CS_XBS5_LPBIG_OFFBIG_LDFLAGS' 33 'CS_XBS5_LPBIG_OFFBIG_LIBS' 34
				'CS_XBS5_LPBIG_OFFBIG_LINTFLAGS' 35).
			d @env0:at: #pathconf_names put: #(
				'PC_ASYNC_IO' 17 'PC_CHOWN_RESTRICTED' 7 'PC_FILESIZEBITS' 18
				'PC_LINK_MAX' 1 'PC_MAX_CANON' 2 'PC_MAX_INPUT' 3 'PC_NAME_MAX' 4
				'PC_NO_TRUNC' 8 'PC_PATH_MAX' 5 'PC_PIPE_BUF' 6 'PC_PRIO_IO' 19
				'PC_SYNC_IO' 25 'PC_VDISABLE' 9 'PC_MIN_HOLE_SIZE' 27
				'PC_ALLOC_SIZE_MIN' 16 'PC_REC_INCR_XFER_SIZE' 20 'PC_REC_MAX_XFER_SIZE' 21
				'PC_REC_MIN_XFER_SIZE' 22 'PC_REC_XFER_ALIGN' 23 'PC_SYMLINK_MAX' 24).
			d @env0:at: #sysconf_names put: #(
				'SC_2_CHAR_TERM' 20 'SC_2_C_BIND' 18 'SC_2_C_DEV' 19 'SC_2_FORT_DEV' 21
				'SC_2_FORT_RUN' 22 'SC_2_LOCALEDEF' 23 'SC_2_SW_DEV' 24 'SC_2_UPE' 25
				'SC_2_VERSION' 17 'SC_AIO_LISTIO_MAX' 42 'SC_AIO_MAX' 43
				'SC_AIO_PRIO_DELTA_MAX' 44 'SC_ARG_MAX' 1 'SC_ASYNCHRONOUS_IO' 28
				'SC_ATEXIT_MAX' 107 'SC_BC_BASE_MAX' 9 'SC_BC_DIM_MAX' 10
				'SC_BC_SCALE_MAX' 11 'SC_BC_STRING_MAX' 12 'SC_CHILD_MAX' 2 'SC_CLK_TCK' 3
				'SC_COLL_WEIGHTS_MAX' 13 'SC_DELAYTIMER_MAX' 45 'SC_EXPR_NEST_MAX' 14
				'SC_FSYNC' 38 'SC_GETGR_R_SIZE_MAX' 70 'SC_GETPW_R_SIZE_MAX' 71
				'SC_IOV_MAX' 56 'SC_JOB_CONTROL' 6 'SC_LINE_MAX' 15 'SC_LOGIN_NAME_MAX' 73
				'SC_MAPPED_FILES' 47 'SC_MEMLOCK' 30 'SC_MEMLOCK_RANGE' 31
				'SC_MEMORY_PROTECTION' 32 'SC_MESSAGE_PASSING' 33 'SC_MQ_OPEN_MAX' 46
				'SC_MQ_PRIO_MAX' 75 'SC_NGROUPS_MAX' 4 'SC_NPROCESSORS_CONF' 57
				'SC_NPROCESSORS_ONLN' 58 'SC_OPEN_MAX' 5 'SC_PAGESIZE' 29 'SC_PAGE_SIZE' 29
				'SC_PASS_MAX' 131 'SC_PHYS_PAGES' 200 'SC_PRIORITIZED_IO' 34
				'SC_PRIORITY_SCHEDULING' 35 'SC_REALTIME_SIGNALS' 36 'SC_RE_DUP_MAX' 16
				'SC_RTSIG_MAX' 48 'SC_SAVED_IDS' 7 'SC_SEMAPHORES' 37 'SC_SEM_NSEMS_MAX' 49
				'SC_SEM_VALUE_MAX' 50 'SC_SHARED_MEMORY_OBJECTS' 39 'SC_SIGQUEUE_MAX' 51
				'SC_STREAM_MAX' 26 'SC_SYNCHRONIZED_IO' 40 'SC_THREADS' 96
				'SC_THREAD_ATTR_STACKADDR' 82 'SC_THREAD_ATTR_STACKSIZE' 83
				'SC_THREAD_DESTRUCTOR_ITERATIONS' 85 'SC_THREAD_KEYS_MAX' 86
				'SC_THREAD_PRIORITY_SCHEDULING' 89 'SC_THREAD_PRIO_INHERIT' 87
				'SC_THREAD_PRIO_PROTECT' 88 'SC_THREAD_PROCESS_SHARED' 90
				'SC_THREAD_SAFE_FUNCTIONS' 91 'SC_THREAD_STACK_MIN' 93
				'SC_THREAD_THREADS_MAX' 94 'SC_TIMERS' 41 'SC_TIMER_MAX' 52
				'SC_TTY_NAME_MAX' 101 'SC_TZNAME_MAX' 27 'SC_VERSION' 8
				'SC_XBS5_ILP32_OFF32' 122 'SC_XBS5_ILP32_OFFBIG' 123
				'SC_XBS5_LP64_OFF64' 124 'SC_XBS5_LPBIG_OFFBIG' 125 'SC_XOPEN_CRYPT' 108
				'SC_XOPEN_ENH_I18N' 109 'SC_XOPEN_LEGACY' 110 'SC_XOPEN_REALTIME' 111
				'SC_XOPEN_REALTIME_THREADS' 112 'SC_XOPEN_SHM' 113 'SC_XOPEN_UNIX' 115
				'SC_XOPEN_VERSION' 116 'SC_XOPEN_XCU_VERSION' 121).]
		ifFalse: [
			d @env0:at: #confstr_names put: #(
				'CS_GNU_LIBC_VERSION' 2 'CS_GNU_LIBPTHREAD_VERSION' 3
				'CS_LFS64_CFLAGS' 1004 'CS_LFS64_LDFLAGS' 1005 'CS_LFS64_LIBS' 1006
				'CS_LFS64_LINTFLAGS' 1007 'CS_LFS_CFLAGS' 1000 'CS_LFS_LDFLAGS' 1001
				'CS_LFS_LIBS' 1002 'CS_LFS_LINTFLAGS' 1003 'CS_PATH' 0
				'CS_XBS5_ILP32_OFF32_CFLAGS' 1100 'CS_XBS5_ILP32_OFF32_LDFLAGS' 1101
				'CS_XBS5_ILP32_OFF32_LIBS' 1102 'CS_XBS5_ILP32_OFF32_LINTFLAGS' 1103
				'CS_XBS5_ILP32_OFFBIG_CFLAGS' 1104 'CS_XBS5_ILP32_OFFBIG_LDFLAGS' 1105
				'CS_XBS5_ILP32_OFFBIG_LIBS' 1106 'CS_XBS5_ILP32_OFFBIG_LINTFLAGS' 1107
				'CS_XBS5_LP64_OFF64_CFLAGS' 1108 'CS_XBS5_LP64_OFF64_LDFLAGS' 1109
				'CS_XBS5_LP64_OFF64_LIBS' 1110 'CS_XBS5_LP64_OFF64_LINTFLAGS' 1111
				'CS_XBS5_LPBIG_OFFBIG_CFLAGS' 1112 'CS_XBS5_LPBIG_OFFBIG_LDFLAGS' 1113
				'CS_XBS5_LPBIG_OFFBIG_LIBS' 1114 'CS_XBS5_LPBIG_OFFBIG_LINTFLAGS' 1115).
			d @env0:at: #pathconf_names put: #(
				'PC_ASYNC_IO' 10 'PC_CHOWN_RESTRICTED' 6 'PC_FILESIZEBITS' 13
				'PC_LINK_MAX' 0 'PC_MAX_CANON' 1 'PC_MAX_INPUT' 2 'PC_NAME_MAX' 3
				'PC_NO_TRUNC' 7 'PC_PATH_MAX' 4 'PC_PIPE_BUF' 5 'PC_PRIO_IO' 11
				'PC_SOCK_MAXBUF' 12 'PC_SYNC_IO' 9 'PC_VDISABLE' 8 'PC_ALLOC_SIZE_MIN' 18
				'PC_REC_INCR_XFER_SIZE' 14 'PC_REC_MAX_XFER_SIZE' 15
				'PC_REC_MIN_XFER_SIZE' 16 'PC_REC_XFER_ALIGN' 17 'PC_SYMLINK_MAX' 19).
			d @env0:at: #sysconf_names put: #(
				'SC_2_CHAR_TERM' 95 'SC_2_C_BIND' 47 'SC_2_C_DEV' 48 'SC_2_C_VERSION' 96
				'SC_2_FORT_DEV' 49 'SC_2_FORT_RUN' 50 'SC_2_LOCALEDEF' 52 'SC_2_SW_DEV' 51
				'SC_2_UPE' 97 'SC_2_VERSION' 46 'SC_AIO_LISTIO_MAX' 23 'SC_AIO_MAX' 24
				'SC_AIO_PRIO_DELTA_MAX' 25 'SC_ARG_MAX' 0 'SC_ASYNCHRONOUS_IO' 12
				'SC_ATEXIT_MAX' 87 'SC_AVPHYS_PAGES' 86 'SC_BC_BASE_MAX' 36
				'SC_BC_DIM_MAX' 37 'SC_BC_SCALE_MAX' 38 'SC_BC_STRING_MAX' 39
				'SC_CHARCLASS_NAME_MAX' 45 'SC_CHAR_BIT' 101 'SC_CHAR_MAX' 102
				'SC_CHAR_MIN' 103 'SC_CHILD_MAX' 1 'SC_CLK_TCK' 2 'SC_COLL_WEIGHTS_MAX' 40
				'SC_DELAYTIMER_MAX' 26 'SC_EQUIV_CLASS_MAX' 41 'SC_EXPR_NEST_MAX' 42
				'SC_FSYNC' 15 'SC_GETGR_R_SIZE_MAX' 69 'SC_GETPW_R_SIZE_MAX' 70
				'SC_INT_MAX' 104 'SC_INT_MIN' 105 'SC_IOV_MAX' 60 'SC_JOB_CONTROL' 7
				'SC_LINE_MAX' 43 'SC_LOGIN_NAME_MAX' 71 'SC_LONG_BIT' 106
				'SC_MAPPED_FILES' 16 'SC_MB_LEN_MAX' 108 'SC_MEMLOCK' 17
				'SC_MEMLOCK_RANGE' 18 'SC_MEMORY_PROTECTION' 19 'SC_MESSAGE_PASSING' 20
				'SC_MQ_OPEN_MAX' 27 'SC_MQ_PRIO_MAX' 28 'SC_NGROUPS_MAX' 3
				'SC_NL_ARGMAX' 119 'SC_NL_LANGMAX' 120 'SC_NL_MSGMAX' 121 'SC_NL_NMAX' 122
				'SC_NL_SETMAX' 123 'SC_NL_TEXTMAX' 124 'SC_NPROCESSORS_CONF' 83
				'SC_NPROCESSORS_ONLN' 84 'SC_NZERO' 109 'SC_OPEN_MAX' 4 'SC_PAGESIZE' 30
				'SC_PAGE_SIZE' 30 'SC_PASS_MAX' 88 'SC_PHYS_PAGES' 85 'SC_PII' 53
				'SC_PII_INTERNET' 56 'SC_PII_INTERNET_DGRAM' 62 'SC_PII_INTERNET_STREAM' 61
				'SC_PII_OSI' 57 'SC_PII_OSI_CLTS' 64 'SC_PII_OSI_COTS' 63 'SC_PII_OSI_M' 65
				'SC_PII_SOCKET' 55 'SC_PII_XTI' 54 'SC_POLL' 58 'SC_PRIORITIZED_IO' 13
				'SC_PRIORITY_SCHEDULING' 10 'SC_REALTIME_SIGNALS' 9 'SC_RE_DUP_MAX' 44
				'SC_RTSIG_MAX' 31 'SC_SAVED_IDS' 8 'SC_SCHAR_MAX' 111 'SC_SCHAR_MIN' 112
				'SC_SELECT' 59 'SC_SEMAPHORES' 21 'SC_SEM_NSEMS_MAX' 32
				'SC_SEM_VALUE_MAX' 33 'SC_SHARED_MEMORY_OBJECTS' 22 'SC_SHRT_MAX' 113
				'SC_SHRT_MIN' 114 'SC_SIGQUEUE_MAX' 34 'SC_SSIZE_MAX' 110 'SC_STREAM_MAX' 5
				'SC_SYNCHRONIZED_IO' 14 'SC_THREADS' 67 'SC_THREAD_ATTR_STACKADDR' 77
				'SC_THREAD_ATTR_STACKSIZE' 78 'SC_THREAD_DESTRUCTOR_ITERATIONS' 73
				'SC_THREAD_KEYS_MAX' 74 'SC_THREAD_PRIORITY_SCHEDULING' 79
				'SC_THREAD_PRIO_INHERIT' 80 'SC_THREAD_PRIO_PROTECT' 81
				'SC_THREAD_PROCESS_SHARED' 82 'SC_THREAD_SAFE_FUNCTIONS' 68
				'SC_THREAD_STACK_MIN' 75 'SC_THREAD_THREADS_MAX' 76 'SC_TIMERS' 11
				'SC_TIMER_MAX' 35 'SC_TTY_NAME_MAX' 72 'SC_TZNAME_MAX' 6 'SC_T_IOV_MAX' 66
				'SC_UCHAR_MAX' 115 'SC_UINT_MAX' 116 'SC_UIO_MAXIOV' 60 'SC_ULONG_MAX' 117
				'SC_USHRT_MAX' 118 'SC_VERSION' 29 'SC_WORD_BIT' 107
				'SC_XBS5_ILP32_OFF32' 125 'SC_XBS5_ILP32_OFFBIG' 126
				'SC_XBS5_LP64_OFF64' 127 'SC_XBS5_LPBIG_OFFBIG' 128 'SC_XOPEN_CRYPT' 92
				'SC_XOPEN_ENH_I18N' 93 'SC_XOPEN_LEGACY' 129 'SC_XOPEN_REALTIME' 130
				'SC_XOPEN_REALTIME_THREADS' 131 'SC_XOPEN_SHM' 94 'SC_XOPEN_UNIX' 91
				'SC_XOPEN_VERSION' 89 'SC_XOPEN_XCU_VERSION' 90 'SC_XOPEN_XPG2' 98
				'SC_XOPEN_XPG3' 99 'SC_XOPEN_XPG4' 100 'SC_MINSIGSTKSZ' 249).].
	^ d

]

{ #category : 'Grail-File Descriptors' }
os class >> ___negativeDescriptorMessage: aDescriptor [

	^ 'file descriptor cannot be a negative integer (' @env0:, aDescriptor @env0:printString @env0:, ')'

]

{ #category : 'Grail-File Descriptors' }
os class >> ___nonIntegerFilenoMessage [

	^ 'fileno() returned a non-integer'

]

{ #category : 'Grail-File Descriptors' }
os class >> ___notAFileDescriptorMessage [

	^ 'argument must be an int, or have a fileno() method.'

]

{ #category : 'Grail-File Descriptors' }
os class >> ___openFds [
	"The descriptors os.open has handed out in this session and os.close has
	not yet taken back.  Per session, like the descriptors themselves: they
	belong to this gem's process."

	^ SessionTemps @env0:current
		@env0:at: #'Grail_os_open_fds'
		ifAbsentPut: [IdentitySet @env0:new]

]

{ #category : 'Grail-Initialization' }
os class >> ___openFlags [
	"This platform's row of ___openFlagsDarwin:arch:."

	^ self
		___openFlagsDarwin: self ___isDarwin
		arch: (System @env0:gemVersionAt: #cpuArchitecture)

]

{ #category : 'Grail-Initialization' }
os class >> ___openFlagsDarwin: isDarwin arch: anArchitecture [
	"The open(2) flags whose numbers differ by platform, as glibc and Darwin's
	<fcntl.h> define them.  Linux's O_NOFOLLOW is itself per-architecture:
	x86_64 keeps the historic 0400000, aarch64 uses 0100000.  O_DIRECTORY and
	O_DIRECT differ between the two as well, and O_TMPFILE contains O_DIRECTORY.
	The flags one number of which serves a whole platform are in
	___constantsDarwin___:.

	The platform is an ARGUMENT so every row can be exercised from any one
	machine: OsFileDescriptorsTestCase asks for the Linux rows on a Mac.  The
	first version read the platform itself, and its Linux branch -- which no
	Mac run ever executed -- carried a missing pair of parentheses that turned
	``at:put:'' into an at:put:ifTrue:ifFalse: send, so os failed to
	initialise on the first Linux install."

	| d arch nofollow directory direct |
	d := SymbolKeyValueDictionary @env0:new.
	isDarwin ifTrue: [
		d @env0:at: #O_APPEND put: 8.
		d @env0:at: #O_CREAT put: 512.
		d @env0:at: #O_TRUNC put: 1024.
		d @env0:at: #O_EXCL put: 2048.
		d @env0:at: #O_NOFOLLOW put: 256.
		d @env0:at: #O_CLOEXEC put: 16777216.
		d @env0:at: #O_NONBLOCK put: 4.
		d @env0:at: #O_DIRECTORY put: 16r100000.
		^ d].
	arch := anArchitecture @env0:asLowercase.
	((arch @env0:includesString: 'arm') @env0:or: [arch @env0:includesString: 'aarch'])
		ifTrue: [nofollow := 32768. directory := 16384. direct := 65536]
		ifFalse: [nofollow := 131072. directory := 65536. direct := 16384].
	d @env0:at: #O_APPEND put: 1024.
	d @env0:at: #O_CREAT put: 64.
	d @env0:at: #O_TRUNC put: 512.
	d @env0:at: #O_EXCL put: 128.
	d @env0:at: #O_NOFOLLOW put: nofollow.
	d @env0:at: #O_CLOEXEC put: 524288.
	d @env0:at: #O_NONBLOCK put: 2048.
	d @env0:at: #O_DIRECTORY put: directory.
	d @env0:at: #O_DIRECT put: direct.
	d @env0:at: #O_TMPFILE put: (16r400000 @env0:bitOr: directory).
	^ d

]

{ #category : 'Grail-Error Messages' }
os class >> ___pathKinds [
	"What a path argument may be, in the words of CPython's refusal."

	^ 'string, bytes or os.PathLike'

]

{ #category : 'Grail-Error Messages' }
os class >> ___pathOrDescriptorKinds [

	^ 'string, bytes, os.PathLike or integer'

]

{ #category : 'Grail-Error Messages' }
os class >> ___pathOrNoneKinds [

	^ 'string, bytes, os.PathLike, integer or None'

]

{ #category : 'Grail-Error Messages' }
os class >> ___pathTypeMessageFor: aFunctionName arg: anArgName accepting: anAcceptedKinds given: anObject [
	"CPython's path converter refuses an argument of the wrong type in these
	words, naming the function, the argument and what it does accept
	(Modules/posixmodule.c:1457)."

	^ aFunctionName @env0:, ': ' @env0:, anArgName @env0:, ' should be ' @env0:, anAcceptedKinds
		@env0:, ', not ' @env0:, (anObject ___pyTypeNameForError___) @env0:asString

]

{ #category : 'Grail-File Descriptors' }
os class >> ___pipeFds [
	"Those of ___openFds that are an end of a pipe os.pipe made, or a copy of
	one: the descriptors a read or a write can wait on for as long as another
	Python thread takes (os >> ___awaitPipe___:for:)."

	^ SessionTemps @env0:current
		@env0:at: #'Grail_os_pipe_fds'
		ifAbsentPut: [IdentitySet @env0:new]

]

{ #category : 'Grail-File Descriptors' }
os class >> ___readWriteBufferMessageFor: aPosition given: anObject [
	"readinto() refuses a buffer it cannot write into in these words, naming
	the argument by its position."

	^ 'readinto() argument ' @env0:, aPosition @env0:printString
		@env0:, ' must be read-write bytes-like object, not '
		@env0:, (bytes ___pyTypeNameOf___: anObject)

]

{ #category : 'Grail-Error Messages' }
os class >> ___renameFailedMessage: anOldPath to: aNewPath [

	^ 'Cannot rename: ' @env0:, anOldPath @env0:printString @env0:, ' to ' @env0:, aNewPath @env0:printString

]

{ #category : 'Grail-Error Messages' }
os class >> ___statFailedMessage: path [

	^ 'Cannot stat: ' @env0:, path @env0:printString

]

{ #category : 'Grail-Error Messages' }
os class >> ___strerrorCallout [
	"A CCallout wraps per-process C state, so it is cached in SessionTemps and
	each gem builds its own on first use, as zlib's callouts are."

	^ SessionTemps @env0:current
		@env0:at: #'Grail_os_strerror_callout'
		ifAbsentPut: [
			CCallout
				@env0:library: (CLibrary @env0:named: self ___libcName)
				name: 'strerror'
				result: #'char*'
				args: #(#'int32')]

]

{ #category : 'Grail-Error Messages' }
os class >> ___symlinkNotCreatedMessage: path [

	^ 'Cannot create symbolic link: ' @env0:, path @env0:printString

]

{ #category : 'Grail-Built-in Functions' }
os class >> ___utsnameFieldLength [

	"The size of each name in a struct utsname: _SYS_NAMELEN on Darwin
	(<sys/utsname.h>), _UTSNAME_LENGTH in glibc (<bits/utsname.h>)."

	^ self ___isDarwin
		ifTrue: [256]
		ifFalse: [65]

]

{ #category : 'Grail-Process Management' }
os class >> ___waitNumbers___ [
	"<sys/wait.h>'s numbers on this platform."

	^ self ___waitNumbersDarwin___: self ___isDarwin

]

{ #category : 'Grail-Process Management' }
os class >> ___waitNumbersDarwin___: isDarwin [
	"<sys/wait.h>'s numbers.  The platform is an ARGUMENT, as
	___openFlagsDarwin:arch:'s is, so a test can ask for either's.  options is
	the mask waitpid(2) accepts; the rest is EINVAL.  Linux's has __WALL and
	__WCLONE's neighbour __WNOTHREAD, which CPython does not name."

	| d |
	d := SymbolKeyValueDictionary @env0:new.
	d @env0:at: #WNOHANG put: 1.
	d @env0:at: #WUNTRACED put: 2.
	d @env0:at: #WEXITED put: 4.
	isDarwin
		ifTrue: [
			d @env0:at: #WCONTINUED put: 16.
			d @env0:at: #WNOWAIT put: 32.
			d @env0:at: #WSTOPPED put: 8.
			d @env0:at: #options put: 16r13]
		ifFalse: [
			d @env0:at: #WCONTINUED put: 8.
			d @env0:at: #WNOWAIT put: 16r1000000.
			d @env0:at: #WSTOPPED put: 2.
			d @env0:at: #options put: 16r6000000B].
	^ d

]

{ #category : 'Grail-File Descriptors' }
os >> ___adoptPipe___: n [
	"A descriptor of this session's own, in blocking mode, for the GsSocket over
	descriptor n.  The two share the mode, so the caller closes the socket.

	Nothing sends this since subprocess starts its children with posix_spawn(3); an
	env-1 method cannot be removed yet (rowan/needs-newer-rowan.txt)."

	| fd |
	fd := self ___dupNonInheritable___: n.
	self @env0:class ___pipeFds @env0:add: fd.
	self set_blocking: fd _: true.
	^ fd

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___applyChmod___: aPath mode: aMode [
	"Set aPath's permission bits to aMode and answer None.  The one place that
	actually changes a mode; os.chmod funnels here once its arguments are
	settled.

	chmod(2), through libc, with the path as the exact bytes it names
	(___cPathFor:).  This ran chmod(1) through the shell, because GsFile can
	read a mode but not write one -- and a shell command is a String, which
	cannot carry a filename that is not valid UTF-8, so a file os.listdir
	answered as a surrogate-escaped str could not be chmod'ed at all.  The
	system call also reports its own errno, where the shell reported nothing
	and success had to be measured by stat'ing the file again.

	ONLY THE LOW 12 BITS are sent.  CPython hands the mode straight to chmod(2),
	which ignores the file-type bits; measured, ``os.chmod(f, 0o100644)'' leaves
	a file at 0o644 under CPython 3.14.6, and the mask keeps the argument
	inside mode_t on every platform."

	| path |
	path := self ___fsPathChecked___: aPath for: 'chmod' arg: 'path'.
	self ___libc: #chmod
		with: { self ___cPathFor: path. aMode @env0:bitAnd: 8r7777 }
		ifFail: [:errno | ^ self ___signalErrno: errno filename: path].
	^ None

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___applyUtime___: path atime: at mtime: mt follow: follow [
	"As ___applyUtime___:atime:mtime:in:follow:, with no directory.  Nothing calls
	it: it stays because an upgrade cannot remove an env-1 method
	(rowan/needs-newer-rowan.txt)."

	^ self ___applyUtime___: path atime: at mtime: mt in: nil follow: follow

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___applyUtime___: aPath atime: at mtime: mt in: dirFd follow: followSymlinks [
	"Set the access and modification times of aPath, a path or an open file's
	descriptor, to at and mt, in nanoseconds since 1970, or both to the system's
	own clock when at is nil.  Every os.utime spelling funnels here.

	utimensat(2), or futimens(2) for a descriptor.  Each time is a struct
	timespec, {seconds, nanoseconds}, two int64s.

	The range check comes FIRST, so an out-of-range timestamp is an
	OverflowError rather than a FileNotFoundError: argument conversion, then
	the system call, the order CPython reports them in.  Its bound is time_t's,
	as CPython's is."

	| path times |
	path := (self ___isDescriptorArgument___: aPath)
		ifTrue: [self ___fileDescriptorArgument___: aPath]
		ifFalse: [
			self ___fsPathChecked___: aPath for: 'utime' arg: 'path'
				accepting: self @env0:class ___pathOrDescriptorKinds].
	at == nil ifFalse: [
		times := CByteArray @env0:gcMalloc: 32.
		{ at. mt } @env0:doWithIndex: [:t :i | | seconds |
			seconds := t @env0:// 1000000000.
			(seconds @env0:between: -9223372036854775808 and: 9223372036854775807) ifFalse: [
				^ OverflowError ___signal___: 'timestamp out of range for platform time_t'].
			times @env0:int64At: i @env0:- 1 @env0:* 16 put: seconds.
			times @env0:int64At: i @env0:- 1 @env0:* 16 @env0:+ 8 put: t @env0:\\ 1000000000]].
	(path @env0:isKindOf: Integer) ifTrue: [
		dirFd == nil ifFalse: [
			^ ValueError ___signal___: 'utime: can''t specify dir_fd without matching path'].
		followSymlinks ifFalse: [
			^ ValueError ___signal___: 'utime: cannot use fd and follow_symlinks together'].
		self ___libc: #futimens with: { self ___pathDescriptor___: path. times }
			ifFail: [:errno | ^ self ___signalErrno: errno filename: path].
		^ None].
	self ___libc: #utimensat
		with: { dirFd == nil ifTrue: [self @env0:class ___atCwd___] ifFalse: [dirFd].
			self ___cPathFor: path. times.
			followSymlinks ifTrue: [0] ifFalse: [self ___noFollowFlag___] }
		ifFail: [:errno | ^ self ___signalErrno: errno filename: path].
	^ None

]

{ #category : 'Grail-Calling Convention' }
os >> ___arguments___: names defaults: defaults positional: positional kw: kwargs for: aFunctionName [
	"The values of a function's parameters, as CPython's argument clinic binds
	them.  names holds them all; defaults holds one Array for each: #() for a
	required parameter, { value } for an optional one, and { value. true } for
	one that is keyword-only."

	| values limit required given |
	limit := (defaults @env0:select: [:each | each @env0:size @env0:< 2]) @env0:size.
	required := (defaults @env0:select: [:each | each @env0:isEmpty]) @env0:size.
	given := positional @env0:size.
	given @env0:> limit ifTrue: [
		^ TypeError ___signal___: (((((aFunctionName @env0:, '() takes ')
			@env0:, (required @env0:= limit ifTrue: ['exactly '] ifFalse: ['at most ']))
			@env0:, limit @env0:printString) @env0:, ' positional argument')
			@env0:, (limit @env0:= 1 ifTrue: [' ('] ifFalse: ['s (']))
			@env0:, given @env0:printString @env0:, ' given)'].
	values := Array @env0:new: names @env0:size.
	1 @env0:to: names @env0:size do: [:i | | name default |
		name := names @env0:at: i.
		default := defaults @env0:at: i.
		(kwargs notNil and: [kwargs @env0:includesKey: name])
			ifTrue: [values @env0:at: i put: (kwargs @env0:at: name)]
			ifFalse: [
				i @env0:<= given
					ifTrue: [values @env0:at: i put: (positional @env0:at: i)]
					ifFalse: [
						default @env0:isEmpty ifTrue: [
							^ TypeError ___signal___: (self @env0:class
								___missingArgumentMessage: name at: i for: aFunctionName)].
						values @env0:at: i put: (default @env0:at: 1)]]].
	kwargs == nil ifFalse: [
		1 @env0:to: given do: [:i | | name |
			name := names @env0:at: i.
			(kwargs @env0:includesKey: name) ifTrue: [
				^ TypeError ___signal___: ((((('argument for ' @env0:, aFunctionName)
					@env0:, '() given by name (''') @env0:, name) @env0:, ''') and position (')
					@env0:, i @env0:printString) @env0:, ')']].
		kwargs @env0:keysDo: [:key |
			(names @env0:includes: key @env0:asString) ifFalse: [
				^ TypeError ___signal___: ((aFunctionName
					@env0:, '() got an unexpected keyword argument ''') @env0:, key @env0:asString)
					@env0:, '''']]].
	^ values

]

{ #category : 'Grail-Private' }
os >> ___asCInt: anObject [
	"anObject as the C int a libc call takes, raising what CPython's argument
	conversion raises.  The callout itself answers a Smalltalk ArgumentError
	for anything else, which Python code cannot catch."

	| integer |

	integer := anObject ___asIndex___.
	(integer @env0:between: -2147483648 and: 2147483647) ifFalse: [
		^ OverflowError ___signal___: self @env0:class ___cIntOverflowMessage].
	^ integer

]

{ #category : 'Grail-File Descriptors' }
os >> ___awaitPipe___: n for: events [
	"Wait until descriptor n, when it is a pipe in blocking mode, is ready for
	events: 1, POLLIN, or 4, POLLOUT, on Darwin and Linux alike.

	Python threads are GsProcesses in ONE operating system thread, so waiting
	inside read(2) would stop them all, the one about to write included: a
	reader thread started before its writer hung the session.  So ask poll(2)
	without waiting, and let the others run between the asks."

	| pause |
	(self ___waitsOnPipe___: n for: events) ifFalse: [^ self].
	pause := 1.
	[self ___isReady___: n for: events] @env0:whileFalse: [
		PyProcessSignals @env0:___sleep___: pause.
		pause := (pause @env0:* 2) @env0:min: 8].
	^ self

]

{ #category : 'Grail-File Descriptors' }
os >> ___bufferSequence___: anObject for: aName [
	"The buffers readv and its kin are given, which must be a sequence."

	(BaseExceptionGroup ___isPySequence___: anObject) ifFalse: [
		^ TypeError ___signal___: aName @env0:, ' arg 2 must be a sequence'].
	^ tuple __new__: anObject

]

{ #category : 'Grail-Filesystem' }
os >> ___callFspath___: anObject [
	"anObject.__fspath__(), looked up on its TYPE as CPython's PyOS_FSPath
	does: the compiled method when its class chain has one, else the value
	stored on the type as a class attribute (___fspathClassAttrOf___:).
	Only sent once ___isPathLike___: has answered true.

	A descriptor whose __get__ raises AttributeError leaves the object
	without one, and CPython answers its ordinary refusal, with no context
	(measured on 3.14).  The TypeError is signalled after the handler has
	returned, never from inside it."

	| fn bound missing |
	(self ___hasFspathMethod___: anObject) ifTrue: [^ anObject __fspath__].
	fn := self ___fspathClassAttrOf___: anObject.
	missing := false.
	bound := [anObject ___typeAttrBound___: fn]
		@env0:on: AttributeError
		do: [:e | missing := true. e @env0:return: nil].
	missing ifTrue: [
		^ TypeError ___signal___: 'expected str, bytes or os.PathLike object, not '
			@env0:, (anObject ___pyTypeNameForError___) @env0:asString].
	^ bound ___pyCallValue___: #() kw: nil

]

{ #category : 'Grail-Process Management' }
os >> ___childrenFor___: pid [
	"The children waitpid(pid) waits for: those subprocess made that nobody has
	reaped.  pid is the child's own, or -1 for any, 0 for this process's group,
	or a group negated.

	Darwin has forgotten the group of a child that has ended; it is taken to
	be the one every child starts in, this process's own."

	| children group |
	children := PyProcessSpawner ___children___ @env0:asArray.
	pid @env0:= -1 ifTrue: [^ children].
	pid @env0:> 0 ifTrue: [
		^ children @env0:select: [:each | each ___pid___ @env0:= pid]].
	group := pid @env0:= 0 ifTrue: [self getpgrp] ifFalse: [pid @env0:negated].
	^ children @env0:select: [:each |
		(self ___libc: #getpgid with: { each ___pid___ } ifFail: [:errno | self getpgrp])
			@env0:= group]

]

{ #category : 'Grail-System Configuration' }
os >> ___configurationLimit___: aName with: anArray [
	"What sysconf, pathconf or fpathconf answers.  -1 is both a failure and ``no
	limit'', and only errno tells them apart: C leaves it alone when there is no
	limit.  So it is set to 0 first, which is what a number in the errno Array
	asks a CCallout to do; without it the last failure's errno is still there."

	^ self ___configurationLimit___: aName with: anArray ifFail: [:errno | self ___signalErrno: errno]

]

{ #category : 'Grail-System Configuration' }
os >> ___configurationLimit___: aName with: anArray ifFail: aBlock [
	| errno result |
	errno := { 0 }.
	result := (self @env0:class ___fdCallouts @env0:at: aName)
		@env0:callWith: anArray errno: errno.
	(result @env0:= -1 @env0:and: [(errno @env0:at: 1) @env0:~= 0])
		ifTrue: [^ aBlock @env0:value: (errno @env0:at: 1)].
	^ result

]

{ #category : 'Grail-System Configuration' }
os >> ___configurationName___: aName in: aTableName [
	"The number of a configuration name, given as a str from the table or as the
	number itself."

	| number |
	(self ___isStrOrBytes___: aName) ifFalse: [
		(aName ___hasIndexDunder___) ifTrue: [^ self ___asCInt: aName]].
	((aName @env0:isKindOf: CharacterCollection) or: [aName isKindOf: PyStrSurrogate]) ifFalse: [
		^ TypeError ___signal___: 'configuration names must be strings or integers'].
	number := (self @env0:at: aTableName) get: aName _: nil.
	number == nil ifTrue: [^ ValueError ___signal___: 'unrecognized configuration name'].
	^ number

]

{ #category : 'Grail-Private' }
os >> ___copyCount___: anObject [
	"The count of copy_file_range and splice."

	| count |
	count := self ___size___: anObject.
	count @env0:< 0 ifTrue: [
		^ ValueError ___signal___: 'negative value for ''count'' not allowed'].
	^ count

]

{ #category : 'Grail-File Descriptors' }
os >> ___cPathFor: aPath [
	"aPath as the NUL-terminated bytes libc takes (___pathBytes___:).  An embedded NUL would silently cut the path short in C, so it
	is CPython's ValueError instead."

	| path encoded |
	path := self ___fsPath___: aPath.
	((path @env0:isKindOf: ByteArray) or: [(path @env0:isKindOf: CharacterCollection)
			or: [path isKindOf: PyStrSurrogate]]) ifFalse: [
		^ TypeError ___signal___:
			('open: path should be string, bytes or os.PathLike, not '
				@env0:, (bytes ___pyTypeNameOf___: aPath))].
	encoded := self ___pathBytes___: path.
	(encoded @env0:includes: 0) ifTrue: [
		^ ValueError ___signal___: 'open: embedded null character in path'].
	^ CByteArray @env0:withAll: encoded nullTerminate: true

]

{ #category : 'Grail-Built-in Functions' }
os >> ___cwdBytes___ [
	"The current directory's exact bytes, for getcwd and getcwdb.  The
	primitive answers them as a String holding one BYTE per Character, as the
	listing primitive answers names (see _listdir:kw:) -- so answering that
	String as the str was mojibake for any non-ASCII directory: '/tmp/u\xfc'
	came back as '/tmp/u\xc3\xbc'.

	On failure the primitive answers the ERRNO, as chdir's does: ENOENT when
	the current directory has been deleted.  That is CPython's OSError, with no
	filename.  Sending it asByteArray instead was an uncatchable
	MessageNotUnderstood, which test_importlib's test_deleted_cwd hit."

	| result |
	result := GsFile @env0:_directoryPrim: 2 with: nil with: nil.
	"ERANGE: a path of more than 1,024 bytes."
	result @env0:= 34 ifTrue: [^ self ___longCwdBytes___].
	(result @env0:isKindOf: SmallInteger) ifTrue: [^ self ___signalErrno: result].
	(result @env0:isKindOf: CharacterCollection) ifFalse: [
		^ OSError ___signal___: 'getcwd: the current directory could not be read'].
	(result @env0:isKindOf: Utf16) ifTrue: [
		^ bytes @env0:withAll: result @env0:decodeToUnicode @env0:encodeAsUTF8 @env0:asByteArray].
	^ bytes @env0:withAll: result @env0:asByteArray

]

{ #category : 'Grail-Filesystem' }
os >> ___cwdByteSize___ [
	"The length of the current directory's path in bytes.  Where it cannot be
	read, a length no path fits beside, so that libc answers for what a
	relative path means there."

	| cwd |
	cwd := GsFile @env0:_directoryPrim: 2 with: nil with: nil.
	(cwd @env0:isKindOf: String) ifTrue: [^ cwd @env0:size].
	^ 1024

]

{ #category : 'Grail-File Descriptors' }
os >> ___descriptorFlags___: n [
	"fcntl(F_GETFL) of descriptor n: its access mode and status flags."

	^ self ___libc: #fcntl with: { n. 3. #'int32'. 0 }

]

{ #category : 'Grail-Filesystem' }
os >> ___device___: anObject [
	"anObject as a dev_t, converted as _Py_Dev_Converter converts one: 32 bits
	and signed on macOS, 64 and unsigned on Linux, and -1, NODEV, on both."

	| device |
	device := anObject ___asIndex___.
	device @env0:= -1 ifTrue: [^ device].
	device @env0:< 0 ifTrue: [
		^ OverflowError ___signal___: 'can''t convert negative int to unsigned'].
	device @env0:> 16rFFFFFFFFFFFFFFFF ifTrue: [
		^ OverflowError ___signal___: 'int too big to convert'].
	(self @env0:class ___isDarwin and: [device @env0:> 16r7FFFFFFF]) ifTrue: [
		^ OverflowError ___signal___: 'Python int too large to convert to C dev_t'].
	^ device

]

{ #category : 'Grail-Filesystem' }
os >> ___deviceNumber___: anInteger [
	"A major or minor number as Python has it: NODEV is -1."

	^ anInteger @env0:= 16rFFFFFFFF ifTrue: [-1] ifFalse: [anInteger]

]

{ #category : 'Grail-File Descriptors' }
os >> ___dirFd___: anObject [
	"A dir_fd argument as the ...at system calls take it, or nil for None.

	-1, which no descriptor is, stands for one this session may not use
	(___fd:): an absolute path ignores it, and a relative one is EBADF, as in
	CPython."

	anObject == None ifTrue: [^ nil].
	anObject ___hasIndexDunder___ ifFalse: [
		^ TypeError ___signal___: 'argument should be integer or None, not '
			@env0:, (bytes ___pyTypeNameOf___: anObject)].
	^ self ___fd: (self ___fileDescriptorArgument___: anObject) ifNone: [-1]

]

{ #category : 'Grail-File Descriptors' }
os >> ___dirFdOrCwd___: anObject [
	"A dir_fd argument as the ...at system calls take it, None being the
	current directory."

	| dirFd |
	dirFd := self ___dirFd___: anObject.
	^ dirFd == nil ifTrue: [self @env0:class ___atCwd___] ifFalse: [dirFd]

]

{ #category : 'Grail-File Descriptors' }
os >> ___dupNonInheritable___: n [
	"A new descriptor for what descriptor n is open on, close-on-exec as every
	descriptor CPython makes is (PEP 446): fcntl(F_DUPFD_CLOEXEC), whose
	command is 67 on Darwin and 1030 on Linux.  _socket.dup answers it.  It is
	this session's, as an os.open one is, so os.close takes it back -- until a
	socket adopts it (socket(fileno=...)), whose GsSocket then owns it.  EBADF,
	from fcntl, for an n that is not open."

	| fd |
	fd := self ___libc: #fcntl with: {
		n.
		(self @env0:class ___isDarwin ifTrue: [67] ifFalse: [1030]).
		#'int32'.
		0 }.
	self @env0:class ___openFds @env0:add: fd.
	self ___notePipe___: fd copiedFrom: n.
	^ fd

]

{ #category : 'Grail-File Descriptors' }
os >> ___dupTarget___: n [
	"n, as the number dup2 may put a descriptor under: one that is not open, or
	one this session may use (___fd:).  dup2(2) closes what is there, and for
	any other open descriptor that would be the gem's own -- its connection to
	the stone, or its log -- so those are EBADF, as they are for os.close."

	n @env0:< 0 ifTrue: [^ self ___signalErrno: 9].
	(self @env0:class ___closedStandardFds___ @env0:includes: n) ifTrue: [^ n].
	self ___libc: #fcntl with: { n. 1. #'int32'. 0 } ifFail: [:errno | ^ n].
	^ self ___fd: n

]

{ #category : 'Grail-Filesystem' }
os >> ___entriesOfDirectory___: aDescriptor [
	"What the directory open as aDescriptor holds: for each entry an Array of
	its name's bytes, its inode number and its d_type, 0 when the filesystem
	does not say.

	closedir closes the descriptor it is given, so it is given another one.
	The two share a position, hence the rewinddirs: a listing starts at the
	beginning whatever was read before, and leaves the next one to do so."

	| fd dir entry result more name found size |
	(self @env0:class ___fdCallouts @env0:at: #fdopendir otherwise: nil) == nil ifTrue: [
		^ NotImplementedError ___signal___: 'a directory descriptor is unavailable on this platform'].
	"Its EBADF names nothing, as in CPython, where it is dup's."
	fd := self ___dupNonInheritable___: (self ___fd: (self ___fileDescriptorArgument___: aDescriptor)).
	dir := self ___libc: #fdopendir with: { fd }.
	dir @env0:= 0 ifTrue: [
		self close: fd.
		"The one failure left, now that fd is known to be open."
		^ self ___signalErrno: 20 filename: aDescriptor].
	"From here on closedir closes it."
	self @env0:class ___openFds @env0:remove: fd ifAbsent: [].
	found := OrderedCollection @env0:new.
	entry := CByteArray @env0:gcMalloc: 1100.
	result := CByteArray @env0:gcMalloc: 8.
	[
		self ___libc: #rewinddir with: { dir }.
		[
			more := self ___libc: #readdir_r with: { dir. entry. result }.
			more @env0:= 0 ifFalse: [^ self ___signalErrno: more filename: aDescriptor].
			(result @env0:int64At: 0) @env0:= 0
		] @env0:whileFalse: [
			"struct dirent: the inode, then a position, both eight bytes, and the
			entry's length in two.  macOS has the name's length next."
			self @env0:class ___isDarwin
				ifTrue: [
					size := (entry @env0:uint8At: 18) @env0:+ ((entry @env0:uint8At: 19) @env0:* 256).
					name := entry @env0:byteArrayFrom: 21 numBytes: size.
					more := entry @env0:uint8At: 20]
				ifFalse: [
					size := 0.
					[(entry @env0:uint8At: 19 @env0:+ size) @env0:= 0] @env0:whileFalse: [size := size @env0:+ 1].
					name := entry @env0:byteArrayFrom: 19 numBytes: size.
					more := entry @env0:uint8At: 18].
			((size @env0:= 1 and: [(name @env0:at: 1) @env0:= 46])
				or: [size @env0:= 2 and: [(name @env0:at: 1) @env0:= 46 and: [(name @env0:at: 2) @env0:= 46]]])
					ifFalse: [found @env0:addLast: { name. entry @env0:uint64At: 0. more }]].
		self ___libc: #rewinddir with: { dir }
	] @env0:ensure: [self ___libc: #closedir with: { dir }].
	^ found

]

{ #category : 'Grail-Private' }
os >> ___environView___ [
	"posix.environ.  Nothing calls this: it stays because an upgrade cannot remove
	an env-1 method (rowan/needs-newer-rowan.txt)."

	^ PyProcessEnvironment @env0:___posixEnviron___

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___errnoOfLibc: aName onPath: path [
	"When reading the filesystem back cannot say why a removal failed --
	permission on the PARENT directory is the case it misses, and the one
	pytest's and shutil.rmtree's handlers test for -- ask the kernel: repeat the
	removal through libc and answer its errno.  0 means the repeat succeeded,
	so what was asked for is done.

	The primitive answers only nil, and this used to raise a bare OSError with
	no errno, which ``except PermissionError'' never catches."

	^ self ___libc: aName with: { self ___cPathFor: path } ifFail: [:errno | ^ errno].

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___errnoOfOpening: path mode: gsMode [
	"Why the GsFile open of path in gsMode ('r', 'w+', 'ab', ...) failed, asked
	of open(2) with the same intent: its errno, or 0 if this open succeeds
	(its descriptor is closed again).  The primitive answers only nil, and a
	stat cannot say why a file that does not exist yet could not be CREATED --
	macOS refusing a name that is not UTF-8 (EILSEQ) read as ENOENT."

	| flags fd |
	flags := (gsMode @env0:includes: $+)
		ifTrue: [2]
		ifFalse: [(gsMode @env0:includes: $r) ifTrue: [0] ifFalse: [1]].
	(gsMode @env0:includes: $r) ifFalse: [
		flags := flags @env0:bitOr: (self @env0:class ___openFlags @env0:at: #O_CREAT).
		flags := flags @env0:bitOr: (self @env0:class ___openFlags
			@env0:at: ((gsMode @env0:includes: $a) ifTrue: [#O_APPEND] ifFalse: [#O_TRUNC]))].
	fd := self ___libc: #open with: { self ___cPathFor: path. flags. #'int32'. 8r666 }
		ifFail: [:errno | ^ errno].
	self ___libc: #close with: { fd } ifFail: [:errno | ^ 0].
	^ 0

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___errnoPreventingCreationOf: path [
	"Why an entry cannot be created at path: the path is already there, or its
	parent cannot be stat'd (that stat's own errno), or the parent is not a
	directory.  0 when none of those holds.  mkdir asks after its primitive
	failed; symlink asks before, since its shell command reports nothing."

	| parentStat |

	((GsFile @env0:stat: (self ___primPath___: path) isLstat: true) @env0:isKindOf: GsFileStat) ifTrue: [^ 17].
	parentStat := GsFile @env0:stat: (self ___primPath___: (self ___parentDirectoryOf: path)) isLstat: false.
	(parentStat @env0:isKindOf: SmallInteger) ifTrue: [^ parentStat].
	((parentStat @env0:isKindOf: GsFileStat) and: [parentStat @env0:isDirectory @env0:not])
		ifTrue: [^ 20].
	^ 0

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___errnoPreventingRemovalOfDirectory: path [
	"Why rmdir of path failed: it cannot be lstat'd (that stat's own errno),
	it is not a directory -- a SYMLINK to one included, which is why the probe
	is an lstat -- or it still holds entries.  0 when none of those holds."

	| entryStat |

	entryStat := GsFile @env0:stat: (self ___primPath___: path) isLstat: true.
	(entryStat @env0:isKindOf: SmallInteger) ifTrue: [^ entryStat].
	((entryStat @env0:isKindOf: GsFileStat) and: [entryStat @env0:isDirectory @env0:not])
		ifTrue: [^ 20].
	(self ___isEmptyDirectory: path) ifFalse: [^ self @env0:class ___errnoOfADirectoryNotEmpty].
	^ 0

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___errnoPreventingUnlinkOf: path [
	"Why unlinking path failed: it is a directory, which the two platforms
	report differently.  The lstat has already passed by the time this is
	asked, so 0 means a permission it cannot see."

	| entryStat |

	entryStat := GsFile @env0:stat: (self ___primPath___: path) isLstat: true.
	(entryStat @env0:isKindOf: SmallInteger) ifTrue: [^ entryStat].
	((entryStat @env0:isKindOf: GsFileStat) and: [entryStat @env0:isDirectory])
		ifTrue: [^ self @env0:class ___errnoOfUnlinkingADirectory].
	^ 0

]

{ #category : 'Grail-Process Management' }
os >> ___exitStatusOf___: pid [
	"The wait status of the child pid once it has ended, LEAVING it to be
	reaped; nil while it runs, or when it is not a child.

	Darwin answers a stopped child here too, though only WEXITED is asked for."

	| event how what |
	event := self ___waitEvent___: pid
		for: ((self ___waitOption___: #WEXITED) @env0:bitOr: (self ___waitOption___: #WNOWAIT)).
	event == nil ifTrue: [^ nil].
	how := event @env0:at: 1.
	what := event @env0:at: 2.
	how @env0:= 1 ifTrue: [^ (what @env0:bitAnd: 255) @env0:bitShift: 8].
	how @env0:= 2 ifTrue: [^ what].
	how @env0:= 3 ifTrue: [^ what @env0:bitOr: 128].
	^ nil

]

{ #category : 'Grail-File Descriptors' }
os >> ___fd: anObject [
	"anObject as a descriptor this session may use.  EBADF, which Darwin and
	Linux both number 9, for anything else."

	^ self ___fd: anObject ifNone: [self ___signalErrno: 9]

]

{ #category : 'Grail-File Descriptors' }
os >> ___fd: anObject ifNone: aBlock [
	"anObject as a descriptor this session may use -- see the section comment --
	or aBlock's answer for anything else."

	| fd sockets |
	fd := self ___asCInt: anObject.
	(self @env0:class ___maySessionUse___: fd) ifTrue: [^ fd].
	"A socket this session created is Grail's as surely as an os.open one, and
	CPython code reads it by number: ssl's test_makefile_close does
	``os.read(ss.fileno(), 0)'' and expects EBADF only after ss.close().
	PyRawSocket's session registry holds exactly those, and drops each on
	close.  Looked up by name: _socket_module.gs is filed in after this file."
	sockets := Python @env0:at: #PyRawSocket otherwise: nil.
	(sockets @env0:notNil
		and: [(sockets @env0:___gsSocketForFd___: fd) @env0:notNil])
		ifTrue: [^ fd].
	"So is the descriptor under an open Grail file, which code reads by number
	too: os.fstat(f.fileno()) is how urllib's addinfourl, shutil.copyfile and
	test_fileio's testBlksize learn about a file they opened."
	(FileIO ___isOpenOwnedDescriptor___: fd) ifTrue: [^ fd].
	^ aBlock @env0:value

]

{ #category : 'Grail-File Descriptors' }
os >> ___fileDescriptorArgument___: anObject [
	"anObject as the descriptor a path-or-descriptor function takes, converted
	as CPython's _fd_converter converts it (Modules/posixmodule.c:1109): a bool
	is still taken, with a RuntimeWarning, and the value must fit a C int."

	| descriptor |
	(anObject @env0:isKindOf: Boolean) ifTrue: [
		warnings instance
			___warn___: self @env0:class ___boolAsDescriptorWarning
			category: RuntimeWarning
			stacklevel: 1].
	descriptor := anObject ___asIndex___.
	descriptor @env0:> 2147483647 ifTrue: [
		^ OverflowError ___signal___: self @env0:class ___descriptorAboveMaximumMessage].
	descriptor @env0:< -2147483648 ifTrue: [
		^ OverflowError ___signal___: self @env0:class ___descriptorBelowMinimumMessage].
	^ descriptor

]

{ #category : 'Grail-File Descriptors' }
os >> ___fileDescriptorOf___: anObject [
	"anObject as the descriptor a fildes argument takes, converted as
	PyObject_AsFileDescriptor converts it (Objects/fileobject.c): an int as it
	is, a bool as one with a RuntimeWarning, anything else by its fileno(),
	which must answer an int, and a negative descriptor refused."

	| descriptor |
	(anObject @env0:isKindOf: Boolean) ifTrue: [^ self ___fileDescriptorArgument___: anObject].
	descriptor := (anObject @env0:isKindOf: Integer)
		ifTrue: [anObject]
		ifFalse: [
			(anObject ___respondsTo___: #fileno) ifFalse: [
				^ TypeError ___signal___: self @env0:class ___notAFileDescriptorMessage].
			anObject fileno].
	(descriptor @env0:isKindOf: Boolean) ifTrue: [descriptor := descriptor ___asIndex___].
	(descriptor @env0:isKindOf: Integer) ifFalse: [
		^ TypeError ___signal___: self @env0:class ___nonIntegerFilenoMessage].
	descriptor @env0:< 0 ifTrue: [
		^ ValueError ___signal___: (self @env0:class ___negativeDescriptorMessage: descriptor)].
	^ self ___asCInt: descriptor

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___followsSymlinks: kwargs [
	"The keyword-only follow_symlinks argument, true when absent."

	(kwargs notNil and: [kwargs @env0:includesKey: 'follow_symlinks'])
		ifTrue: [^ (kwargs @env0:at: 'follow_symlinks') ___isTruthy___].
	^ true

]

{ #category : 'Grail-Filesystem' }
os >> ___fsPath___: path [
	"Coerce a PathLike argument (PEP 519) to its string path for the
	filesystem entry points below.  UNLIKE fspath: this is permissive:
	anything without ``__fspath__'' passes through UNCHANGED rather than
	raising TypeError, so adding the coercion cannot turn a call that used
	to work into an error.  fspath: stays strict because it is the public
	``os.fspath()'', where CPython does raise.

	Every path-taking function in this module and os_path needs it: without
	it a pathlib.Path reached the GsFile primitives, which send
	``encodeAsUTF8'' to whatever they are given, and a Path does not
	understand it -- a MessageNotUnderstood that is UNCATCHABLE from
	Python, escaping even ``except Exception''.  The shape that found this
	was ``shutil.rmtree(Path(tempfile.mkdtemp()))'', where rmtree's
	os.listdir killed the session outright.

	Probes the whole class chain (___isPathLike___:) rather than the own
	method dict, so a Path SUBCLASS that inherits __fspath__ is coerced too."

	(self ___isPathLike___: path) ifTrue: [^ self ___callFspath___: path].
	"A str holding a LONE SURROGATE -- which is how os.fsdecode spells an
	undecodable byte (PEP 383) -- passes through as it is, like any other str.
	It used to be turned into the escaped bytes as Latin-1 CHARACTERS here, so
	that the GsFile primitives would accept it; but that is a different str,
	and every caller saw it: os.fspath and os.path.join answered '\xff' for
	'\udcff', and the primitive then UTF-8-encoded that, so the file reached
	was never the one named.  ___primPath___: now hands the primitives the
	exact bytes, at the primitive."
	^ path

]

{ #category : 'Grail-Filesystem' }
os >> ___fsPathChecked___: aPath for: aFunctionName arg: anArgName [
	"___fsPath___:, for a path that is about to reach the FILESYSTEM: an
	embedded NUL is CPython's ValueError.

	The kernel reads a path as a C string, so everything after a NUL is
	silently dropped and the call acts on a DIFFERENT file from the one named:
	``os.stat('/tmp/x\x00junk')'' reported on /tmp/x, ``os.listdir('\x00')''
	listed the current directory, and ``os.remove(p + '\x00.bak')'' would
	remove p itself.  CPython's path converter refuses the NUL before any
	system call, in every os function that takes a path; this is that check.

	Not folded into ___fsPath___: itself, which the pure string functions of
	os.path share -- join, split, basename and the rest never touch the
	filesystem, and CPython lets a NUL pass through them unremarked.  The
	predicates (exists, isdir, isfile, islink) do not come here either: they
	answer False for such a path, as genericpath does, which ___statOrNil___:
	arranges.  Found by test_linecache test_invalid_names, where
	updatecache('\x00') stat'ed sys.path's first directory and then died
	opening it.

	The message is CPython's, and names the function and the argument --
	``stat: embedded null character in path'', ``rename: ... in dst'' --
	because that is what its path converter reports.  (``embedded null byte''
	is what open() says, from a different converter.)"

	^ self
		___fsPathChecked___: aPath
		for: aFunctionName
		arg: anArgName
		accepting: self @env0:class ___pathKinds

]

{ #category : 'Grail-Filesystem' }
os >> ___fsPathChecked___: aPath for: aFunctionName arg: anArgName accepting: anAcceptedKinds [
	"___fsPathChecked___:for:arg:, for a function that accepts more than a
	path -- os.stat a descriptor, os.listdir None -- and so names more in its
	refusal.  The caller has already taken those others."

	| path |
	path := self ___pathOfType___: aPath for: aFunctionName arg: anArgName accepting: anAcceptedKinds.
	(self ___hasNul___: path) ifTrue: [
		^ ValueError ___signal___:
			aFunctionName @env0:, ': embedded null character in ' @env0:, anArgName].
	^ path

]

{ #category : 'Grail-Filesystem' }
os >> ___fspathClassAttrOf___: anObject [
	"The __fspath__ a Python instance's type holds as a CLASS ATTRIBUTE --
	set on the class at runtime, or bound in its body to something other
	than a def -- or nil.  A MagicMock is the common case: its type carries
	a MagicProxy under every supported magic name, so ``mock.__fspath__()''
	worked and ``os.fspath(mock)'' refused it (testmagicmethods
	test_magic_methods_fspath).  None counts as absent, as it does in
	PyOS_FSPath.  Only Python instances are asked: a str or bytes path never
	carries one, and every filesystem call passes through here."

	| fn |
	(anObject @env0:isKindOf: PythonInstance) ifFalse: [^ nil].
	fn := anObject ___classAttrDunder___: #'__fspath__'.
	fn == None ifTrue: [^ nil].
	^ fn

]

{ #category : 'Grail-File Descriptors' }
os >> ___fstatOrErrno___: aDescriptor [
	"fstat(2)'s GsFileStat for aDescriptor, or the errno it failed with.  A
	negative descriptor is EBADF without asking the primitive, and so is a
	standard one that was closed when ./grail was started."

	| result |
	(aDescriptor @env0:< 0
		or: [self @env0:class ___isClosedStandardFd___: aDescriptor]) ifTrue: [^ 9].
	result := GsFile @env0:_fstat: aDescriptor isLstat: false.
	((result @env0:isKindOf: GsFileStat) or: [result @env0:isKindOf: SmallInteger])
		ifTrue: [^ result].
	^ 9

]

{ #category : 'Grail-File Descriptors' }
os >> ___fstatOrNil___: aDescriptor [
	"fstat(2)'s GsFileStat for aDescriptor, or nil where it failed: what the
	predicates ask of a descriptor."

	| result |
	result := self ___fstatOrErrno___: aDescriptor.
	(result @env0:isKindOf: GsFileStat) ifTrue: [^ result].
	^ nil

]

{ #category : 'Grail-File Descriptors' }
os >> ___fstatOrSignal___: aDescriptor [
	"fstat(2)'s GsFileStat for aDescriptor, or os.stat's OSError, which names
	the descriptor as CPython's does: ``[Errno 9] Bad file descriptor: 9999''.
	os.fstat's own names none."

	| result |
	result := self ___fstatOrErrno___: aDescriptor.
	(result @env0:isKindOf: GsFileStat) ifTrue: [^ result].
	^ self ___signalErrno: result filename: aDescriptor

]

{ #category : 'Grail-File Descriptors' }
os >> ___gather___: buffers [
	"The bytes of buffers, one after another."

	| stream |
	stream := AppendStream @env0:on: ByteArray @env0:new.
	buffers @env0:do: [:each | stream @env0:nextPutAll: (ByteArray ___bytesOfBuffer___: each)].
	^ stream @env0:contents

]

{ #category : 'Grail-Process Management' }
os >> ___groups___: aBuffer count: count [
	"A list of the gid_t values in aBuffer."

	| groups |
	groups := list @env0:new.
	0 @env0:to: count @env0:- 1 do: [:i |
		groups @env0:add: (aBuffer @env0:uint32At: i @env0:* 4)].
	^ groups

]

{ #category : 'Grail-File Descriptors' }
os >> ___has___: aCallout for: aFunctionName [
	"Refuse a dir_fd where the C library has no aCallout to give it to."

	(self @env0:class ___fdCallouts @env0:at: aCallout otherwise: nil) == nil ifFalse: [^ true].
	^ NotImplementedError ___signal___: (self @env0:class ___dirFdUnavailableMessage: aFunctionName)

]

{ #category : 'Grail-Filesystem' }
os >> ___hasFspathMethod___: anObject [
	"Does anObject's class or a superclass define __fspath__ as a method, with
	no nearer class assigning the name?  ``__fspath__ = None'' in a subclass
	takes the method away, as in CPython."

	(anObject @env0:class @env0:whichClassIncludesSelector: #'__fspath__' environmentId: 1)
		@env0:isNil ifTrue: [^ false].
	^ ((anObject @env0:isKindOf: PythonInstance)
		and: [anObject ___nearerClassHolds___: #'__fspath__' before: #'__fspath__']) not

]

{ #category : 'Grail-Filesystem' }
os >> ___hasNul___: aPath [
	"Does a str or bytes path contain a NUL?  Anything else answers false and
	is left to the caller's own type check."

	(aPath @env0:isKindOf: ByteArray) ifTrue: [^ aPath @env0:includes: 0].
	(aPath @env0:isKindOf: CharacterCollection) ifTrue: [
		^ aPath @env0:includes: (Character @env0:withValue: 0)].
	(aPath isKindOf: PyStrSurrogate) ifTrue: [
		^ (self ___pathBytes___: aPath) @env0:includes: 0].
	^ false

]

{ #category : 'Grail-Filesystem' }
os >> ___hasTwoDots___: aPath [
	"Whether aPath, a str or bytes, has two dots next to each other."

	| bytes |
	(aPath @env0:isKindOf: CharacterCollection) ifTrue: [
		^ (aPath @env0:indexOfSubCollection: '..' startingAt: 1) @env0:> 0].
	bytes := self ___pathBytes___: aPath.
	2 @env0:to: bytes @env0:size do: [:i |
		((bytes @env0:at: i) @env0:= 46 and: [(bytes @env0:at: i @env0:- 1) @env0:= 46])
			ifTrue: [^ true]].
	^ false

]

{ #category : 'Grail-Process Ids' }
os >> ___idCall: aName [
	"Call one of libc's four process-id getters.  They take no arguments and
	cannot fail (POSIX: ``always successful''), so there is no errno to read."

	^ (self @env0:class ___idCallouts @env0:at: aName @env0:asSymbol) @env0:callWith: #()

]

{ #category : 'Grail-File Descriptors' }
os >> ___iovec___: aBuffer size: count [
	"A struct iovec of one part, aBuffer."

	| iovec |
	iovec := CByteArray @env0:gcMalloc: 16.
	iovec @env0:uint64At: 0 put: aBuffer @env0:memoryAddress.
	iovec @env0:uint64At: 8 put: count.
	^ iovec

]

{ #category : 'Grail-Filesystem' }
os >> ___isAbsolutePath___: aPath [
	"Whether aPath, a str or bytes, starts with a slash."

	aPath @env0:size @env0:= 0 ifTrue: [^ false].
	(aPath @env0:isKindOf: ByteArray) ifTrue: [^ (aPath @env0:at: 1) @env0:= 47].
	(aPath @env0:isKindOf: CharacterCollection) ifTrue: [^ (aPath @env0:at: 1) == $/].
	^ (self ___pathBytes___: aPath) @env0:first @env0:= 47

]

{ #category : 'Grail-File Descriptors' }
os >> ___isDescriptorArgument___: anObject [
	"Does a path-or-descriptor function take anObject as a descriptor?  Anything
	with __index__ that is not a str or bytes, as in CPython, where the test
	comes before __fspath__ is looked for."

	^ (self ___isStrOrBytes___: anObject) not and: [anObject ___hasIndexDunder___]

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___isEmptyDirectory: path [
	"True when path holds nothing of its own.  The primitive reports '.' and
	'..', which CPython's listing never does and which are not entries a
	caller put there."

	| contents |

	contents := GsFile
		@env0:_contentsOfServerDirectory: (self ___primPath___: path)
		expandPath: false
		utf8Results: false.
	(contents @env0:isKindOf: Array) ifFalse: [^ true].
	^ (contents @env0:reject: [:each | | name |
		name := each @env0:asString.
		(name @env0:= '.') @env0:or: [name @env0:= '..']]) @env0:isEmpty

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___isLink___: aPath [
	"True iff aPath names a symbolic link.  The primitive behind
	os.path.islink; not exposed on ``os'' itself, which has no islink in
	CPython.

	os.path.islink answers FALSE for anything it cannot stat -- a missing
	path, an unreadable parent -- rather than raising, so a failed lstat is
	not an error here.  GsFile>>stat:isLstat: answers a SmallInteger errno on
	failure rather than nil, so the test is on the SUCCESS shape (see
	___statOrSignal___:isLstat:, which was written for the same trap).

	lstat, never stat: stat follows the link and would report the TARGET's
	type, so every symlink would answer false.

	genericpath's islink calls os.lstat, which takes no descriptor, and does
	not catch the TypeError for an argument that is no path."

	| st |
	st := self
		___statOrNil___: (self
			___pathOfType___: aPath
			for: 'lstat'
			arg: 'path'
			accepting: self @env0:class ___pathKinds)
		lstat: true.
	st @env0:isNil ifTrue: [^ false].
	"S_IFMT / S_IFLNK -- the file-type field of st_mode."
	^ (st @env0:mode @env0:bitAnd: 16rF000) @env0:= 16rA000

]

{ #category : 'Grail-File Descriptors' }
os >> ___isNamedPipe___: aGsFileStat [
	"S_ISFIFO."

	^ (aGsFileStat @env0:mode @env0:bitAnd: 8r170000) @env0:= 8r010000

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___isoUtcFromEpochSeconds___: secs [
	"NOT CALLED any more: os.utime uses utimes(2) through libc.  Kept because an
	incremental install cannot remove an env-1 method (Rowan deletes it through
	an env-0 lookup and fails with LookupError 2021), so deleting it would break
	every existing developer install; remove it together with that fix.

	``YYYY-MM-DDThh:mm:ssZ'' for whole Unix-epoch seconds -- the one spelling
	of an absolute time that BOTH touch(1) implementations read as UTC.

	os.utime has to run touch(1), because GemStone exposes no utimes(2), and
	the OBVIOUS spelling is wrong: ``touch -t CCYYMMDDhhmm.ss'' is defined in
	LOCAL time.  Measured here, ``-t 200102030405.06'' stamped 981201906 where
	that civil time in UTC is 981173106 -- eight hours out, and the size of the
	error varies with the gem's zone and with DST.  ``-d'' with a trailing
	``Z'' is UTC on BSD touch (macOS) and on GNU touch (Linux, and so CI).

	The conversion is Howard Hinnant's civil-from-days in plain integers rather
	than through Date/DateTime, for the reason time.gs gives at
	___unixEpochDays___: DateTime>>asSeconds bakes in the gem's STANDARD UTC
	offset, so anything derived from it is a whole hour out across a DST
	boundary.  GemStone's // and \\ both floor, so the same expressions are
	correct for a NEGATIVE (pre-1970) timestamp -- which os.utime is allowed to
	be given, and which a truncating division would render as the wrong day.

	Signals OverflowError outside years 1..9999, where the four-digit year
	field cannot render the value.  CPython raises OverflowError for an
	out-of-range timestamp too (``timestamp out of range for platform
	time_t''), so the class of error matches even though the exact boundary
	does not."

	| days rem z era doe yoe y doy mp d m |
	days := secs @env0:// 86400.
	rem := secs @env0:- (days @env0:* 86400).
	z := days @env0:+ 719468.
	era := z @env0:// 146097.
	doe := z @env0:- (era @env0:* 146097).
	yoe := (doe @env0:- (doe @env0:// 1460) @env0:+ (doe @env0:// 36524)
		@env0:- (doe @env0:// 146096)) @env0:// 365.
	y := yoe @env0:+ (era @env0:* 400).
	doy := doe @env0:- ((365 @env0:* yoe) @env0:+ (yoe @env0:// 4) @env0:- (yoe @env0:// 100)).
	mp := ((5 @env0:* doy) @env0:+ 2) @env0:// 153.
	d := doy @env0:- (((153 @env0:* mp) @env0:+ 2) @env0:// 5) @env0:+ 1.
	m := mp @env0:< 10 ifTrue: [mp @env0:+ 3] ifFalse: [mp @env0:- 9].
	m @env0:<= 2 ifTrue: [y := y @env0:+ 1].
	(y @env0:< 1 @env0:or: [y @env0:> 9999]) ifTrue: [
		OverflowError ___signal___: 'timestamp out of range for platform time_t'].
	^ (self ___zeroPad___: y width: 4) @env0:,
		'-' @env0:, (self ___zeroPad___: m width: 2) @env0:,
		'-' @env0:, (self ___zeroPad___: d width: 2) @env0:,
		'T' @env0:, (self ___zeroPad___: (rem @env0:// 3600) width: 2) @env0:,
		':' @env0:, (self ___zeroPad___: (rem @env0:\\ 3600 @env0:// 60) width: 2) @env0:,
		':' @env0:, (self ___zeroPad___: (rem @env0:\\ 60) width: 2) @env0:, 'Z'

]

{ #category : 'Grail-Filesystem' }
os >> ___isPathLike___: anObject [
	"Whether anObject's class OR ANY SUPERCLASS defines __fspath__.

	The one predicate behind both fspath: and ___fsPath___:, because two copies
	of it had already disagreed: ___fsPath___: probed the whole chain while the
	public os.fspath() read only the object's OWN method dict.  pathlib.Path
	inherits __fspath__ from PurePath, so os.stat(Path(...)) worked and
	os.fspath(Path(...)) raised TypeError -- which is what stopped CPython's
	zipfile from adding a file named by a Path (ZipInfo.from_file)."

	(self ___hasFspathMethod___: anObject) ifTrue: [^ true].
	^ (self ___fspathClassAttrOf___: anObject) notNil

]

{ #category : 'Grail-File Descriptors' }
os >> ___isReady___: n for: events [
	"Would a read (events 1) or a write (events 4) of descriptor n return now?
	An end of file or an error counts -- the call that follows reports it."

	| pollfd |
	pollfd := CByteArray @env0:gcMalloc: 8.
	pollfd @env0:int32At: 0 put: n.
	pollfd @env0:int16At: 4 put: events.
	pollfd @env0:int16At: 6 put: 0.
	"Darwin's poll(2) never says that the last writer of a NAMED pipe has gone,
	so a read would wait for ever at the end of the file.  Its select(2) does."
	(self @env0:class ___isDarwin and: [n @env0:< 1024]) ifTrue: [
		^ self ___isSelected___: n for: events].
	^ (self ___libc: #poll with: { pollfd. 1. 0 } ifFail: [:errno |
		"EINTR: ask again."
		errno @env0:= 4 ifTrue: [0] ifFalse: [self ___signalErrno: errno]]) @env0:~= 0

]

{ #category : 'Grail-File Descriptors' }
os >> ___isSelected___: n for: events [
	"___isReady___:for: by select(2).  An fd_set is 1,024 bits."

	| set timeout |
	set := CByteArray @env0:gcMalloc: 128.
	set @env0:memset: 0 from: 0 to: 127.
	set @env0:uint8At: n @env0:// 8 put: (1 @env0:bitShift: n @env0:\\ 8).
	timeout := CByteArray @env0:gcMalloc: 16.
	timeout @env0:memset: 0 from: 0 to: 15.
	^ (self ___libc: #select
		with: { n @env0:+ 1.
			events @env0:= 1 ifTrue: [set] ifFalse: [nil].
			events @env0:= 1 ifTrue: [nil] ifFalse: [set].
			nil. timeout }
		ifFail: [:errno |
			"EINTR: ask again."
			errno @env0:= 4 ifTrue: [0] ifFalse: [self ___signalErrno: errno]]) @env0:~= 0

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___isShellExpandedPath___: aPath [
	"Whether GemStone's server-file primitives would reach a file other than
	the one aPath names (#2781).  They run their argument through
	HostExpandFileName, which replaces ``$NAME'' and ``${NAME}'' with that
	environment variable (with nothing when it is unset) and drops every
	double quote; no escape reaches the real name.  So ``a$b'' reached ``a'',
	and a name with a double quote either side of dq reached plain dq:

	    os.remove(d + '/a$b')       removed d/a, and answered normally
	    os.rmdir, os.mkdir, open()  likewise, for a quoted name

	The operations that create, remove or rename such a path go to libc
	instead, which takes it as written.  stat and the directory listing do
	not expand, so the predicates, listdir, scandir and chdir need nothing.

	The test is for the two characters.  _expandFilename:isClient: is no
	oracle: it also resolves symbolic links, so it differs from an ordinary
	path too.  A bytes path and a surrogate-escaped str are tested on their
	bytes."

	| bytes |
	(aPath @env0:isKindOf: CharacterCollection) ifTrue: [
		^ (aPath @env0:includesValue: $$) or: [aPath @env0:includesValue: $"]].
	((aPath @env0:isKindOf: ByteArray) or: [aPath isKindOf: PyStrSurrogate])
		ifFalse: [^ false].
	bytes := self ___pathBytes___: aPath.
	^ (bytes @env0:includes: 36) or: [bytes @env0:includes: 34]

]

{ #category : 'Grail-Filesystem' }
os >> ___isStrOrBytes___: anObject [
	"A str or bytes as os.fspath means it.  AbstractPyStr counts: a str holding
	lone surrogates is a PyStrSurrogate, which is how os.fsdecode spells an
	undecodable byte, and fspath refused it as a non-path.

	A bytearray does not count, though it is bytes here: CPython's test is
	PyBytes_Check, and its path converter and os.fspath both refuse one."

	(anObject isKindOf: bytearray) ifTrue: [^ false].
	^ (anObject isKindOf: CharacterCollection)
		or: [(anObject isKindOf: ByteArray)
		or: [anObject isKindOf: AbstractPyStr]]

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___isWalkDirectory___: aPath linksAreFiles: linksAreFiles [
	"Whether os.walk counts aPath as a directory to descend into.

	isdir FOLLOWS a symlink, so by default a link to a directory is reported
	in dirnames and ``followlinks'' decides whether it is entered.  Under
	os._walk_symlinks_as_files it is a FILE instead, which is CPython's
	``entry.is_dir(follow_symlinks=False)'' -- the lstat answer."

	(self isdir: aPath) ifFalse: [^ false].
	^ linksAreFiles @env0:not @env0:or: [(self ___isLink___: aPath) @env0:not]

]

{ #category : 'Grail-Filesystem' }
os >> ___libc: aName path: aPath with: anArray for: aFunctionName [
	"Call libc's aName with aPath and anArray, for the function aFunctionName,
	whose OSError names the path."

	| path |
	path := self ___fsPathChecked___: aPath for: aFunctionName arg: 'path'.
	self ___libc: aName with: { self ___cPathFor: path } @env0:, anArray
		ifFail: [:errno | ^ self ___signalErrno: errno filename: path].
	^ None

]

{ #category : 'Grail-File Descriptors' }
os >> ___libc: aName with: anArray [
	"Call libc's aName, answering its result, or raising the errno's own OSError
	subclass when it reports failure with -1."

	^ self ___libc: aName with: anArray ifFail: [:errno | self ___signalErrno: errno]

]

{ #category : 'Grail-File Descriptors' }
os >> ___libc: aName with: anArray ifFail: aBlock [
	"As ___libc:with:, handing the errno of a failure to aBlock.

	A signal that interrupted the call (EINTR) is not one: its handler runs, and
	unless that raises the call is made again (PEP 475).  But not close(2), whose
	descriptor Linux has released then."

	| errno result callout |
	errno := Array @env0:new: 1.
	callout := self @env0:class ___fdCallouts @env0:at: aName.
	[result := callout @env0:callWith: anArray errno: errno.
	 result @env0:= -1 @env0:and: [(errno @env0:at: 1) @env0:= 4
		@env0:and: [aName ~~ #close]]] @env0:whileTrue: [
			_thread @env0:___runPendingSignals___].
	result @env0:= -1 ifTrue: [^ aBlock @env0:value: (errno @env0:at: 1)].
	^ result

]

{ #category : 'Grail-Process Management' }
os >> ___libcAnswer: aName with: anArray [
	"The answer of a call whose -1 may be a result: it failed only if errno says
	so."

	^ self ___libc: aName with: anArray
		ifFail: [:errno | errno @env0:= 0 ifTrue: [-1] ifFalse: [self ___signalErrno: errno]]

]

{ #category : 'Grail-Filesystem' }
os >> ___longCwdBytes___ [
	"The current directory's bytes from getcwd(3), whose buffer is doubled until
	the path fits, as CPython's is (posix_getcwd).  It answers the buffer's
	address, and 0 where it failed."

	| errno buffer size |
	size := 4096.
	[
		errno := { 0 }.
		buffer := CByteArray @env0:gcMalloc: size.
		((self @env0:class ___fdCallouts @env0:at: #getcwd)
			@env0:callWith: { buffer. size } errno: errno) @env0:= 0
	] @env0:whileTrue: [
		(errno @env0:at: 1) @env0:= 34 ifFalse: [^ self ___signalErrno: (errno @env0:at: 1)].
		size := size @env0:* 2].
	buffer := buffer @env0:byteArrayFrom: 0 to: size @env0:- 1.
	^ bytes @env0:withAll: (buffer @env0:copyFrom: 1 to: (buffer @env0:indexOf: 0) @env0:- 1)

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___makedirsOf___: path [
	"makedirs for a bytes path or a surrogate-escaped str, which the
	component scan in makedirs: cannot take apart: it splits with Smalltalk
	String protocol, which a ByteArray answers with an uncatchable
	ArgumentTypeError and a PyStrSurrogate does not have.  This is CPython's
	own recursion over os.path.split instead, and keeps makedirs:'s rule of
	creating only what is missing.

	A str the primitives would expand comes here too: os.path.exists and
	isdir rest on stat, which does not expand, and mkdir: takes it to libc."

	| osPath parts head tail |
	osPath := os_path instance.
	parts := osPath split: path.
	head := parts @env0:at: 1.
	tail := parts @env0:at: 2.
	tail ___isTruthy___ ifFalse: [
		parts := osPath split: head.
		head := parts @env0:at: 1.
		tail := parts @env0:at: 2].
	(head ___isTruthy___ and: [tail ___isTruthy___ and: [(osPath exists: head) not]])
		ifTrue: [self ___makedirsOf___: head].
	(osPath isdir: path) ifFalse: [self ___mkdirUnlessADirectory___: path].
	^ None

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___mkdirUnlessADirectory___: aPath [
	"makedirs's mkdir of one missing component, which another thread or
	process may create between the existence probe and the mkdir.  CPython's
	makedirs with exist_ok=True catches the OSError and raises it only when
	the path is still not a directory -- ``it could give priority to other
	errors like EACCES or EROFS'', so the error number does not decide -- and
	makedirs: always behaves as exist_ok=True.  Without this the race raised
	FileExistsError: test_zipfile's test_concurrent_extract_implicit_dir
	(archiver_tests) swaps os.mkdir for one that runs twice.

	The mkdir is a send to the module, not a primitive, so a patched
	os.mkdir is the one called, as CPython's makedirs calls its module's."

	^ [self mkdir: aPath]
		@env0:on: OSError
		do: [:ex |
			(os_path instance isdir: aPath)
				ifTrue: [ex @env0:return: None]
				ifFalse: [ex @env0:pass]]

]

{ #category : 'Grail-Filesystem' }
os >> ___mode___: anObject [
	"anObject, a C int, as the unsigned mode_t a system call takes."

	^ (self ___asCInt: anObject) @env0:bitAnd: 16rFFFFFFFF

]

{ #category : 'Grail-Built-in Functions' }
os >> ___nameIn___: aStruct at: anOffset [

	"The NUL-terminated name at anOffset in aStruct, decoded as a filesystem
	name is."

	^ self fsdecode: (aStruct
		@env0:byteArrayFrom: anOffset
		numBytes: (aStruct @env0:stringFrom: anOffset) @env0:size)

]

{ #category : 'Grail-Filesystem' }
os >> ___nanosecondsOf___: aNumber [
	"A time in seconds as whole nanoseconds, rounded down, as
	_PyTime_ObjectToTimespec reads one: a float's fraction is scaled on its own,
	so a large time keeps the digits it has."

	| whole |
	((aNumber @env0:isKindOf: Integer) or: [aNumber @env0:isKindOf: Boolean]) ifTrue: [
		^ aNumber ___asIndex___ @env0:* 1000000000].
	(aNumber @env0:~= aNumber) ifTrue: [
		^ ValueError ___signal___: 'Invalid value NaN (not a number)'].
	(aNumber @env0:abs @env0:< 1.0e300) ifFalse: [^ 1 @env0:bitShift: 200].
	whole := aNumber @env0:truncated.
	^ whole @env0:* 1000000000
		@env0:+ ((aNumber @env0:- whole @env0:asFloat) @env0:* 1.0e9) @env0:floor

]

{ #category : 'Grail-Private' }
os >> ___newDescriptor___: fd isPipe: isPipe [
	"Note fd, a descriptor a call has just made, as this session's own, and
	whether a read or write of it can wait for another thread
	(___awaitPipe___:for:)."

	self @env0:class ___openFds @env0:add: fd.
	isPipe ifTrue: [self @env0:class ___pipeFds @env0:add: fd].
	^ fd

]

{ #category : 'Grail-File Descriptors' }
os >> ___noFollowFlag___ [
	"AT_SYMLINK_NOFOLLOW."

	^ self @env0:class ___isDarwin ifTrue: [16r20] ifFalse: [16r100]

]

{ #category : 'Grail-File Descriptors' }
os >> ___nonblockFlag___ [
	"O_NONBLOCK, as this platform's <fcntl.h> numbers it."

	^ self @env0:class ___isDarwin ifTrue: [4] ifFalse: [2048]

]

{ #category : 'Grail-File Descriptors' }
os >> ___notePipe___: aDescriptor copiedFrom: another [
	"aDescriptor has just become a copy of another: a pipe's end if that is."

	(self @env0:class ___pipeFds @env0:includes: another)
		ifTrue: [self @env0:class ___pipeFds @env0:add: aDescriptor]
		ifFalse: [self @env0:class ___pipeFds @env0:remove: aDescriptor ifAbsent: [nil]]

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___octalString___: anInteger [
	"anInteger as four-or-more plain octal digits, for chmod(1).

	printStringRadix: answers bare digits here (no ``8r'' prefix), and the
	zero-padding is so a mode is never handed over in a shape a reader has to
	squint at: 0 becomes ``0000'' rather than ``0''."

	| s |
	s := anInteger @env0:printStringRadix: 8.
	[s @env0:size @env0:< 4] @env0:whileTrue: [s := '0' @env0:, s].
	^ s

]

{ #category : 'Grail-Filesystem' }
os >> ___offset___: anObject [
	"anObject as an off_t (Py_off_t_converter)."

	| offset |
	offset := anObject ___asIndex___.
	(offset @env0:between: -16r8000000000000000 and: 16r7FFFFFFFFFFFFFFF) ifFalse: [
		^ OverflowError ___signal___: 'Python int too large to convert to C long'].
	^ offset

]

{ #category : 'Grail-Private' }
os >> ___offsetPointer___: anObject [
	"A pointer to anObject, an offset, or a null one for None: a call that
	copies between descriptors then uses the descriptor's own position."

	| pointer |
	anObject == None ifTrue: [^ nil].
	pointer := CByteArray @env0:gcMalloc: 8.
	pointer @env0:int64At: 0 put: (self ___offset___: anObject).
	^ pointer

]

{ #category : 'Grail-Process Management' }
os >> ___onlyArgument___: aName in: positional kw: kwargs for: aFunctionName [
	"The one argument of a function that takes it by position or by keyword."

	| given |
	given := positional @env0:size @env0:+ (kwargs == nil ifTrue: [0] ifFalse: [kwargs @env0:size]).
	given @env0:> 1 ifTrue: [
		^ TypeError ___signal___: (aFunctionName @env0:, '() takes at most 1 argument ('
			@env0:, given @env0:printString @env0:, ' given)')].
	(kwargs ~~ nil @env0:and: [kwargs @env0:size @env0:= 1 @env0:and: [(kwargs @env0:includesKey: aName) @env0:not]])
		ifTrue: [
			^ TypeError ___signal___: (aFunctionName @env0:, '() got an unexpected keyword argument '''
				@env0:, (kwargs @env0:keys @env0:asArray @env0:at: 1) @env0:asString @env0:, '''')].
	^ self ___requiredArgument: aName at: 1 in: positional kw: kwargs for: aFunctionName

]

{ #category : 'Grail-File Descriptors' }
os >> ___open___: aCPath in: dirFd flags: flags mode: mode ifFail: aBlock [
	"open(2), or openat(2) for a dirFd."

	dirFd == nil ifTrue: [
		^ self ___libc: #open with: { aCPath. flags. #'int32'. mode } ifFail: aBlock].
	^ self ___libc: #openat with: { dirFd. aCPath. flags. #'int32'. mode } ifFail: aBlock

]

{ #category : 'Grail-File Descriptors' }
os >> ___openNamedPipe___: aPath flags: flags mode: mode [
	"Nothing in Grail sends this.  Rowan cannot yet take an environment-1 method
	out of a database that has it (rowan/needs-newer-rowan.txt)."

	^ self ___openNamedPipe___: aPath in: nil flags: flags mode: mode

]

{ #category : 'Grail-File Descriptors' }
os >> ___openNamedPipe___: aPath in: dirFd flags: flags mode: mode [
	"os.open of a named pipe.  open(2) waits until the pipe has its other end,
	and waiting in it stops every Python thread, the one about to open that end
	included (___awaitPipe___:for: says why).

	So a writer asks without waiting -- the answer is ENXIO, 6, until there is a
	reader -- and lets the others run between the asks.  Nothing says whether a
	pipe has a WRITER, so a reader is answered at once, where CPython's waits
	for one, and its first read does the waiting."

	| bytes fd pause |
	bytes := self ___cPathFor: aPath.
	pause := 1.
	[
		fd := self ___open___: bytes in: dirFd
			flags: (flags @env0:bitOr: self ___nonblockFlag___) mode: mode
			ifFail: [:errno |
				errno @env0:= 6
					ifTrue: [nil]
					ifFalse: [^ self ___signalErrno: errno filename: (self ___fsPath___: aPath)]].
		fd == nil
	] @env0:whileTrue: [
		PyProcessSignals @env0:___sleep___: pause.
		pause := (pause @env0:* 2) @env0:min: 8].
	self @env0:class ___openFds @env0:add: fd.
	self @env0:class ___pipeFds @env0:add: fd.
	self set_blocking: fd _: true.
	^ fd

]

{ #category : 'Grail-Filesystem' }
os >> ___ownerId___: anObject named: aName [
	"anObject as the uid_t or gid_t a system call takes, converted as
	_Py_Uid_Converter converts one: -1 leaves the owner as it is."

	| id |
	(anObject ___hasIndexDunder___) ifFalse: [
		^ TypeError ___signal___: ((aName @env0:, ' should be integer, not ')
			@env0:, (bytes ___pyTypeNameOf___: anObject))].
	id := anObject ___asIndex___.
	id @env0:= -1 ifTrue: [^ 16rFFFFFFFF].
	id @env0:> 16r7FFFFFFFFFFFFFFF ifTrue: [
		^ OverflowError ___signal___: aName @env0:, ' is greater than maximum'].
	(id @env0:between: 0 and: 16rFFFFFFFF) ifFalse: [
		^ OverflowError ___signal___: aName @env0:, ' is less than minimum'].
	^ id

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___parentDirectoryOf: path [
	"The directory an entry at path is created in: '.' for a bare name."

	| parent |

	parent := (os_path instance) dirname: ((os_path instance) normpath: path).
	^ parent @env0:isEmpty ifTrue: ['.'] ifFalse: [parent]

]

{ #category : 'Grail-Filesystem' }
os >> ___pathBytes___: aPath [
	"The exact bytes the path names on disk, as CPython's path converter
	produces them: a str as UTF-8, a str holding surrogate escapes (PEP 383,
	which is how os.fsdecode and os.listdir spell a byte that is not UTF-8)
	with surrogateescape, and bytes as they are."

	(aPath @env0:isKindOf: ByteArray) ifTrue: [^ aPath].
	(aPath isKindOf: PyStrSurrogate) ifTrue: [^ aPath encode: 'utf-8' _: 'surrogateescape'].
	^ aPath @env0:encodeAsUTF8 @env0:asByteArray

]

{ #category : 'Grail-Filesystem' }
os >> ___pathByteSize___: aPath [
	"How many bytes aPath, a str or bytes, is to libc.  A str of ASCII, which
	most are, is not encoded to find out."

	(aPath @env0:isKindOf: ByteArray) ifTrue: [^ aPath @env0:size].
	((aPath @env0:isKindOf: Unicode7) or: [aPath @env0:isKindOf: Utf8])
		ifTrue: [^ aPath @env0:size].
	^ (self ___pathBytes___: aPath) @env0:size

]

{ #category : 'Grail-File Descriptors' }
os >> ___pathDescriptor___: anObject [
	"A descriptor given where a path may be, as one this session may use.  Its
	EBADF names it, as the path's own errors name the path."

	^ self ___fd: (self ___fileDescriptorArgument___: anObject)
		ifNone: [self ___signalErrno: 9 filename: anObject]

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___pathNeedsLibc___: aPath [
	"Whether the operations that create, open, remove or rename a file must
	hand aPath to libc rather than to GemStone's server-file primitives: the
	primitives would reach another file (___isShellExpandedPath___:), or
	aPath is too long for them, or it has a ``..'' in it.

	They take ``link/..'' out of the text of a path, where the system follows
	the link and goes to the parent of where it led (#3771): open('link/../x', 'w')
	made x beside the link.  The test is for two dots anywhere, because libc
	takes a name such as ``a..b'' as well as they do.

	They make a path absolute first, and take 1,023 bytes of that.  For a
	longer one they raised OutOfRange, an error no Python handler sees, which
	ended the program (#3695).  libc measures the path as it was given, and
	reports one that is too long as ENAMETOOLONG.  Its limit is 1,023 bytes on
	macOS and 4,095 on Linux."

	| size |
	(self ___isShellExpandedPath___: aPath) ifTrue: [^ true].
	(self ___hasTwoDots___: aPath) ifTrue: [^ true].
	size := self ___pathByteSize___: aPath.
	size @env0:> 1023 ifTrue: [^ true].
	(self ___isAbsolutePath___: aPath) ifTrue: [^ false].
	^ ((self ___cwdByteSize___ @env0:+ size) @env0:+ 1) @env0:> 1023

]

{ #category : 'Grail-File Descriptors' }
os >> ___pathNeedsOsOpen___: aPath [
	"Must aPath be opened with open(2) itself: it is one GsFile cannot take
	(___pathNeedsLibc___:), or a named pipe, which GsFile would wait for?"

	| stat |
	(self ___pathNeedsLibc___: aPath) ifTrue: [^ true].
	stat := self ___statOrNil___: aPath lstat: false.
	^ stat ~~ nil and: [self ___isNamedPipe___: stat]

]

{ #category : 'Grail-Filesystem' }
os >> ___pathOfType___: aPath for: aFunctionName arg: anArgName accepting: anAcceptedKinds [
	"aPath as os.fspath answers it, or CPython's TypeError for an argument that
	is no path at all (Modules/posixmodule.c:1342, path_converter).  The GsFile
	primitives send encodeAsUTF8 to whatever they are handed, so
	``os.stat(2.5)'' and ``os.listdir(None)'' were an uncatchable
	MessageNotUnderstood, which even ``except BaseException'' does not see."

	((self ___isStrOrBytes___: aPath) or: [self ___isPathLike___: aPath]) ifFalse: [
		^ TypeError ___signal___: (self @env0:class
			___pathTypeMessageFor: aFunctionName
			arg: anArgName
			accepting: anAcceptedKinds
			given: aPath)].
	^ self fspath: aPath

]

{ #category : 'Grail-Process Management' }
os >> ___posixSpawn___: aName positional: positional kw: kwargs [
	"The arguments of posix_spawn and posix_spawnp.  A nil value is one that was
	not given: an empty setsigmask is not the same as none."

	| names values |
	names := #('file_actions' 'setpgroup' 'resetids' 'setsid' 'setsigmask' 'setsigdef' 'scheduler').
	positional @env0:size @env0:= 3 ifFalse: [
		^ TypeError ___signal___: ((aName @env0:, '() takes exactly 3 positional arguments (')
			@env0:, positional @env0:size @env0:printString) @env0:, ' given)'].
	values := Array @env0:new: 7.
	values @env0:at: 2 put: None; @env0:at: 3 put: false; @env0:at: 4 put: false; @env0:at: 7 put: None.
	kwargs == nil ifFalse: [
		kwargs @env0:keysAndValuesDo: [:key :value | | index |
			index := names @env0:indexOf: key @env0:asString.
			index @env0:= 0 ifTrue: [
				^ TypeError ___signal___: ((aName @env0:, '() got an unexpected keyword argument ''')
					@env0:, key @env0:asString) @env0:, ''''].
			values @env0:at: index put: value]].
	^ PyProcessSpawner ___spawn___: aName path: (positional @env0:at: 1)
		argv: (positional @env0:at: 2) env: (positional @env0:at: 3)
		actions: (values @env0:at: 1) options: (values @env0:copyFrom: 2 to: 6)
		scheduler: (values @env0:at: 7)

]

{ #category : 'Grail-File Descriptors' }
os >> ___pread___: n count: count at: offset flags: flags [
	"count bytes of n at most, from offset on.  Only Linux takes flags, in
	preadv2(2), whose offset -1 is the descriptor's own position."

	| buffer got |
	buffer := CByteArray @env0:gcMalloc: (count @env0:max: 1).
	got := flags @env0:= 0
		ifTrue: [self ___libc: #pread with: { n. buffer. count. offset }]
		ifFalse: [self ___libc: #preadv2
			with: { n. self ___iovec___: buffer size: count. 1. offset. flags }].
	got @env0:= 0 ifTrue: [^ ByteArray @env0:new].
	^ buffer @env0:byteArrayFrom: 0 numBytes: got

]

{ #category : 'Grail-Filesystem' }
os >> ___primPath___: aPath [
	"The path as a GsFile primitive must be handed it to reach the file it
	names.  Every one of them sends its argument encodeAsUTF8, so a str goes
	as it is.  Bytes and a surrogate-escaped str cannot: a ByteArray does not
	understand encodeAsUTF8 -- an uncatchable MessageNotUnderstood, which is
	what os.path.exists(b'/tmp/\xc3\xbc') was -- and a PyStrSurrogate is no
	String at all.  Both go as a Utf8 holding their exact bytes instead:
	Utf8 >> encodeAsUTF8 answers itself, so the primitive passes those bytes
	to the filesystem untouched, whether or not they are valid UTF-8.  That is
	what lets a file whose on-disk name is not UTF-8 be opened, stat'd,
	renamed and removed by the name os.listdir answered for it."

	((aPath @env0:isKindOf: ByteArray) or: [aPath isKindOf: PyStrSurrogate])
		ifFalse: [^ aPath].
	^ Utf8 @env0:withBytes: (self ___pathBytes___: aPath)

]

{ #category : 'Grail-File Descriptors' }
os >> ___pwrite___: n contents: contents at: offset flags: flags [
	"___pread___:count:at:flags:, for a write."

	| buffer |
	buffer := contents @env0:isEmpty
		ifTrue: [CByteArray @env0:gcMalloc: 1]
		ifFalse: [CByteArray @env0:withAll: contents nullTerminate: false].
	^ flags @env0:= 0
		ifTrue: [self ___libc: #pwrite with: { n. buffer. contents @env0:size. offset }]
		ifFalse: [self ___libc: #pwritev2
			with: { n. self ___iovec___: buffer size: contents @env0:size. 1. offset. flags }]

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___readlink___: aPath in: dirFd [
	"The path a symbolic link points at, VERBATIM: a
	relative target is answered relative, not resolved against the link's
	directory.  That is CPython's contract, and os.path.realpath is what
	resolves.  Bytes for a bytes path, as CPython answers; a str is decoded
	as os.fsdecode decodes, so a target that is not UTF-8 comes back
	surrogate-escaped and still names it.

	readlink(2) through libc, with the path's exact bytes (___cPathFor:).  This
	ran readlink(1) through the shell, which could neither name a link whose
	name is not UTF-8 nor return a target that is not, and answered str for a
	bytes path -- so posixpath.realpath(b'...') mixed the two and raised
	TypeError wherever a component was a link (/tmp is one on macOS).  The
	system call's own errno is CPython's: ENOENT for nothing there, EINVAL for
	something that is not a link.  It does not NUL-terminate and answers the
	length; a full buffer may mean the target was cut short, so it is asked
	again with a bigger one, as CPython does."

	| path cPath size buf n raw |
	path := self ___fsPathChecked___: aPath for: 'readlink' arg: 'path'.
	cPath := self ___cPathFor: path.
	size := 1024.
	[buf := CByteArray @env0:gcMalloc: size.
	 n := self ___libc: #readlinkat with: { dirFd. cPath. buf. size }
		ifFail: [:errno | ^ self ___signalErrno: errno filename: path].
	 n @env0:< size] @env0:whileFalse: [size := size @env0:* 2].
	raw := bytes @env0:withAll: (buf @env0:byteArrayFrom: 0 numBytes: n).
	(path @env0:isKindOf: ByteArray) ifTrue: [^ raw].
	^ self fsdecode: raw

]

{ #category : 'Grail-Filesystem' }
os >> ___refuseDirFd___: aValue for: aFunctionName [
	"dir_fd and its kin are refused, as os.stat refuses one: a path resolved
	against the wrong directory names another file."

	aValue == None ifFalse: [
		^ NotImplementedError ___signal___:
			(self @env0:class ___dirFdUnavailableMessage: aFunctionName)]

]

{ #category : 'Grail-Process Management' }
os >> ___refuseGroupSignal___: signum [
	"A handler set with signal.signal is not the process's own -- the gem keeps
	those -- so a signal to a group the gem is in would do whatever the GEM
	does with it, which for most is to end the session."

	^ NotImplementedError ___signal___: ('signal ' @env0:, signum @env0:printString
		@env0:, ' would go to every process of a group that this one is in, '
		@env0:, 'which in Grail is the gem; it is not sent')

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___refuseShellExpandedPath___: aPath for: anOperation [
	"No longer sent: remove, rename and rmdir now take such a path to libc,
	which addresses it as written (___isShellExpandedPath___:, #2781).  Kept
	while rowan/needs-newer-rowan.txt lists env1_removal.

	Raise rather than let a DESTRUCTIVE operation act on a path other than the
	one the caller named.

	GemStone's server-file primitives run their argument through shell-style
	variable expansion, so ``a$b'' reaches the filesystem as ``a''.  Three
	measured consequences, on 4.0:

	    GsFile _expandFilename: '/tmp/d/a$b' isClient: false  ->  '/tmp/d/a'
	    GsFile existsOnServer:  '/tmp/d/a$b'                  ->  true (it saw a)
	    GsFile sizeOfOnServer:  '/tmp/d/a$b'                  ->  5    (a's size)

	so os.remove('a$b') passed its existence check by looking at a DIFFERENT
	file, deleted that file, and returned normally.  The caller was told the
	removal succeeded; the file they named was still there and an unrelated one
	was gone (issue #861).

	It is silent exactly when it is most dangerous.  When the expansion names
	something that does not exist the primitive fails and the OSError sends the
	caller down a working fallback path -- which is why this went unnoticed.
	When the expansion names a REAL file, that file is destroyed and nothing is
	reported.

	``$'' is the test because ``$'' is the whole of it: measured on 4.0, these
	primitives interpret nothing else.  ``~'', ``*'', ``?'' and embedded spaces
	all reach the filesystem unchanged, and every ``$'' form tried -- ``$VAR'',
	an undefined ``$NOPE'', a bare ``$'' -- changed the path.

	NOT applied to the read-only entry points.  os.path.exists('a$b') answering
	for another file is a wrong ANSWER; os.remove('a$b') deleting another file
	is a wrong ACTION, and only the second can destroy data.  Narrowing the
	guard to the three destructive operations also keeps it off every stat-like
	call, which the predicate fixtures already document as expanding.

	A bytes path and a surrogate-escaped str reach the same primitives (as a
	Utf8, see ___primPath___:), so they are tested on their bytes: a ``$''
	in them is expanded just the same."

	| expanded |
	(aPath @env0:isKindOf: CharacterCollection)
		ifTrue: [
			(aPath @env0:includesValue: $$) ifFalse: [^ self].
			expanded := [GsFile @env0:_expandFilename: aPath @env0:asString isClient: false]
				@env0:on: Error do: [:ex | ex @env0:return: nil]]
		ifFalse: [
			((aPath @env0:isKindOf: ByteArray) or: [aPath isKindOf: PyStrSurrogate])
				ifFalse: [^ self].
			((self ___pathBytes___: aPath) @env0:includes: 36) ifFalse: [^ self]].
	OSError ___signal___: (((((anOperation @env0:, ' cannot address ')
		@env0:, ((builtins @env0:___instance___) repr: aPath) @env0:asString)
		@env0:, ': the server file primitives expand ''$'', so this would act on ')
		@env0:, (expanded @env0:isNil
			ifTrue: ['a different path']
			ifFalse: [expanded @env0:printString]))
		@env0:, ' instead')

]

{ #category : 'Grail-File Descriptors' }
os >> ___refuseVectorOf___: buffers ifEmpty: aBlock [
	"The system's own answer to a vector of no buffers, or of too many: EINVAL
	past IOV_MAX, 1,024 on Darwin and Linux, and for none EINVAL on Darwin and
	aBlock's on Linux."

	(buffers @env0:size @env0:> 1024
		or: [buffers @env0:isEmpty and: [self @env0:class ___isDarwin]])
			ifTrue: [^ self ___signalErrno: 22].
	^ buffers @env0:isEmpty ifTrue: [aBlock @env0:value] ifFalse: [nil]

]

{ #category : 'Grail-Module Registry' }
os >> ___registerPathModule___ [
	"Put os.path in sys.modules, and posixpath and genericpath with it, as
	``import os'' does in CPython, where os.py's body imports posixpath and
	stores sys.modules['os.path'] (#3388).  A deployed os.py is bound without
	running its body, so importlib class >> ___moduleAfterWarmBindOf___:instance:
	sends this then.

	NOT WHILE GENERICPATH IS BEING BUILT.  posixpath reads genericpath's names
	at its top (``from genericpath import *'', ``genericpath._splitext''), so
	starting posixpath from genericpath's own ``import os'' -- a session whose
	first import is genericpath -- would build it against half a module.
	CPython never meets that order, because os imports posixpath before
	anything else can import genericpath.  os.path is then registered when
	it is first read, as before.

	Nor when posixpath is BLOCKED (None in sys.modules), which os.path would
	otherwise be bound to.

	genericpath is imported here too, because posixpath's own import of it does
	not run when posixpath is deployed: a warm bind binds its committed globals
	without running its imports (the gap #2848 met for __globals__)."

	| modules generic |
	(self @env0:dynamicInstVarAt: #path) == nil ifFalse: [^ self].
	modules := sys modules.
	(modules @env0:includesKey: 'os.path') ifTrue: [^ self].
	(modules @env0:at: 'posixpath' ifAbsent: [nil]) == None ifTrue: [^ self].
	generic := modules @env0:at: 'genericpath' ifAbsent: [nil].
	((generic @env0:isKindOf: module) and: [generic @env0:___isInitializing___])
		ifTrue: [^ self].
	self @env1:path.
	(modules @env0:includesKey: 'genericpath') ifFalse: [
		(importlib @env0:___instance___) @env1:import_module: 'genericpath'].
	^ self

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___rename___: positional kw: kwargs for: aFunctionName [
	"os.rename or os.replace, which POSIX does not tell apart."

	| args src dst srcFd dstFd |
	args := self ___arguments___: #('src' 'dst' 'src_dir_fd' 'dst_dir_fd')
		defaults: { #(). #(). { None. true }. { None. true } }
		positional: positional kw: kwargs for: aFunctionName.
	srcFd := self ___dirFdOrCwd___: (args @env0:at: 3).
	dstFd := self ___dirFdOrCwd___: (args @env0:at: 4).
	src := self ___fsPathChecked___: (args @env0:at: 1) for: aFunctionName arg: 'src'.
	dst := self ___fsPathChecked___: (args @env0:at: 2) for: aFunctionName arg: 'dst'.
	self ___libc: #renameat
		with: { srcFd. self ___cPathFor: src. dstFd. self ___cPathFor: dst }
		ifFail: [:errno | ^ self ___signalErrno: errno filename: src filename2: dst].
	^ None

]

{ #category : 'Grail-Private' }
os >> ___reprOfTypeOf___: anObject [

	"``<class 'str'>'': the repr of anObject's Python type, as CPython's
	messages spell it with %s of type(x)."

	| pythonBuiltins |

	pythonBuiltins := builtins @env0:___instance___.
	^ pythonBuiltins repr: (pythonBuiltins type: anObject)

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___requiredArgument: aName at: anIndex in: positional kw: kwargs for: aFunctionName [
	"A required argument, by position or else by keyword, as CPython binds it."

	positional @env0:size @env0:>= anIndex ifTrue: [^ positional @env0:at: anIndex].
	(kwargs notNil and: [kwargs @env0:includesKey: aName])
		ifTrue: [^ kwargs @env0:at: aName].
	^ TypeError ___signal___:
		(self @env0:class ___missingArgumentMessage: aName at: anIndex for: aFunctionName)

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___runShell___: aCommand [
	"Run aCommand on the server and answer its STDOUT.

	System>>performOnServer: does not report an exit status, so nothing here
	can branch on one -- every caller below checks the RESULTING FILESYSTEM
	STATE instead, which is the honest test anyway."

	^ System @env0:performOnServer: aCommand

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___scandirFollowArg___: positional kw: kwargs for: aName [
	"The follow_symlinks argument of DirEntry's is_dir / is_file / stat.
	KEYWORD-ONLY in CPython, so a positional one is a TypeError rather than
	quietly taken as the flag."

	positional @env0:isEmpty ifFalse: [
		TypeError ___signal___:
			(aName @env0:, '() takes no positional arguments')].
	^ self ___followsSymlinks: kwargs

]

{ #category : 'Grail-File Descriptors' }
os >> ___scatter___: buffers reading: aBlock [
	"Fill buffers, one after another, with the bytes aBlock answers for how many
	they hold, and answer how many that was: readv(2) as one read(2), for the
	buffers are Smalltalk objects and the bytes are copied into them anyway."

	| sizes data done |
	sizes := buffers @env0:collect: [:each |
		self ___withWindowOf___: each do: [:window | window @env0:at: 3]].
	data := aBlock @env0:value: (sizes @env0:inject: 0 into: [:sum :each | sum @env0:+ each]).
	done := 0.
	1 @env0:to: buffers @env0:size do: [:i | | count |
		count := (sizes @env0:at: i) @env0:min: data @env0:size @env0:- done.
		count @env0:> 0 ifTrue: [
			self ___withWindowOf___: (buffers @env0:at: i) do: [:window | | offset |
				offset := window @env0:at: 2.
				(window @env0:at: 1) @env0:replaceFrom: offset @env0:+ 1
					to: offset @env0:+ count with: data startingAt: done @env0:+ 1].
			done := done @env0:+ count]].
	^ done

]

{ #category : 'Grail-Process Management' }
os >> ___schedParam___: param [
	"The C struct of param, or the errors of convert_sched_param
	(Modules/posixmodule.c): exactly a sched_param, whose priority is not
	looked at before it is used."

	| priority bytes |
	param @env0:class @env0:== PySchedParam ifFalse: [
		TypeError ___signal___: 'must have a sched_param object'].
	priority := (param @env0:at: 1) ___asIndex___.
	(priority @env0:between: -9223372036854775808 and: 9223372036854775807) ifFalse: [
		OverflowError ___signal___: 'Python int too large to convert to C long'].
	(priority @env0:between: -2147483648 and: 2147483647) ifFalse: [
		OverflowError ___signal___: 'sched_priority out of range'].
	bytes := CByteArray @env0:gcMalloc: 64.
	bytes @env0:memset: 0 from: 0 to: 63.
	bytes @env0:int32At: 0 put: priority.
	^ bytes

]

{ #category : 'Grail-Private' }
os >> ___sendfile___: in to: out from: offset count: count headers: headers trailers: trailers flags: flags [
	"macOS's sendfile(2), which answers what it sent through the pointer to
	count, also when it then fails with EAGAIN, 35, or EBUSY, 16.  Its count
	takes in the headers, and 0 with none is the whole file."

	| size parts pointer header |
	size := headers @env0:inject: count into: [:sum :each | sum @env0:+ each @env0:size].
	pointer := CByteArray @env0:gcMalloc: 8.
	pointer @env0:int64At: 0 put: size.
	"struct sf_hdtr: the headers' iovecs and their number, then the trailers'.
	parts keeps the memory they point to alive through the call."
	parts := OrderedCollection @env0:new.
	header := CByteArray @env0:gcMalloc: 32.
	header @env0:memset: 0 from: 0 to: 31.
	{ { 0. headers }. { 16. trailers } } @env0:do: [:each | | buffers |
		buffers := each @env0:at: 2.
		buffers @env0:isEmpty ifFalse: [ | iovec |
			iovec := CByteArray @env0:gcMalloc: 16 @env0:* buffers @env0:size.
			parts @env0:add: iovec.
			1 @env0:to: buffers @env0:size do: [:i | | bytes |
				bytes := CByteArray @env0:withAll: (buffers @env0:at: i) nullTerminate: true.
				parts @env0:add: bytes.
				iovec @env0:uint64At: (i @env0:- 1) @env0:* 16 put: bytes @env0:memoryAddress.
				iovec @env0:uint64At: (i @env0:- 1) @env0:* 16 @env0:+ 8
					put: (buffers @env0:at: i) @env0:size].
			header @env0:uint64At: (each @env0:at: 1) put: iovec @env0:memoryAddress.
			header @env0:int32At: (each @env0:at: 1) @env0:+ 8 put: buffers @env0:size]].
	self ___libc: #sendfile
		with: { self ___fd: in. self ___fd: out. offset. pointer. header. flags }
		ifFail: [:errno |
			((#(35 16) @env0:includes: errno)
				and: [(pointer @env0:int64At: 0) @env0:~= 0])
					ifFalse: [^ self ___signalErrno: errno]].
	^ pointer @env0:int64At: 0

]

{ #category : 'Grail-Private' }
os >> ___sendfileParts___: anObject named: aName [
	"The buffers sendfile's headers or trailers hold, as bytes."

	((anObject @env0:isKindOf: Array) and: [anObject @env0:isEmpty]) ifTrue: [^ anObject].
	(BaseExceptionGroup ___isPySequence___: anObject) ifFalse: [
		^ TypeError ___signal___: ('sendfile() ' @env0:, aName) @env0:, ' must be a sequence'].
	^ (tuple __new__: anObject) @env0:asArray @env0:collect: [:each |
		ByteArray ___bytesOfBuffer___: each]

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___shellPathArg___: aPath [
	"NOT CALLED any more: os.chmod uses chmod(2) through libc.  Kept because an
	incremental install cannot remove an env-1 method (Rowan deletes it through
	an env-0 lookup and fails with LookupError 2021), so deleting it would break
	every existing developer install; remove it together with that fix.

	A path as ONE shell word that no utility can mistake for an OPTION.

	___shellQuote___: alone is not enough, and the gap is a real one measured
	here rather than reasoned about.  Quoting is a SHELL concern: after the
	shell strips the quotes, ``chmod 0600 '-rw'`` hands chmod an argv entry
	that still begins with a ``-'', and chmod parses it as flags.  The usual
	guard is ``--'', which os.symlink/os.readlink/os.utime all use -- and which
	BSD chmod DOES NOT IMPLEMENT.  Measured on macOS 26.6:

	    $ chmod 0600 -- normal
	    chmod: --: No such file or directory   (exit 1, and `normal' IS chmod'ed)

	so on this platform ``--'' is consumed as a filename, leaving a leading-dash
	path exactly as exposed as it was before, plus a spurious error on every
	call.  GNU chmod (Linux, and so CI) does honour it, which is the worst shape
	a guard can have: it protects only the platform you are not testing on.

	Making the path itself unambiguous works everywhere and needs no cooperation
	from the utility -- a path that starts with ``-'' is prefixed with ``./'',
	naming the same file.  Everything else is quoted unchanged."

	| s |
	s := self ___shellPathString___: aPath.
	(s @env0:isEmpty @env0:not @env0:and: [(s @env0:at: 1) @env0:= $-])
		ifTrue: [s := './' @env0:, s].
	^ self ___shellQuote___: s

]

{ #category : 'Grail-Private' }
os >> ___shellPathString___: aPath [

	"aPath as the text a shell command names it by.  A BYTES path is decoded,
	as CPython's os.fsdecode decodes one: Smalltalk's asString does not, so a
	bytes path reached chmod(1) as something other than the file's name, the
	read-back found the mode unchanged, and os.chmod raised PermissionError
	for a file the caller owned (dbm.dumb names its files in bytes, so every
	shelve.open failed -- test_shelve)."

	| path |

	path := self ___fsPath___: aPath.
	(path @env0:isKindOf: ByteArray) ifTrue: [path := self fsdecode: path].
	^ path @env0:asString

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___shellQuote___: aString [
	"Wrap a path for the shell in SINGLE quotes, which quote everything except
	a single quote itself -- and that one is closed, escaped, and reopened.

	Needed because symlink/readlink have no GemStone primitive and so run a
	command (see ___runShell___:).  A path containing a space, a ``$'', or a
	``;'' would otherwise be re-parsed by the shell, and the last of those is
	arbitrary command execution rather than a wrong answer."

	| s out |
	s := self ___shellPathString___: aString.
	out := WriteStream @env0:on: String @env0:new.
	out @env0:nextPut: $'.
	1 @env0:to: s @env0:size do: [:i |
		| c |
		c := s @env0:at: i.
		c @env0:= $'
			ifTrue: [out @env0:nextPutAll: '''\''''']
			ifFalse: [out @env0:nextPut: c]].
	out @env0:nextPut: $'.
	^ out @env0:contents

]

{ #category : 'Grail-Process Management' }
os >> ___signal___: signum reachesThisProcessIn: target [
	"Whether signum, sent to target -- a process group (0, or negated), or -1
	for every process -- would reach this process.  Signal 0 sends nothing, and
	a number there is no signal for is kill(2)'s to refuse."

	(signum @env0:between: 1 and: (self @env0:class ___isDarwin ifTrue: [31] ifFalse: [64]))
		ifFalse: [^ false].
	^ (target @env0:= 0) @env0:or: [(target @env0:= -1) @env0:or: [
		target @env0:= (self getpgrp) @env0:negated]]

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___signalDirectoryNotCreated: path [
	"Raise what CPython's os.mkdir raises: the errno's own OSError subclass,
	carrying errno, strerror and filename.  CPython's Path.mkdir(parents=True)
	catches FileNotFoundError to create the missing parents, so the plain
	OSError raised here before broke it -- where the old pathlib stub, which
	called makedirs instead, had worked.

	The primitive answers only nil, so the errno is read back from the
	filesystem, not from GsFile's error text.  That text was tried first: its
	form is not the same on every platform, and parsing it worked on Darwin
	and fell through to the plain OSError on CI's Linux gem.  What the
	filesystem cannot tell -- a directory that exists but refuses the entry --
	keeps the plain OSError."

	| errno |

	errno := self ___errnoPreventingCreationOf: path.
	"Nothing the filesystem shows says why -- macOS refusing a name that is
	not UTF-8 (EILSEQ) is one such case -- so ask mkdir(2) itself.  If the
	repeat succeeds, what was asked for is done."
	errno == 0 ifTrue: [
		self ___libc: #mkdir with: { self ___cPathFor: path. 8r777 } ifFail: [:e | errno := e].
		errno == 0 ifTrue: [^ None]].
	^ self ___signalErrno: errno filename: path

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___signalDirectoryNotRemoved: path [
	"Raise what CPython's os.rmdir raises.  The primitive answers only nil, so
	the errno is read back from the filesystem, as os.mkdir's is."

	| errno |

	errno := self ___errnoPreventingRemovalOfDirectory: path.
	errno == 0 ifTrue: [errno := self ___errnoOfLibc: #rmdir onPath: path].
	errno == 0 ifTrue: [^ None].
	^ self ___signalErrno: errno filename: path

]

{ #category : 'Grail-File Descriptors' }
os >> ___signalErrno: anErrno [
	"CPython's OSError for a call on a DESCRIPTOR: no filename, so it prints
	``[Errno 9] Bad file descriptor'' with nothing after it."

	^ (self @env0:class ___errorClassForErrno: anErrno)
		___signalNew___: { anErrno. self strerror: anErrno }
		kw: nil

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___signalErrno: anErrno filename: aPath [
	"CPython's OSError for a call on one path that failed with anErrno: the
	errno's own subclass, carrying errno, strerror and filename."

	^ (self @env0:class ___errorClassForErrno: anErrno)
		___signalNew___: { anErrno. self strerror: anErrno. aPath }
		kw: nil

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___signalErrno: anErrno filename: aPath filename2: anotherPath [
	"As ___signalErrno:filename:, for a call on two paths.  The fourth argument
	is winerror, which is None off Windows; CPython prints both names:
	``[Errno 2] No such file or directory: 'a' -> 'b'''."

	^ (self @env0:class ___errorClassForErrno: anErrno)
		___signalNew___: { anErrno. self strerror: anErrno. aPath. None. anotherPath }
		kw: nil

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___signalFileNotRemoved: path [
	"Raise what CPython's os.remove raises.  The primitive answers only nil, so
	the errno is read back from the filesystem, as os.mkdir's is."

	| errno |

	errno := self ___errnoPreventingUnlinkOf: path.
	errno == 0 ifTrue: [errno := self ___errnoOfLibc: #unlink onPath: path].
	errno == 0 ifTrue: [^ None].
	^ self ___signalErrno: errno filename: path

]

{ #category : 'Grail-Private' }
os >> ___size___: anObject [
	"anObject as a C ssize_t."

	| integer |
	integer := anObject ___asIndex___.
	(integer @env0:between: -16r8000000000000000 and: 16r7FFFFFFFFFFFFFFF) ifFalse: [
		^ OverflowError ___signal___: 'Python int too large to convert to C ssize_t'].
	^ integer

]

{ #category : 'Grail-Filesystem' }
os >> ___statOfDescriptor___: n ifFail: aBlock [
	"The os.stat_result of the open file n, or aBlock's answer for the errno."

	| buffer result |
	(n @env0:< 0 or: [self @env0:class ___isClosedStandardFd___: n])
		ifTrue: [^ aBlock @env0:value: 9].
	(self @env0:class ___fdCallouts @env0:at: #fstat otherwise: nil) == nil ifFalse: [
		buffer := CByteArray @env0:gcMalloc: 144.
		self ___libc: #fstat with: { n. buffer }
			ifFail: [:errno | ^ aBlock @env0:value: errno].
		^ PyStatResult @env0:onDarwinStat: buffer].
	"AT_EMPTY_PATH, 0x1000: the path is empty, and n is the file."
	buffer := self ___statx___: n path: #[ 0 ] flags: 16r1000
		ifFail: [:errno | ^ aBlock @env0:value: errno].
	buffer == nil ifFalse: [^ PyStatResult @env0:onStatx: buffer].
	result := self ___fstatOrErrno___: n.
	(result @env0:isKindOf: GsFileStat) ifTrue: [^ PyStatResult @env0:on: result].
	^ aBlock @env0:value: result

]

{ #category : 'Grail-Filesystem' }
os >> ___statOfPath___: path in: dirFd follow: follow for: aFunctionName [
	"The os.stat_result of the file at path, a relative one being relative to
	the directory open as dirFd: fstatat, or Linux's statx."

	| buffer flags bytes |
	flags := follow ifTrue: [0] ifFalse: [self ___noFollowFlag___].
	bytes := self ___pathBytes___: path.
	(self @env0:class ___fdCallouts @env0:at: #fstatat otherwise: nil) == nil ifFalse: [
		buffer := CByteArray @env0:gcMalloc: 144.
		self ___libc: #fstatat
			with: { dirFd. CByteArray @env0:withAll: bytes nullTerminate: true. buffer. flags }
			ifFail: [:errno | ^ self ___signalErrno: errno filename: path].
		^ PyStatResult @env0:onDarwinStat: buffer].
	buffer := self ___statx___: dirFd path: bytes flags: flags
		ifFail: [:errno | ^ self ___signalErrno: errno filename: path].
	buffer == nil ifFalse: [^ PyStatResult @env0:onStatx: buffer].
	^ self ___refuseDirFd___: dirFd for: aFunctionName

]

{ #category : 'Grail-Filesystem' }
os >> ___statOfPath___: path isLstat: isLstat [
	"The os.stat_result of the file at path.

	From the system call itself, for the fraction of a second in its times and
	for the fields only macOS has, which GsFileStat lacks (#3719).  GsFileStat
	still answers where the call cannot be made, in whole seconds, and it is
	what the predicates ask (___statOrNil___:lstat:), which need neither."

	| buffer bytes |
	(self @env0:class ___fdCallouts @env0:at: #stat otherwise: nil) == nil ifFalse: [
		buffer := CByteArray @env0:gcMalloc: 144.
		self ___libc: (isLstat ifTrue: [#lstat] ifFalse: [#stat])
			with: { CByteArray @env0:withAll: (self ___pathBytes___: path) nullTerminate: true. buffer }
			ifFail: [:errno | ^ self ___signalErrno: errno filename: path].
		^ PyStatResult @env0:onDarwinStat: buffer].
	bytes := self ___pathBytes___: path.
	buffer := self ___statx___: self @env0:class ___atCwd___ path: bytes
		flags: (isLstat ifTrue: [16r100] ifFalse: [0])
		ifFail: [:errno | ^ self ___signalErrno: errno filename: path].
	buffer == nil ifFalse: [^ PyStatResult @env0:onStatx: buffer].
	^ PyStatResult @env0:on: (self ___statOrSignal___: path isLstat: isLstat)

]

{ #category : 'Grail-Filesystem' }
os >> ___statOfPathOrDescriptor___: aPathOrDescriptor [
	"The GsFileStat os.stat reports on, or what CPython's os.stat raises.  A
	descriptor is fstat'ed, as CPython's path converter allows for os.stat."

	(self ___isDescriptorArgument___: aPathOrDescriptor) ifTrue: [
		^ self ___fstatOrSignal___: (self ___fileDescriptorArgument___: aPathOrDescriptor)].
	^ self
		___statOrSignal___: (self
			___fsPathChecked___: aPathOrDescriptor
			for: 'stat'
			arg: 'path'
			accepting: self @env0:class ___pathOrDescriptorKinds)
		isLstat: false

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___statOrNil___: aPath lstat: isLstat [
	"The GsFileStat for aPath, or NIL if it cannot be stat'd.  The shared
	primitive under exists / isdir / isfile / islink -- the PREDICATES, which
	answer a Boolean and never raise, so a failure is simply ``no''.
	___statOrSignal___:isLstat: is the raising sibling, for os.stat itself.

	Two GsFile traps in one line.  stat:isLstat: answers a SmallInteger ERRNO
	on failure rather than nil, so the test has to be on the SUCCESS shape.
	And it is the only file primitive that does NOT expand ``$'' in the path,
	which is why every predicate was rebuilt on it: GsFile>>existsOnServer:
	does expand, so ``exists('dir/a$b')'' answered about ``dir/a'' -- true, if
	such a file happened to be there.

	A path with an embedded NUL cannot be stat'd, and CPython's predicates say
	no to it (genericpath catches the ValueError).  Asking the primitive
	instead answered about the path cut short at the NUL -- ``exists('/tmp\\x00x')''
	was true.  See ___fsPathChecked___:.

	Nor can a str holding a surrogate the filesystem encoding does not map,
	anything outside U+DC80..U+DCFF: os.stat's UnicodeEncodeError is a
	ValueError too, so genericpath says no to it, where this raised it."

	| primitivePath result |
	primitivePath := [(self ___hasNul___: aPath)
		ifTrue: [nil]
		ifFalse: [self ___primPath___: aPath]]
			@env0:on: UnicodeEncodeError
			do: [:ex | ex @env0:return: nil].
	primitivePath @env0:isNil ifTrue: [^ nil].
	result := GsFile @env0:stat: primitivePath isLstat: isLstat.
	(result @env0:isKindOf: GsFileStat) ifTrue: [^ result].
	^ nil

]

{ #category : 'Grail-Filesystem' }
os >> ___statOrNilOfPathOrDescriptor___: aPathOrDescriptor [
	"The GsFileStat that genericpath's exists, isdir and isfile ask os.stat for,
	or nil where they answer False.  They catch OSError and ValueError and
	nothing else, so os.stat's argument conversion is theirs too: a descriptor
	is fstat'ed, a bool warns, and an argument that is no path is a TypeError
	rather than a False."

	(self ___isDescriptorArgument___: aPathOrDescriptor) ifTrue: [
		^ self ___fstatOrNil___: (self ___fileDescriptorArgument___: aPathOrDescriptor)].
	^ self
		___statOrNil___: (self
			___pathOfType___: aPathOrDescriptor
			for: 'stat'
			arg: 'path'
			accepting: self @env0:class ___pathOrDescriptorKinds)
		lstat: false

]

{ #category : 'Grail-Filesystem' }
os >> ___statOrSignal___: path isLstat: isLstat [
	"GsFile>>stat:isLstat: answers a GsFileStat on success but a SmallInteger
	ERRNO on failure -- never nil, which is what the callers here used to test
	for.  So a failing stat quietly answered an integer, and the first
	``st_size'' / ``st_mtime'' read on it blew up as an UNCATCHABLE Smalltalk
	MessageNotUnderstood (#mode sent to a SmallInteger) rather than the OSError
	CPython raises.  That is why linecache.updatecache's ``except OSError''
	never fired for a missing file: it never got an exception at all.

	Test on the SUCCESS shape, so any other unexpected answer also becomes a
	Python-level error instead of a stray message send.  The errno is raised
	as CPython raises it -- its own subclass, carrying errno, strerror and
	filename.  open() and gzip.open() ask here why a file will not open, so
	that is where their ``e.filename'' comes from too."

	| result |
	result := GsFile @env0:stat: (self ___primPath___: path) isLstat: isLstat.
	(result @env0:isKindOf: GsFileStat) ifTrue: [^ result].
	(result @env0:isKindOf: SmallInteger) ifTrue: [^ self ___signalErrno: result filename: path].
	^ OSError ___signal___: (self @env0:class ___statFailedMessage: path)

]

{ #category : 'Grail-Filesystem' }
os >> ___statvfs___: aName with: aPathOrDescriptor ifFail: aBlock [
	"The os.statvfs_result of libc's aName.  macOS's statfs is read as CPython
	reads it: f_bsize is the block size it prefers, f_frsize the one it counts
	in, f_favail is f_ffree, and the flags are translated."

	| buffer long flags |
	buffer := CByteArray @env0:gcMalloc: 4096.
	self ___libc: aName with: { aPathOrDescriptor. buffer } ifFail: aBlock.
	long := [:offset | buffer @env0:uint64At: offset].
	self @env0:class ___isDarwin ifFalse: [
		^ PyStatvfsResult
			@env0:___sequence___: (#(0 8 16 24 32 40 48 56 72 80 64) @env0:collect: long)
			named: nil].
	flags := (buffer @env0:uint32At: 64).
	flags := (flags @env0:bitAnd: 1)
		@env0:bitOr: ((flags @env0:bitAnd: 8) @env0:= 0 ifTrue: [0] ifFalse: [2]).
	^ PyStatvfsResult
		@env0:___sequence___: { buffer @env0:int32At: 4. buffer @env0:uint32At: 0 }
			@env0:, (#(8 16 24 32 40 40) @env0:collect: long)
			@env0:, { flags. 255. (buffer @env0:int32At: 48) @env0:bitAnd: 16rFFFFFFFFFFFFFFFF }
		named: nil

]

{ #category : 'Grail-Filesystem' }
os >> ___statx___: n path: bytes flags: flags ifFail: aBlock [
	"Linux's struct statx, which has one layout on every processor, where struct
	stat has one for each.  nil where it cannot be asked: this is not Linux, or
	a container's filter refuses a call it does not know, with ENOSYS, 38, or
	EPERM, 1, which stat never answers."

	| buffer |
	self @env0:class ___isDarwin ifTrue: [^ nil].
	buffer := CByteArray @env0:gcMalloc: 256.
	"0x7FF is STATX_BASIC_STATS."
	self ___libc: #statx
		with: { n. (CByteArray @env0:withAll: bytes nullTerminate: true). flags. 16r7FF. buffer }
		ifFail: [:errno |
			(errno @env0:= 38 or: [errno @env0:= 1]) ifTrue: [^ nil].
			^ aBlock @env0:value: errno].
	^ buffer

]

{ #category : 'Grail-Process Management' }
os >> ___stoppedStatusOf___: pid options: options [
	"The wait status of a child that has stopped or gone on since it was last
	asked about, when options want to know; else nil."

	| event |
	(options @env0:bitAnd: (self ___waitOption___: #WUNTRACED)) @env0:= 0 ifFalse: [
		event := self ___waitEvent___: pid for: (self ___waitOption___: #WSTOPPED).
		(event ~~ nil @env0:and: [(event @env0:at: 1) @env0:= 5]) ifTrue: [
			^ ((event @env0:at: 2) @env0:bitShift: 8) @env0:bitOr: 127]].
	(options @env0:bitAnd: (self ___waitOption___: #WCONTINUED)) @env0:= 0 ifFalse: [
		event := self ___waitEvent___: pid for: (self ___waitOption___: #WCONTINUED).
		(event ~~ nil @env0:and: [(event @env0:at: 1) @env0:= 6]) ifTrue: [
			^ self @env0:class ___isDarwin ifTrue: [16r137F] ifFalse: [16rFFFF]]].
	^ nil

]

{ #category : 'Grail-Private' }
os >> ___threeIds___: aName [
	"The real, effective and saved user or group ids."

	| ids |
	ids := (Array @env0:with: (CByteArray @env0:gcMalloc: 4)
		with: (CByteArray @env0:gcMalloc: 4) with: (CByteArray @env0:gcMalloc: 4)).
	self ___libc: aName with: ids.
	^ tuple @env0:withAll: (ids @env0:collect: [:each | each @env0:uint32At: 0])

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___unlink___: positional kw: kwargs for: aFunctionName [
	"os.unlink, os.remove or os.rmdir, whose dir_fd goes to unlinkat."

	| args dirFd path |
	args := self ___arguments___: #('path' 'dir_fd') defaults: { #(). { None. true } }
		positional: positional kw: kwargs for: aFunctionName @env0:asString.
	path := args @env0:at: 1.
	dirFd := self ___dirFd___: (args @env0:at: 2).
	dirFd == nil ifTrue: [
		aFunctionName == #rmdir ifTrue: [^ self rmdir: path].
		aFunctionName == #unlink ifTrue: [^ self unlink: path].
		^ self remove: path].
	path := self ___fsPathChecked___: path for: aFunctionName @env0:asString arg: 'path'.
	self ___libc: #unlinkat
		with: { dirFd. self ___cPathFor: path.
			"AT_REMOVEDIR"
			aFunctionName == #rmdir
				ifTrue: [self @env0:class ___isDarwin ifTrue: [16r80] ifFalse: [16r200]]
				ifFalse: [0] }
		ifFail: [:errno | ^ self ___signalErrno: errno filename: path].
	^ None

]

{ #category : 'Grail-Private' }
os >> ___unsigned___: anObject bits: bits [
	"anObject as a C unsigned int or unsigned long long."

	| integer |
	integer := anObject ___asIndex___.
	integer @env0:< 0 ifTrue: [^ ValueError ___signal___: 'Cannot convert negative int'].
	integer @env0:< (1 @env0:bitShift: bits) ifFalse: [
		^ OverflowError ___signal___: 'Python int too large for C unsigned '
			@env0:, (bits @env0:= 32 ifTrue: ['int'] ifFalse: ['long long'])].
	^ integer

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___utimePair___: aValue name: aName integersOnly: intsOnly [
	"Validate the (atime, mtime) pair os.utime was handed, with CPython's
	messages, and answer it.

	CPython accepts a TUPLE only -- a LIST of two ints is a TypeError, because
	posixmodule.c tests PyTuple_Check -- so this does too.  Accepting a list
	would be the friendlier answer and the wrong one: code written against it
	would then fail under CPython, which is the direction of breakage that
	costs the most to find."

	| shape |
	shape := 'utime: ''' @env0:, aName @env0:, ''' must be ' @env0:,
		(intsOnly
			ifTrue: ['a tuple of two ints']
			ifFalse: ['either a tuple of two ints or None']).
	((aValue @env0:isKindOf: tuple) @env0:and: [aValue @env0:size @env0:= 2])
		ifFalse: [TypeError ___signal___: shape].
	aValue @env0:do: [:each |
		intsOnly
			ifTrue: [
				(each @env0:isKindOf: Integer) ifFalse: [
					TypeError ___signal___: ('''' @env0:,
						(bytes ___pyTypeNameOf___: each) @env0:,
						''' object cannot be interpreted as an integer')]]
			ifFalse: [
				((each @env0:isKindOf: Number) or: [each @env0:isKindOf: Boolean]) ifFalse: [
					TypeError ___signal___: ('argument must be int or float, not '
						@env0:, (bytes ___pyTypeNameOf___: each))]]].
	^ aValue

]

{ #category : 'Grail-File Descriptors' }
os >> ___vectorFlags___: flags for: aName [
	"Refuse flags where the system takes none."

	(flags @env0:= 0 or: [self @env0:class ___isDarwin @env0:not]) ifTrue: [^ true].
	NotImplementedError ___signal___: aName @env0:, ': flags unavailable on this platform'.
	^ false

]

{ #category : 'Grail-Process Management' }
os >> ___waitEvent___: pid for: events [
	"What waitid(2) says of the child pid without waiting: { how. what }, how
	being 1 for exited, 2 killed, 3 killed with a core dump, 5 stopped and 6
	continued, and what the exit code or the signal; or nil when none of events
	has happened, or pid is not a child."

	| info how |
	info := CByteArray @env0:gcMalloc: 128.
	info @env0:memset: 0 from: 0 to: 127.
	self ___libc: #waitid
		with: { 1. pid. info. events @env0:bitOr: 1 }
		ifFail: [:errno | ^ nil].
	how := info @env0:int32At: 8.
	how @env0:= 0 ifTrue: [^ nil].
	^ { how. info @env0:int32At: (self @env0:class ___isDarwin ifTrue: [20] ifFalse: [24]) }

]

{ #category : 'Grail-Private' }
os >> ___waitid___: kind id: id options: options [
	"waitid(2) itself: an os.waitid_result, or nil when nothing has happened."

	| info fields |
	info := CByteArray @env0:gcMalloc: 128.
	info @env0:memset: 0 from: 0 to: 127.
	self ___libc: #waitid with: { kind. id. info. options }.
	"si_pid, si_uid, si_signo, si_status and si_code."
	fields := (self @env0:class ___isDarwin
		ifTrue: [#(12 16 0 20 8)] ifFalse: [#(16 20 0 24 8)])
			@env0:collect: [:offset | info @env0:int32At: offset].
	(fields @env0:at: 1) @env0:= 0 ifTrue: [^ nil].
	^ PyWaitidResult @env0:___sequence___: fields named: nil

]

{ #category : 'Grail-Process Management' }
os >> ___waitOption___: aName [
	^ self @env0:class ___waitNumbers___ @env0:at: aName

]

{ #category : 'Grail-Process Management' }
os >> ___waitOtherChild___: pid options: options [
	"waitpid(2) without waiting, for a child subprocess did not make -- C code
	loaded into the gem may have forked one.  Answers (pid, status), or nil
	while there is nothing to tell; raises ChildProcessError when pid is no
	child at all."

	| status got |
	status := CByteArray @env0:gcMalloc: 4.
	status @env0:int32At: 0 put: 0.
	got := self ___libc: #waitpid with: { pid. status. options @env0:bitOr: 1 }.
	got @env0:= 0 ifTrue: [^ nil].
	^ tuple @env0:withAll: { got. status @env0:int32At: 0 }

]

{ #category : 'Grail-File Descriptors' }
os >> ___waitsOnPipe___: n for: events [
	"Can a read (events 1) or a write (events 4) of descriptor n wait: is n an
	end of a pipe (os class >> ___pipeFds), in blocking mode, and open for
	that?  The other end's read or write fails at once, with EBADF, and
	Darwin's poll(2) never calls it ready."

	| flags |
	(self @env0:class ___pipeFds @env0:includes: n) ifFalse: [^ false].
	flags := self ___descriptorFlags___: n.
	(flags @env0:bitAnd: self ___nonblockFlag___) @env0:= 0 ifFalse: [^ false].
	"O_ACCMODE is 3, O_RDONLY 0, O_WRONLY 1, and O_RDWR, an eventfd's, 2."
	^ (flags @env0:bitAnd: 3) @env0:= 2
		or: [(flags @env0:bitAnd: 3) @env0:= (events @env0:= 1 ifTrue: [0] ifFalse: [1])]

]

{ #category : 'Grail-File Descriptors' }
os >> ___waitsToOpen___: aPath flags: flags [
	"Kept for the reason ___openNamedPipe___:flags:mode: gives."

	^ self ___waitsToOpen___: aPath in: nil flags: flags

]

{ #category : 'Grail-File Descriptors' }
os >> ___waitsToOpen___: aPath in: dirFd flags: flags [
	"Would open(2) wait for another program or thread: is aPath a named pipe,
	opened to read or to write only, in blocking mode?"

	| stat |
	(flags @env0:bitAnd: 3) @env0:= 2 ifTrue: [^ false].
	(flags @env0:bitAnd: self ___nonblockFlag___) @env0:= 0 ifFalse: [^ false].
	dirFd == nil ifFalse: [
		stat := [self ___statOfPath___: aPath in: dirFd follow: true for: 'open']
			@env0:on: OSError do: [:ex | ex @env0:return: nil].
		^ stat ~~ nil
			and: [((stat @env0:at: 1) @env0:bitAnd: 8r170000) @env0:= 8r010000]].
	stat := self ___statOrNil___: aPath lstat: false.
	^ stat ~~ nil and: [self ___isNamedPipe___: stat]

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___walk___: aTop topdown: topdown onerror: onerror followlinks: followlinks linksAreFiles: linksAreFiles [
	"The generator behind os.walk -- see _walk:kw: for the argument handling
	and for why this is a generator at all.  topdown/followlinks arrive as
	Smalltalk Booleans, already truth-tested.

	linksAreFiles is the os._walk_symlinks_as_files mode, which Path.walk asks
	for: a symlink to a directory belongs in FILENAMES rather than dirnames,
	so it is neither reported as a directory nor descended into."

	| pathMod reportError |
	pathMod := os_path instance.
	"``onerror'' is called with the OSError and may re-raise to abort the
	walk; CPython's default is to swallow the error and skip the directory,
	which is why an unreadable directory in a thousand-directory tree does
	not blow up the walk.  None and an omitted argument mean the same here.
	CPython calls it inside its except clause, so a bare ``raise'' in it raises
	the error again (shutil.rmtree's does)."
	reportError := [:ex |
		((onerror @env0:isNil) @env0:not and: [onerror @env0:~~ None])
			ifTrue: [BaseException @env0:___whileHandling___: ex
				do: [onerror @env1:___pyCallValue___: { ex } kw: nil]]].
	^ PythonGenerator withBlock: [:gen |
		| stack |
		stack := OrderedCollection @env0:new.
		stack @env0:addLast: (self ___fsPathChecked___: aTop for: 'scandir' arg: 'path').
		[stack @env0:isEmpty] @env0:whileFalse: [
			| top dirs nondirs walkDirs names |
			top := stack @env0:removeLast.
			"A deferred BOTTOM-UP triple, pushed below once its subdirectories
			were queued: nothing left to do but hand it over."
			(top @env0:isKindOf: Array)
				ifTrue: [
					gen ___yield___: (tuple @env0:withAll: top)]
				ifFalse: [
					dirs := list ___new___.
					nondirs := list ___new___.
					walkDirs := OrderedCollection @env0:new.
					names := [self listdir: top]
						@env0:on: OSError
						do: [:ex | reportError @env0:value: ex. ex @env0:return: nil].
					"nil means the listing failed and onerror (if any) has seen
					it.  CPython does not yield an unreadable directory at all,
					so this is a skip rather than an empty triple."
					names @env0:isNil ifFalse: [
						names @env0:do: [:name |
							| full isDir |
							full := pathMod join: top _: name.
							"is_dir() FOLLOWS symlinks, so a symlink to a
							directory is reported in dirnames -- what governs
							whether it is DESCENDED INTO is followlinks, below.
							An OSError here counts as ``not a directory'', which
							is what os.path.isdir does."
							isDir := [self ___isWalkDirectory___: full linksAreFiles: linksAreFiles]
								@env0:on: OSError
								do: [:ex | ex @env0:return: false].
							isDir
								ifTrue: [dirs append: name]
								ifFalse: [nondirs append: name].
							(isDir @env0:and: [topdown @env0:not]) ifTrue: [
								"Bottom-up: the descend list is fixed NOW, before
								anything is yielded, because by the time the
								caller sees dirnames the subdirectories have
								already been walked -- mutating it then has no
								effect, which is exactly what CPython documents."
								(followlinks @env0:or: [(self ___isLink___: full) @env0:not])
									ifTrue: [walkDirs @env0:addLast: full]]].
						topdown
							ifTrue: [
								gen ___yield___: (tuple @env0:withAll: { top. dirs. nondirs }).
								"dirs is READ BACK AFTER the yield, and that is
								the whole pruning contract: the caller may have
								removed entries to stop the walk descending into
								them.  It is the same object it was handed, so
								the mutation is already here.
								islink is re-tested here rather than cached
								during the scan above for the same reason CPython
								gives (bpo-23605): the caller may have replaced a
								directory entry during the yield."
								dirs @env0:reverseDo: [:dirname |
									| newPath |
									newPath := pathMod join: top _: dirname.
									(followlinks @env0:or: [(self ___isLink___: newPath) @env0:not])
										ifTrue: [stack @env0:addLast: newPath]]]
							ifFalse: [
								"Push the triple FIRST so it is popped LAST --
								after every subdirectory queued above it."
								stack @env0:addLast: { top. dirs. nondirs }.
								walkDirs @env0:reverseDo: [:newPath |
									stack @env0:addLast: newPath]]]]].
		nil]

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___walkArgAt___: positional at: anIndex kw: kwargs name: aName default: aDefault [
	"One os.walk() optional argument, positionally or by keyword.  Shared by
	the four so the precedence -- positional, then keyword, then default --
	is written once."

	(positional @env0:size @env0:>= anIndex) ifTrue: [^ positional @env0:at: anIndex].
	((kwargs @env0:isNil) @env0:not and: [kwargs @env0:includesKey: aName])
		ifTrue: [^ kwargs @env0:at: aName].
	^ aDefault

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___walkSymlinksAsFiles [
	"The sentinel os.walk compares its followlinks against; see where it is
	created for what it asks for."

	^ self ___dataGlobalAt___: #'_walk_symlinks_as_files'

]

{ #category : 'Grail-File Descriptors' }
os >> ___withWindowOf___: aBuffer do: aBlock [
	"aBlock's value for the { target. offset. length } of one of readv's
	buffers, refused as PyObject_GetBuffer refuses it."

	^ memoryview
		___withWritableWindowOf: aBuffer
		ifNone: [
			ByteArray ___bytesOfBuffer___: aBuffer.
			BufferError ___signal___: 'Object is not writable.']
		do: aBlock

]

{ #category : 'Grail-File Descriptors' }
os >> ___withWritableWindowOf: aBuffer argument: aPosition do: aBlock [
	"aBlock's value for the { target. offset. length } a read into aBuffer --
	readinto()'s argument at aPosition -- must write to.  An object that
	exports its buffer through a __buffer__ of its own (array.array) is written
	through the view it exports, held until aBlock is done and then released,
	as CPython's w* conversion holds its Py_buffer for the call (#2815).
	memoryview class >> ___withWritableWindowOf:ifNone:do: does the work,
	for socket.recv_into too; this names the argument when it refuses."

	^ memoryview
		___withWritableWindowOf: aBuffer
		ifNone: [TypeError ___signal___: (self @env0:class ___readWriteBufferMessageFor: aPosition given: aBuffer)]
		do: aBlock

]

{ #category : 'Grail-File Descriptors' }
os >> ___writableWindowOf: aBuffer [
	"{ bytes. offset. length } -- where os.readinto's read into aBuffer, its
	second argument, must write."

	^ self ___writableWindowOf: aBuffer argument: 2

]

{ #category : 'Grail-File Descriptors' }
os >> ___writableWindowOf: aBuffer argument: aPosition [
	"{ target. offset. length } -- where a read into aBuffer must write: a
	bytearray, a writable memoryview, or a C extension's object, through a view
	over it (the test BytesIO >> ___capacityOf: makes).  Anything else is
	refused as readinto()'s argument at aPosition, as CPython's w* conversion
	refuses it.  An exporter of its own, array.array among them, is not
	handled here: ___withWritableWindowOf:argument:do: holds its export for the
	read."

	^ memoryview
		___writableWindowOf: aBuffer
		ifNone: [TypeError ___signal___: (self @env0:class ___readWriteBufferMessageFor: aPosition given: aBuffer)]

]

{ #category : 'Grail-File Descriptors' }
os >> ___writePipe___: n contents: aByteArray [
	"Write all of aByteArray to the blocking pipe n, as write(2) does, without
	waiting inside it (___awaitPipe___:for:).  A pipe that is ready to write
	takes PIPE_BUF bytes without waiting -- 512 on Darwin, 4096 on Linux -- so
	write no more than that at a time.  Up to PIPE_BUF stays one write, which
	POSIX makes atomic."

	| size chunk done |
	size := aByteArray @env0:size.
	chunk := self @env0:class ___isDarwin ifTrue: [512] ifFalse: [4096].
	done := 0.
	[done @env0:< size] @env0:whileTrue: [ | part |
		part := aByteArray
			@env0:copyFrom: done @env0:+ 1
			to: ((done @env0:+ chunk) @env0:min: size).
		self ___awaitPipe___: n for: 4.
		done := done @env0:+ (self ___libc: #write with: {
			n. CByteArray @env0:withAll: part nullTerminate: false. part @env0:size })].
	^ size

]

{ #category : 'Grail-Private' }
os >> ___xattr___: aName path: aPath follow: follow with: anArray ifFail: aBlock [
	"Call the extended attribute function aName on aPath: its own form for a
	path, the l form when a symbolic link is not followed, the f form for a
	descriptor.  A failure is raised naming the path, unless aBlock takes its
	errno."

	| path function |
	(self ___isDescriptorArgument___: aPath) ifTrue: [
		follow ifFalse: [
			^ ValueError ___signal___: aName @env0:asString
				@env0:, ': cannot use fd and follow_symlinks together'].
		^ self ___libc: ('f' @env0:, aName @env0:asString) @env0:asSymbol
			with: { self ___pathDescriptor___: aPath } @env0:, anArray
			ifFail: [:errno | (aBlock @env0:value: errno)
				ifFalse: [^ self ___signalErrno: errno filename: aPath]. -1]].
	path := self ___fsPathChecked___: aPath for: aName @env0:asString arg: 'path'
		accepting: self @env0:class ___pathOrDescriptorKinds.
	function := follow ifTrue: [aName] ifFalse: [('l' @env0:, aName @env0:asString) @env0:asSymbol].
	^ self ___libc: function with: { self ___cPathFor: path } @env0:, anArray
		ifFail: [:errno | (aBlock @env0:value: errno)
			ifFalse: [^ self ___signalErrno: errno filename: path]. -1]

]

{ #category : 'Grail-Private' }
os >> ___xattrBytes___: aName path: aPath follow: follow with: anArray sizes: sizes [
	"What getxattr or listxattr writes, into a buffer of each of sizes in turn
	while the one before is too small (ERANGE, 34)."

	sizes @env0:do: [:size | | buffer got |
		buffer := CByteArray @env0:gcMalloc: size.
		got := self ___xattr___: aName path: aPath follow: follow
			with: anArray @env0:, { buffer. size }
			ifFail: [:errno | errno @env0:= 34 and: [size @env0:~= sizes @env0:last]].
		got @env0:= 0 ifTrue: [^ ByteArray @env0:new].
		got @env0:> 0 ifTrue: [^ buffer @env0:byteArrayFrom: 0 numBytes: got]]

]

{ #category : 'Grail-Private' }
os >> ___xattrName___: anObject for: aFunctionName [
	"The name of an extended attribute, as C takes it."

	^ self ___cPathFor: (self ___fsPathChecked___: anObject for: aFunctionName arg: 'attribute')

]

{ #category : 'Grail-File and Directory Operations' }
os >> ___zeroPad___: anInteger width: aWidth [
	"anInteger as a decimal string, left-padded with zeroes to aWidth.  Only
	ever called on the non-negative civil-calendar fields built by
	___isoUtcFromEpochSeconds___, so there is no sign to place."

	| s |
	s := anInteger @env0:printString.
	[s @env0:size @env0:< aWidth] @env0:whileTrue: [s := '0' @env0:, s].
	^ s

]

{ #category : 'Grail-File Descriptors' }
os >> _access: positional kw: kwargs [
	"os.access(path, mode, *, dir_fd=None, effective_ids=False,
	follow_symlinks=True) -- access(2): may the REAL user reach path in mode
	(F_OK, or any of R_OK, W_OK and X_OK)?  True or False, never an OSError,
	as in CPython: a missing file is simply False.

	effective_ids asks about the effective user instead, and
	follow_symlinks=False about a link itself: faccessat(2).

	shutil.which is the reason it exists: it tests each candidate with
	``os.access(name, os.F_OK | os.X_OK)'' (#1511)."

	| path mode flags darwin dirFd |
	flags := 0.
	path := self ___requiredArgument: 'path' at: 1 in: positional kw: kwargs for: 'access'.
	mode := self ___requiredArgument: 'mode' at: 2 in: positional kw: kwargs for: 'access'.
	kwargs notNil ifTrue: [
		dirFd := self ___dirFd___: (kwargs @env0:at: 'dir_fd' ifAbsent: [None]).
		darwin := self @env0:class ___isDarwin.
		"AT_EACCESS."
		(kwargs @env0:at: 'effective_ids' ifAbsent: [false]) ___isTruthy___
			ifTrue: [flags := darwin ifTrue: [16r10] ifFalse: [16r200]].
		(kwargs @env0:at: 'follow_symlinks' ifAbsent: [true]) ___isTruthy___
			ifFalse: [flags := flags @env0:+ self ___noFollowFlag___]].
	path := self ___fsPathChecked___: path for: 'access' arg: 'path'.
	mode := self ___asCInt: mode.
	(flags @env0:= 0 and: [dirFd == nil]) ifFalse: [
		dirFd == nil ifTrue: [dirFd := self @env0:class ___atCwd___].
		^ (self ___libc: #faccessat
			with: { dirFd. self ___cPathFor: path. mode. flags }
			ifFail: [:errno | ^ false]) @env0:= 0].
	^ (self ___libc: #access
		with: { self ___cPathFor: path. mode }
		ifFail: [:errno | ^ false]) @env0:= 0

]

{ #category : 'Grail-File and Directory Operations' }
os >> _chflags: positional kw: kwargs [
	"os.chflags(path, flags, follow_symlinks=True) -- macOS's file flags.
	Linux has none, nor the function: initialize takes it away there."

	| args |
	args := self ___arguments___: #('path' 'flags' 'follow_symlinks')
		defaults: { #(). #(). { true } }
		positional: positional kw: kwargs for: 'chflags'.
	^ self ___libc: ((args @env0:at: 3) ___isTruthy___ ifTrue: [#chflags] ifFalse: [#lchflags])
		path: (args @env0:at: 1)
		with: { (args @env0:at: 2) ___asIndex___ @env0:bitAnd: 16rFFFFFFFF }
		for: 'chflags'

]

{ #category : 'Grail-File and Directory Operations' }
os >> _chmod: positional kw: kwargs [
	"os.chmod(path, mode, *, dir_fd=None, follow_symlinks=True).

	WHAT A CALLER CAN RELY ON.  The mode is REALLY SET -- ___applyChmod___
	reads it back and raises if it did not take -- for the low 12 bits, on a
	file or a directory.  os.stat().st_mode afterwards reports the value asked
	for.

	path may be a descriptor (fchmod).

	follow_symlinks=False is lchmod on macOS.  Linux cannot change a link's
	mode: there it raises NotImplementedError for a link and otherwise does what
	True does, as CPython's fchmodat(2) does.  That call takes a dir_fd too.

	A failure to apply the mode raises PermissionError with EPERM, which is
	what CPython raises for the usual cause, not owning the file.
	performOnServer: hands back no exit status to tell the causes apart, so a
	read-only filesystem (EROFS in CPython, a plain OSError) is reported the
	same way."

	| n path mode follow dirFd |
	follow := true.
	n := positional @env0:size.
	n @env0:< 2 ifTrue: [
		TypeError ___signal___:
			'chmod() missing required argument ''mode'' (pos 2)'].
	n @env0:> 2 ifTrue: [
		TypeError ___signal___: ('chmod() takes at most 2 positional arguments ('
			@env0:, (n @env0:printString) @env0:, ' given)')].
	path := positional @env0:at: 1.
	mode := positional @env0:at: 2.
	(mode @env0:isKindOf: Integer) ifFalse: [
		TypeError ___signal___: ('''' @env0:,
			(bytes ___pyTypeNameOf___: mode) @env0:,
			''' object cannot be interpreted as an integer')].
	mode @env0:< 0 ifTrue: [
		ValueError ___signal___: 'chmod: mode must not be negative'].
	(kwargs @env0:isNil @env0:or: [kwargs @env0:isEmpty]) ifFalse: [
		kwargs @env0:keysDo: [:k | | key |
			key := k @env0:asString.
			(#( 'dir_fd' 'follow_symlinks' ) @env0:includes: key)
				ifFalse: [
					TypeError ___signal___:
						('chmod() got an unexpected keyword argument '''
							@env0:, key @env0:, '''')].
			key @env0:= 'dir_fd' ifTrue: [
				dirFd := self ___dirFd___: (kwargs @env0:at: k)].
			key @env0:= 'follow_symlinks' ifTrue: [
				follow := (kwargs @env0:at: k) ___isTruthy___]]].
	(self ___isDescriptorArgument___: path) ifTrue: [
		self ___libc: #fchmod
			with: { self ___pathDescriptor___: path. self ___mode___: mode }
			ifFail: [:errno | ^ self ___signalErrno: errno filename: path].
		^ None].
	(follow and: [dirFd == nil]) ifTrue: [^ self ___applyChmod___: path mode: mode].
	(dirFd == nil and: [self @env0:class ___isDarwin]) ifTrue: [
		^ self ___libc: #lchmod path: path with: { self ___mode___: mode } for: 'chmod'].
	path := self ___fsPathChecked___: path for: 'chmod' arg: 'path'
		accepting: self @env0:class ___pathOrDescriptorKinds.
	self ___libc: #fchmodat
		with: { dirFd == nil ifTrue: [self @env0:class ___atCwd___] ifFalse: [dirFd].
			self ___cPathFor: path. self ___mode___: mode.
			follow ifTrue: [0] ifFalse: [self ___noFollowFlag___] }
		ifFail: [:errno |
			"EOPNOTSUPP or ENOTSUP: path is a link."
			(follow not and: [#(95 45 102) @env0:includes: errno]) ifTrue: [
				dirFd == nil ifFalse: [
					^ ValueError ___signal___: 'chmod: cannot use dir_fd and follow_symlinks together'].
				^ NotImplementedError ___signal___:
					'chmod: follow_symlinks unavailable on this platform'].
			^ self ___signalErrno: errno filename: path].
	^ None

]

{ #category : 'Grail-File and Directory Operations' }
os >> _chown: positional kw: kwargs [
	"os.chown(path, uid, gid, *, dir_fd=None, follow_symlinks=True).  path may
	be a descriptor."

	| args path ids follow dirFd |
	args := self
		___arguments___: #('path' 'uid' 'gid' 'dir_fd' 'follow_symlinks')
		defaults: { #(). #(). #(). { None. true }. { true. true } }
		positional: positional kw: kwargs for: 'chown'.
	path := args @env0:at: 1.
	(self ___isDescriptorArgument___: path)
		ifTrue: [path := self ___fileDescriptorArgument___: path]
		ifFalse: [
			path := self ___fsPathChecked___: path for: 'chown' arg: 'path'
				accepting: self @env0:class ___pathOrDescriptorKinds].
	ids := {
		self ___ownerId___: (args @env0:at: 2) named: 'uid'.
		self ___ownerId___: (args @env0:at: 3) named: 'gid' }.
	follow := (args @env0:at: 5) ___isTruthy___.
	(path @env0:isKindOf: Integer) ifTrue: [
		(args @env0:at: 4) == None ifFalse: [
			^ ValueError ___signal___: 'chown: can''t specify both dir_fd and fd'].
		follow ifFalse: [
			^ ValueError ___signal___: 'chown: cannot use fd and follow_symlinks together'].
		self ___libc: #fchown with: { self ___pathDescriptor___: (args @env0:at: 1) } @env0:, ids
			ifFail: [:errno | ^ self ___signalErrno: errno filename: (args @env0:at: 1)].
		^ None].
	dirFd := self ___dirFd___: (args @env0:at: 4).
	dirFd == nil ifFalse: [
		self ___libc: #fchownat
			with: ({ dirFd. self ___cPathFor: path } @env0:, ids)
				@env0:, { follow ifTrue: [0] ifFalse: [self ___noFollowFlag___] }
			ifFail: [:errno | ^ self ___signalErrno: errno filename: path].
		^ None].
	^ self ___libc: (follow ifTrue: [#chown] ifFalse: [#lchown])
		path: path with: ids for: 'chown'

]

{ #category : 'Grail-File Descriptors' }
os >> _copy_file_range: positional kw: kwargs [
	"os.copy_file_range(src, dst, count, offset_src=None, offset_dst=None) --
	copy count bytes at most between two files inside the kernel, and answer
	how many it copied."

	| args source target count |
	args := self ___arguments___: #('src' 'dst' 'count' 'offset_src' 'offset_dst') defaults: { #(). #(). #(). { None }. { None } }
		positional: positional kw: kwargs for: 'copy_file_range'.
	source := self ___asCInt: (args @env0:at: 1).
	target := self ___asCInt: (args @env0:at: 2).
	count := self ___copyCount___: (args @env0:at: 3).
	^ self ___libc: #copy_file_range with: {
		self ___fd: source.
		self ___offsetPointer___: (args @env0:at: 4).
		self ___fd: target.
		self ___offsetPointer___: (args @env0:at: 5).
		count.
		0 }

]

{ #category : 'Grail-Built-in Functions' }
os >> _create_environ [
	"posix._create_environ(): the environment as it is now, as a new dict of
	bytes to bytes.  os.reload_environ() fills os.environ from it."

	^ PyProcessEnvironment @env0:___readBlock___

]

{ #category : 'Grail-File Descriptors' }
os >> _device_encoding: positional kw: kwargs [
	"os.device_encoding(fd) -- the locale's encoding when fd is a terminal,
	else None.  Grail's is UTF-8."

	| args fd |
	args := self ___arguments___: #('fd') defaults: #(#())
		positional: positional kw: kwargs for: 'device_encoding'.
	fd := self ___asCInt: (args @env0:at: 1).
	^ ((self @env0:class ___fdCallouts @env0:at: #isatty) @env0:callWith: { fd }) @env0:= 1
		ifTrue: ['UTF-8'] ifFalse: [None]

]

{ #category : 'Grail-File Descriptors' }
os >> _dup2: positional kw: kwargs [
	"os.dup2(fd, fd2, inheritable=True)."

	| source target inheritable |
	positional @env0:size @env0:> 3 ifTrue: [
		^ TypeError ___signal___: ('dup2() takes at most 3 arguments ('
			@env0:, (positional @env0:size @env0:+ (kwargs == nil ifTrue: [0] ifFalse: [kwargs @env0:size])) @env0:printString
			@env0:, ' given)')].
	source := self ___requiredArgument: 'fd' at: 1 in: positional kw: kwargs for: 'dup2'.
	target := self ___requiredArgument: 'fd2' at: 2 in: positional kw: kwargs for: 'dup2'.
	inheritable := positional @env0:size @env0:> 2
		ifTrue: [positional @env0:at: 3]
		ifFalse: [kwargs == nil
			ifTrue: [true]
			ifFalse: [kwargs @env0:at: 'inheritable' ifAbsent: [true]]].
	kwargs == nil ifFalse: [
		kwargs @env0:keysDo: [:name |
			(#('fd' 'fd2' 'inheritable') @env0:includes: name @env0:asString) ifFalse: [
				^ TypeError ___signal___: ('dup2() got an unexpected keyword argument '''
					@env0:, name @env0:asString @env0:, '''')]]].
	^ self dup2: source _: target _: inheritable

]

{ #category : 'Grail-File Descriptors' }
os >> _eventfd_read: positional kw: kwargs [
	"os.eventfd_read(fd) -- take the counter's value, waiting while it is 0 as
	a read of an empty pipe waits."

	| args fd value |
	args := self ___arguments___: #('fd') defaults: #(#())
		positional: positional kw: kwargs for: 'eventfd_read'.
	fd := self ___fd: (args @env0:at: 1).
	value := CByteArray @env0:gcMalloc: 8.
	self ___awaitPipe___: fd for: 1.
	self ___libc: #eventfd_read with: { fd. value }.
	^ value @env0:uint64At: 0

]

{ #category : 'Grail-File Descriptors' }
os >> _eventfd_write: positional kw: kwargs [
	"os.eventfd_write(fd, value) -- add value to the counter."

	| args fd value |
	args := self ___arguments___: #('fd' 'value') defaults: #(#() #())
		positional: positional kw: kwargs for: 'eventfd_write'.
	fd := self ___asCInt: (args @env0:at: 1).
	value := self ___unsigned___: (args @env0:at: 2) bits: 64.
	fd := self ___fd: fd.
	self ___awaitPipe___: fd for: 4.
	self ___libc: #eventfd_write with: { fd. value }.
	^ None

]

{ #category : 'Grail-File Descriptors' }
os >> _eventfd: positional kw: kwargs [
	"os.eventfd(initval, flags=EFD_CLOEXEC) -- a descriptor that holds a
	counter, for one thread or process to wake another."

	| args value flags |
	args := self ___arguments___: #('initval' 'flags') defaults: { #(). { 524288 } }
		positional: positional kw: kwargs for: 'eventfd'.
	value := self ___unsigned___: (args @env0:at: 1) bits: 32.
	flags := self ___asCInt: (args @env0:at: 2).
	^ self ___newDescriptor___: (self ___libc: #eventfd with: { value. flags }) isPipe: true

]

{ #category : 'Grail-Process Management' }
os >> _exit: n [
	"os._exit(n) -- end the process now, with status n: no atexit handlers, no
	finally blocks, and no commit.  libc's _exit(2), as CPython's.  In a gem
	that ends the session, whose uncommitted work is lost as an exiting
	process's unflushed buffers are.

	logfire wraps it at import time (atexit does not run in a forked child), so
	its absence made logfire's config module unimportable."

	| status |
	status := self ___asCInt: n.
	(CCallout @env0:library: (CLibrary @env0:named: self @env0:class ___libcName)
		name: '_exit' result: #void args: #(#'int32'))
			@env0:callWith: { status }.
	^ None

]

{ #category : 'Grail-File Descriptors' }
os >> _fchdir: positional kw: kwargs [
	"os.fchdir(fd) -- make the directory fd is open on the current one."

	| args |
	args := self ___arguments___: #('fd') defaults: #(#())
		positional: positional kw: kwargs for: 'fchdir'.
	self ___libc: #fchdir
		with: { self ___fd: (self ___fileDescriptorOf___: (args @env0:at: 1)) }.
	^ None

]

{ #category : 'Grail-File Descriptors' }
os >> _fchmod: positional kw: kwargs [
	"os.fchmod(fd, mode)."

	| args fd mode |
	args := self ___arguments___: #('fd' 'mode') defaults: #(#() #())
		positional: positional kw: kwargs for: 'fchmod'.
	fd := self ___asCInt: (args @env0:at: 1).
	mode := self ___mode___: (args @env0:at: 2).
	self ___libc: #fchmod with: { self ___fd: fd. mode }.
	^ None

]

{ #category : 'Grail-File Descriptors' }
os >> _fchown: positional kw: kwargs [
	"os.fchown(fd, uid, gid)."

	| args fd ids |
	args := self ___arguments___: #('fd' 'uid' 'gid') defaults: #(#() #() #())
		positional: positional kw: kwargs for: 'fchown'.
	fd := self ___asCInt: (args @env0:at: 1).
	ids := {
		self ___ownerId___: (args @env0:at: 2) named: 'uid'.
		self ___ownerId___: (args @env0:at: 3) named: 'gid' }.
	self ___libc: #fchown with: { self ___fd: fd } @env0:, ids.
	^ None

]

{ #category : 'Grail-File Descriptors' }
os >> _fcopyfile: inFd _: outFd _: flags [
	"posix._fcopyfile(in_fd, out_fd, flags) -- macOS's fcopyfile(3), which copies
	what flags names from one open file to another.  shutil.copyfile uses it."

	self ___libc: #fcopyfile
		with: { self ___asCInt: inFd. self ___asCInt: outFd. nil. self ___asCInt: flags }.
	^ None

]

{ #category : 'Grail-File Descriptors' }
os >> _fdatasync: positional kw: kwargs [
	"os.fdatasync(fd) -- write a file's data to its device, and only as much
	of its metadata as reading it back needs."

	| args  |
	args := self ___arguments___: #('fd') defaults: #(#())
		positional: positional kw: kwargs for: 'fdatasync'.
	self ___libc: #fdatasync
		with: { self ___fd: (self ___fileDescriptorOf___: (args @env0:at: 1)) }.
	^ None

]

{ #category : 'Grail-File Descriptors' }
os >> _fdopen: positional kw: kwargs [

	"os.fdopen(fd, mode='r', buffering=-1, encoding=None, *args, **kwargs) --
	CPython's Lib/os.py: a non-int descriptor is a TypeError, and everything
	else is open()'s, which takes a descriptor as its file argument."

	| descriptor |

	descriptor := self ___requiredArgument: 'fd' at: 1 in: positional kw: kwargs for: 'fdopen'.
	(descriptor @env0:isKindOf: Integer) ifFalse: [
		^ TypeError ___signal___:
			'invalid fd type (' @env0:, (self ___reprOfTypeOf___: descriptor)
				@env0:, ', expected integer)'].
	^ (builtins @env0:___instance___) _open: positional kw: kwargs

]

{ #category : 'Grail-Queries' }
os >> _get_exports_list: aModule [
	"CPython's os._get_exports_list(module): the module's ``__all__'' when it
	has one, otherwise every public name in it.

	    def _get_exports_list(module):
	        try:    return list(module.__all__)
	        except AttributeError:
	            return [n for n in dir(module) if n[0] != '_']

	Obscure, but load-bearing: CPython's socket.py calls it at import time
	(``__all__.extend(os._get_exports_list(_socket))'') to republish the
	primitive layer's names, so socket.py cannot even be imported without it."

	| all out |
	"AttributeError here is Python's, not a Smalltalk Error, so it must be
	named explicitly -- ``on: Error'' does not catch it and the miss escapes
	as the very AttributeError this is meant to absorb."
	all := [aModule ___pyAttrLoad___: #'__all__']
		@env0:on: AttributeError do: [:e | e @env0:return: nil].
	all @env0:notNil ifTrue: [^ all].
	out := OrderedCollection @env0:new.
	(aModule @env0:keys) @env0:do: [:k | | s |
		s := k @env0:asString.
		(s @env0:isEmpty @env0:or: [(s @env0:at: 1) @env0:== $_]) ifFalse: [
			out @env0:add: s]].
	^ out @env0:asArray

]

{ #category : 'Grail-Process Management' }
os >> _getpgid: positional kw: kwargs [
	^ self getpgid: (self ___onlyArgument___: 'pid' in: positional kw: kwargs for: 'getpgid')

]

{ #category : 'Grail-Process Management' }
os >> _getpriority: positional kw: kwargs [
	"os.getpriority(which, who) -- the scheduling priority of a process, a
	group or a user."

	| args |
	args := self ___arguments___: #('which' 'who') defaults: #(#() #())
		positional: positional kw: kwargs for: 'getpriority'.
	^ self ___libcAnswer: #getpriority with: {
		self ___asCInt: (args @env0:at: 1).
		(self ___asCInt: (args @env0:at: 2)) @env0:bitAnd: 16rFFFFFFFF }

]

{ #category : 'Grail-File Descriptors' }
os >> _getrandom: positional kw: kwargs [
	"os.getrandom(size, flags=0) -- size random bytes at most from the kernel."

	| args size flags buffer got |
	args := self ___arguments___: #('size' 'flags') defaults: { #(). { 0 } }
		positional: positional kw: kwargs for: 'getrandom'.
	size := self ___size___: (args @env0:at: 1).
	flags := self ___asCInt: (args @env0:at: 2).
	size @env0:< 0 ifTrue: [^ self ___signalErrno: 22].
	buffer := CByteArray @env0:gcMalloc: (size @env0:max: 1).
	got := self ___libc: #getrandom with: { buffer. size. flags @env0:bitAnd: 16rFFFFFFFF }.
	got @env0:= 0 ifTrue: [^ ByteArray @env0:new].
	^ buffer @env0:byteArrayFrom: 0 numBytes: got

]

{ #category : 'Grail-File Descriptors' }
os >> _getxattr: positional kw: kwargs [
	"os.getxattr(path, attribute, *, follow_symlinks=True) -- the value of an
	extended attribute.  path may be a descriptor."

	| args  |
	args := self ___arguments___: #('path' 'attribute' 'follow_symlinks') defaults: { #(). #(). { true. true } }
		positional: positional kw: kwargs for: 'getxattr'.
	^ self ___xattrBytes___: #getxattr path: (args @env0:at: 1)
		follow: (args @env0:at: 3) ___isTruthy___
		with: { self ___xattrName___: (args @env0:at: 2) for: 'getxattr' }
		sizes: #(128 65536)

]

{ #category : 'Grail-File and Directory Operations' }
os >> _lchflags: positional kw: kwargs [
	"os.lchflags(path, flags) -- chflags of a symbolic link itself.  macOS's
	only, as chflags is."

	| args |
	args := self ___arguments___: #('path' 'flags') defaults: #(#() #())
		positional: positional kw: kwargs for: 'lchflags'.
	^ self ___libc: #lchflags path: (args @env0:at: 1)
		with: { (args @env0:at: 2) ___asIndex___ @env0:bitAnd: 16rFFFFFFFF }
		for: 'lchflags'

]

{ #category : 'Grail-File and Directory Operations' }
os >> _lchmod: positional kw: kwargs [
	"os.lchmod(path, mode) -- chmod of a symbolic link itself.  macOS's only,
	as chflags is."

	| args |
	args := self ___arguments___: #('path' 'mode') defaults: #(#() #())
		positional: positional kw: kwargs for: 'lchmod'.
	^ self ___libc: #lchmod path: (args @env0:at: 1)
		with: { self ___mode___: (args @env0:at: 2) } for: 'lchmod'

]

{ #category : 'Grail-File and Directory Operations' }
os >> _lchown: positional kw: kwargs [
	"os.lchown(path, uid, gid) -- chown of a symbolic link itself."

	| args |
	args := self ___arguments___: #('path' 'uid' 'gid') defaults: #(#() #() #())
		positional: positional kw: kwargs for: 'lchown'.
	^ self ___libc: #lchown path: (args @env0:at: 1)
		with: {
			self ___ownerId___: (args @env0:at: 2) named: 'uid'.
			self ___ownerId___: (args @env0:at: 3) named: 'gid' }
		for: 'lchown'

]

{ #category : 'Grail-File and Directory Operations' }
os >> _link: positional kw: kwargs [
	"os.link(src, dst, *, src_dir_fd=None, dst_dir_fd=None,
	follow_symlinks=True) -- another name for the file src.  linkat(2) both
	ways, as CPython calls it: plain link(2) follows a symbolic link on macOS
	and not on Linux (bpo-41355)."

	| args src dst srcFd dstFd |
	args := self
		___arguments___: #('src' 'dst' 'src_dir_fd' 'dst_dir_fd' 'follow_symlinks')
		defaults: { #(). #(). { None. true }. { None. true }. { true. true } }
		positional: positional kw: kwargs for: 'link'.
	src := self ___fsPathChecked___: (args @env0:at: 1) for: 'link' arg: 'src'.
	dst := self ___fsPathChecked___: (args @env0:at: 2) for: 'link' arg: 'dst'.
	srcFd := self ___dirFdOrCwd___: (args @env0:at: 3).
	dstFd := self ___dirFdOrCwd___: (args @env0:at: 4).
	self ___libc: #linkat
		with: { srcFd. self ___cPathFor: src. dstFd. self ___cPathFor: dst.
			(args @env0:at: 5) ___isTruthy___
				ifTrue: [self @env0:class ___atSymlinkFollow___] ifFalse: [0] }
		ifFail: [:errno | ^ self ___signalErrno: errno filename: src filename2: dst].
	^ None

]

{ #category : 'Grail-File and Directory Operations' }
os >> _listdir: positional kw: kwargs [
	"os.listdir([path]) — list directory contents. 0-arg uses cwd."

	| actualPath named dirContents result |
	actualPath := (positional @env0:size @env0:>= 1) ifTrue: [positional @env0:at: 1] ifFalse: [None].
	"None is the current directory, as an omitted path is.  '.' names it, as
	in CPython, for its own path may be longer than the system takes (#3695).
	An error then names no file."
	named := actualPath ~~ None.
	(named and: [self ___isDescriptorArgument___: actualPath]) ifTrue: [
		result := list ___new___.
		(self ___entriesOfDirectory___: actualPath) @env0:do: [:each |
			result append: (self fsdecode: (bytes @env0:withAll: (each @env0:at: 1)))].
		^ result].
	named ifFalse: [actualPath := '.'].
	"listdir: routes its 1-arg fast path through here, so this one
	coercion covers both spellings."
	actualPath := self
		___fsPathChecked___: actualPath
		for: 'listdir'
		arg: 'path'
		accepting: self @env0:class ___pathOrNoneKinds.
	"The primitive lists the current directory for an empty path."
	actualPath @env0:isEmpty ifTrue: [^ self ___signalErrno: 2 filename: actualPath].
	"GsFile>>contentsOfDirectory: expands a PATTERN; it does not open a
	directory, so it answers something plausible for two paths CPython
	refuses outright, and neither answer looked like an error:

	  * a MISSING path -> an empty Array, so ``os.listdir('/nope')'' answered
	    [] where CPython raises FileNotFoundError.  os.walk inherits this
	    directly -- a walk of a missing tree yielded one empty triple instead
	    of nothing, and never called its onerror.
	  * a path that is a FILE -> an Array holding that file, so
	    ``os.listdir('a.txt')'' answered ['a.txt'] where CPython raises
	    NotADirectoryError.  That one is the more dangerous of the two: a
	    recursive walker reads it as a directory containing itself.

	So the check is on the path, before listing.  Its errors are raised as
	___statOrSignal___:isLstat: raises them; that method had to learn the same
	lesson about this API answering a non-error on failure.

	NOT a complete errno mapping: an unreadable directory still answers an
	empty listing rather than PermissionError, because the pattern expansion
	does not distinguish it.  That is unchanged behaviour, not new."
	dirContents := GsFile
		@env0:_contentsOfServerDirectory: (self ___primPath___: actualPath)
		expandPath: false
		utf8Results: false.
	"The primitive answers an Array of BARE NAMES on success and the real
	ERRNO on failure -- both of which the public contentsOfDirectory:onClient:
	throws away.  That wrapper expands the path as a shell PATTERN, so it
	answered a plausible non-error for two paths CPython refuses: [] for a
	missing one and [that file] for a file, the second being the dangerous one
	since a recursive walker reads it as a directory containing itself.  It
	also expanded ``$'', hiding any file whose name contains one.

	Going to the primitive answers all of that at once: real errnos (including
	EACCES, which the wrapper could not distinguish at all), names that survive
	a ``$'', and no per-entry path stripping to undo."
	(dirContents @env0:isKindOf: SmallInteger) ifTrue: [
		^ named
			ifTrue: [self ___signalErrno: dirContents filename: actualPath]
			ifFalse: [self ___signalErrno: dirContents]].
	(dirContents @env0:isKindOf: Array) ifFalse: [
		^ OSError ___signal___: (self @env0:class ___listingFailedMessage: actualPath)].
	result := list ___new___.
	"The names arrive BARE from the primitive -- the public wrapper answered
	full paths, and the basename stripping that undid them is gone with it.

	They arrive as the RAW BYTES of the on-disk name, one byte per Character
	(utf8Results: false), so they are decoded here as CPython decodes them:
	a bytes path lists bytes, a str path lists str decoded from UTF-8 with
	surrogateescape.  Answering the raw String as a str listed every
	non-ASCII name as mojibake -- 'Gr\xfc' came back as 'Gr\xc3\xbc' -- which
	no other os function could find (test_unicode_file_functions'
	test_listdir)."
	dirContents @env0:do: [:each |
		"CPython never reports the '.' / '..' entries; GsFile does.
		Leaving them in sends naive recursive walkers (shutil.rmtree,
		copytree) into 'dir/././…' infinite recursion."
		((each @env0:= '.') @env0:or: [each @env0:= '..']) ifFalse: [
			| raw |
			raw := bytes @env0:withAll: each @env0:asByteArray.
			result append: ((actualPath isKindOf: ByteArray)
				ifTrue: [raw]
				ifFalse: [raw decode: 'utf-8' _: 'surrogateescape'])
		]
	].
	^ result

]

{ #category : 'Grail-File Descriptors' }
os >> _listxattr: positional kw: kwargs [
	"os.listxattr(path=None, *, follow_symlinks=True) -- the names of the
	extended attributes of path, which may be a descriptor; None is the current
	directory."

	| args path names start |
	args := self ___arguments___: #('path' 'follow_symlinks') defaults: { { None }. { true. true } }
		positional: positional kw: kwargs for: 'listxattr'.
	path := args @env0:at: 1.
	path == None ifTrue: [path := '.'].
	names := self ___xattrBytes___: #listxattr path: path
		follow: (args @env0:at: 2) ___isTruthy___ with: #() sizes: #(256 65536).
	args := list ___new___.
	start := 1.
	1 @env0:to: names @env0:size do: [:i |
		(names @env0:at: i) @env0:= 0 ifTrue: [
			args append: (self fsdecode: (names @env0:copyFrom: start to: i @env0:- 1)).
			start := i @env0:+ 1]].
	^ args

]

{ #category : 'Grail-Filesystem' }
os >> _lstat: positional kw: kwargs [
	"os.lstat(path, *, dir_fd=None)."

	| args dirFd |
	args := self ___arguments___: #('path' 'dir_fd') defaults: { #(). { None. true } }
		positional: positional kw: kwargs for: 'lstat'.
	dirFd := self ___dirFd___: (args @env0:at: 2).
	dirFd == nil ifTrue: [^ self lstat: (args @env0:at: 1)].
	^ self ___statOfPath___: (self ___fsPathChecked___: (args @env0:at: 1) for: 'lstat' arg: 'path')
		in: dirFd follow: false for: 'lstat'

]

{ #category : 'Grail-File and Directory Operations' }
os >> _makedirs: positional kw: kwargs [
	"os.makedirs(name, mode=0o777, exist_ok=False), for a call that passes any
	argument by keyword.  CPython's zipfile extracts with
	``os.makedirs(upperdirs, exist_ok=True)'', and without this form that call
	matched no selector and raised TypeError before a single member was written.

	It reaches makedirs: and changes nothing about what that does.  makedirs:
	creates only the missing components and never raises when the directory is
	already there -- so exist_ok=True is exactly its behaviour, and
	exist_ok=False does NOT raise FileExistsError as CPython would.  That gap
	belongs to makedirs: itself (both spellings share it), and is recorded in
	docs/Issues.md rather than changed here.  mode is accepted and, as by
	makedirs:, not applied."

	^ self makedirs:
		(self ___requiredArgument: 'name' at: 1 in: positional kw: kwargs for: 'makedirs')

]

{ #category : 'Grail-File Descriptors' }
os >> _memfd_create: positional kw: kwargs [
	"os.memfd_create(name, flags=MFD_CLOEXEC) -- a file that lives in memory."

	| args name flags |
	args := self ___arguments___: #('name' 'flags') defaults: { #(). { 1 } }
		positional: positional kw: kwargs for: 'memfd_create'.
	name := self fsencode: (args @env0:at: 1).
	(name @env0:includes: 0) ifTrue: [^ ValueError ___signal___: 'embedded null byte'].
	flags := self ___unsigned___: (args @env0:at: 2) bits: 32.
	^ self
		___newDescriptor___: (self ___libc: #memfd_create
			with: { CByteArray @env0:withAll: name nullTerminate: true. flags })
		isPipe: false

]

{ #category : 'Grail-File and Directory Operations' }
os >> _mkdir: positional kw: kwargs [
	"os.mkdir(path, mode=0o777, *, dir_fd=None)."

	| args dirFd path |
	args := self ___arguments___: #('path' 'mode' 'dir_fd')
		defaults: { #(). #(8r777). { None. true } }
		positional: positional kw: kwargs for: 'mkdir'.
	dirFd := self ___dirFd___: (args @env0:at: 3).
	dirFd == nil ifTrue: [^ self mkdir: (args @env0:at: 1) _: (args @env0:at: 2)].
	path := self ___fsPathChecked___: (args @env0:at: 1) for: 'mkdir' arg: 'path'.
	self ___libc: #mkdirat
		with: { dirFd. self ___cPathFor: path. self ___mode___: (args @env0:at: 2) }
		ifFail: [:errno | ^ self ___signalErrno: errno filename: path].
	^ None

]

{ #category : 'Grail-File and Directory Operations' }
os >> _mkfifo: positional kw: kwargs [
	"os.mkfifo(path, mode=0o666, *, dir_fd=None).  Its OSError names no file,
	in CPython either."

	| args path mode dirFd |
	args := self ___arguments___: #('path' 'mode' 'dir_fd')
		defaults: { #(). #(8r666). { None. true } }
		positional: positional kw: kwargs for: 'mkfifo'.
	path := self ___fsPathChecked___: (args @env0:at: 1) for: 'mkfifo' arg: 'path'.
	mode := self ___mode___: (args @env0:at: 2).
	dirFd := self ___dirFd___: (args @env0:at: 3).
	dirFd == nil
		ifTrue: [self ___libc: #mkfifo with: { self ___cPathFor: path. mode }]
		ifFalse: [
			self ___has___: #mkfifoat for: 'mkfifo'.
			self ___libc: #mkfifoat with: { dirFd. self ___cPathFor: path. mode }].
	^ None

]

{ #category : 'Grail-File and Directory Operations' }
os >> _mknod: positional kw: kwargs [
	"os.mknod(path, mode=0o600, device=0, *, dir_fd=None).  Its OSError names
	no file, in CPython either."

	| args path mode device dirFd |
	args := self ___arguments___: #('path' 'mode' 'device' 'dir_fd')
		defaults: { #(). #(8r600). #(0). { None. true } }
		positional: positional kw: kwargs for: 'mknod'.
	path := self ___fsPathChecked___: (args @env0:at: 1) for: 'mknod' arg: 'path'.
	mode := self ___mode___: (args @env0:at: 2).
	device := self ___device___: (args @env0:at: 3).
	(device @env0:< 0 and: [self @env0:class ___isDarwin @env0:not])
		ifTrue: [device := device @env0:bitAnd: 16rFFFFFFFFFFFFFFFF].
	dirFd := self ___dirFd___: (args @env0:at: 4).
	dirFd == nil
		ifTrue: [self ___libc: #mknod with: { self ___cPathFor: path. mode. device }]
		ifFalse: [
			self ___has___: #mknodat for: 'mknod'.
			self ___libc: #mknodat with: { dirFd. self ___cPathFor: path. mode. device }].
	^ None

]

{ #category : 'Grail-File Descriptors' }
os >> _open: positional kw: kwargs [
	"os.open(path, flags, mode=0o777, *, dir_fd=None) -- open(2), answering the
	new descriptor.  The flags are this platform's own (see ___openFlags), and
	libc sees the path exactly as given: none of the ``$'' expansion the GsFile
	primitives apply."

	| path flags mode fd dirFd |
	path := self ___requiredArgument: 'path' at: 1 in: positional kw: kwargs for: 'open'.
	flags := self ___requiredArgument: 'flags' at: 2 in: positional kw: kwargs for: 'open'.
	mode := positional @env0:size @env0:>= 3
		ifTrue: [positional @env0:at: 3]
		ifFalse: [(kwargs isNil) ifTrue: [8r777] ifFalse: [kwargs @env0:at: 'mode' ifAbsent: [8r777]]].
	dirFd := kwargs isNil ifFalse: [self ___dirFd___: (kwargs @env0:at: 'dir_fd' ifAbsent: [None])].
	flags := self ___asCInt: flags.
	mode := self ___asCInt: mode.
	"Close-on-exec whatever the caller asked, as CPython's os.open makes every
	descriptor (PEP 446): os.get_inheritable answers False for it, and
	os.set_inheritable(fd, True) is how a caller hands one to a child."
	flags := flags @env0:bitOr: (self @env0:class ___openFlags @env0:at: #O_CLOEXEC).
	path := self ___pathOfType___: path for: 'open' arg: 'path' accepting: self @env0:class ___pathKinds.
	"This refuses one with a NUL in it."
	self ___cPathFor: path.
	(self ___waitsToOpen___: path in: dirFd flags: flags) ifTrue: [
		^ self ___openNamedPipe___: path in: dirFd flags: flags mode: mode].
	fd := self ___open___: (self ___cPathFor: path) in: dirFd flags: flags mode: mode
		ifFail: [:errno | ^ self ___signalErrno: errno filename: path].
	self @env0:class ___openFds @env0:add: fd.
	^ fd

]

{ #category : 'Grail-System Configuration' }
os >> _pathconf: positional kw: kwargs [
	^ self
		pathconf: (self ___requiredArgument: 'path' at: 1 in: positional kw: kwargs for: 'pathconf')
		_: (self ___requiredArgument: 'name' at: 2 in: positional kw: kwargs for: 'pathconf')

]

{ #category : 'Grail-File Descriptors' }
os >> _pidfd_open: positional kw: kwargs [
	"os.pidfd_open(pid, flags=0) -- a descriptor that stands for a process.
	The C library has had a function for it only since 2.36, so this is the
	system call itself, 434 on every architecture."

	| args pid flags |
	args := self ___arguments___: #('pid' 'flags') defaults: { #(). { 0 } }
		positional: positional kw: kwargs for: 'pidfd_open'.
	pid := self ___asCInt: (args @env0:at: 1).
	flags := self ___unsigned___: (args @env0:at: 2) bits: 32.
	^ self
		___newDescriptor___: (self ___libc: #syscall with: { 434. pid. flags })
		isPipe: false

]

{ #category : 'Grail-Process Management' }
os >> _posix_spawn: positional kw: kwargs [
	"os.posix_spawn(path, argv, env, /, *, file_actions=(), setpgroup=None,
	resetids=False, setsid=False, setsigmask=(), setsigdef=(), scheduler=None)
	-- start the program path and answer its process id."

	^ self ___posixSpawn___: 'posix_spawn' positional: positional kw: kwargs

]

{ #category : 'Grail-Process Management' }
os >> _posix_spawnp: positional kw: kwargs [
	"os.posix_spawnp: posix_spawn, looking for path along $PATH."

	^ self ___posixSpawn___: 'posix_spawnp' positional: positional kw: kwargs

]

{ #category : 'Grail-Filesystem' }
os >> _readlink: positional kw: kwargs [
	"os.readlink(path, *, dir_fd=None)."

	| args |
	args := self ___arguments___: #('path' 'dir_fd') defaults: { #(). { None. true } }
		positional: positional kw: kwargs for: 'readlink'.
	^ self ___readlink___: (args @env0:at: 1) in: (self ___dirFdOrCwd___: (args @env0:at: 2))

]

{ #category : 'Grail-File and Directory Operations' }
os >> _remove: positional kw: kwargs [
	"os.remove(path, *, dir_fd=None)."

	^ self ___unlink___: positional kw: kwargs for: #remove

]

{ #category : 'Grail-File Descriptors' }
os >> _removexattr: positional kw: kwargs [
	"os.removexattr(path, attribute, *, follow_symlinks=True)."

	| args  |
	args := self ___arguments___: #('path' 'attribute' 'follow_symlinks') defaults: { #(). #(). { true. true } }
		positional: positional kw: kwargs for: 'removexattr'.
	self ___xattr___: #removexattr path: (args @env0:at: 1)
		follow: (args @env0:at: 3) ___isTruthy___
		with: { self ___xattrName___: (args @env0:at: 2) for: 'removexattr' }
		ifFail: [:errno | false].
	^ None

]

{ #category : 'Grail-File and Directory Operations' }
os >> _rename: positional kw: kwargs [
	"os.rename(src, dst, *, src_dir_fd=None, dst_dir_fd=None)."

	^ self ___rename___: positional kw: kwargs for: 'rename'

]

{ #category : 'Grail-File and Directory Operations' }
os >> _replace: positional kw: kwargs [
	"os.replace(src, dst, *, src_dir_fd=None, dst_dir_fd=None)."

	^ self ___rename___: positional kw: kwargs for: 'replace'

]

{ #category : 'Grail-File and Directory Operations' }
os >> _rmdir: positional kw: kwargs [
	"os.rmdir(path, *, dir_fd=None)."

	^ self ___unlink___: positional kw: kwargs for: #rmdir

]

{ #category : 'Grail-File and Directory Operations' }
os >> _scandir: positional kw: kwargs [
	"os.scandir(path='.') -- an iterator of DirEntry, one per directory entry,
	each holding the inode and the type the listing gave.

	The entries are read EAGERLY here rather than block by block as CPython's
	does.  What that costs is memory on a very large directory; what it does
	NOT cost is the interface, which is why this still answers an iterator
	object rather than a list -- ``with os.scandir(p) as it:'' is the spelling
	CPython's own library uses."

	| target entries dirFd fd cls |
	target := self ___walkArgAt___: positional at: 1 kw: kwargs name: 'path' default: None.
	target == None ifTrue: [target := '.'].
	entries := OrderedCollection @env0:new.
	cls := self @env0:class.
	(self ___isDescriptorArgument___: target) ifTrue: [
		"The entries look themselves up in that directory (os_DirEntry)."
		dirFd := self ___fileDescriptorArgument___: target.
		(self ___entriesOfDirectory___: dirFd) @env0:do: [:each |
			entries @env0:addLast: (os_DirEntry
				@env0:name: (self fsdecode: (bytes @env0:withAll: (each @env0:at: 1)))
				in: dirFd inode: (each @env0:at: 2) type: (each @env0:at: 3))].
		^ os_ScandirIterator @env0:onEntries: entries].
	target := self
		___fsPathChecked___: target
		for: 'scandir'
		arg: 'path'
		accepting: cls ___pathOrNoneKinds.
	(cls ___fdCallouts @env0:at: #fdopendir otherwise: nil) == nil ifTrue: [
		"An Intel Mac.  Its entries ask lstat for what they are."
		(self listdir: target) @env0:do: [:name |
			entries @env0:addLast: (os_DirEntry
				@env0:name: name path: ((os_path instance) join: target _: name)
				inode: nil type: 0)].
		^ os_ScandirIterator @env0:onEntries: entries].
	"O_NONBLOCK, as opendir(3) has it: a named pipe is refused, not waited on."
	fd := self ___open___: (self ___cPathFor: target) in: nil
		flags: ((cls ___openFlags @env0:at: #O_CLOEXEC)
			@env0:bitOr: ((cls ___openFlags @env0:at: #O_DIRECTORY)
			@env0:bitOr: self ___nonblockFlag___))
		mode: 0
		ifFail: [:errno | ^ self ___signalErrno: errno filename: target].
	cls ___openFds @env0:add: fd.
	[
		(self ___entriesOfDirectory___: fd) @env0:do: [:each | | name |
			name := bytes @env0:withAll: (each @env0:at: 1).
			(target isKindOf: ByteArray) ifFalse: [name := self fsdecode: name].
			entries @env0:addLast: (os_DirEntry
				@env0:name: name path: ((os_path instance) join: target _: name)
				inode: (each @env0:at: 2) type: (each @env0:at: 3))]
	] @env0:ensure: [self close: fd].
	^ os_ScandirIterator @env0:onEntries: entries

]

{ #category : 'Grail-Process Management' }
os >> _sched_get_priority_max: positional kw: kwargs [
	"os.sched_get_priority_max(policy) -- the highest priority policy has."

	| args |
	args := self ___arguments___: #('policy') defaults: #(#())
		positional: positional kw: kwargs for: 'sched_get_priority_max'.
	^ self ___libcAnswer: #sched_get_priority_max with: { self ___asCInt: (args @env0:at: 1) }

]

{ #category : 'Grail-Process Management' }
os >> _sched_get_priority_min: positional kw: kwargs [
	"os.sched_get_priority_min(policy) -- the lowest priority policy has."

	| args |
	args := self ___arguments___: #('policy') defaults: #(#())
		positional: positional kw: kwargs for: 'sched_get_priority_min'.
	^ self ___libcAnswer: #sched_get_priority_min with: { self ___asCInt: (args @env0:at: 1) }

]

{ #category : 'Grail-File Descriptors' }
os >> _sendfile: positional kw: kwargs [
	"os.sendfile(out_fd, in_fd, offset, count) -- copy count bytes at most from
	a file to a socket inside the kernel.  offset is None, on Linux, for the
	file's own position.  macOS's takes headers and trailers, sequences of
	buffers to send before and after, and flags.

	A socket of Grail's is never in blocking mode underneath, so one whose
	buffer is full raises BlockingIOError here, where CPython's waits when it is
	a blocking socket.  socket.sendfile waits for it either way."

	| darwin args out in offset count |
	darwin := self @env0:class ___isDarwin.
	args := self
		___arguments___: (darwin
			ifTrue: [#('out_fd' 'in_fd' 'offset' 'count' 'headers' 'trailers' 'flags')]
			ifFalse: [#('out_fd' 'in_fd' 'offset' 'count')])
		defaults: (darwin
			ifTrue: [{ #(). #(). #(). #(). { #() }. { #() }. { 0 } }]
			ifFalse: [#(#() #() #() #())])
		positional: positional kw: kwargs for: 'sendfile'.
	out := self ___asCInt: (args @env0:at: 1).
	in := self ___asCInt: (args @env0:at: 2).
	offset := args @env0:at: 3.
	darwin ifTrue: [
		offset := self ___offset___: offset.
		count := self ___offset___: (args @env0:at: 4).
		^ self ___sendfile___: in to: out from: offset count: count
			headers: (self ___sendfileParts___: (args @env0:at: 5) named: 'headers')
			trailers: (self ___sendfileParts___: (args @env0:at: 6) named: 'trailers')
			flags: (self ___asCInt: (args @env0:at: 7))].
	count := self ___size___: (args @env0:at: 4).
	offset := self ___offsetPointer___: offset.
	out := self ___fd: out.
	in := self ___fd: in.
	self ___awaitPipe___: out for: 4.
	"A negative count is a huge size_t in C."
	^ self ___libc: #sendfile
		with: { out. in. offset. count @env0:bitAnd: 16rFFFFFFFFFFFFFFFF }

]

{ #category : 'Grail-File Descriptors' }
os >> _setxattr: positional kw: kwargs [
	"os.setxattr(path, attribute, value, flags=0, *, follow_symlinks=True)."

	| args name value |
	args := self ___arguments___: #('path' 'attribute' 'value' 'flags' 'follow_symlinks') defaults: { #(). #(). #(). { 0 }. { true. true } }
		positional: positional kw: kwargs for: 'setxattr'.
	name := self ___xattrName___: (args @env0:at: 2) for: 'setxattr'.
	value := ByteArray ___bytesOfBuffer___: (args @env0:at: 3).
	self ___xattr___: #setxattr path: (args @env0:at: 1)
		follow: (args @env0:at: 5) ___isTruthy___
		with: {
			name.
			CByteArray @env0:withAll: value nullTerminate: true.
			value @env0:size.
			self ___asCInt: (args @env0:at: 4) }
		ifFail: [:errno | false].
	^ None

]

{ #category : 'Grail-File Descriptors' }
os >> _splice: positional kw: kwargs [
	"os.splice(src, dst, count, offset_src=None, offset_dst=None, flags=0) --
	move count bytes at most between a pipe and another descriptor."

	| args source target count from to flags |
	args := self ___arguments___: #('src' 'dst' 'count' 'offset_src' 'offset_dst' 'flags') defaults: { #(). #(). #(). { None }. { None }. { 0 } }
		positional: positional kw: kwargs for: 'splice'.
	source := self ___asCInt: (args @env0:at: 1).
	target := self ___asCInt: (args @env0:at: 2).
	count := self ___copyCount___: (args @env0:at: 3).
	flags := self ___unsigned___: (args @env0:at: 6) bits: 32.
	from := self ___offsetPointer___: (args @env0:at: 4).
	to := self ___offsetPointer___: (args @env0:at: 5).
	source := self ___fd: source.
	target := self ___fd: target.
	"SPLICE_F_NONBLOCK is 2."
	(flags @env0:bitAnd: 2) @env0:= 0 ifTrue: [
		self ___awaitPipe___: source for: 1.
		self ___awaitPipe___: target for: 4].
	^ self ___libc: #splice with: { source. from. target. to. count. flags }

]

{ #category : 'Grail-Filesystem' }
os >> _stat: positional kw: kwargs [
	"os.stat(path, *, dir_fd=None, follow_symlinks=True), for a call that passes
	a keyword.  follow_symlinks=False IS lstat, as CPython defines it, and path
	may be a descriptor, which takes neither."

	| args path dirFd follow |
	args := self ___arguments___: #('path' 'dir_fd' 'follow_symlinks')
		defaults: { #(). { None. true }. { true. true } }
		positional: positional kw: kwargs for: 'stat'.
	path := args @env0:at: 1.
	dirFd := self ___dirFd___: (args @env0:at: 2).
	follow := (args @env0:at: 3) ___isTruthy___.
	(follow and: [dirFd == nil]) ifTrue: [^ self stat: path].
	(self ___isDescriptorArgument___: path) ifTrue: [
		dirFd == nil ifFalse: [
			^ ValueError ___signal___: 'stat: can''t specify dir_fd without matching path'].
		^ ValueError ___signal___: 'stat: cannot use fd and follow_symlinks together'].
	path := self ___fsPathChecked___: path for: 'stat' arg: 'path'
		accepting: self @env0:class ___pathOrDescriptorKinds.
	dirFd == nil ifTrue: [^ self ___statOfPath___: path isLstat: true].
	^ self ___statOfPath___: path in: dirFd follow: follow for: 'stat'

]

{ #category : 'Grail-File and Directory Operations' }
os >> _statvfs: positional kw: kwargs [
	"os.statvfs(path) -- the filesystem path is on, which may be a descriptor."

	| args path |
	args := self ___arguments___: #('path') defaults: #(#())
		positional: positional kw: kwargs for: 'statvfs'.
	path := args @env0:at: 1.
	(self ___isDescriptorArgument___: path) ifTrue: [
		^ self ___statvfs___: (self @env0:class ___isDarwin ifTrue: [#fstatfs] ifFalse: [#fstatvfs])
			with: (self ___fileDescriptorArgument___: path)
			ifFail: [:errno | ^ self ___signalErrno: errno filename: path]].
	path := self ___fsPathChecked___: path for: 'statvfs' arg: 'path'
		accepting: self @env0:class ___pathOrDescriptorKinds.
	^ self ___statvfs___: (self @env0:class ___isDarwin ifTrue: [#statfs] ifFalse: [#statvfs])
		with: (self ___cPathFor: path)
		ifFail: [:errno | ^ self ___signalErrno: errno filename: path]

]

{ #category : 'Grail-Filesystem' }
os >> _symlink: positional kw: kwargs [
	"os.symlink(src, dst, target_is_directory=False, *, dir_fd=None).

	target_is_directory is accepted and IGNORED, which is what CPython does on
	POSIX too -- it exists for Windows, where the two kinds of link differ."

	| args src dst dirFd |
	args := self ___arguments___: #('src' 'dst' 'target_is_directory' 'dir_fd')
		defaults: { #(). #(). { false }. { None. true } }
		positional: positional kw: kwargs for: 'symlink'.
	src := args @env0:at: 1.
	dst := args @env0:at: 2.
	dirFd := self ___dirFd___: (args @env0:at: 4).
	dirFd == nil ifTrue: [^ self symlink: src _: dst].
	src := self ___fsPathChecked___: src for: 'symlink' arg: 'src'.
	dst := self ___fsPathChecked___: dst for: 'symlink' arg: 'dst'.
	self ___libc: #symlinkat with: { self ___cPathFor: src. dirFd. self ___cPathFor: dst }
		ifFail: [:errno | ^ self ___signalErrno: errno filename: src filename2: dst].
	^ None

]

{ #category : 'Grail-Process Management' }
os >> _system: positional kw: kwargs [
	"os.system(command)."

	^ self system: ((self ___arguments___: #('command') defaults: { #() }
		positional: positional kw: kwargs for: 'system') @env0:at: 1)

]

{ #category : 'Grail-File and Directory Operations' }
os >> _truncate: positional kw: kwargs [
	"os.truncate(path, length).  path may be a descriptor."

	| args path length |
	args := self ___arguments___: #('path' 'length') defaults: #(#() #())
		positional: positional kw: kwargs for: 'truncate'.
	path := args @env0:at: 1.
	(self ___isDescriptorArgument___: path)
		ifTrue: [path := self ___fileDescriptorArgument___: path]
		ifFalse: [
			path := self ___fsPathChecked___: path for: 'truncate' arg: 'path'
				accepting: self @env0:class ___pathOrDescriptorKinds].
	length := self ___offset___: (args @env0:at: 2).
	(path @env0:isKindOf: Integer) ifTrue: [^ self ftruncate: path _: length].
	^ self ___libc: #truncate path: path with: { length } for: 'truncate'

]

{ #category : 'Grail-File and Directory Operations' }
os >> _unlink: positional kw: kwargs [
	"os.unlink(path, *, dir_fd=None)."

	^ self ___unlink___: positional kw: kwargs for: #unlink

]

{ #category : 'Grail-File and Directory Operations' }
os >> _utime: positional kw: kwargs [
	"os.utime(path, times=None, *, ns=..., dir_fd=None, follow_symlinks=True).

	The times are set to the nanosecond, as far as the filesystem keeps them.
	times=None, or none given, means NOW, by the system's own clock.  Giving both
	times and ns is CPython's ValueError.  path may be a descriptor."

	| args path times ns nsGiven follow at mt pair dirFd |
	args := self ___arguments___: #('path' 'times' 'ns' 'dir_fd' 'follow_symlinks')
		defaults: { #(). { None }. { nil. true }. { None. true }. { true. true } }
		positional: positional kw: kwargs for: 'utime'.
	path := args @env0:at: 1.
	times := args @env0:at: 2.
	ns := args @env0:at: 3.
	nsGiven := ns ~~ nil.
	dirFd := self ___dirFd___: (args @env0:at: 4).
	follow := (args @env0:at: 5) ___isTruthy___.
	(nsGiven and: [times ~~ None]) ifTrue: [
		ValueError ___signal___:
			'utime: you may specify either ''times'' or ''ns'' but not both'].
	nsGiven
		ifTrue: [
			pair := self ___utimePair___: ns name: 'ns' integersOnly: true.
			at := pair @env0:at: 1.
			mt := pair @env0:at: 2]
		ifFalse: [
			times ~~ None
				ifTrue: [
					pair := self ___utimePair___: times name: 'times' integersOnly: false.
					at := self ___nanosecondsOf___: (pair @env0:at: 1).
					mt := self ___nanosecondsOf___: (pair @env0:at: 2)]
				ifFalse: [at := nil]].
	^ self ___applyUtime___: path atime: at mtime: mt in: dirFd follow: follow

]

{ #category : 'Grail-Process Management' }
os >> _waitstatus_to_exitcode: positional kw: kwargs [
	^ self waitstatus_to_exitcode: (self ___onlyArgument___: 'status' in: positional kw: kwargs for: 'waitstatus_to_exitcode')

]

{ #category : 'Grail-File and Directory Operations' }
os >> _walk: positional kw: kwargs [
	"os.walk(top, topdown=True, onerror=None, followlinks=False) -- the
	directory-tree generator.

	Yields (dirpath, dirnames, filenames) for every directory under top,
	top itself included.

	A REAL GENERATOR, not a materialised list, because the laziness is part
	of the documented contract: with topdown true the caller may prune the
	walk by mutating ``dirnames'' IN PLACE between yields (``dirs.remove(
	'__pycache__')''), and a list built up front would have finished
	recursing before the caller ever saw it.  PythonGenerator takes a 1-arg
	Smalltalk block and runs it as a coroutine, so the block below suspends
	at each ___yield___: exactly where CPython's ``yield'' does.

	Structure follows CPython's own iterative implementation rather than
	recursing: ONE generator with an explicit stack, whose entries are either
	a path still to visit or -- for the bottom-up case -- an already-computed
	triple waiting to be yielded after its subdirectories.  Recursion would
	have meant a nested generator, and so a forked GsProcess, per directory."

	| top topdown onerror followlinks linksAreFiles |
	top := self ___walkArgAt___: positional at: 1 kw: kwargs name: 'top' default: nil.
	top == nil ifTrue: [
		TypeError ___signal___:
			'walk() missing 1 required positional argument: ''top'''].
	topdown := self ___walkArgAt___: positional at: 2 kw: kwargs
		name: 'topdown' default: true.
	onerror := self ___walkArgAt___: positional at: 3 kw: kwargs
		name: 'onerror' default: nil.
	followlinks := self ___walkArgAt___: positional at: 4 kw: kwargs
		name: 'followlinks' default: false.
	"The sentinel is an ordinary object, so ___isTruthy___ answers TRUE for it
	-- it would read as followlinks=True, the opposite of what Path.walk asks
	for.  Identity is the test, as it is in CPython."
	linksAreFiles := followlinks == self ___walkSymlinksAsFiles.
	^ self ___walk___: top
		topdown: topdown ___isTruthy___
		onerror: onerror
		followlinks: (linksAreFiles @env0:not and: [followlinks ___isTruthy___])
		linksAreFiles: linksAreFiles

]

{ #category : 'Grail-Process Management' }
os >> _WEXITSTATUS: positional kw: kwargs [
	^ self WEXITSTATUS: (self ___onlyArgument___: 'status' in: positional kw: kwargs for: 'WEXITSTATUS')

]

{ #category : 'Grail-Process Management' }
os >> _WIFCONTINUED: positional kw: kwargs [
	^ self WIFCONTINUED: (self ___onlyArgument___: 'status' in: positional kw: kwargs for: 'WIFCONTINUED')

]

{ #category : 'Grail-Process Management' }
os >> _WIFEXITED: positional kw: kwargs [
	^ self WIFEXITED: (self ___onlyArgument___: 'status' in: positional kw: kwargs for: 'WIFEXITED')

]

{ #category : 'Grail-Process Management' }
os >> _WIFSIGNALED: positional kw: kwargs [
	^ self WIFSIGNALED: (self ___onlyArgument___: 'status' in: positional kw: kwargs for: 'WIFSIGNALED')

]

{ #category : 'Grail-Process Management' }
os >> _WIFSTOPPED: positional kw: kwargs [
	^ self WIFSTOPPED: (self ___onlyArgument___: 'status' in: positional kw: kwargs for: 'WIFSTOPPED')

]

{ #category : 'Grail-Process Management' }
os >> _WSTOPSIG: positional kw: kwargs [
	^ self WSTOPSIG: (self ___onlyArgument___: 'status' in: positional kw: kwargs for: 'WSTOPSIG')

]

{ #category : 'Grail-Process Management' }
os >> _WTERMSIG: positional kw: kwargs [
	^ self WTERMSIG: (self ___onlyArgument___: 'status' in: positional kw: kwargs for: 'WTERMSIG')

]

{ #category : 'Grail-Built-in Functions' }
os >> abort [
	"os.abort() -- end this process with SIGABRT, at once.  The gem handles that
	signal, and would end with status 1 and a report of its own, so the signal
	gets its default action first."

	PyProcessSpawner ___defaultAction___: 6.
	self ___libc: #abort with: #()

]

{ #category : 'Grail-File Descriptors' }
os >> access: aPath _: mode [

	^ self _access: { aPath. mode } kw: nil

]

{ #category : 'Grail-File and Directory Operations' }
os >> chdir: aPath [
	"os.chdir(path) — change the current working directory.  path may be a
	descriptor open on a directory."

	| result path |
	(self ___isDescriptorArgument___: aPath) ifTrue: [
		self ___libc: #fchdir
			with: { self ___pathDescriptor___: aPath }
			ifFail: [:errno | ^ self ___signalErrno: errno filename: aPath].
		^ None].
	path := self ___fsPathChecked___: aPath for: 'chdir' arg: 'path'
		accepting: self @env0:class ___pathOrDescriptorKinds.
	"The primitive answers 0 on success and the ERRNO on failure, never nil --
	the one answer this tested for, so a chdir to a missing directory changed
	nothing and said nothing, exactly as os.rename did (see Issues.md)."
	"The primitive takes 1,023 bytes, and raised an error no Python handler
	sees for a longer path (#3695)."
	(self ___pathByteSize___: path) @env0:> 1023 ifTrue: [
		self ___libc: #chdir with: { self ___cPathFor: path }
			ifFail: [:errno | ^ self ___signalErrno: errno filename: path].
		^ None].
	result := GsFile @env0:_directoryPrim: 0 with: (self ___primPath___: path) with: nil.
	result == 0 ifTrue: [^ None].
	(result @env0:isKindOf: SmallInteger) ifFalse: [
		^ OSError ___signal___: (self @env0:class ___directoryNotChangedMessage: path)].
	^ self ___signalErrno: result filename: path

]

{ #category : 'Grail-File and Directory Operations' }
os >> chmod: aPath _: aMode [
	"os.chmod(path, mode) -- 2-arg fast path.  Delegates to _chmod:kw: so
	there is one set of semantics."

	^ self _chmod: { aPath . aMode } kw: nil

]

{ #category : 'Grail-File Descriptors' }
os >> close: fd [
	"os.close(fd).  The descriptor is forgotten BEFORE close(2) runs: on an
	error (even EINTR) Linux has already released it, so keeping it would let a
	later os.open's reuse of the number be refused.

	One a Grail file's fileno() handed out belongs to that file's GsFile, which
	closes it; the file stays open over nothing, as CPython's does when its
	descriptor is closed underneath it.

	One a socket's fileno() handed out belongs to its GsSocket, which closes
	it, as _socket.close(fd) does: the socket object then fails with EBADF, as
	CPython's does.  It was an uncatchable LookupError -- ___fd: admits a
	socket's descriptor, which is not among os.open's -- and close(2) under
	the GsSocket would have left it active over a number the next open
	reuses."

	| n sockets sock |
	(FileIO ___closeOwnedDescriptor___: (self ___asCInt: fd)) ifTrue: [^ None].
	n := self ___fd: fd.
	(self @env0:class ___openFds @env0:includes: n) ifFalse: [
		sockets := Python @env0:at: #PyRawSocket otherwise: nil.
		sock := sockets @env0:isNil
			ifTrue: [nil]
			ifFalse: [sockets @env0:___gsSocketForFd___: n].
		sock @env0:notNil ifTrue: [
			sockets @env0:___forgetFd___: n.
			[sock @env0:close] @env0:on: Error do: [:e | e @env0:return: nil].
			^ None]].
	self @env0:class ___openFds @env0:remove: n ifAbsent: [nil].
	self @env0:class ___pipeFds @env0:remove: n ifAbsent: [nil].
	self ___libc: #close with: { n }.
	^ None

]

{ #category : 'Grail-File Descriptors' }
os >> closerange: low _: high [
	"os.closerange(low, high) -- close every descriptor from low up to high,
	whatever fails.  Of the ones this session may use (___maySessionUse___:)
	and no others: the rest are the gem's, its connection to the database among
	them."

	| first last |
	first := self ___asCInt: low.
	last := self ___asCInt: high.
	((#(0 1 2) @env0:select: [:fd | self @env0:class ___isStandardDescriptor___: fd])
		@env0:, self @env0:class ___openFds @env0:asArray) @env0:do: [:fd |
		(fd @env0:>= first and: [fd @env0:< last]) ifTrue: [
			[self close: fd] @env0:on: OSError do: [:ex | ex @env0:return: nil]]].
	^ None

]

{ #category : 'Grail-System Configuration' }
os >> confstr: name [
	"os.confstr(name) -- a configuration string, or None when the system has the
	name and no value for it.  confstr(3) answers the size it needs, with the NUL."

	| number errno buffer size needed |
	number := self ___configurationName___: name in: #confstr_names.
	size := 255.
	[
		errno := { 0 }.
		buffer := CByteArray @env0:gcMalloc: size.
		needed := (self @env0:class ___fdCallouts @env0:at: #confstr)
			@env0:callWith: { number. buffer. size } errno: errno.
		needed @env0:> size
	] @env0:whileTrue: [size := needed].
	needed @env0:= 0 ifTrue: [
		(errno @env0:at: 1) @env0:= 0 ifTrue: [^ None].
		^ self ___signalErrno: (errno @env0:at: 1)].
	needed @env0:= 1 ifTrue: [^ ''].
	^ self fsdecode: (buffer @env0:byteArrayFrom: 0 to: needed @env0:- 2)

]

{ #category : 'Grail-Built-in Functions' }
os >> cpu_count [
	"os.cpu_count() — logical CPU count, from the host.

	This used to answer a fixed 4 on the belief that ``GemStone has no
	portable host-CPU primitive exposed to gems''.  That was wrong:
	``System class >> hostCpuCount'' answers the host's CPU count and is
	what CPython's os.cpu_count() means.  Consumers size worker pools
	from it (twilio's TwilioHttpClient computes ``min(32, os.cpu_count()
	+ 4)`` for its adapter pool), so the fixed value under-provisioned
	every one of them on any machine with more than four cores.

	Answers None if the primitive cannot report a count, matching
	CPython's documented return type."

	| n |
	n := System @env0:hostCpuCount.
	(n isKindOf: Integer) ifFalse: [^ None].
	n @env0:<= 0 ifTrue: [^ None].
	^ n

]

{ #category : 'Grail-Built-in Functions' }
os >> ctermid [
	"os.ctermid() -- the name of the controlling terminal."

	| buffer |
	buffer := CByteArray @env0:gcMalloc: 1024.
	self ___libc: #ctermid with: { buffer }.
	^ self ___nameIn___: buffer at: 0

]

{ #category : 'Grail-File Descriptors' }
os >> dup: fd [
	"os.dup(fd) -- another descriptor for the same open file, not inheritable
	(PEP 446).  fd is one this session may use (___fd:)."

	^ self ___dupNonInheritable___: (self ___fd: fd)

]

{ #category : 'Grail-File Descriptors' }
os >> dup2: fd _: fd2 [

	^ self dup2: fd _: fd2 _: true

]

{ #category : 'Grail-File Descriptors' }
os >> dup2: fd _: fd2 _: inheritable [
	"os.dup2(fd, fd2, inheritable=True) -- make fd2 another descriptor for what
	fd is open on, closing what fd2 was, and answer fd2.  dup2(2) leaves the
	new descriptor inheritable, and does nothing at all when the two are the
	same number."

	| source target keep |
	source := self ___asCInt: fd.
	target := self ___asCInt: fd2.
	keep := inheritable ___isTruthy___.
	source := self ___fd: source.
	target := self ___dupTarget___: target.
	self ___libc: #dup2 with: { source. target }.
	source @env0:= target ifFalse: [
		"One a file or a socket already has stays theirs to close."
		[self ___fd: target] @env0:on: OSError do: [:ex |
			self @env0:class ___openFds @env0:add: target.
			ex @env0:return: nil].
		self ___notePipe___: target copiedFrom: source].
	keep ifFalse: [self set_inheritable: target _: false].
	^ target

]

{ #category : 'Grail-Constants' }
os >> environ [
	"posix.environ: this session's copy of the environment, a dict of bytes to
	bytes (PyProcessEnvironment class >> ___posixEnviron___), unless Python has
	assigned the name."

	^ self ___assignedGlobalAt___: #environ
		otherwise: [PyProcessEnvironment @env0:___posixEnviron___]

]

{ #category : 'Grail-File and Directory Operations' }
os >> exists: aPath [
	"os.path.exists(path) exposed as os.exists(path).  FOLLOWS symlinks, so a
	dangling link does not exist -- which is CPython's answer too.

	Asks STAT rather than GsFile>>existsOnServer:, because that one expands
	``$'' in the path: ``existsOnServer: 'dir/a$b''' answers for ``dir/a''.
	With a file named ``a'' beside it that is not a miss but a WRONG ANSWER
	about a different file, and everything built on it -- isdir, isfile,
	remove's presence check -- inherited it.  GsFile>>stat:isLstat: does no
	expansion, so it is the primitive every one of these now rests on.

	The ``$'' problem is not fully solved here: the primitives that OPEN or
	REMOVE a file still expand, and there is no non-expanding variant of them
	to call.  What changes is that the QUESTIONS now answer about the file
	that was named."

	^ (self ___statOrNilOfPathOrDescriptor___: aPath) @env0:notNil

]

{ #category : 'Grail-System Configuration' }
os >> fpathconf: fd _: name [
	"os.fpathconf(fd, name) -- a limit of the open file fd."

	| n |
	n := self ___fileDescriptorOf___: fd.
	^ self ___configurationLimit___: #fpathconf
		with: { n. self ___configurationName___: name in: #pathconf_names }

]

{ #category : 'Grail-Filesystem' }
os >> fsdecode: filename [
	"``os.fsdecode(filename)'' — decode a bytes filename to str using
	the filesystem encoding.  Grail uses UTF-8 throughout.  Bytes
	input decodes; str input passes through.  CPython runs the argument
	through fspath() first, so a PathLike is honoured and anything else --
	None, an int -- is its TypeError rather than an echo.  The error handler
	is surrogateescape, as CPython's: an undecodable byte becomes a lone
	surrogate (PEP 383) rather than a UnicodeDecodeError, so a name listdir
	answers always decodes."

	| path |
	path := self fspath: filename.
	(path isKindOf: ByteArray)
		ifTrue: [^ path decode: 'utf-8' _: 'surrogateescape'].
	^ path

]

{ #category : 'Grail-Filesystem' }
os >> fsencode: filename [
	"``os.fsencode(filename)'' — inverse of fsdecode, and like it goes
	through fspath() first.  The echo it used to give a non-path let
	``ssl.SSLContext.set_ecdh_curve(None)'' hand OpenSSL a NULL name,
	which is a SIGSEGV rather than CPython's TypeError.  surrogateescape, as
	fsdecode, so the two round-trip an undecodable name."

	| path |
	path := self fspath: filename.
	"fspath: answered str or bytes, and a str holding a lone surrogate is a
	PyStrSurrogate, not a CharacterCollection -- so test for the bytes."
	(path isKindOf: ByteArray) ifTrue: [^ path].
	^ path encode: 'utf-8' _: 'surrogateescape'

]

{ #category : 'Grail-Filesystem' }
os >> fspath: path [
	"``os.fspath(path)'' — accept either a string-like or an object
	with ``__fspath__'' and return a string/bytes path.  Grail
	short-circuits: strings and bytes pass through; user objects
	delegate to __fspath__ if defined."

	| r |
	(self ___isStrOrBytes___: path) ifTrue: [^ path].
	(self ___isPathLike___: path) ifTrue: [
		"CPython checks what __fspath__ hands back, and names the class in
		the refusal."
		r := self ___callFspath___: path.
		(self ___isStrOrBytes___: r) ifTrue: [^ r].
		TypeError ___signal___: 'expected ' @env0:, (path ___pyTypeNameForError___) @env0:asString
			@env0:, '.__fspath__() to return str or bytes, not '
			@env0:, (r ___pyTypeNameForError___) @env0:asString].
	TypeError ___signal___: 'expected str, bytes or os.PathLike object, not '
		@env0:, (path ___pyTypeNameForError___) @env0:asString

]

{ #category : 'Grail-File Descriptors' }
os >> fstat: fd [
	"os.fstat(fd) -- os.stat of an open file."

	"NOT ___fd:, which admits only descriptors os.open handed out.  That
	guard exists so os.close / os.write cannot reach the gem's own
	descriptors; fstat only READS, and the descriptor it is usually given is
	a Python file's own -- ``os.fstat(f.fileno())'', which http.server's
	send_head does for every file it serves -- which os.open never saw.  A
	closed or bogus descriptor still answers EBADF."
	^ self ___statOfDescriptor___: (self ___asCInt: fd)
		ifFail: [:errno | self ___signalErrno: errno]

]

{ #category : 'Grail-File Descriptors' }
os >> fstatvfs: fd [
	"os.fstatvfs(fd) -- the filesystem fd is open on."

	^ self ___statvfs___: (self @env0:class ___isDarwin ifTrue: [#fstatfs] ifFalse: [#fstatvfs])
		with: (self ___asCInt: fd)
		ifFail: [:errno | ^ self ___signalErrno: errno]

]

{ #category : 'Grail-File Descriptors' }
os >> fsync: fd [
	"os.fsync(fd) -- force the file's data out to its storage device.  fd is a
	descriptor, or an object with a fileno(), as CPython's fildes converter
	takes it (Modules/posixmodule.c)."

	self ___libc: #fsync with: { self ___fd: (self ___fileDescriptorOf___: fd) }.
	^ None

]

{ #category : 'Grail-File Descriptors' }
os >> ftruncate: fd _: length [
	"os.ftruncate(fd, length)."

	| n size |
	n := self ___fd: fd.
	size := length ___asIndex___.
	self ___libc: #ftruncate with: { n. size }.
	^ None

]

{ #category : 'Grail-File Descriptors' }
os >> get_blocking: fd [
	"os.get_blocking(fd) -- whether O_NONBLOCK is clear.  Any descriptor, as
	get_inheritable takes any, because this only reads."

	^ ((self ___descriptorFlags___: (self ___asCInt: fd))
		@env0:bitAnd: self ___nonblockFlag___) @env0:= 0

]

{ #category : 'Grail-File Descriptors' }
os >> get_inheritable: fd [
	"os.get_inheritable(fd) -- whether a child process would inherit the
	descriptor: FD_CLOEXEC (1) clear in fcntl(F_GETFD).  Any descriptor, as
	os.fstat reads any, because this only reads.  fd is a C int, as CPython's
	converter takes it; one that is not open is EBADF, from fcntl."

	| flags |
	flags := self ___libc: #fcntl with: { self ___asCInt: fd. 1. #'int32'. 0 }.
	^ (flags @env0:bitAnd: 1) @env0:= 0

]

{ #category : 'Grail-Built-in Functions' }
os >> get_terminal_size [
	"os.get_terminal_size() -- standard output's."

	^ self get_terminal_size: 1

]

{ #category : 'Grail-File Descriptors' }
os >> get_terminal_size: fd [
	"os.get_terminal_size(fd) -- the terminal's columns and lines, from
	ioctl(TIOCGWINSZ)."

	| window |
	window := CByteArray @env0:gcMalloc: 8.
	self ___libc: #ioctl with: { self ___asCInt: fd.
		self @env0:class ___isDarwin ifTrue: [16r40087468] ifFalse: [16r5413]. #ptr. window }.
	^ PyTerminalSize
		@env0:___sequence___: { window @env0:uint16At: 2. window @env0:uint16At: 0 }
		named: nil

]

{ #category : 'Grail-Built-in Functions' }
os >> getcwd [
	"os.getcwd() — return the current working directory, decoded as CPython
	decodes it: UTF-8 with surrogateescape (see ___cwdBytes___)."

	| raw |
	raw := self ___cwdBytes___.
	"The common case, an ASCII directory, needs no codec."
	(raw @env0:allSatisfy: [:b | b @env0:< 128]) ifTrue: [^ String @env0:withBytes: raw].
	^ raw decode: 'utf-8' _: 'surrogateescape'

]

{ #category : 'Grail-Built-in Functions' }
os >> getcwdb [
	"os.getcwdb() — the current working directory as bytes.  posixpath's
	abspath asks for it whenever its argument is bytes."

	^ self ___cwdBytes___

]

{ #category : 'Grail-Built-in Functions' }
os >> getegid [
	"os.getegid() — the gem process's effective group id."

	^ self ___idCall: 'getegid'

]

{ #category : 'Grail-Environment Variables' }
os >> getenv: name [
	"os.getenv(name) — get environment variable, return None if absent."

	^ self getenv: name _: None

]

{ #category : 'Grail-Environment Variables' }
os >> getenv: name _: default [
	"os.getenv(name, default) — get environment variable with default."

	| result |
	result := PyProcessEnvironment @env0:___envRawGet___: name.
	result == nil ifTrue: [^ default].
	^ result

]

{ #category : 'Grail-Built-in Functions' }
os >> geteuid [
	"os.geteuid() — the gem process's effective user id."

	^ self ___idCall: 'geteuid'

]

{ #category : 'Grail-Built-in Functions' }
os >> getgid [
	"os.getgid() — the gem process's real group id."

	^ self ___idCall: 'getgid'

]

{ #category : 'Grail-Process Management' }
os >> getgrouplist: user _: group [
	"os.getgrouplist(user, group) -- the groups user is in, with group.
	getgrouplist(3) answers -1 while the array is too small.  On macOS it works
	in ints, and CPython shows a negative one as 64 unsigned bits."

	| name base count size buffer isMac |
	user @env0:___isPyStr___ ifFalse: [
		^ TypeError ___signal___: ('getgrouplist() argument 1 must be str, not '
			@env0:, (user == None ifTrue: ['None'] ifFalse: [bytes ___pyTypeNameOf___: user]))].
	isMac := self @env0:class ___isDarwin.
	base := isMac
		ifTrue: [(self ___asCInt: group) @env0:bitAnd: 16rFFFFFFFF]
		ifFalse: [self ___ownerId___: group named: 'gid'].
	name := self ___pathBytes___: user.
	(name @env0:includes: 0) ifTrue: [^ ValueError ___signal___: 'embedded null character'].
	name := CByteArray @env0:withAll: name nullTerminate: true.
	count := CByteArray @env0:gcMalloc: 4.
	size := 256.
	[
		buffer := CByteArray @env0:gcMalloc: size @env0:* 4.
		count @env0:int32At: 0 put: size.
		((self @env0:class ___fdCallouts @env0:at: #getgrouplist)
			@env0:callWith: { name. base. buffer. count }) @env0:= -1
	] @env0:whileTrue: [size := size @env0:* 2].
	size := count @env0:int32At: 0.
	isMac ifFalse: [^ self ___groups___: buffer count: size].
	^ (self ___groups___: buffer count: size) @env0:collect: [:each |
		each @env0:> 16r7FFFFFFF ifTrue: [each @env0:+ 16rFFFFFFFF00000000] ifFalse: [each]]

]

{ #category : 'Grail-Built-in Functions' }
os >> getgroups [
	"os.getgroups() -- the groups this process is in."

	| count buffer |
	count := self ___libc: #getgroups with: { 0. nil }.
	count @env0:= 0 ifTrue: [^ list @env0:new].
	buffer := CByteArray @env0:gcMalloc: count @env0:* 4.
	count := self ___libc: #getgroups with: { count. buffer }.
	^ self ___groups___: buffer count: count

]

{ #category : 'Grail-Built-in Functions' }
os >> getloadavg [
	"os.getloadavg() -- the load over the last 1, 5 and 15 minutes."

	| loads |
	loads := CByteArray @env0:gcMalloc: 24.
	((self @env0:class ___fdCallouts @env0:at: #getloadavg) @env0:callWith: { loads. 3 })
		@env0:= 3 ifFalse: [^ OSError ___signal___: 'Load averages are unobtainable'].
	^ tuple @env0:withAll: (#(0 8 16) @env0:collect: [:offset | loads @env0:doubleAt: offset])

]

{ #category : 'Grail-Built-in Functions' }
os >> getlogin [
	"os.getlogin() -- the name the user logged in with.  An OSError where the
	process has no login session, as a service has none."

	| buffer errno |
	buffer := CByteArray @env0:gcMalloc: 256.
	errno := (self @env0:class ___fdCallouts @env0:at: #getlogin_r)
		@env0:callWith: { buffer. 256 }.
	errno @env0:= 0 ifFalse: [^ self ___signalErrno: errno].
	^ self ___nameIn___: buffer at: 0

]

{ #category : 'Grail-File and Directory Operations' }
os >> getmtime: aPath [
	"os.path.getmtime(path) backing — modification time in seconds since the
	epoch.  GsFileStat exposes whole-second resolution (mtimeUtcSeconds), so
	this is coarser than CPython's float on high-resolution filesystems; it is
	enough for the auto-reloader (which only needs to notice that an edit
	happened)."

	^ (self ___statOfPathOrDescriptor___: aPath) @env0:mtimeUtcSeconds

]

{ #category : 'Grail-Process Management' }
os >> getpgid: pid [
	"os.getpgid(pid) -- pid's process group; 0 is this process."

	^ self ___libc: #getpgid with: { self ___asCInt: pid }

]

{ #category : 'Grail-Built-in Functions' }
os >> getpgrp [
	"os.getpgrp() -- this process's group."

	^ self ___libc: #getpgrp with: #()

]

{ #category : 'Grail-Built-in Functions' }
os >> getpid [
	"os.getpid() — the current process id, i.e. this gem's OS process.

	test.support.os_helper appends it to its scratch filename precisely so
	that concurrent sessions do not collide.  Without getpid it fell back to
	the bare name ``@test'', which matters here: run_cpython_suite.sh runs
	four modules CONCURRENTLY in one directory, so they were all sharing a
	single scratch file."

	^ System @env0:gemProcessId

]

{ #category : 'Grail-Built-in Functions' }
os >> getppid [
	"os.getppid() -- the process that started this gem."

	^ self ___libc: #getppid with: #()

]

{ #category : 'Grail-Built-in Functions' }
os >> getresgid [
	"os.getresgid() -- the real, effective and saved group ids."

	^ self ___threeIds___: #getresgid

]

{ #category : 'Grail-Built-in Functions' }
os >> getresuid [
	"os.getresuid() -- the real, effective and saved user ids."

	^ self ___threeIds___: #getresuid

]

{ #category : 'Grail-Process Management' }
os >> getsid: pid [
	"os.getsid(pid) -- pid's session; 0 is this process."

	^ self ___libc: #getsid with: { self ___asCInt: pid }

]

{ #category : 'Grail-Built-in Functions' }
os >> getuid [
	"os.getuid() — the gem process's real user id.

	pytest's tmp_path fixture calls it unguarded on every POSIX platform, to
	check that the base temporary directory belongs to the user running the
	tests (comparing it with os.stat's st_uid), so the fixture errored without
	it."

	^ self ___idCall: 'getuid'

]

{ #category : 'Grail-Initialization' }
os >> initialize [
	"This module is CPython's posix, and os is os.py over it.  The class keeps
	the name os: databases hold its instance."
	self @env0:at: #'__name__' put: 'posix'.
	self @env0:at: #name put: 'posix'.
	self @env0:at: #error put: OSError.
	#(#WNOHANG #WUNTRACED #WCONTINUED #WNOWAIT #WEXITED #WSTOPPED) @env0:do: [:each |
		self @env0:at: each put: (self ___waitOption___: each)].
	self @env0:at: #sep put: '/'.
	self @env0:at: #pathsep put: ':'.
	self @env0:at: #curdir put: '.'.
	self @env0:at: #pardir put: '..'.
	self @env0:at: #extsep put: '.'.
	self @env0:at: #altsep put: None.
	self @env0:at: #devnull put: '/dev/null'.
	"The default executable search path, as os.path (posixpath) has it.
	uuid's getters pass it to shutil.which, so without it every one of them
	raised AttributeError (#1511)."
	self @env0:at: #defpath put: '/bin:/usr/bin'.
	"access(2) modes; Darwin and Linux number them alike."
	self @env0:at: #F_OK put: 0.
	self @env0:at: #X_OK put: 1.
	self @env0:at: #W_OK put: 2.
	self @env0:at: #R_OK put: 4.
	"open(2) flag constants -- THIS platform's numbers, because os.open hands
	them straight to libc.  Only the access modes agree across platforms: the
	set used to be Darwin's alone, which on Linux made O_CREAT (512) mean
	O_TRUNC, and O_TRUNC (1024) mean O_APPEND."
	self @env0:at: #O_RDONLY put: 0.
	self @env0:at: #O_WRONLY put: 1.
	self @env0:at: #O_RDWR put: 2.
	self @env0:class ___openFlags @env0:keysAndValuesDo: [:name :value |
		self @env0:at: name put: value].
	self @env0:class ___constants___ @env0:keysAndValuesDo: [:name :value |
		self @env0:at: name put: value].
	self @env0:class ___nameTables___ @env0:keysAndValuesDo: [:name :pairs | | table |
		table := dict ___new___.
		1 @env0:to: pairs @env0:size by: 2 do: [:i |
			table __setitem__: (pairs @env0:at: i) _: (pairs @env0:at: i @env0:+ 1)].
		self @env0:at: name put: table].
	"lseek(2) whence values, spelled as CPython's os and io spell them.  CPython's
	own zipfile seeks with os.SEEK_SET / SEEK_CUR / SEEK_END, so without them the
	real module could not even be imported."
	self @env0:at: #SEEK_SET put: 0.
	self @env0:at: #SEEK_CUR put: 1.
	self @env0:at: #SEEK_END put: 2.
	self @env0:at: #linesep put: ((Character @env0:lf) @env0:asString).
	"os.supports_* -- the sets CPython uses to advertise which os functions
	accept a file DESCRIPTOR in place of a path, a dir_fd, follow_symlinks=False,
	or effective ids.  Each holds what Grail serves, and no more.

	A caller probes these as sets -- ``os.utime in os.supports_fd'' -- and takes
	its path-based branch when the answer is no, which is the branch that works.
	filelock asks exactly that at import time, and before these existed the probe
	raised AttributeError, so ``import filelock'' failed outright.  Answering
	no for what Grail cannot do lets it import AND steers it onto the path that
	Grail can serve; answering yes would do the opposite."
	self @env0:at: #supports_fd put: (set ___new___).
	(self @env0:at: #supports_fd) add: (self ___pyAttrLoad___: #stat).
	(self @env0:at: #supports_fd) add: (self ___pyAttrLoad___: #pathconf).
	#(#chdir #chmod #chown #listdir #scandir #statvfs #truncate #utime) @env0:do: [:each |
		(self @env0:at: #supports_fd) add: (self ___pyAttrLoad___: each)].
	self @env0:at: #supports_dir_fd put: (set ___new___).
	#(#access #chmod #chown #link #lstat #mkdir #mkfifo #mknod #open #readlink #rename #rmdir #stat #symlink #unlink #utime)
		@env0:do: [:each |
			(self @env0:at: #supports_dir_fd) add: (self ___pyAttrLoad___: each)].
	self @env0:at: #supports_follow_symlinks put: (set ___new___).
	(self @env0:class ___isDarwin ifTrue: [#(#access #chflags #chmod #chown #link #stat #utime)] ifFalse: [#(#access #chown #link #stat #utime)])
		@env0:do: [:each |
			(self @env0:at: #supports_follow_symlinks) add: (self ___pyAttrLoad___: each)].
	self @env0:at: #supports_effective_ids put: (set ___new___).
	(self @env0:at: #supports_effective_ids) add: (self ___pyAttrLoad___: #access).
	self @env0:class ___isDarwin ifFalse: [
		#(#'_fcopyfile' #chflags #lchflags #lchmod) @env0:do: [:each | self ___markGlobalDeleted___: each]].
	self @env0:class ___isDarwin ifTrue: [
		#(#'copy_file_range' #eventfd #'eventfd_read' #'eventfd_write' #fdatasync #getrandom #getresgid
			#getresuid #getxattr #listxattr #'memfd_create' #'pidfd_open' #pipe2 #'posix_fadvise'
			#'posix_fallocate' #removexattr #'sched_getaffinity' #'sched_getparam' #'sched_getscheduler'
			#'sched_rr_get_interval' #'sched_setaffinity' #'sched_setparam' #'sched_setscheduler' #setxattr #splice)
				@env0:do: [:each | self ___markGlobalDeleted___: each]].
	"``os._walk_symlinks_as_files'' is a bare sentinel OBJECT in CPython, and
	is compared by identity.  Path.walk() passes it as os.walk's followlinks
	for its own follow_symlinks=False, and it asks for a third behaviour that
	neither Boolean gives: a symlink to a directory is reported as a FILE and
	never descended into.  Private by name, and still part of the contract --
	pathlib is the caller.

	Here it is this class, because it has to be one object in every session.
	os.py is deployed, so it keeps the sentinel of the session that installed
	it, and an object made here would be another in each later one."
	self @env0:at: #'_walk_symlinks_as_files' put: self @env0:class.
	"No ``path'' entry: os.path is the posixpath module, which a session has to
	import, so the os >> path accessor answers it (#2749)."
	self @env0:at: #PathLike put: os_PathLike.
	"``os.DirEntry'' is a real module attribute in CPython -- code type-tests
	scandir results against it -- even though nothing can construct one."
	self @env0:at: #DirEntry put: os_DirEntry.
	"``os.stat_result'' is the TYPE os.stat() answers.  CPython's pathlib reads
	it in a class body -- ``hasattr(os.stat_result, 'st_flags')'' decides whether
	_PosixPathInfo gets _bsd_flags -- so without it pathlib failed at import."
	self @env0:at: #stat_result put: PyStatResult.
	self @env0:at: #times_result put: PyTimesResult.
	self @env0:at: #uname_result put: PyUnameResult.
	self @env0:at: #statvfs_result put: PyStatvfsResult.
	self @env0:at: #'waitid_result' put: PyWaitidResult.
	self @env0:at: #terminal_size put: PyTerminalSize.
	self @env0:class ___isDarwin ifFalse: [self @env0:at: #'sched_param' put: PySchedParam].
	"Pre-store fsdecode as a BoundMethod so ``from os import
	fsdecode'' (werkzeug's file_storage) reads the callable
	directly via the ImportFromAst __pyAttrLoad path."
	self @env0:dynamicInstVarAt: #fsdecode put: (BoundMethod receiver: self selector: #fsdecode).
	self @env0:dynamicInstVarAt: #fsencode put: (BoundMethod receiver: self selector: #fsencode).
	self @env0:dynamicInstVarAt: #fspath put: (BoundMethod receiver: self selector: #fspath)

	"``environ'' is deliberately NOT initialised here.  It belongs to this
	process, so it is kept in SessionTemps and not in a slot that could be
	committed.  See the `environ' accessor."

]

{ #category : 'Grail-File Descriptors' }
os >> isatty: fd [
	"os.isatty(fd) -- never raises: CPython answers False for a descriptor that
	is not open, and so for one that is not Grail's."

	| n |
	n := [self ___asCInt: fd] @env0:on: OverflowError do: [:ex | ex @env0:return: nil].
	n isNil ifTrue: [^ false].
	(self @env0:class ___maySessionUse___: n) ifFalse: [^ false].
	^ ((self @env0:class ___fdCallouts @env0:at: #isatty) @env0:callWith: { n }) @env0:= 1

]

{ #category : 'Grail-File and Directory Operations' }
os >> isdir: aPath [
	"os.path.isdir(path) exposed as os.isdir(path).  FOLLOWS symlinks, so a
	link to a directory is a directory -- CPython's answer, and what makes
	os.walk report such a link in dirnames.

	Reads the file-type field of stat rather than asking
	GsFile>>isServerDirectory:, for the reason exists: gives (that one expands
	``$'' in the path) and for one more: isServerDirectory: answers NIL for a
	path that does not exist, so its result could not be used as a Boolean
	without a preceding existence check that had the same expansion flaw."

	| st |
	st := self ___statOrNilOfPathOrDescriptor___: aPath.
	st @env0:isNil ifTrue: [^ false].
	^ (st @env0:mode @env0:bitAnd: 16rF000) @env0:= 16r4000

]

{ #category : 'Grail-File and Directory Operations' }
os >> isfile: aPath [
	"os.path.isfile(path) exposed as os.isfile(path).  A REGULAR file, and
	nothing else: CPython answers false for a directory, a socket, a fifo or a
	device, where ``not a directory'' would answer true for all four.

	Follows symlinks, and reads the file-type field for the reasons isdir:
	gives."

	| st |
	st := self ___statOrNilOfPathOrDescriptor___: aPath.
	st @env0:isNil ifTrue: [^ false].
	^ (st @env0:mode @env0:bitAnd: 16rF000) @env0:= 16r8000

]

{ #category : 'Grail-Process Management' }
os >> kill: pid _: signum [
	"os.kill(pid, signal).

	To this process it is signal.raise_signal, as CPython's runs the Python
	handler before it returns: the gem's own handlers are not Python's, and the
	real signal would go to them."

	| target number |
	target := self ___asCInt: pid.
	number := signum ___asIndex___.
	(number @env0:between: -16r8000000000000000 and: 16r7FFFFFFFFFFFFFFF) ifFalse: [
		^ OverflowError ___signal___: 'Python int too large to convert to C ssize_t'].
	"(int)signal, as posixmodule.c passes it on."
	number := ((number @env0:+ 16r80000000) @env0:bitAnd: 16rFFFFFFFF) @env0:- 16r80000000.
	target @env0:= (self getpid) ifTrue: [
		(importlib ___runtimeModule___: '_signal') raise_signal: number.
		^ None].
	(self ___signal___: number reachesThisProcessIn: target)
		ifTrue: [^ self ___refuseGroupSignal___: number].
	self ___libc: #kill with: { target. number }.
	^ None

]

{ #category : 'Grail-Process Management' }
os >> killpg: pgid _: signum [
	"os.killpg(pgid, signal).  Group 1 is every process on Linux, where
	killpg(1) is kill(-1)."

	| group number |
	group := self ___asCInt: pgid.
	number := self ___asCInt: signum.
	(self ___signal___: number reachesThisProcessIn: group @env0:negated)
		ifTrue: [^ self ___refuseGroupSignal___: number].
	self ___libc: #killpg with: { group. number }.
	^ None

]

{ #category : 'Grail-Constants' }
os >> linesep [
	^ self ___dataGlobalAt___: #linesep

]

{ #category : 'Grail-File and Directory Operations' }
os >> listdir: path [
	"os.listdir(path) — 1-arg fast path. Delegates to _listdir:kw:."

	^ self _listdir: { path } kw: nil

]

{ #category : 'Grail-File Descriptors' }
os >> lockf: fd _: command _: length [
	"os.lockf(fd, command, length) -- lock, unlock or test a section of a file.
	F_LOCK, 1, waits for another process's lock.  Waiting inside lockf(3) would
	stop every Python thread, so it asks with F_TLOCK, 2, whose refusal is
	EACCES or EAGAIN, and lets the others run between the asks."

	| n operation size pause refusals |
	n := self ___asCInt: fd.
	operation := self ___asCInt: command.
	size := self ___offset___: length.
	n := self ___fd: n.
	operation @env0:= 1 ifFalse: [
		self ___libc: #lockf with: { n. operation. size }.
		^ None].
	refusals := self @env0:class ___isDarwin ifTrue: [#(13 35)] ifFalse: [#(13 11)].
	pause := 1.
	[(self ___libc: #lockf with: { n. 2. size } ifFail: [:errno |
		(refusals @env0:includes: errno) ifFalse: [^ self ___signalErrno: errno].
		nil]) == nil] @env0:whileTrue: [
			PyProcessSignals @env0:___sleep___: pause.
			pause := (pause @env0:* 2) @env0:min: 8].
	^ None

]

{ #category : 'Grail-File Descriptors' }
os >> lseek: fd _: position _: how [
	"os.lseek(fd, pos, how) -- answering the new offset from the start."

	| n pos |
	n := self ___fd: fd.
	pos := position ___asIndex___.
	(pos @env0:between: -9223372036854775808 and: 9223372036854775807) ifFalse: [
		^ OverflowError ___signal___: 'Python int too large to convert to C long'].
	^ self ___libc: #lseek with: { n. pos. self ___asCInt: how }

]

{ #category : 'Grail-File and Directory Operations' }
os >> lstat: aPath [
	"os.lstat(path) -- like stat but does not follow symlinks."

	^ self ___statOfPath___: (self ___fsPathChecked___: aPath for: 'lstat' arg: 'path')
		isLstat: true

]

{ #category : 'Grail-Filesystem' }
os >> major: device [
	"os.major(device) -- the C library's major macro."

	| d |
	d := (self ___device___: device) @env0:bitAnd: 16rFFFFFFFFFFFFFFFF.
	^ self ___deviceNumber___: (self @env0:class ___isDarwin
		ifTrue: [(d @env0:bitShift: -24) @env0:bitAnd: 16rFF]
		ifFalse: [
			((d @env0:bitShift: -8) @env0:bitAnd: 16rFFF)
				@env0:bitOr: ((d @env0:bitShift: -32) @env0:bitAnd: 16rFFFFF000)])

]

{ #category : 'Grail-Filesystem' }
os >> makedev: major _: minor [
	"os.makedev(major, minor) -- the C library's makedev macro.  macOS shifts
	the major number into a signed 32-bit dev_t."

	| high low device |
	high := self ___device___: major.
	low := self ___device___: minor.
	(high @env0:> 16rFFFFFFFF or: [low @env0:> 16rFFFFFFFF]) ifTrue: [
		^ OverflowError ___signal___: 'Python int too large to convert to C unsigned int'].
	high := high @env0:bitAnd: 16rFFFFFFFF.
	low := low @env0:bitAnd: 16rFFFFFFFF.
	self @env0:class ___isDarwin
		ifTrue: [
			device := ((high @env0:bitShift: 24) @env0:bitOr: low) @env0:bitAnd: 16rFFFFFFFF.
			device @env0:> 16r7FFFFFFF ifTrue: [device := device @env0:+ 16rFFFFFFFF00000000]]
		ifFalse: [
			device := (((high @env0:bitAnd: 16rFFF) @env0:bitShift: 8)
				@env0:bitOr: ((high @env0:bitAnd: 16rFFFFF000) @env0:bitShift: 32))
				@env0:bitOr: ((low @env0:bitAnd: 16rFF)
					@env0:bitOr: ((low @env0:bitAnd: 16rFFFFFF00) @env0:bitShift: 12))].
	^ device @env0:= 16rFFFFFFFFFFFFFFFF ifTrue: [-1] ifFalse: [device]

]

{ #category : 'Grail-File and Directory Operations' }
os >> makedirs: aPath [
	"os.makedirs(path) — recursive directory creation."

	| parts currentPath sep path |
	path := self ___fsPathChecked___: aPath for: 'mkdir' arg: 'path'.
	"A path the primitives cannot take as written goes the same way as bytes.
	For one they would expand (___isShellExpandedPath___:), the
	existence probe below is GsFile's, and expanding, so a component with a
	double quote in it was answered for the name without it, and created
	under that name."
	((path @env0:isKindOf: ByteArray)
		or: [(path isKindOf: PyStrSurrogate) or: [self ___pathNeedsLibc___: path]])
			ifTrue: [^ self ___makedirsOf___: path].
	sep := '/'.
	parts := $/ @env0:split: path.
	currentPath := ''.
	parts @env0:do: [:part |
		(part @env0:isEmpty) ifFalse: [
			currentPath := (currentPath @env0:isEmpty)
				ifTrue: [
					(path @env0:beginsWith: sep)
						ifTrue: [sep @env0:, part]
						ifFalse: [part]
				]
				ifFalse: [(currentPath @env0:, sep) @env0:, part].
			"``== true'', and stat when the probe answered NIL: existsOnServer:
			answers nil rather than false when the probe itself errors -- which
			makedirs walks straight into, since a PARENT component may be a plain
			file (ENOTDIR).  A bare ifFalse: on that nil is ImproperOperation
			(error 2085), an uncatchable Smalltalk error; ___statOrSignal___:
			raises the NotADirectoryError CPython raises here."
			(GsFile @env0:existsOnServer: (self ___primPath___: currentPath)) == true ifFalse: [
				(GsFile @env0:existsOnServer: (self ___primPath___: currentPath)) == nil ifTrue: [
					self ___statOrSignal___: currentPath isLstat: false].
				self ___mkdirUnlessADirectory___: currentPath
			]
		]
	].
	^ None

]

{ #category : 'Grail-Filesystem' }
os >> minor: device [
	"os.minor(device) -- the C library's minor macro."

	| d |
	d := (self ___device___: device) @env0:bitAnd: 16rFFFFFFFFFFFFFFFF.
	^ self ___deviceNumber___: (self @env0:class ___isDarwin
		ifTrue: [d @env0:bitAnd: 16rFFFFFF]
		ifFalse: [
			(d @env0:bitAnd: 16rFF)
				@env0:bitOr: ((d @env0:bitShift: -12) @env0:bitAnd: 16rFFFFFF00)])

]

{ #category : 'Grail-File and Directory Operations' }
os >> mkdir: aPath [
	"os.mkdir(path) — create a directory with CPython's default mode, 0o777,
	which the process's umask then narrows.  It was GsFile's default, 0o770,
	so a directory made under the usual umask of 022 was 0o750 where
	CPython's is 0o755, and the world could not read it."

	^ self mkdir: aPath _: 8r777

]

{ #category : 'Grail-File and Directory Operations' }
os >> mkdir: aPath _: mode [
	"os.mkdir(path, mode) — create a directory with numeric mode."

	| result path |
	path := self ___fsPathChecked___: aPath for: 'mkdir' arg: 'path'.
	(self ___pathNeedsLibc___: path) ifTrue: [
		self ___libc: #mkdir
			with: { self ___cPathFor: path. (self ___asCInt: mode) @env0:bitAnd: 16rFFFFFFFF }
			ifFail: [:errno | ^ self ___signalErrno: errno filename: path].
		^ None].
	result := GsFile @env0:createServerDirectory: (self ___primPath___: path) mode: mode.
	result == nil ifTrue: [self ___signalDirectoryNotCreated: path].
	^ None

]

{ #category : 'Grail-File Descriptors' }
os >> open: aPath _: flags [
	"os.open(path, flags) -- the default mode is 0o777, as CPython's is."

	^ self _open: { aPath. flags } kw: nil

]

{ #category : 'Grail-File Descriptors' }
os >> open: aPath _: flags _: mode [

	^ self _open: { aPath. flags. mode } kw: nil

]

{ #category : 'Grail-Accessors' }
os >> path [
	"os.path: the posixpath module, as in CPython, where os.py does ``import
	posixpath as path'' and puts it in sys.modules as 'os.path' too.  It was a
	module of its own, os_path, so ``os.path is posixpath'' was False: a patch
	of one did not reach the other, and test_pathlib's Windows-flavour tests,
	which skip when ``cls.parser is posixpath'', ran on POSIX paths and failed
	(#2749).  os_path survives as the Smalltalk ports posixpath.py puts in place
	of its own functions.

	A Grail-Accessors method is read as a value, so ``os.path'' answers the
	module itself -- the first time in a session.  It then stores it as
	``os.path = posixpath'' would, a session-local binding that every later read
	finds before this method: through here, reading os.path cost 11us, where
	``os.path.join'' is 4.  posixpath.py makes the same binding whenever its
	body runs (its GRAIL ADAPTATION), so a session that evicts posixpath and
	imports it again (importlib resetSessionForReinstall) rebinds os.path to
	the new one; this method covers a session that loads it deployed, where
	the body does not run.

	A value Python bound is answered first, as ___dataGlobalAt___: answers it,
	so Smalltalk reads back an ``os.path = x'' too rather than overwriting it
	with posixpath (#1953)."

	| bound modules posixpath |
	bound := self @env0:dynamicInstVarAt: #path.
	bound == nil ifFalse: [^ bound].
	modules := sys modules.
	posixpath := modules @env0:at: 'posixpath' ifAbsent: [
		(importlib @env0:___instance___) @env1:import_module: 'posixpath'].
	(modules @env0:includesKey: 'os.path') ifFalse: [
		modules @env0:at: 'os.path' put: posixpath].
	self ___pyAttrStore___: 'path' put: posixpath.
	^ posixpath

]

{ #category : 'Grail-System Configuration' }
os >> pathconf: aPath _: name [
	"os.pathconf(path, name) -- a limit of the file at path, which may be a
	descriptor.  EINVAL is about the name, so CPython leaves the path out of it."

	| path number fail |
	fail := [:errno |
		errno @env0:= 22
			ifTrue: [self ___signalErrno: errno]
			ifFalse: [self ___signalErrno: errno filename: path]].
	(self ___isDescriptorArgument___: aPath) ifTrue: [
		path := self ___fileDescriptorArgument___: aPath.
		number := self ___configurationName___: name in: #pathconf_names.
		^ self ___configurationLimit___: #fpathconf with: { path. number } ifFail: fail].
	path := self
		___fsPathChecked___: aPath
		for: 'pathconf'
		arg: 'path'
		accepting: self @env0:class ___pathOrDescriptorKinds.
	number := self ___configurationName___: name in: #pathconf_names.
	^ self ___configurationLimit___: #pathconf
		with: { CByteArray @env0:withAll: (self ___pathBytes___: path) nullTerminate: true. number }
		ifFail: fail

]

{ #category : 'Grail-Constants' }
os >> pathsep [
	^ self ___dataGlobalAt___: #pathsep

]

{ #category : 'Grail-Built-in Functions' }
os >> pipe [
	"os.pipe() -- (read end, write end) of a new pipe, neither inheritable
	(PEP 446).  Reading an empty one, or writing to a full one, waits as
	CPython's does while the other Python threads run (___awaitPipe___:for:)."

	| buffer fds |
	buffer := CByteArray @env0:gcMalloc: 8.
	self ___libc: #pipe with: { buffer }.
	fds := { buffer @env0:int32At: 0. buffer @env0:int32At: 4 }.
	fds @env0:do: [:each |
		self @env0:class ___openFds @env0:add: each.
		self @env0:class ___pipeFds @env0:add: each.
		self set_inheritable: each _: false].
	^ tuple @env0:withAll: fds

]

{ #category : 'Grail-Built-in Functions' }
os >> pipe2: flags [
	"os.pipe2(flags) -- (read end, write end) of a new pipe, with flags set on
	both.  Unlike os.pipe's they are inheritable unless flags has O_CLOEXEC."

	| buffer number |
	number := self ___asCInt: flags.
	buffer := CByteArray @env0:gcMalloc: 8.
	self ___libc: #pipe2 with: { buffer. number }.
	^ tuple @env0:withAll: (#(0 4) @env0:collect: [:offset |
		self ___newDescriptor___: (buffer @env0:int32At: offset) isPipe: true])

]

{ #category : 'Grail-Built-in Functions' }
os >> posix_fadvise: fd _: offset _: length _: advice [
	"os.posix_fadvise(fd, offset, length, advice) -- how a part of a file will
	be read.  It answers the errno rather than setting it."

	| n start size errno |
	n := self ___asCInt: fd.
	start := self ___offset___: offset.
	size := self ___offset___: length.
	errno := self ___asCInt: advice.
	errno := self ___libc: #posix_fadvise with: { self ___fd: n. start. size. errno }.
	errno @env0:= 0 ifFalse: [^ self ___signalErrno: errno].
	^ None

]

{ #category : 'Grail-Built-in Functions' }
os >> posix_fallocate: fd _: offset _: length [
	"os.posix_fallocate(fd, offset, length) -- make sure the disk has room for a
	part of a file.  It answers the errno rather than setting it."

	| n start size errno |
	n := self ___asCInt: fd.
	start := self ___offset___: offset.
	size := self ___offset___: length.
	errno := self ___libc: #posix_fallocate with: { self ___fd: n. start. size }.
	errno @env0:= 0 ifFalse: [^ self ___signalErrno: errno].
	^ None

]

{ #category : 'Grail-File Descriptors' }
os >> pread: fd _: length _: offset [
	"os.pread(fd, length, offset) -- at most length bytes from offset on,
	leaving the descriptor's own position where it is."

	| n count start |
	n := self ___fd: fd.
	count := length ___asIndex___.
	start := self ___offset___: offset.
	count @env0:< 0 ifTrue: [^ self ___signalErrno: 22].
	^ self ___pread___: n count: count at: start flags: 0

]

{ #category : 'Grail-File Descriptors' }
os >> preadv: fd _: buffers _: offset [
	"os.preadv(fd, buffers, offset) -- os.readv from offset on, leaving the
	descriptor's own position where it is."

	^ self preadv: fd _: buffers _: offset _: 0

]

{ #category : 'Grail-File Descriptors' }
os >> preadv: fd _: buffers _: offset _: flags [
	"os.preadv(fd, buffers, offset, flags).  macOS has no flags."

	| start how parts n |
	start := self ___offset___: offset.
	how := self ___asCInt: flags.
	parts := self ___bufferSequence___: buffers
		for: 'preadv2()'.
	(self ___vectorFlags___: how for: 'preadv2') ifFalse: [^ nil].
	n := self ___fd: fd.
	self ___refuseVectorOf___: parts ifEmpty: [^ 0].
	(how @env0:= 0 and: [start @env0:= -1 and: [self @env0:class ___isDarwin @env0:not]])
		ifTrue: [^ self readv: n _: parts].
	^ self ___scatter___: parts reading: [:count |
		self ___pread___: n count: count at: start flags: how]

]

{ #category : 'Grail-Built-in Functions' }
os >> process_cpu_count [
	"os.process_cpu_count() (3.13) — the CPUs THIS process may use.  CPython
	reads the affinity mask where the OS has one and otherwise answers
	cpu_count(); a gem has no affinity mask, so it is cpu_count().
	concurrent.futures' ThreadPoolExecutor sizes its default pool from it."

	^ self cpu_count

]

{ #category : 'Grail-Environment Variables' }
os >> putenv: name _: value [
	"os.putenv(name, value) -- setenv(3).  os.environ does not show it: its copy is
	made before the first change."

	PyProcessEnvironment @env0:___posixEnviron___.
	PyProcessEnvironment @env0:___envRawPut___: name value: value.
	^ None

]

{ #category : 'Grail-File Descriptors' }
os >> pwrite: fd _: data _: offset [
	"os.pwrite(fd, data, offset) -- write data at offset, leaving the
	descriptor's own position where it is."

	| contents |
	contents := ByteArray ___bytesOfBuffer___: data.
	^ self ___pwrite___: (self ___fd: fd) contents: contents
		at: (self ___offset___: offset) flags: 0

]

{ #category : 'Grail-File Descriptors' }
os >> pwritev: fd _: buffers _: offset [
	"os.pwritev(fd, buffers, offset) -- os.writev at offset, leaving the
	descriptor's own position where it is."

	^ self pwritev: fd _: buffers _: offset _: 0

]

{ #category : 'Grail-File Descriptors' }
os >> pwritev: fd _: buffers _: offset _: flags [
	"os.pwritev(fd, buffers, offset, flags).  macOS has no flags."

	| start how parts contents n |
	start := self ___offset___: offset.
	how := self ___asCInt: flags.
	parts := self ___bufferSequence___: buffers for: 'pwritev()'.
	(self ___vectorFlags___: how for: 'pwritev2') ifFalse: [^ nil].
	contents := self ___gather___: parts.
	n := self ___fd: fd.
	self ___refuseVectorOf___: parts ifEmpty: [^ 0].
	(how @env0:= 0 and: [start @env0:= -1 and: [self @env0:class ___isDarwin @env0:not]])
		ifTrue: [^ self write: n _: contents].
	^ self ___pwrite___: n contents: contents at: start flags: how

]

{ #category : 'Grail-File Descriptors' }
os >> read: fd _: size [
	"os.read(fd, n) -- at most n bytes, and b'' at end of file.  A negative n
	is EINVAL, as in CPython 3.14."

	| n count buffer got |
	n := self ___fd: fd.
	count := size ___asIndex___.
	count @env0:< 0 ifTrue: [^ self ___signalErrno: 22].
	self ___awaitPipe___: n for: 1.
	buffer := CByteArray @env0:gcMalloc: (count @env0:max: 1).
	got := self ___libc: #read with: { n. buffer. count }.
	got @env0:= 0 ifTrue: [^ ByteArray @env0:new].
	^ buffer @env0:byteArrayFrom: 0 numBytes: got

]

{ #category : 'Grail-File Descriptors' }
os >> readinto: fd _: aBuffer [
	"os.readinto(fd, buffer) -- read into a writable buffer (a bytearray, a
	memoryview, or an array.array), answering how many bytes arrived.  _pyio.FileIO reads
	this way, into a memoryview SLICE of its result, so the bytes land at the
	view's own offset in the source."

	| n |
	n := self ___fd: fd.
	^ self ___withWritableWindowOf: aBuffer argument: 2 do: [:window |
		| target offset length buffer got |
		target := window @env0:at: 1.
		offset := window @env0:at: 2.
		length := window @env0:at: 3.
		self ___awaitPipe___: n for: 1.
		buffer := CByteArray @env0:gcMalloc: (length @env0:max: 1).
		got := self ___libc: #read with: { n. buffer. length }.
		got @env0:> 0 ifTrue: [
			target @env0:replaceFrom: offset @env0:+ 1
				to: offset @env0:+ got
				with: (buffer @env0:byteArrayFrom: 0 numBytes: got)
				startingAt: 1].
		got]

]

{ #category : 'Grail-Filesystem' }
os >> readlink: aPath [
	"os.readlink(path)."

	^ self ___readlink___: aPath in: self @env0:class ___atCwd___

]

{ #category : 'Grail-File Descriptors' }
os >> readv: fd _: buffers [
	"os.readv(fd, buffers) -- read into each of buffers in turn, answering how
	many bytes came."

	| parts n |
	parts := self ___bufferSequence___: buffers for: 'readv()'.
	n := self ___fd: fd.
	self ___refuseVectorOf___: parts ifEmpty: [^ 0].
	^ self ___scatter___: parts reading: [:count | self read: n _: count]

]

{ #category : 'Grail-File and Directory Operations' }
os >> remove: aPath [
	"os.remove(path) — remove a file.

	Raises FileNotFoundError (an OSError subclass, so existing ``except
	OSError'' handlers are unaffected) when the file is absent, which is what
	CPython raises and what callers actually test for -- test.support's
	os_helper.unlink() swallows exactly FileNotFoundError/NotADirectoryError
	and would otherwise propagate a bare OSError out of every cleanup."

	| result path |
	path := self ___fsPathChecked___: aPath for: 'remove' arg: 'path'.
	"A path the primitive would expand, or that is too long for it, is
	unlink(2)'s (___pathNeedsLibc___:).  BEFORE the existence check below,
	whose answer would not matter: the primitive removed whatever the
	expansion named."
	(self ___pathNeedsLibc___: path) ifTrue: [
		self ___libc: #unlink with: { self ___cPathFor: path }
			ifFail: [:errno | ^ self ___signalErrno: errno filename: path].
		^ None].
	"lstat, not exists: ``exists'' FOLLOWS a symlink, so a DANGLING one -- a
	link whose target is gone, which is legal and which os.symlink can create
	deliberately -- looked absent and raised FileNotFoundError instead of being
	unlinked.  CPython removes the LINK, and never consults the target at all."
	self ___statOrSignal___: path isLstat: true.
	result := GsFile @env0:removeServerFile: (self ___primPath___: path).
	result == nil ifTrue: [^ self ___signalFileNotRemoved: path].
	^ None

]

{ #category : 'Grail-File and Directory Operations' }
os >> rename: anOldPath _: aNewPath [
	"os.rename(old, new) — rename a file or directory.

	The primitive answers 0 on success and the errno on failure.  This used to
	test only for nil, which it answers for neither, so a rename that FAILED
	returned normally: renaming a file that did not exist moved nothing and
	said nothing, and pathlib's Path.rename inherited it."

	| result oldPath newPath |
	oldPath := self ___fsPathChecked___: anOldPath for: 'rename' arg: 'src'.
	newPath := self ___fsPathChecked___: aNewPath for: 'rename' arg: 'dst'.
	"Either end the primitive cannot take as written makes it rename(2)'s: a rename can
	destroy the destination as surely as remove does, and an expanded SOURCE
	renames a file the caller never named (___pathNeedsLibc___:)."
	((self ___pathNeedsLibc___: oldPath) or: [self ___pathNeedsLibc___: newPath])
		ifTrue: [
			self ___libc: #rename
				with: { self ___cPathFor: oldPath. self ___cPathFor: newPath }
				ifFail: [:errno | ^ self ___signalErrno: errno filename: oldPath filename2: newPath].
			^ None].
	result := GsFile @env0:renameFileOnServer: (self ___primPath___: oldPath) to: (self ___primPath___: newPath).
	result == 0 ifTrue: [^ None].
	(result @env0:isKindOf: SmallInteger) ifFalse: [
		^ OSError ___signal___: (self @env0:class ___renameFailedMessage: oldPath to: newPath)].
	^ self ___signalErrno: result filename: oldPath filename2: newPath

]

{ #category : 'Grail-File and Directory Operations' }
os >> replace: aSource _: aDestination [
	"os.replace(src, dst).  On POSIX this is rename(2) itself, which already
	replaces an existing destination -- CPython's posixmodule makes the same
	call for both.  pathlib's Path.replace and Path.move reach os through it."

	^ self rename: aSource _: aDestination

]

{ #category : 'Grail-File and Directory Operations' }
os >> rmdir: aPath [
	"os.rmdir(path) — remove a directory."

	| result path |
	path := self ___fsPathChecked___: aPath for: 'rmdir' arg: 'path'.
	(self ___pathNeedsLibc___: path) ifTrue: [
		self ___libc: #rmdir with: { self ___cPathFor: path }
			ifFail: [:errno | ^ self ___signalErrno: errno filename: path].
		^ None].
	result := GsFile @env0:removeServerDirectory: (self ___primPath___: path).
	result == nil ifTrue: [^ self ___signalDirectoryNotRemoved: path].
	^ None

]

{ #category : 'Grail-Built-in Functions' }
os >> scandir [
	"os.scandir() -- 0-arg form, the current directory."

	^ self _scandir: { } kw: nil

]

{ #category : 'Grail-File and Directory Operations' }
os >> scandir: aPath [
	"os.scandir(path) -- 1-arg fast path."

	^ self _scandir: { aPath } kw: nil

]

{ #category : 'Grail-Built-in Functions' }
os >> sched_getaffinity: pid [
	"os.sched_getaffinity(pid) -- the set of processors pid may run on; 0 is
	this process.  The mask has a bit for each of 32,768."

	| mask cpus |
	mask := CByteArray @env0:gcMalloc: 4096.
	mask @env0:memset: 0 from: 0 to: 4095.
	self ___libc: #sched_getaffinity with: { self ___asCInt: pid. 4096. mask }.
	cpus := set ___new___.
	0 @env0:to: 4095 do: [:i | | byte |
		byte := mask @env0:uint8At: i.
		byte @env0:= 0 ifFalse: [
			0 @env0:to: 7 do: [:bit |
				(byte @env0:bitAnd: (1 @env0:bitShift: bit)) @env0:= 0
					ifFalse: [cpus add: (i @env0:* 8) @env0:+ bit]]]].
	^ cpus

]

{ #category : 'Grail-Built-in Functions' }
os >> sched_getparam: pid [
	"os.sched_getparam(pid) -- the scheduling parameters of pid; 0 is this
	process.  The struct is one int, the priority."

	| param |
	param := CByteArray @env0:gcMalloc: 64.
	self ___libc: #sched_getparam with: { self ___asCInt: pid. param }.
	^ PySchedParam __new__: (param @env0:int32At: 0)

]

{ #category : 'Grail-Built-in Functions' }
os >> sched_getscheduler: pid [
	"os.sched_getscheduler(pid) -- the scheduling policy of pid; 0 is this
	process."

	^ self ___libc: #sched_getscheduler with: { self ___asCInt: pid }

]

{ #category : 'Grail-Built-in Functions' }
os >> sched_rr_get_interval: pid [
	"os.sched_rr_get_interval(pid) -- the seconds SCHED_RR lets pid run at a
	time; 0 is this process."

	| time |
	time := CByteArray @env0:gcMalloc: 16.
	self ___libc: #sched_rr_get_interval with: { self ___asCInt: pid. time }.
	^ (time @env0:int64At: 0) @env0:asFloat @env0:+ ((time @env0:int64At: 8) @env0:/ 1.0e9)

]

{ #category : 'Grail-Built-in Functions' }
os >> sched_setaffinity: pid _: mask [
	"os.sched_setaffinity(pid, mask) -- let pid run on the processors mask
	iterates over, and no other; 0 is this process.  The errors are those of
	os_sched_setaffinity_impl (Modules/posixmodule.c)."

	| n cpus size bits |
	n := self ___asCInt: pid.
	cpus := (Array @env0:withAll: (list __new__: mask)) @env0:collect: [:each | | cpu |
		each ___hasIndexDunder___ ifFalse: [
			TypeError ___signal___: 'expected an iterator of ints, but iterator yielded '
				@env0:, (builtins instance type: each) __repr__].
		cpu := each ___asIndex___.
		cpu @env0:< 0 ifTrue: [ValueError ___signal___: 'negative CPU number'].
		cpu @env0:> 2147483646 ifTrue: [
			OverflowError ___signal___: (cpu @env0:> 9223372036854775807
				ifTrue: ['Python int too large to convert to C long']
				ifFalse: ['CPU number too large'])].
		cpu].
	"As CPython's mask: 64 processors, doubled until the largest number fits."
	size := 8.
	cpus @env0:do: [:cpu | [size @env0:* 8 @env0:<= cpu] @env0:whileTrue: [size := size @env0:* 2]].
	bits := CByteArray @env0:gcMalloc: size.
	bits @env0:memset: 0 from: 0 to: size @env0:- 1.
	cpus @env0:do: [:cpu | | at |
		at := cpu @env0:// 8.
		bits @env0:uint8At: at
			put: ((bits @env0:uint8At: at) @env0:bitOr: (1 @env0:bitShift: cpu @env0:\\ 8))].
	self ___libc: #sched_setaffinity with: { n. size. bits }.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
os >> sched_setparam: pid _: param [
	"os.sched_setparam(pid, param) -- give pid the priority of param, a
	sched_param; 0 is this process."

	| n |
	n := self ___asCInt: pid.
	self ___libc: #sched_setparam with: { n. self ___schedParam___: param }.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
os >> sched_setscheduler: pid _: policy _: param [
	"os.sched_setscheduler(pid, policy, param) -- give pid a scheduling policy
	and the priority of param, a sched_param; 0 is this process."

	| n p |
	n := self ___asCInt: pid.
	p := self ___asCInt: policy.
	self ___libc: #sched_setscheduler with: { n. p. self ___schedParam___: param }.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
os >> sched_yield [
	"os.sched_yield() -- let another process run."

	self ___libc: #sched_yield with: #().
	^ None

]

{ #category : 'Grail-Constants' }
os >> sep [
	^ self ___dataGlobalAt___: #sep

]

{ #category : 'Grail-File Descriptors' }
os >> set_blocking: fd _: blocking [
	"os.set_blocking(fd, blocking) -- clear or set O_NONBLOCK.  It writes, so
	fd must be one this session may use (___fd:)."

	| n wanted flags new |
	n := self ___asCInt: fd.
	wanted := blocking ___isTruthy___.
	n := self ___fd: n.
	flags := self ___descriptorFlags___: n.
	new := wanted
		ifTrue: [flags @env0:bitAnd: self ___nonblockFlag___ @env0:bitInvert]
		ifFalse: [flags @env0:bitOr: self ___nonblockFlag___].
	new @env0:= flags ifFalse: [self ___libc: #fcntl with: { n. 4. #'int32'. new }].
	^ None

]

{ #category : 'Grail-File Descriptors' }
os >> set_inheritable: fd _: inheritable [
	"os.set_inheritable(fd, inheritable) -- clear or set FD_CLOEXEC (1) with
	fcntl(F_GETFD) and fcntl(F_SETFD), as CPython does where it has no ioctl
	for it.  inheritable is a C int, as CPython's converter takes it.  Unlike
	get_inheritable this writes, so fd must be one this session may use
	(___fd:), as os.close's must: the gem's own descriptors are not Python's
	to hand to a child."

	| n flag flags wanted |
	"Both arguments convert before the descriptor is looked at, as CPython's
	converter runs first: set_inheritable(-1, 'x') is the TypeError."
	n := self ___asCInt: fd.
	flag := self ___asCInt: inheritable.
	n := self ___fd: n.
	flags := self ___libc: #fcntl with: { n. 1. #'int32'. 0 }.
	wanted := flag @env0:= 0
		ifTrue: [flags @env0:bitOr: 1]
		ifFalse: [flags @env0:bitAnd: 1 @env0:bitInvert].
	wanted @env0:= flags ifTrue: [^ None].
	self ___libc: #fcntl with: { n. 2. #'int32'. wanted }.
	flag @env0:= 0
		ifTrue: [self @env0:class ___inheritableFds___ @env0:remove: n ifAbsent: []]
		ifFalse: [self @env0:class ___inheritableFds___ @env0:add: n].
	^ None

]

{ #category : 'Grail-File and Directory Operations' }
os >> stat: aPath [
	"os.stat(path) -- get file status.  An integer, or anything else with
	__index__, is a file DESCRIPTOR, as CPython's os.stat takes it."

	| path |
	(self ___isDescriptorArgument___: aPath) ifTrue: [
		path := self ___fileDescriptorArgument___: aPath.
		^ self ___statOfDescriptor___: path
			ifFail: [:errno | self ___signalErrno: errno filename: path]].
	path := self ___fsPathChecked___: aPath for: 'stat' arg: 'path'
		accepting: self @env0:class ___pathOrDescriptorKinds.
	^ self ___statOfPath___: path isLstat: false

]

{ #category : 'Grail-Built-in Functions' }
os >> strerror: code [
	"os.strerror(code) -- libc's own strerror(), so the text is the platform's.
	Darwin and Linux word some errnos differently, and a table here would be
	right on one of them."

	^ self @env0:class ___strerrorCallout @env0:callWith: { self ___asCInt: code }

]

{ #category : 'Grail-File and Directory Operations' }
os >> symlink: src _: dst [
	"os.symlink(src, dst) -- create dst as a symbolic link to src.

	src is NOT required to exist: a dangling symlink is legal in POSIX and in
	CPython, and shutil/test code creates them deliberately.

	symlink(2) through libc, with both paths' exact bytes (___cPathFor:), so a
	name that is not UTF-8 is reachable.  This ran ``ln -s'' through the
	shell, which could not carry such a name and reported no status, so the
	errors CPython raises had to be predicted beforehand; the system call
	reports its own errno, which is raised as CPython raises it, naming both
	paths."

	| srcPath dstPath |
	srcPath := self ___fsPathChecked___: src for: 'symlink' arg: 'src'.
	dstPath := self ___fsPathChecked___: dst for: 'symlink' arg: 'dst'.
	self ___libc: #symlink
		with: { self ___cPathFor: srcPath. self ___cPathFor: dstPath }
		ifFail: [:errno | ^ self ___signalErrno: errno filename: srcPath filename2: dstPath].
	^ None

]

{ #category : 'Grail-Built-in Functions' }
os >> sync [
	"os.sync() -- write what the system has buffered to its disks."

	self ___libc: #sync with: #().
	^ None

]

{ #category : 'Grail-System Configuration' }
os >> sysconf: name [
	"os.sysconf(name) -- a system limit, -1 when there is none."

	^ self ___configurationLimit___: #sysconf
		with: { self ___configurationName___: name in: #sysconf_names }

]

{ #category : 'Grail-Process Management' }
os >> system: command [
	"os.system(command) -- run command in /bin/sh, with this program's standard
	streams, and answer its wait status, as system(3) does."

	| result |
	result := PyProcessSpawner
		___start___: { PyProcessSpawner ___cString___: '/bin/sh' }
		argv: { PyProcessSpawner ___cString___: 'sh'.
			PyProcessSpawner ___cString___: '-c'.
			PyProcessSpawner ___cString___: command }
		env: nil cwd: nil umask: -1 streams: #(-1 -1 -1) keep: #() closing: false
		options: { None. false. false. nil. #(). None }.
	(result @env0:at: 1) == nil ifTrue: [^ self ___signalErrno: (result @env0:at: 2)].
	^ PyProcessSignals @env0:___waitAsSystem___: [
		(self waitpid: (result @env0:at: 1) _: 0) @env0:at: 2]

]

{ #category : 'Grail-File Descriptors' }
os >> tcgetpgrp: fd [
	"os.tcgetpgrp(fd) -- the foreground process group of the terminal fd is."

	^ self ___libc: #tcgetpgrp with: { self ___asCInt: fd }

]

{ #category : 'Grail-Built-in Functions' }
os >> times [
	"os.times() (Modules/posixmodule.c, os_times_impl): times(2)'s user and
	system time of this process and of its children, and the elapsed real
	time, each in seconds -- clock ticks over sysconf(_SC_CLK_TCK), as
	_PyTime_GetTicksPerSecond reads it (Python/fileutils.c).  Grail had no
	os.times at all."

	| process elapsed ticks |
	process := CByteArray @env0:gcMalloc: 32.
	elapsed := self ___libc: #times with: { process }.
	ticks := (self ___libc: #sysconf with: { self @env0:class ___clockTicksSysconfName }) @env0:asFloat.
	^ PyTimesResult
		@env0:___sequence___: ((#(0 8 16 24) @env0:collect: [:offset | (process @env0:int64At: offset) @env0:/ ticks])
			@env0:, { elapsed @env0:/ ticks })
		named: nil

]

{ #category : 'Grail-File Descriptors' }
os >> ttyname: fd [
	"os.ttyname(fd) -- the terminal device fd is open on.  Any descriptor, for
	this only reads."

	| buffer errno |
	buffer := CByteArray @env0:gcMalloc: 1024.
	errno := (self @env0:class ___fdCallouts @env0:at: #ttyname_r)
		@env0:callWith: { self ___asCInt: fd. buffer. 1024 }.
	errno @env0:= 0 ifFalse: [^ self ___signalErrno: errno].
	^ self ___nameIn___: buffer at: 0

]

{ #category : 'Grail-Built-in Functions' }
os >> umask: aMask [

	"os.umask(mask) (Modules/posixmodule.c, os_umask_impl): set the
	process's file-mode creation mask and answer the previous one, as
	umask(2) does.  Grail had no os.umask, so CPython's test_pathlib, which
	brackets its mode tests with ``old_mask = os.umask(0)'' ...
	``os.umask(old_mask)'', could not run them (#2903).

	The mask is a C int as CPython's argument conversion reads it.  mode_t
	is narrower than the C int -- 16 bits on Darwin -- so it is handed over
	as its low 32 bits and the answer is read as 16, which every mask the
	kernel keeps fits."

	| mask |

	mask := self ___asCInt: aMask.
	^ ((self @env0:class ___fdCallouts @env0:at: #umask)
		@env0:callWith: { mask @env0:bitAnd: 16rFFFFFFFF }) @env0:bitAnd: 16rFFFF

]

{ #category : 'Grail-Built-in Functions' }
os >> uname [

	"os.uname() (Modules/posixmodule.c, os_uname_impl): the five names uname(2)
	fills in, each decoded as a filesystem name, in a posix.uname_result.
	Grail had no os.uname, so CPython's platform.uname() could not run."

	| names length |

	names := CByteArray @env0:gcMalloc: 6 * 256.
	self ___libc: #uname with: { names }.
	length := self @env0:class ___utsnameFieldLength.
	^ PyUnameResult
		@env0:___sequence___: ((0 @env0:to: 4) @env0:collect: [:index |
			self ___nameIn___: names at: index * length])
		named: nil

]

{ #category : 'Grail-File and Directory Operations' }
os >> unlink: path [
	"os.unlink(path) — remove a file.  Semantically identical to remove() in
	CPython, and the spelling test.support.os_helper uses to clean up after
	itself.

	Its absence had two visible consequences.  Every vendored test that
	touched os_helper.TESTFN raised ``AttributeError: module has no attribute
	'unlink''' instead of cleaning up (7 such errors in test.test_iter alone),
	AND it left the scratch file behind -- that is the origin of the stray
	``@test'' that kept appearing in the working tree.

	The path is checked here first, so that a refusal names unlink, as
	CPython's does."

	^ self remove: (self ___fsPathChecked___: path for: 'unlink' arg: 'path')

]

{ #category : 'Grail-Environment Variables' }
os >> unsetenv: name [
	"os.unsetenv(name) — remove an environment variable.  GemStone has no
	true ``remove'' for a gem environment variable, so clear it to nil
	(falling back to an empty string if the platform rejects nil).  numpy's
	_core init relies on this to undo a transient OPENBLAS_MAIN_FREE putenv."

	PyProcessEnvironment @env0:___posixEnviron___.
	PyProcessEnvironment @env0:___envRawRemove___: name.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
os >> urandom: size [
	"os.urandom(size) — size bytes from the OS CSPRNG.

	secrets already draws them, from GemStone's HostRandom, so this is that
	with CPython's argument checks.  urllib.request needs it at import: its
	digest-auth handler takes ``_randombytes = os.urandom'' for client
	nonces, and a missing name failed the whole module."

	| n |
	"___asIndex___ is CPython's Py_ssize_t conversion: an int, or __index__,
	 else TypeError naming the PYTHON type (not 'SmallDouble')."
	n := size ___asIndex___.
	"A Py_ssize_t, so a size past 2**63 either way is CPython's OverflowError
	 (Modules/posixmodule.c os_urandom_impl's Py_ssize_t argument).  It reached
	 HostRandom as an UNCATCHABLE OutOfRange that ended the process
	 (test_random SystemRandom test_randbytes)."
	(n @env0:between: (1 @env0:bitShift: 63) @env0:negated and: (1 @env0:bitShift: 63) @env0:- 1) ifFalse: [
		^ OverflowError ___signal___: 'Python int too large to convert to C ssize_t'].
	n @env0:< 0 ifTrue: [^ ValueError ___signal___: 'negative argument not allowed'].
	^ (secrets instance) token_bytes: n

]

{ #category : 'Grail-File and Directory Operations' }
os >> utime: aPath [
	"os.utime(path) -- 1-arg fast path: stamp both times with NOW.
	Delegates to _utime:kw: so there is one set of semantics."

	^ self _utime: { aPath } kw: nil

]

{ #category : 'Grail-File and Directory Operations' }
os >> utime: aPath _: times [
	"os.utime(path, times) -- 2-arg fast path.  Delegates to _utime:kw:."

	^ self _utime: { aPath . times } kw: nil

]

{ #category : 'Grail-Built-in Functions' }
os >> wait [
	"os.wait() -- waitpid(-1, 0): the next child to end."

	^ self waitpid: -1 _: 0

]

{ #category : 'Grail-Built-in Functions' }
os >> waitid: idtype _: id _: options [
	"os.waitid(idtype, id, options) -- what has happened to a child: it ended,
	or it stopped or went on, as options ask.  None with WNOHANG when nothing
	has.

	As waitpid does, it looks without reaping, and leaves the reaping of a
	child of subprocess's to the object that made it."

	| kind which opts events pause children |
	kind := self ___asCInt: idtype.
	which := self ___asCInt: id.
	opts := self ___asCInt: options.
	events := opts @env0:bitAnd: (((self ___waitOption___: #WEXITED)
		@env0:bitOr: (self ___waitOption___: #WSTOPPED))
		@env0:bitOr: (self ___waitOption___: #WCONTINUED)).
	pause := 1.
	"Another kind, Linux's P_PIDFD, says which child it was once something has
	happened.  What the system refuses, it refuses here: an unknown kind, or no
	event to wait for.  Options of 0 go to it as they are, because macOS takes
	WNOHANG alone."
	(events @env0:= 0 or: [(kind @env0:between: 0 and: 2) @env0:not]) ifTrue: [
		[true] @env0:whileTrue: [ | info |
			info := self ___waitid___: kind id: which
				options: (opts @env0:= 0 ifTrue: [0] ifFalse: [
					(opts @env0:bitOr: 1) @env0:bitOr: (self ___waitOption___: #WNOWAIT)]).
			info == nil ifFalse: [
				^ self waitid: 1 _: (info @env0:at: 1) _: opts].
			(opts @env0:bitAnd: 1) @env0:= 0 ifFalse: [^ None].
			PyProcessSignals @env0:___sleep___: pause.
			pause := (pause @env0:* 2) @env0:min: 8]].
	[true] @env0:whileTrue: [
		children := self ___childrenFor___: (kind @env0:= 0 ifTrue: [-1]
			ifFalse: [kind @env0:= 1 ifTrue: [which] ifFalse: [which @env0:negated]]).
		children @env0:isEmpty ifTrue: [ | info |
			(kind @env0:= 1 and: [which @env0:> 0])
				ifFalse: [^ self ___signalErrno: 10 ].
			info := self ___waitid___: 1 id: which options: (opts @env0:bitOr: 1).
			info == nil ifFalse: [^ info]].
		children @env0:do: [:each | | info |
			info := self ___waitid___: 1 id: each ___pid___
				options: ((events @env0:bitOr: 1) @env0:bitOr: (self ___waitOption___: #WNOWAIT)).
			info == nil ifFalse: [
				(opts @env0:bitAnd: (self ___waitOption___: #WNOWAIT)) @env0:= 0 ifTrue: [
					"CLD_EXITED, CLD_KILLED and CLD_DUMPED are 1, 2 and 3."
					(info @env0:at: 5) @env0:<= 3
						ifTrue: [each ___waitStatus___: 0]
						ifFalse: [
							self ___waitid___: 1 id: each ___pid___ options: ((events
								@env0:bitAnd: (self ___waitOption___: #WEXITED) @env0:bitInvert)
								@env0:bitOr: 1)]].
				^ info]].
		(opts @env0:bitAnd: 1) @env0:= 0 ifFalse: [^ None].
		PyProcessSignals @env0:___sleep___: pause.
		pause := (pause @env0:* 2) @env0:min: 8]

]

{ #category : 'Grail-Process Management' }
os >> waitpid: pid _: options [
	"os.waitpid(pid, options) -- (pid, status) of a child that has ended, which
	is then forgotten.

	waitpid(-1) looks at the children Python made in this session, rather than
	asking for whichever child ended: a linked gem has children of its own, and
	whoever started one waits for it.

	Waiting is a poll with a pause, so that the other Python threads run
	(___awaitPipe___:for: says why)."

	| which opts pause children got status |
	which := self ___asCInt: pid.
	opts := self ___asCInt: options.
	(opts @env0:bitAnd: (self ___waitOption___: #options)) @env0:= opts
		ifFalse: [^ self ___signalErrno: 22].
	pause := 1.
	[true] @env0:whileTrue: [
		children := self ___childrenFor___: which.
		children @env0:isEmpty ifTrue: [
			which @env0:> 0 ifFalse: [^ self ___signalErrno: 10 ].
			status := self ___waitOtherChild___: which options: opts.
			status == nil ifFalse: [^ status]].
		children @env0:do: [:each |
			got := each ___pid___.
			status := each ___waitStatus___: opts.
			status == nil ifFalse: [^ tuple @env0:withAll: { got. status }]].
		(opts @env0:bitAnd: 1) @env0:= 0 ifFalse: [^ tuple @env0:withAll: #(0 0)].
		PyProcessSignals @env0:___sleep___: pause.
		pause := (pause @env0:* 2) @env0:min: 8]

]

{ #category : 'Grail-Process Management' }
os >> waitstatus_to_exitcode: status [
	"os.waitstatus_to_exitcode(status) -- the exit code, or the negated number
	of the signal that ended the process."

	| s |
	s := self ___asCInt: status.
	(self WIFEXITED: s) ifTrue: [^ self WEXITSTATUS: s].
	(self WIFSIGNALED: s) ifTrue: [^ (self WTERMSIG: s) @env0:negated].
	(self WIFSTOPPED: s) ifTrue: [
		^ ValueError ___signal___: ('process stopped by delivery of signal '
			@env0:, (self WSTOPSIG: s) @env0:printString)].
	^ ValueError ___signal___: ('invalid wait status: ' @env0:, s @env0:printString)

]

{ #category : 'Grail-File and Directory Operations' }
os >> walk: aTop [
	"os.walk(top) -- 1-arg fast path.  Delegates to _walk:kw:."

	^ self _walk: { aTop } kw: nil

]

{ #category : 'Grail-File and Directory Operations' }
os >> walk: aTop _: topdown [
	"os.walk(top, topdown) -- 2-arg fast path.  Delegates to _walk:kw:."

	^ self _walk: { aTop. topdown } kw: nil

]

{ #category : 'Grail-Process Management' }
os >> WCOREDUMP: status [
	"os.WCOREDUMP(status) -- whether the process left a core dump."

	| s |
	s := self ___asCInt: status.
	^ (s @env0:bitAnd: 128) @env0:~= 0

]

{ #category : 'Grail-Process Management' }
os >> WEXITSTATUS: status [
	"os.WEXITSTATUS(status) -- the exit code."

	| s |
	s := self ___asCInt: status.
	^ (s @env0:bitShift: -8) @env0:bitAnd: 255

]

{ #category : 'Grail-Process Management' }
os >> WIFCONTINUED: status [
	"os.WIFCONTINUED(status) -- whether the process went on after a stop."

	| s |
	s := self ___asCInt: status.
	^ self @env0:class ___isDarwin
		ifTrue: [((s @env0:bitAnd: 127) @env0:= 127) @env0:and: [(s @env0:bitShift: -8) @env0:= 19]]
		ifFalse: [s @env0:= 16rFFFF]

]

{ #category : 'Grail-Process Management' }
os >> WIFEXITED: status [
	"os.WIFEXITED(status) -- whether the process exited."

	| s |
	s := self ___asCInt: status.
	^ (s @env0:bitAnd: 127) @env0:= 0

]

{ #category : 'Grail-Process Management' }
os >> WIFSIGNALED: status [
	"os.WIFSIGNALED(status) -- whether a signal ended the process."

	| s |
	s := self ___asCInt: status.
	^ ((s @env0:bitAnd: 127) @env0:between: 1 and: 126)

]

{ #category : 'Grail-Process Management' }
os >> WIFSTOPPED: status [
	"os.WIFSTOPPED(status) -- whether a signal stopped the process.  Darwin's <sys/wait.h>
	tells a stop from a continue by the signal, Linux's by the whole word."

	| s |
	s := self ___asCInt: status.
	^ self @env0:class ___isDarwin
		ifTrue: [((s @env0:bitAnd: 127) @env0:= 127) @env0:and: [(s @env0:bitShift: -8) @env0:~= 19]]
		ifFalse: [(s @env0:bitAnd: 255) @env0:= 127]

]

{ #category : 'Grail-File Descriptors' }
os >> write: fd _: data [
	"os.write(fd, data) -- one write(2), answering how many bytes it took.

	data is any buffer, as CPython's ``y*'' converter reads one: bytes,
	bytearray, a memoryview, an array.array, a ctypes value.  Only bytes,
	bytearray and memoryview were taken, so _pyio's FileIO, which hands its
	argument straight to os.write, refused an array (test_io PyIOTest
	test_array_writes)."

	| n contents |
	n := self ___fd: fd.
	contents := (data @env0:isKindOf: ByteArray)
		ifTrue: [data]
		ifFalse: [ByteArray ___bytesOfBuffer___: data].
	contents @env0:isEmpty ifTrue: [^ self ___libc: #write with: { n. nil. 0 }].
	(self ___waitsOnPipe___: n for: 4) ifTrue: [^ self ___writePipe___: n contents: contents].
	^ self ___libc: #write
		with: { n. CByteArray @env0:withAll: contents nullTerminate: false. contents @env0:size }

]

{ #category : 'Grail-File Descriptors' }
os >> writev: fd _: buffers [
	"os.writev(fd, buffers) -- write each of buffers in turn, as one write."

	| parts n contents |
	parts := self ___bufferSequence___: buffers for: 'writev()'.
	contents := self ___gather___: parts.
	n := self ___fd: fd.
	self ___refuseVectorOf___: parts ifEmpty: [^ 0].
	^ self write: n _: contents

]

{ #category : 'Grail-Process Management' }
os >> WSTOPSIG: status [
	"os.WSTOPSIG(status) -- the signal that stopped the process."

	| s |
	s := self ___asCInt: status.
	^ self @env0:class ___isDarwin
		ifTrue: [s @env0:bitShift: -8]
		ifFalse: [(s @env0:bitShift: -8) @env0:bitAnd: 255]

]

{ #category : 'Grail-Process Management' }
os >> WTERMSIG: status [
	"os.WTERMSIG(status) -- the signal that ended the process."

	| s |
	s := self ___asCInt: status.
	^ s @env0:bitAnd: 127

]

"""os's constants, its confstr, pathconf and sysconf name tables, and the
functions that read them (#3615).

The numbers are CPython 3.14's, from macOS and from Linux.  O_DIRECTORY,
O_DIRECT, O_NOFOLLOW and O_TMPFILE differ between Linux's architectures and are
OsFileDescriptorsTestCase's to check.  OsConstantsTestCase compares every row.
"""

import os
import sys
import warnings

r = {}


def check(label, fn):
    r[label] = outcome(fn)


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return [type(e).__name__, str(e)]


BOTH = dict(
    CLD_CONTINUED=6, CLD_DUMPED=3, CLD_EXITED=1, CLD_KILLED=2, CLD_STOPPED=5, CLD_TRAPPED=4,
    EX_CANTCREAT=73, EX_CONFIG=78, EX_DATAERR=65, EX_IOERR=74, EX_NOHOST=68, EX_NOINPUT=66,
    EX_NOPERM=77, EX_NOUSER=67, EX_OK=0, EX_OSERR=71, EX_OSFILE=72, EX_PROTOCOL=76,
    EX_SOFTWARE=70, EX_TEMPFAIL=75, EX_UNAVAILABLE=69, EX_USAGE=64, F_LOCK=1, F_OK=0,
    F_TEST=3, F_TLOCK=2, F_ULOCK=0, O_ACCMODE=3, O_RDONLY=0, O_RDWR=2, O_WRONLY=1,
    POSIX_SPAWN_CLOSE=1, POSIX_SPAWN_DUP2=2, POSIX_SPAWN_OPEN=0, PRIO_PGRP=1, PRIO_PROCESS=0,
    PRIO_USER=2, P_ALL=0, P_NOWAIT=1, P_NOWAITO=1, P_PGID=2, P_PID=1, P_WAIT=0, RTLD_LAZY=1,
    RTLD_NOW=2, R_OK=4, SCHED_RR=2, SEEK_CUR=1, SEEK_END=2, SEEK_SET=0, ST_NOSUID=2,
    ST_RDONLY=1, WEXITED=4, WNOHANG=1, WUNTRACED=2, W_OK=2, X_OK=1)

if sys.platform == 'darwin':
    ONLY = dict(
        NGROUPS_MAX=16, O_APPEND=8, O_ASYNC=64, O_CLOEXEC=16777216, O_CREAT=512, O_DSYNC=4194304,
        O_EVTONLY=32768, O_EXCL=2048, O_EXEC=1073741824, O_EXLOCK=32, O_FSYNC=128, O_NDELAY=4,
        O_NOCTTY=131072, O_NOFOLLOW_ANY=536870912, O_NONBLOCK=4, O_SEARCH=1074790400, O_SHLOCK=16,
        O_SYMLINK=2097152, O_SYNC=128, O_TRUNC=1024, PRIO_DARWIN_BG=4096, PRIO_DARWIN_NONUI=4097,
        PRIO_DARWIN_PROCESS=4, PRIO_DARWIN_THREAD=3, RTLD_GLOBAL=8, RTLD_LOCAL=4,
        RTLD_NODELETE=128, RTLD_NOLOAD=16, SCHED_FIFO=4, SCHED_OTHER=1, SEEK_DATA=4, SEEK_HOLE=3,
        TMP_MAX=308915776, WCONTINUED=16, WNOWAIT=32, WSTOPPED=8)
    CONFSTR = dict(
        CS_PATH=1, CS_XBS5_ILP32_OFF32_CFLAGS=20, CS_XBS5_ILP32_OFF32_LDFLAGS=21,
        CS_XBS5_ILP32_OFF32_LIBS=22, CS_XBS5_ILP32_OFF32_LINTFLAGS=23,
        CS_XBS5_ILP32_OFFBIG_CFLAGS=24, CS_XBS5_ILP32_OFFBIG_LDFLAGS=25,
        CS_XBS5_ILP32_OFFBIG_LIBS=26, CS_XBS5_ILP32_OFFBIG_LINTFLAGS=27,
        CS_XBS5_LP64_OFF64_CFLAGS=28, CS_XBS5_LP64_OFF64_LDFLAGS=29, CS_XBS5_LP64_OFF64_LIBS=30,
        CS_XBS5_LP64_OFF64_LINTFLAGS=31, CS_XBS5_LPBIG_OFFBIG_CFLAGS=32,
        CS_XBS5_LPBIG_OFFBIG_LDFLAGS=33, CS_XBS5_LPBIG_OFFBIG_LIBS=34,
        CS_XBS5_LPBIG_OFFBIG_LINTFLAGS=35)
    PATHCONF = dict(
        PC_ASYNC_IO=17, PC_CHOWN_RESTRICTED=7, PC_FILESIZEBITS=18, PC_LINK_MAX=1, PC_MAX_CANON=2,
        PC_MAX_INPUT=3, PC_NAME_MAX=4, PC_NO_TRUNC=8, PC_PATH_MAX=5, PC_PIPE_BUF=6, PC_PRIO_IO=19,
        PC_SYNC_IO=25, PC_VDISABLE=9, PC_MIN_HOLE_SIZE=27, PC_ALLOC_SIZE_MIN=16,
        PC_REC_INCR_XFER_SIZE=20, PC_REC_MAX_XFER_SIZE=21, PC_REC_MIN_XFER_SIZE=22,
        PC_REC_XFER_ALIGN=23, PC_SYMLINK_MAX=24)
    SYSCONF = dict(
        SC_2_CHAR_TERM=20, SC_2_C_BIND=18, SC_2_C_DEV=19, SC_2_FORT_DEV=21, SC_2_FORT_RUN=22,
        SC_2_LOCALEDEF=23, SC_2_SW_DEV=24, SC_2_UPE=25, SC_2_VERSION=17, SC_AIO_LISTIO_MAX=42,
        SC_AIO_MAX=43, SC_AIO_PRIO_DELTA_MAX=44, SC_ARG_MAX=1, SC_ASYNCHRONOUS_IO=28,
        SC_ATEXIT_MAX=107, SC_BC_BASE_MAX=9, SC_BC_DIM_MAX=10, SC_BC_SCALE_MAX=11,
        SC_BC_STRING_MAX=12, SC_CHILD_MAX=2, SC_CLK_TCK=3, SC_COLL_WEIGHTS_MAX=13,
        SC_DELAYTIMER_MAX=45, SC_EXPR_NEST_MAX=14, SC_FSYNC=38, SC_GETGR_R_SIZE_MAX=70,
        SC_GETPW_R_SIZE_MAX=71, SC_IOV_MAX=56, SC_JOB_CONTROL=6, SC_LINE_MAX=15,
        SC_LOGIN_NAME_MAX=73, SC_MAPPED_FILES=47, SC_MEMLOCK=30, SC_MEMLOCK_RANGE=31,
        SC_MEMORY_PROTECTION=32, SC_MESSAGE_PASSING=33, SC_MQ_OPEN_MAX=46, SC_MQ_PRIO_MAX=75,
        SC_NGROUPS_MAX=4, SC_NPROCESSORS_CONF=57, SC_NPROCESSORS_ONLN=58, SC_OPEN_MAX=5,
        SC_PAGESIZE=29, SC_PAGE_SIZE=29, SC_PASS_MAX=131, SC_PHYS_PAGES=200, SC_PRIORITIZED_IO=34,
        SC_PRIORITY_SCHEDULING=35, SC_REALTIME_SIGNALS=36, SC_RE_DUP_MAX=16, SC_RTSIG_MAX=48,
        SC_SAVED_IDS=7, SC_SEMAPHORES=37, SC_SEM_NSEMS_MAX=49, SC_SEM_VALUE_MAX=50,
        SC_SHARED_MEMORY_OBJECTS=39, SC_SIGQUEUE_MAX=51, SC_STREAM_MAX=26, SC_SYNCHRONIZED_IO=40,
        SC_THREADS=96, SC_THREAD_ATTR_STACKADDR=82, SC_THREAD_ATTR_STACKSIZE=83,
        SC_THREAD_DESTRUCTOR_ITERATIONS=85, SC_THREAD_KEYS_MAX=86,
        SC_THREAD_PRIORITY_SCHEDULING=89, SC_THREAD_PRIO_INHERIT=87, SC_THREAD_PRIO_PROTECT=88,
        SC_THREAD_PROCESS_SHARED=90, SC_THREAD_SAFE_FUNCTIONS=91, SC_THREAD_STACK_MIN=93,
        SC_THREAD_THREADS_MAX=94, SC_TIMERS=41, SC_TIMER_MAX=52, SC_TTY_NAME_MAX=101,
        SC_TZNAME_MAX=27, SC_VERSION=8, SC_XBS5_ILP32_OFF32=122, SC_XBS5_ILP32_OFFBIG=123,
        SC_XBS5_LP64_OFF64=124, SC_XBS5_LPBIG_OFFBIG=125, SC_XOPEN_CRYPT=108,
        SC_XOPEN_ENH_I18N=109, SC_XOPEN_LEGACY=110, SC_XOPEN_REALTIME=111,
        SC_XOPEN_REALTIME_THREADS=112, SC_XOPEN_SHM=113, SC_XOPEN_UNIX=115, SC_XOPEN_VERSION=116,
        SC_XOPEN_XCU_VERSION=121)
else:
    ONLY = dict(
        CLONE_FILES=1024, CLONE_FS=512, CLONE_NEWCGROUP=33554432, CLONE_NEWIPC=134217728,
        CLONE_NEWNET=1073741824, CLONE_NEWNS=131072, CLONE_NEWPID=536870912, CLONE_NEWTIME=128,
        CLONE_NEWUSER=268435456, CLONE_NEWUTS=67108864, CLONE_SIGHAND=2048, CLONE_SYSVSEM=262144,
        CLONE_THREAD=65536, CLONE_VM=256, EFD_CLOEXEC=524288, EFD_NONBLOCK=2048, EFD_SEMAPHORE=1,
        GRND_NONBLOCK=1, GRND_RANDOM=2, MFD_ALLOW_SEALING=2, MFD_CLOEXEC=1, MFD_HUGETLB=4,
        MFD_HUGE_16GB=2281701376, MFD_HUGE_16MB=1610612736, MFD_HUGE_1GB=2013265920,
        MFD_HUGE_1MB=1342177280, MFD_HUGE_256MB=1879048192, MFD_HUGE_2GB=2080374784,
        MFD_HUGE_2MB=1409286144, MFD_HUGE_32MB=1677721600, MFD_HUGE_512KB=1275068416,
        MFD_HUGE_512MB=1946157056, MFD_HUGE_64KB=1073741824, MFD_HUGE_8MB=1543503872,
        MFD_HUGE_MASK=63, MFD_HUGE_SHIFT=26, NGROUPS_MAX=65536, O_APPEND=1024, O_ASYNC=8192,
        O_CLOEXEC=524288, O_CREAT=64, O_DSYNC=4096, O_EXCL=128, O_FSYNC=1052672, O_LARGEFILE=0,
        O_NDELAY=2048, O_NOATIME=262144, O_NOCTTY=256, O_NONBLOCK=2048, O_PATH=2097152,
        O_RSYNC=1052672, O_SYNC=1052672, O_TRUNC=512, POSIX_FADV_DONTNEED=4, POSIX_FADV_NOREUSE=5,
        POSIX_FADV_NORMAL=0, POSIX_FADV_RANDOM=1, POSIX_FADV_SEQUENTIAL=2, POSIX_FADV_WILLNEED=3,
        POSIX_SPAWN_CLOSEFROM=3, P_PIDFD=3, RTLD_DEEPBIND=8, RTLD_GLOBAL=256, RTLD_LOCAL=0,
        RTLD_NODELETE=4096, RTLD_NOLOAD=4, RWF_APPEND=16, RWF_DSYNC=2, RWF_HIPRI=1, RWF_NOWAIT=8,
        RWF_SYNC=4, SCHED_BATCH=3, SCHED_DEADLINE=6, SCHED_FIFO=1, SCHED_IDLE=5, SCHED_NORMAL=0,
        SCHED_OTHER=0, SCHED_RESET_ON_FORK=1073741824, SEEK_DATA=3, SEEK_HOLE=4, SPLICE_F_MORE=4,
        SPLICE_F_MOVE=1, SPLICE_F_NONBLOCK=2, ST_APPEND=256, ST_MANDLOCK=64, ST_NOATIME=1024,
        ST_NODEV=4, ST_NODIRATIME=2048, ST_NOEXEC=8, ST_RELATIME=4096, ST_SYNCHRONOUS=16,
        ST_WRITE=128, TFD_CLOEXEC=524288, TFD_NONBLOCK=2048, TFD_TIMER_ABSTIME=1,
        TFD_TIMER_CANCEL_ON_SET=2, TMP_MAX=238328, WCONTINUED=8, WNOWAIT=16777216, WSTOPPED=2,
        XATTR_CREATE=1, XATTR_REPLACE=2, XATTR_SIZE_MAX=65536)
    CONFSTR = dict(
        CS_GNU_LIBC_VERSION=2, CS_GNU_LIBPTHREAD_VERSION=3, CS_LFS64_CFLAGS=1004,
        CS_LFS64_LDFLAGS=1005, CS_LFS64_LIBS=1006, CS_LFS64_LINTFLAGS=1007, CS_LFS_CFLAGS=1000,
        CS_LFS_LDFLAGS=1001, CS_LFS_LIBS=1002, CS_LFS_LINTFLAGS=1003, CS_PATH=0,
        CS_XBS5_ILP32_OFF32_CFLAGS=1100, CS_XBS5_ILP32_OFF32_LDFLAGS=1101,
        CS_XBS5_ILP32_OFF32_LIBS=1102, CS_XBS5_ILP32_OFF32_LINTFLAGS=1103,
        CS_XBS5_ILP32_OFFBIG_CFLAGS=1104, CS_XBS5_ILP32_OFFBIG_LDFLAGS=1105,
        CS_XBS5_ILP32_OFFBIG_LIBS=1106, CS_XBS5_ILP32_OFFBIG_LINTFLAGS=1107,
        CS_XBS5_LP64_OFF64_CFLAGS=1108, CS_XBS5_LP64_OFF64_LDFLAGS=1109,
        CS_XBS5_LP64_OFF64_LIBS=1110, CS_XBS5_LP64_OFF64_LINTFLAGS=1111,
        CS_XBS5_LPBIG_OFFBIG_CFLAGS=1112, CS_XBS5_LPBIG_OFFBIG_LDFLAGS=1113,
        CS_XBS5_LPBIG_OFFBIG_LIBS=1114, CS_XBS5_LPBIG_OFFBIG_LINTFLAGS=1115)
    PATHCONF = dict(
        PC_ASYNC_IO=10, PC_CHOWN_RESTRICTED=6, PC_FILESIZEBITS=13, PC_LINK_MAX=0, PC_MAX_CANON=1,
        PC_MAX_INPUT=2, PC_NAME_MAX=3, PC_NO_TRUNC=7, PC_PATH_MAX=4, PC_PIPE_BUF=5, PC_PRIO_IO=11,
        PC_SOCK_MAXBUF=12, PC_SYNC_IO=9, PC_VDISABLE=8, PC_ALLOC_SIZE_MIN=18,
        PC_REC_INCR_XFER_SIZE=14, PC_REC_MAX_XFER_SIZE=15, PC_REC_MIN_XFER_SIZE=16,
        PC_REC_XFER_ALIGN=17, PC_SYMLINK_MAX=19)
    SYSCONF = dict(
        SC_2_CHAR_TERM=95, SC_2_C_BIND=47, SC_2_C_DEV=48, SC_2_C_VERSION=96, SC_2_FORT_DEV=49,
        SC_2_FORT_RUN=50, SC_2_LOCALEDEF=52, SC_2_SW_DEV=51, SC_2_UPE=97, SC_2_VERSION=46,
        SC_AIO_LISTIO_MAX=23, SC_AIO_MAX=24, SC_AIO_PRIO_DELTA_MAX=25, SC_ARG_MAX=0,
        SC_ASYNCHRONOUS_IO=12, SC_ATEXIT_MAX=87, SC_AVPHYS_PAGES=86, SC_BC_BASE_MAX=36,
        SC_BC_DIM_MAX=37, SC_BC_SCALE_MAX=38, SC_BC_STRING_MAX=39, SC_CHARCLASS_NAME_MAX=45,
        SC_CHAR_BIT=101, SC_CHAR_MAX=102, SC_CHAR_MIN=103, SC_CHILD_MAX=1, SC_CLK_TCK=2,
        SC_COLL_WEIGHTS_MAX=40, SC_DELAYTIMER_MAX=26, SC_EQUIV_CLASS_MAX=41, SC_EXPR_NEST_MAX=42,
        SC_FSYNC=15, SC_GETGR_R_SIZE_MAX=69, SC_GETPW_R_SIZE_MAX=70, SC_INT_MAX=104,
        SC_INT_MIN=105, SC_IOV_MAX=60, SC_JOB_CONTROL=7, SC_LINE_MAX=43, SC_LOGIN_NAME_MAX=71,
        SC_LONG_BIT=106, SC_MAPPED_FILES=16, SC_MB_LEN_MAX=108, SC_MEMLOCK=17,
        SC_MEMLOCK_RANGE=18, SC_MEMORY_PROTECTION=19, SC_MESSAGE_PASSING=20, SC_MQ_OPEN_MAX=27,
        SC_MQ_PRIO_MAX=28, SC_NGROUPS_MAX=3, SC_NL_ARGMAX=119, SC_NL_LANGMAX=120,
        SC_NL_MSGMAX=121, SC_NL_NMAX=122, SC_NL_SETMAX=123, SC_NL_TEXTMAX=124,
        SC_NPROCESSORS_CONF=83, SC_NPROCESSORS_ONLN=84, SC_NZERO=109, SC_OPEN_MAX=4,
        SC_PAGESIZE=30, SC_PAGE_SIZE=30, SC_PASS_MAX=88, SC_PHYS_PAGES=85, SC_PII=53,
        SC_PII_INTERNET=56, SC_PII_INTERNET_DGRAM=62, SC_PII_INTERNET_STREAM=61, SC_PII_OSI=57,
        SC_PII_OSI_CLTS=64, SC_PII_OSI_COTS=63, SC_PII_OSI_M=65, SC_PII_SOCKET=55, SC_PII_XTI=54,
        SC_POLL=58, SC_PRIORITIZED_IO=13, SC_PRIORITY_SCHEDULING=10, SC_REALTIME_SIGNALS=9,
        SC_RE_DUP_MAX=44, SC_RTSIG_MAX=31, SC_SAVED_IDS=8, SC_SCHAR_MAX=111, SC_SCHAR_MIN=112,
        SC_SELECT=59, SC_SEMAPHORES=21, SC_SEM_NSEMS_MAX=32, SC_SEM_VALUE_MAX=33,
        SC_SHARED_MEMORY_OBJECTS=22, SC_SHRT_MAX=113, SC_SHRT_MIN=114, SC_SIGQUEUE_MAX=34,
        SC_SSIZE_MAX=110, SC_STREAM_MAX=5, SC_SYNCHRONIZED_IO=14, SC_THREADS=67,
        SC_THREAD_ATTR_STACKADDR=77, SC_THREAD_ATTR_STACKSIZE=78,
        SC_THREAD_DESTRUCTOR_ITERATIONS=73, SC_THREAD_KEYS_MAX=74,
        SC_THREAD_PRIORITY_SCHEDULING=79, SC_THREAD_PRIO_INHERIT=80, SC_THREAD_PRIO_PROTECT=81,
        SC_THREAD_PROCESS_SHARED=82, SC_THREAD_SAFE_FUNCTIONS=68, SC_THREAD_STACK_MIN=75,
        SC_THREAD_THREADS_MAX=76, SC_TIMERS=11, SC_TIMER_MAX=35, SC_TTY_NAME_MAX=72,
        SC_TZNAME_MAX=6, SC_T_IOV_MAX=66, SC_UCHAR_MAX=115, SC_UINT_MAX=116, SC_UIO_MAXIOV=60,
        SC_ULONG_MAX=117, SC_USHRT_MAX=118, SC_VERSION=29, SC_WORD_BIT=107,
        SC_XBS5_ILP32_OFF32=125, SC_XBS5_ILP32_OFFBIG=126, SC_XBS5_LP64_OFF64=127,
        SC_XBS5_LPBIG_OFFBIG=128, SC_XOPEN_CRYPT=92, SC_XOPEN_ENH_I18N=93, SC_XOPEN_LEGACY=129,
        SC_XOPEN_REALTIME=130, SC_XOPEN_REALTIME_THREADS=131, SC_XOPEN_SHM=94, SC_XOPEN_UNIX=91,
        SC_XOPEN_VERSION=89, SC_XOPEN_XCU_VERSION=90, SC_XOPEN_XPG2=98, SC_XOPEN_XPG3=99,
        SC_XOPEN_XPG4=100, SC_MINSIGSTKSZ=249)

OTHER = ('''
        CLONE_FILES CLONE_FS CLONE_NEWCGROUP CLONE_NEWIPC CLONE_NEWNET CLONE_NEWNS
        CLONE_NEWPID CLONE_NEWTIME CLONE_NEWUSER CLONE_NEWUTS CLONE_SIGHAND CLONE_SYSVSEM
        CLONE_THREAD CLONE_VM EFD_CLOEXEC EFD_NONBLOCK EFD_SEMAPHORE GRND_NONBLOCK
        GRND_RANDOM MFD_ALLOW_SEALING MFD_CLOEXEC MFD_HUGETLB MFD_HUGE_16GB MFD_HUGE_16MB
        MFD_HUGE_1GB MFD_HUGE_1MB MFD_HUGE_256MB MFD_HUGE_2GB MFD_HUGE_2MB MFD_HUGE_32MB
        MFD_HUGE_512KB MFD_HUGE_512MB MFD_HUGE_64KB MFD_HUGE_8MB MFD_HUGE_MASK
        MFD_HUGE_SHIFT O_LARGEFILE O_NOATIME O_PATH O_RSYNC POSIX_FADV_DONTNEED
        POSIX_FADV_NOREUSE POSIX_FADV_NORMAL POSIX_FADV_RANDOM POSIX_FADV_SEQUENTIAL
        POSIX_FADV_WILLNEED POSIX_SPAWN_CLOSEFROM P_PIDFD RTLD_DEEPBIND RWF_APPEND
        RWF_DSYNC RWF_HIPRI RWF_NOWAIT RWF_SYNC SCHED_BATCH SCHED_DEADLINE SCHED_IDLE
        SCHED_NORMAL SCHED_RESET_ON_FORK SPLICE_F_MORE SPLICE_F_MOVE SPLICE_F_NONBLOCK
        ST_APPEND ST_MANDLOCK ST_NOATIME ST_NODEV ST_NODIRATIME ST_NOEXEC ST_RELATIME
        ST_SYNCHRONOUS ST_WRITE TFD_CLOEXEC TFD_NONBLOCK TFD_TIMER_ABSTIME
        TFD_TIMER_CANCEL_ON_SET XATTR_CREATE XATTR_REPLACE XATTR_SIZE_MAX
    ''' if sys.platform == 'darwin' else '''
        O_EVTONLY O_EXEC O_EXLOCK O_NOFOLLOW_ANY O_SEARCH O_SHLOCK O_SYMLINK
        PRIO_DARWIN_BG PRIO_DARWIN_NONUI PRIO_DARWIN_PROCESS PRIO_DARWIN_THREAD
    ''').split()


class Index:
    def __index__(self):
        return 99999


def wrong(names):
    return lambda: {n: getattr(os, n, 'missing') for n in names if getattr(os, n, 'missing') != names[n]}


NAMES = {**BOTH, **ONLY}
check('constants', wrong(NAMES))
check('constants of the other platform', lambda: [n for n in OTHER if hasattr(os, n)])
check('confstr_names', lambda: list(os.confstr_names.items()) == list(CONFSTR.items()))
check('pathconf_names', lambda: list(os.pathconf_names.items()) == list(PATHCONF.items()))
check('sysconf_names', lambda: list(os.sysconf_names.items()) == list(SYSCONF.items()))
check('tables are dicts', lambda: [type(t) is dict for t in (
    os.confstr_names, os.pathconf_names, os.sysconf_names)])


def value(fn, name):
    # A number, 'no limit' for -1, or the errno.
    try:
        n = fn(name)
    except OSError as e:
        return e.errno
    return 'no limit' if n == -1 else type(n).__name__


check('sysconf', lambda: [os.sysconf('SC_PAGE_SIZE') > 0,
                          os.sysconf('SC_PAGE_SIZE') == os.sysconf(os.sysconf_names['SC_PAGE_SIZE'])])
# After a call that failed: C's errno still holds that failure.
check('sysconf of no limit', lambda: [outcome(lambda: os.close(999)), os.sysconf('SC_2_FORT_DEV')])
for fn in ('sysconf', 'confstr'):
    for label, name in (('an unknown name', 'nope'), ('an unknown number', 99999), ('a negative number', -1),
                        ('a float', 1.5), ('None', None), ('bytes', b'CS_PATH'), ('an index', Index()),
                        ('a big number', 2**40)):
        check(f'{fn} of {label}', lambda: getattr(os, fn)(name))
check('confstr', lambda: [os.confstr('CS_PATH') == os.confstr(os.confstr_names['CS_PATH']),
                          '/bin' in os.confstr('CS_PATH').split(':')])
check('every confstr', lambda: [n for n in os.confstr_names if type(os.confstr(n)) is not str])
check('pathconf', lambda: [os.pathconf('/', 'PC_NAME_MAX'), os.pathconf(b'/', 'PC_NAME_MAX'),
                           os.pathconf('/', os.pathconf_names['PC_NAME_MAX']),
                           os.pathconf(path='/', name='PC_NAME_MAX')])


def in_a_file(fn):
    with open(__file__) as f:
        return fn(f)


check('pathconf of a descriptor', lambda: in_a_file(lambda f: [
    os.pathconf(f.fileno(), 'PC_NAME_MAX'), os.fpathconf(f.fileno(), 'PC_NAME_MAX'),
    os.fpathconf(f, 'PC_NAME_MAX')]))
check('pathconf takes a descriptor', lambda: os.pathconf in os.supports_fd)
for label, path, name in (
        ('a missing file', '/no/such', 'PC_NAME_MAX'), ('a closed descriptor', 999, 'PC_NAME_MAX'),
        ('a negative descriptor', -1, 'PC_NAME_MAX'), ('an unknown name', '/', 'nope'),
        ('an unknown number', '/', 99999), ('a path of the wrong type', 1.5, 'nope'),
        ('a path with a NUL', '/\0', 'PC_NAME_MAX'), ('a name of the wrong type', '/', 1.5)):
    check(f'pathconf of {label}', lambda: os.pathconf(path, name))
check('pathconf of nothing', lambda: os.pathconf())
check('pathconf without a name', lambda: os.pathconf('/'))
for label, fd in (('a closed descriptor', 999), ('a negative descriptor', -1), ('a path', '/')):
    check(f'fpathconf of {label}', lambda: os.fpathconf(fd, 'PC_NAME_MAX'))


class File:
    def __init__(self, n):
        self.n = n

    def fileno(self):
        return self.n


def warned(fn):
    with warnings.catch_warnings(record=True) as seen:
        warnings.simplefilter('always')
        return [outcome(fn), [(w.category.__name__, str(w.message)) for w in seen]]


check('fpathconf of a bool', lambda: warned(lambda: os.fpathconf(True, 'nope')))
check('fpathconf of a fileno', lambda: [warned(lambda: os.fpathconf(File(n), 'nope')) for n in (0, True, 'a', -1)])
check('fpathconf of an unknown name', lambda: os.fpathconf(0, 'nope'))

EXPECTED = {
    'constants': {},
    'constants of the other platform': [],
    'confstr_names': True,
    'pathconf_names': True,
    'sysconf_names': True,
    'tables are dicts': [True, True, True],
    'sysconf': [True, True],
    'sysconf of no limit': [['OSError', '[Errno 9] Bad file descriptor'], -1],
    'sysconf of an unknown name': ['ValueError', 'unrecognized configuration name'],
    'sysconf of an unknown number': ['OSError', '[Errno 22] Invalid argument'],
    'sysconf of a negative number': ['OSError', '[Errno 22] Invalid argument'],
    'sysconf of a float': ['TypeError', 'configuration names must be strings or integers'],
    'sysconf of None': ['TypeError', 'configuration names must be strings or integers'],
    'sysconf of bytes': ['TypeError', 'configuration names must be strings or integers'],
    'sysconf of an index': ['OSError', '[Errno 22] Invalid argument'],
    'sysconf of a big number': ['OverflowError', 'Python int too large to convert to C int'],
    'confstr of an unknown name': ['ValueError', 'unrecognized configuration name'],
    'confstr of an unknown number': ['OSError', '[Errno 22] Invalid argument'],
    'confstr of a negative number': ['OSError', '[Errno 22] Invalid argument'],
    'confstr of a float': ['TypeError', 'configuration names must be strings or integers'],
    'confstr of None': ['TypeError', 'configuration names must be strings or integers'],
    'confstr of bytes': ['TypeError', 'configuration names must be strings or integers'],
    'confstr of an index': ['OSError', '[Errno 22] Invalid argument'],
    'confstr of a big number': ['OverflowError', 'Python int too large to convert to C int'],
    'confstr': [True, True],
    'every confstr': [],
    'pathconf': [255, 255, 255, 255],
    'pathconf of a descriptor': [255, 255, 255],
    'pathconf takes a descriptor': True,
    'pathconf of a missing file': ['FileNotFoundError', "[Errno 2] No such file or directory: '/no/such'"],
    'pathconf of a closed descriptor': ['OSError', '[Errno 9] Bad file descriptor: 999'],
    'pathconf of a negative descriptor': ['OSError', '[Errno 9] Bad file descriptor: -1'],
    'pathconf of an unknown name': ['ValueError', 'unrecognized configuration name'],
    'pathconf of an unknown number': ['OSError', '[Errno 22] Invalid argument'],
    'pathconf of a path of the wrong type': ['TypeError', 'pathconf: path should be string, bytes, os.PathLike or integer, not float'],
    'pathconf of a path with a NUL': ['ValueError', 'pathconf: embedded null character in path'],
    'pathconf of a name of the wrong type': ['TypeError', 'configuration names must be strings or integers'],
    'pathconf of nothing': ['TypeError', "pathconf() missing required argument 'path' (pos 1)"],
    'pathconf without a name': ['TypeError', "pathconf() missing required argument 'name' (pos 2)"],
    'fpathconf of a closed descriptor': ['OSError', '[Errno 9] Bad file descriptor'],
    'fpathconf of a negative descriptor': ['ValueError', 'file descriptor cannot be a negative integer (-1)'],
    'fpathconf of a path': ['TypeError', 'argument must be an int, or have a fileno() method.'],
    'fpathconf of a bool': [['ValueError', 'unrecognized configuration name'], [('RuntimeWarning', 'bool is used as a file descriptor')]],
    'fpathconf of a fileno': [[['ValueError', 'unrecognized configuration name'], []], [['ValueError', 'unrecognized configuration name'], []], [['TypeError', 'fileno() returned a non-integer'], []], [['ValueError', 'file descriptor cannot be a negative integer (-1)'], []]],
    'fpathconf of an unknown name': ['ValueError', 'unrecognized configuration name'],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in EXPECTED:
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in [k for k in r if k not in EXPECTED]:
            print('FAIL %s is not in EXPECTED' % extra)

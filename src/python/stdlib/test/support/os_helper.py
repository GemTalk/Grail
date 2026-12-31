# Trimmed test.support.os_helper for Grail.
#
# The curated CPython test modules import a scratch filename (TESTFN),
# unlink(), and EnvironmentVarGuard from here.  CPython's full os_helper adds
# unicode/undecodable TESTFN variants, Windows retry loops, temp-dir helpers,
# etc. — none of which the vendored set needs, and several of which lean on os
# facilities Grail stubs.  Keep this minimal; grow it as new modules import
# more names (the harness ERROR detail names the missing symbol).

import contextlib
import os
import re
import stat
import sys
import unittest

from collections.abc import MutableMapping

from test import support

# A scratch filename in the current directory.  os.getpid() keeps concurrent
# sessions from colliding; fall back to a fixed suffix if it is unavailable.
TESTFN_ASCII = "@test"
try:
    TESTFN_ASCII = "{}_{}_tmp".format(TESTFN_ASCII, os.getpid())
except (AttributeError, OSError):
    pass
TESTFN = TESTFN_ASCII


def _unlink(filename):
    os.unlink(filename)


def unlink(filename):
    """Remove ``filename``, ignoring a missing file (matches CPython)."""
    try:
        _unlink(filename)
    except (FileNotFoundError, NotADirectoryError):
        pass


def _rmdir(dirname):
    os.rmdir(dirname)


def rmdir(dirname):
    """Remove the directory ``dirname``, ignoring a missing one (matches
    CPython).  genericpath's test_isdir cleans up with it; without it the test
    raised AttributeError after creating its directory and left it behind, so
    every later test that writes TESTFN failed with IsADirectoryError."""
    try:
        _rmdir(dirname)
    except FileNotFoundError:
        pass


def create_empty_file(filename):
    """Create (or truncate) an empty file -- CPython os_helper.create_empty_file.

    CPython opens with the raw os.open(O_WRONLY|O_CREAT|O_TRUNC) flag triple;
    Grail's os module has no open()/close() fd layer, so go through the builtin
    open(), which has the same create-or-truncate effect."""
    open(filename, "w").close()


class temp_dir:
    """Context manager yielding a temporary directory path (CPython
    os_helper.temp_dir), written as a plain class -- Grail forbids
    @contextlib.contextmanager.  Creates the dir when ``path'' is None and
    removes it on exit."""

    def __init__(self, path=None, quiet=False):
        self.path = path
        self.quiet = quiet
        self._created = False

    def __enter__(self):
        import tempfile
        if self.path is None:
            self.path = tempfile.mkdtemp()
            self._created = True
        else:
            # CPython mkdirs a NAMED path too, and only its caller knows
            # whether that mattered.  Omitting it made temp_dir('x') a no-op
            # that yielded a path which did not exist -- fine for the sole
            # previous caller, which always passed None, and wrong for
            # temp_cwd below, whose whole job is to chdir into it.
            try:
                os.mkdir(self.path)
                self._created = True
            except OSError:
                if not self.quiet:
                    raise
        return self.path

    def __exit__(self, *exc):
        if self._created:
            # As CPython's: this restores permissions a test took away.
            rmtree(self.path)
        return False


class change_cwd:
    """Context manager temporarily changing the CWD (CPython
    os_helper.change_cwd), written as a plain class -- Grail forbids
    @contextlib.contextmanager."""

    def __init__(self, path, quiet=False):
        self.path = path
        self.quiet = quiet
        self.saved_dir = None

    def __enter__(self):
        self.saved_dir = os.getcwd()
        try:
            os.chdir(self.path)
        except OSError:
            if not self.quiet:
                raise
        return os.getcwd()

    def __exit__(self, *exc):
        if self.saved_dir is not None:
            os.chdir(self.saved_dir)
        return False


class temp_cwd:
    """Context manager creating a temporary directory and chdir'ing into it
    (CPython os_helper.temp_cwd), written as a plain class.

    CPython nests temp_dir inside change_cwd via @contextmanager; the same
    nesting is done explicitly here, and unwound in reverse on exit so the
    CWD is restored BEFORE the directory it names is removed."""

    def __init__(self, name="tempcwd", quiet=False):
        self.name = name
        self.quiet = quiet
        self._temp_dir = None
        self._change_cwd = None

    def __enter__(self):
        self._temp_dir = temp_dir(path=self.name, quiet=self.quiet)
        temp_path = self._temp_dir.__enter__()
        self._change_cwd = change_cwd(temp_path, quiet=self.quiet)
        return self._change_cwd.__enter__()

    def __exit__(self, *exc):
        if self._change_cwd is not None:
            self._change_cwd.__exit__(*exc)
        if self._temp_dir is not None:
            self._temp_dir.__exit__(*exc)
        return False


# GRAIL: CPython 3.14.8's non-Windows _rmtree and rmtree, verbatim.  This was
# shutil.rmtree(path, ignore_errors=True), which gave up silently on a
# directory a test had chmod-ed to 0 and left the whole tree behind, so every
# later setUp that made the same scratch directory failed: test_pathlib's
# test_glob_inaccessible cost 530 tests that way.  Upstream's falls back to a
# walk that restores the permissions (support._force_run) and retries.
def _rmtree(path):
    import shutil
    try:
        shutil.rmtree(path)
        return
    except OSError:
        pass

    def _rmtree_inner(path):
        from test.support import _force_run
        # Clear file flags (e.g. UF_IMMUTABLE, UF_NOUNLINK on BSD).
        if hasattr(os, 'chflags'):
            try:
                os.chflags(path, 0)
            except OSError:
                pass
        for name in _force_run(path, os.listdir, path):
            fullname = os.path.join(path, name)
            try:
                mode = os.lstat(fullname).st_mode
            except OSError:
                mode = 0
            if hasattr(os, 'lchflags'):
                try:
                    os.lchflags(fullname, 0)
                except OSError:
                    pass
            if stat.S_ISDIR(mode):
                _rmtree_inner(fullname)
                _force_run(path, os.rmdir, fullname)
            else:
                _force_run(path, os.unlink, fullname)
    _rmtree_inner(path)
    os.rmdir(path)


def rmtree(path):
    try:
        _rmtree(path)
    except FileNotFoundError:
        pass


class EnvironmentVarGuard(MutableMapping):
    """Save os.environ, let a test mutate it, and restore it on exit.

    A faithful port of CPython's, not a stub for the one caller that needed
    it: it is the full MutableMapping over os.environ, so a test can read,
    set, delete, iterate and copy through the guard, and every change is
    rolled back — including deletions, and including keys that did not exist
    before (restored by being removed again).

    ``time.tzset()`` reads os.environ['TZ'], so this is what lets a test
    change the session's zone and put it back:

        with EnvironmentVarGuard() as env:
            env['TZ'] = 'EST+05EDT,M3.2.0,M11.1.0'
            time.tzset()
            ...
        time.tzset()          # back to the original zone

    Note that Grail's os.environ is a plain dict rather than a live view of
    the process environment, so this guards Python-visible state only.  That
    is exactly what tzset() consults, which is what the vendored suite uses
    it for.
    """

    def __init__(self):
        self._environ = os.environ
        self._changed = {}

    def __getitem__(self, envvar):
        return self._environ[envvar]

    def __setitem__(self, envvar, value):
        # Remember the ORIGINAL value the first time a name is touched, so a
        # name written twice still restores to what it was before the guard.
        if envvar not in self._changed:
            self._changed[envvar] = self._environ.get(envvar)
        self._environ[envvar] = value

    def __delitem__(self, envvar):
        if envvar not in self._changed:
            self._changed[envvar] = self._environ.get(envvar)
        if envvar in self._environ:
            del self._environ[envvar]

    def keys(self):
        return self._environ.keys()

    def __iter__(self):
        return iter(self._environ)

    def __len__(self):
        return len(self._environ)

    def set(self, envvar, value):
        self[envvar] = value

    def unset(self, envvar, *envvars):
        """Unset one or more environment variables."""
        for ev in (envvar,) + envvars:
            del self[ev]

    def copy(self):
        # Matches os.environ.copy(): a plain dict snapshot.
        return dict(self)

    def __enter__(self):
        return self

    def __exit__(self, *ignore_exc):
        for (k, v) in self._changed.items():
            if v is None:
                # It did not exist before the guard: remove it again.
                if k in self._environ:
                    del self._environ[k]
            else:
                self._environ[k] = v
        self._changed = {}


# A non-ASCII character that survives a round trip through the filesystem
# encoding, or None when none does.  CPython probes a list of candidates
# against os.fsdecode(os.fsencode(c)); Grail's paths are UTF-8, so the first
# candidate always survives and the probe would be theatre.  Tests use it to
# build a non-ASCII filename, and skip when it is None.
FS_NONASCII = 'æ'


# GRAIL: os.chmod works here, but the probe is upstream's rather than a
# hardcoded True -- an extent on a filesystem that ignores mode bits should
# skip the tests that depend on them, exactly as WASI does upstream.
_can_chmod = None


def can_chmod():
    global _can_chmod
    if _can_chmod is not None:
        return _can_chmod
    try:
        with open(TESTFN, 'wb'):
            pass
        try:
            os.chmod(TESTFN, 0o555)
            mode1 = os.stat(TESTFN).st_mode
            os.chmod(TESTFN, 0o777)
            mode2 = os.stat(TESTFN).st_mode
        except OSError:
            can = False
        else:
            can = stat.S_IMODE(mode1) != stat.S_IMODE(mode2)
    except OSError:
        can = False
    finally:
        _unlink(TESTFN)
    _can_chmod = can
    return can


def skip_unless_working_chmod(test):
    """Skip tests that require working os.chmod()."""
    ok = can_chmod()
    msg = "requires working os.chmod()"
    return test if ok else unittest.skip(msg)(test)


class save_mode:
    """Context manager restoring the mode (permissions) of *path* on exit
    (CPython os_helper.save_mode), written as a plain class like the others
    here.  With quiet=True a failed restore is a RuntimeWarning instead of
    an error."""

    def __init__(self, path, *, quiet=False):
        self.path = path
        self.quiet = quiet
        self.saved_mode = None

    def __enter__(self):
        self.saved_mode = os.stat(self.path)
        return None

    def __exit__(self, *exc):
        try:
            os.chmod(self.path, self.saved_mode.st_mode)
        except OSError as e:
            if not self.quiet:
                raise
            import warnings
            warnings.warn(f'tests may fail, unable to restore the mode of '
                          f'{self.path!r} to {self.saved_mode.st_mode}: {e}',
                          RuntimeWarning, stacklevel=2)
        return False

class FakePath:
    """Simple implementation of the path protocol.

    GRAIL: CPython's test.support.os_helper.FakePath, verbatim.  It is pure
    Python and depends on nothing; it was simply absent from the cut-down
    os_helper here, which is what blocked test_sax's import once the parser
    existed.
    """
    def __init__(self, path):
        self.path = path

    def __repr__(self):
        return f'<FakePath {self.path!r}>'

    def __fspath__(self):
        if (isinstance(self.path, BaseException) or
            isinstance(self.path, type) and
                issubclass(self.path, BaseException)):
            raise self.path
        else:
            return self.path

# GRAIL: CPython's test.support.os_helper defines these alongside TESTFN.
# TESTFN_UNICODE is TESTFN plus non-ascii characters; TESTFN_ASCII is the
# plain one.  test_sax reads TESTFN_UNICODE at import to decide whether the
# filesystem encoding can carry it.
TESTFN_UNICODE = TESTFN + "-\u00e0\u00f2\u0258\u0141\u011f"


# GRAIL: verbatim from CPython 3.14.4 Lib/test/support/os_helper.py, after the
# FS_NONASCII this file already defines; TESTFN itself stays Grail's fixed name.

# TESTFN_UNENCODABLE is a filename (str type) that should *not* be able to be
# encoded by the filesystem encoding (in strict mode). It can be None if we
# cannot generate such filename.
TESTFN_UNENCODABLE = None
if os.name == 'nt':
    # skip win32s (0) or Windows 9x/ME (1)
    if sys.getwindowsversion().platform >= 2:
        # Different kinds of characters from various languages to minimize the
        # probability that the whole name is encodable to MBCS (issue #9819)
        TESTFN_UNENCODABLE = TESTFN_ASCII + "-\u5171\u0141\u2661\u0363\uDC80"
        try:
            TESTFN_UNENCODABLE.encode(sys.getfilesystemencoding())
        except UnicodeEncodeError:
            pass
        else:
            print('WARNING: The filename %r CAN be encoded by the filesystem '
                  'encoding (%s). Unicode filename tests may not be effective'
                  % (TESTFN_UNENCODABLE, sys.getfilesystemencoding()))
            TESTFN_UNENCODABLE = None
# Apple and Emscripten deny unencodable filenames (invalid utf-8)
elif not support.is_apple and sys.platform not in {"emscripten", "wasi"}:
    try:
        # ascii and utf-8 cannot encode the byte 0xff
        b'\xff'.decode(sys.getfilesystemencoding())
    except UnicodeDecodeError:
        # 0xff will be encoded using the surrogate character u+DCFF
        TESTFN_UNENCODABLE = TESTFN_ASCII \
            + b'-\xff'.decode(sys.getfilesystemencoding(), 'surrogateescape')
    else:
        # File system encoding (eg. ISO-8859-* encodings) can encode
        # the byte 0xff. Skip some unicode filename tests.
        pass

# TESTFN_UNDECODABLE is a filename (bytes type) that should *not* be able to be
# decoded from the filesystem encoding (in strict mode). It can be None if we
# cannot generate such filename (ex: the latin1 encoding can decode any byte
# sequence). On UNIX, TESTFN_UNDECODABLE can be decoded by os.fsdecode() thanks
# to the surrogateescape error handler (PEP 383), but not from the filesystem
# encoding in strict mode.
TESTFN_UNDECODABLE = None
for name in (
    # b'\xff' is not decodable by os.fsdecode() with code page 932. Windows
    # accepts it to create a file or a directory, or don't accept to enter to
    # such directory (when the bytes name is used). So test b'\xe7' first:
    # it is not decodable from cp932.
    b'\xe7w\xf0',
    # undecodable from ASCII, UTF-8
    b'\xff',
    # undecodable from iso8859-3, iso8859-6, iso8859-7, cp424, iso8859-8, cp856
    # and cp857
    b'\xae\xd5'
    # undecodable from UTF-8 (UNIX and Mac OS X)
    b'\xed\xb2\x80', b'\xed\xb4\x80',
    # undecodable from shift_jis, cp869, cp874, cp932, cp1250, cp1251, cp1252,
    # cp1253, cp1254, cp1255, cp1257, cp1258
    b'\x81\x98',
):
    try:
        name.decode(sys.getfilesystemencoding())
    except UnicodeDecodeError:
        try:
            name.decode(sys.getfilesystemencoding(),
                        sys.getfilesystemencodeerrors())
        except UnicodeDecodeError:
            continue
        TESTFN_UNDECODABLE = os.fsencode(TESTFN_ASCII) + name
        break

if FS_NONASCII:
    TESTFN_NONASCII = TESTFN_ASCII + FS_NONASCII
else:
    TESTFN_NONASCII = None


_can_symlink = None


def can_symlink():
    global _can_symlink
    if _can_symlink is not None:
        return _can_symlink
    # WASI / wasmtime prevents symlinks with absolute paths, see man
    # openat2(2) RESOLVE_BENEATH. Almost all symlink tests use absolute
    # paths. Skip symlink tests on WASI for now.
    src = os.path.abspath(TESTFN)
    symlink_path = src + "can_symlink"
    try:
        os.symlink(src, symlink_path)
        can = True
    except (OSError, NotImplementedError, AttributeError):
        can = False
    else:
        os.remove(symlink_path)
    _can_symlink = can
    return can


def skip_unless_symlink(test):
    """Skip decorator for tests that require functional symlink"""
    ok = can_symlink()
    msg = "Requires functional symlink implementation"
    return test if ok else unittest.skip(msg)(test)


# GRAIL: CPython 3.14.8's, verbatim; test_pathlib decorates with both.
_can_hardlink = None

def can_hardlink():
    global _can_hardlink
    if _can_hardlink is None:
        # Android blocks hard links using SELinux
        # (https://stackoverflow.com/q/32365690).
        _can_hardlink = hasattr(os, "link") and not support.is_android
    return _can_hardlink


def skip_unless_hardlink(test):
    ok = can_hardlink()
    msg = "requires hardlink support"
    return test if ok else unittest.skip(msg)(test)


_can_xattr = None


def can_xattr():
    import tempfile
    global _can_xattr
    if _can_xattr is not None:
        return _can_xattr
    if not hasattr(os, "setxattr"):
        can = False
    else:
        import platform
        tmp_dir = tempfile.mkdtemp()
        tmp_fp, tmp_name = tempfile.mkstemp(dir=tmp_dir)
        try:
            with open(TESTFN, "wb") as fp:
                try:
                    # TESTFN & tempfile may use different file systems with
                    # different capabilities
                    os.setxattr(tmp_fp, b"user.test", b"")
                    os.setxattr(tmp_name, b"trusted.foo", b"42")
                    os.setxattr(fp.fileno(), b"user.test", b"")
                    # Kernels < 2.6.39 don't respect setxattr flags.
                    kernel_version = platform.release()
                    m = re.match(r"2.6.(\d{1,2})", kernel_version)
                    can = m is None or int(m.group(1)) >= 39
                except OSError:
                    can = False
        finally:
            unlink(TESTFN)
            unlink(tmp_name)
            rmdir(tmp_dir)
    _can_xattr = can
    return can


def skip_unless_xattr(test):
    """Skip decorator for tests that require functional extended attributes"""
    ok = can_xattr()
    msg = "no non-broken extended attribute support"
    return test if ok else unittest.skip(msg)(test)


# GRAIL: CPython 3.14.8's non-Windows _longpath, and the subst_drive it
# defines when ctypes has no kernel32 -- which is always the case here.
def _longpath(path):
    return path


def subst_drive(path):
    raise unittest.SkipTest('ctypes or kernel32 is not available')


@contextlib.contextmanager
def open_dir_fd(path):
    """Open a file descriptor to a directory."""
    assert os.path.isdir(path)
    flags = os.O_RDONLY
    if hasattr(os, "O_DIRECTORY"):
        flags |= os.O_DIRECTORY
    dir_fd = os.open(path, flags)
    try:
        yield dir_fd
    finally:
        os.close(dir_fd)


def make_bad_fd():
    """
    Create an invalid file descriptor by opening and closing a file and return
    its fd.
    """
    file = open(TESTFN, "wb")
    try:
        return file.fileno()
    finally:
        file.close()
        unlink(TESTFN)


def fd_count():
    """Count the number of open file descriptors.

    Upstream's, but for its Windows branch (msvcrt's report modes), which no
    Grail platform reaches.  The count is the gem's, which is the process a
    Grail program runs in.  test_zipfile's test_core imports it.
    """
    import errno
    if sys.platform.startswith(('linux', 'android', 'freebsd', 'emscripten')):
        fd_path = "/proc/self/fd"
    elif support.is_apple:
        fd_path = "/dev/fd"
    else:
        fd_path = None

    if fd_path is not None:
        try:
            names = os.listdir(fd_path)
            # Subtract one because listdir() internally opens a file
            # descriptor to list the content of the directory.
            return len(names) - 1
        except FileNotFoundError:
            pass

    MAXFD = 256
    if hasattr(os, 'sysconf'):
        try:
            MAXFD = os.sysconf("SC_OPEN_MAX")
        except OSError:
            pass

    count = 0
    for fd in range(MAXFD):
        try:
            # Prefer dup() over fstat(). fstat() can require input/output
            # whereas dup() doesn't.
            fd2 = os.dup(fd)
        except OSError as e:
            if e.errno != errno.EBADF:
                raise
        else:
            os.close(fd2)
            count += 1
    return count



class temp_umask:
    """Context manager that temporarily sets the process umask.

    CPython 3.14.8's, as a plain class rather than an
    @contextlib.contextmanager, like the others in this file; test_import
    reads it.  A no-op where os has no umask(), as upstream's is."""

    def __init__(self, umask):
        self.umask = umask
        self.oldmask = None

    def __enter__(self):
        if hasattr(os, "umask"):
            self.oldmask = os.umask(self.umask)
        return None

    def __exit__(self, *exc):
        if self.oldmask is not None:
            os.umask(self.oldmask)
        return False

# Upstream's, verbatim (3.14.8).  test_argparse decorates with skip_if_dac_override.
# Check whether the current effective user has the capability to override
# DAC (discretionary access control). Typically user root is able to
# bypass file read, write, and execute permission checks. The capability
# is independent of the effective user. See capabilities(7).
_can_dac_override = None

def can_dac_override():
    global _can_dac_override

    if not can_chmod():
        _can_dac_override = False
    if _can_dac_override is not None:
        return _can_dac_override

    try:
        with open(TESTFN, "wb") as f:
            os.chmod(TESTFN, 0o400)
            try:
                with open(TESTFN, "wb"):
                    pass
            except OSError:
                _can_dac_override = False
            else:
                _can_dac_override = True
    finally:
        try:
            os.chmod(TESTFN, 0o700)
        except OSError:
            pass
        unlink(TESTFN)

    return _can_dac_override


def skip_if_dac_override(test):
    ok = not can_dac_override()
    msg = "incompatible with CAP_DAC_OVERRIDE"
    return test if ok else unittest.skip(msg)(test)


def skip_unless_dac_override(test):
    ok = can_dac_override()
    msg = "requires CAP_DAC_OVERRIDE"
    return test if ok else unittest.skip(msg)(test)

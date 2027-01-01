# GRAIL trim of test.support.script_helper.  Most of it starts a fresh Python,
# which is ``./grail'' here, not sys.executable (the topaz binary).
#
# assert_python_ok and assert_python_failure start one, for the test modules
# named in _MAY_START_PYTHON; in any other they skip, as every other entry point
# still does.  Each child is another GemStone session and about a second, so a
# module is added once its tests are known to work and its time is measured.
#
# make_script and make_zip_script start nothing and are implemented for real.

import collections
import os
import unittest


_MAY_START_PYTHON = {
    'test.test_atexit',
    'test.test_source_encoding',
}

# A child that runs longer than this is stopped, and its test fails.
_CHILD_TIMEOUT = 120


def _skip(*args, **kwargs):
    raise unittest.SkipTest("subprocess unavailable under Grail")


class _PythonRunResult(collections.namedtuple("_PythonRunResult",
                                          ("rc", "out", "err"))):
    """Helper for reporting Python subprocess run results"""
    def fail(self, cmd_line):
        """Provide helpful details about failed subcommand runs"""
        # Limit to 300 lines of ASCII characters
        maxlen = 300 * 100
        out, err = self.out, self.err
        if len(out) > maxlen:
            out = b'(... truncated stdout ...)' + out[-maxlen:]
        if len(err) > maxlen:
            err = b'(... truncated stderr ...)' + err[-maxlen:]
        out = out.decode('utf8', 'replace').rstrip()
        err = err.decode('utf8', 'replace').rstrip()

        raise AssertionError(f"Process return code is {self.rc}\n"
                             f"command line: {cmd_line!r}\n"
                             f"\n"
                             f"stdout:\n"
                             f"---\n"
                             f"{out}\n"
                             f"---\n"
                             f"\n"
                             f"stderr:\n"
                             f"---\n"
                             f"{err}\n"
                             f"---")


def _grail():
    """The launcher of the checkout this file belongs to."""
    root = os.path.abspath(__file__)
    for _ in 'support', 'test', 'stdlib', 'python', 'src', 'root':
        root = os.path.dirname(root)
    return os.path.join(root, 'grail')


def _refuse_options(args):
    """Skip a test that passes an option ./grail does not take.

    Dropped, the option would leave a test that passes without checking what it
    is about.  Only what comes before the script, -c or -m is Python's own."""
    for arg in args:
        if not arg.startswith('-') or arg in ('-c', '-m'):
            break
        if not set(arg[1:]) <= set('IEPsSBqu'):
            raise unittest.SkipTest(f"Grail: ./grail does not take {arg}")


def run_python_until_end(*args, **env_vars):
    """Run ./grail with args, and answer its result and the command line.

    CPython's, with these differences.  CPython adds ``-X faulthandler'', which
    changes nothing a test sees, and -I or -E, to keep the caller's PYTHON*
    variables from the child: here they are taken out of its environment.
    ``__cleanenv'' keeps the variables a GemStone login needs."""
    if os.environ.get('GRAIL_TEST_MODULE') not in _MAY_START_PYTHON:
        _skip()
    _refuse_options(args)
    import subprocess
    if env_vars.pop('__run_using_command', None):
        raise unittest.SkipTest("Grail: __run_using_command is not supported")
    cwd = env_vars.pop('__cwd', None)
    isolated = env_vars.pop('__isolated', not env_vars)
    clean = env_vars.pop('__cleanenv', None)
    # Grail's os.environ lists a variable it does not expect only once it has
    # been asked for, and these choose how the child compiles and runs.
    for name in ('GRAIL_DIRECT_CALLS', 'GRAIL_IR_STRICT', 'GRAIL_TEMPOBJ_KB'):
        os.environ.get(name)
    env = {}
    for name, value in os.environ.items():
        if isolated and name.startswith('PYTHON'):
            continue
        if clean and not (name in ('HOME', 'PATH', 'TMPDIR')
                          or name.startswith(('GEMSTONE', 'GRAIL_'))):
            continue
        env[name] = value
    env.pop('GRAIL_TEST_MODULE', None)
    if 'TERM' not in env_vars:
        env['TERM'] = ''
    env.update(env_vars)
    cmd_line = [_grail(), *args]
    proc = subprocess.Popen(cmd_line, stdin=subprocess.PIPE,
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                            env=env, cwd=cwd)
    try:
        out, err = proc.communicate(timeout=_CHILD_TIMEOUT)
    except subprocess.TimeoutExpired:
        # ./grail is a shell and the topaz it started, and Grail's Popen has no
        # start_new_session to stop both at once with.
        subprocess.run(['pkill', '-KILL', '-P', str(proc.pid)])
        proc.kill()
        proc.communicate()
        raise AssertionError(
            f"{cmd_line!r} was still running after {_CHILD_TIMEOUT} s")
    return _PythonRunResult(proc.returncode, out, err), cmd_line


def _assert_python(expected_success, /, *args, **env_vars):
    res, cmd_line = run_python_until_end(*args, **env_vars)
    if (res.rc and expected_success) or (not res.rc and not expected_success):
        res.fail(cmd_line)
    return res


def assert_python_ok(*args, **env_vars):
    """Assert that Python run with args succeeds; answer (rc, out, err)."""
    return _assert_python(True, *args, **env_vars)


def assert_python_failure(*args, **env_vars):
    """Assert that Python run with args fails; answer (rc, out, err)."""
    return _assert_python(False, *args, **env_vars)


spawn_python = _skip
kill_python = _skip


def run_test_script(script):
    """Run the file script in a child ./grail, which must succeed.

    CPython's without -u, which only says when output is flushed: all of it is
    read after the child has ended.  CPython also
    prints the output between two lines of dashes when the tests are verbose."""
    assert_python_ok(script, "-v")


def make_script(script_dir, script_basename, source, omit_suffix=False):
    """Write ``source`` to ``<script_dir>/<script_basename>.py`` and answer the
    path -- a faithful port of CPython's script_helper.make_script.

    It was a ``_skip`` alias, which is why this needs saying: make_script does
    NOT spawn anything.  It writes a file.  It sits in script_helper only
    because its CPython callers go on to RUN the file in a subprocess, and
    being lumped in with the real subprocess entry points made every caller
    skip -- including the ones that just want a module on disk to import,
    which Grail can do perfectly well.  test.support.import_helper's
    ready_to_import is exactly that caller, and test_super's
    test_shadowed_global is why it matters: it needs a module whose body
    binds the name ``super''.

    Two deliberate omissions from CPython's version:

      * ``encoding='utf-8''' is not passed -- Grail's open() has no encoding
        parameter, and its text mode is UTF-8 already.
      * ``importlib.invalidate_caches()'' is not called -- Grail's importlib
        has no such entry point, and nothing needs invalidating: the file is
        newly created under a fresh temporary name, so no loader state names
        it yet.

    The bytes branch is kept, since CPython's contract allows a bytes source."""

    script_filename = script_basename
    if not omit_suffix:
        script_filename += os.extsep + 'py'
    script_name = os.path.join(script_dir, script_filename)
    if isinstance(source, str):
        with open(script_name, 'w') as script_file:
            script_file.write(source)
    else:
        with open(script_name, 'wb') as script_file:
            script_file.write(source)
    return script_name


def interpreter_requires_environment():
    return False


# GRAIL: make_zip_script only WRITES a zip, so it is CPython 3.14.4's, verbatim;
# the two names its __pycache__ branch reaches are imported as CPython's module does.
try:
    from importlib.util import source_from_cache
except ImportError:
    pass
try:
    from test.support.import_helper import make_legacy_pyc
except ImportError:
    pass


def make_zip_script(zip_dir, zip_basename, script_name, name_in_zip=None):
    import zipfile
    zip_filename = zip_basename+os.extsep+'zip'
    zip_name = os.path.join(zip_dir, zip_filename)
    with zipfile.ZipFile(zip_name, 'w') as zip_file:
        if name_in_zip is None:
            parts = script_name.split(os.sep)
            if len(parts) >= 2 and parts[-2] == '__pycache__':
                legacy_pyc = make_legacy_pyc(source_from_cache(script_name))
                name_in_zip = os.path.basename(legacy_pyc)
                script_name = legacy_pyc
            else:
                name_in_zip = os.path.basename(script_name)
        zip_file.write(script_name, name_in_zip)
    #if test.support.verbose:
    #    with zipfile.ZipFile(zip_name, 'r') as zip_file:
    #        print 'Contents of %r:' % zip_name
    #        zip_file.printdir()
    return zip_name, os.path.join(zip_name, name_in_zip)

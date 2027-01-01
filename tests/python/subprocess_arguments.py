"""What subprocess hands to the child, and what it refuses (#3870, #3871, #3872).

Three ways a command could run on something other than what the program asked for,
with no error: an option the child could not be given was dropped, a bytes
argument was sent as its repr, and a text was cut at a NUL.

Every expectation here was measured against CPython 3.14.
"""

import os
import pathlib
import subprocess
import tempfile

RESULTS = {}


def check(name, got, want):
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def mismatches():
    return sorted('%s -- %s' % (k, v) for k, v in RESULTS.items() if v is not True)


def out(args, **kwargs):
    """The child's output, or its status, or the exception's type and text."""
    try:
        r = subprocess.run(args, stdout=subprocess.PIPE, **kwargs)
    except Exception as exc:
        if isinstance(exc, OSError):
            return (type(exc).__name__, exc.errno, exc.filename)
        return (type(exc).__name__, str(exc))
    return r.stdout if r.returncode == 0 else r.returncode


def kind(args, **kwargs):
    r = out(args, **kwargs)
    return r[0] if isinstance(r, tuple) else r


ROOT = os.path.realpath(tempfile.mkdtemp())
ECHO = '/bin/echo'
PRINTF = '/usr/bin/printf'
SH = '/bin/sh'
NOT_TEXT = 'expected str, bytes or os.PathLike object, not int'


def path(*names):
    return os.path.join(ROOT, *names)


def script(name, text):
    with open(path(name), 'w') as f:
        f.write('#!/bin/sh\n' + text + '\n')
    os.chmod(path(name), 0o755)


# ------------------------------------------------- options: done, or refused

check('umask', out([SH, '-c', 'umask'], umask=0o077), out([SH, '-c', 'umask 077; umask']))
check('umask_of_zero', out([SH, '-c', 'umask'], umask=0), out([SH, '-c', 'umask 0; umask']))
check('umask_with_cwd_and_env',
      out([SH, '-c', 'umask; pwd; echo $A'], umask=0o027, cwd=ROOT, env={'A': 'b c'}),
      out([SH, '-c', 'umask 027; umask']) + ROOT.encode() + b'\nb c\n')
check('umask_of_a_str', kind([ECHO, 'x'], umask='7'), 'TypeError')
check('an_unknown_keyword', kind([ECHO, 'x'], no_such_keyword=1), 'TypeError')
check('an_unknown_keyword_to_popen_is_named',
      'no_such_keyword' in str(out([ECHO, 'x'], no_such_keyword=1)), True)


def rights(**kwargs):
    """CPython does it, or the system refuses it to an ordinary user.  Grail
    cannot, and says so.  What it must not do is run the child regardless."""
    r = out([SH, '-c', 'id -u; id -g; id -G'], **kwargs)
    if isinstance(r, tuple):
        return r[0] in ('PermissionError', 'ValueError')
    return os.getuid() == 0 or 'user' in kwargs or 'group' in kwargs


check('user', rights(user=os.getuid()), True)
check('group', rights(group=os.getgid()), True)
check('extra_groups', rights(extra_groups=[]), True)
check('no_such_user', kind([ECHO, 'x'], user='no-such-user-here') in ('KeyError', 'ValueError'), True)
check('extra_groups_of_minus_one', kind([ECHO, 'x'], extra_groups=[-1]), 'ValueError')
check('startupinfo', out([ECHO, 'x'], startupinfo=1),
      ('ValueError', 'startupinfo is only supported on Windows platforms'))
check('creationflags', out([ECHO, 'x'], creationflags=1),
      ('ValueError', 'creationflags is only supported on Windows platforms'))
check('pipesize', out([ECHO, 'x'], pipesize=8192), b'x\n')
check('pipesize_of_a_str', out([ECHO, 'x'], pipesize='1'),
      ('TypeError', 'pipesize must be an integer'))

# ------------------------------------------------- arguments: str, bytes, paths

check('bytes_argument', out([ECHO, b'hi']), b'hi\n')
check('bytes_program', out([b'/bin/echo', 'hi']), b'hi\n')
check('bytes_executable', out(['x', 'hi'], executable=b'/bin/echo'), b'hi\n')
check('path_executable', out(['x', 'hi'], executable=pathlib.Path(ECHO)), b'hi\n')
check('bytes_program_on_path', out([b'echo', 'hi']), b'hi\n')
check('bytes_command_for_a_shell', out(b'echo hi there', shell=True), b'hi there\n')
check('list_for_a_shell', out(['echo $0 $1', 'a', b'b'], shell=True), b'a b\n')
check('path_as_args', out(pathlib.Path('/bin/pwd'), cwd=ROOT), ROOT.encode() + b'\n')
check('path_argument', out([ECHO, pathlib.Path('/a/b')]), b'/a/b\n')
check('path_for_a_shell', out(pathlib.Path('/bin/pwd'), shell=True),
      ('TypeError', 'path-like args is not allowed when shell is true'))
check('tuple_of_args', out((ECHO, 'a', 'b')), b'a b\n')
check('int_argument', out([ECHO, 1]), ('TypeError', NOT_TEXT))
check('int_program', kind([1]), 'TypeError')
check('no_args', kind([]), 'IndexError')
check('unicode_argument', out([PRINTF, '%s', 'é☃\U0001f600']), 'é☃\U0001f600'.encode())
check('latin1_argument', out([PRINTF, '%s', 'é']), 'é'.encode())
check('undecodable_bytes_argument', out([PRINTF, '%s', b'\xff\xe9']), b'\xff\xe9')
check('surrogate_escaped_argument', out([PRINTF, '%s', '\udcff']), b'\xff')
check('undecodable_bytes_through_the_shell_wrapper',
      out([PRINTF, '%s', b'\xff'], cwd=ROOT), b'\xff')
check('quotes_and_dollars', out([PRINTF, '%s', '\'"$HOME`x`\\'], cwd=ROOT), b'\'"$HOME`x`\\')
check('empty_argument', out([PRINTF, '[%s]', '', 'a']), b'[][a]')

# ------------------------------------------------- a NUL is refused, not a cut

NUL = ('ValueError', 'embedded null byte')
check('nul_in_an_argument', out([ECHO, 'a\0b']), NUL)
check('nul_in_a_bytes_argument', out([ECHO, b'a\0b']), NUL)
# posix_spawn, which CPython uses here on Linux, words it differently.
check('nul_in_the_program', kind(['/bin/echo\0x', 'a']), 'ValueError')
check('nul_in_a_shell_command', out('echo a\0b', shell=True), NUL)
check('nul_in_a_value', out([ECHO], env={'A': 'x\0y'}), NUL)
check('nul_in_a_name', out([ECHO], env={'A\0B': 'x'}), NUL)
check('nul_in_cwd', out([ECHO], cwd='/tmp\0x'), NUL)

# ------------------------------------------------- the environment

SHOW = [SH, '-c', 'echo "$A"']
check('env', out(SHOW, env={'A': 'one two'}), b'one two\n')
check('env_of_bytes', out(SHOW, env={b'A': b'\xff'}), b'\xff\n')
check('env_unicode', out(SHOW, env={'A': 'é☃'}), 'é☃\n'.encode())
check('env_name_with_an_equals_sign', out([ECHO], env={'A=B': 'x'}),
      ('ValueError', 'illegal environment variable name'))
check('env_value_with_an_equals_sign', out(SHOW, env={'A': 'b=c'}), b'b=c\n')
check('env_name_like_an_option', out(SHOW, env={'-i': 'x', 'A': 'y'}), b'y\n')
check('env_value_of_an_int', out([ECHO], env={'A': 1}), ('TypeError', NOT_TEXT))
check('env_empty', out([ECHO, 'x'], env={}), b'x\n')

# ------------------------------------------------- the directory and the program

os.mkdir(path('-'))
os.mkdir(path('sub'))
os.mkdir(path('elsewhere'))
os.mkdir(path('elsewhere', 'sub'))
script('here', 'echo here')
script(os.path.join('sub', 'there'), 'echo there')
with open(path('plain'), 'w') as f:
    f.write('text')
os.chmod(path('plain'), 0o644)
MISSING = path('missing')
check('cwd_missing', out([ECHO, 'x'], cwd=MISSING), ('FileNotFoundError', 2, MISSING))
check('cwd_a_file', out([ECHO, 'x'], cwd=path('plain')), ('NotADirectoryError', 20, path('plain')))
check('cwd_missing_comes_before_a_missing_program',
      out([MISSING], cwd=path('missing2')), ('FileNotFoundError', 2, path('missing2')))
check('cwd_bytes', out(['/bin/pwd'], cwd=ROOT.encode()), ROOT.encode() + b'\n')
check('cwd_int', kind([ECHO, 'x'], cwd=1.5), 'TypeError')

_before = os.getcwd()
os.chdir(ROOT)
os.environ['CDPATH'] = path('elsewhere')
try:
    check('cwd_relative_ignores_cdpath', out(['/bin/pwd'], cwd='sub'), path('sub').encode() + b'\n')
    check('cwd_named_dash', out(['/bin/pwd'], cwd='-'), path('-').encode() + b'\n')
    check('program_relative_to_a_relative_cwd', out(['./there'], cwd='sub'), b'there\n')
    check('program_relative', out(['./here']), b'here\n')
finally:
    del os.environ['CDPATH']
    os.chdir(_before)
check('program_relative_to_cwd', out(['./there'], cwd=path('sub')), b'there\n')
check('program_in_a_subdirectory_of_cwd', out(['sub/there'], cwd=ROOT), b'there\n')
check('program_not_in_cwd', out(['./here'], cwd=path('sub')), ('FileNotFoundError', 2, './here'))
check('program_missing', out([MISSING]), ('FileNotFoundError', 2, MISSING))
check('program_missing_as_bytes', out([MISSING.encode()]), ('FileNotFoundError', 2, MISSING.encode()))
check('program_not_executable', out([path('plain')]), ('PermissionError', 13, path('plain')))
check('program_a_directory', out([path('sub')]), ('PermissionError', 13, path('sub')))
check('program_under_a_file', out([path('plain', 'x')]),
      ('NotADirectoryError', 20, path('plain', 'x')))

# ------------------------------------------------- run, call and check_output


def raised(fn, *args, **kwargs):
    try:
        return fn(*args, **kwargs)
    except Exception as exc:
        return (type(exc).__name__, str(exc))


check('check_output_with_check', raised(subprocess.check_output, [ECHO], check=True),
      ('ValueError', 'check argument not allowed, it will be overridden.'))
check('check_output_with_stdout', raised(subprocess.check_output, [ECHO], stdout=1),
      ('ValueError', 'stdout argument not allowed, it will be overridden.'))
check('check_output_input_none', raised(subprocess.check_output, ['/bin/cat'], input=None), b'')
check('check_output_input_none_text',
      raised(subprocess.check_output, ['/bin/cat'], input=None, text=True), '')
check('run_with_stdin_and_input',
      raised(subprocess.run, ['/bin/cat'], input=b'', stdin=subprocess.PIPE),
      ('ValueError', 'stdin and input arguments may not both be used.'))
check('run_capturing_and_stdout',
      raised(subprocess.run, [ECHO], capture_output=True, stdout=subprocess.PIPE),
      ('ValueError', 'stdout and stderr arguments may not be used with capture_output.'))
check('run_bufsize_by_position',
      raised(lambda: subprocess.run([ECHO, 'x'], 0, stdout=subprocess.PIPE).stdout), b'x\n')
check('call_with_args_by_keyword', raised(subprocess.call, args=[SH, '-c', 'exit 3']), 3)
check('check_call_names_the_command',
      raised(subprocess.check_call, args=[SH, '-c', 'exit 3']),
      ('CalledProcessError',
       "Command '['/bin/sh', '-c', 'exit 3']' returned non-zero exit status 3."))

if __name__ == '__main__':
    for k, v in RESULTS.items():
        print('%-4s %s%s' % ('OK' if v is True else 'FAIL', k, '' if v is True else ': ' + v))

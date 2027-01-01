"""Child processes for Grail, over GemStone's GsHostProcess.

This module used to be a refusal stub whose docstring said "Grail gems do not
spawn child OS processes".  That was never true of the VM: ``GsHostProcess``
forks with an argv array, hands back the parent ends of the pipes as
non-blocking sockets, reaps with waitpid and kills with a timeout.  The
Smalltalk wrapper is ``_subprocess`` / ``PyHostProcess``
(src/smalltalk/Python/subprocess_module.gs); everything here is ordinary
Python on top of it.

Supported: Popen with args as a list or string, shell=, cwd=, env=, umask=,
stdin/stdout/stderr as PIPE/DEVNULL/STDOUT/None, text= (aka
universal_newlines=) and encoding=/errors=, communicate(input=, timeout=),
poll(), wait(timeout=), returncode with CPython's negative-for-signal
convention, send_signal()/terminate()/kill(), the context-manager protocol,
and run/call/check_call/check_output/getoutput/getstatusoutput.

NOT supported, and each raises rather than lying:

  * preexec_fn, pass_fds, start_new_session, process_group, user, group and
    extra_groups -- the fork primitive takes an argv array and nothing else.
    (umask, cwd and env are set by a /bin/sh that then runs the program.)
  * stdin=/stdout=/stderr= as an arbitrary file object or fd.  A path-backed
    stream would map onto GsHostProcess's stdoutPath:, but a Python file object
    has no descriptor the child could inherit.

Accepted and without effect: close_fds (a child inherits a few descriptors of
the session's, #3904), restore_signals, and pipesize, which CPython too ignores
where the system has no way to set it.  With executable=, the child's argv[0] is
the executable and not args[0].

``stdin``, ``stdout`` and ``stderr`` are file objects over the pipes, as
CPython's are: a read waits for the child, a write to stdin is buffered until
flush() or close(), and wait() deadlocks when the child fills a pipe nobody
reads.  Waiting on a pipe lets the session's other Python threads run.
"""

import errno
import io
import operator
import os
import sys
from time import monotonic as _time

PIPE = -1
STDOUT = -2
DEVNULL = -3

# Mode integers understood by _subprocess.spawn.
_M_INHERIT = 0
_M_PIPE = 1
_M_DEVNULL = 2
_M_STDOUT = 3

_gs = None


def _backend():
    global _gs
    if _gs is None:
        import _subprocess
        _gs = _subprocess
    return _gs


class SubprocessError(Exception):
    pass


class TimeoutExpired(SubprocessError):
    def __init__(self, cmd, timeout, output=None, stderr=None):
        self.cmd = cmd
        self.timeout = timeout
        self.output = output
        self.stderr = stderr

    def __str__(self):
        return ("Command '%s' timed out after %s seconds" %
                (self.cmd, self.timeout))

    @property
    def stdout(self):
        return self.output

    @stdout.setter
    def stdout(self, value):
        self.output = value


class CalledProcessError(SubprocessError):
    def __init__(self, returncode, cmd, output=None, stderr=None):
        self.returncode = returncode
        self.cmd = cmd
        self.output = output
        self.stderr = stderr

    @property
    def stdout(self):
        return self.output

    @stdout.setter
    def stdout(self, value):
        self.output = value

    def __str__(self):
        # CPython 3.14.8's text.  A returncode that is not an int (None, a
        # float) formats instead of raising TypeError; the command is
        # quoted with '%s', not repr'd; the sentence ends in a period.
        if isinstance(self.returncode, int) and self.returncode < 0:
            try:
                import signal
                return "Command '%s' died with %r." % (
                        self.cmd, signal.Signals(-self.returncode))
            except (AttributeError, ValueError):
                # GRAIL: signal has no Signals enum yet, so every signal
                # reads as CPython's text for one it does not know.
                return "Command '%s' died with unknown signal %d." % (
                        self.cmd, -self.returncode)
        return (f"Command '{self.cmd}' returned non-zero "
                f"exit status {self.returncode}.")


class CompletedProcess:
    __class_getitem__ = classmethod(type(list[int]))  # types.GenericAlias, as CPython's

    def __init__(self, args, returncode, stdout=None, stderr=None):
        self.args = args
        self.returncode = returncode
        self.stdout = stdout
        self.stderr = stderr

    def __repr__(self):
        parts = ["args=%s" % repr(self.args), "returncode=%s" % repr(self.returncode)]
        if self.stdout is not None:
            parts.append("stdout=%s" % repr(self.stdout))
        if self.stderr is not None:
            parts.append("stderr=%s" % repr(self.stderr))
        return "CompletedProcess(%s)" % ", ".join(parts)

    def check_returncode(self):
        if self.returncode:
            raise CalledProcessError(self.returncode, self.args,
                                     self.stdout, self.stderr)


def _unsupported(name):
    raise ValueError(
        "%s is not supported in Grail: GsHostProcess forks with an argv array "
        "and no per-child fd or signal control" % name)


def _child_bytes(value):
    """value as execve takes it.  A str, bytes or path, or a TypeError."""
    value = os.fsencode(value)
    if b'\0' in value:
        # The child would get what comes before it.
        raise ValueError("embedded null byte")
    return value


def _check_cwd(cwd):
    """Raise what chdir(cwd) would: the child changes directory in a shell, whose
    failure looks like the program's own."""
    import stat
    if not stat.S_ISDIR(os.stat(cwd).st_mode):
        raise OSError(errno.ENOTDIR, os.strerror(errno.ENOTDIR), cwd)
    if not os.access(cwd, os.X_OK):
        raise OSError(errno.EACCES, os.strerror(errno.EACCES), cwd)


def _norm_stream(value, name):
    """Map a stdin/stdout/stderr argument onto a backend mode int."""
    if value is None:
        return _M_DEVNULL
    if value == PIPE:
        return _M_PIPE
    if value == DEVNULL:
        return _M_DEVNULL
    if value == STDOUT:
        if name != "stderr":
            raise ValueError("STDOUT is only valid for stderr")
        return _M_STDOUT
    raise ValueError(
        "%s=%r is not supported in Grail: use PIPE, DEVNULL, STDOUT or None "
        "(a file object or fd cannot be handed to the child)" % (name, value))


# The handles of Popen objects that were collected with the child still running,
# as CPython's _active: the next Popen reaps those that have ended since.
_active = []


def _cleanup():
    for handle in _active[:]:
        if handle.___poll___() is not None:
            try:
                _active.remove(handle)
            except ValueError:
                pass


class Popen:
    _handle = None

    __class_getitem__ = classmethod(type(list[int]))  # types.GenericAlias, as CPython's

    def __init__(self, args, bufsize=-1, executable=None,
                 stdin=None, stdout=None, stderr=None,
                 preexec_fn=None, close_fds=True, shell=False,
                 cwd=None, env=None, universal_newlines=None,
                 startupinfo=None, creationflags=0, restore_signals=True,
                 start_new_session=False, pass_fds=(), *,
                 user=None, group=None, extra_groups=None,
                 encoding=None, errors=None, text=None, umask=-1, pipesize=-1,
                 process_group=None):
        if preexec_fn is not None:
            _unsupported("preexec_fn")
        # Refused, never ignored: a program passes these to run the child with
        # fewer rights than its own.
        if user is not None:
            _unsupported("user")
        if group is not None:
            _unsupported("group")
        if extra_groups is not None:
            _unsupported("extra_groups")
        if process_group is not None and process_group != -1:
            _unsupported("process_group")
        if startupinfo is not None:
            raise ValueError("startupinfo is only supported on Windows platforms")
        if creationflags != 0:
            raise ValueError("creationflags is only supported on Windows platforms")
        if pass_fds:
            _unsupported("pass_fds")
        if start_new_session:
            _unsupported("start_new_session")

        _cleanup()

        self.args = args
        self.returncode = None
        self._communication_started = False

        if bufsize is None:
            bufsize = -1
        if not isinstance(bufsize, int):
            raise TypeError("bufsize must be an integer")
        if pipesize is not None and not isinstance(pipesize, int):
            raise TypeError("pipesize must be an integer")
        umask = operator.index(umask)
        self.text_mode = encoding or errors or text or universal_newlines
        self.encoding = encoding
        self.errors = errors
        line_buffering = bool(self.text_mode) and bufsize == 1
        if line_buffering:
            # Line buffering is TextIOWrapper's; the binary layer under it is
            # buffered as usual.
            bufsize = -1

        argv = self._build_argv(args, shell, executable)

        in_mode = _norm_stream(stdin, "stdin")
        out_mode = _norm_stream(stdout, "stdout")
        err_mode = _norm_stream(stderr, "stderr")

        # Everything goes to the backend as bytes, which is what execve takes.
        env_pairs = None
        if env is not None:
            env_pairs = []
            for k, v in env.items():
                k = os.fsencode(k)
                if b'=' in k:
                    raise ValueError("illegal environment variable name")
                env_pairs.append(_child_bytes(k + b'=' + os.fsencode(v)))
        program = argv[0]
        argv = [_child_bytes(a) for a in argv]
        cwd_bytes = None
        if cwd is not None:
            cwd_bytes = _child_bytes(cwd)
            _check_cwd(cwd)

        self._handle = _backend().spawn(argv, cwd_bytes, env_pairs,
                                        [in_mode, out_mode, err_mode,
                                         umask if umask >= 0 else None, program])
        # Asked for now: the handle forgets it once the child is reaped.
        self.pid = self._handle.___pid___()

        self.stdin = self._stream(0, "wb", bufsize, line_buffering)
        self.stdout = self._stream(1, "rb", bufsize)
        self.stderr = self._stream(2, "rb", bufsize)
        self._handle.___keep___((self.stdin, self.stdout, self.stderr))

    def _stream(self, which, mode, bufsize, line_buffering=False):
        fd = self._handle.___takePipe___(which)
        if fd is None:
            return None
        stream = io.open(fd, mode, bufsize)
        if self.text_mode:
            if which == 0:
                return io.TextIOWrapper(stream, write_through=True,
                                        line_buffering=line_buffering,
                                        encoding=self.encoding, errors=self.errors)
            return io.TextIOWrapper(stream, encoding=self.encoding, errors=self.errors)
        return stream

    def _build_argv(self, args, shell, executable):
        if isinstance(args, (str, bytes)):
            # Without shell= this is the program itself.
            argv = [args]
        elif isinstance(args, os.PathLike):
            if shell:
                raise TypeError('path-like args is not allowed when '
                                'shell is true')
            argv = [args]
        else:
            argv = list(args)
        if shell:
            argv = ["/bin/sh", "-c"] + argv
        if executable is None:
            executable = argv[0]
        return [executable] + argv[1:]

    def poll(self):
        rc = self._handle.___poll___()
        if rc is not None:
            self.returncode = rc
        return self.returncode

    def wait(self, timeout=None):
        ms = None if timeout is None else int(timeout * 1000)
        rc = self._handle.___waitMs___(ms)
        if rc is None:
            raise TimeoutExpired(self.args, timeout)
        self.returncode = rc
        return rc

    def communicate(self, input=None, timeout=None):
        """Send input, read stdout and stderr to their end, and wait.

        Answers (stdout, stderr), None for one that is not a pipe.  After a
        TimeoutExpired it can be called again, and nothing is lost.
        """
        if self._communication_started and input:
            raise ValueError("Cannot send input after starting communication")

        if (timeout is None and not self._communication_started and
                [self.stdin, self.stdout, self.stderr].count(None) >= 2):
            # One pipe at most: nothing can deadlock.
            stdout = None
            stderr = None
            if self.stdin:
                self._stdin_write(input)
            elif self.stdout:
                stdout = self.stdout.read()
                self.stdout.close()
            elif self.stderr:
                stderr = self.stderr.read()
                self.stderr.close()
            self.wait()
            return (stdout, stderr)

        endtime = None if timeout is None else _time() + timeout
        try:
            return self._communicate(input, endtime, timeout)
        finally:
            self._communication_started = True

    def _stdin_write(self, input):
        if input:
            try:
                self.stdin.write(input)
            except BrokenPipeError:
                pass  # communicate() must ignore broken pipe errors.
        try:
            self.stdin.close()
        except BrokenPipeError:
            pass

    def _communicate(self, input, endtime, orig_timeout):
        if self.stdin and not self._communication_started:
            # Flush what write() left, and close when there is nothing to send.
            try:
                self.stdin.flush()
            except BrokenPipeError:
                pass
            except ValueError:
                if not self.stdin.closed:
                    raise
            if not input:
                try:
                    self.stdin.close()
                except BrokenPipeError:
                    pass
        if not self._communication_started:
            self._output = ([], [])
            self._input_offset = 0
            if input is not None and self.text_mode:
                input = input.encode(self.stdin.encoding, self.stdin.errors)
            self._input = bytes(input) if input else b""

        while True:
            timeout = self._remaining_time(endtime)
            fds = [None if s is None or s.closed else s.fileno()
                   for s in (self.stdin, self.stdout, self.stderr)]
            out, err, self._input_offset, state = self._handle.___exchange___(
                fds[0], self._input, self._input_offset, fds[1], fds[2],
                None if timeout is None else max(0, int(timeout * 1000)))
            if out:
                self._output[0].append(out)
            if err:
                self._output[1].append(err)
            if state == 1:
                raise TimeoutExpired(
                    self.args, orig_timeout,
                    output=b"".join(self._output[0]) if self._output[0] else None,
                    stderr=b"".join(self._output[1]) if self._output[1] else None)
            if state == 0:
                break
            # The input is all written.
            try:
                self.stdin.close()
            except BrokenPipeError:
                pass

        for stream in (self.stdout, self.stderr):
            if stream:
                stream.close()
        try:
            self.wait(timeout=self._remaining_time(endtime))
        except TimeoutExpired as exc:
            exc.timeout = orig_timeout
            raise
        return (self._finish(self._output[0], self.stdout),
                self._finish(self._output[1], self.stderr))

    def _finish(self, chunks, stream):
        if stream is None:
            return None
        data = b"".join(chunks)
        if self.text_mode:
            data = data.decode(stream.encoding, stream.errors)
            return data.replace("\r\n", "\n").replace("\r", "\n")
        return data

    def _remaining_time(self, endtime):
        return None if endtime is None else endtime - _time()

    def send_signal(self, sig):
        self._handle.___signal___(int(sig))

    def terminate(self):
        self._handle.___terminate___()

    def kill(self):
        self._handle.___kill___()

    def __del__(self):
        # CPython warns (ResourceWarning) when the child is still running.
        # Here the object is collected some time later, in whatever code is
        # running then, so the warning would name the wrong place.
        handle = self._handle
        if handle is None or handle.___poll___() is not None:
            return
        handle.___abandon___()
        _active.append(handle)

    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc_value, tb):
        if self.stdout:
            self.stdout.close()
        if self.stderr:
            self.stderr.close()
        try:  # Flushing a BufferedWriter may raise an error
            if self.stdin:
                self.stdin.close()
        finally:
            self.wait()


def _optim_args_from_interpreter_flags():
    """Return a list of command-line arguments reproducing the current
    optimization settings in sys.flags."""
    args = []
    value = sys.flags.optimize
    if value > 0:
        args.append('-' + 'O' * value)
    return args


def _args_from_interpreter_flags():
    """Return a list of command-line arguments reproducing the current
    settings in sys.flags, sys.warnoptions and sys._xoptions."""
    flag_opt_map = {
        'debug': 'd',
        # 'inspect': 'i',
        # 'interactive': 'i',
        'dont_write_bytecode': 'B',
        'no_site': 'S',
        'verbose': 'v',
        'bytes_warning': 'b',
        'quiet': 'q',
        # -O is handled in _optim_args_from_interpreter_flags()
    }
    args = _optim_args_from_interpreter_flags()
    for flag, opt in flag_opt_map.items():
        v = getattr(sys.flags, flag)
        if v > 0:
            args.append('-' + opt * v)

    if sys.flags.isolated:
        args.append('-I')
    else:
        if sys.flags.ignore_environment:
            args.append('-E')
        if sys.flags.no_user_site:
            args.append('-s')
        if sys.flags.safe_path:
            args.append('-P')

    # -W options
    warnopts = sys.warnoptions[:]
    xoptions = getattr(sys, '_xoptions', {})
    bytes_warning = sys.flags.bytes_warning
    dev_mode = sys.flags.dev_mode

    if bytes_warning > 1:
        warnopts.remove("error::BytesWarning")
    elif bytes_warning:
        warnopts.remove("default::BytesWarning")
    if dev_mode:
        warnopts.remove('default')
    for opt in warnopts:
        args.append('-W' + opt)

    # -X options
    if dev_mode:
        args.extend(('-X', 'dev'))
    for opt in sorted(xoptions):
        if opt == 'dev':
            # handled above via sys.flags.dev_mode
            continue
        value = xoptions[opt]
        if value is True:
            arg = opt
        else:
            arg = '%s=%s' % (opt, value)
        args.extend(('-X', arg))

    return args


def run(*popenargs,
        input=None, capture_output=False, timeout=None, check=False, **kwargs):
    """Run command with arguments and return a CompletedProcess instance.

    The returned instance will have attributes args, returncode, stdout and
    stderr. By default, stdout and stderr are not captured, and those attributes
    will be None. Pass stdout=PIPE and/or stderr=PIPE in order to capture them,
    or pass capture_output=True to capture both.

    If check is True and the exit code was non-zero, it raises a
    CalledProcessError. The CalledProcessError object will have the return code
    in the returncode attribute, and output & stderr attributes if those streams
    were captured.

    If timeout (seconds) is given and the process takes too long,
     a TimeoutExpired exception will be raised.

    There is an optional argument "input", allowing you to
    pass bytes or a string to the subprocess's stdin.  If you use this argument
    you may not also use the Popen constructor's "stdin" argument, as
    it will be used internally.

    By default, all communication is in bytes, and therefore any "input" should
    be bytes, and the stdout and stderr will be bytes. If in text mode, any
    "input" should be a string, and stdout and stderr will be strings decoded
    according to locale encoding, or by "encoding" if set. Text mode is
    triggered by setting any of text, encoding, errors or universal_newlines.

    The other arguments are the same as for the Popen constructor.
    """
    if input is not None:
        if kwargs.get('stdin') is not None:
            raise ValueError('stdin and input arguments may not both be used.')
        kwargs['stdin'] = PIPE

    if capture_output:
        if kwargs.get('stdout') is not None or kwargs.get('stderr') is not None:
            raise ValueError('stdout and stderr arguments may not be used '
                             'with capture_output.')
        kwargs['stdout'] = PIPE
        kwargs['stderr'] = PIPE

    with Popen(*popenargs, **kwargs) as process:
        try:
            stdout, stderr = process.communicate(input, timeout=timeout)
        except TimeoutExpired:
            process.kill()
            # POSIX _communicate already populated the output so
            # far into the TimeoutExpired exception.
            process.wait()
            raise
        except:  # Including KeyboardInterrupt, communicate handled that.
            process.kill()
            # We don't call process.wait() as .__exit__ does that for us.
            raise
        retcode = process.poll()
        if check and retcode:
            raise CalledProcessError(retcode, process.args,
                                     output=stdout, stderr=stderr)
    return CompletedProcess(process.args, retcode, stdout, stderr)


def call(*popenargs, timeout=None, **kwargs):
    """Run command with arguments.  Wait for command to complete or
    for timeout seconds, then return the returncode attribute.

    The arguments are the same as for the Popen constructor.  Example:

    retcode = call(["ls", "-l"])
    """
    with Popen(*popenargs, **kwargs) as p:
        try:
            return p.wait(timeout=timeout)
        except:  # Including KeyboardInterrupt, wait handled that.
            p.kill()
            # We don't call p.wait() again as p.__exit__ does that for us.
            raise


def check_call(*popenargs, **kwargs):
    """Run command with arguments.  Wait for command to complete.  If
    the exit code was zero then return, otherwise raise
    CalledProcessError.  The CalledProcessError object will have the
    return code in the returncode attribute.

    The arguments are the same as for the call function.  Example:

    check_call(["ls", "-l"])
    """
    retcode = call(*popenargs, **kwargs)
    if retcode:
        cmd = kwargs.get("args")
        if cmd is None:
            cmd = popenargs[0]
        raise CalledProcessError(retcode, cmd)
    return 0


def check_output(*popenargs, timeout=None, **kwargs):
    for kw in ('stdout', 'check'):
        if kw in kwargs:
            raise ValueError(f'{kw} argument not allowed, it will be overridden.')

    if 'input' in kwargs and kwargs['input'] is None:
        # Explicitly passing input=None was previously equivalent to passing an
        # empty string. That is maintained here for backwards compatibility.
        if kwargs.get('universal_newlines') or kwargs.get('text') or kwargs.get('encoding') \
                or kwargs.get('errors'):
            empty = ''
        else:
            empty = b''
        kwargs['input'] = empty

    return run(*popenargs, stdout=PIPE, timeout=timeout, check=True,
               **kwargs).stdout


def getstatusoutput(cmd, encoding=None, errors=None):
    """(status, output) with stderr folded in and one trailing newline removed."""
    try:
        data = check_output(cmd, shell=True, stderr=STDOUT, text=True,
                            encoding=encoding, errors=errors)
        status = 0
    except CalledProcessError as exc:
        data = exc.output
        status = exc.returncode
    if data and data[-1:] == "\n":
        data = data[:-1]
    return (status, data)


def getoutput(cmd, encoding=None, errors=None):
    return getstatusoutput(cmd, encoding=encoding, errors=errors)[1]

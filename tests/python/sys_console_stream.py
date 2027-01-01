"""Fixtures for SysConsoleStreamTestCase -- sys.stdout / sys.stderr as real
writable stream objects.

Both were the Python None singleton.  That is invisible for as long as
everything writes with ``print'' -- Grail's print treats a None sys.stdout as
"write to the console" -- and it stops being invisible the moment vendored
CPython source writes the way CPython writes, THROUGH the stream object:

  * ``argparse.ArgumentParser.print_help()'' reaches ``_print_message(text,
    _sys.stdout)'', whose body is ``try: file.write(message) except
    (AttributeError, OSError): pass''.  ``None.write'' is an AttributeError, so
    it was SWALLOWED: ``--help'' rendered its help and printed nothing, with no
    error and no exit-code change.  ``parser.error(...)'' lost its message the
    same way while still exiting 2.
  * ``traceback.print_exc()'' failed LOUDLY on the same thing:
    ``AttributeError: 'NoneType' object has no attribute 'write'''.

Everything here is measured against CPython 3.14 and is SILENT under it -- no
check writes visible text to the real stdout, because this file is run as a
script by scripts/check_python_fixtures.sh and its output is parsed.  What the
console stream does with a NON-empty write cannot be observed from Python at
all (the text goes to the terminal), so that half is pinned in Smalltalk by
SysConsoleStreamTestCase, which installs a capturing console.
"""

import io
import sys
import traceback


def the_streams_are_not_none():
    """THE DEFECT, in one line."""
    return sys.stdout is not None and sys.stderr is not None


def stdout_is_the_same_object_as_dunder_stdout():
    """CPython keeps the original stream in the dunder name and starts the
    plain name pointing at the same object."""
    return sys.stdout is sys.__stdout__ and sys.stderr is sys.__stderr__


def the_streams_report_cpython_s_names():
    return (sys.__stdout__.name, sys.__stderr__.name) == ('<stdout>',
                                                          '<stderr>')


def the_mode_is_write():
    return sys.__stdout__.mode == 'w' and sys.__stderr__.mode == 'w'


def an_empty_write_answers_zero():
    """write() answers the number of CHARACTERS written.  Only the empty case
    can be checked here without putting text on a terminal; the counted case is
    in SysConsoleStreamTestCase, against a capturing console."""
    return sys.__stdout__.write('') == 0 and sys.__stderr__.write('') == 0


def write_rejects_a_non_str():
    """CPython raises rather than stringifying."""
    try:
        sys.__stdout__.write(5)
        return 'NOT RAISED'
    except TypeError:
        return True


def the_protocol_predicates_answer():
    out = sys.__stdout__
    return (out.writable(), out.readable(), out.closed) == (True, False, False)


def isatty_answers_a_bool():
    """The VALUE is not pinned: it depends on where the process's stdout is
    pointing, and Grail answers False in a session that ./grail did not
    start."""
    return isinstance(sys.__stdout__.isatty(), bool)


def encoding_and_errors_are_strings():
    """The values differ by platform and by stream (CPython gives stderr
    'backslashreplace'), so only their type is pinned."""
    return (isinstance(sys.__stdout__.encoding, str)
            and isinstance(sys.__stdout__.errors, str))


def flush_answers_none():
    return sys.__stdout__.flush() is None and sys.__stderr__.flush() is None


def a_reassigned_stdout_still_redirects_print():
    """test.support.captured_stdout()'s whole mechanism, and the behaviour a
    real sys.stdout must not disturb: an assignment is a redirect, and the
    stream object is restorable."""
    before = sys.stdout
    buf = io.StringIO()
    sys.stdout = buf
    try:
        print('123')
        sys.stdout.write('abc')
    finally:
        sys.stdout = before
    return buf.getvalue() == '123\nabc' and sys.stdout is before


def print_exc_writes_to_sys_stderr():
    """The loud symptom.  print_exc() reads sys.stderr at CALL time and writes
    through it; with sys.stderr None that was an AttributeError."""
    buf = io.StringIO()
    before = sys.stderr
    sys.stderr = buf
    try:
        try:
            raise ValueError('boom')
        except ValueError:
            traceback.print_exc()
    finally:
        sys.stderr = before
    return 'ValueError: boom' in buf.getvalue()


def an_argparse_style_print_message_is_not_swallowed():
    """argparse's _print_message, spelled out: the ``except AttributeError:
    pass'' is what turned a missing stream into silence rather than a report.
    Nothing is swallowed once the stream is real."""
    def _print_message(message, file=None):
        if message:
            if file is None:
                file = sys.stderr
            try:
                file.write(message)
            except (AttributeError, OSError):
                pass

    buf = io.StringIO()
    before = sys.stdout
    sys.stdout = buf
    try:
        _print_message('usage: prog [-h]\n', sys.stdout)
    finally:
        sys.stdout = before
    return buf.getvalue() == 'usage: prog [-h]\n'




# ---- the binary layer: sys.std*.buffer (#2764) -----------------------------


def the_streams_have_a_buffer():
    """Each standard stream has a binary stream under it, and it is the same
    object every time it is read: argparse.FileType('rb') answers
    ``sys.stdin.buffer'' for '-', and test_argparse compares it by equality."""
    return all(s.buffer is s.buffer
               for s in (sys.__stdin__, sys.__stdout__, sys.__stderr__))


def the_buffers_report_cpython_s_types():
    return ([type(s.buffer).__name__
             for s in (sys.__stdin__, sys.__stdout__, sys.__stderr__)]
            == ['BufferedReader', 'BufferedWriter', 'BufferedWriter'])


def the_buffers_report_cpython_s_names_and_modes():
    return ([(s.buffer.name, s.buffer.mode)
             for s in (sys.__stdin__, sys.__stdout__, sys.__stderr__)]
            == [('<stdin>', 'rb'), ('<stdout>', 'wb'), ('<stderr>', 'wb')])


def the_buffers_are_buffered_io():
    return (isinstance(sys.__stdout__.buffer, io.BufferedIOBase)
            and isinstance(sys.__stdout__.buffer, io.BufferedWriter)
            and isinstance(sys.__stdin__.buffer, io.BufferedReader))


def a_buffer_repr_is_cpython_s():
    return (repr(sys.__stdout__.buffer)
            == "<_io.BufferedWriter name='<stdout>'>")


def an_empty_buffer_write_answers_zero():
    """write() answers the number of BYTES written; the counted case is in
    SysConsoleStreamTestCase, against a capturing console."""
    return (sys.__stdout__.buffer.write(b'') == 0
            and sys.__stderr__.buffer.write(bytearray()) == 0)


def a_buffer_write_rejects_a_str():
    try:
        sys.__stdout__.buffer.write('text')
        return 'NOT RAISED'
    except TypeError:
        return True


def the_buffer_protocol_predicates_answer():
    out, inp = sys.__stdout__.buffer, sys.__stdin__.buffer
    return ((out.writable(), out.readable(), out.closed)
            == (True, False, False)
            and (inp.writable(), inp.readable(), inp.closed)
            == (False, True, False))


def fileno_is_unsupported():
    """A GRAIL LIMIT, expected to disagree with CPython (which answers 1).
    In a script that ./grail runs it is 1 there too, and this check fails.  In
    any other session, as in SUnit's, the sink may be the Transcript or a
    ClientForwarder whose descriptor lives in the client process, and
    descriptor 1 is the gem's own.  io.UnsupportedOperation is an OSError
    subclass, so ``except OSError'' around fileno() catches it."""
    try:
        sys.__stdout__.fileno()
        return False
    except OSError:
        return True


if __name__ == '__main__':
    checks = [
        the_streams_are_not_none,
        stdout_is_the_same_object_as_dunder_stdout,
        the_streams_report_cpython_s_names,
        the_mode_is_write,
        an_empty_write_answers_zero,
        write_rejects_a_non_str,
        the_protocol_predicates_answer,
        isatty_answers_a_bool,
        encoding_and_errors_are_strings,
        flush_answers_none,
        a_reassigned_stdout_still_redirects_print,
        print_exc_writes_to_sys_stderr,
        an_argparse_style_print_message_is_not_swallowed,
        the_streams_have_a_buffer,
        the_buffers_report_cpython_s_types,
        the_buffers_report_cpython_s_names_and_modes,
        the_buffers_are_buffered_io,
        a_buffer_repr_is_cpython_s,
        an_empty_buffer_write_answers_zero,
        a_buffer_write_rejects_a_str,
        the_buffer_protocol_predicates_answer,
    ]
    grail_only = [
        fileno_is_unsupported,
    ]
    for fn in checks:
        print('%-4s %s' % ('OK' if fn() is True else 'FAIL', fn.__name__))
    # These assert a Grail LIMITATION, so CPython is expected to disagree.
    print('--- documented Grail limits: CPython is expected to differ ---')
    for fn in grail_only:
        print('%-5s %s' % ('XPASS' if fn() is True else 'XFAIL', fn.__name__))

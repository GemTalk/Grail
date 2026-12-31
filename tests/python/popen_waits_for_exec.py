"""Popen returns once the child has called exec (#3638).

Until then the child is a copy of the process that forked it, with that
process's signal handlers.  Grail's Popen returned as soon as it had forked, so
a signal sent at once could meet the gem's handler: SIGSTOP was lost, and SIGBUS
or SIGSEGV printed the gem's fault report instead of killing the child.
"""

import os
import signal
import subprocess


def ended_by(name, tries=8):
    """How children end that signal name is sent to at once."""
    ends = set()
    for _ in range(tries):
        p = subprocess.Popen(['/bin/sleep', '30'])
        p.send_signal(getattr(signal, name))
        try:
            ends.add(signal.Signals(-p.wait(timeout=10)).name)
        except subprocess.TimeoutExpired:
            ends.add('not at all')
            p.kill()
            p.wait()
    return sorted(ends)


def stopped_at_once(count=6):
    """Children sent SIGSTOP at once stop, and end once they are continued.

    waitpid reports the stop, so the answer does not depend on how fast the
    machine is.  A child that lost the signal ends by itself and is counted.

    Not /bin/sh: macOS's execs the real shell about a millisecond after it
    starts, and loses a SIGSTOP that arrives then, under CPython too.
    """
    stopped, ends = 0, []
    for _ in range(count):
        p = subprocess.Popen(['/bin/sleep', '5'])
        p.send_signal(signal.SIGSTOP)
        status = os.waitpid(p.pid, os.WUNTRACED)[1]
        if not os.WIFSTOPPED(status):
            ends.append('ended')
            continue
        stopped += os.WSTOPSIG(status) == signal.SIGSTOP
        p.send_signal(signal.SIGTERM)       # held until it is continued
        p.send_signal(signal.SIGCONT)
        ends.append(p.wait(timeout=10))
    return stopped, ends


def not_a_program():
    """A file exec refuses: Popen reports it, or the child does, promptly."""
    try:
        return subprocess.Popen(['/etc/passwd']).wait(timeout=10) != 0
    except OSError:
        return True


r = {
    'SIGSTOP at once': stopped_at_once(),
    'SIGBUS at once': ended_by('SIGBUS'),
    'SIGSEGV at once': ended_by('SIGSEGV'),
    'SIGTERM at once': ended_by('SIGTERM'),
    'a file that is not a program': not_a_program(),
}
EXPECTED = {
    'SIGSTOP at once': (6, [-15] * 6),
    'SIGBUS at once': ['SIGBUS'],
    'SIGSEGV at once': ['SIGSEGV'],
    'SIGTERM at once': ['SIGTERM'],
    'a file that is not a program': True,
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

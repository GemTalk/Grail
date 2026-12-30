"""signal's numbers are this platform's (#3628).

Grail had Darwin's on Linux too, so Popen.send_signal(signal.SIGUSR1) sent
SIGPWR there.  Both tables are CPython 3.14's own answers, and this file checks
the one for the platform it runs on; SignalNumbersTestCase loads Grail's _signal
as the other platform's as well.
"""

import signal
import subprocess
import sys

NUMBERS = {
    'darwin': {'NSIG': 32,
    'SIGABRT': 6,
    'SIGALRM': 14,
    'SIGBUS': 10,
    'SIGCHLD': 20,
    'SIGCONT': 19,
    'SIGEMT': 7,
    'SIGFPE': 8,
    'SIGHUP': 1,
    'SIGILL': 4,
    'SIGINFO': 29,
    'SIGINT': 2,
    'SIGIO': 23,
    'SIGIOT': 6,
    'SIGKILL': 9,
    'SIGPIPE': 13,
    'SIGPROF': 27,
    'SIGQUIT': 3,
    'SIGSEGV': 11,
    'SIGSTOP': 17,
    'SIGSYS': 12,
    'SIGTERM': 15,
    'SIGTRAP': 5,
    'SIGTSTP': 18,
    'SIGTTIN': 21,
    'SIGTTOU': 22,
    'SIGURG': 16,
    'SIGUSR1': 30,
    'SIGUSR2': 31,
    'SIGVTALRM': 26,
    'SIGWINCH': 28,
    'SIGXCPU': 24,
    'SIGXFSZ': 25},
    'linux': {'NSIG': 65,
    'SIGABRT': 6,
    'SIGALRM': 14,
    'SIGBUS': 7,
    'SIGCHLD': 17,
    'SIGCLD': 17,
    'SIGCONT': 18,
    'SIGFPE': 8,
    'SIGHUP': 1,
    'SIGILL': 4,
    'SIGINT': 2,
    'SIGIO': 29,
    'SIGIOT': 6,
    'SIGKILL': 9,
    'SIGPIPE': 13,
    'SIGPOLL': 29,
    'SIGPROF': 27,
    'SIGPWR': 30,
    'SIGQUIT': 3,
    'SIGRTMAX': 64,
    'SIGRTMIN': 34,
    'SIGSEGV': 11,
    'SIGSTKFLT': 16,
    'SIGSTOP': 19,
    'SIGSYS': 31,
    'SIGTERM': 15,
    'SIGTRAP': 5,
    'SIGTSTP': 20,
    'SIGTTIN': 21,
    'SIGTTOU': 22,
    'SIGURG': 23,
    'SIGUSR1': 10,
    'SIGUSR2': 12,
    'SIGVTALRM': 26,
    'SIGWINCH': 28,
    'SIGXCPU': 24,
    'SIGXFSZ': 25},
}

# What strsignal says, but for the number Darwin's strsignal(3) adds and the
# words it has of its own.
LINUX_DESCRIPTIONS = {1: 'Hangup',
 2: 'Interrupt',
 3: 'Quit',
 4: 'Illegal instruction',
 5: 'Trace/breakpoint trap',
 6: 'Aborted',
 7: 'Bus error',
 8: 'Floating point exception',
 9: 'Killed',
 10: 'User defined signal 1',
 11: 'Segmentation fault',
 12: 'User defined signal 2',
 13: 'Broken pipe',
 14: 'Alarm clock',
 15: 'Terminated',
 16: 'Stack fault',
 17: 'Child exited',
 18: 'Continued',
 19: 'Stopped (signal)',
 20: 'Stopped',
 21: 'Stopped (tty input)',
 22: 'Stopped (tty output)',
 23: 'Urgent I/O condition',
 24: 'CPU time limit exceeded',
 25: 'File size limit exceeded',
 26: 'Virtual timer expired',
 27: 'Profiling timer expired',
 28: 'Window changed',
 29: 'I/O possible',
 30: 'Power failure',
 31: 'Bad system call',
 32: None,
 33: None,
 34: 'Real-time signal 0',
 35: 'Real-time signal 1',
 36: 'Real-time signal 2',
 37: 'Real-time signal 3',
 38: 'Real-time signal 4',
 39: 'Real-time signal 5',
 40: 'Real-time signal 6',
 41: 'Real-time signal 7',
 42: 'Real-time signal 8',
 43: 'Real-time signal 9',
 44: 'Real-time signal 10',
 45: 'Real-time signal 11',
 46: 'Real-time signal 12',
 47: 'Real-time signal 13',
 48: 'Real-time signal 14',
 49: 'Real-time signal 15',
 50: 'Real-time signal 16',
 51: 'Real-time signal 17',
 52: 'Real-time signal 18',
 53: 'Real-time signal 19',
 54: 'Real-time signal 20',
 55: 'Real-time signal 21',
 56: 'Real-time signal 22',
 57: 'Real-time signal 23',
 58: 'Real-time signal 24',
 59: 'Real-time signal 25',
 60: 'Real-time signal 26',
 61: 'Real-time signal 27',
 62: 'Real-time signal 28',
 63: 'Real-time signal 29',
 64: 'Real-time signal 30'}


def numbers(module):
    return {n: int(getattr(module, n)) for n in dir(module)
            if n == 'NSIG' or n.startswith('SIG') and n[3:4].isalpha()}


def valid(platform):
    return set(range(1, 32)) | (set(range(34, 65)) if platform == 'linux' else set())


def differences(module, platform):
    """What of module's is not platform's: the empty list is right."""
    expected, actual = NUMBERS[platform], numbers(module)
    out = [(n, actual.get(n), expected.get(n)) for n in sorted(set(actual) | set(expected))
           if actual.get(n) != expected.get(n)]
    if {int(s) for s in module.valid_signals()} != valid(platform):
        out.append('valid_signals')
    if platform == 'linux':
        out += [(n, module.strsignal(n), text) for n, text in LINUX_DESCRIPTIONS.items()
                if module.strsignal(n) != text]
    return out


def killed_by(name):
    """A child that signal name kills reports that number."""
    p = subprocess.Popen(['/bin/sleep', '30'])
    p.send_signal(getattr(signal, name))
    return -p.wait() == getattr(signal, name)


r = {
    'numbers': differences(signal, sys.platform),
    'a child killed by SIGUSR1': killed_by('SIGUSR1'),
    'a child killed by SIGBUS': killed_by('SIGBUS'),
}
EXPECTED = {
    'numbers': [],
    'a child killed by SIGUSR1': True,
    'a child killed by SIGBUS': True,
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

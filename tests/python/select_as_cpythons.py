"""select.select, select.poll and selectors against CPython's (#3873).

Every wait here has a limit, so a wait that is not woken fails its row
instead of hanging.
"""
import errno
import os
import select
import selectors
import socket
import tempfile
import threading
import time
import warnings

RESULTS = {}


def check(name, got, want):
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def mismatches():
    return sorted('%s -- %s' % (k, v) for k, v in RESULTS.items() if v is not True)


def raised(fn, *args, **kwargs):
    try:
        return fn(*args, **kwargs)
    except Exception as e:
        return (type(e).__name__, str(e))


class NoFileno:
    pass


class Fileno:
    def __init__(self, value):
        self.value = value

    def fileno(self):
        return self.value


S = select.select
NOTHING = ([], [], [])

# --- select(): the timeout is checked first, then the three lists -------------
FLOAT = ('TypeError', 'timeout must be a float or None')
NEGATIVE = ('ValueError', 'timeout must be non-negative')
RANGE = ('OverflowError', 'timestamp out of range for C PyTime_t')
check('timeout_str', raised(S, [], [], [], 'x'), FLOAT)
check('timeout_list', raised(S, [], [], [], []), FLOAT)
check('timeout_negative', raised(S, [], [], [], -1), NEGATIVE)
check('timeout_negative_fraction', raised(S, [], [], [], -0.5), NEGATIVE)
check('timeout_nan', raised(S, [], [], [], float('nan')),
      ('ValueError', 'Invalid value NaN (not a number)'))
check('timeout_inf', raised(S, [], [], [], float('inf')), RANGE)
check('timeout_huge_float', raised(S, [], [], [], 1e300), RANGE)
check('timeout_huge_int', raised(S, [], [], [], 10 ** 30), RANGE)
check('timeout_zero', raised(S, [], [], [], 0), NOTHING)
check('timeout_false', raised(S, [], [], [], False), NOTHING)
check('timeout_before_lists', raised(S, [NoFileno()], [], [], -1), NEGATIVE)

SEQUENCES = ('TypeError', 'arguments 1-3 must be sequences')
NO_FILENO = ('TypeError', 'argument must be an int, or have a fileno() method.')
check('not_sequences', raised(S, 1, 2, 3), SEQUENCES)
check('none_as_a_list', raised(S, [], None, [], 0), SEQUENCES)
check('generator_dict_and_str', raised(S, (x for x in []), {}, '', 0), NOTHING)
check('str_of_characters', raised(S, 'a', [], [], 0), NO_FILENO)
check('no_fileno', raised(S, [NoFileno()], [], [], 0), NO_FILENO)
check('no_fileno_in_xlist', raised(S, [], [], [NoFileno()], 0), NO_FILENO)
check('fileno_not_an_int', raised(S, [Fileno('x')], [], [], 0),
      ('TypeError', 'fileno() returned a non-integer'))
check('fileno_negative', raised(S, [Fileno(-1)], [], [], 0),
      ('ValueError', 'file descriptor cannot be a negative integer (-1)'))
check('fd_negative', raised(S, [-5], [], [], 0),
      ('ValueError', 'file descriptor cannot be a negative integer (-5)'))
check('fd_past_the_set', raised(S, [2000], [], [], 0),
      ('ValueError', 'filedescriptor out of range in select()'))
check('fd_past_an_int', raised(S, [2 ** 40], [], [], 0),
      ('OverflowError', 'Python int too large to convert to C int'))

r, w, x = S([], [], [], 0)
check('three_separate_lists', r is not w and r is not x and w is not x, True)

# --- select() on sockets ------------------------------------------------------
a, b = socket.socketpair()
A = a.fileno()
check('idle_socket', S([a], [], [], 0), NOTHING)
check('writable_socket', S([], [a], [], 0), ([], [a], []))
b.send(b'x')
check('answers_the_objects_given', S([a, A, a], [a], [a], 5), ([a, A, a], [a], []))
check('tuple_and_dict', S((a,), {a: 1}, (), 5), ([a], [a], []))
wrapper = Fileno(A)
check('any_object_with_fileno', S([wrapper], [], [], 5), ([wrapper], [], []))
a.recv(1)


class Shrinks:
    def fileno(self):
        del changing[-1]
        return A


changing = [Shrinks() for _ in range(10)]
r, w, x = S([], changing, [], 0)
check('fileno_changes_the_list', (len(w), len(changing)), (5, 5))

# A high number, which nothing opened later takes.
fd = os.dup2(A, 200)
os.close(fd)
try:
    S([fd], [], [], 0)
    check('closed_fd', 'no error', errno.EBADF)
except OSError as e:
    check('closed_fd', e.errno, errno.EBADF)

# --- select() on what is not a socket -----------------------------------------
pr, pw = os.pipe()
check('idle_pipe', S([pr], [], [], 0), NOTHING)
check('writable_pipe', S([], [pw], [], 0), ([], [pw], []))
start = time.monotonic()
check('idle_pipe_waits', S([pr], [], [], 0.2), NOTHING)
check('idle_pipe_waited', 0.19 <= time.monotonic() - start < 5, True)
os.write(pw, b'x')
check('readable_pipe', S([pr], [], [], 5), ([pr], [], []))
os.read(pr, 1)


def later(action, *args):
    def run():
        time.sleep(0.2)
        action(*args)
    thread = threading.Thread(target=run)
    thread.start()
    return thread


t = later(os.write, pw, b'y')
check('pipe_written_during_the_wait', S([pr], [], [], 20), ([pr], [], []))
t.join()
os.read(pr, 1)
t = later(b.send, b'z')
check('socket_beside_a_pipe', S([pr, a], [], [], 20), ([a], [], []))
t.join()
a.recv(1)
t = later(b.send, b'z')
start = time.monotonic()
check('socket_wakes_the_wait', S([a], [], [], 20), ([a], [], []))
check('and_before_its_limit', 0.1 <= time.monotonic() - start < 10, True)
t.join()
a.recv(1)
os.close(pw)
check('end_of_a_pipe', S([pr], [], [], 5), ([pr], [], []))
os.close(pr)
with tempfile.TemporaryFile() as f:
    check('regular_file', S([f], [f], [], 0), ([f], [f], []))

# --- poll() -------------------------------------------------------------------
P = select.poll()
check('poll_type', (type(P).__name__, type(P).__module__, type(P).__qualname__),
      ('poll', 'select', 'poll'))
check('poll_type_makes_none', raised(type(P)),
      ('TypeError', "cannot create 'select.poll' instances"))
check('poll_of_nothing', P.poll(0), [])
check('register', P.register(a), None)
check('default_events', P.poll(0), [(A, select.POLLOUT)])
check('register_again', P.register(A, select.POLLIN), None)
check('replaced_events', P.poll(0), [])
b.send(b'x')
check('poll_in', P.poll(5000), [(A, select.POLLIN)])
check('modify', P.modify(a, select.POLLIN | select.POLLOUT), None)
check('poll_in_and_out', P.poll(5000), [(A, select.POLLIN | select.POLLOUT)])
P.modify(a, 0)
check('poll_no_events', P.poll(0), [])
a.recv(1)
check('register_negative', raised(P.register, -1),
      ('ValueError', 'file descriptor cannot be a negative integer (-1)'))
check('register_no_fileno', raised(P.register, NoFileno()), NO_FILENO)
check('mask_negative', raised(P.register, a, -1),
      ('ValueError', 'Cannot convert negative int'))
check('mask_too_large', raised(P.register, a, 1 << 16),
      ('OverflowError', 'Python int too large for C unsigned short'))
check('mask_str', raised(P.register, a, 'x'),
      ('TypeError', "'str' object cannot be interpreted as an integer"))
check('modify_unregistered', raised(P.modify, 987, 1),
      ('FileNotFoundError', '[Errno 2] No such file or directory'))
check('unregister', P.unregister(a), None)
check('unregister_again', raised(P.unregister, a), ('KeyError', str(A)))
P.register(fd)
check('poll_closed_fd', P.poll(5000), [(fd, select.POLLNVAL)])
check('poll_negative_timeout', P.poll(-1.5), [(fd, select.POLLNVAL)])
P.unregister(fd)
check('poll_timeout_str', raised(P.poll, 'x'),
      ('TypeError', 'timeout must be an integer or None'))
check('poll_timeout_too_large', raised(P.poll, 2 ** 31),
      ('OverflowError', 'timeout is too large'))
check('poll_timeout_huge', raised(P.poll, 1e300), RANGE)
P.register(a, select.POLLIN)
start = time.monotonic()
check('poll_waits', P.poll(200), [])
check('poll_waited', 0.19 <= time.monotonic() - start < 5, True)
t = later(b.send, b'z')
check('poll_woken', P.poll(20000), [(A, select.POLLIN)])
t.join()
a.recv(1)


def second_poll():
    outcome.append(raised(P.poll, 0))


outcome = []
t = later(second_poll)
P.poll(1000)
t.join()
check('two_polls_at_once', outcome, [('RuntimeError', 'concurrent poll() invocation')])

with warnings.catch_warnings(record=True) as caught:
    warnings.simplefilter('always')
    P.register(True, 0)
check('bool_as_fd', [(w.category.__name__, str(w.message)) for w in caught],
      [('RuntimeWarning', 'bool is used as a file descriptor')])
P.unregister(1)

# --- selectors, for each of its two classes -----------------------------------
READ, WRITE = selectors.EVENT_READ, selectors.EVENT_WRITE

for cls in (selectors.SelectSelector, selectors.PollSelector):
    def row(name, got, want, prefix=cls.__name__):
        check(prefix + '_' + name, got, want)

    row('bases', [c.__name__ for c in cls.__mro__ if c.__module__ == 'selectors'][-2:],
        ['_BaseSelectorImpl', 'BaseSelector'])
    s = cls()
    mapping = s.get_map()
    row('empty_map', (len(mapping), list(mapping)), (0, []))
    key = s.register(a, READ, 'data')
    row('key', key == (a, A, READ, 'data') and isinstance(key, tuple), True)
    row('key_repr', repr(key).startswith('SelectorKey(fileobj=<socket.socket fd='), True)
    row('register_twice', raised(s.register, a, READ)[0], 'KeyError')
    row('register_the_same_fd', raised(s.register, A, READ)[0], 'KeyError')
    row('register_no_events', raised(s.register, b, 0),
        ('ValueError', 'Invalid events: 0'))
    row('register_bad_events', raised(s.register, b, 8),
        ('ValueError', 'Invalid events: 8'))
    row('register_no_file', raised(s.register, 'x', READ),
        ('ValueError', "Invalid file object: 'x'"))
    row('register_negative', raised(s.register, -10, READ),
        ('ValueError', 'Invalid file descriptor: -10'))
    row('unregister_unknown', raised(s.unregister, b)[0], 'KeyError')
    row('modify_unknown', raised(s.modify, b, READ)[0], 'KeyError')
    row('map_is_a_mapping', (len(mapping), mapping[a] is key, mapping[A] is key,
                             a in mapping, b in mapping, list(mapping)),
        (1, True, True, True, False, [A]))
    row('map_is_read_only', hasattr(mapping, '__setitem__'), False)
    row('get_key', s.get_key(a) is key, True)
    row('get_key_unknown', raised(s.get_key, b)[0], 'KeyError')
    row('idle', s.select(0), [])
    row('negative_timeout_does_not_wait', s.select(-1), [])
    b.send(b'x')
    row('ready', s.select(5), [(key, READ)])
    key = s.modify(a, READ | WRITE, 'new')
    row('modify', key == (a, A, READ | WRITE, 'new'), True)
    row('ready_for_both', s.select(5), [(key, READ | WRITE)])
    same = s.modify(a, READ | WRITE, 'only the data')
    row('modify_only_the_data', (same.data, s.get_key(a).data), ('only the data',) * 2)
    a.recv(1)
    row('unregister', s.unregister(a) is same and len(mapping) == 0, True)
    c, d = socket.socketpair()
    s.register(c, READ)
    c.close()
    row('unregister_after_closing_it', s.unregister(c).fileobj is c, True)
    d.close()
    s.register(a, READ)
    s.close()
    row('get_key_after_close', raised(s.get_key, a), ('RuntimeError', 'Selector is closed'))
    row('get_map_after_close', s.get_map(), None)
    with cls() as s:
        s.register(a, WRITE)
        row('with', len(s.select(5)), 1)
    row('after_with', s.get_map(), None)

check('base_selector_is_abstract', raised(selectors.BaseSelector)[0], 'TypeError')

a.close()
b.close()

if __name__ == '__main__':
    for k, v in RESULTS.items():
        print('%-4s %s%s' % ('OK' if v is True else 'FAIL', k, '' if v is True else ': ' + v))

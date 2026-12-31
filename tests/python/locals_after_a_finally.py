"""The variables in the frames of an exception that passed a finally (#3685).

The traceback's frames keep them, whether the finally was in a recursive
function, around a call, in a with statement, or there were several.  So does
the frame that raised, when the raise is in a nested block.
"""


def shown(f, *args):
    """(function, its n and local) for every frame below the caller's."""
    try:
        f(*args)
    except Exception as e:
        out = []
        tb = e.__traceback__.tb_next
        while tb is not None:
            frame = tb.tb_frame
            seen = frame.f_locals
            out.append((frame.f_code.co_name, seen.get('n', 'missing'),
                        seen.get('local', 'missing')))
            tb = tb.tb_next
        return out


def recursive(n):
    local = n * 10
    try:
        try:
            if n:
                recursive(n - 1)
            else:
                raise KeyError
        finally:
            pass
    except KeyError:
        raise


def only_finally(n):
    local = n * 10
    try:
        if n:
            only_finally(n - 1)
        else:
            raise KeyError
    finally:
        pass


def fails(n):
    local = n * 10
    raise KeyError(n)


def around_a_call(n):
    local = n * 10
    try:
        fails(n + 1)
    finally:
        pass


def outer(n):
    local = n * 10
    around_a_call(n + 1)


def middle(n):
    local = n * 10
    fails(n + 1)


def two_below(n):
    local = n * 10
    try:
        middle(n + 1)
    finally:
        pass


def changed(n):
    local = 'before'
    try:
        fails(n + 1)
    finally:
        local = 'after'


class Manager:
    def __enter__(self):
        return self

    def __exit__(self, *args):
        return False


def managed(n):
    local = n * 10
    with Manager():
        fails(n + 1)


def busy(n):
    local = n * 10
    try:
        fails(n + 1)
    finally:
        try:
            fails(99)
        except KeyError:
            pass


def two(n):
    local = n * 10
    try:
        try:
            fails(n + 1)
        finally:
            pass
    finally:
        pass


def recalled(n):
    local = n * 10
    try:
        if n:
            recalled(n - 1)
        else:
            raise KeyError
    finally:
        if n:
            try:
                recalled(0)
            except KeyError:
                pass


def throws(n, e):
    local = n * 10
    raise e


def again(n):
    local = n * 10
    try:
        fails(n + 1)
    except KeyError as e:
        kept = e
    try:
        throws(n + 2, kept)
    finally:
        pass


COUNT = []


def no_arguments():
    local = len(COUNT)
    COUNT.append(local)
    try:
        if local < 2:
            no_arguments()
        else:
            raise KeyError
    finally:
        COUNT.pop()


def cleared():
    try:
        two_below(1)
    except KeyError as e:
        middle_frame = e.__traceback__.tb_next.tb_next.tb_frame
        before = middle_frame.f_locals.get('n')
        middle_frame.clear()
        return before, dict(middle_frame.f_locals)


def in_a_closure(n):
    local = n * 10

    def inner(n):
        local = n * 10
        try:
            middle(n + 1)
        finally:
            pass
    inner(n + 1)


class Tree:
    def walk(self, n):
        local = n * 10
        try:
            if n:
                self.walk(n - 1)
            else:
                raise KeyError
        finally:
            pass


def caught_between(n):
    local = n * 10
    try:
        try:
            two_below(n + 1)
        except KeyError:
            raise
    finally:
        pass


def raise_in_with(n):
    local = n * 10
    with Manager():
        if n:
            raise KeyError


def raise_in_try(n):
    local = n * 10
    try:
        if n:
            raise KeyError
    except ValueError:
        pass


def raise_in_for(n):
    local = n * 10
    for i in range(n):
        try:
            if n:
                raise KeyError
        except ValueError:
            pass


def last_value(n):
    local = 'before'
    try:
        if n:
            raise KeyError
    finally:
        local = 'after'
        n = 3


CHECKS = [
    ('recursive', lambda: shown(recursive, 2),
     [('recursive', 2, 20), ('recursive', 1, 10), ('recursive', 0, 0)]),
    ('only finally', lambda: shown(only_finally, 2),
     [('only_finally', 2, 20), ('only_finally', 1, 10),
      ('only_finally', 0, 0)]),
    ('around a call', lambda: shown(around_a_call, 1),
     [('around_a_call', 1, 10), ('fails', 2, 20)]),
    ('outer', lambda: shown(outer, 1),
     [('outer', 1, 10), ('around_a_call', 2, 20), ('fails', 3, 30)]),
    ('two below', lambda: shown(two_below, 1),
     [('two_below', 1, 10), ('middle', 2, 20), ('fails', 3, 30)]),
    ('changed', lambda: shown(changed, 1),
     [('changed', 1, 'after'), ('fails', 2, 20)]),
    ('with', lambda: shown(managed, 1),
     [('managed', 1, 10), ('fails', 2, 20)]),
    ('busy', lambda: shown(busy, 1),
     [('busy', 1, 10), ('fails', 2, 20)]),
    ('two finallys', lambda: shown(two, 1),
     [('two', 1, 10), ('fails', 2, 20)]),
    ('recalled', lambda: shown(recalled, 2),
     [('recalled', 2, 20), ('recalled', 1, 10), ('recalled', 0, 0)]),
    ('raised again', lambda: shown(again, 1),
     [('again', 1, 10), ('throws', 3, 30), ('again', 1, 10),
      ('fails', 2, 20)]),
    ('no arguments', lambda: shown(no_arguments),
     [('no_arguments', 'missing', 0), ('no_arguments', 'missing', 1),
      ('no_arguments', 'missing', 2)]),
    ('cleared', cleared, (2, {})),
    ('closure', lambda: shown(in_a_closure, 1),
     [('in_a_closure', 1, 10), ('inner', 2, 20), ('middle', 3, 30),
      ('fails', 4, 40)]),
    ('method', lambda: shown(Tree().walk, 2),
     [('walk', 2, 20), ('walk', 1, 10), ('walk', 0, 0)]),
    ('caught between', lambda: shown(caught_between, 1),
     [('caught_between', 1, 10), ('two_below', 2, 20), ('middle', 3, 30),
      ('fails', 4, 40)]),
    ('raise in with', lambda: shown(raise_in_with, 1),
     [('raise_in_with', 1, 10)]),
    ('raise in try', lambda: shown(raise_in_try, 1),
     [('raise_in_try', 1, 10)]),
    ('raise in for', lambda: shown(raise_in_for, 1),
     [('raise_in_for', 1, 10)]),
    ('last value', lambda: shown(last_value, 1),
     [('last_value', 3, 'after')]),
]


RESULTS = {}
for _label, _f, _want in CHECKS:
    try:
        _got = _f()
    except BaseException as _e:
        _got = type(_e).__name__, str(_e)
    RESULTS[_label] = _got == _want or 'got: %s want: %r' % (repr(_got)[:600], _want)


def mismatches():
    return [label + ' ' + got for label, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for label, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', label, '' if got is True else got)

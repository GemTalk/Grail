"""An exception passes any number of try statements on its way out (#3458).

Each function below recurses with a try on every level.  FAR levels are more
than an exception could pass before, and the runaway forms, called with a
negative level, never reach their end at all: they raise RecursionError.
"""
import json.decoder
import json.scanner
import sys

FAR = 300


class UserError(Exception):
    pass


def one(n, end):
    if n == 0:
        return end()
    try:
        return one(n - 1, end)
    except StopIteration:
        return 'wrong clause'


def user_class(n, end):
    if n == 0:
        return end()
    try:
        return user_class(n - 1, end)
    except UserError:
        return 'wrong clause'


def tuple_clause(n, end):
    if n == 0:
        return end()
    try:
        return tuple_clause(n - 1, end)
    except (KeyError, UserError):
        return 'wrong clause'


def two_clauses(n, end):
    if n == 0:
        return end()
    try:
        return two_clauses(n - 1, end)
    except KeyError:
        return 'wrong clause'
    except UserError:
        return 'wrong clause'


def with_finally(n, end):
    if n == 0:
        return end()
    try:
        return with_finally(n - 1, end)
    except KeyError:
        return 'wrong clause'
    finally:
        FINALLY.append(n)


def only_finally(n, end):
    if n == 0:
        return end()
    try:
        return only_finally(n - 1, end)
    finally:
        FINALLY.append(n)


def with_else(n, end):
    if n == 0:
        return end()
    try:
        r = with_else(n - 1, end)
    except KeyError:
        return 'wrong clause'
    else:
        return r


def in_a_handler(n, end):
    if n == 0:
        return end()
    try:
        raise KeyError(n)
    except KeyError:
        return in_a_handler(n - 1, end)
    except UserError:
        return 'wrong clause'


SHAPES = [one, user_class, tuple_clause, two_clauses, with_finally,
          only_finally, with_else, in_a_handler]
FINALLY = []


def far(shape):
    """The object that arrives is the one raised, with no new context."""
    error = OSError('far')

    def end():
        raise error
    try:
        shape(FAR, end)
    except OSError as e:
        return e is error, str(e), sys.exception() is error
    return 'nothing raised'


def result(shape):
    """The same recursion with nothing raised."""
    return shape(20, lambda: 'end')


def runaway(shape):
    try:
        shape(-1, None)
    except RecursionError as e:
        return str(e).startswith('maximum recursion depth exceeded')
    return 'nothing raised'


def twice(shape):
    """Catching one leaves the next one catchable."""
    return runaway(shape), runaway(shape), far(shape)


def finally_order():
    """Each finally runs once, from the inside out."""
    del FINALLY[:]
    far(with_finally)
    first = FINALLY == list(range(1, FAR + 1))
    del FINALLY[:]
    far(only_finally)
    return first, FINALLY == list(range(1, FAR + 1))


def caught_half_way():
    """The first clause that matches takes it, wherever it is."""
    seen = []       # one entry for each clause that ran

    def f(n):
        if n == 0:
            raise UserError('deep')
        try:
            return f(n - 1)
        except KeyError:
            return 'wrong clause'
        except UserError as e:
            seen.append(n)
            if n < FAR // 2:
                raise ValueError(n) from None
            return 'first at %d after %s' % (n, e)
        except ValueError as e:
            seen.append(n)
            if n < FAR // 2:
                raise UserError(n) from None
            return 'second at %d after %s' % (n, e)
    return f(FAR), seen == list(range(1, FAR // 2 + 1))


def clause_expression():
    """A clause's expression is evaluated once per exception that reaches it."""
    count = []

    def cls():
        count.append(1)
        return UserError

    def f(n):
        if n == 0:
            raise OSError
        try:
            f(n - 1)
        except cls():
            return 'wrong clause'
    try:
        f(FAR)
    except OSError:
        return len(count)


def base_classes():
    """RecursionError's bases catch a runaway recursion, others do not."""
    def catch(cls):
        try:
            one(-1, None)
        except cls as e:
            return type(e).__name__
    return [catch(c) for c in (RecursionError, RuntimeError, Exception, BaseException)]


def in_a_generator():
    def g():
        try:
            yield 1
            two_clauses(-1, None)
        except RecursionError:
            yield 'caught'
        yield 'after'
    return list(g())


def notes_and_cause():
    """What the exception carries arrives with it."""
    error = OSError('far')
    error.add_note('a note')
    cause = KeyError('cause')

    def end():
        raise error from cause
    try:
        two_clauses(FAR, end)
    except OSError as e:
        return e.__notes__, e.__cause__ is cause, e.__context__


def scanner(text):
    """json's pure-Python scanner has a try on every level (test_json)."""
    scan = json.scanner.py_make_scanner(json.decoder.JSONDecoder())
    try:
        scan(text, 0)
    except RecursionError:
        return 'RecursionError'


def value(check, *args):
    try:
        return check(*args)
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


CHECKS = {
    'finally order': (finally_order, (), (True, True)),
    'caught half way': (caught_half_way, (), ('second at 150 after 149', True)),
    'clause expression': (clause_expression, (), FAR),
    'base classes': (base_classes, (), ['RecursionError'] * 4),
    'in a generator': (in_a_generator, (), [1, 'caught', 'after']),
    'notes and cause': (notes_and_cause, (), (['a note'], True, None)),
    'json arrays': (scanner, ('[' * 100000 + ']' * 100000,), 'RecursionError'),
    'json objects': (scanner, ('{"a":' * 100000 + '1' + '}' * 100000,), 'RecursionError'),
}
for _f in SHAPES:
    CHECKS['far ' + _f.__name__] = (far, (_f,), (True, 'far', True))
    CHECKS['result ' + _f.__name__] = (result, (_f,), 'end')
    CHECKS['runaway ' + _f.__name__] = (runaway, (_f,), True)
    CHECKS['twice ' + _f.__name__] = (twice, (_f,), (True, True, (True, 'far', True)))

RESULTS = {}
for _n, (_check, _args, _want) in CHECKS.items():
    _got = value(_check, *_args)
    RESULTS[_n] = (_got == _want) or ('got: ' + ascii(_got)[:200] + ' want: ' + ascii(_want))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', name, '' if got is True else got)

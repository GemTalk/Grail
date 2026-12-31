"""Every argument error names a function by the __qualname__ it has when it is
called (#3762)."""


def outcome(f, *args, **kwargs):
    try:
        return f(*args, **kwargs)
    except TypeError as e:
        return str(e)


def errors(f):
    """The four argument errors of a function that takes a and b."""
    return [outcome(f, 1), outcome(f, 1, 2, 3), outcome(f, 1, 2, z=3), outcome(f, 1, 2, a=3)]


def renamed(f, name='Q.nn'):
    f.__qualname__ = name
    return f


def nested():
    def inner(a, b):
        return a
    return inner


def with_default():
    def inner(a, b=1):
        return a
    return inner


def with_keyword_only():
    def inner(a, *, k=0):
        return a
    return inner


def positional_only():
    def inner(a, b=1, /):
        return a
    return inner


def no_arguments():
    def inner():
        pass
    return inner


def calls_another():
    """An error in a call the function makes names the function called."""
    def other(a):
        return a
    def inner(a, b):
        return other(a, b)
    return renamed(inner, 'Outer.f')


def renamed_only():
    """__name__ is not what the errors use."""
    f = nested()
    f.__name__ = 'short'
    return f


class Method:
    def m(self, a):
        return a


def method_from_a_nested_def():
    def m(self, a, b):
        return a
    class C:
        pass
    C.m = renamed(m, 'C.m')
    return C()



r = {}
r['lambda'] = errors(lambda a, b: 1)
r['renamed_lambda'] = errors(renamed(lambda a, b: 1))
r['nested'] = errors(nested())
r['renamed_nested'] = errors(renamed(nested()))
r['renamed_twice'] = errors(renamed(renamed(nested()), 'R.s'))
r['one_of_two_closures'] = outcome(renamed(nested()), 1, 2, 3), outcome(nested(), 1, 2, 3)
r['with_default'] = errors(renamed(with_default()))
r['keyword_only'] = [outcome(renamed(with_keyword_only()), *a, **k)
                     for a, k in (((1, 2), {}), ((1, 2), {'k': 3}), ((1,), {'z': 1}), ((), {}))]
r['positional_only'] = [outcome(renamed(positional_only()), *a, **k)
                        for a, k in (((1, 2, 3), {}), ((1,), {'b': 2}), ((1,), {'z': 2}))]
r['no_arguments'] = outcome(renamed(no_arguments()), 1), outcome(renamed(no_arguments()), 1, 2)
r['a_call_inside'] = outcome(calls_another(), 1, 2), outcome(calls_another(), 1)
r['name_is_not_used'] = outcome(renamed_only(), 1, 2, 3)
r['method'] = outcome(Method().m), outcome(Method().m, 1, 2), outcome(Method().m, 1, z=2)
r['nested_def_as_a_method'] = [outcome(method_from_a_nested_def().m, *a, **k)
                               for a, k in (((1,), {}), ((1, 2, 3), {}), ((1, 2), {'a': 3}))]

EXPECTED = {
    'lambda':
        ["<lambda>() missing 1 required positional argument: 'b'", '<lambda>() takes 2 positional arguments but 3 were given', "<lambda>() got an unexpected keyword argument 'z'", "<lambda>() got multiple values for argument 'a'"],
    'renamed_lambda':
        ["Q.nn() missing 1 required positional argument: 'b'", 'Q.nn() takes 2 positional arguments but 3 were given', "Q.nn() got an unexpected keyword argument 'z'", "Q.nn() got multiple values for argument 'a'"],
    'nested':
        ["nested.<locals>.inner() missing 1 required positional argument: 'b'", 'nested.<locals>.inner() takes 2 positional arguments but 3 were given', "nested.<locals>.inner() got an unexpected keyword argument 'z'", "nested.<locals>.inner() got multiple values for argument 'a'"],
    'renamed_nested':
        ["Q.nn() missing 1 required positional argument: 'b'", 'Q.nn() takes 2 positional arguments but 3 were given', "Q.nn() got an unexpected keyword argument 'z'", "Q.nn() got multiple values for argument 'a'"],
    'renamed_twice':
        ["R.s() missing 1 required positional argument: 'b'", 'R.s() takes 2 positional arguments but 3 were given', "R.s() got an unexpected keyword argument 'z'", "R.s() got multiple values for argument 'a'"],
    'one_of_two_closures':
        ('Q.nn() takes 2 positional arguments but 3 were given', 'nested.<locals>.inner() takes 2 positional arguments but 3 were given'),
    'with_default':
        [1, 'Q.nn() takes from 1 to 2 positional arguments but 3 were given', "Q.nn() got an unexpected keyword argument 'z'", "Q.nn() got multiple values for argument 'a'"],
    'keyword_only':
        ['Q.nn() takes 1 positional argument but 2 were given', 'Q.nn() takes 1 positional argument but 2 positional arguments (and 1 keyword-only argument) were given', "Q.nn() got an unexpected keyword argument 'z'", "Q.nn() missing 1 required positional argument: 'a'"],
    'positional_only':
        ['Q.nn() takes from 1 to 2 positional arguments but 3 were given', "Q.nn() got some positional-only arguments passed as keyword arguments: 'b'", "Q.nn() got an unexpected keyword argument 'z'"],
    'no_arguments':
        ('Q.nn() takes 0 positional arguments but 1 was given', 'Q.nn() takes 0 positional arguments but 2 were given'),
    'a_call_inside':
        ('calls_another.<locals>.other() takes 1 positional argument but 2 were given', "Outer.f() missing 1 required positional argument: 'b'"),
    'name_is_not_used':
        'nested.<locals>.inner() takes 2 positional arguments but 3 were given',
    'method':
        ("Method.m() missing 1 required positional argument: 'a'", 'Method.m() takes 2 positional arguments but 3 were given', "Method.m() got an unexpected keyword argument 'z'"),
    'nested_def_as_a_method':
        ["C.m() missing 1 required positional argument: 'b'", 'C.m() takes 3 positional arguments but 4 were given', "C.m() got multiple values for argument 'a'"],
}

RESULTS = r


def mismatches():
    return ['%s: %r, not %r' % (k, r.get(k), v) for k, v in EXPECTED.items() if r.get(k) != v]


def main():
    bad = {m.partition(':')[0] for m in mismatches()}
    for k in EXPECTED:
        print(('FAIL  ' if k in bad else 'OK    ') + k + ' -> ' + repr(r.get(k)))
    print(len(EXPECTED), 'checks,', len(bad), 'disagreeing, keys match:', set(r) == set(EXPECTED))


if __name__ == '__main__':
    main()

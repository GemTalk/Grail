"""A chained comparison whose comparisons answer something other than a bool.

The chain asks each result for its truth value; a false one is the value of
the chain as it stands, and the operands after it are not evaluated."""

r = {}


class R:
    """A comparison result: true or false, and not a bool."""

    def __init__(self, truth):
        self.truth = truth

    def __bool__(self):
        return self.truth

    def __repr__(self):
        return 'R(%s)' % self.truth


class K:
    """Answers the same object to every comparison."""

    def __init__(self, result):
        self.result = result

    def __lt__(self, other):
        return self.result

    __le__ = __gt__ = __ge__ = __eq__ = __ne__ = __lt__

    __hash__ = None

    def __contains__(self, other):
        return self.result


class NoTruth:
    def __bool__(self):
        raise ValueError('no truth value')


yes, no = K(R(True)), K(R(False))
one = 1
log = []


def seen(x):
    log.append(x)
    return x


def t(f):
    log.clear()
    try:
        v = f()
    except Exception as e:
        v = type(e).__name__, str(e)
    return repr(v), list(map(repr, log)) if log else []


# The value of the chain
r['false object'] = t(lambda: no < 1 < 2)
r['true object, then a bool'] = t(lambda: yes < 1 < 2)
r['the last one is the value'] = t(lambda: 0 < 1 and yes < 1)
r['last of a chain'] = t(lambda: 1 < 2 > 1 != K(R(True)))
r['falsy values'] = t(lambda: [K(v) < 1 < 2 for v in ([], 0, '', None, 0.0)])
r['truthy values'] = t(lambda: [K(v) < 1 < 2 for v in ([0], 5, 'a', 0.5)])
r['each operator'] = t(
    lambda: [no < 1 < 2, no <= 1 < 2, no > 1 < 2, no >= 1 < 2, no == 1 < 2, no != 1 < 2]
)
r['four operands'] = t(lambda: [yes < yes < no < 1, yes < no < yes < 1, yes < yes < yes < 1])
r['no truth value'] = t(lambda: K(NoTruth()) < 1 < 2)
r['no truth value, last'] = t(lambda: type(0 < 1 < 2 and K(NoTruth()) < 1).__name__)

# What is evaluated
r['stops at a false one'] = t(lambda: seen(0) == seen(0) and no < seen(1) < seen(2))
r['goes on after a true one'] = t(lambda: yes < seen(1) < seen(2))
r['an operand is evaluated once'] = t(lambda: 0 < seen(1) < seen(2) < seen(3))

# Mixed with the operators that always answer a bool
r['is'] = t(lambda: [no is no < 1, no is yes < 1, yes is yes < 1])
r['is not'] = t(lambda: [no is not yes < 1, yes is not yes < 1, no < one is not None])
r['in'] = t(lambda: [1 in no, 1 in yes, 1 not in no, 1 not in yes])
r['in, chained'] = t(lambda: [1 in no in [no], 1 in yes in [yes], 1 not in no in [no]])
r['in, last'] = t(lambda: [0 < 1 in yes, 0 < 1 in no, no < 1 in yes])
r['in, no truth value'] = t(lambda: 1 in K(NoTruth()))


# Where the chain stands
def in_statements(k):
    out = []
    if k < 1 < 2:
        out.append('if')
    elif k > 1 > 0:
        out.append('elif')
    while k < 1 < 2:
        out.append('while')
        break
    out.append('a' if k < 1 < 2 else 'b')
    out.append(not k < 1 < 2)
    try:
        assert k < 1 < 2
    except AssertionError:
        out.append('assert')
    return out


r['statements, true'] = t(lambda: in_statements(yes))
r['statements, false'] = t(lambda: in_statements(no))

r['module level'] = repr(no < 1 < 2), repr(yes < 1 < 2)


class Body:
    value = no < 1 < 2
    other = yes < 1 < 2

    def method(self, k, default=no < 1 < 2):
        return k < 1 < 2, default


r['class body'] = repr((Body.value, Body.other))
r['method'] = t(lambda: Body().method(no))


def generator(ks):
    for k in ks:
        got = yield k < 1 < 2
        yield got


r['generator'] = t(lambda: list(generator([no, yes])))
r['generator expression'] = t(lambda: list(k < 1 < 2 for k in (no, yes)))
r['comprehension condition'] = t(lambda: [i for i, k in enumerate((no, yes)) if k < 1 < 2])


async def coroutine(k):
    return k < 1 < 2


def run(c):
    try:
        c.send(None)
    except StopIteration as e:
        return e.value


r['coroutine'] = t(lambda: run(coroutine(no)))


def closure(k):
    def inner():
        return k < (w := 1) < 2, w

    return inner


r['closure and walrus'] = t(lambda: closure(no)())
r['nested chains'] = t(lambda: (no < 1 < 2) is (no < (1 < 2 < 3) < 2))
r['eval'] = t(lambda: eval('no < 1 < 2', {'no': no}))
r['eval in a namespace'] = t(lambda: eval('a < b < c', {'a': 1, 'b': 2, 'c': 3}))

EXPECTED = {
    'false object': ('R(False)', []),
    'true object, then a bool': ('True', []),
    'the last one is the value': ('R(True)', []),
    'last of a chain': ('R(True)', []),
    'falsy values': ("[[], 0, '', None, 0.0]", []),
    'truthy values': ('[True, True, True, True]', []),
    'each operator': ('[R(False), R(False), R(False), R(False), R(False), R(False)]', []),
    'four operands': ('[R(False), R(False), R(True)]', []),
    'no truth value': ("('ValueError', 'no truth value')", []),
    'no truth value, last': ("'NoTruth'", []),
    'stops at a false one': ('R(False)', ['0', '0', '1']),
    'goes on after a true one': ('True', ['1', '2']),
    'an operand is evaluated once': ('True', ['1', '2', '3']),
    'is': ('[R(False), False, R(True)]', []),
    'is not': ('[R(True), False, R(False)]', []),
    'in': ('[False, True, True, False]', []),
    'in, chained': ('[False, True, True]', []),
    'in, last': ('[True, False, R(False)]', []),
    'in, no truth value': ("('ValueError', 'no truth value')", []),
    'statements, true': ("['if', 'while', 'a', False]", []),
    'statements, false': ("['b', True, 'assert']", []),
    'module level': ('R(False)', 'True'),
    'class body': '(R(False), True)',
    'method': ('(R(False), R(False))', []),
    'generator': ('[R(False), None, True, None]', []),
    'generator expression': ('[R(False), True]', []),
    'comprehension condition': ('[1]', []),
    'coroutine': ('R(False)', []),
    'closure and walrus': ('(R(False), 1)', []),
    'nested chains': ('True', []),
    'eval': ('R(False)', []),
    'eval in a namespace': ('True', []),
}


def mismatches():
    return ['%s: %r' % (k, r.get(k)) for k in {**r, **EXPECTED} if r.get(k) != EXPECTED.get(k)]


if __name__ == '__main__':
    for k in EXPECTED:
        print('OK' if r.get(k) == EXPECTED[k] else 'FAIL', k)

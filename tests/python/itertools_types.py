"""The types of itertools and tee(): their arguments and the errors for them,
what they answer, what is left of one after an error or a StopIteration, and
the re-entrant cases (Modules/itertoolsmodule.c).

itertools was a Python file of Grail's own.  Its classes took keywords CPython
refuses, worded most errors their own way, could be pickled, and a groupby
whose key's __eq__ came back into it stopped the program.

Run it:  python tests/python/itertools_types.py
"""

import copy
import itertools as I
import operator
import pickle

r = {}


def t(label, f):
    try:
        v = f()
        v = v if type(v) in (bool, int, str) else repr(v)
    except BaseException as e:
        v = type(e).__name__ + ': ' + str(e)
    assert label not in r, label
    r[label] = v.replace(__name__ + '.', '') if type(v) is str else v


t('b3', lambda: I.batched([], 1, 1))
t('b dup', lambda: I.batched([], 1, iterable=2))
t('b kw only', lambda: I.batched(n=1))
t('b n str', lambda: I.batched([], 'a'))
t('b n big', lambda: I.batched([], 1<<70))
t('b many kw', lambda: I.batched(a=1, b=2, c=3, d=4))
t('b n float', lambda: I.batched([], 1.5))
t('b n 0 noniter', lambda: I.batched(5, 0))
t('b strict bad', lambda: list(I.batched([1, 2], 2, strict=[])))
t('b strict', lambda: list(I.batched([1, 2, 3], 2, strict=True)))
t('b 1500', lambda: [len(x) for x in I.batched(range(3700), 1500)])
t('b exact', lambda: list(I.batched('abcd', 2)))
t('acc3', lambda: I.accumulate([], None, 0))
t('g dup', lambda: I.groupby([], iterable=1))
t('g kw', lambda: I.groupby([], foo=1))
t('comb 1', lambda: I.combinations([]))
t('comb kw', lambda: I.combinations(r=1))
t('comb r', lambda: I.combinations([], 1.5))
t('comb neg', lambda: I.combinations([], -1))
t('comb big', lambda: I.combinations([], 1<<80))
t('perm', lambda: I.permutations([], 1.5))
t('perm big', lambda: I.permutations([], 1<<80))
t('perm neg', lambda: I.permutations([], -1))
t('perm bool', lambda: list(I.permutations([1, 2], True)))
t('comb noniter', lambda: I.combinations(5, 1))
t('comb noniter badr', lambda: I.combinations(5, 'a'))
t('rep dup', lambda: I.repeat(1, object=2))
t('rep kw', lambda: I.repeat(1, foo=2))
t('rep f', lambda: I.repeat(1, 1.5))
t('rep big', lambda: I.repeat(1, 1<<70))
t('rep neg', lambda: I.repeat(1, -3))
t('rep neg kw', lambda: I.repeat(object=1, times=-3))
t('rep none', lambda: I.repeat(1, None))
t('rep onlytimes', lambda: I.repeat(times=3))
t('rep len', lambda: I.repeat(1).__length_hint__())
t('rep len2', lambda: operator.length_hint(I.repeat(1, 4)))
t('prod', lambda: I.product([], repeat='a'))
t('prod big', lambda: I.product([1], repeat=1<<70))
t('prod large', lambda: I.product([1], repeat=1<<61))
t('prod neg', lambda: I.product([1], repeat=-1))
t('prod f', lambda: I.product([1], repeat=1.5))
t('prod kw2', lambda: I.product([1], repeat=1, x=2))
t('prod kwx', lambda: I.product([1], x=2))
t('prod noniter rep0', lambda: list(I.product(5, repeat=0)))
t('count', lambda: I.count('a'))
t('count2', lambda: I.count(1, 'a'))
t('count kw', lambda: I.count(step=2))
t('count1', lambda: I.count(1.5))
t('count c', lambda: I.count(1j, 2))
t('count t', lambda: I.count(True))
t('count ts', lambda: I.count(5, True))
t('c n', lambda: I.count(None))
t('c 1.0', lambda: I.count(1, 1.0))
t('c sub', lambda: next(I.count(type('I', (int,), {})(4))).__class__)
t('c max', lambda: list(I.islice(I.count((1<<63)-2), 4)))
t('c frac', lambda: list(I.islice(I.count(0.5, 0.25), 3)))

class C(I.count): pass

class R(I.repeat): pass
t('csub', lambda: C(3))
t('rsub', lambda: R(3, 4))
t('rsub 2', lambda: R(3))
t('zl', lambda: I.zip_longest([], foo=1))
t('zl2', lambda: I.zip_longest([], fillvalue=1, foo=1))
t('tee0', lambda: I.tee())
t('tee3', lambda: I.tee([], 1, 2))
t('tee f', lambda: I.tee([], 1.5))
t('tee neg', lambda: I.tee([], -1))
t('tee kw', lambda: I.tee([], n=1))
t('tee big', lambda: I.tee([], 1<<70))
t('tee n0 noniter', lambda: I.tee(5, 0))
t('tee noniter', lambda: I.tee(5))
T=type(I.tee([])[0])
t('T', lambda: (T, T.__mro__, T.__module__, T.__doc__))
t('T()', lambda: T())
t('T(1)', lambda: T(5))
t('T2', lambda: T([], 2))
t('T sub', lambda: type('X', (T,), {}))
a, b=I.tee([1, 2, 3])
t('tee red', lambda: a.__reduce__())
t('T(a) is', lambda: T(a) is a)
t('Ttypes', lambda: (I._tee is T, I._grouper, I._tee_dataobject))
t('dobj', lambda: I._tee_dataobject([], 5, None))
t('dobj0', lambda: I._tee_dataobject())
t('dobj3', lambda: I._tee_dataobject([], [1], 5))
t('dobj ok', lambda: I._tee_dataobject(iter([]), [1], None).__class__)
t('teelong', lambda: (lambda x, y:(sum(x), sum(y), sum(copy.copy(x))))(*I.tee(range(1000))))

for n in ['accumulate', 'batched', 'chain', 'combinations', 'combinations_with_replacement', 'compress', 'count', 'cycle', 'dropwhile', 'filterfalse', 'groupby', 'islice', 'pairwise', 'permutations', 'product', 'repeat', 'starmap', 'takewhile', 'zip_longest', '_grouper', '_tee_dataobject']:
    o=getattr(I, n)
    t('type '+n, lambda: (repr(o), o.__mro__, o.__bases__, o.__module__, o.__name__, o.__qualname__, o.__doc__))
t('tee', lambda: repr(I.tee))
t('tee doc', lambda: I.tee.__doc__)
g=I.groupby([1])
k, gr=next(g)
t('gr', lambda: type(gr))
t('gr()', lambda: type(gr)())
t('gr2', lambda: type(gr)(1, 2))
t('gr3', lambda: list(type(gr)(g, 1)))
t('gr sub', lambda: type('X', (type(gr),), {}))
t('red', lambda: I.chain([1]).__reduce__())
t('red ex', lambda: I.chain([1]).__reduce_ex__(2))
t('copy', lambda: copy.copy(I.chain([1])))
t('pick', lambda: pickle.dumps(I.count()))
t('deepcopy', lambda: copy.deepcopy(I.count()))
t('sub red', lambda: C(1).__reduce_ex__(2))
t('pick C', lambda: pickle.dumps(R(1)))
t('gi', lambda: I.chain[int])
t('chain fi', lambda: I.chain.from_iterable())
t('fi2', lambda: I.chain.from_iterable([], 1))
t('fi3', lambda: I.chain.from_iterable(5))
t('fikw', lambda: I.chain.from_iterable(iterable=[]))
t('fi dict', lambda: repr(vars(I.chain)['from_iterable']))
t('fi bound', lambda: (type(I.chain.from_iterable).__name__, I.chain.from_iterable.__self__))
t('fi doc', lambda: I.chain.from_iterable.__doc__)
t('fi inst', lambda: list(I.chain().from_iterable(['ab', 'c'])))
f=I.chain.from_iterable
t('fi val', lambda: list(f([[1], [2]])))

class S(I.chain):
    def __init__(self, *a, **k): self.k=k
t('S', lambda: (list(S([1], [2], x=3)), S(x=3).k, type(S.from_iterable([[1]])).__name__, S.__mro__, S.__doc__))

class F(I.filterfalse):
    def __init__(self, *a, **k): self.k=k
t('F', lambda: (list(F(None, [0, 1], x=3))))

class CO(I.compress):
    def __init__(self, *a, **k): self.k=k
t('CO', lambda: (list(CO([0, 1], [1, 1], x=3))))

class SM(I.starmap):
    def __new__(cls, f, it, extra): s=super().__new__(cls, f, it); s.e=extra; return s
t('SM', lambda: (SM(max, [(1, 2)], 5).e, list(SM(max, [(1, 2)], 5))))

class NX(I.count):
    def __next__(self): return super().__next__()*10
t('NX', lambda: (list(I.islice(NX(1), 3)), next(NX(4)), [x for x, _ in zip(NX(2), 'ab')]))
t('islice', lambda: I.islice([], -1))
t('is -2', lambda: I.islice([], -2))
t('is a', lambda: I.islice([], 'a'))
t('is st', lambda: I.islice([], 1, 2, 0))
t('is st 2', lambda: I.islice([], 1, 2, 'a'))
t('is st 3', lambda: I.islice([], 'a', 2))
t('is s', lambda: I.islice([], 0, 'a'))
t('is big', lambda: I.islice([], 1<<70))
t('is bigs', lambda: list(I.islice([1], 1<<70, None)))
t('is mx', lambda: list(I.islice([1], 0, (1<<63)-1)))
t('is non', lambda: I.islice(5, 1))
t('is non2', lambda: I.islice(5, -1))
t('is m1', lambda: I.islice([], 0, -1))
t('is stepn', lambda: list(I.islice([1, 2, 3], None, None, None)))
t('is f', lambda: I.islice([], 1.5))
t('is ', lambda: list(I.islice(range(20), 3, 17, 4)))
t('is0', lambda: list(I.islice(range(5), 0)))
t('setattr', lambda: setattr(I.chain, 'x', 1))
t('sizeof', lambda: I.product(['a']).__sizeof__()>0)
t('modname', lambda: (I.__name__, hasattr(I, '__file__'), repr(I), I.__doc__[:40], len(I.__doc__)))
# errors and re-entrancy

def boom(n, e=ZeroDivisionError):
    for i in range(n): yield i
    raise e('boom')

def after(it):
    out=[]
    for _ in range(6):
        try: out.append(next(it))
        except StopIteration: out.append('stop')
        except Exception as e: out.append(type(e).__name__)
    return out

class Twice:
    "raises at 2, goes on after"
    def __init__(self): self.i=0
    def __iter__(self): return self
    def __next__(self):
        self.i+=1
        if self.i==2: raise ZeroDivisionError
        return self.i

for n, mk in dict(islice=lambda:I.islice(Twice(), 9), batched=lambda:I.batched(Twice(), 2), pairwise=lambda:I.pairwise(Twice()), chain=lambda:I.chain(Twice()), chainfi=lambda:I.chain.from_iterable([Twice(), 5, [7]]), zl=lambda:I.zip_longest(Twice(), 'abcdef'), cycle=lambda:I.cycle(Twice()), acc=lambda:I.accumulate(Twice()), gb=lambda:((k, list(g)) for k, g in I.groupby(Twice())), tee=lambda:I.tee(Twice())[0], tw=lambda:I.takewhile(lambda x:x<4, Twice()), dw=lambda:I.dropwhile(lambda x:x<3, Twice()), ff=lambda:I.filterfalse(lambda x:x%3, Twice()), sm=lambda:I.starmap(max, [(1, 2), 5, (3, 4)]), comp=lambda:I.compress(Twice(), I.repeat(1))).items():
    t('after '+n, lambda: after(mk()))

def stopper(x): raise StopIteration
t('stop fn', lambda: (list(I.takewhile(stopper, [1])), list(I.filterfalse(stopper, [1])), list(I.dropwhile(stopper, [1])), list(I.starmap(stopper, [(1,)])), list(I.accumulate([1, 2], lambda a, b:stopper(1))), [k for k in I.groupby([1], stopper)]))

def tb():
    import traceback
    try: list(I.takewhile(lambda x:1/x, [1, 0]))
    except ZeroDivisionError as e: return [f.name for f in traceback.extract_tb(e.__traceback__)]
t('tb', tb)

class Re:
    def __init__(s): s.c=0
    def __iter__(s): return s
    def __next__(s):
        s.c+=1
        if s.c in (1, 2): return next(it)
        return s.c
it=I.pairwise(Re())
t('pw re', lambda: [next(it) for _ in range(3)])

def f():
    yield 1
    yield next(x)
x, y=I.tee(f())
t('tee re', lambda: after(x))
t('gb', lambda: [(k, list(g)) for k, g in I.groupby('aabbbca')])
t('gb key', lambda: [(k, list(g)) for k, g in I.groupby([1, 3, 2, 4, 5], key=lambda x:x%2)])
t('gb keyless', lambda: [k for k, g in I.groupby('aabbbca')])

def old():
    g=I.groupby('aab'); k1, g1=next(g); k2, g2=next(g); return list(g1), list(g2)
t('gb old', old)
t('prod 2', lambda: list(I.product('ab', range(3))))
t('prod r', lambda: len(list(I.product('ab', repeat=5))))
t('prod e', lambda: list(I.product('ab', '')))
t('prod 0', lambda: list(I.product()))
t('perm 2', lambda: list(I.permutations('abc', 2)))
t('perm3', lambda: list(I.permutations(range(3))))
t('perm0', lambda: (list(I.permutations('abc', 0)), list(I.permutations([])), list(I.permutations([], 1)), list(I.permutations('ab', 5))))
t('comb', lambda: list(I.combinations('abcd', 3)))
t('comb0', lambda: (list(I.combinations('ab', 0)), list(I.combinations('ab', 3)), list(I.combinations([], 0))))
t('cwr', lambda: list(I.combinations_with_replacement('abc', 2)))
t('cwr0', lambda: (list(I.combinations_with_replacement('', 0)), list(I.combinations_with_replacement('', 2)), list(I.combinations_with_replacement('a', 3))))
t('zl 2', lambda: list(I.zip_longest('ab', [1], fillvalue='-')))
t('zl0', lambda: list(I.zip_longest()))
t('zl e', lambda: list(I.zip_longest('', '')))
t('acc', lambda: (list(I.accumulate(range(5))), list(I.accumulate('abc')), list(I.accumulate([1, 2], initial=10)), list(I.accumulate([], initial=0)), list(I.accumulate([2, 3], func=operator.mul)), list(I.accumulate([1.5, 2]))))
t('cyc', lambda: (list(I.islice(I.cycle('abc'), 7)), list(I.cycle([]))))
t('comp', lambda: (list(I.compress('abcdef', [1, 0, 1, 0, 1])), list(I.compress(data='ab', selectors=[0, 1]))))
t('ff', lambda: (list(I.filterfalse(None, [0, 1, '', 2])), list(I.filterfalse(bool, [0, 1])), list(I.dropwhile(lambda x:x<3, [1, 4, 1])), list(I.takewhile(lambda x:x<3, [1, 4, 1]))))
t('pw', lambda: (list(I.pairwise('abcd')), list(I.pairwise('a')), list(I.pairwise(''))))

class M: pass

class MC(M, I.count): pass
t('MC', lambda: (next(MC(3)), MC.__mro__))
t('isinst', lambda: (isinstance(I.count(), __import__('collections.abc').abc.Iterator), isinstance(I.count(), I.count), issubclass(I.count, I.chain), type(I.count()) is I.count))
from itertools import *
t('star', lambda: (chain is I.chain, tee is not None))

EXPECTED = {
    'b3':
        'TypeError: batched() takes exactly 2 positional arguments (3 given)',
    'b dup':
        "TypeError: argument for batched() given by name ('iterable') and position (1)",
    'b kw only':
        "TypeError: batched() missing required argument 'iterable' (pos 1)",
    'b n str':
        "TypeError: 'str' object cannot be interpreted as an integer",
    'b n big':
        'OverflowError: Python int too large to convert to C ssize_t',
    'b many kw':
        'TypeError: batched() takes at most 3 keyword arguments (4 given)',
    'b n float':
        "TypeError: 'float' object cannot be interpreted as an integer",
    'b n 0 noniter':
        'ValueError: n must be at least one',
    'b strict bad':
        '[(1, 2)]',
    'b strict':
        'ValueError: batched(): incomplete batch',
    'b 1500':
        '[1500, 1500, 700]',
    'b exact':
        "[('a', 'b'), ('c', 'd')]",
    'acc3':
        'TypeError: accumulate() takes at most 2 positional arguments (3 given)',
    'g dup':
        "TypeError: argument for groupby() given by name ('iterable') and position (1)",
    'g kw':
        "TypeError: groupby() got an unexpected keyword argument 'foo'",
    'comb 1':
        "TypeError: combinations() missing required argument 'r' (pos 2)",
    'comb kw':
        "TypeError: combinations() missing required argument 'iterable' (pos 1)",
    'comb r':
        "TypeError: 'float' object cannot be interpreted as an integer",
    'comb neg':
        'ValueError: r must be non-negative',
    'comb big':
        'OverflowError: Python int too large to convert to C ssize_t',
    'perm':
        'TypeError: Expected int as r',
    'perm big':
        'OverflowError: Python int too large to convert to C ssize_t',
    'perm neg':
        'ValueError: r must be non-negative',
    'perm bool':
        '[(1,), (2,)]',
    'comb noniter':
        "TypeError: 'int' object is not iterable",
    'comb noniter badr':
        "TypeError: 'str' object cannot be interpreted as an integer",
    'rep dup':
        "TypeError: argument for repeat() given by name ('object') and position (1)",
    'rep kw':
        "TypeError: repeat() got an unexpected keyword argument 'foo'",
    'rep f':
        "TypeError: 'float' object cannot be interpreted as an integer",
    'rep big':
        'OverflowError: Python int too large to convert to C ssize_t',
    'rep neg':
        'repeat(1, 0)',
    'rep neg kw':
        'repeat(1, 0)',
    'rep none':
        "TypeError: 'NoneType' object cannot be interpreted as an integer",
    'rep onlytimes':
        "TypeError: repeat() missing required argument 'object' (pos 1)",
    'rep len':
        'TypeError: len() of unsized object',
    'rep len2':
        4,
    'prod':
        "TypeError: 'str' object cannot be interpreted as an integer",
    'prod big':
        'OverflowError: Python int too large to convert to C ssize_t',
    'prod large':
        'OverflowError: repeat argument too large',
    'prod neg':
        'ValueError: repeat argument cannot be negative',
    'prod f':
        "TypeError: 'float' object cannot be interpreted as an integer",
    'prod kw2':
        'TypeError: product() takes at most 1 keyword argument (2 given)',
    'prod kwx':
        "TypeError: product() got an unexpected keyword argument 'x'",
    'prod noniter rep0':
        '[()]',
    'count':
        'TypeError: a number is required',
    'count2':
        'TypeError: a number is required',
    'count kw':
        'count(0, 2)',
    'count1':
        'count(1.5)',
    'count c':
        'count(1j, 2)',
    'count t':
        'count(1)',
    'count ts':
        'count(5)',
    'c n':
        'TypeError: a number is required',
    'c 1.0':
        'count(1, 1.0)',
    'c sub':
        "<class 'int'>",
    'c max':
        '[9223372036854775806, 9223372036854775807, 9223372036854775808, 9223372036854775809]',
    'c frac':
        '[0.5, 0.75, 1.0]',
    'csub':
        'C(3)',
    'rsub':
        'R(3, 4)',
    'rsub 2':
        'R(3)',
    'zl':
        'TypeError: zip_longest() got an unexpected keyword argument',
    'zl2':
        'TypeError: zip_longest() got an unexpected keyword argument',
    'tee0':
        'TypeError: tee expected at least 1 argument, got 0',
    'tee3':
        'TypeError: tee expected at most 2 arguments, got 3',
    'tee f':
        "TypeError: 'float' object cannot be interpreted as an integer",
    'tee neg':
        'ValueError: n must be >= 0',
    'tee kw':
        'TypeError: itertools.tee() takes no keyword arguments',
    'tee big':
        'OverflowError: Python int too large to convert to C ssize_t',
    'tee n0 noniter':
        '()',
    'tee noniter':
        "TypeError: 'int' object is not iterable",
    'T':
        "(<class 'itertools._tee'>, (<class 'itertools._tee'>, <class 'object'>), 'itertools', 'Iterator wrapped to make it copyable.')",
    'T()':
        'TypeError: _tee expected 1 argument, got 0',
    'T(1)':
        "TypeError: 'int' object is not iterable",
    'T2':
        'TypeError: _tee expected 1 argument, got 2',
    'T sub':
        "TypeError: type 'itertools._tee' is not an acceptable base type",
    'tee red':
        "TypeError: cannot pickle '_tee' object",
    'T(a) is':
        False,
    'Ttypes':
        "(True, <class 'itertools._grouper'>, <class 'itertools._tee_dataobject'>)",
    'dobj':
        'TypeError: teedataobject() argument 2 must be list, not int',
    'dobj0':
        'TypeError: teedataobject expected 3 arguments, got 0',
    'dobj3':
        'ValueError: Invalid arguments',
    'dobj ok':
        "<class 'itertools._tee_dataobject'>",
    'teelong':
        '(499500, 499500, 0)',
    'type accumulate':
        '("<class \'itertools.accumulate\'>", (<class \'itertools.accumulate\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'accumulate\', \'accumulate\', \'Return series of accumulated sums (or other binary function results).\')',
    'type batched':
        '("<class \'itertools.batched\'>", (<class \'itertools.batched\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'batched\', \'batched\', \'Batch data into tuples of length n. The last batch may be shorter than n.\\n\\nLoops over the input iterable and accumulates data into tuples\\nup to size n.  The input is consumed lazily, just enough to\\nfill a batch.  The result is yielded as soon as a batch is full\\nor when the input iterable is exhausted.\\n\\n    >>> for batch in batched(\\\'ABCDEFG\\\', 3):\\n    ...     print(batch)\\n    ...\\n    (\\\'A\\\', \\\'B\\\', \\\'C\\\')\\n    (\\\'D\\\', \\\'E\\\', \\\'F\\\')\\n    (\\\'G\\\',)\\n\\nIf "strict" is True, raises a ValueError if the final batch is shorter\\nthan n.\')',
    'type chain':
        '("<class \'itertools.chain\'>", (<class \'itertools.chain\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'chain\', \'chain\', \'Return a chain object whose .__next__() method returns elements from the\\nfirst iterable until it is exhausted, then elements from the next\\niterable, until all of the iterables are exhausted.\')',
    'type combinations':
        '("<class \'itertools.combinations\'>", (<class \'itertools.combinations\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'combinations\', \'combinations\', \'Return successive r-length combinations of elements in the iterable.\\n\\ncombinations(range(4), 3) --> (0,1,2), (0,1,3), (0,2,3), (1,2,3)\')',
    'type combinations_with_replacement':
        '("<class \'itertools.combinations_with_replacement\'>", (<class \'itertools.combinations_with_replacement\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'combinations_with_replacement\', \'combinations_with_replacement\', "Return successive r-length combinations of elements in the iterable allowing individual elements to have successive repeats.\\n\\ncombinations_with_replacement(\'ABC\', 2) --> (\'A\',\'A\'), (\'A\',\'B\'), (\'A\',\'C\'), (\'B\',\'B\'), (\'B\',\'C\'), (\'C\',\'C\')")',
    'type compress':
        '("<class \'itertools.compress\'>", (<class \'itertools.compress\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'compress\', \'compress\', \'Return data elements corresponding to true selector elements.\\n\\nForms a shorter iterator from selected data elements using the selectors\\nto choose the data elements.\')',
    'type count':
        '("<class \'itertools.count\'>", (<class \'itertools.count\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'count\', \'count\', \'Return a count object whose .__next__() method returns consecutive values.\\n\\nEquivalent to:\\n    def count(firstval=0, step=1):\\n        x = firstval\\n        while 1:\\n            yield x\\n            x += step\')',
    'type cycle':
        '("<class \'itertools.cycle\'>", (<class \'itertools.cycle\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'cycle\', \'cycle\', \'Return elements from the iterable until it is exhausted. Then repeat the sequence indefinitely.\')',
    'type dropwhile':
        '("<class \'itertools.dropwhile\'>", (<class \'itertools.dropwhile\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'dropwhile\', \'dropwhile\', \'Drop items from the iterable while predicate(item) is true.\\n\\nAfterwards, return every element until the iterable is exhausted.\')',
    'type filterfalse':
        '("<class \'itertools.filterfalse\'>", (<class \'itertools.filterfalse\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'filterfalse\', \'filterfalse\', \'Return those items of iterable for which function(item) is false.\\n\\nIf function is None, return the items that are false.\')',
    'type groupby':
        '("<class \'itertools.groupby\'>", (<class \'itertools.groupby\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'groupby\', \'groupby\', \'make an iterator that returns consecutive keys and groups from the iterable\\n\\n  iterable\\n    Elements to divide into groups according to the key function.\\n  key\\n    A function for computing the group category for each element.\\n    If the key function is not specified or is None, the element itself\\n    is used for grouping.\')',
    'type islice':
        '("<class \'itertools.islice\'>", (<class \'itertools.islice\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'islice\', \'islice\', \'islice(iterable, stop) --> islice object\\nislice(iterable, start, stop[, step]) --> islice object\\n\\nReturn an iterator whose next() method returns selected values from an\\niterable.  If start is specified, will skip all preceding elements;\\notherwise, start defaults to zero.  Step defaults to one.  If\\nspecified as another value, step determines how many values are\\nskipped between successive calls.  Works like a slice() on a list\\nbut returns an iterator.\')',
    'type pairwise':
        '("<class \'itertools.pairwise\'>", (<class \'itertools.pairwise\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'pairwise\', \'pairwise\', \'Return an iterator of overlapping pairs taken from the input iterator.\\n\\n    s -> (s0,s1), (s1,s2), (s2, s3), ...\')',
    'type permutations':
        '("<class \'itertools.permutations\'>", (<class \'itertools.permutations\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'permutations\', \'permutations\', \'Return successive r-length permutations of elements in the iterable.\\n\\npermutations(range(3), 2) --> (0,1), (0,2), (1,0), (1,2), (2,0), (2,1)\')',
    'type product':
        '("<class \'itertools.product\'>", (<class \'itertools.product\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'product\', \'product\', "Cartesian product of input iterables.  Equivalent to nested for-loops.\\n\\nFor example, product(A, B) returns the same as:  ((x,y) for x in A for y in B).\\nThe leftmost iterators are in the outermost for-loop, so the output tuples\\ncycle in a manner similar to an odometer (with the rightmost element changing\\non every iteration).\\n\\nTo compute the product of an iterable with itself, specify the number\\nof repetitions with the optional repeat keyword argument. For example,\\nproduct(A, repeat=4) means the same as product(A, A, A, A).\\n\\nproduct(\'ab\', range(3)) --> (\'a\',0) (\'a\',1) (\'a\',2) (\'b\',0) (\'b\',1) (\'b\',2)\\nproduct((0,1), (0,1), (0,1)) --> (0,0,0) (0,0,1) (0,1,0) (0,1,1) (1,0,0) ...")',
    'type repeat':
        '("<class \'itertools.repeat\'>", (<class \'itertools.repeat\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'repeat\', \'repeat\', \'repeat(object [,times]) -> create an iterator which returns the object\\nfor the specified number of times.  If not specified, returns the object\\nendlessly.\')',
    'type starmap':
        '("<class \'itertools.starmap\'>", (<class \'itertools.starmap\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'starmap\', \'starmap\', \'Return an iterator whose values are returned from the function evaluated with an argument tuple taken from the given sequence.\')',
    'type takewhile':
        '("<class \'itertools.takewhile\'>", (<class \'itertools.takewhile\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'takewhile\', \'takewhile\', \'Return successive entries from an iterable as long as the predicate evaluates to true for each entry.\')',
    'type zip_longest':
        '("<class \'itertools.zip_longest\'>", (<class \'itertools.zip_longest\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'zip_longest\', \'zip_longest\', \'Return a zip_longest object whose .__next__() method returns a tuple where\\nthe i-th element comes from the i-th iterable argument.  The .__next__()\\nmethod continues until the longest iterable in the argument sequence\\nis exhausted and then it raises StopIteration.  When the shorter iterables\\nare exhausted, the fillvalue is substituted in their place.  The fillvalue\\ndefaults to None or can be specified by a keyword argument.\\n\')',
    'type _grouper':
        '("<class \'itertools._grouper\'>", (<class \'itertools._grouper\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'_grouper\', \'_grouper\', None)',
    'type _tee_dataobject':
        '("<class \'itertools._tee_dataobject\'>", (<class \'itertools._tee_dataobject\'>, <class \'object\'>), (<class \'object\'>,), \'itertools\', \'_tee_dataobject\', \'_tee_dataobject\', \'teedataobject(iterable, values, next, /)\\n--\\n\\nData container common to multiple tee objects.\')',
    'tee':
        '<built-in function tee>',
    'tee doc':
        'Returns a tuple of n independent iterators.',
    'gr':
        "<class 'itertools._grouper'>",
    'gr()':
        'TypeError: _grouper expected 2 arguments, got 0',
    'gr2':
        'TypeError: _grouper() argument 1 must be itertools.groupby, not int',
    'gr3':
        '[1]',
    'gr sub':
        "TypeError: type 'itertools._grouper' is not an acceptable base type",
    'red':
        "TypeError: cannot pickle 'chain' object",
    'red ex':
        "TypeError: cannot pickle 'itertools.chain' object",
    'copy':
        "TypeError: cannot pickle 'itertools.chain' object",
    'pick':
        "TypeError: cannot pickle 'itertools.count' object",
    'deepcopy':
        "TypeError: cannot pickle 'itertools.count' object",
    'sub red':
        "TypeError: cannot pickle 'C' object",
    'pick C':
        "TypeError: cannot pickle 'R' object",
    'gi':
        'itertools.chain[int]',
    'chain fi':
        'TypeError: chain.from_iterable() takes exactly one argument (0 given)',
    'fi2':
        'TypeError: chain.from_iterable() takes exactly one argument (2 given)',
    'fi3':
        "TypeError: 'int' object is not iterable",
    'fikw':
        'TypeError: chain.from_iterable() takes no keyword arguments',
    'fi dict':
        "<method 'from_iterable' of 'itertools.chain' objects>",
    'fi bound':
        "('builtin_function_or_method', <class 'itertools.chain'>)",
    'fi doc':
        'Alternative chain() constructor taking a single iterable argument that evaluates lazily.',
    'fi inst':
        "['a', 'b', 'c']",
    'fi val':
        '[1, 2]',
    'S':
        "([1, 2], {'x': 3}, 'S', (<class 'S'>, <class 'itertools.chain'>, <class 'object'>), None)",
    'F':
        '[0]',
    'CO':
        'TypeError: compress() takes at most 2 arguments (3 given)',
    'SM':
        '(5, [2])',
    'NX':
        '([10, 20, 30], 40, [20, 30])',
    'islice':
        'ValueError: Stop argument for islice() must be None or an integer: 0 <= x <= sys.maxsize.',
    'is -2':
        'ValueError: Indices for islice() must be None or an integer: 0 <= x <= sys.maxsize.',
    'is a':
        'ValueError: Stop argument for islice() must be None or an integer: 0 <= x <= sys.maxsize.',
    'is st':
        'ValueError: Step for islice() must be a positive integer or None.',
    'is st 2':
        'ValueError: Step for islice() must be a positive integer or None.',
    'is st 3':
        'ValueError: Indices for islice() must be None or an integer: 0 <= x <= sys.maxsize.',
    'is s':
        'ValueError: Stop argument for islice() must be None or an integer: 0 <= x <= sys.maxsize.',
    'is big':
        'ValueError: Stop argument for islice() must be None or an integer: 0 <= x <= sys.maxsize.',
    'is bigs':
        'ValueError: Indices for islice() must be None or an integer: 0 <= x <= sys.maxsize.',
    'is mx':
        '[1]',
    'is non':
        "TypeError: 'int' object is not iterable",
    'is non2':
        'ValueError: Stop argument for islice() must be None or an integer: 0 <= x <= sys.maxsize.',
    'is m1':
        'ValueError: Stop argument for islice() must be None or an integer: 0 <= x <= sys.maxsize.',
    'is stepn':
        '[1, 2, 3]',
    'is f':
        'ValueError: Stop argument for islice() must be None or an integer: 0 <= x <= sys.maxsize.',
    'is ':
        '[3, 7, 11, 15]',
    'is0':
        '[]',
    'setattr':
        "TypeError: cannot set 'x' attribute of immutable type 'itertools.chain'",
    'sizeof':
        True,
    'modname':
        '(\'itertools\', False, "<module \'itertools\' (built-in)>", \'Functional tools for creating and using \', 1386)',
    'after islice':
        "[1, 'ZeroDivisionError', 'stop', 'stop', 'stop', 'stop']",
    'after batched':
        "['ZeroDivisionError', 'stop', 'stop', 'stop', 'stop', 'stop']",
    'after pairwise':
        "['ZeroDivisionError', 'stop', 'stop', 'stop', 'stop', 'stop']",
    'after chain':
        "[1, 'ZeroDivisionError', 3, 4, 5, 6]",
    'after chainfi':
        "[1, 'ZeroDivisionError', 3, 4, 5, 6]",
    'after zl':
        "[(1, 'a'), 'ZeroDivisionError', 'stop', 'stop', 'stop', 'stop']",
    'after cycle':
        "[1, 'ZeroDivisionError', 3, 4, 5, 6]",
    'after acc':
        "[1, 'ZeroDivisionError', 4, 8, 13, 19]",
    'after gb':
        "['ZeroDivisionError', 'stop', 'stop', 'stop', 'stop', 'stop']",
    'after tee':
        "[1, 'ZeroDivisionError', 3, 4, 5, 6]",
    'after tw':
        "[1, 'ZeroDivisionError', 3, 'stop', 'stop', 'stop']",
    'after dw':
        "['ZeroDivisionError', 3, 4, 5, 6, 7]",
    'after ff':
        "['ZeroDivisionError', 3, 6, 9, 12, 15]",
    'after sm':
        "[2, 'TypeError', 4, 'stop', 'stop', 'stop']",
    'after comp':
        "[1, 'ZeroDivisionError', 3, 4, 5, 6]",
    'stop fn':
        '([], [], [], [], [1], [])',
    'tb':
        "['tb', '<lambda>']",
    'pw re':
        '[(((3, 4), 5), 6), (6, 7), (7, 8)]',
    'tee re':
        "[1, 'RuntimeError', 'stop', 'stop', 'stop', 'stop']",
    'gb':
        "[('a', ['a', 'a']), ('b', ['b', 'b', 'b']), ('c', ['c']), ('a', ['a'])]",
    'gb key':
        '[(1, [1, 3]), (0, [2, 4]), (1, [5])]',
    'gb keyless':
        "['a', 'b', 'c', 'a']",
    'gb old':
        "([], ['b'])",
    'prod 2':
        "[('a', 0), ('a', 1), ('a', 2), ('b', 0), ('b', 1), ('b', 2)]",
    'prod r':
        32,
    'prod e':
        '[]',
    'prod 0':
        '[()]',
    'perm 2':
        "[('a', 'b'), ('a', 'c'), ('b', 'a'), ('b', 'c'), ('c', 'a'), ('c', 'b')]",
    'perm3':
        '[(0, 1, 2), (0, 2, 1), (1, 0, 2), (1, 2, 0), (2, 0, 1), (2, 1, 0)]',
    'perm0':
        '([()], [()], [], [])',
    'comb':
        "[('a', 'b', 'c'), ('a', 'b', 'd'), ('a', 'c', 'd'), ('b', 'c', 'd')]",
    'comb0':
        '([()], [], [()])',
    'cwr':
        "[('a', 'a'), ('a', 'b'), ('a', 'c'), ('b', 'b'), ('b', 'c'), ('c', 'c')]",
    'cwr0':
        "([()], [], [('a', 'a', 'a')])",
    'zl 2':
        "[('a', 1), ('b', '-')]",
    'zl0':
        '[]',
    'zl e':
        '[]',
    'acc':
        "([0, 1, 3, 6, 10], ['a', 'ab', 'abc'], [10, 11, 13], [0], [2, 6], [1.5, 3.5])",
    'cyc':
        "(['a', 'b', 'c', 'a', 'b', 'c', 'a'], [])",
    'comp':
        "(['a', 'c', 'e'], ['b'])",
    'ff':
        "([0, ''], [0], [4, 1], [1])",
    'pw':
        "([('a', 'b'), ('b', 'c'), ('c', 'd')], [], [])",
    'MC':
        "(3, (<class 'MC'>, <class 'M'>, <class 'itertools.count'>, <class 'object'>))",
    'isinst':
        '(True, True, False, True)',
    'star':
        '(True, True)',
}


def mismatches():
    return ['%s: got %r, not %r' % (k, r.get(k), EXPECTED.get(k))
            for k in sorted(set(r) | set(EXPECTED)) if r.get(k) != EXPECTED.get(k)]


RESULTS = r

if __name__ == '__main__':
    for k in EXPECTED:
        print('OK  ' if r.get(k) == EXPECTED[k] else 'FAIL', k, '' if r.get(k) == EXPECTED[k] else r.get(k))
    print(len(EXPECTED), 'checks,', len(mismatches()), 'disagreeing')

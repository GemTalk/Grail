"""threading.local keeps one thread's values from every other thread (#3874).

In Grail it was an ordinary class: every thread read and overwrote the same
values.  Verified by running this file with CPython.
"""
import _thread
import gc
import threading
import weakref

RESULTS = {}


def check(name, op, expected):
    try:
        got = op()
    except Exception as e:
        got = (type(e).__name__, str(e))
    RESULTS[name] = (type(got) is type(expected) and got == expected) or ascii(got)


def in_thread(op):
    """What op() answers, or raises, in a thread of its own."""
    out = []

    def body():
        try:
            out.append(op())
        except Exception as e:
            out.append((type(e).__name__, str(e)))
    t = threading.Thread(target=body)
    t.start()
    t.join()
    return out[0]


def exchange(o, value):
    """The value o.user has, 'unset' for none, and store another."""
    old = getattr(o, 'user', 'unset')
    o.user = value
    return old


# ---- a plain local
plain = threading.local()
plain.user = 'main'
check('thread_sees_nothing', lambda: in_thread(lambda: exchange(plain, 'a')), 'unset')
check('next_thread_sees_nothing', lambda: in_thread(lambda: exchange(plain, 'b')), 'unset')
check('main_keeps_its_value', lambda: plain.user, 'main')
check('getattr_builtin', lambda: getattr(plain, 'user'), 'main')
check('miss', lambda: plain.nope, ('AttributeError', "'_thread._local' object has no attribute 'nope'")
      if type(plain).__name__ == '_local' else ('AttributeError', "'local' object has no attribute 'nope'"))
check('delete_in_thread', lambda: in_thread(lambda: hasattr(plain, 'user') or delattr(plain, 'user'))[0],
      'AttributeError')
check('main_after_delete', lambda: plain.user, 'main')
check('is_the_c_type', lambda: _thread._local is threading.local, True)


def interleaved():
    """Two threads alive at once, each storing before the other reads."""
    o = threading.local()
    ready = [threading.Event(), threading.Event()]
    out = {}

    def body(i):
        o.user = i
        ready[i].set()
        ready[1 - i].wait(10)
        out[i] = o.user
    ts = [threading.Thread(target=body, args=(i,)) for i in (0, 1)]
    for t in ts:
        t.start()
    for t in ts:
        t.join()
    return out


check('interleaved', lambda: sorted(interleaved().items()), [(0, 0), (1, 1)])


def from_generator():
    """A generator runs on the thread that resumes it."""
    o = threading.local()
    o.user = 'main'

    def gen():
        yield o.user
        o.user = 'set in generator'
        yield o.user
    return list(gen()) + [o.user]


check('generator', from_generator, ['main', 'set in generator', 'set in generator'])

# ---- __dict__
plain.__dict__['extra'] = 1
check('dict_is_live', lambda: plain.extra, 1)
check('vars', lambda: sorted(vars(plain)), ['extra', 'user'])
check('dict_per_thread', lambda: in_thread(lambda: plain.__dict__), {})
check('dict_read_only', lambda: setattr(plain, '__dict__', {})[0], None)
RESULTS['dict_read_only'] = "'__dict__' is read-only" in str(RESULTS['dict_read_only']) or RESULTS['dict_read_only']
check('dict_not_deleted', lambda: delattr(plain, '__dict__')[0], None)
RESULTS['dict_not_deleted'] = "'__dict__' is read-only" in str(RESULTS['dict_not_deleted']) or RESULTS['dict_not_deleted']
check('dir', lambda: 'extra' in dir(plain), True)
check('dir_in_thread', lambda: in_thread(lambda: 'extra' in dir(plain)), False)
check('not_a_name', lambda: setattr(plain, 1, 2), ('TypeError', "attribute name must be string, not 'int'"))
check('no_arguments', lambda: threading.local(1),
      ('TypeError', 'Initialization arguments are not supported'))
check('no_keywords', lambda: threading.local(a=1),
      ('TypeError', 'Initialization arguments are not supported'))

# ---- a subclass
INITS = []


class Sub(threading.local):
    kind = 'class'
    shared = []

    def __init__(self, start, *, step=1):
        INITS.append((start, step))
        self.n = start
        self.step = step
        self.items = []

    def add(self, item):
        self.items.append(item)
        self.n += self.step
        self.count = getattr(self, 'count', 0) + 1
        return self.n, self.items, self.count

    @property
    def double(self):
        return self._double

    @double.setter
    def double(self, value):
        self._double = value * 2

    @double.deleter
    def double(self):
        del self._double

    def __getattr__(self, name):
        if name == 'made_up':
            return 'from __getattr__'
        raise AttributeError(name)


sub = Sub(10, step=5)
check('init_once', lambda: list(INITS), [(10, 5)])
check('method', lambda: sub.add('m'), (15, ['m'], 1))
check('method_in_thread', lambda: in_thread(lambda: sub.add('t')), (15, ['t'], 1))
check('init_per_thread', lambda: list(INITS), [(10, 5), (10, 5)])
check('method_again', lambda: sub.add('m2'), (20, ['m', 'm2'], 2))
check('property', lambda: (setattr(sub, 'double', 4), sub.double)[1], 8)
check('property_in_thread', lambda: in_thread(lambda: hasattr(sub, 'double')), False)
check('property_delete', lambda: (delattr(sub, 'double'), hasattr(sub, 'double'))[1], False)
check('getattr_hook', lambda: sub.made_up, 'from __getattr__')
check('getattr_hook_miss', lambda: sub.nope, ('AttributeError', 'nope'))
sub.kind = 'instance'
check('shadows_class', lambda: (sub.kind, Sub.kind, in_thread(lambda: sub.kind)),
      ('instance', 'class', 'class'))
check('class_attribute_shared', lambda: (sub.shared.append(1), in_thread(lambda: sub.shared))[1], [1])
sub.call = lambda x: x + 1
check('stored_function', lambda: sub.call(2), 3)
check('stored_function_in_thread', lambda: in_thread(lambda: sub.call(2)), ('AttributeError', 'call'))


class Grandchild(Sub):
    def __init__(self):
        super().__init__(100)
        self.own = 'own'


grand = Grandchild()
grand.own = 'changed'
check('grandchild', lambda: (grand.own, in_thread(lambda: (grand.own, grand.n))), ('changed', ('own', 100)))


class Slotted(threading.local):
    __slots__ = ('slot',)


slotted = Slotted()
slotted.slot = 1
slotted.other = 2
check('slot_is_shared', lambda: in_thread(lambda: (slotted.slot, hasattr(slotted, 'other'))), (1, False))


class Fails(threading.local):
    fail = False

    def __init__(self):
        if Fails.fail:
            raise ValueError('init failed')
        self.x = 1


fails = Fails()
Fails.fail = True
check('init_raises_in_thread', lambda: in_thread(lambda: fails.x), ('ValueError', 'init failed'))
check('init_raises_elsewhere', lambda: fails.x, 1)


# ---- a read asks the type's __getattribute__ when it has one of its own
READS = []


class Reads(threading.local):
    def __getattribute__(self, name):
        READS.append(name)
        return super().__getattribute__(name)


class ReadsToo(Reads):
    pass


def reads(o):
    o.x = 1
    READS.clear()
    return o.x, getattr(o, 'x'), list(READS)


check('own_getattribute', lambda: reads(Reads()), (1, 1, ['x', 'x']))
check('inherited_getattribute', lambda: reads(ReadsToo()), (1, 1, ['x', 'x']))


class Assigned(threading.local):
    pass


assigned = Assigned()
assigned.x = 1
check('before_assignment', lambda: assigned.x, 1)
Assigned.__getattribute__ = lambda self, name: 'assigned ' + name
check('assigned_getattribute', lambda: (assigned.x, assigned.nope), ('assigned x', 'assigned nope'))


class Later(threading.local):
    pass


later = Later()
later.x = 1
later.y = None
later.__dict__['__dict__'] = 'stored'
check('stored_none', lambda: later.y, None)
check('stored_dict_name', lambda: sorted(later.__dict__), ['__dict__', 'x', 'y'])
Later.x = property(lambda self: 'property')
check('property_assigned_later', lambda: later.x, 'property')
Later.y = 'class'
check('value_assigned_later', lambda: later.y, None)

# ---- what keeps a value alive
class Value:
    pass


def store(o):
    v = Value()
    o.value = v
    return weakref.ref(v)


def collected(ref):
    gc.collect()
    return ref() is None


keeper = threading.local()
check('thread_ends', lambda: collected(in_thread(lambda: store(keeper))), True)


def local_dies():
    return store(threading.local())


check('local_dies', lambda: collected(local_dies()), True)


def cycle():
    v = Value()
    v.local = threading.local()
    v.local.value = v
    return weakref.ref(v)


check('cycle', lambda: collected(cycle()), True)
stays = store(keeper)
check('live_local_keeps', lambda: collected(stays), False)
check('live_local_value', lambda: keeper.value is stays(), True)


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for _name, _got in RESULTS.items():
        print('OK' if _got is True else 'FAIL', _name, '' if _got is True else _got)

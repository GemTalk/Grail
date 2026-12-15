"""A BytesIO refuses to change under a live getbuffer() view, as CPython's does.

CPython's io.BytesIO counts the views getbuffer() answered, and while one is
alive write, truncate, close, __setstate__ and a repeated __init__ raise
BufferError.  _pyio.BytesIO gets the same from its bytearray, which refuses a
resize while a view of it is alive.  "Alive" is a refcount there, so a view
nothing holds is gone at the end of its statement: ``getbuffer().nbytes``
exports nothing, which is how Werkzeug's send_file sizes a stream.

Grail has no refcount.  It used to export nothing at all (test_memoryio's
eight BufferError failures); now a stream that meets an unreleased view runs
one collection to see whether anything still reaches it.  So the rows below
check both directions, with no gc.collect() anywhere: a view a local, a list,
an attribute or a ``with`` holds refuses, and one merely dropped does not.

Every row runs against io and _pyio.  EXPECTED is CPython 3.14.10's output;
SUMMARY is what the Smalltalk test case asserts.
"""

import io
import _pyio

r = {}


def attempt(thunk):
    try:
        return repr(thunk())
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def both(label, check):
    r[label] = [check(io), check(_pyio)]


def held_view(mod):
    # A view in a local refuses every change, and nothing after its release.
    b = mod.BytesIO(b'0123456789')
    v = b.getbuffer()
    b.seek(0, 2)
    out = [attempt(lambda: b.write(b'x')),
           attempt(lambda: b.write(b'')),
           attempt(b.truncate),
           attempt(lambda: b.truncate(2)),
           attempt(b.close),
           b.closed,
           attempt(lambda: b.__init__(b'ab')),
           bytes(v)]
    v.release()
    out += [attempt(lambda: b.write(b'x')),
            attempt(b.truncate),
            b.getvalue(),
            attempt(b.close),
            b.closed]
    return out


def setstate_refused(mod):
    b = mod.BytesIO(b'ab')
    v = b.getbuffer()
    refused = attempt(lambda: b.__setstate__((b'cd', 1, None)))
    v.release()
    return [refused, attempt(lambda: b.__setstate__((b'cd', 1, None))), b.getvalue()]


def dropped_views(mod):
    # The shapes ordinary code uses: no view outlives its statement.
    b = mod.BytesIO(b'data')
    size = b.getbuffer().nbytes
    b.getbuffer()
    n = len(b.getbuffer())
    first = bytes(b.getbuffer()[:2])
    b.seek(0, 2)
    return [size, n, first,
            attempt(lambda: b.write(b'!')),
            attempt(lambda: b.truncate(3)),
            attempt(b.close),
            b.closed]


def rebound(mod):
    # Rebinding drops the first view; del drops the second.
    b = mod.BytesIO(b'ab')
    b.seek(0, 2)
    v = b.getbuffer()
    v = b.getbuffer()
    first = attempt(lambda: b.write(b'x'))
    del v
    return [first, attempt(lambda: b.write(b'x')), b.getvalue()]


def held_elsewhere(mod):
    # A list and an attribute hold views as well as a local does.
    class Holder:
        pass
    b = mod.BytesIO(b'ab')
    b.seek(0, 2)
    keep = [b.getbuffer()]
    out = [attempt(lambda: b.write(b'x'))]
    keep.clear()
    h = Holder()
    h.view = b.getbuffer()
    out.append(attempt(lambda: b.write(b'x')))
    del h.view
    out.append(attempt(lambda: b.write(b'x')))
    return out + [b.getvalue()]


def with_block(mod):
    b = mod.BytesIO(b'ab')
    b.seek(0, 2)
    with b.getbuffer() as v:
        inside = attempt(lambda: b.write(b'x'))
    return [inside, attempt(lambda: b.write(b'x')), b.getvalue()]


def concurrent_export(mod):
    # A __buffer__ that takes a view of the stream being written: kept, the
    # write is refused; dropped, it is not.
    b = mod.BytesIO()

    class Drops:
        def __buffer__(self, flags):
            b.getbuffer()
            return memoryview(b'D')

    class Keeps:
        def __buffer__(self, flags):
            self.view = b.getbuffer()
            return memoryview(b'K')

    return [attempt(lambda: b.write(Drops())),
            attempt(lambda: b.write(Keeps())),
            attempt(lambda: b.writelines([Drops(), Keeps()])),
            b.getvalue()]


def own_view(mod):
    # Writing a stream's own view into it: the view is alive while it is
    # written, so io refuses, and _pyio refuses the resize.
    b = mod.BytesIO(b'ab')
    b.seek(0, 2)
    return [attempt(lambda: b.write(b.getbuffer())), b.getvalue()]


def in_a_loop(mod):
    # Size, then write, many times: each view is gone by the next write.
    b = mod.BytesIO()
    sizes = []
    for i in range(5):
        sizes.append(b.getbuffer().nbytes)
        b.write(b'%d' % i)
    return [sizes, b.getvalue()]


def state_and_copies():
    # The views are no part of io.BytesIO's state: a copy and a pickled
    # clone hold none, and change freely while the original still refuses.
    import copy
    import pickle
    b = io.BytesIO(b'ab')
    v = b.getbuffer()
    c = copy.copy(b)
    p = pickle.loads(pickle.dumps(b))
    c.seek(0, 2)
    p.seek(0, 2)
    b.seek(0, 2)
    return [b.__getstate__(), vars(b),
            attempt(lambda: c.write(b'x')), attempt(lambda: p.write(b'y')),
            attempt(lambda: b.write(b'z')),
            c.getvalue(), p.getvalue(), bytes(v)]


r['state_and_copies'] = state_and_copies()
both('held_view', held_view)
both('setstate_refused', setstate_refused)
both('dropped_views', dropped_views)
both('rebound', rebound)
both('held_elsewhere', held_elsewhere)
both('with_block', with_block)
both('concurrent_export', concurrent_export)
both('own_view', own_view)
both('in_a_loop', in_a_loop)


EXPECTED = {
    'state_and_copies': [(b'ab', 2, None), {}, '1', '1', 'BufferError: Existing exports of data: object cannot be re-sized', b'abx', b'aby', b'ab'],
    'held_view': [['BufferError: Existing exports of data: object cannot be re-sized', 'BufferError: Existing exports of data: object cannot be re-sized', 'BufferError: Existing exports of data: object cannot be re-sized', 'BufferError: Existing exports of data: object cannot be re-sized', 'BufferError: Existing exports of data: object cannot be re-sized', False, 'BufferError: Existing exports of data: object cannot be re-sized', b'0123456789', '1', '11', b'0123456789x', 'None', True], ['BufferError: Existing exports of data: object cannot be re-sized', '0', '10', 'BufferError: Existing exports of data: object cannot be re-sized', 'BufferError: Existing exports of data: object cannot be re-sized', False, 'None', b'0123456789', '1', '1', b'x', 'None', True]],
    'setstate_refused': [['BufferError: Existing exports of data: object cannot be re-sized', 'None', b'cd'], ["AttributeError: 'BytesIO' object has no attribute '__setstate__'", "AttributeError: 'BytesIO' object has no attribute '__setstate__'", b'ab']],
    'dropped_views': [[4, 4, b'da', '1', '3', 'None', True], [4, 4, b'da', '1', '3', 'None', True]],
    'rebound': [['BufferError: Existing exports of data: object cannot be re-sized', '1', b'abx'], ['BufferError: Existing exports of data: object cannot be re-sized', '1', b'abx']],
    'held_elsewhere': [['BufferError: Existing exports of data: object cannot be re-sized', 'BufferError: Existing exports of data: object cannot be re-sized', '1', b'abx'], ['BufferError: Existing exports of data: object cannot be re-sized', 'BufferError: Existing exports of data: object cannot be re-sized', '1', b'abx']],
    'with_block': [['BufferError: Existing exports of data: object cannot be re-sized', '1', b'abx'], ['BufferError: Existing exports of data: object cannot be re-sized', '1', b'abx']],
    'concurrent_export': [['1', 'BufferError: Existing exports of data: object cannot be re-sized', 'BufferError: Existing exports of data: object cannot be re-sized', b'DD'], ['1', 'BufferError: Existing exports of data: object cannot be re-sized', 'BufferError: Existing exports of data: object cannot be re-sized', b'DD']],
    'own_view': [['BufferError: Existing exports of data: object cannot be re-sized', b'ab'], ['BufferError: Existing exports of data: object cannot be re-sized', b'ab']],
    'in_a_loop': [[[0, 1, 2, 3, 4], b'01234'], [[0, 1, 2, 3, 4], b'01234']],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-20s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)

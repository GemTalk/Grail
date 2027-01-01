"""The native SessionDict answers what the Python class it replaced answered.

``_grail_session._PySessionDict`` is that class, still in the module, so each
operation runs on one of each, over a store of its own.  Grail only: CPython
has no _grail_session.
"""
import _grail_session as gs


def show(f):
    try:
        r = f()
    except Exception as e:
        return "%s: %s" % (type(e).__name__, e)
    if type(r).__name__ in ("dict_keys", "dict_values", "dict_items"):
        return [type(r).__name__, list(r)]
    return r


def operations(cls, name):
    d = cls(name)
    d.clear()
    out = {}

    def row(key, f):
        out[key] = show(f)

    row("empty len", lambda: len(d))
    row("empty bool", lambda: bool(d))
    row("not empty", lambda: not d)
    row("missing []", lambda: d["a"])
    row("missing get", lambda: d.get("a"))
    row("missing get default", lambda: d.get("a", 5))
    row("missing pop", lambda: d.pop("a"))
    row("missing pop default", lambda: d.pop("a", 6))
    row("missing del", lambda: d.__delitem__("a"))
    row("store", lambda: d.__setitem__("a", 1))
    row("[]", lambda: d["a"])
    row("in", lambda: "a" in d)
    row("not in", lambda: "b" not in d)
    row("setdefault there", lambda: d.setdefault("a", 9))
    row("setdefault new", lambda: d.setdefault("b", 2))
    row("setdefault None", lambda: d.setdefault("c"))
    row("None is found", lambda: d.get("c", 7))
    row("len", lambda: len(d))
    row("bool", lambda: bool(d))
    row("iter", lambda: list(d))
    row("keys", d.keys)
    row("values", d.values)
    row("items", d.items)
    row("unhashable []", lambda: d[[]])
    row("unhashable store", lambda: d.__setitem__([], 1))
    row("tuple key", lambda: (d.__setitem__((1, "x"), "t"), d[1, "x"])[1])
    row("unpack", lambda: sorted(map(str, [*d])))
    row("pop", lambda: d.pop("a"))
    row("popped", lambda: "a" in d)

    def delete():
        del d["b"]
        return list(d)
    row("del", delete)
    row("second view", lambda: list(cls(name)))
    row("clear", d.clear)
    row("cleared", lambda: len(cls(name)))
    row("attribute", lambda: hasattr(d, "nothing"))
    return out


def differences():
    a = operations(gs.SessionDict, "test.native_view")
    b = operations(gs._PySessionDict, "test.python_view")
    return ["%s: native %r, Python %r" % (k, a[k], b[k])
            for k in b if a[k] != b[k] or type(a[k]) is not type(b[k])]


def keywords():
    """As a dict does, the native methods take no keyword arguments."""
    d = gs.SessionDict("test.keywords")
    return [show(lambda: d.get("a", default=1)),
            show(lambda: d.pop("a", default=1)),
            show(lambda: d.setdefault("a", default=1))]


def count():
    return len(operations(gs.SessionDict, "test.native_view"))


def is_native():
    return gs.SessionDict is not gs._PySessionDict


def shares_the_store():
    """A view of either class on one name reads the same dict."""
    old = gs._PySessionDict("test.shared_view")
    new = gs.SessionDict("test.shared_view")
    old["k"] = "from Python"
    first = new["k"]
    new["k"] = "from native"
    return [first, old["k"]]


def names():
    c = gs.SessionDict
    return [c.__module__, c.__name__, c.__qualname__, repr(c),
            type(c("test.named")) is c, isinstance(c("test.named"), c)]

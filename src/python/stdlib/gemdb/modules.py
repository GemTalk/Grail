"""Deployed modules: which file a module name stands for, and changing it.

A module name stands for ONE module in the repository.  The import cache
is persistent and shared by every program you run, so the first file
imported as ``models`` is the ``models`` from then on.  Editing that file
is an edit: the next import rebuilds it in place, its classes keep their
identity, and the instances stored against them follow.  The same source
found at another path -- another checkout, another host -- is the same
module.

What Grail refuses, with an ``ImportError`` at the import, is a DIFFERENT
file with DIFFERENT source under a deployed name.  Without the refusal two
programs that each have a ``models.py`` would take turns rebuilding one set
of classes, and the objects one program stored would run the other's
methods.  The two ways forward are explicit::

    import gemdb.modules

    gemdb.modules.relocate("models")   # same module, it moved: then import it
    gemdb.modules.forget("models")     # a different module: un-deploy the old one

See docs/Persistent_Modules_and_Classes.md, D10.
"""

# Module-body imports only -- see the import comment in gemdb/__init__.py:
# a function-level import would re-bind this committed module's dict on
# every call and dirty the session.
import gemdb as _gemdb
import gemstone as _gemstone

_CLEAN = ("forget() scans the repository for instances of the module's classes, "
          "and a scan discards uncommitted work; this session has changes. "
          "gemdb.commit() to keep them or gemdb.abort() to discard them first")


def deployed():
    """Every module your namespaces hold, as it was last built, one dict each.

    ``app`` is the namespace (``None`` for the default one), ``name`` the
    module name, ``path`` the file it was built from, ``fingerprint`` that
    file's source hash, ``source`` the source it was built from -- with line
    endings made line feeds, as the parser reads it -- ``dirty`` whether it
    has been changed in the repository since, ``builtin`` whether it ships
    with Grail, and ``edits`` what was changed in the repository since,
    definition by definition (see ``changes()`` for their shape; an edit's
    ``new`` text is ``None`` when Grail could not say what it became).
    Sorted by app, then name.

    Compare ``source`` with the file to see whether the file has changed
    since: that is what the next import would rebuild.  A module built
    before Grail recorded sources is missing until it is next built.
    Writes nothing.
    """
    return [{"app": row[0] or None,
             "name": row[1],
             "path": row[2],
             "fingerprint": row[3],
             "source": row[4],
             "dirty": bool(row[5]),
             "builtin": bool(row[6]),
             "edits": _changes(row[7])}
            for row in _gemstone.repository.modules_deployed()]


def changes(name, app=None):
    """What importing deployed module ``name`` from its file now would change.

    One dict per definition that differs between the module as it was
    built and its file as it is, in the file's order with removals last:
    ``kind`` (``"added"``, ``"changed"`` or ``"removed"``), ``name`` (its
    path in the module: ``price``, ``Policy.renew``, ``RATE``, or
    ``statement 3`` for an unnamed statement), and the ``old`` and ``new``
    text (``None`` for the side that does not have it).  An empty list
    means the file is what was deployed.  ``app`` is the namespace
    (``None`` for the default one).  Returns ``None`` when nothing named
    ``name`` is deployed there.  Reads the file; writes nothing.
    """
    rows = _gemstone.repository.modules_changes(str(name), str(app or ""))
    return None if rows is None else _changes(rows)


def _changes(rows):
    return [{"kind": row[0], "name": row[1], "old": row[2], "new": row[3]}
            for row in rows]


def relocate(name):
    """Say that deployed module ``name`` moved to another file, unchanged in identity.

    Lifts the refusal for the next ``import`` of ``name`` in this session,
    which rebuilds it in place from the file it now finds: its classes
    keep their identity and every stored instance keeps working.  Commit
    afterwards to record the new location, as for any import.  Writes
    nothing itself.  Raises ``ValueError`` if nothing is deployed under
    ``name``.
    """
    _gemstone.repository.modules_relocate(str(name))


def forget(name):
    """Un-deploy module ``name`` and its submodules, so the next import builds afresh.

    For a DIFFERENT module that shares a deployed name.  REFUSES, with
    ``ValueError``, while any instance of the forgotten modules' classes
    (or of their subclasses) exists in the repository, and says how many:
    forgetting would leave those objects on classes nothing can name.  The
    count is what the repository HOLDS, so an object you unlinked is still
    counted until ``gemdb.admin.garbage_collect()`` collects it.

    Scans the repository, so it refuses (``gemdb.PendingChangesError``)
    while the session has uncommitted changes, and commits itself.
    Returns ``{"modules", "classes"}``.
    """
    if _gemdb.needs_commit():
        raise _gemdb.PendingChangesError(_CLEAN)
    r = _gemstone.repository.modules_forget(str(name))
    _gemdb.commit()
    return {"modules": r[0], "classes": r[1]}

"""A package that exists only to have data files sitting next to it.

Driven by tests/python/importlib_resources_api.py (and PythonTests>>
ImportlibResourcesTestCase).  Nothing here is imported for its code -- the
point is the SIBLING FILES: hello.txt, payload.bin and sub/nested.txt are what
``importlib.resources.files()`` has to find.
"""

MARKER = 'pkg_resource_fixture'


def files_of_the_caller():
    """``files()`` with no anchor, called from inside this package: the
    anchor is the calling module, found from its frame's ``__name__``."""
    from importlib.resources import files
    return files()

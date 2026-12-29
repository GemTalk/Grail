# Fixture for CPythonHarnessTestCase>>testRequiresResourceDecoratorSkips.
#
# CPython's @support.requires_resource(res) skips a test unless the named
# resource is enabled via regrtest's -u option; a default ``python -m test''
# run enables none of the expensive resources (cpu, network, ...), so the
# decorated test is SKIPPED.  Grail has no -u mechanism and drops this
# decorator, so FunctionDefAst recognises it and, for a resource Grail does
# not enable, ClassDefAst emits a self.skipTest(...) body in place of the
# real one -- matching CPython's run without -u.  This regresses both the
# bare-name (@requires_resource) and the attribute
# (@support.requires_resource) decorator shapes, confirms an UNdecorated
# test in the same class still runs, and that a test for a resource Grail
# DOES enable (network) runs its real body under its other decorators.
#
# Real importlib module (not an eval: snippet): unittest discovery + skip
# accounting need genuine module scope, and a class instantiates only there.

import unittest


def requires_resource(resource):
    def deco(f):
        return f
    return deco


class _Support:
    def requires_resource(self, resource):
        def deco(f):
            return f
        return deco


support = _Support()


class ResourceFixture(unittest.TestCase):
    # Bare-name form: @requires_resource('cpu')
    @requires_resource('cpu')
    def test_name_form(self):
        self.fail("should have been skipped (name form)")

    # Attribute form: @support.requires_resource('cpu')
    @support.requires_resource('cpu')
    def test_attr_form(self):
        self.fail("should have been skipped (attr form)")

    # Undecorated: still runs normally.
    def test_plain(self):
        self.assertEqual(1 + 1, 2)

    # A resource the run enables (``network``, FunctionDefAst class >>
    # enabledTestResources): the real body runs...
    @support.requires_resource('network')
    def test_enabled_resource(self):
        self.assertEqual(2 * 3, 6)

    # ...and the method's other decorators still apply to it.
    @support.requires_resource('network')
    @unittest.skip('a decorator stacked under an enabled resource applies')
    def test_enabled_resource_keeps_its_skip(self):
        self.fail("should have been skipped by its own @unittest.skip")

    # Two resources, one of them off: skipped, whichever comes first.
    @support.requires_resource('network')
    @support.requires_resource('cpu')
    def test_enabled_then_disabled(self):
        self.fail("should have been skipped for cpu")

    @support.requires_resource('cpu')
    @support.requires_resource('network')
    def test_disabled_then_enabled(self):
        self.fail("should have been skipped for cpu")


def _run():
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(ResourceFixture)
    result = unittest.TestResult()
    suite.run(result)
    return (result.testsRun,
            len(result.failures),
            len(result.errors),
            len(result.skipped))


RESULT = _run()

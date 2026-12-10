"""Helper for module_pep695_classes_ir.py: a PEP 695 class at the TOP of a
module body whose body raises at import, walked to the importer."""


def helper():
    raise KeyError('helper')  # @top_helper_raise


@staticmethod  # @top_deco
class TopRaises[T]:  # @top_class
    x = 1
    helper()  # @top_body_call

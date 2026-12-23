"""Nell's modelling scripts, borrowed for Jo without touching them.

Jo's folder comes first on the path, so when a borrowed script asks for `head` or
`body` it gets Jo's. Each borrowed script is a copy in memory of its own: Jo's
numbers can be put into it and Nell's builds never know."""
import importlib.util
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
NELL = os.path.join(os.path.dirname(HERE), "nell")


def paths():
    """Jo's own scripts first, then Nell's shared clay, cloth and camera."""
    for folder in (NELL, HERE):
        if folder in sys.path:
            sys.path.remove(folder)
        sys.path.insert(0, folder)


def borrow(name):
    """One of Nell's scripts, as a module of Jo's own."""
    spec = importlib.util.spec_from_file_location("borrowed_" + name, os.path.join(NELL, name + ".py"))
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module

# Grail

Run [Python](https://docs.python.org/3/reference/index.html) on the GemStone/S 64 Bit.

## Installation

### Git Checkout

Checkout this [GitHub project](git@github.com:GemTalk/Grail.git) to `$HOME/code/GemStone/Grail` (or to some other place and be prepared to edit things to match your path).

### GemStone/S

Grail requires **GemStone/S 64 Bit 4.0** (build 2026-07-29 or later). Support for 3.7.x was removed; the install scripts refuse a 3.x product.

[GemStone/S](https://gemtalksystems.com/products/gs64/) can be most easily run using the [GemStone Smalltalk IDE](https://marketplace.visualstudio.com/items?itemName=GemTalkSystems.gemstone-ide) (a Visual Studio Code Extension).

Copy the provided `scripts/topazini` to `~/.topazini` and edit `gs64stone` to show the name of your database if different. Copy the provided `scripts/setenv` to `.setenv` and edit the path to point to your GemStone install. Then open a terminal in this directory and run `./install.sh`. If it finishes without errors then you may proceed to the next step.

`install.sh` is the per-user install, and it is all you need: the first time it runs against an extent it detects that the extent-global base is missing and runs `./install_base.sh` (a SystemUser step: Unicode comparison mode plus a marker) for you. Run `./install_base.sh` yourself only if you want to prepare a stone before its per-user login accounts exist.

## Tests

To run the test suite, run `./scripts/run_tests.sh`.

## Running Python Code in Grail

### Hello World
Our first task is a "Hello World!" program (`src/python/hello.py`). From a command line execute:

```
./grail src/python/hello.py
```

### REPL

A REPL (read-eval-print loop) is a convenient way to experiment with a programming language. To run the Grail REPL, execute:

```
./grail
```

To exit the REPL, enter `exit()` or `quit()`. If you get an error and end up with a `topaz 1>` prompt, then enter `exit` to exit.

## GemStone Interoperability

Python code can work with existing GemStone data and operations through the built-in `gemstone` module:

```python
import gemstone

gemstone["greeting"] = "Hello, Grail!"   # named globals (UserGlobals / symbol list)
gemstone.system.commit()                 # transaction control via the System class
symbol_dictionaries = gemstone.mySymbolList   # the session's SymbolDictionary instances
```

See [The gemstone Module](docs/Gemstone_Module.md) for the full API.

## Embedded CPython (Two-Object-Space)

Grail includes an optional embedded CPython integration that loads `libpython` as a dynamic library
via GemStone's CCallout/CLibrary FFI. This provides a "two-object-space" bridge where Python objects
live in CPython's heap and are manipulated through `CPythonLibrary` and `CPythonObject` wrappers.

This is separate from the main Grail approach (single object space with native Smalltalk types) and
from the CPythonShim (which loads C extension modules). If `python3` is available at install time,
`install.sh` will auto-detect and configure the library path.

**Note:** Both `CPythonLibrary` (embedded) and `CPythonShim` (extension shim) export CPython C API
symbols. Only one may be used per Gem session; a runtime guard prevents loading both.

## Other documentation

* [Programs](docs/Programs.md) that we could use to test our work.
* [Development](docs/Development.md) process and notes.
* [Performance vs CPython](docs/Performance_vs_CPython.md): measured, with the harness in [benchmarks/](benchmarks/README.md).

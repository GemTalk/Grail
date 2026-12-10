# Grail vs CPython: measured performance

Measured on 2026-12-09 with `benchmarks/run_benchmarks.py`
([benchmarks/README.md](../benchmarks/README.md) says how). Every ratio
here is Grail's time divided by CPython 3.14's for the same source on the
same machine, so higher is slower and 1.0 is parity.

## Headline

On Linux x86_64 with native code on (the configuration Grail ships for),
Grail runs pyperformance's interpreter-bound benchmarks **about 100× slower
than CPython**: a geometric mean of **103×** over 42 benchmarks.

The spread matters more than the mean:

| kind of code | ratio | examples |
| --- | --- | --- |
| float and list arithmetic in locals | 10–26× | spectral_norm 10, nbody 12, fannkuch 22, scimark_sor 26 |
| ordinary object-oriented code | 40–200× | chaos 43, float 55, raytrace 95, richards 161, go 139 |
| generators, coroutines, method calls in inner loops | 250–700× | deltablue 350, coroutines 389, generators 714 |
| a handful of pathological paths | 1,000× and up | typing_runtime_protocols 1,710, base64 1,000–10,000 |

Startup is 143 ms against CPython's 11 ms.

The cost is concentrated in a few operations, which are listed below. They
don't spread evenly across the language. Code that stays in locals,
arithmetic and lists is within 5–26× of CPython; what separates the
benchmarks is how often they hit those operations.

## Where the time goes

`benchmarks/micro/bm_micro.py` times single operations. These are the
outliers, from pitcairn (native code on). For a reference point: a local
add costs 6× CPython, a list index 7×, an attribute load inside a function
9×, and a plain function call 36×.

| operation | CPython | Grail | ratio | notes |
| --- | --- | --- | --- | --- |
| `o.m(1)`, a call on any receiver but `self` | 22 ns | 7.9 µs | **356×** | `self.m(1)` in a method is 0.16 µs (Mac); it's the read of `o.m` that costs (#1439) |
| `s.append(1)`, `s.upper()`: builtin methods | 24–33 ns | 6.6–11 µs | **270–335×** | the same path as `o.m(1)`; the append row is an append and a pop |
| `super().m()` | 65 ns | 32 µs | 499× | |
| `o.x = v`, outside `o`'s own methods | 8 ns | 3.5 µs | **435×** | `self.x = v` in a method is cheap |
| `getattr(o, 'missing', None)` | 29 ns | 14.6 µs | 502× | |
| raise and catch | 86 ns | 194 µs | **2,258×** | |
| `with` a user context manager | 89 ns | 22 µs | 245× | |
| `next(gen)` | 41 ns | 6.2 µs | 151× | |
| `f(a=1, b=2)`, keyword call | 34 ns | 4.1 µs | 123× | positional is 0.7 µs |
| `Counter[k] += 1` | 87 ns | 37 µs | 421× | a plain `dict[k] += 1` is ~1.3 µs (Mac); a missing key costs ~235 µs (Mac) |
| `bytes([65])` | 38 ns | 67 µs | **1,776×** | |
| `C()`, a new instance with `__init__` | 76 ns | 5.6 µs | 74× | |

Most benchmarks above 100× are made of these operations. barnes_hut (115×)
is almost all `p.velocity.x += …` stores and small object creation.
bpe_tokeniser (135×) spends its time in `Counter` increments and
`bytes([b])`. deltablue, richards and go call methods on objects other
than `self` in their inner loops. generators and coroutines pay for
`next()` and `send()`.

**The biggest single lever is #1439.** Every call written `o.m(…)`, on a
user object or a builtin, reads `o.m` as a bound method first. That read
costs about 5 µs, and it's paid on every call. On the Mac, calling a method
already bound to a variable costs 0.65 µs, and a self-send 0.16 µs.

## Library-bound benchmarks

Where CPython runs a C module, the comparison is between libraries, not
interpreters, so these are kept out of the mean above:

| benchmark | ratio | why |
| --- | --- | --- |
| pidigits | 2.2× | long-integer arithmetic is GemStone's `LargeInteger`, in C |
| json_dumps / json_loads | 9× / 29× | Grail's `json` is its own module, written in Smalltalk; CPython's is `_json`, in C |
| regex_effbot / regex_v8 | 24× / 47× | CPython's `_sre`, through the shim |
| base64, base16 | 1,000–10,000× | Grail's `binascii` is a pure-Python port of the C module, so it runs a Python loop over every byte |
| decimal_factorial | fails | computes 100000! (about 456,000 digits). GemStone's `LargeInteger` stops at about 130,000 bits, and Grail raises `OverflowError: result exceeds Grail integer capacity` |

base32, ascii85 and base85 are pure Python in CPython too, so they count
as interpreter-bound, at 29–50×.

## Codegen and native code

Measured on pitcairn on a subset of ten pyperformance benchmarks plus the
micro set:

| configuration | ten benchmarks, geometric mean | micro, geometric mean |
| --- | --- | --- |
| IR codegen, native code (the default) | 60× | 57× |
| text codegen (`GRAIL_IR_CODEGEN=0`), native code | 79× | 59× |
| IR codegen, native code off | 138× | 118× |

* **The IR path is about 1.3× faster** than the text path overall: 1.5×
  on richards, nqueens and fannkuch.
* **One operation is slower under IR: a subscript with a `str` key.**
  `d['k']` and `d['k'] = v` take 0.94 µs under IR and 0.44 µs under text,
  on both machines. Integer keys and list indexes cost the same on both
  paths, and the subscript send is the same `__getitem__:` from both code
  generators. That points to how IR-compiled code represents the `str`
  literal.
* **Native code makes Grail about 2.3× faster:** from 1.9× (spectral_norm)
  to 2.7× (fannkuch), and 2.0× on single operations. It is measured on
  pitcairn by pointing `GEMSTONE_EXE_CONF` at a file holding
  `GEM_NATIVE_CODE_ENABLED = 0;`. A Mac can't enable native code at all
  (`GEM_NATIVE_CODE_ENABLED` is 0 on Darwin arm64), so its numbers are the
  interpreter's. On the Mac used here (Apple M5 Pro) the interpreter-bound
  geometric mean is 169×, against 103× on pitcairn. Use Mac numbers to
  track change on that machine, not as Grail's standing.

## The machines

| | pitcairn | Mac |
| --- | --- | --- |
| CPU | AMD Ryzen 9 5900X, 4 vCPUs | Apple M5 Pro, 18 cores |
| OS | Linux 5.15 x86_64 | macOS 27.2 arm64 |
| CPython | 3.14.11 | 3.14.10 |
| GemStone | 4.0.0.a10, `GemNativeCodeEnabled` 2 | 4.0.0.a8, `GemNativeCodeEnabled` 0 |
| Grail | `7b5140818` (main) | `49a498957` (main + this harness) |
| load average | 1.0 throughout (the benchmark itself) | 5.1 at start, 1.5 at end |

## Full results: pitcairn

| | |
| --- | --- |
| machine | AMD Ryzen 9 5900X 12-Core Processor, 4 CPUs (Linux-5.15.0-202-generic-x86_64-with-glibc2.35) |
| benchmarks commit | (a copy outside git) |
| CPython | 3.14.11 |
| Grail | Grail 0.1.0 (GemStone/S 4.0.0.a10), commit `7b5140818` |
| GemNativeCodeEnabled | 2 |
| load average | 0.99 at start, 1.00 at end |

Times are the median per iteration. **x** is the Grail time divided by the
CPython time: 1.0 is parity, higher is slower. *first x* is the same ratio
for the first call alone, before anything is warm. *spread* is
(max-min)/median over the samples; 0% means one sample (see benchmarks/README.md).

### Startup (`-c pass`, median of 10)

| CPython | Grail |
| --- | --- |
| 11.2 ms | 143 ms |

### Interpreter-bound benchmarks (pyperformance)

| benchmark | CPython | spread | Grail | x | first x | spread |
| --- | --- | --- | --- | --- | --- | --- |
| quadtree_nbody | 783 ms | 5% | 89.9 s | 114.8 | 113.3 | 0% |
| base32_small | 7.5 ms | 3% | 225 ms | 30.0 | 31.6 | 23% |
| base32_large | 383 ms | 2% | 11.1 s | 29.0 | 29.5 | 2% |
| ascii85_small | 16.4 ms | 3% | 731 ms | 44.5 | 40.9 | 5% |
| ascii85_large | 836 ms | 1% | 32.2 s | 38.5 | 37.9 | 1% |
| base85_small | 5.78 ms | 1% | 292 ms | 50.5 | 46.3 | 6% |
| base85_large | 306 ms | 4% | 13.8 s | 45.2 | 45.1 | 0% |
| bpe_tokeniser | 3.83 s | 3% | 518 s | 135.4 | 146.0 | 0% |
| btree | 1.55 s | 3% | 92.8 s | 59.7 | 61.4 | 0% |
| chaos | 52 ms | 5% | 2.24 s | 43.1 | 46.7 | 7% |
| comprehensions | 14 us | 1% | 2.95 ms | 211.0 | 18.3 | 20% |
| coroutines | 21.1 ms | 2% | 8.2 s | 388.5 | 394.2 | 3% |
| deepcopy | 238 us | 1% | 59.5 ms | 250.2 | 3313.8 | 85% |
| deepcopy_reduce | 2.57 us | 3% | 516 us | 200.9 | 123.6 | 9% |
| deepcopy_memo | 26.5 us | 1% | 2.6 ms | 98.0 | 74.1 | 41% |
| deltablue | 2.67 ms | 2% | 935 ms | 350.1 | 333.8 | 5% |
| fannkuch | 326 ms | 5% | 7.23 s | 22.2 | 21.2 | 3% |
| float | 55 ms | 8% | 3.03 s | 55.2 | 49.7 | 4% |
| generators | 25.2 ms | 4% | 18 s | 713.6 | 742.7 | 2% |
| go | 101 ms | 3% | 14 s | 138.6 | 139.4 | 5% |
| hexiom | 4.89 ms | 4% | 812 ms | 166.1 | 155.8 | 4% |
| logging_format | 5.66 us | 2% | 1.44 ms | 253.7 | 1478.8 | 10% |
| logging_silent | 83.5 ns | 3% | 18.2 us | 218.4 | 41.0 | 5% |
| logging_simple | 5.12 us | 3% | 1.48 ms | 288.1 | 156.1 | 2% |
| meteor_contest | 85.5 ms | 4% | 5.81 s | 68.0 | 67.8 | 5% |
| nbody | 85.6 ms | 7% | 1.03 s | 12.0 | 11.9 | 5% |
| nqueens | 72.4 ms | 2% | 9.62 s | 132.8 | 120.6 | 8% |
| pickle_pure_python | 284 us | 2% | 49.8 ms | 175.5 | 181.0 | 4% |
| unpickle_pure_python | 194 us | 1% | 21.1 ms | 108.5 | 111.4 | 1% |
| pprint_safe_repr | 658 ms | 1% | 81 s | 123.0 | 127.2 | 0% |
| pprint_pformat | 1.32 s | 3% | 271 s | 205.6 | 219.2 | 0% |
| pyflate | 367 ms | 4% | 30.6 s | 83.2 | 78.5 | 0% |
| raytrace | 237 ms | 4% | 22.5 s | 95.2 | 93.1 | 2% |
| richards | 37.8 ms | 10% | 6.1 s | 161.2 | 151.2 | 5% |
| richards_super | 40.6 ms | 6% | 7.91 s | 194.6 | 176.4 | 5% |
| scimark_fft | 257 ms | 11% | 14 s | 54.3 | 58.9 | 0% |
| scimark_lu | 80.1 ms | 4% | 7.45 s | 93.0 | 94.2 | 1% |
| scimark_monte_carlo | 54.8 ms | 3% | 5.53 s | 100.9 | 103.7 | 5% |
| scimark_sor | 95.7 ms | 3% | 2.53 s | 26.4 | 26.5 | 4% |
| scimark_sparse_mat_mult | 3.34 ms | 8% | 614 ms | 183.8 | 190.5 | 10% |
| spectral_norm | 82.8 ms | 4% | 835 ms | 10.1 | 10.2 | 6% |
| typing_runtime_protocols | 137 us | 5% | 235 ms | 1710.0 | 6711.5 | 22% |

**Grail, geometric mean over 42: 103.0x CPython.**

### Library-bound benchmarks (pyperformance; C under CPython)

| benchmark | CPython | spread | Grail | x | first x | spread |
| --- | --- | --- | --- | --- | --- | --- |
| base64_small | 227 us | 2% | 754 ms | 3327.9 | 3298.0 | 13% |
| base64_large | 3.67 ms | 2% | 37.7 s | 10269.2 | 10294.9 | 2% |
| urlsafe_base64_small | 384 us | 3% | 717 ms | 1864.8 | 1754.4 | 3% |
| base16_small | 325 us | 1% | 349 ms | 1075.6 | 982.2 | 20% |
| base16_large | 7.09 ms | 2% | 18.3 s | 2576.3 | 2539.4 | 1% |
| decimal_factorial | 225 ms | 1% | **fails** |  |  |  |
| json_dumps | 9.05 ms | 0% | 82.4 ms | 9.1 | 8.8 | 5% |
| json_loads | 22.7 us | 1% | 660 us | 29.1 | 26.5 | 2% |
| pidigits | 168 ms | 0% | 375 ms | 2.2 | 2.1 | 16% |
| regex_effbot | 2.65 ms | 5% | 63.8 ms | 24.1 | 22.1 | 8% |
| regex_v8 | 20.5 ms | 5% | 957 ms | 46.6 | 187.2 | 69% |

**Grail, geometric mean over 10: 202.8x CPython.**

### Single operations (benchmarks/micro)

| benchmark | CPython | spread | Grail | x | spread |
| --- | --- | --- | --- | --- | --- |
| op_loop | 10.8 ns | 3% | 125 ns | 11.6 | 2% |
| op_local_add | 9.09 ns | 17% | 51 ns | 5.6 | 1% |
| op_int_iadd | 15.5 ns | 4% | 88.5 ns | 5.7 | 0% |
| op_float_mul | 13.5 ns | 9% | 60.5 ns | 4.5 | 1% |
| op_global_read | 6.05 ns | 12% | 99.1 ns | 16.4 | 26% |
| op_builtin_len | 14.2 ns | 8% | 359 ns | 25.2 | 1% |
| op_call_function | 19.7 ns | 7% | 713 ns | 36.2 | 3% |
| op_call_kwargs | 33.6 ns | 3% | 4.14 us | 123.1 | 0% |
| op_call_closure | 33.6 ns | 3% | 508 ns | 15.1 | 14% |
| op_call_method | 22.3 ns | 15% | 7.94 us | 356.2 | 2% |
| op_call_super | 64.8 ns | 3% | 32.3 us | 498.8 | 3% |
| op_attr_load | 6.71 ns | 1% | 63.2 ns | 9.4 | 14% |
| op_attr_store | 8.1 ns | 1% | 3.53 us | 435.1 | 1% |
| op_getattr_missing | 29.1 ns | 4% | 14.6 us | 502.3 | 8% |
| op_isinstance | 16 ns | 3% | 448 ns | 28.1 | 1% |
| op_instance_truth | 38.2 ns | 2% | 314 ns | 8.2 | 21% |
| op_new_instance | 76.2 ns | 0% | 5.6 us | 73.5 | 1% |
| op_list_index | 7.29 ns | 12% | 50.5 ns | 6.9 | 0% |
| op_list_append_pop | 32.5 ns | 3% | 10.9 us | 334.9 | 7% |
| op_dict_get | 12.1 ns | 5% | 1.01 us | 83.1 | 14% |
| op_dict_set | 14.3 ns | 9% | 1.12 us | 78.1 | 0% |
| op_dict_subclass_get | 14.1 ns | 14% | 1.08 us | 76.8 | 3% |
| op_counter_incr | 87.2 ns | 3% | 36.7 us | 420.5 | 6% |
| op_tuple_eq | 18.6 ns | 3% | 949 ns | 50.9 | 21% |
| op_bytes_of_list | 37.7 ns | 1% | 66.9 us | 1775.9 | 6% |
| op_str_concat | 30.2 ns | 7% | 88 ns | 2.9 | 2% |
| op_str_method | 24.3 ns | 2% | 6.58 us | 270.7 | 5% |
| op_fstring | 80.6 ns | 0% | 2.65 us | 32.9 | 4% |
| op_tuple_swap | 4.68 ns | 17% | 285 ns | 60.9 | 1% |
| op_generator_next | 41.1 ns | 4% | 6.22 us | 151.3 | 1% |
| op_try_no_raise | 17.1 ns | 1% | 241 ns | 14.1 | 15% |
| op_raise_catch | 86 ns | 2% | 194 us | 2257.5 | 4% |
| op_with | 89 ns | 3% | 21.8 us | 244.8 | 1% |
| op_listcomp_10 | 133 ns | 2% | 2.21 us | 16.6 | 16% |

**Grail, geometric mean over 34: 56.6x CPython.**

### Did not run

| benchmark | arm | error |
| --- | --- | --- |
| decimal_factorial | Grail | `OverflowError: result exceeds Grail integer capacity` |

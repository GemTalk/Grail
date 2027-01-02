! Run ONE vendored CPython regression-test module and print a single
! machine-readable GRAIL_RESULT line, then exit 0.  Driven per-module by
! scripts/run_cpython_suite.sh, one topaz session per module so that a
! SIGSEGV / HostCoreDump / hang in one module cannot take down the rest
! (the shell classifies a nonzero/timeout exit with no GRAIL_RESULT line
! as CRASH/TIMEOUT).
!
! Inputs (environment):
!   GRAIL_TEST_MODULE  dotted name of the module to score (e.g. test.test_math)
!   GRAIL_DIR          project root (defaults to the server cwd)
!
! Output (stdout): exactly one line, e.g.
!   GRAIL_RESULT|module=test.test_math|status=OK|tests=132|failures=0|errors=0|skipped=8|detail=
!
! and, for each test skipped, why (scripts/cpython_skip_reasons.py counts them):
!   GRAIL_SKIP|requires _testcapi
!
! status is one of: OK FAIL ERROR SKIP IMPORTERROR STERROR
! (CRASH / TIMEOUT are assigned by the shell driver, never printed here.)

iferr 1 stk
iferr 2 exit 1
login
run
| dir |
"Ask importlib for the checkout root instead of guessing one: grailDir honours
an explicit ``grailDir:'' and otherwise resolves lazily, preferring a candidate
that really holds src/python/stdlib.  Export the resolved value to GRAIL_DIR --
the Python half reads os.environ there -- only when it is unset or disagrees."
dir := importlib grailDir.
dir ifNotNil: [
  (System gemEnvironmentVariable: 'GRAIL_DIR') = dir ifFalse: [
    System gemEnvironmentVariable: 'GRAIL_DIR' put: dir]]
%
run
| modName out clean emit harnessMod mod res tests fails errs skips status |
modName := (System gemEnvironmentVariable: 'GRAIL_TEST_MODULE') ifNil: ['<unset>'].
out := GsFile stdout.
"Descriptors 0, 1 and 2 are this run's own, as they are a script's under
 ./grail (scripts/grail.tpz; os class >> ___isStandardDescriptor___:).  Without
 this sys.__stdout__.fileno() raises, and test_shutil asks it at import.  Both
 channels are the log, so both go through the GsFile that the GRAIL_ lines
 use and stay in order with them."
SessionTemps current at: #'GrailConsole' put: (Array with: out with: #'utf8' with: 1).
SessionTemps current at: #'GrailConsoleErr' put: (Array with: out with: #'utf8' with: 2).

"The process runs this module alone, so its signals are the program's, as under
 ./grail: a test's alarm() and os.kill(os.getpid(), ...) reach its handlers."
PyProcessSignals ___start___: #().

"Strip the delimiter and control characters from a detail string so it
 cannot break the single-line GRAIL_RESULT format.  Also collapse any
 non-ASCII codepoint to a \u{HEX} escape and rebuild into a byte-format
 String via a WriteStream: a detail string can be Unicode16/32 (e.g. a
 ValueError repr-quoting a string with a codepoint above Latin-1, from
 test_int.py's ``int('\\u0200')``), and blitting THAT straight through
 ``nextPutAll:`` to this byte-oriented GsFile writes 2/4 raw bytes per
 character (mostly 0x00) instead of transcoding -- corrupting the log
 with embedded NULs that make a stock (non -a) ``grep`` treat the whole
 file as binary, so the harness script's ``grep -m1 '^GRAIL_RESULT|'``
 finds nothing and misreports a clean run as CRASH."
clean := [:s | | str lf cr tab ws cp |
  str := s isNil
    ifTrue: ['']
    ifFalse: [(s isKindOf: CharacterCollection) ifTrue: [s] ifFalse: [s printString]].
  "Strip the project root, so a detail that quotes a FILE PATH does not bake
   this checkout's location into the committed scoreboard.  An ImportError
   naming the module it could not read does exactly that, and the row then
   differs on every machine and against CI -- which is the one thing the
   committed board must not do, since it is the baseline
   check_cpython_regressions.sh diffs against.  Replaced with the relative
   path, which is what a reader wants anyway."
  [ | dir idx |
    dir := System gemEnvironmentVariable: 'GRAIL_DIR'.
    (dir isNil or: [dir isEmpty]) ifFalse: [
      (dir endsWith: '/') ifFalse: [dir := dir , '/'].
      [(idx := str indexOfSubCollection: dir) > 0] whileTrue: [
        str := (str copyFrom: 1 to: idx - 1) ,
               (str copyFrom: idx + dir size to: str size)]]
  ] on: AbstractException do: [:ex | ex return: nil].
  "Cap length -- some Smalltalk errors embed a whole dict printString."
  str size > 240 ifTrue: [str := (str copyFrom: 1 to: 240) , ' ...'].
  lf := Character lf. cr := Character cr. tab := Character tab.
  ws := WriteStream on: String new.
  str do: [:c |
    ((c == $|) or: [(c == lf) or: [(c == cr) or: [c == tab]]])
      ifTrue: [ws nextPut: $ ]
      ifFalse: [
        cp := c codePoint.
        (cp between: 32 and: 126)
          ifTrue: [ws nextPut: c]
          ifFalse: [ | hexWs hex |
            hexWs := WriteStream on: String new.
            cp printOn: hexWs base: 16.
            "printOn:base: emits a '16r' radix prefix -- strip it, keep just the digits."
            hex := hexWs contents.
            ws nextPutAll: '\u{'; nextPutAll: (hex copyFrom: 4 to: hex size); nextPutAll: '}']]].
  ws contents].

"Emit the one result line (6 args -> valueWithArguments:)."
emit := [:st :tt :ff :ee :ss :dd |
  out
    nextPutAll: 'GRAIL_RESULT|module='; nextPutAll: modName;
    nextPutAll: '|status='; nextPutAll: st;
    nextPutAll: '|tests='; nextPutAll: tt printString;
    nextPutAll: '|failures='; nextPutAll: ff printString;
    nextPutAll: '|errors='; nextPutAll: ee printString;
    nextPutAll: '|skipped='; nextPutAll: ss printString;
    nextPutAll: '|detail='; nextPutAll: (clean value: dd);
    lf; flush].

"Layer 2: any catchable Smalltalk error escaping the harness itself ->
 STERROR (not a crash)."
[
  "Start the module as CPython's own runners do.  ``python -m test'' and
   ``python -m unittest'' put the working directory at sys.path[0], and so does
   Grail's launcher for -m.  Without it, sys.path held only $PYTHONPATH, a venv
   and the Grail user site, so on a machine with none of the three (every CI
   runner) it was EMPTY, and test_grammar's test_selectors, which reads
   sys.path[0], raised IndexError there and passed on a developer's machine."
  importlib @env1:___installCwdDir___.

  "Load the scoring helper (pulls the parent 'test' package + unittest)."
  harnessMod := importlib
    loadModuleFromPath: (importlib @env1:___moduleNameToPath___: 'test._grail_harness')
    name: 'test._grail_harness'.

  "Layer 1a: resolve + import the module under test, by its REAL dotted
   name (NOT __main__, so any `if __name__=='__main__': unittest.main()'
   tail does not fire and discovery works)."
  mod := [ | path |
      path := importlib @env1:___moduleNameToPath___: modName.
      path isNil
        ifTrue: [ Error signal: 'no file on search path for module ', modName ]
        ifFalse: [ importlib loadModuleFromPath: path name: modName ] ]
    on: AbstractException do: [:ex |
      "unittest.SkipTest raised at module scope (the CPython idiom for
       'this whole module needs an unavailable dependency', e.g.
       import_helper.import_module('_testcapi')) is a SKIP, not an
       import failure.  So is a subclass of it: support.requires(res) at
       module scope, for a resource the run does not enable, raises
       ResourceDenied."
      ([:cls | | c found |
          c := cls.
          found := false.
          [found not and: [c notNil]] whileTrue: [
            found := c name asString = 'SkipTest'.
            c := c superclass].
          found] value: ex class)
        ifTrue: [
          emit valueWithArguments: { 'SKIP'. 0. 0. 0. 0. (ex messageText ifNil: ['']) }.
          ExitClientError signal: 'module-skipped' status: 0 ].
      emit valueWithArguments: { 'IMPORTERROR'. 0. 0. 0. 0. (ex messageText ifNil: [ex class name]) }.
      ExitClientError signal: 'import-failed' status: 0 ].

  "Layer 1b: discover + run PER TEST, each under its own
   AbstractException rescue.  Running the whole suite in one Python
   call meant a single uncatchable Smalltalk escape (an MNU, an
   AlmostOutOfMemory in one memory-bomb test) classified the ENTIRE
   module STERROR with zero tests scored; per-test rescue counts that
   one test as an error and keeps scoring the rest."
  [ | cases n skipIds skipFile line |
    "Harness-level per-test skip list: tests whose failure mode is a
     HARD VM death (uncatchable OutOfMemory) that would void the whole
     module's scoring.  scripts/cpython_suite_skips.txt, counted in
     the skip column."
    skipIds := KeyValueDictionary new.
    skipFile := GsFile openReadOnServer:
      (System gemEnvironmentVariable: 'GRAIL_DIR'), '/scripts/cpython_suite_skips.txt'.
    skipFile ifNotNil: [
      [(line := skipFile nextLine) isNil] whileFalse: [
        | parts |
        (line isEmpty or: [(line at: 1) == $#]) ifFalse: [
          parts := line subStrings: $|.
          (parts size >= 2 and: [(parts at: 1) = modName]) ifTrue: [
            skipIds at: (parts at: 2)
              put: (parts size >= 3 ifTrue: [parts at: 3] ifFalse: [''])]]].
      skipFile close].
    "WHICH FLAVOUR OF STACK EXHAUSTION THIS SESSION HAS, recorded before any
     test runs.  Runaway Python recursion is only a catchable RecursionError if
     the VM signals AlmostOutOfStackError (2519, an Error); with the default
     AlmostOutOfStack (2502, an Admonition whose default action is to RESUME)
     the yellow zone is stepped over and the Red Zone kills the session -- which
     is how test.test_copy went ERROR -> CRASH in the nightly while passing
     locally.  Printing it makes that configuration readable in the .out instead
     of inferable only from the shape of a crash."
    out nextPutAll: 'GRAIL_STACK_FLAVOUR|';
        nextPutAll: (importlib @env0:___stackErrorFlavour___) printString;
        nextPutAll: '|enabled=';
        nextPutAll: ([AlmostOutOfStackError enabled printString]
            on: Error do: [:ex | ex return: 'unreadable']);
        lf; flush.
    "THE STACK BUDGET THIS SESSION GOT.  Both are startup-only and neither is a
     frame count: GEM_MAX_SMALLTALK_STACK_DEPTH is a BYTE budget expressed in
     nominal 128-byte activations, so the frames a program actually gets depend
     on how big its frames really are -- which is exactly the sort of thing that
     differs between arm64 and x86_64.  GEM_SMALLTALK_STACK_ERROR_PERCENT is the
     yellow-zone RESERVE that remains after the trip point, measured at ~343
     frames at the default 25 (docs/GemStone_Feature_Requests.md).  Printing
     both makes a platform comparison arithmetic instead of speculation."
    out nextPutAll: 'GRAIL_STACK_CONFIG|max=';
        nextPutAll: ([(System configurationAt: 'GEM_MAX_SMALLTALK_STACK_DEPTH') printString]
            on: Error do: [:ex | ex return: '?']);
        nextPutAll: '|errorPercent=';
        nextPutAll: ([(System configurationAt: 'GEM_SMALLTALK_STACK_ERROR_PERCENT') printString]
            on: Error do: [:ex | ex return: '?']);
        nextPutAll: '|depthHere='; nextPutAll: System stackDepth printString;
        lf; flush.
    cases := harnessMod @env1:cases: mod.
    n := cases @env1:__len__.
    "THE MODULE FIXTURE, run once -- after discovery, as CPython's loader also
     runs before any fixture, and before the first test.  One topaz session
     scores exactly one module, so once here is once per module.
     Rescued rather than allowed to escape: a setUpModule Grail cannot satisfy
     must cost the module its fixture, not its entire score."
    [ | setupErr |
      setupErr := BaseException @env1:___recursionGuard___: [
        harnessMod @env1:setup_module: mod].
      (setupErr isNil or: [setupErr asString isEmpty]) ifFalse: [
        out nextPutAll: 'GRAIL_MODULE_FIXTURE|setUpModule: ';
          nextPutAll: (clean value: setupErr asString); lf; flush] ]
      on: AbstractException do: [:ex |
        out nextPutAll: 'GRAIL_MODULE_FIXTURE|ST: ';
          nextPutAll: (clean value: (ex messageText ifNil: [ex class name asString]));
          lf; flush].
    tests := 0. fails := 0. errs := 0. skips := 0.
    1 to: n do: [:i | | tc tcId skipId |
      tc := cases @env1:__getitem__: (i - 1).
      tcId := [tc @env1:id asString] on: AbstractException do: [:ex | ''].
      "id() is 'test.test_x.Class.test_m'; the skip file holds the
       trailing 'Class.test_m'."
      "Progress line per test -- with one topaz session per module, the
       last GRAIL_TEST line in the .out names the culprit when the VM
       dies mid-run (uncatchable OOM)."
      out nextPutAll: 'GRAIL_TEST|'; nextPutAll: tcId; lf; flush.
      "Reset the per-test tally so the report below is attributable to THIS test
       rather than to the module so far."
      SessionTemps current at: #'GrailStackOverflowCount' put: 0;
        at: #'GrailStackOverflowConverted' put: 0;
        at: #'GrailStackOverflowDeepest' put: 0.
      skipId := skipIds keys detect: [:sid | tcId endsWith: sid] ifNone: [nil].
      skipId notNil ifTrue: [
        tests := tests + 1.
        skips := skips + 1.
        "The [grail] marks a skip this list asked for, not the test itself."
        out nextPutAll: 'GRAIL_SKIP|[grail] ';
          nextPutAll: (clean value: (skipIds at: skipId)); lf; flush ]
      ifFalse: [
      [ | r detail reasons |
        "___recursionGuard___ turns runaway Python recursion INSIDE the test into
         a catchable RecursionError, as CPython's own limit does, instead of an
         AlmostOutOfStack notification that escapes into Smalltalk.  Without it
         the rescue below scored such a test 'ST: ...', and a test that DRIVES the
         recursion limit deliberately (test_traceback's test_long_context_chain)
         could not get as far as its own ``except RecursionError''.  Module bodies
         have been guarded all along, in importlib; this is the other
         Smalltalk -> Python entry point the suite uses."
        r := BaseException @env1:___recursionGuard___: [harnessMod @env1:run_one: tc].
        tests := tests + 1.
        fails := fails + (r @env1:__getitem__: 0).
        errs := errs + (r @env1:__getitem__: 1).
        skips := skips + (r @env1:__getitem__: 2).
        detail := [(r @env1:__getitem__: 3) asString] on: AbstractException do: [:dx | ''].
        detail isEmpty ifFalse: [
          out nextPutAll: 'GRAIL_DETAIL|'; nextPutAll: (clean value: detail); lf; flush].
        "Why it was skipped, one line per skip counted above."
        reasons := harnessMod @env1:skip_reasons.
        1 to: reasons @env1:__len__ do: [:k |
          out nextPutAll: 'GRAIL_SKIP|';
            nextPutAll: (clean value: (reasons @env1:__getitem__: k - 1) asString); lf; flush].
        "Only when this test actually exhausted the stack, so the .out stays
         readable.  enter > converted is the signal worth having: a conversion
         that started and did not finish means the yellow-zone reserve ran out
         while the handler was building the RecursionError."
        (SessionTemps current at: #'GrailStackOverflowCount' otherwise: 0) > 0 ifTrue: [
          out nextPutAll: 'GRAIL_STACK_OVERFLOW|';
            nextPutAll: (BaseException @env0:___stackOverflowReport___); lf; flush].
      ] on: AbstractException do: [:ex |
        (ex isKindOf: ExitClientError) ifTrue: [ex pass].
        out nextPutAll: 'GRAIL_DETAIL|ST: ';
          nextPutAll: (clean value: (ex messageText ifNil: [ex class name asString])); lf; flush.
        tests := tests + 1.
        errs := errs + 1 ]].
    ].
    "tearDownModule + the module cleanups, once, after the last test."
    [harnessMod @env1:teardown_module: mod]
      on: AbstractException do: [:ex |
        out nextPutAll: 'GRAIL_MODULE_FIXTURE|ST: tearDownModule: ';
          nextPutAll: (clean value: (ex messageText ifNil: [ex class name asString]));
          lf; flush].
  ] value.

  status := (errs > 0)
    ifTrue: ['ERROR']
    ifFalse: [(fails > 0)
      ifTrue: ['FAIL']
      ifFalse: [((tests = 0) or: [tests = skips])
        ifTrue: ['SKIP']
        ifFalse: ['OK']]].

  emit valueWithArguments: { status. tests. fails. errs. skips. '' }.
  ExitClientError signal: 'done' status: 0.
] on: AbstractException do: [:ex |
  (ex isKindOf: ExitClientError) ifTrue: [ex pass].
  emit valueWithArguments: { 'STERROR'. 0. 0. 0. 0. (ex messageText ifNil: [ex class name]) }.
  ExitClientError signal: 'st-error' status: 0].
%
logout
! Reachable only if the run aborted before its clean ExitClientError
! (e.g. a topaz-level error) -- fail loudly so the shell sees CRASH.
exit 1

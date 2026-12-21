! file scripts/deployFrameworks.gs
!
! Deploy the heavy framework closures (docs/Persistent_Modules_and_Classes.md
! par.4.1 deploy action): ONE session cold-imports them with canonical modules
! enabled and commits, so every later flag-on session -- notably the parallel
! test shards -- warm-BINDS the committed module instances instead of
! re-parsing and re-compiling them (the profiled dominant cost of the suite:
! flask/werkzeug ~110s, re ~20s, twilio ~20s per run).
!
! IDEMPOTENT: an already-deployed module (source hash matching) warm-binds in
! milliseconds and the commit is a no-op, so running this before every test
! run costs seconds once the first deploy has happened.  A framework source
! edit changes the hash; the next run here rebuilds and re-commits it.
!
! The closure's stdlib modules STAY deployed, including the ones the SUnit
! suite resets and re-imports expecting re-execution -- dataclasses,
! threading, itertools and re.  This script used to un-register those four
! (and their submodules) after the commit, and committed code that uses them
! then had no registered instance to bind: a fresh session's first Flask
! request rebuilt them, wrote hundreds of objects and was left needing a
! commit (#2938).  A test that needs a fresh build un-registers the module in
! its OWN session instead (PythonTestCase >> ___unregisterDeployedModule___:,
! never committed), so the par.10.5 guard does not refuse its re-import.
iferr 1 where
iferr 2 output pop
iferr 3 where
iferr 4 exit 1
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
level 0
run
| out t0 names loaded |
out := GsFile stdout.
t0 := System _timeMs.
"gemdb is DELIBERATELY NOT in this list.  ./install.sh deploys it
(scripts/deployGemdb.gs) so that a fresh session's ``import gemdb'' leaves
nothing to commit, which gemdb's transaction() entry check depends on --
and deploying it here too would MASK a broken install: the suite would
supply the property itself and pass whether or not install.sh had.  The
frameworks below stay because nothing else deploys them."
names := #('flask' 'werkzeug.test' 'werkzeug.wrappers' 'werkzeug.routing'
           'werkzeug.datastructures' 'werkzeug.http' 'werkzeug.local'
           'werkzeug.utils' 'werkzeug.wsgi' 'werkzeug.urls'
           'werkzeug.exceptions' 'jinja2' 'twilio'
           "The closure imports these four, so a fresh deploy registers them
           anyway, and so does ./install.sh.  They are named so a database
           this script un-registered them in (before #2938) gets them back
           without an install: the flask bind reaches them through its
           committed code, which does not register them."
           'dataclasses' 'threading' 'itertools' 're').
loaded := 0.
names do: [:nm | | path |
  path := importlib @env1:___moduleNameToPath___: nm.
  path isNil
    ifTrue: [out nextPutAll: 'deploy: skipped (no path): ' , nm; cr]
    ifFalse: [
      "BUILT ONCE.  A name an earlier one's closure already imported this
      session is skipped: it is registered, hashed and recorded already, and
      a second loadModuleFromPath: would re-execute it into a NEW instance
      (nothing is committed yet, so there is no committed one to rebuild
      into).  Whatever the first build handed out keeps the first instance
      alive -- measured: a BoundMethod captured from werkzeug.local held it,
      so after the commit werkzeug.http/.local/.wsgi/.exceptions/.utils each
      had two committed instances, and calls through the capture ran
      against globals the registry no longer named."
      (importlib @env1:lookupModule: nm) isNil
        ifTrue: [importlib loadModuleFromPath: path name: nm].
      loaded := loaded + 1]].
System commitTransaction
  ifFalse: [^ self error: 'deploy commit failed (conflict?) -- abort and retry'].
out nextPutAll: 'deployFrameworks: '; print: loaded;
  nextPutAll: ' modules bound/built + committed in ';
  print: (System _timeMs - t0); nextPutAll: ' ms'; cr.
%
logout
exit 0

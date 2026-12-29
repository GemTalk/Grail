! Prove WHICH codegen arm a run really used.
!
! The IR and text arms of the suite score identically when the flag does not
! take effect -- an IR arm that silently fell back to text, or a text arm that
! compiled through IR, is just another green run -- so neither result means
! anything without this.  Build one module and read the seam's own counters.
! ci.yml's test-main runs it after each leg's shards: the ir arm
! (GRAIL_IR_CODEGEN empty, the default since #1087) must answer IRFLAG|true
! with IRCOMPILED > 0, the text arm (GRAIL_IR_CODEGEN=0) IRFLAG|false with
! IRCOMPILED = 0.
!
! THE MODULE IS WRITTEN HERE, NOT IMPORTED FROM THE STDLIB.  Importing a stdlib
! module builds nothing when the install has already deployed it, and which
! modules an install deploys grows with the stdlib: this probe imported
! textwrap until CPython's logging, deployed at install, brought in traceback
! and with it textwrap, and the ir arm then read IRCOMPILED|0 although every
! shard had compiled through IR.  A module of its own, written to the
! checkout's scratch directory and loaded by path, is built in this session
! whatever the install deployed.  Its method calls a function of its module, so
! the read IR builds for that (#3538) is in the count too.
!
! STRICT MODE (P1.4).  The IR arm runs with GRAIL_IR_STRICT=1, under which a
! fallback to text RAISES instead of compiling silently -- so the same
! vacuity applies: a strict arm whose flag did not take is just another green
! run.  The ir arm must answer IRSTRICT|true and IRFALLBACKS / IRINVARIANTS 0
! for the module below; the text arm IRSTRICT|false, because strict mode means
! nothing where nothing is built through IR.  The SHARDS' own zero-fallback
! check is run_tests.sh's (the GRAIL_SHARD_IR lines), since each shard is a
! session of its own and this probe cannot see their counters.
!
! Run as:  topaz -lq -S tests/github/ir_seam_control.gs   (finds ./.topazini or ~/.topazini)

login
set compile_env: 0
run
| out stats path file |
out := GsFile stdout.
path := importlib grailTmpDir , '/grail_ir_seam_control.py'.
file := GsFile openWriteOnServer: path.
file nextPutAll: 'def helper(x):
    return x + 1


class Probe:
    def call(self):
        return helper(1)


VALUE = Probe().call()
'; close.
[importlib loadModuleFromPath: path name: 'grail_ir_seam_control']
	ensure: [GsFile removeServerFile: path].
stats := importlib ___irStats___.
out nextPutAll: 'IRFLAG|' , importlib ___irCodegenEnabled___ printString; cr.
out nextPutAll: 'IRSUPPORTED|' , importlib ___irCodegenSupported___ printString; cr.
out nextPutAll: 'IRCOMPILED|' , (stats at: #compiled) printString; cr.
out nextPutAll: 'IRFALLBACKS|' , (stats at: #fallbacks) printString; cr.
out nextPutAll: 'IRSTRICT|' , importlib ___irStrict___ printString; cr.
out nextPutAll: 'IRINVARIANTS|' , (stats at: #sessionInvariants) printString; cr.
(stats at: #fallbackLog) do: [:e | out nextPutAll: 'IRFALLBACK|' , e asString; cr].
^ 'done'
%
logout
exit

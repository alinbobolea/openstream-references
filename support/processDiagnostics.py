"""Write facts about the process that runs MATLAB and about its CoolProp to a file.

Used by matlab/runFluidDiagnostic.m, which calls ``run`` through the Python
interface of MATLAB, so that the facts are those of the MATLAB process and not
of a separate Python. It reuses the helpers of runnerDiagnostics.py (the same
sequence of CoolProp calls, printed as exact hexadecimal floats), which the
workflow runs in plain Python before MATLAB starts, so that the two files can
be compared line by line.

It records: the version and build of CoolProp in this process (version string,
path and sha256 of the extension module, the libraries it loads); the values of
the fluid property class's sequence for each pressure of the diagnostic, with
the tabulated and with the exact backend; the files of the interpolation
tables this process built (relative path, size, sha256), copied into a folder
next to the file; the shared libraries mapped into this process (the whole of
/proc/self/maps, distinct files, with the sha256 of the C and C++ libraries);
the environment variables that change library loading; and the floating-point
rounding mode. Every part is run on its own: an error in one writes an ERROR
line and the others still run.

Not recorded: the floating-point control register other than the rounding mode
(Python cannot read it).
"""

import ctypes
import hashlib
import os
import re
import shutil
import sys
from collections.abc import Sequence
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import runnerDiagnostics as rd  # noqa: E402

#: The pressures of the 17 cases of the diagnostic (Pa), the ones the recorded
#: fluid methods are compared at.
PRESSURES = (6000000.0, 4410000.0, 6950000.0, 100000.0, 10000000.0, 20000000.0)
#: The libraries whose build matters for the last digits of a value.
ARITHMETIC_LIBRARIES = re.compile(r"/(libm|libstdc\+\+|libgcc_s|libgomp|libmkl\w*)[-.\w]*$")


def process_facts() -> None:
    rd.emit(f"python: {sys.version}")
    rd.emit(f"executable: {sys.executable}")
    rd.emit(f"pid: {os.getpid()}")
    rd.emit(f"HOME in this process: {os.environ.get('HOME')}")
    rd.emit(f"Path.home(): {Path.home()}")


def coolprop_facts() -> None:
    import CoolProp
    import CoolProp.CoolProp as module

    rd.emit(f"CoolProp.__version__: {CoolProp.__version__}")
    rd.emit("version (library): " + str(module.get_global_param_string("version")))
    module_file = module.__file__
    rd.emit(f"extension module: {module_file}")
    rd.emit(f"extension module sha256: {rd.sha256(module_file)}")
    rd.part("libraries of the extension module", lambda: rd.library_facts(module_file))
    rd.part("record of the installed package", lambda: rd.record_facts(module_file))


def maps_facts() -> None:
    """The distinct files mapped into this process, from /proc/self/maps."""
    text = Path("/proc/self/maps").read_text(encoding="utf-8", errors="replace")
    files = sorted(
        {parts[5] for line in text.splitlines() if len(parts := line.split()) >= 6}
    )
    rd.emit(f"mapped files: {len(files)} (those that are files on disk are listed)")
    for name in files:
        if not name.startswith("/"):
            continue
        real = os.path.realpath(name)
        digest = ""
        if ARITHMETIC_LIBRARIES.search(real) and os.path.isfile(real):
            digest = "  sha256 " + rd.sha256(real)
        rd.emit(f"  {name}{'' if real == name else ' -> ' + real}{digest}")


def environment_facts() -> None:
    for name in ("LD_LIBRARY_PATH", "LD_PRELOAD", "GLIBC_TUNABLES", "HOME"):
        rd.emit(f"{name}={os.environ.get(name)!r}")


def rounding_facts() -> None:
    libm = ctypes.CDLL(None)
    names = {0: "to nearest", 0x400: "downward", 0x800: "upward", 0xC00: "toward zero"}
    mode = libm.fegetround()
    rd.emit(f"fegetround(): {mode} ({names.get(mode, 'unknown')})")


def table_facts(roots: Sequence[Path], copy_to: Path) -> None:
    """List the table files under each root and copy them to ``copy_to``."""
    found_any = False
    for root in roots:
        table_root = root / ".CoolProp"
        rd.emit(f"tables under {table_root} (relative path, bytes, sha256):")
        files = sorted(p for p in table_root.rglob("*") if p.is_file())
        for path in files:
            relative = path.relative_to(table_root)
            rd.emit(f"  {relative}  {path.stat().st_size}  {rd.sha256(path)}")
            target = copy_to / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(path, target)
            found_any = True
        if not files:
            rd.emit("  none")
    rd.emit(f"table files copied to {copy_to}: {found_any}")


def run(target: str, home: str, tables_out: str) -> str:
    """Write the facts to TARGET and the table files to TABLES_OUT; return TARGET."""
    rd.lines.clear()
    rd.PRESSURES = PRESSURES
    rd.emit("process diagnostics (inside the process that runs MATLAB)")
    rd.part("process", process_facts)
    rd.part("environment", environment_facts)
    rd.part("rounding mode", rounding_facts)
    rd.part("CoolProp", coolprop_facts)
    rd.part("values of the fluid property class", rd.saturation_values)
    roots = [Path(home)]
    if Path.home() != Path(home):
        roots.append(Path.home())
    rd.part("tables", lambda: table_facts(roots, Path(tables_out)))
    rd.part("mapped files", maps_facts)
    Path(target).write_text("\n".join(rd.lines) + "\n", encoding="utf-8")
    return target

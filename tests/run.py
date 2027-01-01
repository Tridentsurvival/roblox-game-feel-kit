"""Tests the numbers with the `luau` program, and checks the whole file for mistakes it can see."""
import subprocess, sys, tempfile
from pathlib import Path
R = Path(__file__).resolve().parent.parent
def run(code):
    """Runs code after the kit. `Feel` is the kit. Roblox itself is not there, only the numbers work."""
    src = (R/"src/GameFeel.luau").read_text().replace("\nreturn Feel\n", "\n")
    with tempfile.NamedTemporaryFile("w", suffix=".luau") as f:
        f.write("local game = { GetService = function() return {} end }\n" + src + code); f.flush()
        r = subprocess.run(["luau", f.name], capture_output=True, text=True, timeout=60)
    if r.returncode or not r.stdout: sys.exit(r.stderr + r.stdout)
    return r.stdout
if __name__ == "__main__": print(run((R/"tests/test.luau").read_text()).strip())

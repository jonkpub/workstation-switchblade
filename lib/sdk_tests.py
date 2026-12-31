"""Run the SDK's own test selection in memory-bounded groups on live Linux."""
from collections import Counter
import json
import os
import subprocess
import sys
import tempfile


def invoke(blood, files, listing=False):
    with tempfile.TemporaryDirectory(prefix="switchblade-tests.") as stage:
        env = dict(os.environ, BLOOD_CACHE_DIR=stage + "/cache", BLOOD_JOBS="1",
                   MALLOC_ARENA_MAX="2", BLOOD_NO_VERDICT_CACHE="1")
        args = [blood, "--db", stage + "/store", "--json", "test"]
        if listing:
            args.append("--list")
        return subprocess.run([*args, *files], env=env, stdout=subprocess.PIPE)


def results(proc, listing=False):
    if proc.returncode:
        sys.stderr.buffer.write(proc.stdout)
        raise SystemExit(f"SDK test command failed ({proc.returncode})")
    data = json.loads(proc.stdout)
    tests = Counter((t["path"], t["name"]) for t in data["choices"])
    size = sum(tests.values())
    if (not size or not data["ok"] or data["listing"] != listing or data["picked"] != size
            or any(data[k] for k in ("failed", "refused", "omitted", "skipped", "cached"))
            or (listing and data["listed"] != size)
            or (not listing and (data["executed"] != size or data["passed"] != size))):
        raise SystemExit("Incomplete SDK test result")
    return tests


def run(blood, files, size):
    if size not in range(1, 5) or not files or len(set(files)) != len(files):
        raise SystemExit("Invalid SDK test file list or batch size")
    # Some *_tests.blood files only define fixtures. Blood refuses to run
    # those on their own. Let the compiler identify the files with tests.
    expected = results(invoke(blood, files, listing=True), listing=True)
    active = {path for path, _ in expected}
    if not active.issubset(files):
        raise SystemExit("Unexpected file in SDK test selection")
    selected = [path for path in files if path in active]

    def batch(group):
        print(f"SDK tests: {group[0]} ({len(group)} files)", flush=True)
        proc = invoke(blood, group)
        if proc.returncode in (-9, 137) and len(group) > 1:
            print("SDK worker killed; retrying the unfinished group in halves", flush=True)
            middle = len(group) // 2
            batch(group[:middle])
            batch(group[middle:])
            return
        actual = results(proc)
        wanted = Counter({key: n for key, n in expected.items() if key[0] in group})
        if wanted != actual:
            raise SystemExit(f"SDK test selection changed: {group[0]}")
        print(f"Passed {sum(actual.values())} SDK tests", flush=True)

    for i in range(0, len(selected), size):
        batch(selected[i:i + size])
    print(f"Verified {sum(expected.values())} SDK tests in {len(selected)} files "
          f"({len(files) - len(selected)} fixture files)")


if __name__ == "__main__":
    run(sys.argv[1], sys.argv[2:], int(os.environ.get("SWITCHBLADE_TEST_BATCH_SIZE", "4")))

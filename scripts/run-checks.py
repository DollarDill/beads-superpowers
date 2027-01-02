#!/usr/bin/env python3
"""Runs checks side by side, each with a time limit, and fails when one fails or freezes.

Reads one check from each line of its input: <name>|<command for bash>.

Usage: run-checks.py [--limit <seconds>] [--jobs <n>] [--alone <name>] [--say-every <seconds>]

--alone names a check that measures time. It runs first, with nothing beside it.
A frozen check once held everything for 80 minutes, and nobody saw it. So each one has a limit, and a long wait
says what it waits for. The output of a check goes to a file: in a pipe, a child that is left behind holds it open.
"""
import argparse
import os
import signal
import subprocess
import sys
import tempfile
import threading
import time
from concurrent.futures import ThreadPoolExecutor

running, lock = {}, threading.Lock()


def stop(group):
    """Ends every process that the check started. One that ignores the first signal gets the second."""
    for sign in (signal.SIGTERM, signal.SIGKILL):
        try:
            os.killpg(group, sign)
        except (ProcessLookupError, PermissionError):      # macOS answers with the second when only a zombie is left
            return
        time.sleep(0.2)


def run(name, command, limit):
    start = time.monotonic()
    with tempfile.TemporaryFile() as out:
        child = subprocess.Popen(["bash", "-c", command], stdin=subprocess.DEVNULL, stdout=out, stderr=subprocess.STDOUT,
                                 start_new_session=True)
        with lock:
            running[child.pid] = name
        try:
            why = "" if child.wait(timeout=limit) == 0 else f"exit {child.returncode}"
        except subprocess.TimeoutExpired:
            why = f"stopped after {limit} seconds"
        stop(child.pid)
        child.wait()
        out.seek(0)
        text = out.read().decode("utf-8", "replace").rstrip()
    with lock:
        del running[child.pid]
        print(f"── {name}", *([text] if text else []), f"   {'FAIL: ' + why if why else 'PASS'} ({time.monotonic() - start:.0f}s)",
              sep="\n", flush=True)
    return why


def stop_all(*_):
    """Each check has a process group of its own, so Ctrl-C does not reach it."""
    for group in list(running):
        stop(group)
    os._exit(130)


def main():
    options = argparse.ArgumentParser()
    options.add_argument("--limit", type=int, default=600)
    options.add_argument("--jobs", type=int, default=min(4, os.cpu_count() or 1))
    options.add_argument("--alone", default="")
    options.add_argument("--say-every", type=int, default=60)
    o = options.parse_args()
    checks = [line.rstrip("\n").split("|", 1) for line in sys.stdin if line.strip()]
    if not checks:
        sys.exit("FAIL: no checks to run")
    done = threading.Event()

    def say():
        while not done.wait(o.say_every):
            with lock:
                print("still running: " + ", ".join(running.values()), flush=True)

    threading.Thread(target=say, daemon=True).start()
    for sign in (signal.SIGINT, signal.SIGTERM):
        signal.signal(sign, stop_all)
    checks.sort(key=lambda check: check[0] != o.alone)      # the one that runs alone comes first
    alone = sum(check[0] == o.alone for check in checks)
    found = [run(*check, o.limit) for check in checks[:alone]]
    with ThreadPoolExecutor(o.jobs) as pool:
        found += pool.map(lambda check: run(*check, o.limit), checks[alone:])
    done.set()
    bad = [(check[0], why) for check, why in zip(checks, found) if why]
    print(f"\n{len(checks) - len(bad)} of {len(checks)} checks pass")
    for name, why in bad:
        print(f"FAIL: {name} ({why})")
    return bool(bad)


sys.exit(main())

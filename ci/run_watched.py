#!/usr/bin/env python3
"""Run a command, pass its output through, and stop it when it goes silent.

  run_watched.py [--silence 180] -- <command> [args...]

A test run that prints nothing for ``--silence`` seconds is stuck, not slow. Rather than wait for
the job limit, this prints what the run is waiting on, then stops it and exits 124:
  - Postgres: every connection to a test database, what it last ran, and which connection blocks it
    (needs ``psql`` and the PG* environment; skipped quietly without them);
  - Python: the stack of every thread of every process in the run (``py-spy``, through ``uvx``).

Standard library only.
"""

from __future__ import annotations

import os
import selectors
import signal
import subprocess
import sys
import time

ACTIVITY = """
select a.pid, a.datname, a.state, a.wait_event_type || ':' || a.wait_event as waiting_on,
       date_trunc('second', now() - a.state_change) as for, pg_blocking_pids(a.pid) as blocked_by,
       left(regexp_replace(a.query, '\\s+', ' ', 'g'), 160) as last_query
from pg_stat_activity a
where a.datname like 'test\\_%' and a.pid <> pg_backend_pid()
order by a.datname, a.state_change
"""


def run(command: list[str], **kwargs) -> str:
    try:
        done = subprocess.run(command, capture_output=True, text=True, timeout=60, **kwargs)
        return (done.stdout + done.stderr).strip()
    except (OSError, subprocess.TimeoutExpired) as error:
        return f"(could not run {command[0]}: {error})"


def descendants(pid: int) -> list[int]:
    found: list[int] = []
    queue = [pid]
    while queue:
        children = run(["pgrep", "-P", str(queue.pop())]).split()
        for child in children:
            if child.isdigit():
                found.append(int(child))
                queue.append(int(child))
    return found


def report(pid: int, silence: int) -> None:
    print(f"\n::error::No output for {silence} s: the run is stuck. What it is waiting on follows.", flush=True)
    print("::group::Postgres connections to the test databases", flush=True)
    print(run(["psql", "-h", os.environ.get("PGHOST", "localhost"), "-U", os.environ.get("PGUSER", "postgres"), "-d", "postgres", "-c", ACTIVITY]), flush=True)
    print("::endgroup::", flush=True)
    print("::group::Python stacks", flush=True)
    for child in [pid, *descendants(pid)]:
        command = run(["ps", "-o", "args=", "-p", str(child)])
        if "python" not in command:
            continue
        print(f"--- process {child}: {command[:120]}", flush=True)
        print(run(["sudo", "-n", "env", f"PATH={os.environ['PATH']}", "uvx", "-q", "py-spy", "dump", "--pid", str(child)]), flush=True)
    print("::endgroup::", flush=True)


def main(argv: list[str]) -> int:
    silence = 180
    if argv[1:2] == ["--silence"]:
        silence = int(argv[2])
        argv = [argv[0], *argv[3:]]
    if argv[1:2] != ["--"] or len(argv) < 3:
        print(__doc__, file=sys.stderr)
        return 2
    process = subprocess.Popen(argv[2:], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, start_new_session=True)
    assert process.stdout is not None
    selector = selectors.DefaultSelector()
    selector.register(process.stdout, selectors.EVENT_READ)
    last = time.monotonic()
    while True:
        if selector.select(timeout=5):
            chunk = os.read(process.stdout.fileno(), 65536)
            if not chunk:
                return process.wait()
            sys.stdout.buffer.write(chunk)
            sys.stdout.buffer.flush()
            last = time.monotonic()
        elif time.monotonic() - last > silence:
            report(process.pid, silence)
            os.killpg(process.pid, signal.SIGKILL)
            process.wait()
            return 124


if __name__ == "__main__":
    sys.exit(main(sys.argv))

"""Random use of Keepglow outside the game, looking for what the written tests don't think of.

    ..\\Keepbag\\.venv\\Scripts\\python tests\\fuzz.py [runs] [steps] [first seed]

Each run is a fresh Lua with the stand-in game (wowstub.lua) and a seed of its own: the same seed does the
same again. fuzz.lua has the steps and the rules. Prints each broken rule once, with how many runs broke it
and the first seed that did.
"""
import collections
import multiprocessing
import sys
import time

import run_tests as T


def one(job):
    seed, steps = job
    lua, load = T.new_lua()
    load(T.TESTS / "wowstub.lua")
    stub = lua.globals().Stub
    stub.knownEvents = load(T.TESTS / "data" / "forever_events.lua")
    fuzz = load(T.TESTS / "fuzz.lua")

    def load_addon():
        ns = lua.table()
        for name in T.toc_files():
            load(T.ADDON / name, T.NAME, ns)
        stub.fire("ADDON_LOADED", T.NAME)
        return ns

    stub.loadAddon = load_addon
    try:
        text = fuzz.run(load_addon, seed, steps)
    except Exception as error:  # the fuzzer itself, or something no rule foresaw
        text = "stopped: " + str(error)
    if isinstance(text, bytes):
        text = text.decode("latin-1")
    return seed, [part for part in text.split("\1") if part]


def main():
    runs, steps, first = (int(v) for v in (sys.argv[1:] + ["800", "150", "1"][len(sys.argv) - 1:]))
    began, seen = time.time(), collections.OrderedDict()
    with multiprocessing.Pool(max(1, min(5, multiprocessing.cpu_count() // 2))) as pool:
        for seed, found in pool.imap(one, ((s, steps) for s in range(first, first + runs)), 8):
            for line in found:
                rule = line.split("  [", 1)[0]
                count, example = seen.get(rule, (0, (seed, line)))
                seen[rule] = (count + 1, example)
    print(f"{runs} runs of {steps} steps in {time.time() - began:.0f} s")
    for rule, (count, (seed, line)) in sorted(seen.items(), key=lambda item: -item[1][0]):
        print(f"  {count:5} runs, first seed {seed}: {line[:420]!r}")
    print("RESULT:", "nothing found" if not seen else f"{len(seen)} rules broken")
    return 1 if seen else 0


if __name__ == "__main__":
    sys.exit(main())

# Faster Exact Myers Diff

[![make.fun · diff-speed-01-run-20261126](https://make.fun/badge/diff-speed-01-run-20261126.svg)](https://make.fun/bounty/diff-speed-01-run-20261126?utm_source=github&utm_medium=readme&utm_campaign=diff-speed-01-run-20261126)
[![rank](https://make.fun/badge/diff-speed-01-run-20261126/Autowin22/makefun-diff-speed-01-run-20261126/rank.svg)](https://make.fun/bounty/diff-speed-01-run-20261126/leaderboard?utm_source=github&utm_medium=readme&utm_campaign=diff-speed-01-run-20261126)
[![reward](https://make.fun/badge/diff-speed-01-run-20261126/Autowin22/makefun-diff-speed-01-run-20261126/reward.svg)](https://make.fun/bounty/diff-speed-01-run-20261126/reward?utm_source=github&utm_medium=readme&utm_campaign=diff-speed-01-run-20261126)

A faster exact drop-in for `makefun-diff 1.0.0` returning byte-identical diffs. It implements Myers greedy diff with the reference tie-break and bounds guards, interned line IDs, common prefix/suffix trim, and a high-performance native WebAssembly core (`myers.wat`) with a pure-JS fallback. Local measurements show per-case run times of ~85–259 ms (WASM path), totaling ~580 ms for the 4 practice cases locally compared to the house baseline of ~1.69 s locally (these are local measurements, not server claims).

## Local check

```bash
node /home/hatch/workspace/makefun/diff-speed-01-run-20261126/kit/cli/makefun.mjs grade-local --kit /home/hatch/workspace/makefun/diff-speed-01-run-20261126/kit --bot . --driver process
```

## Reference

make.fun bounty — https://make.fun/bounty/diff-speed-01-run-20261126

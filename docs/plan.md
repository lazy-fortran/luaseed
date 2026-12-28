# Plan for `lua`

Aim: all of Lua 5.5, written in the Lua of L2, checked with the [tests of Lua](https://www.lua.org/tests/). L1, L2 and what L2 needs from the processor and from Linux are done. Nothing of the third step is written yet. About 12,000 lines are expected.

| | Part | Content |
|---|---|---|
| 1 | L2 | `global *`, so that functions may be used before their declaration also in the usual Lua |
| 2 | values and memory | value of 16 bytes: type and content. Blocks in classes of sizes with lists of free ones. Every text exists once. Tables with an array and a part found by hash |
| 3 | numbers | whole and real numbers to text and back, always correctly rounded, with whole numbers of any length. `exp`, `log`, `sin` and others in our own code |
| 4 | compiler | one pass from the source to instructions of 64 bits for registers |
| 5 | interpreter | one loop with a table of jumps, metatables, closures, `goto`, `<close>`, errors with the name of the variable |
| 6 | collector | marks and frees between instructions, weak tables, `__gc` |
| 7 | coroutines | every one with its own stack of the processor, changed by `switch` in [machine/](../machine) |
| 8 | library | `string` with patterns, `format` and `pack`, `table`, `math`, `utf8`, `io`, `os`, `debug`, `require` |
| 9 | systems | one file for Linux, one for FortOS, and a list `steps` for FortOS |
| 10 | command | `lua` with its options and the prompt |

## Checks

1. `lua` runs `l2.lua`, and this translates the source of `lua` to the same bytes as L2 does.
2. The tests of Lua 5.5.1, downloaded with a hash. Parts that need the C interface are left out, and each is named.
3. x86-64, ARM64 and RISC-V.

Then a release, and `lua` in the [one-line script](https://github.com/lazy-fortran/seed).

## Speed

The interpreter is first expected to be several times slower than the usual one, because L2 keeps every variable in memory. The [common optimiser](https://github.com/lazy-fortran/fortseed/blob/main/docs/plan.md#common-optimiser) is meant to change that.

## Known limits of L1 and L2

The arguments of a function of the host are compared between its calls only, since its declaration does not name them.

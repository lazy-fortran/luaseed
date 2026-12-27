# luaseed

A Lua compiler in Lua that builds itself from a few bytes, without C. This repository holds the plan, no code yet.

| Step | Written in | Translates | State |
|---|---|---|---|
| [fortseed](https://github.com/lazy-fortran/fortseed): seed, A1, A2, F0 | bytes, assembly | the Fortran of F0 | runs on three processors |
| L1 | Fortran of F0 | the Lua of L2 | after C1 and G1 |
| L2 | Lua | a subset of Lua, itself | after L1 is planned |
| L3 … | Lua | all of Lua | open |

The usual Lua is written in C, 141,400 tokens. It can be built through [cseed](https://github.com/lazy-fortran/cseed). The aim here is a Lua without C, which nobody else has to provide: the last stage is our own.

Lua is small, but its values have no fixed type, so even L1 needs tables, texts and memory at run time. A subset with numbers, texts and tables is enough for a compiler.

## Plan

1. Choose the subset for L2: integers, texts, tables, functions, `local`, `if`, `while`, `for`. What is not listed is rejected.
2. L2 in Lua, built first by the usual Lua.
3. L1 in the Fortran of F0, for exactly the Lua of L2.
4. The next files: closures, metatables, real numbers, `string.format` and patterns, coroutines, garbage collection.
5. Compare with the [tests of Lua](https://www.lua.org/tests/).

Open: a compiler to A2 or an interpreter, and the version of Lua.

Rules that all languages share: [fortseed](https://github.com/lazy-fortran/fortseed#rules-for-all-of-them). MIT licence.

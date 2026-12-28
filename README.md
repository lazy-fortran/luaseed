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

Rules that all languages share: [fortseed](https://github.com/lazy-fortran/fortseed#rules-for-all-of-them). MIT licence, as Lua itself.

## Origin

Everything here was written for this project, by Christopher Albert with the help of AI programs. No code was copied or translated from another compiler. [Origin, prior art and licences](https://github.com/lazy-fortran/fortseed/blob/main/docs/origin.md) names the projects that built compilers from a few bytes before, above all [stage0](https://github.com/oriansj/stage0-posix), [GNU Mes](https://www.gnu.org/software/mes/) and [live-bootstrap](https://github.com/fosslinux/live-bootstrap), and the ideas that come from them.

## No warranty, no liability

This applies whichever licence you choose, and in addition to its own terms:

- Everything here is provided free of charge and as it is, without warranty of any kind, whether express or implied. That includes fitness for a purpose, freedom from errors, security and the rights of others.
- As far as the law permits, the authors and contributors are not liable for any damage, direct or indirect, that arises from this software, from its use, from programs made with it, or from the fact that it
  cannot be used. That includes lost data, lost profit, interrupted work, damaged devices and gaps in security.
- Nobody is obliged to give support, corrections or updates.
- You use it at your own risk and check yourself whether it suits your purpose. It is not made for uses where an error could endanger people, property or the environment.

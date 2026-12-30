# luaseed

A Lua that builds itself from a few bytes, without C.

| Step | Written in | Translates | State |
|---|---|---|---|
| [fortseed](https://github.com/lazy-fortran/fortseed): seed, A1, A2, F0 | bytes, assembly | the Fortran of F0 | runs on three processors |
| L1, [l1.f90](l1.f90) | Fortran of F0 | the Lua of `l2.lua` | runs, builds L2 |
| L2, [l2.lua](l2.lua) | Lua, 1,250 lines | a subset of Lua, itself | runs, translates itself |
| `lua`, the third step | the Lua of L2 | all of Lua 5.5 | planned, see the [plan](docs/plan.md) |

The usual Lua is written in C. [cseed](https://github.com/lazy-fortran/cseed) builds it with `sh bootstrap.sh lua`. The Lua here needs no C.

## L1 and L2

Both know whole numbers with 64 bits, `true` and `false`, texts as constants and arguments, arrays of numbers outside of functions, functions, `local`, `if`, `while`, `for` over numbers, `break` and `return`. Every other
name is declared with `global`, as Lua 5.5 allows. There are no tables or closures. What is not listed is rejected.

L2 also knows what the third step needs: `repeat`, functions with two results, tables of jumps, direct use of memory and calls through an address. [machine/](machine) adds real numbers, protected calls and separate stacks, and
[linux/](linux) makes a translated program a program for Linux that needs neither the starter nor a linker.

A program without these additions also runs in the usual Lua, with the few functions of [host.lua](host.lua) for bytes: `lua -l host FILE`.

L2 finds the type of every name from its use and rejects a program in which a name has two types. L1 compares no types. Both check every index, division and shift while the program runs. The divisor has to be positive and a shift
between 0 and 63, although Lua defines the other cases.

## Run it

```sh
sh bootstrap.sh            # L1 and L2 for this computer: x86-64, ARM64 (aarch64) or RISC-V (riscv64), into build/x86_64
sh bootstrap.sh riscv64    # for another processor, with qemu-user
fo test                    # tests this processor and all others that qemu-user runs here
```

`bootstrap.sh` downloads fortseed at the commit in `fpm.toml`. It builds L1, L2 and L2 with itself. The test also runs L2 in the usual Lua 5.5, which has to write the same bytes. `tests/` holds programs, in `tests/l1/` those for L1, whose
output comes from the usual Lua (`NAME.expected`), and programs that must be rejected or stopped. The tests are written in Fortran and run with [fo](https://github.com/lazy-fortran/fo) or fpm.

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

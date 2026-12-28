# Fetches fortseed at a fixed commit and uses its rules. L2 is built from the seed. The usual Lua 5.5 runs it for comparison only.
#   make -j4 test                 ARCH=riscv64 or ARCH=aarch64 for another processor, with qemu-user
MAKEFLAGS += --no-builtin-rules
FORTSEED_COMMIT := 87eb15e18eb1d1776961c16da395f44a25553b8d
# The archive of a release contains it already
FORTSEED ?= $(if $(wildcard fortseed/stage.mk),fortseed,build/fortseed-$(FORTSEED_COMMIT))
LUA ?= lua5.5
FIRST := l1
STAGE := l2
SOURCES := l2.lua
SUFFIX := lua
include $(FORTSEED)/stage.mk

build/fortseed-$(FORTSEED_COMMIT)/stage.mk:
	@mkdir -p $(@D)
	git -C $(@D) init -q
	git -C $(@D) fetch -q --depth 1 https://github.com/lazy-fortran/fortseed $(FORTSEED_COMMIT)
	git -C $(@D) -c advice.detachedHead=false checkout -q FETCH_HEAD

build/host: l2.lua host.lua
	$(LUA) -v | grep -q '^Lua 5.5'
	printf '#!/bin/sh\nexec $(LUA) -l host l2.lua\n' > $@.new && chmod +x $@.new && mv $@.new $@
include l3.mk

# The third step: lua, a program for Linux without the starter. L2 translates it
MACHINE := machine/machine.a2 machine/$(ARCH).a2
LINUX := linux/$(ARCH).a2 linux/start.a2
EMULATOR := $(if $(filter $(ARCH),$(HOST)),,qemu-$(ARCH))
# $(1) = text of L2
as_linux_program = cat $(LINUX) $(1) $(MACHINE) $(FORTSEED)/runtime.a2 linux/end.a2 | $(RUN) $(S)/a2 > $@.new && chmod +x $@.new && mv $@.new $@

T3 := $(B)/tests/machine
test: $(patsubst tests/machine/%.lua,$(T3)/%.passed,$(wildcard tests/machine/*.lua))
$(T3)/%.program: tests/machine/%.lua $(B)/$(STAGE) $(MACHINE) $(LINUX) linux/end.a2
	@mkdir -p $(@D)
	$(RUN) $(B)/$(STAGE) < $< > $@.a2
	$(call as_linux_program,$@.a2)
$(T3)/%.passed: $(T3)/%.program tests/machine/%.expected
	timeout 20 $(EMULATOR) $< > $@.output
	cmp $@.output tests/machine/$*.expected
	@touch $@

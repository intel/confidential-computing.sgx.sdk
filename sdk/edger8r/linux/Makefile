#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../../buildenv.mk

.PHONY: all
all: build | $(BUILD_DIR)
	$(Q)$(CP) $(CUR_DIR)/_build/Edger8r.native $(BUILD_DIR)/sgx_edger8r

# ocamlbuild prints its compiler commands unless -quiet, so it gets -quiet
# unless V=1. Warnings and errors still show.
# ocamlbuild links outside COMMON_LDFLAGS, so the build-id is passed explicitly.
# -lflag (not -lflags) keeps the comma inside -Wl,--build-id=... intact.
.PHONY: build
build:
	$(call SAY,GEN,=>,_build/Edger8r.native)
	$(Q)ocamlbuild $(if $(Q),-quiet) -cflags -ccopt,-fpie,-ccopt,-fcf-protection -lflags -runtime-variant,_pic,-ccopt,-pie,-ccopt -lflag "-Wl,-z,relro,-z,now,-z,noexecstack" -lflag -ccopt -lflag "$(BUILD_ID_LDFLAGS)" -no-links -libs str,unix Edger8r.native

$(BUILD_DIR):
	$(Q)$(MKDIR) $@

.PHONY:
clean:
	$(Q)ocamlbuild Edger8r.native -clean
	$(Q)$(RM) $(BUILD_DIR)/sgx_edger8r

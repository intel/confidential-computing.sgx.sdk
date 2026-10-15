#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../buildenv.mk

TCMALLOC := $(BUILD_DIR)/libsgx_tcmalloc.a
SRCDIR := gperftools-2.7
# Per-variant out-of-tree (VPATH) build directory. Each mitigation variant
# (linux / linuxLOAD / linuxCF) configures and compiles into its own tree, so
# the three sdk passes no longer collide and the `clean` between them is not
# required for correctness. The build dir is a sibling of $(SRCDIR) so the
# relative -I paths in autogen.sh (-I../../../common/inc ...) resolve the same.
GPERF_BUILD_PREFIX := build_
GPERF_BUILD := $(GPERF_BUILD_PREFIX)$(BUILD_VARIANT)

ifdef DEBUG
    DEBUG_FLAG := DEBUG
else
    DEBUG_FLAG := NDEBUG
endif

CFLAGS += -Werror=format-security
CXXFLAGS += -Werror=format-security

# The out-of-tree configure below is given an absolute $(SRCDIR), so __FILE__
# would bake this machine's path into the shipped archive; map it back to the
# source-relative form the in-tree build produced. -ffile-prefix-map is gcc 8+,
# and -fdebug-prefix-map does not cover __FILE__, so older compilers keep the
# absolute path.
ifeq ($(CC_NO_LESS_THAN_8), 1)
    GPERF_FILE_PREFIX_MAP := -ffile-prefix-map=$(abspath $(SRCDIR))/=
    CFLAGS += $(GPERF_FILE_PREFIX_MAP)
    CXXFLAGS += $(GPERF_FILE_PREFIX_MAP)
endif

.PHONY: all
all: $(TCMALLOC)

.PHONY: libtcmalloc
# gperftools is autotools; we drive it as an out-of-tree (VPATH) build. autogen.sh
# prepares the shared source tree once (autoreconf + configure patching, both
# idempotent) and then runs configure/make from $(GPERF_BUILD), so the objects
# land in $(GPERF_BUILD)/.libs instead of in-tree. The `test -f Makefile` guard is
# now per-variant (one Makefile per build dir), so each variant reconfigures and
# rebuilds independently rather than reusing the first variant's objects.
libtcmalloc:
	$(Q)$(MKDIR) $(GPERF_BUILD)
	$(call SAY,GEN,=>,$(GPERF_BUILD)/.libs/libtcmalloc_minimal.a)
	$(Q)cd $(GPERF_BUILD) && \
		( test -f Makefile || \
			CFLAGS="$(CFLAGS)" \
			CXXFLAGS="$(CXXFLAGS)" \
			ENCLAVE_CFLAGS="$(ENCLAVE_CFLAGS)" \
			ENCLAVE_CXXFLAGS="$(ENCLAVE_CXXFLAGS)" ../$(SRCDIR)/autogen.sh $(DEBUG_FLAG) ) \
		&& $(MAKE) AM_DEFAULT_VERBOSITY=0

$(TCMALLOC): libtcmalloc | $(BUILD_DIR)
	$(Q)$(CP) $(GPERF_BUILD)/.libs/libtcmalloc_minimal.a $@

$(BUILD_DIR):
	$(Q)$(MKDIR) $@

.PHONY: clean
# All flavors go, not just this pass's: the source-tree configure output below is
# shared, so a surviving build dir would be left pointing at files that are gone.
# The in-tree clean runs first and only while its generated Makefile still exists:
# a tree built before the per-variant split has objects under $(SRCDIR) that only
# that Makefile knows how to remove.
clean:
	$(Q)test ! -f $(SRCDIR)/Makefile || $(MAKE) -C $(SRCDIR) clean
	$(Q)$(RM) -rf $(SRCDIR)/Makefile $(SRCDIR)/config.status $(SRCDIR)/src/config.h $(addprefix $(GPERF_BUILD_PREFIX),$(SGX_BUILD_VARIANTS)) $(TCMALLOC)

#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../buildenv.mk

CXXFLAGS += $(ENCLAVE_CXXFLAGS) $(WERROR_FLAG) -fno-exceptions -fno-rtti

# Per-variant object directory (BUILD_DIR is set per-variant in buildenv.mk)
OBJDIR := $(BUILD_DIR)/obj/tlibthread

CPPFLAGS := -I$(COMMON_DIR)/inc/internal \
            -I$(COMMON_DIR)/inc          \
            -I$(COMMON_DIR)/inc/tlibc    \
            -I$(COMMON_DIR)/../sdk/trts

OBJ_NAMES := sethread_mutex.o \
             sethread_spinlock.o \
             sethread_rwlock.o \
             sethread_cond.o \
             sethread_utils.o

OBJ := $(addprefix $(OBJDIR)/, $(OBJ_NAMES))

LIBTLIBTHREAD := $(BUILD_DIR)/libtlibthread.a

.PHONY:all
all: $(LIBTLIBTHREAD)

$(LIBTLIBTHREAD): $(OBJ) | $(BUILD_DIR)
	$(call SAY,AR,=>,$@)
	$(Q)$(AR) rcs $@ $^

$(OBJDIR)/%.o: %.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) -c $(CXXFLAGS) $(CPPFLAGS) $< -o $@

$(OBJDIR):
	$(Q)$(MKDIR) $@

$(BUILD_DIR):
	$(Q)$(MKDIR) $@

.PHONY: clean
clean:
	$(Q)$(RM) -r $(OBJDIR) $(LIBTLIBTHREAD)

.PHONY: rebuild
rebuild: 
	$(MAKE) clean
	$(MAKE) all

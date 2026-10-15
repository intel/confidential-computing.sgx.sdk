#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../buildenv.mk

# Per-variant object directory (BUILD_DIR is set per-variant in buildenv.mk)
OBJDIR := $(BUILD_DIR)/obj/compiler-rt

CFLAGS   += $(ENCLAVE_CFLAGS) -Werror=format-security
CPPFLAGS += $(ADDED_INC) -Werror=format-security		\
            -I$(COMMON_DIR)/inc/tlibc/

SRCS := $(wildcard *.c)
OBJS := $(sort $(addprefix $(OBJDIR)/, $(notdir $(SRCS:.c=.o))))

TARGET  := $(BUILD_DIR)/libcompiler-rt.a

.PHONY: all
all: $(TARGET)

$(TARGET): $(OBJS) | $(BUILD_DIR)
	$(call SAY,AR,=>,$@)
	$(Q)$(AR) rcsD $@ $^

$(OBJDIR)/%.o: %.c | $(OBJDIR)
	$(call SAY,CC,<=,$<)
	$(Q)$(CC) -c $(CFLAGS) $(CPPFLAGS) $< -o $@

$(OBJDIR):
	$(Q)$(MKDIR) $@

$(BUILD_DIR):
	$(Q)$(MKDIR) $@

.PHONY: clean
clean:
	$(Q)$(RM) -r $(OBJDIR) $(TARGET)

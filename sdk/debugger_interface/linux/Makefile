#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../../buildenv.mk

CPPFLAGS += -I$(COMMON_DIR)/inc/           \
            -I$(COMMON_DIR)/inc/internal/

CFLAGS += -D_GNU_SOURCE -fpic -Werror=format-security
LDLIBS += -ldl

ifdef DEBUG
    CFLAGS += -DSE_DEBUG=1
endif

OBJ1 := se_memory.o se_trace.o
OBJ2 := se_ptrace.o ptrace_version.o

OBJDIR := $(BUILD_DIR)/obj/debugger_interface
OBJS := $(addprefix $(OBJDIR)/, $(OBJ1) $(OBJ2))


GDB_PLUGINS_FILES := gdb-sgx-plugin/sgx_emmt.py         \
                     gdb-sgx-plugin/gdb_sgx_cmd         \
                     gdb-sgx-plugin/gdb_sgx_plugin.py   \
                     gdb-sgx-plugin/load_symbol_cmd.py  \
                     gdb-sgx-plugin/readelf.py          \
                     gdb-sgx-plugin/sgx-gdb             \
                     gdb-sgx-plugin/printers.py

GDB_OUT_DIR := $(BUILD_DIR)/gdb-sgx-plugin
TARGET      := libsgx_ptrace.so


.PHONY: all
all: $(BUILD_DIR)/$(TARGET) install

.PHONY: unittests test
unittests:
	+$(MAKE) -C test all

test:
	+$(MAKE) -C test test

.PHONY:install
install: $(BUILD_DIR)/$(TARGET) | $(GDB_OUT_DIR) $(GDB_PLUGINS_FILES)
	$(Q)$(CP) $(GDB_PLUGINS_FILES) $(GDB_OUT_DIR)

$(BUILD_DIR)/$(TARGET): $(OBJS) | $(BUILD_DIR)
	$(call SAY,LINK,=>,$@)
	$(Q)$(CC) $(CFLAGS) -shared -o $@ $^ $(LDLIBS) $(COMMON_LDFLAGS) -Wl,--gc-sections

$(addprefix $(OBJDIR)/, $(OBJ1)): $(OBJDIR)/%.o: $(COMMON_DIR)/src/%.c | $(OBJDIR)
	$(call SAY,CC,<=,$<)
	$(Q)$(CC) -c $(CFLAGS) $(CPPFLAGS) $< -o $@

$(addprefix $(OBJDIR)/, $(OBJ2)): $(OBJDIR)/%.o: %.c | $(OBJDIR)
	$(call SAY,CC,<=,$<)
	$(Q)$(CC) -c $(CFLAGS) $(CPPFLAGS) $< -o $@

$(GDB_OUT_DIR):
	$(Q)$(MKDIR) $@

$(BUILD_DIR) $(OBJDIR):
	$(Q)$(MKDIR) $@

.PHONY: clean
clean:
	+$(MAKE) -C test clean
	$(Q)$(RM) $(TARGET) $(OBJS) $(BUILD_DIR)/$(TARGET)
	$(Q)$(RM) -r $(GDB_OUT_DIR)

# Last, not first: its `coverage` target would otherwise become the default
# goal ahead of `all`.
include $(ROOT_DIR)/coverage-report.mk

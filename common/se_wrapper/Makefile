#
# Copyright (C) 2011-2021 Intel Corporation. All rights reserved.
#
# Redistribution and use in source and binary forms, with or without
# modification, are permitted provided that the following conditions
# are met:
#
#   * Redistributions of source code must retain the above copyright
#     notice, this list of conditions and the following disclaimer.
#   * Redistributions in binary form must reproduce the above copyright
#     notice, this list of conditions and the following disclaimer in
#     the documentation and/or other materials provided with the
#     distribution.
#   * Neither the name of Intel Corporation nor the names of its
#     contributors may be used to endorse or promote products derived
#     from this software without specific prior written permission.
#
# THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
# "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
# LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
# A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT
# OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
# SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT
# LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
# DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
# THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
# (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
# OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
#
#

include ../../buildenv.mk

CFLAGS += $(WERROR_FLAG) -D_GNU_SOURCE -fPIC
CFLAGS += $(ADDED_INC)

CPPFLAGS := -I$(COMMON_DIR)/inc \
            -I$(COMMON_DIR)/inc/internal

OBJDIR := $(BUILD_DIR)/obj/se_wrapper

OBJS := $(addprefix $(OBJDIR)/, \
        se_memory.o \
        se_thread.o \
        se_trace.o  \
        se_event.o  \
        se_rwlock.o \
        se_time.o \
        se_map.o)

# Staged per variant, like the objects: a single source-tree archive would look
# up to date to the next pass and silently hand it the previous variant's code.
LIBWRAPPER := $(BUILD_DIR)/libwrapper.a

.PHONY: clean all
all: $(LIBWRAPPER)

.PHONY: unittests test
unittests:
	+$(MAKE) -C test all

test:
	+$(MAKE) -C test test

$(LIBWRAPPER): $(OBJS) | $(BUILD_DIR)
	$(call SAY,AR,=>,$@)
	$(Q)$(AR) rcs $@ $^

$(OBJDIR)/%.o: $(COMMON_DIR)/src/%.c | $(OBJDIR)
	$(call SAY,CC,<=,$<)
	$(Q)$(CC) -c $(CFLAGS) $(CPPFLAGS) $< -o $@

$(BUILD_DIR) $(OBJDIR):
	$(Q)$(MKDIR) $@

.PHONY: clean
clean:
	+$(MAKE) -C test clean
	$(Q)$(RM) $(LIBWRAPPER) *.o $(OBJS) libwrapper.a

# Last, not first: its `coverage` target would otherwise become the default
# goal ahead of `all`.
include $(ROOT_DIR)/coverage-report.mk

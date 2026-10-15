#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../../buildenv.mk

ifndef DEBUG
CXXFLAGS += -DDISABLE_TRACE
CFLAGS += -DDISABLE_TRACE
endif

CXXFLAGS += -fPIC $(WERROR_FLAG) $(CET_FLAGS)
CFLAGS += -fPIC $(WERROR_FLAG) $(CET_FLAGS)
LDFLAGS += $(COMMON_LDFLAGS)

INC += -I$(COMMON_DIR)/inc                \
       -I$(COMMON_DIR)/inc/internal       \
       -I$(COMMON_DIR)/inc/internal/linux 

LIB += -L$(BUILD_DIR)

OBJDIR := $(BUILD_DIR)/obj/libcapable

LIBCAPABLE := libsgx_capable.so
LIBCAPABLE_STATIC := libsgx_capable.a

OBJ := $(addprefix $(OBJDIR)/, sgx_capable.o sgx_capable_version.o)

.PHONY: all
all: $(BUILD_DIR)/$(LIBCAPABLE) $(BUILD_DIR)/$(LIBCAPABLE_STATIC)

$(BUILD_DIR)/$(LIBCAPABLE): $(OBJ) | $(BUILD_DIR)
	$(call SAY,LINK,=>,$@)
	$(Q)$(CXX) $(CXXFLAGS) -shared -Wl,-soname=$(LIBCAPABLE) $(LIB) -o $@  $(OBJ) $(LDFLAGS)

$(BUILD_DIR)/$(LIBCAPABLE_STATIC): $(OBJ) | $(BUILD_DIR)
	$(call SAY,AR,=>,$@)
	$(Q)$(AR) r $@ $?

$(OBJDIR)/%.o: %.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) -c $(CXXFLAGS) $(INC) $< -o $@

$(BUILD_DIR) $(OBJDIR):
	$(Q)$(MKDIR) $@

.PHONY: clean
clean::
	$(Q)$(RM) *.o $(OBJ) $(LIBCAPABLE) $(BUILD_DIR)/$(LIBCAPABLE)
	$(Q)$(RM) $(LIBCAPABLE_STATIC) $(BUILD_DIR)/$(LIBCAPABLE_STATIC)

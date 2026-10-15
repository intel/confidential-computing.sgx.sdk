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

include ../../../../buildenv.mk

SIM_DIR := $(CUR_DIR)/../..

CXXFLAGS += $(WERROR_FLAG)
CPPFLAGS := -I$(COMMON_DIR)/inc           \
            -I$(COMMON_DIR)/inc/internal  \
            -I$(SIM_DIR)/urtssim          \
            -I$(SIM_DIR)/tinst

OBJDIR := $(BUILD_DIR)/obj/sgx_config_cpusvn

SRCS := $(wildcard ./*.cpp)
SRCS += $(SIM_DIR)/urtssim/cpusvn_util.cpp

# notdir: cpusvn_util.cpp lives in a sibling component's tree
OBJS := $(sort $(addprefix $(OBJDIR)/, $(notdir $(SRCS:.cpp=.o))))
vpath %.cpp . $(SIM_DIR)/urtssim

WRAPPER_LIB_DIR := $(COMMON_DIR)/se_wrapper
WRAPPER_LIB := $(BUILD_DIR)/libwrapper.a
LDFLAGS := -L$(BUILD_DIR)
CXXFLAGS += -fpie $(CET_FLAGS)
LDFLAGS += -pie $(COMMON_LDFLAGS)
LDLIBS  := -lwrapper

TARGET := sgx_config_cpusvn

.PHONY: all
all: $(BUILD_DIR)/$(TARGET)

$(BUILD_DIR)/$(TARGET): $(OBJS) $(WRAPPER_LIB) | $(BUILD_DIR)
	$(call SAY,LINK,=>,$@)
	$(Q)$(CXX) $(CXXFLAGS) -o $@ $(OBJS) $(LDFLAGS) $(LDLIBS)

$(OBJDIR)/%.o: %.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) $(CXXFLAGS) $(CPPFLAGS) -c $< -o $@

$(WRAPPER_LIB):
	$(MAKE) -C $(WRAPPER_LIB_DIR)

$(BUILD_DIR) $(OBJDIR):
	$(Q)$(MKDIR) $@

.PHONY: clean
clean:
	$(MAKE) -C $(WRAPPER_LIB_DIR) clean
	$(Q)$(RM) $(TARGET) $(BUILD_DIR)/$(TARGET) $(OBJS)

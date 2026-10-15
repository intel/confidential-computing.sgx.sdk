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

OBJDIR := $(BUILD_DIR)/obj/tlibcrypto

CPPFLAGS := -I$(COMMON_DIR)/inc/internal \
            -I$(COMMON_DIR)/inc          \
            -I$(COMMON_DIR)/inc/tlibc    \
            -I$(SGX_IPP_INC)

CXXFLAGS += $(ENCLAVE_CXXFLAGS) -fno-exceptions -fno-rtti $(WERROR_FLAG)

SGX_COMMON_CFLAGS += -DIPPCP_PREVIEW_ALL

SHARED_OBJ_SRCS = tcrypto_version.cpp sgx_common_init_ipp.cpp
SHARED_OBJ = $(addprefix $(OBJDIR)/, $(SHARED_OBJ_SRCS:.cpp=.o))

# Doubled from the top-level guard so invoking this makefile directly with the
# old USE_CRYPTO_LIB=0 bails out instead of quietly building IPP instead.
ifeq ($(USE_CRYPTO_LIB), 0)
$(error ERROR: the SGXSSL/OpenSSL sgx_tcrypto backend (USE_CRYPTO_LIB=0, selected via USE_OPT_LIBS=0) was removed in 2.31; Intel(R) IPP crypto is the only implementation. For OpenSSL crypto inside an enclave, link the standalone Intel(R) SGX SSL library (https://github.com/intel/intel-sgx-ssl) into your enclave instead.)
endif

CFLAGS += $(CPPFLAGS) $(ENCLAVE_CFLAGS) $(SGX_COMMON_CFLAGS) -fno-exceptions -fPIC $(WERROR_FLAG)
SRCDIR := ipp

LIB_NAME := libsgx_tcrypto_ipp.a

C_Files := $(wildcard ipp/ipp_disp/intel64/*.c)
C_OBJS  := $(addprefix $(OBJDIR)/, $(notdir $(C_Files:.c=.o)))
C_OBJS  := $(sort $(C_OBJS))

Cpp_Files := $(wildcard $(SRCDIR)/*.cpp)
OBJ := $(addprefix $(OBJDIR)/, $(notdir $(Cpp_Files:.cpp=.o)))
OBJ := $(sort $(OBJ))

vpath %.c ipp/ipp_disp/intel64
vpath %.cpp $(SRCDIR)

DISP_LIB_NAME := $(BUILD_DIR)/libsgx_disp.a

LIB_NAME := $(addprefix $(BUILD_DIR)/, $(notdir $(LIB_NAME)))
TARGET := $(BUILD_DIR)/libsgx_tcrypto.a

$(OBJDIR):
	$(Q)$(MKDIR) $@

$(BUILD_DIR):
	$(Q)$(MKDIR) $@

$(TARGET): $(OBJ) $(SHARED_OBJ) $(C_OBJS) | $(BUILD_DIR)
	$(Q)$(CP) $(IPP_LIBS_DIR)/libippcp.a $(LIB_NAME)
	$(call SAY,AR,=>,$(LIB_NAME))
	$(Q)$(AR) rsD $(LIB_NAME) $(OBJ) $(SHARED_OBJ) $(C_OBJS)
	$(Q)$(CP) $(LIB_NAME) $@

# The 'Makefile' prerequisite here and on the %.cpp rule below: ipp/ and the
# removed sgxssl/ compiled many identically named sources into this same flat
# OBJDIR, so without it an in-place rebuild over a pre-2.31 tree would silently
# keep the stale SGXSSL objects. Needed on both rules - this explicit one
# overrides the pattern rule for sgx_sha1.o, so it would not inherit it.
# SHA1 is already deprecated, remove -Werror
$(OBJDIR)/sgx_sha1.o: ipp/sgx_sha1.cpp Makefile | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) -c $(filter-out -Werror,$(CXXFLAGS))  $(CPPFLAGS) $< -o $@

$(DISP_LIB_NAME): $(C_OBJS) | $(BUILD_DIR)
	$(call SAY,AR,=>,$(DISP_LIB_NAME))
	$(Q)$(AR) rsD $(DISP_LIB_NAME) $(C_OBJS)

# 'Makefile' prerequisite: see the rationale on the sgx_sha1.o rule above.
$(OBJDIR)/%.o: %.cpp Makefile | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) -c $(CXXFLAGS) $(CPPFLAGS) $< -o $@

$(OBJDIR)/%.o: %.c | $(OBJDIR)
	$(Q)$(MKDIR) $(dir $@)
	$(call SAY,CC,<=,$<)
	$(Q)$(CC) -c $(CFLAGS) $(CPPFLAGS) $< -o $@

.PHONY: all
all: $(TARGET) $(DISP_LIB_NAME)

.PHONY: clean
clean:
	$(Q)$(RM) -r $(OBJDIR) $(TARGET) $(LIB_NAME) $(DISP_LIB_NAME)

.PHONY: rebuild
rebuild:
	$(MAKE) clean
	$(MAKE) all

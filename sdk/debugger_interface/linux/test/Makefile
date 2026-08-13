# Copyright(c) 2026 Intel Corporation
# SPDX-License-Identifier: BSD-3-Clause

ROOT_PATH := ../../../..
SRC_PATH  := $(ROOT_PATH)/common/src
TEST_PATH := $(ROOT_PATH)/common/test

# The common sources ../Makefile compiles into libsgx_ptrace.
# se_trace.c has no tests of its own; se_memory.c calls into it.
C_SRC_UNDER_TEST := $(SRC_PATH)/se_memory.c \
                    $(SRC_PATH)/se_trace.c

SRC_TEST := $(TEST_PATH)/se_memoryUT.cpp

INCLUDE := -I$(ROOT_PATH)/common/inc \
           -I$(ROOT_PATH)/common/inc/internal

include $(ROOT_PATH)/unittest.mk

# Copyright(c) 2026 Intel Corporation
# SPDX-License-Identifier: BSD-3-Clause

ROOT_PATH := ../../../../..
SRC_PATH  := $(ROOT_PATH)/common/src
TEST_PATH := $(ROOT_PATH)/common/test

# ../Makefile is the only component that compiles both of these.
SRC_UNDER_TEST := $(SRC_PATH)/crypto_evp_digest.cpp \
                  $(SRC_PATH)/crypto_cmac_128.cpp

SRC_TEST := $(TEST_PATH)/crypto_evp_digestUT.cpp \
            $(TEST_PATH)/crypto_cmac_128UT.cpp

INCLUDE := -I$(ROOT_PATH)/common/inc \
           -I$(ROOT_PATH)/common/inc/internal

TEST_LDFLAGS := -lcrypto

include $(ROOT_PATH)/unittest.mk

# Copyright(c) 2026 Intel Corporation
# SPDX-License-Identifier: BSD-3-Clause

ROOT_PATH := ../../..
SRC_PATH  := $(ROOT_PATH)/common/src
TEST_PATH := $(ROOT_PATH)/common/test

# The same seven sources ../Makefile archives into libwrapper.a.
C_SRC_UNDER_TEST := $(SRC_PATH)/se_memory.c \
                    $(SRC_PATH)/se_thread.c \
                    $(SRC_PATH)/se_event.c  \
                    $(SRC_PATH)/se_rwlock.c \
                    $(SRC_PATH)/se_time.c   \
                    $(SRC_PATH)/se_map.c    \
                    $(SRC_PATH)/se_trace.c

# se_trace.c has no tests of its own; se_map.c and se_memory.c call into it.
SRC_TEST := $(TEST_PATH)/se_memoryUT.cpp \
            $(TEST_PATH)/se_threadUT.cpp \
            $(TEST_PATH)/se_eventUT.cpp  \
            $(TEST_PATH)/se_rwlockUT.cpp \
            $(TEST_PATH)/se_timeUT.cpp   \
            $(TEST_PATH)/se_mapUT.cpp

INCLUDE := -I$(ROOT_PATH)/common/inc \
           -I$(ROOT_PATH)/common/inc/internal

include $(ROOT_PATH)/unittest.mk

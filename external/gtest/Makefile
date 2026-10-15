#
# Copyright(c) 2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

GTEST_SRC_PATH := src
GTEST_BUILD_PATH := build
GTEST_CMAKE_BUILD_PATH := cmake-build

# $(Q), and V=1 also makes the CMake build below verbose.
include ../../verbose.mk

.PHONY: all pre-build main-build post-build clean

all: post-build

pre-build:
	$(Q)test -f $(GTEST_SRC_PATH)/CMakeLists.txt || { \
	    echo "GoogleTest sources missing ($(GTEST_SRC_PATH));"; \
	    echo "run 'git submodule update --init external/gtest/src'."; exit 1; }
	$(Q)mkdir -p $(GTEST_BUILD_PATH)
	$(Q)mkdir -p $(GTEST_CMAKE_BUILD_PATH)

main-build: pre-build
	$(call SAY,GEN,=>,$(GTEST_CMAKE_BUILD_PATH))
	$(Q)cmake -S $(GTEST_SRC_PATH) -B $(GTEST_CMAKE_BUILD_PATH)
	$(Q)cmake --build $(GTEST_CMAKE_BUILD_PATH) --parallel

post-build: main-build
	$(Q)cp -r $(GTEST_SRC_PATH)/googletest/include $(GTEST_BUILD_PATH)
	$(Q)cp -r $(GTEST_SRC_PATH)/googlemock/include/gmock $(GTEST_BUILD_PATH)/include/
	$(Q)cp -r $(GTEST_CMAKE_BUILD_PATH)/lib $(GTEST_BUILD_PATH)

clean:
	$(Q)if [ -f "$(GTEST_CMAKE_BUILD_PATH)"/Makefile ]; then \
	    $(MAKE) clean -C $(GTEST_CMAKE_BUILD_PATH); \
	fi
	$(Q)rm -rf $(GTEST_CMAKE_BUILD_PATH)/
	$(Q)rm -rf $(GTEST_BUILD_PATH)/

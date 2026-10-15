# Copyright(c) 2026 Intel Corporation
# SPDX-License-Identifier: BSD-3-Clause

# Overridable so a component can build tests whose sources live with the code
# under test rather than next to this Makefile.
TEST_PATH     ?= .
EXTERNAL_PATH := $(ROOT_PATH)/external/gtest
GTEST_PATH    := $(EXTERNAL_PATH)/build

BUILD_PATH := ./build
DEST_PATH  := $(BUILD_PATH)/release
ifeq ($(DEBUG), 1)
    DEST_PATH := $(BUILD_PATH)/debug
endif

OBJ_PATH      := $(DEST_PATH)/obj
BIN_PATH      := $(DEST_PATH)/bin
OBJ_TEST_PATH := $(OBJ_PATH)/test
OBJ_MOCK_PATH := $(OBJ_PATH)/mock
OBJ_SRC_PATH  := $(OBJ_PATH)/src

SRC_TEST ?= $(wildcard $(TEST_PATH)/*.cpp)
SRC_MOCK := $(wildcard $(TEST_PATH)/mock/*.cpp)

OBJS_TEST := $(patsubst $(TEST_PATH)/%.cpp,$(OBJ_TEST_PATH)/%.o,$(SRC_TEST))
OBJS_MOCK := $(patsubst $(TEST_PATH)/mock/%.cpp,$(OBJ_MOCK_PATH)/%.o,$(SRC_MOCK))
OBJS_SRC  := $(patsubst $(SRC_PATH)/%.cpp,$(OBJ_SRC_PATH)/%.o,$(SRC_UNDER_TEST)) \
             $(patsubst $(SRC_PATH)/%.c,$(OBJ_SRC_PATH)/%.o,$(C_SRC_UNDER_TEST))
# Recursive, so a test Makefile can append to EXTRA_OBJS after this include and
# still use the paths derived here.
OBJS       = $(OBJS_TEST) $(OBJS_MOCK) $(OBJS_SRC) $(EXTRA_OBJS)

SRC_INCLUDE  := $(INCLUDE)
TEST_INCLUDE := $(SRC_INCLUDE) -I$(TEST_PATH) -isystem$(GTEST_PATH)/include

# gmock_main provides main(); it has to precede the libraries it pulls from.
LD_GTEST := -L$(GTEST_PATH)/lib -lgmock_main -lgmock -lgtest

WARNINGS := -Wall -Wextra -Winit-self -Wpointer-arith -Wreturn-type \
            -Waddress -Wsequence-point -Wformat-security \
            -Wmissing-include-dirs -Wfloat-equal -Wundef -Wshadow \
            -Wcast-align -Wredundant-decls

# -fcf-protection needs GCC 8; buildenv.mk gates the product build the same way.
CC  ?= gcc
CXX ?= g++
CXX_VERSION_MAJOR := $(shell $(CXX) -dumpversion | cut -f1 -d.)
CET_FLAGS := $(shell [ "$(CXX_VERSION_MAJOR)" -ge 8 ] 2>/dev/null && echo -fcf-protection)
# Repository-relative __FILE__, so a failure's location (and the file/line gtest
# puts in report.xml) means the same thing from every test directory -- and maps
# onto the PR diff in CI. Also GCC 8. Leaves debug info and coverage paths alone.
FILE_MAP_FLAGS := $(shell [ "$(CXX_VERSION_MAJOR)" -ge 8 ] 2>/dev/null && echo -fmacro-prefix-map=$(ROOT_PATH)/=)

include $(ROOT_PATH)/coverage.mk
include $(ROOT_PATH)/verbose.mk

CXXFLAGS := -std=c++17 -fPIE -fPIC -Wnon-virtual-dtor -fstack-protector \
            -ffunction-sections $(CET_FLAGS) $(FILE_MAP_FLAGS) $(WARNINGS) \
            $(TEST_CXXFLAGS) $(COVERAGE_CXXFLAGS)
# gnu11, not c11: se_event.c relies on syscall() and struct timespec, which
# strict ISO mode hides. The product build compiles these sources with gcc's
# default gnu dialect too.
CFLAGS   := -std=gnu11 -fPIE -fPIC -fstack-protector \
            -ffunction-sections $(CET_FLAGS) $(FILE_MAP_FLAGS) $(WARNINGS) \
            $(TEST_CFLAGS) $(COVERAGE_CFLAGS)
LDFLAGS  := $(TEST_LDFLAGS) -lpthread -ldl $(COVERAGE_LDFLAGS)

.PHONY: all test clean gtest check-prereqs drop-report

# Two phases: the object rules need the gtest headers to exist already.
all: gtest
	+$(MAKE) $(BIN_PATH)/UnitTests

test: all
	$(BIN_PATH)/UnitTests --gtest_output=xml:$(BIN_PATH)/report.xml

# gtest writes the report only on a clean exit, so a crashed run -- or a failed
# build -- would leave the previous, passing one behind. Drop it at the very
# start of the build chain whenever `test` is requested; building from the
# `test` recipe instead would race the `all` goal in `make -j all test`.
drop-report:
	$(Q)rm -f $(BIN_PATH)/report.xml
ifneq ($(filter test,$(MAKECMDGOALS)),)
check-prereqs: drop-report
endif

gtest: check-prereqs
	+$(MAKE) -C $(EXTERNAL_PATH)

check-prereqs:
	$(Q)test -f $(EXTERNAL_PATH)/src/CMakeLists.txt || { \
	    echo "googletest sources not found ($(EXTERNAL_PATH)/src);"; \
	    echo "run 'git submodule update --init external/gtest/src' in the repository root."; exit 1; }
	$(Q)for f in $(PREREQ_FILES); do test -e "$$f" || { \
	    echo "prerequisite not found ($$f);"; \
	    echo "run 'make dcap_prebuilts' in the repository root."; exit 1; }; done

clean:
	$(Q)rm -rf $(BUILD_PATH)

# Prerequisites are expanded as the rule is read, when a test Makefile has not
# yet had a chance to set EXTRA_OBJS; the second expansion sees the full list.
.SECONDEXPANSION:

$(BIN_PATH)/UnitTests: $$(OBJS) | $(BIN_PATH)
	$(call SAY,LINK,=>,$@)
	$(Q)$(CXX) $(CXXFLAGS) $(OBJS) $(LD_GTEST) $(LDFLAGS) -o $@

$(OBJ_TEST_PATH)/%.o: $(TEST_PATH)/%.cpp | $(OBJ_TEST_PATH)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) -c $(CXXFLAGS) $(TEST_INCLUDE) $< -o $@

$(OBJ_MOCK_PATH)/%.o: $(TEST_PATH)/mock/%.cpp | $(OBJ_MOCK_PATH)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) -c $(CXXFLAGS) $(TEST_INCLUDE) $< -o $@

$(OBJ_SRC_PATH)/%.o: $(SRC_PATH)/%.cpp | $(OBJ_SRC_PATH)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) -c $(CXXFLAGS) $(SRC_INCLUDE) $< -o $@

$(OBJ_SRC_PATH)/%.o: $(SRC_PATH)/%.c | $(OBJ_SRC_PATH)
	$(call SAY,CC,<=,$<)
	$(Q)$(CC) -c $(CFLAGS) $(SRC_INCLUDE) $< -o $@

$(BIN_PATH) $(OBJ_TEST_PATH) $(OBJ_MOCK_PATH) $(OBJ_SRC_PATH):
	$(Q)mkdir -p $@

# After `all`, so the `coverage` target it brings in does not take over as the
# default goal.
include $(ROOT_PATH)/coverage-report.mk

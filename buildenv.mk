#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

# -----------------------------------------------------------------------------
# Function : parent-dir
# Arguments: 1: path
# Returns  : Parent dir or path of $1, with final separator removed.
# -----------------------------------------------------------------------------
parent-dir = $(patsubst %/,%,$(dir $(1:%/=%)))

# -----------------------------------------------------------------------------
# Macro    : my-dir
# Returns  : the directory of the current Makefile
# Usage    : $(my-dir)
# -----------------------------------------------------------------------------
my-dir = $(realpath $(call parent-dir,$(lastword $(MAKEFILE_LIST))))


ROOT_DIR              := $(call my-dir)
ifneq ($(words $(subst :, ,$(ROOT_DIR))), 1)
  $(error main directory cannot contain spaces nor colons)
endif

# Packaging output root (contains bin/, deb/, rpm/ artifact dirs).
# Override when vendored, e.g. PKG_OUT_ROOT_DIR=$(ROOT_DIR)/../linux/installer
PKG_OUT_ROOT_DIR       ?= $(ROOT_DIR)/build_infrastructure/linux/installer
export PKG_OUT_ROOT_DIR
# When FLATTEN_PKG_OUT_DIR=1, packages will be placed directly in PKG_OUT_ROOT_DIR/<type> (e.g. deb/, rpm/, bin/)
# otherwise they will be placed in subdirs by component (e.g. deb/libsgx-enclave-common/)
FLATTEN_PKG_OUT_DIR    ?= 0
export FLATTEN_PKG_OUT_DIR

# OFFLINE_BUILD=1: never reach the network; a step that needs a fetch fails instead.
# Exported to sub-makes and build_infrastructure/ scripts. See README.md, "Offline builds".
OFFLINE_BUILD          ?= 0
ifneq ($(words $(OFFLINE_BUILD))-$(filter-out 0 1,$(OFFLINE_BUILD)),1-)
  $(error OFFLINE_BUILD must be 0 or 1, got '$(OFFLINE_BUILD)')
endif
export OFFLINE_BUILD

# WERROR=0: don't turn compiler warnings into errors (drops the blanket -Werror),
# e.g. for a distribution build with a newer compiler. Default 1 keeps the strict
# behavior. Targeted -Werror=<warning> flags are unaffected. See README.md.
WERROR                 ?= 1
ifneq ($(words $(WERROR))-$(filter-out 0 1,$(WERROR)),1-)
  $(error WERROR must be 0 or 1, got '$(WERROR)')
endif
export WERROR
WERROR_FLAG            := $(if $(filter 1,$(WERROR)),-Werror)


#--------------------------------------------------------------------------------------
# Function: get_distr_info
# Arguments: 1: the grep keyword to be searched from /etc/os-release
# Returns: Return the value for the Linux distribution info corresponding to the keyword
#---------------------------------------------------------------------------------------
get_distr_info = $(patsubst "%",%,$(shell grep $(1) /etc/os-release 2> /dev/null | awk -F'=' '{print $$2}'))

DISTR_ID := $(call get_distr_info, '^ID=')
DISTR_VER := $(call get_distr_info, '^VERSION_ID=')

# Release packaging format selection (used by top-level "release" target)
# Override with RELEASE_PKG_FORMAT=deb|rpm; otherwise auto-detect.
# NOTE: Auto-detection and validation only trigger when building packaging targets (deb_*, rpm_*, release).
# This avoids parse-time errors on clean/distclean and other non-packaging targets.
RELEASE_PKG_FORMAT ?= auto

DEB_LIKE_IDS := ubuntu debian
RPM_LIKE_IDS := rhel centos fedora rocky almalinux amzn ol sles opensuse opensuse-leap suse
OS_RELEASE_ID_LIKE := $(call get_distr_info, '^ID_LIKE=')

# Check if any packaging target is being built
_NEEDS_PKG_FORMAT := $(if $(filter release deb% rpm%,$(MAKECMDGOALS)),yes,)

# Only validate/auto-detect RELEASE_PKG_FORMAT when packaging targets are needed
ifeq ($(_NEEDS_PKG_FORMAT),yes)
ifeq ($(RELEASE_PKG_FORMAT),auto)
# Auto-detect if not explicitly set
PKG_OS_HINT := $(if $(filter $(DISTR_ID) $(OS_RELEASE_ID_LIKE),$(DEB_LIKE_IDS)),deb,$(if $(filter $(DISTR_ID) $(OS_RELEASE_ID_LIKE),$(RPM_LIKE_IDS)),rpm,))
PKG_DB_HINT := $(shell if [ -e /var/lib/dpkg/status ] && [ ! -d /var/lib/rpm ] && [ ! -d /usr/lib/sysimage/rpm ]; then echo deb; elif { [ -d /var/lib/rpm ] || [ -d /usr/lib/sysimage/rpm ]; } && [ ! -e /var/lib/dpkg/status ]; then echo rpm; fi)
PKG_CMD_HINT := $(shell if command -v dpkg >/dev/null 2>&1 && ! command -v rpm >/dev/null 2>&1; then echo deb; elif command -v rpm >/dev/null 2>&1 && ! command -v dpkg >/dev/null 2>&1; then echo rpm; fi)
RELEASE_PKG_FORMAT := $(firstword $(PKG_OS_HINT) $(PKG_DB_HINT) $(PKG_CMD_HINT))
ifeq ($(RELEASE_PKG_FORMAT),)
$(error Unable to auto-detect packaging format (DISTR_ID='$(DISTR_ID)', ID_LIKE='$(OS_RELEASE_ID_LIKE)'). Set RELEASE_PKG_FORMAT=deb|rpm)
endif
endif

# Validate format is one of: auto, deb, rpm
ifneq (,$(filter $(RELEASE_PKG_FORMAT),auto deb rpm))
else
$(error RELEASE_PKG_FORMAT must be one of: auto, deb, rpm)
endif
endif

#--------------------------------------------------------------------------------------
# Function: get_full_version
# Arguments: 1: the version name of library
# Returns: Return the full version.
#---------------------------------------------------------------------------------------
get_full_version = $(shell awk '$$2 ~ /$1/ { print substr($$3, 2, length($$3) - 2); }' $(SE_VERSION_FILE))

#--------------------------------------------------------------------------------------
# Function: get_major_version
# Arguments: 1: the version name of library
# Returns: Return the major version.
#---------------------------------------------------------------------------------------
get_major_version = $(word 1,$(subst ., ,$(call get_full_version,$1)))

COMMON_DIR                := $(ROOT_DIR)/common
SE_VERSION_FILE           := $(COMMON_DIR)/inc/internal/se_version.h
LINUX_EXTERNAL_DIR        := $(ROOT_DIR)/external
# sgx-emm headers, consumed in place from the submodule (not linked into common/inc)
SGX_EMM_INC_DIR           := $(LINUX_EXTERNAL_DIR)/sgx-emm/emm_src/include
LINUX_ENCLAVE_RUNTIME_DIR := $(ROOT_DIR)/enclave_runtime
LINUX_SDK_DIR             := $(ROOT_DIR)/sdk
LIBUNWIND_DIR             := $(ROOT_DIR)/sdk/cpprt/linux/libunwind
SDK_VERSION_DEFAULT       := $(call get_full_version,STRFILEVER_DEFAULT)

# Set repo-wide SGX_SDK_VERSION (all components within this repo)with default fallback
SGX_SDK_VERSION           ?= $(SDK_VERSION_DEFAULT)
# Version override specifically for components which are part of the SDK package (incl. libsgx_headers)
SDK_VERSION               ?= $(SGX_SDK_VERSION)
# Version override specifically for components which are part of the Enclave Runtime package (incl. libsgx_enclave_common, libsgx_urts)
ENCLAVE_RUNTIME_VERSION   ?= $(SGX_SDK_VERSION)

# Export globally for sub-makes/shell scripts
export SGX_SDK_VERSION
export SDK_VERSION
export ENCLAVE_RUNTIME_VERSION

# Limitation: some targets currently embed version info from SE_VERSION_FILE at build time,
# while installer/deb/rpm packaging flows consume SDK_VERSION or ENCLAVE_RUNTIME_VERSION
# (with SGX_SDK_VERSION retained as a backward-compatible fallback).
# Until we add a dedicated target that generates the version file from a template, keep
# mismatch as warning-only and continue the build.
ifneq ($(SGX_SDK_VERSION),$(SDK_VERSION_DEFAULT))
$(warning Non-fatal version mismatch: requested SGX_SDK_VERSION=$(SGX_SDK_VERSION), but $(SE_VERSION_FILE) defines $(SDK_VERSION_DEFAULT). This legacy fallback may still affect package versions when SDK_VERSION/ENCLAVE_RUNTIME_VERSION are not set. Continuing.)
endif
ifneq ($(SDK_VERSION),$(SDK_VERSION_DEFAULT))
$(warning Non-fatal version mismatch: requested SDK_VERSION=$(SDK_VERSION), but $(SE_VERSION_FILE) defines $(SDK_VERSION_DEFAULT). SDK package metadata/artifacts use SDK_VERSION, while some compiled outputs may still embed the header version. Continuing.)
endif
ifneq ($(ENCLAVE_RUNTIME_VERSION),$(SDK_VERSION_DEFAULT))
$(warning Non-fatal version mismatch: requested ENCLAVE_RUNTIME_VERSION=$(ENCLAVE_RUNTIME_VERSION), but $(SE_VERSION_FILE) defines $(SDK_VERSION_DEFAULT). Enclave Runtime package metadata/artifacts use ENCLAVE_RUNTIME_VERSION, while some compiled outputs may still embed the header version. Continuing.)
endif

CP    := cp -f
LN    := ln -sf
MKDIR := mkdir -p
STRIP := strip
OBJCOPY := objcopy
READELF := readelf
NIPX := .nipx
NIPD := .nipd
NIPRODT := .niprod
CC ?= gcc

# -dumpfullversion -dumpversion returns the full version on all GCC versions
# (GCC >= 7 changed -dumpversion to only print the major number)
CC_VERSION := $(shell $(CC) -dumpfullversion -dumpversion 2>/dev/null || $(CC) -dumpversion 2>/dev/null)
CC_VERSION_MAJOR := $(shell echo $(CC_VERSION) | cut -f1 -d.)
CC_VERSION_MINOR := $(shell echo $(CC_VERSION) | cut -s -f2 -d.)
CC_NO_LESS_THAN_8 := $(shell [ $(CC_VERSION_MAJOR) -ge 8 ] && echo 1 || echo 0)
CC_NO_LESS_THAN_12 := $(shell [ $(CC_VERSION_MAJOR) -ge 12 ] && echo 1 || echo 0)

ifeq ($(CC_NO_LESS_THAN_12), 1)
    FORTIFY_SOURCE_VAL := 3
else
    FORTIFY_SOURCE_VAL := 2
endif

# clean the content of 'INCLUDE' - this variable will be set by vcvars32.bat
# thus it will cause build error when this variable is used by our Makefile,
# when compiling the code under Cygwin tainted by MSVC environment settings.
INCLUDE :=

# this will return the path to the file that included the buildenv.mk file
CUR_DIR := $(realpath $(call parent-dir,$(lastword $(wordlist 2,$(words $(MAKEFILE_LIST)),x $(MAKEFILE_LIST)))))

# Normalize DEBUG: 0 or empty behaves as unset, any other value becomes 1.
# Drop the original override so recursive makes receive the normalized value.
# After this, both a plain "ifdef DEBUG" and an explicit "ifeq ($(DEBUG), 1)"
# agree: defined (always 1) => debug, undefined => release.
ifneq ($(origin DEBUG),undefined)
    override MAKEOVERRIDES := $(filter-out DEBUG=%,$(MAKEOVERRIDES))
    ifeq ($(filter-out 0,$(strip $(DEBUG))),)
        override undefine DEBUG
        unexport DEBUG
    else
        override DEBUG := 1
        export DEBUG
    endif
endif

ifeq ($(DEBUG), 1)
    COMMON_FLAGS += -O0 -ggdb -DDEBUG -UNDEBUG
    COMMON_FLAGS += -DSE_DEBUG_LEVEL=SE_TRACE_DEBUG
else
    COMMON_FLAGS += -O2 -D_FORTIFY_SOURCE=$(FORTIFY_SOURCE_VAL) -UDEBUG -DNDEBUG
endif

ifdef SE_SIM
    COMMON_FLAGS += -DSE_SIM
endif

ifdef SERVTD_ATTEST
    COMMON_FLAGS += -DSERVTD_ATTEST
endif

ifeq ($(CC_NO_LESS_THAN_8), 1)
    COMMON_FLAGS += -fstack-clash-protection
endif

COMMON_FLAGS += -ffunction-sections -fdata-sections -fstack-protector-strong -D_GLIBCXX_ASSERTIONS

# turn on compiler warnings as much as possible
COMMON_FLAGS += -Wall -Wextra -Winit-self -Wpointer-arith -Wreturn-type \
		-Waddress -Wsequence-point -Wformat-security \
		-Wmissing-include-dirs -Wfloat-equal -Wundef -Wshadow \
		-Wcast-align -Wconversion -Wredundant-decls -Wimplicit-fallthrough

# additional warnings flags for C
CFLAGS += -Wjump-misses-init -Wstrict-prototypes -Wunsuffixed-float-constants

# additional warnings flags for C++
CXXFLAGS += -Wnon-virtual-dtor

CXXFLAGS += -std=c++17

.DEFAULT_GOAL := all
# this turns off the RCS / SCCS implicit rules of GNU Make
% : RCS/%,v
% : RCS/%
% : %,v
% : s.%
% : SCCS/s.%

# If a rule fails, delete $@.
.DELETE_ON_ERROR:

HOST_FILE_PROGRAM := file

UNAME := $(shell uname -m)
ifneq (,$(findstring 86,$(UNAME)))
    HOST_ARCH := x86
    ifneq (,$(shell $(HOST_FILE_PROGRAM) -L $(SHELL) | grep 'x86[_-]64'))
        HOST_ARCH := x86_64
    endif
else
    $(info Unknown host CPU architecture $(UNAME))
    $(error Aborting)
endif

# Use per-variant build directories for CVE-2020-0551 mitigations
ifeq ($(MITIGATION-CVE-2020-0551), LOAD)
	BUILD_DIR := $(ROOT_DIR)/build/linuxLOAD
else ifeq ($(MITIGATION-CVE-2020-0551), CF)
	BUILD_DIR := $(ROOT_DIR)/build/linuxCF
else
	BUILD_DIR := $(ROOT_DIR)/build/linux
endif

# Short, always-distinct per-variant tag (linux / linuxLOAD / linuxCF) used to
# key intermediate build trees of components that compile out-of-line (e.g. the
# external CMake/object dirs). Keeping each variant's objects in their own tree
# is what lets the LOAD/CF/default passes be rebuilt without a clean in between.
BUILD_VARIANT := $(notdir $(BUILD_DIR))

# Every tag the branch above can produce. Components whose output root holds one
# subtree per variant clean by naming these, rather than removing the root, so a
# mistyped root cannot take an unrelated directory with it. The check keeps the
# list honest: adding a flavor above without extending it fails the build here.
SGX_BUILD_VARIANTS := linux linuxLOAD linuxCF
ifeq ($(filter $(BUILD_VARIANT),$(SGX_BUILD_VARIANTS)),)
  $(error SGX_BUILD_VARIANTS does not list '$(BUILD_VARIANT)' - add it)
endif

ifeq "$(findstring __INTEL_COMPILER, $(shell $(CC) -E -dM -xc /dev/null))" "__INTEL_COMPILER"
  ifeq ($(shell test -f /usr/bin/dpkg; echo $$?), 0)
    ADDED_INC := -I /usr/include/$(shell dpkg-architecture -qDEB_BUILD_MULTIARCH)
  endif
endif

ARCH := $(HOST_ARCH)
ifeq "$(findstring -m32, $(CXXFLAGS))" "-m32"
  ARCH := x86
endif

ifeq ($(ARCH), x86)
COMMON_FLAGS += -DITT_ARCH_IA32
else
COMMON_FLAGS += -DITT_ARCH_IA64
endif


CET_FLAGS :=
# Link-time companion to CET_FLAGS: forces the psABI CET property (IBT + SHSTK)
# into the output .note.gnu.property regardless of the input objects, so the
# shipped untrusted binaries always advertise CET (see the COMMON_LDFLAGS use
# below for why the compile-time -fcf-protection alone is not enough).
CET_LDFLAGS :=
ifeq ($(CC_NO_LESS_THAN_8), 1)
    CET_FLAGS += -fcf-protection
    CET_LDFLAGS += -Wl,-z,ibt -Wl,-z,shstk
endif

CFLAGS   += $(COMMON_FLAGS)
CXXFLAGS += $(COMMON_FLAGS)

# Enable the security flags
COMMON_LDFLAGS := -Wl,-z,relro,-z,now,-z,noexecstack

# Stamp a .note.gnu.build-id into the untrusted binaries so a shipped library can
# be tied back to the exact build it came from (coredump and debuginfo matching),
# which the SDK's own make otherwise never emits - only the distro packaging path
# adds one, so the same library ships identified as a .deb and anonymous here.
# The style is pinned rather than left to the toolchain default: sha1 hashes the
# output, so it stays identical across rebuilds of identical content, whereas a
# uuid-style id is random and would break the reproducible build. Enclave links
# filter this back out below - trusted code is shipped as static archives, which
# have no link step to stamp, and an enclave's identity is its measurement.
BUILD_ID_LDFLAGS := -Wl,--build-id=sha1
COMMON_LDFLAGS   += $(BUILD_ID_LDFLAGS)

# mitigation options
MITIGATION_INDIRECT ?= 0
MITIGATION_RET ?= 0
MITIGATION_C ?= 0
MITIGATION_ASM ?= 0
MITIGATION_AFTERLOAD ?= 0
MITIGATION_LIB_PATH :=

ifeq ($(MITIGATION-CVE-2020-0551), LOAD)
    MITIGATION_C := 1
    MITIGATION_ASM := 1
    MITIGATION_INDIRECT := 1
    MITIGATION_RET := 1
    MITIGATION_AFTERLOAD := 1
    MITIGATION_LIB_PATH := cve_2020_0551_load
else ifeq ($(MITIGATION-CVE-2020-0551), CF)
    MITIGATION_C := 1
    MITIGATION_ASM := 1
    MITIGATION_INDIRECT := 1
    MITIGATION_RET := 1
    MITIGATION_AFTERLOAD := 0
    MITIGATION_LIB_PATH := cve_2020_0551_cf
endif

ifeq ($(MITIGATION_C), 1)
ifeq ($(MITIGATION_INDIRECT), 1)
    MITIGATION_CFLAGS += -mindirect-branch-register
endif
ifeq ($(MITIGATION_RET), 1)
ifeq ($(CC_NO_LESS_THAN_8), 1)
    MITIGATION_CFLAGS += -fcf-protection=none
endif
    MITIGATION_CFLAGS += -mfunction-return=thunk-extern
endif
endif

ifeq ($(MITIGATION_ASM), 1)
    MITIGATION_ASFLAGS += -fno-plt
ifeq ($(MITIGATION_AFTERLOAD), 1)
    MITIGATION_ASFLAGS += -Wa,-mlfence-after-load=yes -Wa,-mlfence-before-indirect-branch=memory
else
    MITIGATION_ASFLAGS += -Wa,-mlfence-before-indirect-branch=all
endif
ifeq ($(MITIGATION_RET), 1)
    MITIGATION_ASFLAGS += -Wa,-mlfence-before-ret=shl
endif
endif

MITIGATION_CFLAGS += $(MITIGATION_ASFLAGS)

# Enable Intel CET (IBT + SHSTK) in every flavor. These flags go on the shared
# CFLAGS/CXXFLAGS and target the untrusted host binaries. Trusted (enclave)
# makefiles append ENCLAVE_CFLAGS onto the same vars, but that does not enable
# enclave CET: the mitigation flavors cancel it via ENCLAVE_CFLAGS' trailing
# -fcf-protection=none (last wins), and in the default flavor the endbr pads are
# an inert no-op (trts asm carries no .note.gnu.property, so the psABI AND-merge
# drops the property from the enclave image, and the sign tool leaves CET
# un-required). CET is compatible with the CVE-2020-0551 (LVI) return thunk: GCC
# emits the endbr64 pads and .note.gnu.property markers without touching a single
# LVI instruction, so the old `ifneq ($(MITIGATION_RET), 1)` gate was unwarranted
# - and collateral: the untrusted mitigation-flavor archives (libsgx_utls.a,
# libtdx_tls.a) carry no return thunk at all, yet the gate stripped their CET.
CFLAGS   += $(CET_FLAGS)
CXXFLAGS += $(CET_FLAGS)

# Optional: the QA tests include this file from their own trees, where ROOT_DIR
# is not the repository root and there is nothing to instrument.
-include $(ROOT_DIR)/coverage.mk
CFLAGS         += $(COVERAGE_CFLAGS)
CXXFLAGS       += $(COVERAGE_CXXFLAGS)
COMMON_LDFLAGS += $(COVERAGE_LDFLAGS)

# V=1 (or VERBOSE=1) shows every command line; defines $(Q). Optional for the
# same reason as coverage.mk. Keep includes below CUR_DIR: it reads MAKEFILE_LIST.
-include $(ROOT_DIR)/verbose.mk

# Force the CET property at link time on the untrusted binaries. -fcf-protection
# only marks our own objects; the linker's psABI AND-merge still drops IBT/SHSTK
# from the final note whenever *any* input lacks the property - e.g. an
# un-instrumented third-party static lib (librdrand, ittnotify) or a glibc CRT
# startup object that the distro did not CET-mark. Whether that happens varies by
# toolchain (glibc CRT marking, and the binutils x86-used-note default that
# stamps a property-only note onto un-instrumented objects), so the note is
# present on some distros and absent on others. -Wl,-z,ibt -Wl,-z,shstk makes it
# deterministic. Enclave links filter this back out below, keeping trusted code
# CET-free by design. The CVE-2020-0551 mitigation flavors compile with
# -fcf-protection=none (no endbr), so the note must not be forced there - a binary
# advertising IBT/SHSTK without endbr would fault under IBT enforcement; gate on
# the same MITIGATION_RET condition that governs CET_FLAGS above.
ifneq ($(MITIGATION_RET), 1)
COMMON_LDFLAGS += $(CET_LDFLAGS)
endif

# Compiler and linker options for an Enclave
#
# We are using '--export-dynamic' so that `g_global_data_sim' etc.
# will be exported to dynamic symbol table.
#
# When `pie' is enabled, the linker (both BFD and Gold) under Ubuntu 14.04
# will hide all symbols from dynamic symbol table even if they are marked
# as `global' in the LD version script.
ENCLAVE_CFLAGS   = -ffreestanding -nostdinc -fvisibility=hidden -fpie -fno-strict-overflow -fno-delete-null-pointer-checks
ENCLAVE_CXXFLAGS = $(ENCLAVE_CFLAGS) -nostdinc++
# Enclaves cannot link libgcov, so --coverage never belongs here even when the
# untrusted part of the same build is instrumented.
ENCLAVE_LDFLAGS  = $(filter-out --coverage $(CET_LDFLAGS) $(BUILD_ID_LDFLAGS),$(COMMON_LDFLAGS)) -Wl,-Bstatic -Wl,-Bsymbolic -Wl,--no-undefined \
                   -Wl,-pie,-eenclave_entry -Wl,--export-dynamic  \
                   -Wl,--defsym,__ImageBase=0

ENCLAVE_CFLAGS += $(MITIGATION_CFLAGS)
# Trusted Makefiles append ENCLAVE_CFLAGS to CFLAGS instead of going through a
# shared trusted buildenv.mk, so the instrumentation is cancelled rather than
# filtered out - leaving it on would need libgcov, which enclaves cannot link.
ifeq ($(COVERAGE),1)
    ENCLAVE_CFLAGS += -fno-profile-arcs -fno-test-coverage
endif
ENCLAVE_ASFLAGS = $(MITIGATION_ASFLAGS)

# 'USE_OPT_LIBS' no longer selects anything -- Intel IPP crypto plus the
# open-sourced string/math sources are the only build flavor. What remains is a
# permanent guard so a stale command line fails loudly with a migration hint
# rather than silently building something other than what was asked for.
ifeq ($(USE_OPT_LIBS), 0)
$(error ERROR: USE_OPT_LIBS=0 (SGXSSL/OpenSSL crypto) was removed in 2.31. The SDK now always builds sgx_tcrypto against Intel(R) IPP crypto; the sgx_tcrypto API and header are unchanged, so no enclave source changes are needed -- just drop the flag. If you need OpenSSL's wider libcrypto inside an enclave, link the standalone Intel(R) SGX SSL library (https://github.com/intel/intel-sgx-ssl) into your enclave instead.)
else ifneq ($(filter 2 3,$(USE_OPT_LIBS)),)
$(error ERROR: USE_OPT_LIBS=$(USE_OPT_LIBS) (optimized string/math) was removed; the last release supporting it is 2.29. Use USE_OPT_LIBS=1 (IPP - default).)
else ifneq ($(origin USE_OPT_LIBS), undefined)
# 'origin', not 'ifdef': an explicitly empty 'make USE_OPT_LIBS=' must still be
# rejected, and ifdef treats an empty value as undefined. Reaching the test below
# therefore means the user did set the variable -- an omitted flag never gets
# here, so the build stays silent by default.
ifneq ($(USE_OPT_LIBS), 1)
$(error ERROR: invalid USE_OPT_LIBS=$(USE_OPT_LIBS); the only valid value is 1 (IPP - default).)
endif
endif


IPP_SUBDIR = no_mitigation
ifeq ($(MITIGATION-CVE-2020-0551), LOAD)
    IPP_SUBDIR = cve_2020_0551_load
else ifeq ($(MITIGATION-CVE-2020-0551), CF)
    IPP_SUBDIR = cve_2020_0551_cf
endif


SGX_IPP_DIR     := $(ROOT_DIR)/external/ippcp_internal
SGX_IPP_INC     := $(SGX_IPP_DIR)/inc
IPP_LIBS_DIR    := $(SGX_IPP_DIR)/lib/linux/intel64/$(IPP_SUBDIR)
LD_IPP          := -lippcp

######## SGX SDK Settings (source layout) ########
SGX_HEADER_DIR := $(ROOT_DIR)/sdk/include

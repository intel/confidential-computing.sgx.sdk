#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

include buildenv.mk

.PHONY: all tips preparation dcap_prebuilts check_mitigation_toolchain sdk_no_mitigation sdk clean rebuild servtd_attest servtd_attest_preparation clean_legacy_emm_links ipp sdk_install_pkg_no_mitigation sdk_install_pkg sdk_install_pkg_from_source

all: tips

tips:
	@echo "Tips:"
	@echo "     This \"make\" command will show tips only and make nothing."
	@echo "     1. If you want to build Intel(R) SGX SDK with default configuration (with all mitigation modes for CVE-2020-0551), please take the following steps:"
	@echo "        1) ensure that you have installed required tools described in BUILDING.md in same directory"
	@echo "        2) enter the command: \"make sdk\"    Note: see BUILDING.md for supported build flavors (e.g. \$$DEBUG); default is release mode"
	@echo "     2. If you want to build  Intel(R) SGX PSW enclave runtime components (uRTS, enclave_common libs), please take the following steps:"
	@echo "        1) ensure that you have installed required tools described in BUILDING.md in same directory"
	@echo "        2) enter the command: \"make enclave_runtime\""
	@echo "     3. If you want to build other targets, please also follow BUILDING.md in same directory"
	@echo "     ----------------------------------------------------------------"
	@echo "     Prerequisite: run \"make preparation\" to prepare the source code before building other targets."
	@echo "     For a build without network access, pass OFFLINE_BUILD=1 to every make command (see BUILDING.md)."
	@echo "     To keep compiler warnings from failing the build (e.g. with a newer compiler), pass WERROR=0 (see BUILDING.md)."
	@echo "     ----------------------------------------------------------------"	
	@echo "     Other targets:"
	@echo "        1) make release           : build all install packages for release (SDK and PSW components). Packaging type (DEB/RPM) is auto-detected (override via \$$RELEASE_PKG_FORMAT)"
	@echo "        2) make sdk_no_mitigation : build Intel(R) SGX SDK without any mitigation for CVE-2020-0551"
	@echo "        3) make servtd_attest     : build Intel(R) SGX SDK components required for Service TD Attestation support (TDX-specific, non-enclave build flavor); requires \"servtd_attest_preparation\" to be run first"
	@echo "        4) make ipp               : build Intel(R) IPP Crypto library for Intel(R) SGX SDK"
	@echo "        5) make [deb|rpm]         : build all the deb/rpm packages (libsgx-enclave-common, libsgx-urts, libsgx-headers, sgx-sdk(RPM-only))"
	@echo "        6) make sdk_install_pkg_no_mitigation : generate Intel(R) SGX SDK install package without mitigation for CVE-2020-0551"
	@echo "        7) make sdk_install_pkg               : generate Intel(R) SGX SDK install package with all mitigation modes for CVE-2020-0551"
	@echo "        8) make sdk_install_pkg_from_source   : generate Intel(R) SGX SDK install package from source code including IPP Crypto"
	@echo "        9) make [deb|rpm]_enclave_runtime     : build the deb/rpm packages for enclave runtime components (uRTS, enclave_common libs)"
	@echo "       10) make [deb|rpm]_libsgx_headers_pkg  : build the deb/rpm packages for libsgx-headers development package"
	@echo "     ----------------------------------------------------------------"

IPP_LIB_DIR := external/ippcp_internal/lib/linux/intel64
IPP_SRC_PROBE := external/ippcp_internal/ipp-crypto/CMakeLists.txt

# Offline with USE_PREBUILT_IPP unset: prebuilt if `download_prebuilt.sh --check` finds one
# locally, else build from source. Deferred and memoized: only the preparation recipe probes.
ifeq ($(OFFLINE_BUILD)-$(origin USE_PREBUILT_IPP),1-undefined)
IPP_OFFLINE_AUTO := 1
USE_PREBUILT_IPP = $(eval USE_PREBUILT_IPP := $(if $(shell $(ROOT_DIR)/build_infrastructure/download_prebuilt.sh --check && echo ok),yes,no))$(USE_PREBUILT_IPP)
endif
USE_PREBUILT_IPP ?= yes

preparation: dcap_prebuilts clean_legacy_emm_links
ifeq ($(OFFLINE_BUILD),1)
# Offline: no submodule update; each step below fails if its source is missing.
	@echo "OFFLINE_BUILD=1: not updating git submodules; using the sources already in the tree."
else
# As SDK build needs to clone and patch openmp, we cannot support the mode that download the source from github as zip.
# Only enable the download from git
	git submodule update --init --recursive
endif
# openmp prep (fetch + patch openmp_code in place) is self-contained in its own Makefile.
	$(MAKE) -C external/openmp preparation

# protobuf prep (patch protobuf_code + abseil-cpp in place) is self-contained in its own Makefile.
	$(MAKE) -C external/protobuf preparation
# sgx-emm prep (fetch emm_src if missing) is self-contained in its own Makefile.
	$(MAKE) -C external/sgx-emm preparation
# cbor prep (patch libcbor in place) is self-contained in its own Makefile; archives build later during 'make sdk'.
	$(MAKE) -C external/cbor preparation
# ipp-crypto prep (patch in place) is self-contained in its own Makefile; built only by 'make ipp'.
# Offline with prebuilt IPP its source is optional (only 'make ipp' needs it).
# Shell conditionals, not ifeq, keep the USE_PREBUILT_IPP probe deferred.
	$(Q)if [ "$(OFFLINE_BUILD)-$(USE_PREBUILT_IPP)" = 1-yes ] && [ ! -f $(IPP_SRC_PROBE) ]; then \
		echo "NOTE: $(dir $(IPP_SRC_PROBE)) is absent; skipped, as prebuilt IPP Crypto is in use (only 'make ipp' needs it)."; \
	else \
		echo "$(MAKE) -C external/ippcp_internal preparation"; \
		$(MAKE) -C external/ippcp_internal preparation; \
	fi
# libcxxrt prep (patch libcxxrt_code in place) is self-contained in its own Makefile.
	$(MAKE) -C external/libcxxrt preparation
	$(Q)if [ "$(USE_PREBUILT_IPP)" = yes ]; then \
		echo ./build_infrastructure/download_prebuilt.sh; \
		./build_infrastructure/download_prebuilt.sh || exit 1; \
		echo "Preparation finished. NOTE: IPP Crypto libraries are in place in $(IPP_LIB_DIR)."; \
		echo "If you want to compile IPP Crypto libraries from source, run \"make preparation USE_PREBUILT_IPP=no\""; \
	else \
		[ -z "$(IPP_OFFLINE_AUTO)" ] || echo "NOTE: OFFLINE_BUILD=1 and no usable prebuilt IPP Crypto libraries were found, so they will be built from source."; \
		echo "Preparation finished. NOTE: IPP Crypto libraries need to be built from source. Run 'make ipp' to build them or use one of the '*_from_source' targets."; \
	fi

dcap_prebuilts:
	./build_infrastructure/download_prebuilt_dcap.sh

# The sgx-emm headers are consumed in place from SGX_EMM_INC_DIR (buildenv.mk).
# external/sgx-emm/create_symlink.sh, which used to link them into common/inc and
# common/inc/internal, was removed; drop any such links an earlier preparation left.
clean_legacy_emm_links:
	$(Q)find common/inc -maxdepth 2 -type l -lname '*sgx-emm/emm_src/include/*' -delete

sdk_no_mitigation:
	$(MAKE) -C sdk/

check_mitigation_toolchain:
	$(Q)./build_infrastructure/build-scripts/check-lvi-mitigation-toolchain.sh $(CC)
	$(Q)./build_infrastructure/build-scripts/check-lvi-mitigation-toolchain.sh $(CXX)

sdk: check_mitigation_toolchain
	$(MAKE) -C sdk/ MODE=$(MODE) MITIGATION-CVE-2020-0551=LOAD SKIP_MITIGATION_INDEPENDENT=1
	$(MAKE) -C sdk/ MODE=$(MODE) MITIGATION-CVE-2020-0551=CF SKIP_MITIGATION_INDEPENDENT=1
	$(MAKE) -C sdk/ MODE=$(MODE)
# Builds sdk/ 3x (LOAD, CF, default): COMPONENTS in every pass, COMPONENTS_DEFAULT_ONLY in
# the default pass only (see sdk/Makefile.source). The CVE-2020-0551 (LVI) mitigation
# produces a different binary per variant for every enclave-side lib. No `clean` between
# passes because each component compiles its objects into its own per-variant tree
# (build/linux{,LOAD,CF}, build/<variant>/obj/..., and externals' build_<variant>/ dirs),
# so no build tree is shared across variants. See BUILD_VARIANT in buildenv.mk.
# SKIP_MITIGATION_INDEPENDENT drops the simulation, untrusted, compat-shim and tool targets
# from the LOAD and CF passes: none of their artifacts is in a per-variant BOM, so the
# installer takes them only from the default pass and the earlier passes were building
# them to be thrown away. See COMPONENTS_DEFAULT_ONLY in sdk/Makefile.source.

servtd_attest:
	$(Q)test -f $(SGX_EMM_INC_DIR)/sgx_mm.h \
		&& test -f external/libcxxrt/libcxxrt_code/src/sgx_disable_print.h || \
		{ echo "Error: Please run 'make servtd_attest_preparation' first"; exit 1; }
	$(MAKE) -C sdk/ servtd_attest SERVTD_ATTEST=1

servtd_attest_preparation: clean_legacy_emm_links
ifneq ($(OFFLINE_BUILD),1)
# Only enable the download from git
	git submodule update --init --recursive external/sgx-emm/emm_src external/libcxxrt/libcxxrt_code
endif
	$(MAKE) -C external/sgx-emm preparation
	$(MAKE) -C external/libcxxrt preparation

# Each flavour configures into its own build_<variant>/ and install_<variant>/
# tree, so they cannot reuse each other's objects and no clean is needed between
# them. They are separate targets rather than recipe lines because make only
# parallelises prerequisites, so `make ipp -j` builds all three at once. Each is
# also complete on its own (e.g. `make ipp-load` exports the headers and license
# too); that shared export is atomic, so concurrent flavours cannot corrupt it.
.PHONY: ipp ipp-prep ipp-load ipp-cf ipp-default
ipp: ipp-load ipp-cf ipp-default

ipp-prep: check_mitigation_toolchain
	$(Q)command -v nasm >/dev/null 2>&1 || (echo "nasm not found, please install nasm" && exit 1)
	$(MAKE) -C external/ippcp_internal/ ensure_patched

# Order-only: the submodule fetch/patch must complete before any flavour starts,
# or parallel builds race on git.
ipp-load: | ipp-prep
	$(MAKE) -C external/ippcp_internal/ MITIGATION-CVE-2020-0551=LOAD

ipp-cf: | ipp-prep
	$(MAKE) -C external/ippcp_internal/ MITIGATION-CVE-2020-0551=CF

ipp-default: | ipp-prep
	$(MAKE) -C external/ippcp_internal/

# Generate SE SDK Install package
sdk_install_pkg_no_mitigation: sdk_no_mitigation
	SDK_VERSION="$(SDK_VERSION)" PKG_OUT_ROOT_DIR="$(PKG_OUT_ROOT_DIR)" ./build_infrastructure/linux/installer/bin/build-installpkg.sh sdk

sdk_install_pkg: sdk
	SDK_VERSION="$(SDK_VERSION)" PKG_OUT_ROOT_DIR="$(PKG_OUT_ROOT_DIR)" ./build_infrastructure/linux/installer/bin/build-installpkg.sh sdk cve-2020-0551

sdk_install_pkg_from_source:
	$(MAKE) ipp
	$(MAKE) sdk
	SDK_VERSION="$(SDK_VERSION)" PKG_OUT_ROOT_DIR="$(PKG_OUT_ROOT_DIR)" ./build_infrastructure/linux/installer/bin/build-installpkg.sh sdk cve-2020-0551

.PHONY: enclave_runtime
enclave_runtime:
	$(MAKE) -C enclave_runtime all

.PHONY: deb_enclave_runtime
deb_enclave_runtime:
	$(MAKE) -C enclave_runtime deb
	
.PHONY: deb_libsgx_headers_pkg
deb_libsgx_headers_pkg:
	SDK_VERSION="$(SDK_VERSION)" PKG_OUT_ROOT_DIR="$(PKG_OUT_ROOT_DIR)" ./build_infrastructure/linux/installer/deb/libsgx-headers/build.sh

# All "PSW" DEBs (urts, enclave_common, libsgx-headers), alias for 'make deb' at this time
# Note: the libsgx-headers package is technically part of SDK but it has historically been treated as a PSW component for packaging purposes in the SGX repo, so preserving it here.
.PHONY: deb_psw_pkg
deb_psw_pkg: deb_enclave_runtime deb_libsgx_headers_pkg

.PHONY: deb
deb: deb_enclave_runtime deb_libsgx_headers_pkg

.PHONY: rpm_enclave_runtime
rpm_enclave_runtime:
	$(MAKE) -C enclave_runtime rpm

.PHONY: rpm_sdk_pkg
rpm_sdk_pkg: sdk
	SDK_VERSION="$(SDK_VERSION)" PKG_OUT_ROOT_DIR="$(PKG_OUT_ROOT_DIR)" ./build_infrastructure/linux/installer/rpm/sdk/build.sh

.PHONY: rpm_libsgx_headers_pkg
rpm_libsgx_headers_pkg:
	SDK_VERSION="$(SDK_VERSION)" PKG_OUT_ROOT_DIR="$(PKG_OUT_ROOT_DIR)" ./build_infrastructure/linux/installer/rpm/libsgx-headers/build.sh

# All "PSW" RPMs (urts, enclave_common, libsgx-headers), = all except the SDK package
# Note: the libsgx-headers package is technically part of SDK but it has historically been treated as a PSW component for packaging purposes in the SGX repo, so preserving it here.
.PHONY: rpm_psw_pkg
rpm_psw_pkg: rpm_enclave_runtime rpm_libsgx_headers_pkg

# All RPMs
# Build in two serial phases on purpose: rpm_sdk_pkg runs the `sdk` target, whose default
# pass writes into the shared build/linux; the enclave-runtime packages build their libs
# (enclave_common/urts) into that SAME dir. Running them as parallel prerequisites under
# -j would let the two passes interleave in one output directory. An order-only prereq on
# the shared rpm_enclave_runtime would force standalone runtime builds to drag in the whole
# SDK, so sequence here instead.
.PHONY: rpm
rpm:
	$(MAKE) rpm_sdk_pkg
	$(MAKE) rpm_enclave_runtime rpm_libsgx_headers_pkg

.PHONY: deb_local_repo rpm_local_repo
deb_local_repo rpm_local_repo:
	@echo "ERROR: $@ target is not supported in this repo at the moment."
	@echo "For holistic packaging, you need to consume this repo vendored into .sgx repo:"
	@echo "https://github.com/intel/confidential-computing.sgx and its targets of the same name"
	@exit 1

clean:
	$(Q)$(MAKE) -C sdk/                               clean
	$(Q)$(MAKE) -C enclave_runtime/                   clean
	$(Q)$(RM)   -r $(ROOT_DIR)/build
	$(Q)$(RM)   -r $(PKG_OUT_ROOT_DIR)/bin/install-sgx-*.bin*.withLicense
	$(Q)$(RM)   -r $(PKG_OUT_ROOT_DIR)/bin/sgx_linux*.bin
	PKG_OUT_ROOT_DIR="$(PKG_OUT_ROOT_DIR)" ./build_infrastructure/linux/installer/deb/libsgx-enclave-common/clean.sh
	PKG_OUT_ROOT_DIR="$(PKG_OUT_ROOT_DIR)" ./build_infrastructure/linux/installer/deb/libsgx-urts/clean.sh
	PKG_OUT_ROOT_DIR="$(PKG_OUT_ROOT_DIR)" ./build_infrastructure/linux/installer/deb/libsgx-headers/clean.sh
	PKG_OUT_ROOT_DIR="$(PKG_OUT_ROOT_DIR)" ./build_infrastructure/linux/installer/rpm/libsgx-enclave-common/clean.sh
	PKG_OUT_ROOT_DIR="$(PKG_OUT_ROOT_DIR)" ./build_infrastructure/linux/installer/rpm/libsgx-urts/clean.sh
	PKG_OUT_ROOT_DIR="$(PKG_OUT_ROOT_DIR)" ./build_infrastructure/linux/installer/rpm/libsgx-headers/clean.sh
	PKG_OUT_ROOT_DIR="$(PKG_OUT_ROOT_DIR)" ./build_infrastructure/linux/installer/rpm/sdk/clean.sh
	$(MAKE) -C external/ippcp_internal/ clean

# A "catch all" target to build the SDK and enclave runtime components (incl. packaging) in their default flavors.

.PHONY: _release_deps
# Same shared-sdk/build/linux hazard as the `rpm` target: sdk_install_pkg runs the
# destructive `sdk` build while $(RELEASE_PKG_FORMAT)_psw_pkg builds the enclave runtime
# into the same dir. Sequence them (SDK first) so they cannot race under -j; keep
# preparation as an order-only prereq.
_release_deps: | preparation
	$(MAKE) sdk_install_pkg
	$(MAKE) $(RELEASE_PKG_FORMAT)_psw_pkg

.PHONY: release
release: preparation _release_deps
	$(Q)set -eu; \
	if [ -t 1 ]; then C_OK='\033[1;32m'; C_RST='\033[0m'; else C_OK=''; C_RST=''; fi; \
	ext='$(RELEASE_PKG_FORMAT)'; \
	if [ "$$ext" = "deb" ]; then sep='_'; dev='dev'; else sep='-'; dev='devel'; fi; \
	cwd="$$(pwd)"; \
	printf "%b\n" "$${C_OK}Release build completed successfully.$${C_RST}"; \
	echo "Artifact root: $(PKG_OUT_ROOT_DIR)"; \
	echo "1) SDK installer (.bin):"; \
	ls -1 "$(PKG_OUT_ROOT_DIR)"/bin/sgx_linux_*_sdk_*.bin | sed "s|^$${cwd}/||; s/^/    * /"; \
	echo "2) PSW package artifacts (format: $(RELEASE_PKG_FORMAT)):"; \
	echo "  - Regular packages:"; \
	find "$(PKG_OUT_ROOT_DIR)/$$ext" -type f -name "libsgx-enclave-common$$sep[0-9]*.$$ext" 2>/dev/null | sort | sed "s|^$${cwd}/||; s/^/    * /"; \
	find "$(PKG_OUT_ROOT_DIR)/$$ext" -type f -name "libsgx-urts$$sep[0-9]*.$$ext" 2>/dev/null | sort | sed "s|^$${cwd}/||; s/^/    * /"; \
	echo "  - Dev packages:"; \
	find "$(PKG_OUT_ROOT_DIR)/$$ext" -type f -name "libsgx-enclave-common-$$dev$$sep[0-9]*.$$ext" 2>/dev/null | sort | sed "s|^$${cwd}/||; s/^/    * /"; \
	find "$(PKG_OUT_ROOT_DIR)/$$ext" -type f -name "libsgx-headers$$sep[0-9]*.$$ext" 2>/dev/null | sort | sed "s|^$${cwd}/||; s/^/    * /";

rebuild:
	$(MAKE) clean
	$(MAKE) all

.PHONY: distclean
distclean:
	$(MAKE) clean
	@# Cleanup
	$(Q)$(RM) -r 'Intel redistributable binary.txt' Master_EULA_for_Intel_Sw_Development_Products.pdf redist.txt
	$(Q)$(RM) -rf external/toolset
ifeq ($(OFFLINE_BUILD),1)
# Offline: keep what could not be fetched again (submodule sources, unpacked prebuilts).
	@echo "NOTE: OFFLINE_BUILD=1: keeping the submodule sources and the unpacked prebuilts"
	@echo "      (prebuilt/, external/ippcp_internal/{inc,lib,license}), as they could not be re-fetched."
	@echo "      To reset the patched submodules (needs their git metadata), run"
	@echo "      'make preparation OFFLINE_BUILD=1 PREPARATION_FORCE_PATCH=1'."
else
	$(Q)find external/ippcp_internal/inc/ -name '*.h' ! -name 'sgx_ippcp.h' -delete
	$(Q)$(RM) -rf external/ippcp_internal/lib/ external/ippcp_internal/license external/ippcp_internal/.prebuilt-*.sha256
	$(Q)$(RM) -rf prebuilt
	git submodule deinit  --all -f
	$(Q)$(RM) -rf external/openmp/openmp_code external/protobuf/protobuf_code
	git submodule update --init --recursive
endif

# Repo-wide `test` and `coverage`. Included down here, not next to buildenv.mk:
# the file defines a `coverage` target, which would become the default goal.
include $(CURDIR)/coverage-report.mk

# The root `all` only prints tips, and `make sdk` rebuilds three times (one pass
# per mitigation flavor), which is not what the coverage counters want.
COV_GOALS := ut-components

# Spelled out here rather than in the include: CI greps this file for the target.
.PHONY: test
test:
# Discovery reads the git index, so a tree without one would pass silently.
	$(Q)test -n "$(UT_DIRS)" || { echo "no directory declares a 'test' target"; exit 1; }
# Every component runs even after one fails, so a single regression does not
# hide the results of the rest; the target still fails if any of them did.
	$(Q)failed=; for d in $(UT_DIRS); do echo "=== test: $$d"; \
	    $(MAKE) -C $$d test || failed="$$failed $$d"; done; \
	test -z "$$failed" || { echo "unit tests failed in:$$failed"; exit 1; }

# The libraries themselves, not just the test binaries: their sources no test
# reaches have to reach the report as uncovered.
.PHONY: ut-components
ut-components:
	$(Q)set -e; for d in $(UT_DIRS); do $(MAKE) -C $$d all; done

# Separate from `test`: these drive an INSTALLED SDK end-to-end, so they need
# `make sdk_install_pkg` and its installer run first, which the unit tests do not.
.PHONY: functest
functest:
	$(Q)$(CURDIR)/test/run_tests.sh

#!/usr/bin/env bash
#
# Copyright(c) 2011-2026 Intel Corporation
# SPDX-License-Identifier: BSD-3-Clause
#

set -euo pipefail

SCRIPT_DIR=$(dirname "$0")
ROOT_DIR="${SCRIPT_DIR}/../../../../.."
BUILD_DIR="${ROOT_DIR}/build/linux"
LINUX_INSTALLER_DIR="${ROOT_DIR}/build_infrastructure/linux/installer"
LINUX_INSTALLER_COMMON_DIR="${LINUX_INSTALLER_DIR}/common"

INSTALL_PATH=${SCRIPT_DIR}/output

# Cleanup
rm -fr ${INSTALL_PATH}

# Get the architecture of the build from generated binary
get_arch()
{
    local a=$(readelf -h $BUILD_DIR/sgx_sign | sed -n '2p' | awk '{print $6}')
    test $a = 01 && echo 'x86' || echo 'x64'
}

ARCH=$(get_arch)

if [[ "$ARCH" != "x64" ]]; then
    echo "ERROR: Only x64 architecture is supported. Got: $ARCH"
    exit 1
fi

# Get the configuration for this package
source ${SCRIPT_DIR}/installConfig.${ARCH}

generate_pkgconfig_files() {
    local TEMPLATE_FOLDER=${SCRIPT_DIR}/pkgconfig/template
    local TARGET_FOLDER=${SCRIPT_DIR}/pkgconfig/${ARCH}
    local VERSION="$1"

    # Create pkgconfig folder for this architecture
    rm -fr ${TARGET_FOLDER}
    mkdir -p ${TARGET_FOLDER}

    # Copy the template files into the folder
    for pkgconfig_file in $(ls -1 ${TEMPLATE_FOLDER}); do
        sed -e "s:@LIB_FOLDER_NAME@:$LIB_DIR:" \
            -e "s:@SDK_PKG_VERSION@:$VERSION:" \
            ${TEMPLATE_FOLDER}/$pkgconfig_file > ${TARGET_FOLDER}/$pkgconfig_file
    done
}

# Get Intel(R) SGX package version
SDK_PKG_VERSION=${SDK_VERSION:-${SDK_PKG_VERSION_DEFAULT:-$(awk '/#define STRFILEVER_DEFAULT/ {print $3}' ${ROOT_DIR}/common/inc/internal/se_version.h|sed 's/^\"\(.*\)\"$/\1/')}}

# Generate pkgconfig files
generate_pkgconfig_files $SDK_PKG_VERSION

# Fetch the gen_source script
cp ${LINUX_INSTALLER_COMMON_DIR}/gen_source/gen_source.py ${SCRIPT_DIR}

# Copy the files according to the BOM
python3 ${SCRIPT_DIR}/gen_source.py --bom=BOMs/sdk_base.txt --deliverydir=${ROOT_DIR}
python3 ${SCRIPT_DIR}/gen_source.py --bom=BOMs/sdk_${ARCH}.txt --deliverydir=${ROOT_DIR} --cleanup=false
if [ "${1:-}" = "cve-2020-0551" ]; then 
    python3 ${SCRIPT_DIR}/gen_source.py --bom=BOMs/sdk_cve_2020_0551_load.txt --deliverydir=${ROOT_DIR} --cleanup=false
    python3 ${SCRIPT_DIR}/gen_source.py --bom=BOMs/sdk_cve_2020_0551_cf.txt --deliverydir=${ROOT_DIR} --cleanup=false
fi
python3 ${SCRIPT_DIR}/gen_source.py --bom=../licenses/BOM_license.txt --deliverydir=${ROOT_DIR} --cleanup=false

# Stamp the concrete SDK version into the consumer-facing buildenv.mk so that
# installed consumers can query $(INSTALLED_SGX_SDK_VERSION) / $(call REQUIRE_SGX_SDK_VERSION,X).
sed -i "s:@SDK_PKG_VERSION@:$SDK_PKG_VERSION:" ${INSTALL_PATH}/package/buildenv.mk

# Create the tarball, reproducibly: C locale + pinned member order, mtime,
# ownership, perms, and archive format so identical content yields a byte-
# identical .bin. mtime tracks the last commit (SOURCE_DATE_EPOCH; caller
# override wins, else 0). See GNU tar, "Making tar Archives More Reproducible":
# https://www.gnu.org/software/tar/manual/html_node/Reproducibility.html
SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-$(git -C "${ROOT_DIR}" log -1 --format=%ct 2>/dev/null || echo 0)}"

# --sort/--clamp-mtime need GNU tar >= 1.28. Every supported build OS ships newer
# (Debian 10 has 1.30); guard so an older or non-GNU tar fails loud instead of
# with an opaque "unrecognized option".
tar_version_line=$(tar --version 2>/dev/null | head -n1)
tar_version=$(printf '%s\n' "${tar_version_line}" | grep -oE '[0-9]+\.[0-9]+' | head -n1)
if [[ "${tar_version_line}" != *"GNU tar"* ]] || \
   [[ "$(printf '%s\n1.28\n' "${tar_version}" | sort -V | head -n1)" != "1.28" ]]; then
    echo "ERROR: reproducible packaging requires GNU tar >= 1.28, found: ${tar_version_line:-none}" >&2
    exit 1
fi

pushd ${INSTALL_PATH} &> /dev/null
# clamp-mtime is a no-op here (staged files are freshly copied, always newer than
# the epoch) but harmless and keeps us literal to the GNU guidance.
# --exclude the output tarball: piping through gzip means tar writes to stdout,
# so it can't self-detect its own archive and would sweep a stale ${TARBALL_NAME}
# from a reused workdir into itself ("file changed as we read it", racy/fatal).
LC_ALL=C tar --sort=name --format=posix \
    --pax-option='exthdr.name=%d/PaxHeaders/%f,delete=atime,delete=ctime' \
    --mtime="@${SOURCE_DATE_EPOCH}" --clamp-mtime \
    --numeric-owner --owner=0 --group=0 \
    --mode='go+u,go-w' \
    --exclude="${TARBALL_NAME}" \
    -cvf - * | gzip --no-name --best > ${TARBALL_NAME}
popd &> /dev/null

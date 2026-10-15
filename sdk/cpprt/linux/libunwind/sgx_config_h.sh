#!/bin/sh
#
# Copyright(c) 2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#
# Enclave edits to the configure-generated include/config.h.
#
# configure.ac registers this as the config.status command for include/config.h,
# so it runs every time config.status writes that header: during configure, and
# again whenever automake's rebuild rules regenerate the header in an existing
# build directory (e.g. `config.status --recheck` after the shared configure
# became newer). Editing the header from autogen.sh instead lost the edit on
# such a regeneration, and the library then silently called mincore().
#
# usage: sgx_config_h.sh <config.h>

set -e

config_h=$1
test -f "$config_h"

#Remove the HAVE_MINCORE because inside SGX doesn't exist mincore() function
sed -i 's/#define HAVE_MINCORE/\/\/#define HAVE_MINCORE/g' "$config_h"

! grep -q '^#define HAVE_MINCORE' "$config_h"

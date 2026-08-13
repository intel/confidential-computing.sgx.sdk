/*
 * Copyright(c) 2026 Intel Corporation
 * SPDX-License-Identifier: BSD-3-Clause
 */

#include <stdint.h>
#include <string.h>

#include "crypto_wrapper.h"

#include "gtest/gtest.h"

namespace {

// RFC 4493 (AES-CMAC) example key and messages.
const sgx_key_128bit_t kKey = {
    0x2b, 0x7e, 0x15, 0x16, 0x28, 0xae, 0xd2, 0xa6,
    0xab, 0xf7, 0x15, 0x88, 0x09, 0xcf, 0x4f, 0x3c};

const uint8_t kMessage[] = {
    0x6b, 0xc1, 0xbe, 0xe2, 0x2e, 0x40, 0x9f, 0x96,
    0xe9, 0x3d, 0x7e, 0x11, 0x73, 0x93, 0x17, 0x2a,
    0xae, 0x2d, 0x8a, 0x57, 0x1e, 0x03, 0xac, 0x9c,
    0x9e, 0xb7, 0x6f, 0xac, 0x45, 0xaf, 0x8e, 0x51,
    0x30, 0xc8, 0x1c, 0x46, 0xa3, 0x5c, 0xe4, 0x11};

// Example 2: the first 16 bytes of kMessage.
const uint8_t kMacOf16[] = {
    0x07, 0x0a, 0x16, 0xb4, 0x6b, 0x4d, 0x41, 0x44,
    0xf7, 0x9b, 0xdd, 0x9d, 0xd0, 0x4a, 0x28, 0x7c};

// Example 3: all 40 bytes of kMessage.
const uint8_t kMacOf40[] = {
    0xdf, 0xa6, 0x67, 0x47, 0xde, 0x9a, 0xe6, 0x30,
    0x30, 0xca, 0x32, 0x61, 0x14, 0x97, 0xc8, 0x27};

TEST(SgxCmac128Msg, MatchesTheSingleBlockVector)
{
    sgx_mac_t mac = {0};

    ASSERT_EQ(SGX_SUCCESS, sgx_cmac128_msg(kKey, kMessage, 16, &mac));
    EXPECT_EQ(0, memcmp(mac, kMacOf16, sizeof(kMacOf16)));
}

TEST(SgxCmac128Msg, MatchesThePartialBlockVector)
{
    sgx_mac_t mac = {0};

    ASSERT_EQ(SGX_SUCCESS,
              sgx_cmac128_msg(kKey, kMessage, sizeof(kMessage), &mac));
    EXPECT_EQ(0, memcmp(mac, kMacOf40, sizeof(kMacOf40)));
}

TEST(SgxCmac128Msg, DependsOnTheLengthArgumentOnly)
{
    sgx_mac_t prefix_mac = {0};
    sgx_mac_t full_mac = {0};

    ASSERT_EQ(SGX_SUCCESS, sgx_cmac128_msg(kKey, kMessage, 16, &prefix_mac));
    ASSERT_EQ(SGX_SUCCESS,
              sgx_cmac128_msg(kKey, kMessage, sizeof(kMessage), &full_mac));

    EXPECT_NE(0, memcmp(prefix_mac, full_mac, sizeof(sgx_mac_t)));
}

TEST(SgxCmac128Msg, DependsOnTheKey)
{
    sgx_key_128bit_t other_key;
    memcpy(other_key, kKey, sizeof(other_key));
    other_key[0] ^= 0x01;

    sgx_mac_t mac = {0};
    sgx_mac_t other_mac = {0};

    ASSERT_EQ(SGX_SUCCESS, sgx_cmac128_msg(kKey, kMessage, 16, &mac));
    ASSERT_EQ(SGX_SUCCESS, sgx_cmac128_msg(other_key, kMessage, 16, &other_mac));

    EXPECT_NE(0, memcmp(mac, other_mac, sizeof(sgx_mac_t)));
}

TEST(SgxCmac128Msg, RejectsInvalidArguments)
{
    sgx_mac_t mac = {0};

    EXPECT_EQ(SGX_ERROR_INVALID_PARAMETER,
              sgx_cmac128_msg(NULL, kMessage, 16, &mac));
    EXPECT_EQ(SGX_ERROR_INVALID_PARAMETER,
              sgx_cmac128_msg(kKey, NULL, 16, &mac));
    EXPECT_EQ(SGX_ERROR_INVALID_PARAMETER,
              sgx_cmac128_msg(kKey, kMessage, 0, &mac));
    EXPECT_EQ(SGX_ERROR_INVALID_PARAMETER,
              sgx_cmac128_msg(kKey, kMessage, 16, NULL));
}

}  // namespace

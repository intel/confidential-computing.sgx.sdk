/*
 * Copyright(c) 2026 Intel Corporation
 * SPDX-License-Identifier: BSD-3-Clause
 */

#include <openssl/evp.h>

#include <stdint.h>
#include <string.h>

#include <vector>

#include "crypto_wrapper.h"

#include "gtest/gtest.h"

namespace {

const char kAbc[] = "abc";

// NIST FIPS 180-4 vectors for the message "abc".
const uint8_t kSha256OfAbc[] = {
    0xba, 0x78, 0x16, 0xbf, 0x8f, 0x01, 0xcf, 0xea,
    0x41, 0x41, 0x40, 0xde, 0x5d, 0xae, 0x22, 0x23,
    0xb0, 0x03, 0x61, 0xa3, 0x96, 0x17, 0x7a, 0x9c,
    0xb4, 0x10, 0xff, 0x61, 0xf2, 0x00, 0x15, 0xad};

const uint8_t kSha1OfAbc[] = {
    0xa9, 0x99, 0x3e, 0x36, 0x47, 0x06, 0x81, 0x6a, 0xba, 0x3e,
    0x25, 0x71, 0x78, 0x50, 0xc2, 0x6c, 0x9c, 0xd0, 0xd8, 0x9d};

unsigned int SrcLen()
{
    return static_cast<unsigned int>(strlen(kAbc));
}

TEST(SgxEvpDigest, MatchesTheSha256Vector)
{
    uint8_t digest[EVP_MAX_MD_SIZE] = {0};
    unsigned int digest_len = sizeof(digest);

    ASSERT_EQ(SGX_SUCCESS,
              sgx_EVP_Digest(EVP_sha256(), reinterpret_cast<const uint8_t *>(kAbc),
                             SrcLen(), digest, &digest_len));

    EXPECT_EQ(sizeof(kSha256OfAbc), digest_len);
    EXPECT_EQ(0, memcmp(digest, kSha256OfAbc, sizeof(kSha256OfAbc)));
}

TEST(SgxEvpDigest, HonoursTheRequestedAlgorithm)
{
    uint8_t digest[EVP_MAX_MD_SIZE] = {0};
    unsigned int digest_len = sizeof(digest);

    ASSERT_EQ(SGX_SUCCESS,
              sgx_EVP_Digest(EVP_sha1(), reinterpret_cast<const uint8_t *>(kAbc),
                             SrcLen(), digest, &digest_len));

    EXPECT_EQ(sizeof(kSha1OfAbc), digest_len);
    EXPECT_EQ(0, memcmp(digest, kSha1OfAbc, sizeof(kSha1OfAbc)));
}

TEST(SgxEvpDigest, LeavesTheTailOfAnOversizedBufferUntouched)
{
    std::vector<uint8_t> digest(sizeof(kSha256OfAbc) + 8, 0xCC);
    unsigned int digest_len = static_cast<unsigned int>(digest.size());

    ASSERT_EQ(SGX_SUCCESS,
              sgx_EVP_Digest(EVP_sha256(), reinterpret_cast<const uint8_t *>(kAbc),
                             SrcLen(), digest.data(), &digest_len));

    EXPECT_EQ(sizeof(kSha256OfAbc), digest_len);
    for (size_t i = sizeof(kSha256OfAbc); i < digest.size(); ++i)
        EXPECT_EQ(0xCC, digest[i]) << "at index " << i;
}

TEST(SgxEvpDigest, RejectsATooSmallOutputBuffer)
{
    uint8_t digest[EVP_MAX_MD_SIZE] = {0};
    unsigned int digest_len = sizeof(kSha256OfAbc) - 1;

    EXPECT_EQ(SGX_ERROR_UNEXPECTED,
              sgx_EVP_Digest(EVP_sha256(), reinterpret_cast<const uint8_t *>(kAbc),
                             SrcLen(), digest, &digest_len));
}

TEST(SgxEvpDigest, RejectsInvalidArguments)
{
    uint8_t digest[EVP_MAX_MD_SIZE] = {0};
    unsigned int digest_len = sizeof(digest);
    const uint8_t *src = reinterpret_cast<const uint8_t *>(kAbc);

    EXPECT_EQ(SGX_ERROR_INVALID_PARAMETER,
              sgx_EVP_Digest(NULL, src, SrcLen(), digest, &digest_len));
    EXPECT_EQ(SGX_ERROR_INVALID_PARAMETER,
              sgx_EVP_Digest(EVP_sha256(), NULL, SrcLen(), digest, &digest_len));
    EXPECT_EQ(SGX_ERROR_INVALID_PARAMETER,
              sgx_EVP_Digest(EVP_sha256(), src, 0, digest, &digest_len));
    EXPECT_EQ(SGX_ERROR_INVALID_PARAMETER,
              sgx_EVP_Digest(EVP_sha256(), src, SrcLen(), NULL, &digest_len));
    EXPECT_EQ(SGX_ERROR_INVALID_PARAMETER,
              sgx_EVP_Digest(EVP_sha256(), src, SrcLen(), digest, NULL));
}

}  // namespace

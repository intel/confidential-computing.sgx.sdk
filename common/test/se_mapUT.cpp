/*
 * Copyright(c) 2026 Intel Corporation
 * SPDX-License-Identifier: BSD-3-Clause
 */

#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

#include <string>

#include "se_map.h"

#include "gtest/gtest.h"

namespace {

const char kContent[] = "Intel(R) SGX SDK se_map unit test payload";

class SeMap : public ::testing::Test
{
protected:
    void SetUp() override
    {
        m_path = ::testing::TempDir() + "/se_mapUT.bin";
    }

    void TearDown() override
    {
        if (m_fd != -1)
            close(m_fd);
        unlink(m_path.c_str());
    }

    // Creates the backing file with `bytes` of payload and opens it read/write.
    void OpenFileWith(size_t bytes)
    {
        FILE *fp = fopen(m_path.c_str(), "wb");
        ASSERT_NE(nullptr, fp);
        if (bytes != 0)
        {
            ASSERT_EQ(bytes, fwrite(kContent, 1, bytes, fp));
        }
        ASSERT_EQ(0, fclose(fp));

        m_fd = open(m_path.c_str(), O_RDWR);
        ASSERT_NE(-1, m_fd);
    }

    std::string m_path;
    se_file_handle_t m_fd = -1;
};

TEST_F(SeMap, ExposesTheWholeFileAndReportsItsSize)
{
    OpenFileWith(sizeof(kContent));

    off_t size = 0;
    map_handle_t *mh = map_file(m_fd, &size);
    ASSERT_NE(nullptr, mh);

    EXPECT_EQ(static_cast<off_t>(sizeof(kContent)), size);
    EXPECT_EQ(sizeof(kContent), mh->length);
    EXPECT_EQ(0, memcmp(mh->base_addr, kContent, sizeof(kContent)));

    unmap_file(mh);
}

TEST_F(SeMap, AcceptsANullSizeOutParameter)
{
    OpenFileWith(sizeof(kContent));

    map_handle_t *mh = map_file(m_fd, NULL);
    ASSERT_NE(nullptr, mh);
    EXPECT_EQ(sizeof(kContent), mh->length);

    unmap_file(mh);
}

TEST_F(SeMap, KeepsWritesPrivateToTheMapping)
{
    OpenFileWith(sizeof(kContent));

    map_handle_t *mh = map_file(m_fd, NULL);
    ASSERT_NE(nullptr, mh);
    mh->base_addr[0] = static_cast<uint8_t>(~kContent[0]);
    unmap_file(mh);

    char first = 0;
    ASSERT_EQ(0, lseek(m_fd, 0, SEEK_SET));
    ASSERT_EQ(1, read(m_fd, &first, 1));
    EXPECT_EQ(kContent[0], first);
}

TEST_F(SeMap, RejectsAnInvalidDescriptor)
{
    off_t size = 12345;
    EXPECT_EQ(nullptr, map_file(-1, &size));
    EXPECT_EQ(12345, size);
}

TEST_F(SeMap, RejectsAnEmptyFile)
{
    OpenFileWith(0);

    // A zero-length mapping is rejected by mmap(), so the whole call fails.
    EXPECT_EQ(nullptr, map_file(m_fd, NULL));
}

}  // namespace

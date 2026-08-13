/*
 * Copyright(c) 2026 Intel Corporation
 * SPDX-License-Identifier: BSD-3-Clause
 */

#include "se_memory.h"

#include <unistd.h>

#include <cstring>

#include "gtest/gtest.h"

namespace {

const size_t kPageSize = 4096;

TEST(SeVirtualAlloc, ReturnsZeroedWritableMemory)
{
    unsigned char* page =
        static_cast<unsigned char*>(se_virtual_alloc(nullptr, kPageSize, MEM_COMMIT));
    ASSERT_NE(nullptr, page);

    for (size_t i = 0; i < kPageSize; ++i)
        ASSERT_EQ(0, page[i]) << "byte " << i;

    std::memset(page, 0xAB, kPageSize);
    EXPECT_EQ(0xAB, page[0]);
    EXPECT_EQ(0xAB, page[kPageSize - 1]);

    EXPECT_NE(0, se_virtual_free(page, kPageSize, MEM_RELEASE));
}

TEST(SeVirtualAlloc, ReturnsNullWhenTheSizeCannotBeMapped)
{
    EXPECT_EQ(nullptr, se_virtual_alloc(nullptr, SIZE_MAX, MEM_COMMIT));
}

TEST(SeVirtualFree, FailsOnAMisalignedAddress)
{
    unsigned char* page =
        static_cast<unsigned char*>(se_virtual_alloc(nullptr, kPageSize, MEM_COMMIT));
    ASSERT_NE(nullptr, page);

    EXPECT_EQ(0, se_virtual_free(page + 1, kPageSize, MEM_RELEASE));
    EXPECT_NE(0, se_virtual_free(page, kPageSize, MEM_RELEASE));
}

TEST(SeVirtualProtect, TranslatesSiFlagsIntoPageProtection)
{
    unsigned char* page =
        static_cast<unsigned char*>(se_virtual_alloc(nullptr, kPageSize, MEM_COMMIT));
    ASSERT_NE(nullptr, page);
    page[0] = 0x5A;

    EXPECT_NE(0, se_virtual_protect(page, kPageSize, SI_FLAG_R));
    EXPECT_EQ(0x5A, page[0]);

    EXPECT_NE(0, se_virtual_protect(page, kPageSize, SI_FLAG_R | SI_FLAG_W));
    page[0] = 0xA5;
    EXPECT_EQ(0xA5, page[0]);

    EXPECT_NE(0, se_virtual_free(page, kPageSize, MEM_RELEASE));
}

TEST(SeVirtualProtect, FailsOnAMisalignedAddress)
{
    unsigned char* page =
        static_cast<unsigned char*>(se_virtual_alloc(nullptr, kPageSize, MEM_COMMIT));
    ASSERT_NE(nullptr, page);

    EXPECT_EQ(0, se_virtual_protect(page + 1, kPageSize, SI_FLAG_R));

    EXPECT_NE(0, se_virtual_free(page, kPageSize, MEM_RELEASE));
}

TEST(SeProc, SelfProcIsTheCallingProcess)
{
    const se_proc_t proc = get_self_proc();
    EXPECT_EQ(getpid(), proc);
    EXPECT_NE(0, put_self_proc(proc));
}

TEST(SeProcessMem, ReadsBackTheCallersOwnMemory)
{
    const unsigned char source[8] = {1, 2, 3, 4, 5, 6, 7, 8};
    unsigned char destination[8] = {};
    size_t read_nr = 0;

    ASSERT_NE(0, se_read_process_mem(get_self_proc(),
                                     const_cast<unsigned char*>(source),
                                     destination, sizeof(destination), &read_nr));

    EXPECT_EQ(sizeof(source), read_nr);
    EXPECT_EQ(0, std::memcmp(source, destination, sizeof(source)));
}

TEST(SeProcessMem, ReadWorksWithoutAnOutputCount)
{
    const unsigned char source[4] = {9, 8, 7, 6};
    unsigned char destination[4] = {};

    ASSERT_NE(0, se_read_process_mem(get_self_proc(),
                                     const_cast<unsigned char*>(source),
                                     destination, sizeof(destination), nullptr));

    EXPECT_EQ(0, std::memcmp(source, destination, sizeof(source)));
}

TEST(SeProcessMem, WritesIntoTheCallersOwnMemory)
{
    unsigned char destination[4] = {};
    unsigned char source[4] = {0xDE, 0xAD, 0xBE, 0xEF};
    size_t write_nr = 0;

    ASSERT_NE(0, se_write_process_mem(get_self_proc(), destination, source,
                                      sizeof(source), &write_nr));

    EXPECT_EQ(sizeof(source), write_nr);
    EXPECT_EQ(0, std::memcmp(source, destination, sizeof(source)));
}

TEST(SeProcessMem, FailsForAProcessThatCannotBeOpened)
{
    unsigned char buffer[4] = {};
    size_t transferred = 0;

    // PID 0 is the scheduler; /proc/0/mem does not exist.
    EXPECT_EQ(0, se_read_process_mem(0, buffer, buffer, sizeof(buffer), &transferred));
    EXPECT_EQ(0, se_write_process_mem(0, buffer, buffer, sizeof(buffer), &transferred));
}

}  // namespace

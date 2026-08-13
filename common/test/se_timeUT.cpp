/*
 * Copyright(c) 2026 Intel Corporation
 * SPDX-License-Identifier: BSD-3-Clause
 */

#include "se_time.h"

#include "gtest/gtest.h"

namespace {

TEST(SeTime, TickCountFreqIsNanoseconds)
{
    EXPECT_EQ(1000000000ULL, se_get_tick_count_freq());
}

TEST(SeTime, TickCountIsNonZero)
{
    EXPECT_NE(0ULL, se_get_tick_count());
}

TEST(SeTime, TickCountNeverGoesBackwards)
{
    const uint64_t first = se_get_tick_count();
    const uint64_t second = se_get_tick_count();

    EXPECT_LE(first, second);
}

TEST(SeTime, TickCountAdvancesAcrossASleep)
{
    const uint64_t before = se_get_tick_count();
    se_sleep(20);
    const uint64_t after = se_get_tick_count();

    // 15 ms rather than 20 ms: se_sleep() only promises a lower bound, and the
    // tick source is a different clock than the one usleep() waits on.
    EXPECT_GE(after - before, 15ULL * 1000000ULL);
}

TEST(SeTime, SleepOfZeroReturns)
{
    se_sleep(0);
}

}  // namespace

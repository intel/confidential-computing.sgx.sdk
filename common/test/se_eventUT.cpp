/*
 * Copyright(c) 2026 Intel Corporation
 * SPDX-License-Identifier: BSD-3-Clause
 */

#include <atomic>
#include <thread>

#include "se_event.h"
#include "se_time.h"

#include "gtest/gtest.h"

namespace {

TEST(SeEvent, InitReturnsAHandle)
{
    se_handle_t event = se_event_init();
    ASSERT_NE(nullptr, event);
    se_event_destroy(event);
}

TEST(SeEvent, DestroyToleratesNull)
{
    se_event_destroy(nullptr);
}

TEST(SeEvent, RejectsANullHandle)
{
    EXPECT_EQ(SE_MUTEX_INVALID, se_event_wait(nullptr));
    EXPECT_EQ(SE_MUTEX_INVALID, se_event_wake(nullptr));
    EXPECT_EQ(SE_MUTEX_INVALID, se_event_wait_timeout(nullptr, 1));
}

TEST(SeEvent, WakeBeforeWaitIsRemembered)
{
    se_handle_t event = se_event_init();
    ASSERT_NE(nullptr, event);

    // The counter is signalled first, so the wait consumes it instead of
    // blocking on the futex.
    EXPECT_EQ(SE_MUTEX_SUCCESS, se_event_wake(event));
    EXPECT_EQ(SE_MUTEX_SUCCESS, se_event_wait(event));

    se_event_destroy(event);
}

TEST(SeEvent, WaitBlocksUntilAnotherThreadWakes)
{
    se_handle_t event = se_event_init();
    ASSERT_NE(nullptr, event);

    std::atomic<bool> woken(false);
    std::thread waiter([&] {
        ASSERT_EQ(SE_MUTEX_SUCCESS, se_event_wait(event));
        woken = true;
    });

    // Give the waiter time to reach the futex before signalling it.
    se_sleep(50);
    EXPECT_FALSE(woken);

    EXPECT_EQ(SE_MUTEX_SUCCESS, se_event_wake(event));
    waiter.join();
    EXPECT_TRUE(woken);

    se_event_destroy(event);
}

TEST(SeEvent, WaitTimeoutOfZeroBehavesLikeAPlainWait)
{
    se_handle_t event = se_event_init();
    ASSERT_NE(nullptr, event);

    EXPECT_EQ(SE_MUTEX_SUCCESS, se_event_wake(event));
    EXPECT_EQ(SE_MUTEX_SUCCESS, se_event_wait_timeout(event, 0));

    se_event_destroy(event);
}

TEST(SeEvent, WaitTimeoutReturnsWhenNobodyWakes)
{
    se_handle_t event = se_event_init();
    ASSERT_NE(nullptr, event);

    EXPECT_EQ(SE_MUTEX_SUCCESS, se_event_wait_timeout(event, 1));

    // The timed-out wait resets the counter, so the event is reusable.
    EXPECT_EQ(SE_MUTEX_SUCCESS, se_event_wake(event));
    EXPECT_EQ(SE_MUTEX_SUCCESS, se_event_wait(event));

    se_event_destroy(event);
}

}  // namespace

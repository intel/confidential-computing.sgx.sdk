/*
 * Copyright(c) 2026 Intel Corporation
 * SPDX-License-Identifier: BSD-3-Clause
 */

#include <atomic>
#include <thread>

#include "se_rwlock.h"
#include "se_time.h"

#include "gtest/gtest.h"

namespace {

class SeRwlock : public ::testing::Test {
protected:
    void SetUp() override { se_init_rwlock(&lock); }
    void TearDown() override { se_fini_rwlock(&lock); }

    se_rwlock_t lock;
};

TEST_F(SeRwlock, TryReadLockSucceedsOnAnIdleLock)
{
    ASSERT_NE(0, se_try_rdlock(&lock));
    se_rdunlock(&lock);
}

TEST_F(SeRwlock, TakesAndReleasesAReadLock)
{
    se_rdlock(&lock);
    se_rdunlock(&lock);
}

TEST_F(SeRwlock, TakesAndReleasesAWriteLock)
{
    se_wtlock(&lock);
    se_wtunlock(&lock);
}

TEST_F(SeRwlock, LetsTwoThreadsHoldTheReadLockAtOnce)
{
    se_rdlock(&lock);

    std::atomic<bool> second_reader_in(false);
    std::thread reader([&] {
        se_rdlock(&lock);
        second_reader_in = true;
        se_rdunlock(&lock);
    });

    reader.join();
    EXPECT_TRUE(second_reader_in);

    se_rdunlock(&lock);
}

TEST_F(SeRwlock, RefusesAReadLockWhileAWriterHoldsIt)
{
    se_wtlock(&lock);

    // pthread_rwlock_tryrdlock() is only well defined from a thread that does
    // not already own the lock, hence the worker.
    std::atomic<int> acquired(-1);
    std::thread reader([&] { acquired = se_try_rdlock(&lock); });
    reader.join();

    EXPECT_EQ(0, acquired);
    se_wtunlock(&lock);
}

TEST_F(SeRwlock, BlocksAWriterUntilTheReaderIsDone)
{
    se_rdlock(&lock);

    std::atomic<bool> writer_in(false);
    std::thread writer([&] {
        se_wtlock(&lock);
        writer_in = true;
        se_wtunlock(&lock);
    });

    se_sleep(50);
    EXPECT_FALSE(writer_in);

    se_rdunlock(&lock);
    writer.join();
    EXPECT_TRUE(writer_in);
}

}  // namespace

/*
 * Copyright(c) 2026 Intel Corporation
 * SPDX-License-Identifier: BSD-3-Clause
 */

#include <sys/syscall.h>
#include <unistd.h>

#include <atomic>
#include <chrono>
#include <thread>

#include "se_thread.h"

#include "gtest/gtest.h"

namespace {

TEST(SeMutex, LocksAndUnlocks)
{
    se_mutex_t mutex;
    se_mutex_init(&mutex);

    EXPECT_NE(0, se_mutex_lock(&mutex));
    EXPECT_NE(0, se_mutex_unlock(&mutex));
    EXPECT_NE(0, se_mutex_destroy(&mutex));
}

TEST(SeMutex, IsRecursiveSoTheOwnerCanRelock)
{
    se_mutex_t mutex;
    se_mutex_init(&mutex);

    ASSERT_NE(0, se_mutex_lock(&mutex));
    EXPECT_NE(0, se_mutex_lock(&mutex));
    EXPECT_NE(0, se_mutex_unlock(&mutex));
    EXPECT_NE(0, se_mutex_unlock(&mutex));
    EXPECT_NE(0, se_mutex_destroy(&mutex));
}

TEST(SeMutex, ExcludesAnotherThreadWhileHeld)
{
    se_mutex_t mutex;
    se_mutex_init(&mutex);
    ASSERT_NE(0, se_mutex_lock(&mutex));

    std::atomic<bool> started(false);
    std::atomic<bool> entered(false);
    std::thread worker([&] {
        started = true;
        ASSERT_NE(0, se_mutex_lock(&mutex));
        entered = true;
        ASSERT_NE(0, se_mutex_unlock(&mutex));
    });

    // Without this the check below would pass simply because the worker has
    // not been scheduled yet, whether or not the mutex excludes it.
    while (!started)
        std::this_thread::yield();
    std::this_thread::sleep_for(std::chrono::milliseconds(50));

    EXPECT_FALSE(entered);
    EXPECT_NE(0, se_mutex_unlock(&mutex));
    worker.join();
    EXPECT_TRUE(entered);

    EXPECT_NE(0, se_mutex_destroy(&mutex));
}

TEST(SeThreadCond, WakesASingleWaiter)
{
    se_mutex_t mutex;
    se_cond_t cond;
    se_mutex_init(&mutex);
    se_thread_cond_init(&cond);

    bool ready = false;
    std::thread worker([&] {
        ASSERT_NE(0, se_mutex_lock(&mutex));
        while (!ready)
            ASSERT_NE(0, se_thread_cond_wait(&cond, &mutex));
        ASSERT_NE(0, se_mutex_unlock(&mutex));
    });

    ASSERT_NE(0, se_mutex_lock(&mutex));
    ready = true;
    EXPECT_NE(0, se_thread_cond_signal(&cond));
    ASSERT_NE(0, se_mutex_unlock(&mutex));

    worker.join();
    EXPECT_NE(0, se_thread_cond_destroy(&cond));
    EXPECT_NE(0, se_mutex_destroy(&mutex));
}

TEST(SeThreadCond, BroadcastReleasesEveryWaiter)
{
    se_mutex_t mutex;
    se_cond_t cond;
    se_mutex_init(&mutex);
    se_thread_cond_init(&cond);

    bool ready = false;
    int woken = 0;
    std::thread workers[3];
    for (auto &worker : workers)
    {
        worker = std::thread([&] {
            ASSERT_NE(0, se_mutex_lock(&mutex));
            while (!ready)
                ASSERT_NE(0, se_thread_cond_wait(&cond, &mutex));
            ++woken;
            ASSERT_NE(0, se_mutex_unlock(&mutex));
        });
    }

    ASSERT_NE(0, se_mutex_lock(&mutex));
    ready = true;
    EXPECT_NE(0, se_thread_cond_broadcast(&cond));
    ASSERT_NE(0, se_mutex_unlock(&mutex));

    for (auto &worker : workers)
        worker.join();
    EXPECT_EQ(3, woken);

    EXPECT_NE(0, se_thread_cond_destroy(&cond));
    EXPECT_NE(0, se_mutex_destroy(&mutex));
}

TEST(SeTls, StartsUnsetAndRoundTripsAValue)
{
    se_tls_index_t index;
    ASSERT_NE(0, se_tls_alloc(&index));

    EXPECT_EQ(nullptr, se_tls_get_value(index));

    int payload = 42;
    EXPECT_NE(0, se_tls_set_value(index, &payload));
    EXPECT_EQ(&payload, se_tls_get_value(index));

    EXPECT_NE(0, se_tls_free(index));
}

TEST(SeTls, KeepsPerThreadValuesSeparate)
{
    se_tls_index_t index;
    ASSERT_NE(0, se_tls_alloc(&index));

    int main_payload = 1;
    ASSERT_NE(0, se_tls_set_value(index, &main_payload));

    void *seen_by_worker = &main_payload;
    std::thread worker([&] {
        seen_by_worker = se_tls_get_value(index);
    });
    worker.join();

    EXPECT_EQ(nullptr, seen_by_worker);
    EXPECT_EQ(&main_payload, se_tls_get_value(index));

    EXPECT_NE(0, se_tls_free(index));
}

TEST(SeGetThreadid, ReportsTheKernelThreadIdOfTheCaller)
{
    EXPECT_EQ(static_cast<unsigned int>(syscall(SYS_gettid)), se_get_threadid());
}

TEST(SeGetThreadid, DiffersBetweenThreads)
{
    const unsigned int main_id = se_get_threadid();

    unsigned int worker_id = main_id;
    std::thread worker([&] { worker_id = se_get_threadid(); });
    worker.join();

    EXPECT_NE(main_id, worker_id);
}

}  // namespace

/*
 * Copyright (C) 2026 Intel Corporation. All rights reserved.
 *
 * SPDX-License-Identifier: BSD-3-Clause
 */

/*
 * Untrusted driver for the thread/exception stress regression test.
 *
 * Spawns several host threads that all enter the SAME enclave and, on their own
 * TCS, run a throw/catch loop (see enclave.cpp). A start latch releases the
 * parked workers together so the enclave's exception unwinder is exercised under
 * contention -- the condition that trips a shared (non-per-TCS) exception state.
 *
 * Exit code is deterministic so CI can score it:
 *   0  -> all workers completed and every exception was caught by the right handler
 *   1  -> an ECALL failed, a worker miscounted, or setup failed
 *  (a crash from corrupted per-TCS state shows up as a fatal signal, i.e. != 0)
 */

#include <atomic>
#include <condition_variable>
#include <cstdint>
#include <cstdio>
#include <mutex>
#include <thread>
#include <vector>

#include "sgx_urts.h"
#include "enclave_u.h"

#define ENCLAVE_FILE "enclave.signed.so"

/* Kept well within the enclave's TCSNum (see enclave.config.xml). */
static const unsigned NUM_WORKERS = 8;
static const uint64_t ROUNDS_PER_WORKER = 20000;

/* OCALL: called from inside the enclave. */
void ocall_report(const char* msg)
{
    (void)msg; /* Intentionally quiet; the boundary crossing is the point. */
}

namespace {

/* One-shot start latch: holds workers until main opens it. */
class start_latch {
public:
    void wait()
    {
        std::unique_lock<std::mutex> lk(m_);
        cv_.wait(lk, [this] { return open_; });
    }
    void release()
    {
        {
            std::lock_guard<std::mutex> lk(m_);
            open_ = true;
        }
        cv_.notify_all();
    }
private:
    std::mutex m_;
    std::condition_variable cv_;
    bool open_ = false;
};

start_latch g_gate;
std::atomic<bool> g_failed{false};

void worker(sgx_enclave_id_t eid)
{
    g_gate.wait();

    uint64_t caught = 0;
    sgx_status_t st = ecall_throw_catch_loop(eid, &caught, ROUNDS_PER_WORKER);
    if (st != SGX_SUCCESS) {
        std::fprintf(stderr, "ECALL failed: sgx_status_t=0x%04x\n", st);
        g_failed.store(true);
        return;
    }
    if (caught != ROUNDS_PER_WORKER) {
        std::fprintf(stderr,
                     "exception miscount: caught %llu, expected %llu "
                     "(per-TCS exception state likely corrupted)\n",
                     (unsigned long long)caught,
                     (unsigned long long)ROUNDS_PER_WORKER);
        g_failed.store(true);
    }
}

} // namespace

int main(void)
{
    sgx_enclave_id_t eid = 0;
    sgx_status_t st = sgx_create_enclave(ENCLAVE_FILE, SGX_DEBUG_FLAG,
                                         NULL, NULL, &eid, NULL);
    if (st != SGX_SUCCESS) {
        std::fprintf(stderr, "sgx_create_enclave failed: 0x%04x\n", st);
        return 1;
    }

    std::vector<std::thread> workers;
    workers.reserve(NUM_WORKERS);
    for (unsigned i = 0; i < NUM_WORKERS; ++i) {
        workers.emplace_back(worker, eid);
    }

    /* A latch, not an N-way rendezvous: workers already parked wake together,
     * later arrivals simply don't block. Overlap comes from the round count. */
    g_gate.release();

    for (auto& t : workers) {
        t.join();
    }

    sgx_destroy_enclave(eid);

    if (g_failed.load()) {
        std::fprintf(stderr, "ThreadExceptionStress: FAIL\n");
        return 1;
    }
    std::printf("ThreadExceptionStress: PASS (%u threads x %llu rounds)\n",
                NUM_WORKERS, (unsigned long long)ROUNDS_PER_WORKER);
    return 0;
}

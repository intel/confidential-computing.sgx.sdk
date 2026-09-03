/*
 * Copyright (C) 2026 Intel Corporation. All rights reserved.
 *
 * SPDX-License-Identifier: BSD-3-Clause
 */

/*
 * Untrusted driver for the emergency-exception-buffer regression test.
 *
 * Drains the enclave's (small) heap via one ECALL, then releases several host
 * threads together so they all throw/catch INSIDE the enclave while the heap is
 * exhausted -- forcing every exception object to come from libcxxrt's static
 * emergency buffer pool and contending on the sgx_spinlock that guards it.
 * Afterwards it frees the held memory and confirms the enclave still works.
 *
 * Exit code is deterministic so CI can score it:
 *   0  -> heap was exhausted, every worker's throws were caught correctly under
 *         pressure, and the enclave recovered once the heap was released
 *   1  -> an ECALL failed, a worker miscounted, or the heap could not be drained
 *  (an aborted throw -- the symptom of a missing/broken emergency buffer --
 *   surfaces as a fatal signal, i.e. a non-zero exit)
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

/* Kept within the enclave's TCSNum (see enclave.config.xml) so each concurrent
 * worker gets its own TCS. Each worker performs ONE nested throw NEST_DEPTH deep,
 * so up to NEST_DEPTH x NUM_WORKERS emergency slots are live at once (must stay
 * <= the 16-slot pool). NEST_DEPTH must also stay <= 4: emergency_malloc()
 * refuses a thread's 5th concurrently-held buffer. */
static const unsigned NUM_WORKERS = 4;
static const uint64_t NEST_DEPTH  = 3;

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

    uint64_t ok = 0;
    sgx_status_t st = ecall_throw_nested_under_pressure(eid, &ok, NEST_DEPTH);
    if (st != SGX_SUCCESS) {
        std::fprintf(stderr, "ECALL failed: sgx_status_t=0x%04x\n", st);
        g_failed.store(true);
        return;
    }
    if (ok != 1) {
        std::fprintf(stderr,
                     "emergency-alloc failure: nested throw under OOM was not "
                     "caught/verified (exception object not served correctly)\n");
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

    /* Drain the enclave heap so any throw must fall back to the emergency pool. */
    uint64_t held = 0;
    st = ecall_exhaust_heap(eid, &held);
    if (st != SGX_SUCCESS || held == 0) {
        std::fprintf(stderr,
                     "could not exhaust enclave heap (st=0x%04x, blocks=%llu)\n",
                     st, (unsigned long long)held);
        sgx_destroy_enclave(eid);
        return 1;
    }

    std::vector<std::thread> workers;
    workers.reserve(NUM_WORKERS);
    for (unsigned i = 0; i < NUM_WORKERS; ++i) {
        workers.emplace_back(worker, eid);
    }

    /* A latch, not an N-way rendezvous: workers already parked wake together,
     * later arrivals simply don't block. The verdict does not depend on them
     * overlapping -- each worker's nested throw is scored independently. */
    g_gate.release();

    for (auto& t : workers) {
        t.join();
    }

    /* Release the held memory and confirm the runtime is still consistent. */
    if (ecall_release_heap(eid) != SGX_SUCCESS) {
        std::fprintf(stderr, "ecall_release_heap failed\n");
        g_failed.store(true);
    }
    uint64_t recovered = 0;
    st = ecall_verify_recovered(eid, &recovered);
    if (st != SGX_SUCCESS || recovered != 1) {
        std::fprintf(stderr,
                     "post-pressure throw/catch failed (st=0x%04x, ok=%llu)\n",
                     st, (unsigned long long)recovered);
        g_failed.store(true);
    }

    sgx_destroy_enclave(eid);

    if (g_failed.load()) {
        std::fprintf(stderr, "EmergencyExceptionAlloc: FAIL\n");
        return 1;
    }
    std::printf("EmergencyExceptionAlloc: PASS (%u threads x depth %llu nested "
                "throw, %llu heap blocks held)\n",
                NUM_WORKERS, (unsigned long long)NEST_DEPTH,
                (unsigned long long)held);
    return 0;
}

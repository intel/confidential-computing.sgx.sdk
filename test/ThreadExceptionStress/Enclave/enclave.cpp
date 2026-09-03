/*
 * Copyright (C) 2026 Intel Corporation. All rights reserved.
 *
 * SPDX-License-Identifier: BSD-3-Clause
 */

/*
 * Trusted side of the thread/exception stress regression test.
 *
 * The point of this test is NOT to exercise any particular SDK API but to hammer
 * the C++ exception runtime concurrently from several TCS worker threads. Each
 * enclave thread repeatedly throws and catches (including a nested throw and a
 * rethrow) so that the unwinder churns its per-TCS bookkeeping. If that state is
 * shared between TCSs instead of being per-thread, one thread's unwind clobbers
 * another's and the enclave crashes (or miscounts) under contention.
 */

#include <cstdint>
#include <stdexcept>
#include <string>

#include "enclave_t.h"

namespace {

/* A distinct exception type per nesting level so a mismatched catch (the symptom
 * of clobbered per-TCS state) would be observable rather than silently swallowed. */
struct inner_fault : public std::runtime_error {
    explicit inner_fault(const std::string& w) : std::runtime_error(w) {}
};

struct outer_fault : public std::runtime_error {
    explicit outer_fault(const std::string& w) : std::runtime_error(w) {}
};

/* One throw/catch unit of work. Returns 1 when the whole nested dance completed
 * with every catch matching the type that was thrown, 0 otherwise. */
uint64_t one_round(uint64_t seq)
{
    uint64_t ok = 0;
    try {
        try {
            throw inner_fault("inner-" + std::to_string(seq));
        } catch (const inner_fault&) {
            /* Rethrow a different type so both the throw and the catch tables
             * for this TCS are touched within a single unwind. */
            throw outer_fault("outer-" + std::to_string(seq));
        }
    } catch (const outer_fault&) {
        ok = 1;
    } catch (...) {
        /* Wrong type caught -> per-TCS exception state was corrupted. */
        ok = 0;
    }
    return ok;
}

} // namespace

uint64_t ecall_throw_catch_loop(uint64_t rounds)
{
    uint64_t caught = 0;
    for (uint64_t i = 0; i < rounds; ++i) {
        caught += one_round(i);

        /* Periodically cross the enclave boundary. This interleaves the worker
         * threads (each returns to untrusted code and re-enters) so their unwind
         * activity overlaps as much as possible. */
        if ((i & 0x3FF) == 0) {
            ocall_report("thread-exception-stress: progress");
        }
    }
    return caught;
}

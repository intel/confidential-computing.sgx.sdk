/*
 * Copyright (C) 2026 Intel Corporation. All rights reserved.
 *
 * SPDX-License-Identifier: BSD-3-Clause
 */

/*
 * Trusted side of the emergency-exception-buffer regression test.
 *
 * libcxxrt keeps a small, static pool of "emergency" buffers (16 slots of 1 KiB,
 * at most 4 per thread) used to allocate the C++ exception object when the heap
 * is exhausted -- so that a throw (classically std::bad_alloc) still works under
 * OOM. In the enclave build that pool is guarded by an sgx_spinlock_t and the
 * per-thread "buffers held" count lives in the per-TCS __cxa_thread_info.
 *
 * This test drives that path directly: it drains the (deliberately small)
 * enclave heap so ordinary malloc fails, then throws/catches while under that
 * pressure. If the emergency buffer is absent, or its lock / per-TCS accounting
 * is broken, the throw cannot allocate its exception object and the runtime
 * aborts (a fatal signal) instead of catching cleanly.
 */

#include <stdint.h>
#include <stdlib.h>

#include "enclave_t.h"

namespace {

/* Small, allocation-free exception type: its object must fit in a 1 KiB
 * emergency slot and -- crucially -- throwing it must not itself touch the heap
 * (which is exhausted). A std::runtime_error would need heap for its message,
 * so the standard exception hierarchy is deliberately avoided here. */
struct oom_signal {
    uint64_t sentinel;
};

/* Intrusive singly-linked list of the blocks we hold to keep the heap drained.
 * Each block stores the previous head in its own first bytes, so tracking the
 * held memory needs no extra heap. Kept in enclave globals so the drained state
 * persists across ECALLs (exhaust -> throw under pressure -> release). */
void*    g_held       = nullptr;
uint64_t g_held_count = 0;

void push_block(void* p)
{
    *reinterpret_cast<void**>(p) = g_held;
    g_held = p;
    ++g_held_count;
}

/* True when even a small request fails, i.e. the heap really is exhausted and a
 * throw is forced down the emergency path rather than served from a fragment. */
bool small_alloc_fails()
{
    void* p = malloc(64);
    if (p != nullptr) {
        free(p);
        return false;
    }
    return true;
}

/* Nested throw/catch performed entirely while the heap is exhausted. Because
 * each handler throws again *before* it finishes, several exception objects --
 * hence several emergency buffers -- are live at once (depth stays within the
 * 4-per-thread cap). Every level verifies it caught exactly what it threw, so a
 * mismatched catch (the symptom of corrupted state) is detected rather than
 * silently swallowed. Returns 1 iff the whole nest verified correctly. */
uint64_t nested_pressure_throw(uint64_t seq, unsigned int depth)
{
    if (depth == 0) {
        return 1;
    }
    const uint64_t tag = seq * 16u + depth;
    try {
        throw oom_signal{tag};
    } catch (const oom_signal& e) {
        if (e.sentinel != tag) {
            return 0;
        }
        /* Throw again from inside the handler: the buffer for 'e' is still live,
         * so another emergency buffer is held simultaneously. */
        return nested_pressure_throw(seq, depth - 1);
    } catch (...) {
        return 0;
    }
}

} // namespace

uint64_t ecall_exhaust_heap(void)
{
    /* Descending block sizes drain the heap to its last small fragment, so that
     * even an exception-object-sized request fails afterwards. */
    static const size_t sizes[] = { 65536, 4096, 256, 64 };
    for (unsigned int s = 0; s < sizeof(sizes) / sizeof(sizes[0]); ++s) {
        for (;;) {
            void* p = malloc(sizes[s]);
            if (p == nullptr) {
                break;
            }
            push_block(p);
        }
    }
    if (!small_alloc_fails()) {
        return 0; /* Heap not actually exhausted -> precondition failed. */
    }
    return g_held_count;
}

uint64_t ecall_throw_nested_under_pressure(uint64_t depth)
{
    if (!small_alloc_fails()) {
        return 0; /* Not under memory pressure -> the test would be meaningless. */
    }
    return nested_pressure_throw(0, static_cast<unsigned int>(depth));
}

void ecall_release_heap(void)
{
    while (g_held != nullptr) {
        void* next = *reinterpret_cast<void**>(g_held);
        free(g_held);
        g_held = next;
    }
    g_held_count = 0;
}

uint64_t ecall_verify_recovered(void)
{
    try {
        throw oom_signal{0xD00Du};
    } catch (const oom_signal& e) {
        return (e.sentinel == 0xD00Du) ? 1u : 0u;
    } catch (...) {
        return 0;
    }
}

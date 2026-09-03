/*
 * Copyright (C) 2026 Intel Corporation. All rights reserved.
 *
 * SPDX-License-Identifier: BSD-3-Clause
 */

/*
 * Trusted side of the emergency-buffer REUSE regression test.
 *
 * libcxxrt serves C++ exception objects from a small static pool of "emergency"
 * buffers (16 slots of 1 KiB) when the heap is exhausted. Each buffer is freed
 * back to the pool when its exception is fully handled, so a thread that throws
 * and catches one exception at a time -- never holding more than one buffer --
 * should be able to do so an unbounded number of times.
 *
 * That holds only if the accounting is symmetric: emergency_malloc() does
 * `info->emergencyBuffersHeld++`, and emergency_malloc_free() must both clear
 * the physical slot and decrement that counter. emergency_malloc() refuses once
 * emergencyBuffersHeld > 3, so a missing decrement makes the 5th
 * throw-under-OOM on a given TCS fail -> alloc_or_die() -> std::terminate(),
 * even though every earlier buffer was released. This test drives >4 sequential
 * throws on one TCS to keep that decrement honest.
 */

#include <stdint.h>
#include <stdlib.h>

#include "enclave_t.h"

namespace {

/* Small, allocation-free exception type: its object must fit in a 1 KiB
 * emergency slot and throwing it must not itself touch the (exhausted) heap. */
struct oom_signal {
    uint64_t sentinel;
};

/* Intrusive singly-linked list of the blocks we hold to keep the heap drained;
 * each block stores the previous head in its own first bytes, so tracking the
 * held memory needs no extra heap. */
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

uint64_t ecall_reuse_emergency_buffers(uint64_t rounds)
{
    if (!small_alloc_fails()) {
        return 0; /* Not under memory pressure -> the test would be meaningless. */
    }

    /* Sequential throw/catch: each round holds exactly one emergency buffer and
     * releases it before the next round, so a correct runtime recycles the
     * buffer indefinitely. On a buggy runtime the per-TCS held-count is never
     * decremented, so round 5 (index 4) is refused and this call never returns
     * -- the enclave terminates. Any 'ok' the app sees below 'rounds' (or an
     * outright crash) is the failure signature. */
    uint64_t ok = 0;
    for (uint64_t i = 0; i < rounds; ++i) {
        const uint64_t tag = 0xE0000000u + i;
        try {
            throw oom_signal{tag};
        } catch (const oom_signal& e) {
            if (e.sentinel == tag) {
                ++ok;
            }
        } catch (...) {
            /* Wrong type caught -> corrupted state; stop counting. */
            break;
        }
    }
    return ok;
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

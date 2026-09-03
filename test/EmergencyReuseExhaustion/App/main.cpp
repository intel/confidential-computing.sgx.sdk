/*
 * Copyright (C) 2026 Intel Corporation. All rights reserved.
 *
 * SPDX-License-Identifier: BSD-3-Clause
 */

/*
 * Untrusted driver for the emergency-buffer REUSE regression test.
 *
 * Drains the enclave's (small) heap via one ECALL, then makes a SINGLE ECALL
 * that throws/catches REPEATEDLY on one TCS while the heap is exhausted. Each
 * throw takes one emergency buffer and gives it straight back, so a correct
 * runtime can do this any number of times. A runtime that increments
 * emergencyBuffersHeld without ever decrementing it instead refuses the 5th
 * throw and terminates the enclave.
 *
 * Exit code is deterministic so CI can score it:
 *   0  -> all REUSE_ROUNDS throws were caught under sustained OOM
 *   1  -> an ECALL failed, fewer than REUSE_ROUNDS were caught, or the enclave
 *         crashed (SGX_ERROR_ENCLAVE_CRASHED / fatal signal) -- the bug's
 *         signature
 */

#include <cstdint>
#include <cstdio>

#include "sgx_urts.h"
#include "enclave_u.h"

#define ENCLAVE_FILE "enclave.signed.so"

/* Deliberately > 4: emergency_malloc() refuses once a TCS holds 4 buffers, so
 * rounds 5..8 only succeed if freeing a buffer also lowers that count. */
static const uint64_t REUSE_ROUNDS = 8;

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

    /* Repeatedly throw/catch on one TCS under OOM. If the held-count is not
     * restored on free, this ECALL never returns -- the enclave terminates on
     * the 5th throw, which the urts surfaces as SGX_ERROR_ENCLAVE_CRASHED (a
     * non-zero exit below). */
    uint64_t ok = 0;
    st = ecall_reuse_emergency_buffers(eid, &ok, REUSE_ROUNDS);

    /* Release the drained memory (best effort; the enclave may already be dead). */
    (void)ecall_release_heap(eid);
    sgx_destroy_enclave(eid);

    if (st != SGX_SUCCESS) {
        std::fprintf(stderr,
                     "ecall_reuse_emergency_buffers failed: st=0x%04x "
                     "(emergency buffers not recycled -> enclave terminated after "
                     "4 throws; the missing emergencyBuffersHeld decrement)\n",
                     st);
        std::fprintf(stderr, "EmergencyReuseExhaustion: FAIL\n");
        return 1;
    }
    if (ok != REUSE_ROUNDS) {
        std::fprintf(stderr,
                     "only %llu of %llu throws under OOM were served "
                     "(emergency buffers not recycled across throws)\n",
                     (unsigned long long)ok, (unsigned long long)REUSE_ROUNDS);
        std::fprintf(stderr, "EmergencyReuseExhaustion: FAIL\n");
        return 1;
    }

    std::printf("EmergencyReuseExhaustion: PASS (%llu sequential throws under "
                "OOM on one TCS, %llu heap blocks held)\n",
                (unsigned long long)REUSE_ROUNDS, (unsigned long long)held);
    return 0;
}

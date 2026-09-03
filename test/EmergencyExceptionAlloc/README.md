# EmergencyExceptionAlloc

Throw/catch while the enclave heap is exhausted. Guards libcxxrt's **emergency
exception-buffer** path — its `sgx_spinlock`-guarded pool and per-TCS held-count
— that lets a throw still allocate under OOM.

`__cxa_allocate_exception` normally takes the exception object from `malloc`;
with the heap exhausted libcxxrt falls back to a static pool of *emergency*
buffers (16 slots of 1 KiB, at most 4 held per thread) so a throw still works —
classically, so `std::bad_alloc` itself can be thrown. In the enclave build that
pool is guarded by an `sgx_spinlock_t` and the held-count lives in the per-TCS
`__cxa_thread_info`.

1. One ECALL **drains the enclave heap** to its last small fragment. The enclave
   has a deliberately small `HeapMaxSize` (~1 MiB), so exhaustion is cheap and
   bounded, independent of host RAM; the held blocks are threaded into an
   intrusive list so the bookkeeping needs no heap of its own.
2. Several host threads then each perform one **3-deep nested throw/catch** on
   their own TCS while the heap stays exhausted, so every exception object comes
   from the pool and several buffers are live at once — contending the spinlock
   and the per-TCS held-count.
3. The heap is released and a final plain throw/catch confirms recovery.

A missing pool, or broken locking or accounting, means step 2 cannot allocate the
exception object: the enclave aborts, or a handler catches the wrong type.

**Why one nested throw and not a loop?** This test is about the *concurrent*
path, so it keeps several buffers live across TCSs rather than cycling one buffer
many times; sequential reuse is the sibling `EmergencyReuseExhaustion/`. Depth
stays at 3 to keep each thread under the 4-buffer cap `emergency_malloc()`
enforces.

**Negative control:** built with `-DLIBCXXRT_NO_EMERGENCY_MALLOC` a throw under
exhaustion has nowhere to allocate from and the runtime terminates, so this test
fails there and passes once the emergency buffer is restored.

Build and run: see [`../README.md`](../README.md).

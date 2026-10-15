---
name: code-review
description: Review guidance for the Intel(R) SGX SDK for Linux — where the trusted/untrusted boundary is, what the mitigation build flavors change, which build-system patterns are load-bearing, and what is noise. Use when reviewing a pull request in this repository.
---

# Reviewing the Intel(R) SGX SDK for Linux

This repository ships the SGX SDK and the untrusted enclave runtime.
Reviews here are weighted toward **security of the trusted/untrusted boundary** and **not breaking long-lived external consumers**, in that order.

Start from [CONTRIBUTING.md](../../../CONTRIBUTING.md) and [SECURITY.md](../../../SECURITY.md), plus the repo-wide guidance in `.github/copilot-instructions.md` and `.github/instructions/*.instructions.md`.
[README.md](../../../README.md) links the authoritative external references: the Developer Guide, the Developer Reference for the SDK and EDL APIs, and the SDM volumes covering the SGX architecture and the ENCLS/ENCLU leaf functions.
Consult those rather than guessing at architectural behaviour.
This skill adds the review-specific judgement none of them cover.

If a change touches the IPP source or version, its SGX patch, optimized prebuilt
reference, generated dispatchers, or SGX API mappings, read and apply
[the IPP upgrade review checklist](./references/ipp-upgrade.md).

> If a branch matching `README*` exists in this repository, check it for a further `code-review` skill under `.github/skills/` and apply that as well.
> It only adds to the guidance here.
> Where there is no such branch, or it cannot be read, continue with this file alone — it is self-sufficient.

## Two kinds of component, shipped to different places

The repository holds both halves of the product, and their exposure is not the same.

- The **SDK** is developer-facing: the libraries under `sdk/` plus the build and signing tools (`sgx_edger8r`, `sgx_sign`, `sgx_encrypt`).
  It is used to *build* an enclave, and ships as the installer.
  The tools never run on an end user's machine, but the static archives do, linked into third-party binaries — so a defect there cannot be withdrawn, and a fix lands only when each owner rebuilds and re-ships.
  For the trusted libraries and the trusted EDL stubs, that rebuild also re-signs the enclave and moves `MRENCLAVE`, which invalidates data sealed to the measurement and any attestation policy pinning it, so the cost falls on the enclave owner and uptake is slow.
  A trusted-library defect also sits inside the TCB; the untrusted helpers (`libsgx_utls.a`, `libsgx_uswitchless.a`, `libsgx_uprotected_fs.a`) are linked into host applications instead, outside the TCB and with no effect on `MRENCLAVE`.
  Where a change alters the bytes of a trusted archive, that consequence belongs in the PR description.
- The **untrusted runtime** — `enclave_runtime/urts` and `enclave_runtime/enclave_common` — is the host-side half a machine needs to *run* an enclave.
  It ships as distribution packages, so a defect is live on client systems rather than confined to the enclaves built with one SDK release.
  Remediation needs no third party to rebuild, but it is not purely ours either: our own packages reach only the users who take them, and independent distribution packagers build from these sources on their own schedule.
  It is also untrusted host code, outside the TCB.

The two fail differently, so neither outranks the other by default.
Weigh reach against remediability for the change in front of you.

This split is orthogonal to the trusted/untrusted one below.
Mind the naming in particular: the runtime system has both halves, and they ship by different routes.
The trusted half (`sdk/trts`) is linked into the enclave and travels with the SDK; only the untrusted half under `enclave_runtime/` ships as packages.

## Two trust domains — establish which one you are in first

| Domain | Where | Review posture |
| --- | --- | --- |
| **Trusted** (runs inside the enclave) | `sdk/trts`, `sdk/tlibc`, `sdk/tlibcxx`, `sdk/tlibcrypto`, `sdk/tservice`, `sdk/tseal`, `sdk/selib`, `sdk/protected_fs/sgx_tprotected_fs`, the enclave half of each sample under `SampleCode` | Everything crossing the boundary is attacker-controlled. Hold memory safety and defensive coding to the highest bar. |
| **Untrusted** (host side) | `enclave_runtime/urts`, `enclave_runtime/enclave_common`, the untrusted halves under `sdk/` (`sgx_uprotected_fs`, `sgx_uswitchless`, `utls`, `libcapable`), host tools, the application half of each sample under `SampleCode` | Still security-relevant, but more latitude. |

Do not assume `sdk/` means trusted.
Several features ship as a pair, and the `t`/`u` prefix is the domain marker: `sgx_tprotected_fs` against `sgx_uprotected_fs`, `sgx_tswitchless` against `sgx_uswitchless`, `ttls` against `utls`.
The two halves share a protocol, so a change to one usually implies the other — check whether the pull request updated both, and treat the data passing between them as crossing the boundary.

The boundary itself is declared in `.edl` files, and `sgx_edger8r` generates a stub pair from each: the trusted `*_t.c` is linked into the enclave, the untrusted `*_u.c` into the host application.
A change to an `.edl` file changes the ABI of that boundary — review it as an interface change, not as a code change.

In trusted code, specifically check:

- Pointers the generated bridge does not marshal — `[user_check]` parameters, nested pointers without marshalling annotations, and pointers an OCALL returns — are range-checked by hand **before** use with `sgx_is_outside_enclave()` or `sgx_is_within_enclave()`, not merely for `NULL`.
  Pointers the bridge already copies in need no second check.
- Untrusted memory is **copied in once**, and only the copy is used thereafter.
  Re-reading an untrusted location and acting on the second value is a TOCTOU bug even when each read is checked; polling a shared status field purely for signalling is not.
- Secrets are cleared with a function that will not be optimized away, and are not left behind in scratch buffers on an error path.
- Integer arithmetic on externally supplied sizes cannot overflow before a bounds check.
- Nothing relies on libc behaviour the trusted subset does not provide, such as locale; `errno` is provided.

### OCALLs: the outbound direction

An OCALL leaves the enclave, runs host code, and returns.
The whole round trip is attacker-controlled, and the generated stubs do not make it safe by themselves.

- **Everything an OCALL returns is untrusted input.**
  Return values, status codes and `[out]` buffers are all chosen by the host, which is equally free to report success for work it never performed.
  Validate them as rigorously as anything arriving through an ECALL.
- **Anything passed `[in]` to an OCALL is disclosed.**
  That includes structure padding and the uninitialized tail of a buffer, either of which can carry stale enclave bytes.
  Check that what is marshalled out contains only what is meant to leave.
- **The host controls when, and whether, an OCALL returns.**
  Holding a lock across an OCALL risks deadlock, since the host need never return.
  On the same thread, the host can re-enter only through ECALLs listed in that OCALL's EDL `allow(...)` clause.
  Where that list is non-empty, enclave invariants have to hold at the point of the OCALL, not merely at ECALL entry and exit; a change that extends an `allow(...)` list deserves the same scrutiny.
- **`[user_check]` switches off the generated marshalling and bounds checks.**
  It moves the entire burden onto hand-written code, so treat each use as something to be justified rather than as a default.
- **Switchless OCALLs keep the generated copy-in marshalling but dispatch differently**, through a request queue in shared untrusted memory served by a host worker thread instead of an enclave exit.
  The queue's status fields stay host-writable throughout, so the re-read rule above applies to them.
- The *pattern* of OCALLs is itself observable.
  Count, ordering, sizes and timing are visible to the host, so a loop issuing one OCALL per secret-dependent item leaks that structure regardless of what the payload is.

## Mitigation build flavors

The SDK builds in several CVE-2020-0551 mitigation flavors (default, `LOAD`, `CF`), and `buildenv.mk` composes flags **differently per flavor**.
A conclusion measured in one flavor does not generalize.

Flag variables are composed conditionally — appended to, overridden, and filtered out again — so what one holds depends on the flavor and on where in the file you look.
Gating on the mitigation variables is normal rather than suspect, but each gate needs its own justification: some hardening genuinely conflicts with a mitigation, and some gates have turned out to be unwarranted.

Treat "this variable already contains that one" as a claim to verify per flavor, never an assumption, and do not merge or collapse two flag variables on the strength of their contents in a single flavor.
Hardening and mitigation flags fail quietly — drop one and the binary still links and still runs, only with less protection — so they need checking even when nothing breaks.
Trusted makefiles also append `ENCLAVE_CFLAGS`/`ENCLAVE_CXXFLAGS` onto `CFLAGS`/`CXXFLAGS` rather than replacing them, and that ordering additionally cancels instrumentation enclaves cannot link.

If a change touches link or compile flags, the standard of proof is the expanded command per flavor — `make -n -B MAKE=true MITIGATION-CVE-2020-0551=LOAD <target>`, run in the directory whose makefile defines the target — compared against the base in **both** directions, covering what was gained as well as what was lost.
Three practical notes.
`-B` is needed because `make -n` omits recipes for up-to-date targets, so a warm tree prints nothing.
`MAKE=true` stops recursion, so a top-level phony target such as `sdk` shows only the sub-make calls; run in the sub-directory instead.
File targets whose rules are built from an absolute `$(BUILD_DIR)` or `$(OBJDIR)` must be named by that absolute path, because a relative name matches nothing and yields a confidently empty result.
Always run the control as well — the same comparison against the known-bad state must *report* the loss.
A check that cannot fail proves nothing.
Prefer `make -n` to building and diffing artifacts: editing a makefile does not invalidate the objects it governs, so a rebuild can produce byte-identical output and read as proof that the change does nothing.

To check flavor isolation of the built artifacts, use the mitigation's own signature.
The `lfence` count in a trusted archive differs by orders of magnitude between the default and the mitigated flavors, so cross-contamination between build trees shows up immediately.

## Make patterns that matter here

- **A rule with several targets and no pattern runs its recipe once per target.**
  If that recipe is a recursive `$(MAKE)`, a parallel build starts N concurrent sub-builds writing the same outputs.
  The fix is one phony producer that the targets depend on.
- **A static pattern rule** (`$(objs): $(DIR)/%.o: %.c`) running once per target is correct and intended — do not report it as the bug above.
- **Unordered phony prerequisites** of the same target may run concurrently under `-j`.
  If one writes a file another reads, that is a race even though a serial build always passes.
- **A generated artifact must be a prerequisite of every object that consumes it**, not only the first list someone wrote.
  Generated headers, generated sources and EDL stubs are all easy to miss when one source is compiled more than once — a second pass with different flags, or a per-variant object list — and `-j` can then reach the compile before the generator has run.
  Cheap proof without reproducing the race or touching the tree: `make -n -W <generator input> <object>`, naming both as the makefile does, and count the generator invocations; zero means the edge is missing.
- **An undefined make variable expands to nothing, silently.**
  A recipe referencing a variable that is assigned nowhere in the tree and is not part of the documented build interface (command line or environment) is dead text, and any flag someone later adds to it is discarded without warning.
- **Build state shared between variants needs a `clean` that accounts for all of them.**
  Per-flavor trees exist so the flavors do not reuse each other's objects, but where they share source-tree state, removing one flavor's tree while deleting that shared state strands the rest.
  The breakage surfaces on the next rebuild rather than at clean time, so a warm tree will not show it.

## Build verbosity (`make V=1`)

`make <target> V=1` must print every command the build runs; downstream packagers depend on it to diagnose failures with newer toolchains.
The rules are in `.github/instructions/build.instructions.md` and the implementation is `verbose.mk`.
CI's `check-make-verbosity.py` already rejects a bare `@` on a line that runs a command, a variable holding an `@`-prefixed recipe fragment, and an assignment to `VERBOSE`, so do not re-report those.
Spend the review on what it cannot see:

- **A makefile that runs without `buildenv.mk` gets an empty `$(Q)`.**
  That covers a standalone makefile and one that includes an installed SDK's `buildenv.mk`; unless it includes `verbose.mk` or sets a `Q ?=` fallback, every line prints even by default.
  Probe it: `make -s -C <dir> --eval 'qprobe: ; @echo "Q=[$(Q)]"' qprobe` must print `Q=[@]`, and `Q=[]` with `V=1`.
- **Discarded diagnostics.**
  `2>/dev/null`, `>/dev/null 2>&1`, `-s`/`--silent`, `MAKEFLAGS += -s` or `.SILENT:` on a compile, link, archive or sub-make step throws away the error a packager needs, and `V=1` cannot bring it back.
  The accepted alternative for a genuinely noisy component is a log under `$(BUILD_DIR)` that the failure path prints and points to, and that `clean` removes (`SUBMAKE_STDERR` in `sdk/Makefile.source`).
  Silencing a probe such as `command -v`, `git rev-parse` or `test -f` is fine.
- **A sub-build that ignores `V=1`.**
  CMake is covered by the exported `VERBOSE`.
  A new dependency or tool built by Ninja run directly, Meson, Cargo, autotools with silent rules enabled, or a wrapper script that runs the compiler needs its own verbose switch wired to `V=1`/`VERBOSE`.
- **A second verbosity mechanism.**
  A component-local `Q`, a private `*VERBOSE` variable or a differently named knob splits the interface; point at `verbose.mk` instead.
- **A command moved somewhere `V=1` does not reach.**
  Moving a toolchain call from a recipe into a script the recipe runs hides it just the same, unless the script echoes it (or runs `set -x`) under `V`/`VERBOSE`.

`make -n` prints `@` lines too, so it cannot show what a normal run hides; use the probe above, the lint, or a real `V=1` run of the affected target.

Do not flag:

- `@echo`/`@printf` progress lines such as `CC <= foo.o`: the default build is meant to be quiet.
- A bare `@` in `SampleCode/`, in the makefiles shipped inside the installer, in the automake `Makefile.am`/`Makefile.in` templates, or in the vendored ittnotify makefile.
  They are excluded on purpose; changing the installer's makefiles would change the installer payload.
- `$(Q)` on `mkdir`, `rm` or `clean` lines: the rule covers every command, not only compiles.

## Compatibility limits

The SDK is consumed from C, C++ and Rust through FFI, and should stay consumable from other languages.
These limits are fixed; a construct outside the language or toolchain window is the one case where "not here" is a hard answer rather than a judgement call.

- Public C headers under `common/inc/` and exported C symbols are a **C ABI**.
  Adding a field to a public struct, changing an enum value, or changing a function signature is a break.
  A C++ convenience layer over such a header must be additive and header-only over the canonical C interface, never a replacement for it; see `.github/instructions/public-headers.instructions.md`.
  The few C++-only public headers, such as `sgx_secure_align.h`, are C++ source APIs instead; hold them to the language-level and shipped-header rules below.
- A public header may sometimes change with no consumer in this repository, because the consumer is a different component.
  A search that finds only the declaration is normal there and is not evidence of dead code, so do not report it as unused.
  Check instead that the pull request says what the addition is for and who consumes it, and that it links the consuming change where one exists.
  Ask for that link when the purpose is not explained: a field that arrives with no stated consumer is hard to review now and harder to retire later.
- The language level is **C++17** for the SDK's own code.
  Trusted code is bound hardest, since it links the in-enclave C++ runtime subset rather than the system library.
  Untrusted components *may* be permitted to go beyond C++17, but treat that as a decision to confirm rather than assume, and the toolchain floor still governs either way.
  Shipped headers may be compiled by downstream consumers at a newer standard, so they must still compile cleanly and degrade gracefully.
- The toolchain floor is what [README.md](../../../README.md) states: its supported-OS list together with the compiler and library minimums it gives.
  Both move over time, so read them there rather than trusting a version named here.
  Flag anything assuming a newer compiler, glibc, binutils or CMake than that floor, including newly added `-W`/`-f` flags and `-Werror`, which can fail on a compiler the CI matrix does not cover.
- The top-level build interface is external as well, because packagers build from these sources.
  Renaming or dropping a make target, a documented variable or a build option breaks them as surely as an ABI change, so deprecate visibly rather than silently.

An intentional break must be called out explicitly.
Where the author has already documented and justified it, say so and move on rather than re-litigating.

## Modernization

Internally modern, externally C: the implementation should be modern and memory-safe, the boundary stays the C ABI described above.

- Surrounding code being old and C-like is **not** an automatic reason to leave a change unmodernized.
  It can be a legitimate reason — churn, review cost, or risk in a sensitive path — but say which one, rather than assuming it.
  Good code is worth more than consistency with dated code.
- Nobody is going to rewrite the tree in one pass, so improvement arrives piecewise.
  A change that leaves the code it touches safer than it found it is welcome, provided behaviour and compatibility hold.
- Prefer the safer construct where one is available: RAII over manual cleanup paths, bounded operations over raw pointer arithmetic, `constexpr` and typed constants over macros, standard algorithms over hand-rolled loops.
- In trusted code, be conservative about rewriting and demanding about safety at the same time.
  Favour changes that remove a class of error over changes that only alter how the code looks.

## Tests

The repository carries a gtest-based unit layer (`unittest.mk`, the root `test` target), so asking for tests is in scope rather than an imposition.

- Recommend tests for a code change, and be specific about what the test should cover rather than asking for one in the abstract.
- For a substantial change — a breaking change or a security fix above all — check whether a functional test came with it, and propose one where it did not.
  A security fix that lands without a regression test invites the same defect back.
- Build-system changes are the exception.
  A Makefile flag or dependency edit is not unit-testable, so the bar there is that it builds, preferably with a GitHub Actions job exercising the affected path, plus expanded `make -n` output for what a green run cannot show.

## Conventions worth enforcing

- Keep the license and copyright header on every source file.
  Migrating a full license block to `SPDX-License-Identifier: BSD-3-Clause` is welcome; removing it is not.
- Comments should describe **what the code is**, readable by someone opening the file later with no commit context.
  Flag comments that only make sense as diff narration — "now", "no longer", "instead of", "this fix".
  Verbosity is worth flagging too: a paragraph restating the line below it, or boilerplate that reads as padding rather than information.
  Terse and non-repeating is the goal.
  Beyond that, do not litigate comment style — a comment that is factual and earns its line should be left alone.
- Simulation mode (`SGX_MODE=SIM`) provides **no security guarantees**.
  Do not describe a change to simulation-only code as a security fix.

## Do not spend review budget on

- Pure style nits in a file that is already internally consistent — brace placement, naming that matches its neighbours, and the like.
  This is about formatting only; a substantive safety or correctness improvement is a different matter, covered above.
- Re-reporting a finding the author has already answered with measurements, unless you can point at a specific error in those measurements.
- Suggesting a change you have already asked for and that was implemented.
  Re-read the current state of the file before commenting on it.

## Severity

Reserve **High** for a trusted-code memory-safety or validation defect, a boundary or ABI break, a mitigation or hardening flag silently lost in some build flavor, or a parallel-build race that can produce a corrupt artifact.
Discarding a build step's compiler or sub-make errors with no way to recover them is **Medium**: nobody downstream can diagnose that failure.
A command that is only hidden from `V=1` is **Low**.
Build hygiene, naming and comment wording are **Low**.

If you suspect a genuine vulnerability, do not describe it in detail in a public review comment — follow [SECURITY.md](../../../SECURITY.md).

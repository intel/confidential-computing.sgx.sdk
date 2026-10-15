---
description: "Conventions for the Make/CMake build system, mitigation flavors, and packaging in the Intel SGX SDK."
applyTo: "**/Makefile,**/Makefile.*,**/*.mk,**/*.cmake,**/CMakeLists.txt"
---
# Build system guidance

These are **suggestions** for changes to the build. The build is **Make‑first**;
CMake exists in a few in‑tree components (e.g. `sdk/tlibcxx`) and in some
`external/` dependencies, but the top‑level build flow is still driven by Make.
It is appropriate to add CMake support for new components, but don't break the existing Make‑first flow.
Top level make targets need to remain backward compatible.

## Conventions

- Keep shared flags in the central build env ([buildenv.mk](../../buildenv.mk) and
  `common/buildenv.mk`) rather than scattering compiler flags across component
  makefiles.
- Preserve the security/hardening flags already applied (stack protector, RELRO,
  `-z now`, non‑exec stack, fortify, CET where enabled). Don't silently weaken them.
- `make preparation` must remain the entry point that initializes submodules,
  applies `external/` patches, and fetches prebuilt dependencies — keep new setup
  steps wired through it. Make targets should be re‑entrant and support incremental
  and parallel builds. Where `make preparation` is a prerequisite, try to detect that
  it hasn't run and emit a clear error rather than failing obscurely.
- Respect the existing knobs instead of inventing parallel ones: `SGX_MODE`
  (`HW`/`SIM`), `DEBUG`, and the `MITIGATION-CVE-2020-0551` flavors (`LOAD`, `CF`,
  or unset). `USE_OPT_LIBS` is legacy and no longer selects anything: the
  OpenSSL‑based (SGXSSL) SDK flavor was removed in 2.31, leaving Intel IPP crypto
  as the only `sgx_tcrypto` backend.

## Build verbosity

Build output has two levels, both implemented in [verbose.mk](../../verbose.mk);
follow it rather than adding another mechanism. Packagers rely on `V=1` to
diagnose failures with toolchains newer than the ones tested here.

- **By default, each build step prints one short line** from
  `$(call SAY,TAG,ARROW,FILE)`, on its own line just before the step:
  `CXX  <=  sdk/tlibc/foo.cpp` (`<=` and the source, for a compile) or
  `LINK =>  build/linux/sgx_sign` (`=>` and the output, for everything else).
  Tags are `CC`, `CXX`, `AS`, `LINK`, `AR`, `GEN` (code generation, CMake and
  configure sub-builds, keys) and `SIGN`. One line per recipe is enough; the
  later steps of the same recipe need none. Don't hand-write such lines with
  `echo`.
- **Every build step's command is silenced with `$(Q)`**: compile, assemble,
  link, archive, `objcopy`, code generation, signing, configure, CMake. So is
  housekeeping: directories, copying, moving or deleting files, stamps, guards
  and checks. `make V=1` prints all of them instead of the short lines. A bare
  `@` is only for a line that prints a message (`echo`, `printf`, `exit`,
  `$(info ...)`) and does nothing else: no chained command, no command
  substitution, no file redirection. These rules also apply to recipe
  templates in `define` blocks, to inline recipes after `;`, and to variables
  holding a recipe fragment.
- Sub-make lines (`$(MAKE) -C dir`) and structural steps (packaging scripts,
  `git` during preparation, coverage tools) print as they are.
- **Sub-builds follow the same two levels.** CMake prints its own
  `[ 47%] Building ...` lines and reads the `VERBOSE` that verbose.mk exports
  under `V=1`; don't force `CMAKE_VERBOSE_MAKEFILE` on. Automake projects get
  `AM_DEFAULT_VERBOSITY=0` on their `$(MAKE)` line, which turns on their silent
  rules (`CC  foo.lo`), and the `V=1` that verbose.mk exports turns them off.
  Any other build system (Ninja run directly, Meson, Cargo, a script that runs
  the compiler) needs its own quiet and verbose modes wired the same way.
- Don't print colour escape codes into build logs; if colour is wanted, enable
  it only when stdout is a terminal (`[ -t 1 ]`).
- `Q`, `SAY` and `VERBOSE` come from verbose.mk only. Don't assign them in a
  component makefile (apart from the fallbacks below), and don't add a private
  verbosity variable. `VERBOSE` is CMake's switch: verbose.mk exports it under
  `V=1`, and any non-empty value turns verbose mode on, as it does in CMake.
- A makefile that can run without `buildenv.mk` (a standalone makefile, or one
  that includes an installed SDK's `buildenv.mk`) must include verbose.mk
  itself or define matching `Q` and `SAY` fallbacks. Without them the build
  still works, but prints every command and no short lines.
- Keep compiler and sub-make stderr. Don't send it to `/dev/null`, and don't
  pass `-s`/`--silent` or set `.SILENT:` on build steps. If a component is too
  noisy for the console, write its stderr to a log file under `$(BUILD_DIR)`
  that a failure points to, and print it under `V=1`, as `SUBMAKE_STDERR` in
  [sdk/Makefile.source](../../sdk/Makefile.source) does. Have `clean` delete
  that log. Silencing a probe (`command -v`, `git rev-parse`, `test -f`) is
  fine.
- Deliberately out of scope: `SampleCode/` and the makefiles shipped inside
  the installer (`build_infrastructure/linux/installer/**`,
  `common/buildenv.mk`), because changing them changes the installer payload.
  Also out of scope: the automake `Makefile.am`/`Makefile.in` templates and the
  vendored ittnotify makefile.
- CI builds with `V=1`, and runs
  [check-make-verbosity.py](../../build_infrastructure/build-scripts/check-make-verbosity.py),
  which enforces the `$(Q)`, `SAY`, bare-`@`, progress-line, colour and
  `VERBOSE` rules. Run it locally after editing a makefile (`--self-test`
  checks the checker itself). The other rules above are checked in review.

## Mitigation flavors

- The SDK builds in multiple CVE‑2020‑0551 mitigation flavors that land in separate
  output directories (`build/linux`, `build/linuxCF`, `build/linuxLOAD`). Changes
  that touch compilation should keep all flavors building, not just the default.
- Mitigation toggles interact with assembler/linker flags and prebuilt library
  paths; change them deliberately and keep the per‑flavor library selection
  consistent.

## Portability and packaging

- Support the documented toolchain range; gate newer compiler flags on version
  checks the way existing code does (some flags require newer GCC).
- Keep packaging format selection (DEB vs RPM) auto‑detected; allow an explicit
  override but don't hard‑code one distro.
- Prefer changes that keep the build reproducible; avoid embedding timestamps,
  absolute paths, or build‑host specifics into artifacts. There is a dedicated
  reproducible‑build path (containerized, under `build_infrastructure/`); the
  several `Dockerfile`s in the tree are build/sample‑bring‑up helpers, not the
  product.

## Installer, BOMs, and downstream packagers

- This repo produces **two co‑equal deliverables**: the **SDK** — shipped as the
  self‑extracting **`.bin` installer** — which you need to *build* an enclave, and
  the untrusted **runtime** (`urts`, `libsgx-enclave-common`) — shipped as distro
  packages (DEB/RPM) — which you need to *run* one. Neither is a footnote: there's
  no enclave without the SDK and no execution without the runtime. The repo is
  named for the SDK, so the `.bin` is the natural lead artifact, but keep both in
  mind when a change affects what ships.
- Installer/package contents are **BOM‑driven**
  (`build_infrastructure/linux/installer/**/BOMs/*.txt`). The BOMs are the source of
  truth for what ships: **if a file isn't in a BOM, it isn't released.** Read them
  to see both the high‑level package dependencies and the exact file set. When you
  add or rename a shipped file, update the relevant BOM.
- This source tree is also consumed by **downstream distribution packagers**, so
  keep it friendly to their constraints:
  - The **build phase should not require network downloads** — support building
    against already‑present dependencies (don't bake fetches into compile steps).
  - **Packaging should be skippable** — building the libraries/tools must not force
    the project's own packaging, so a packager can plug in their own.
- Dependency management is currently **manual** (submodules, in‑tree patches,
  download scripts); a package manager such as Conan is a reasonable future option.
- When defining packages, aim for Intel packages to **co‑exist** with community
  ones via a provides‑style relationship (e.g. an `intel-*` package that *provides*
  the community library name) rather than conflicting with them.
- On a **substantial** change, consider adding a manual changelog entry in **both**
  packaging trees — the RPM `%changelog` in
  `build_infrastructure/linux/installer/rpm/<pkg>/*.spec` and the Debian changelog
  in `build_infrastructure/linux/installer/deb/<pkg>/.../debian/changelog`. These
  are hand‑maintained and low‑fidelity: most changes are **not** enumerated there
  (the release notes carry the detail), so treat this as an optional nudge for
  significant changes only.

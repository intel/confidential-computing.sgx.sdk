# Reviewing build output (`verbose.mk`)

Apply this checklist when a change touches a makefile (`Makefile`, `Makefile.*`,
`*.mk`), a CMake or autotools sub-build, `verbose.mk`, or
`build_infrastructure/build-scripts/check-make-verbosity.sh`.

Build output has two levels, and downstream packagers depend on both.
By default each build step prints one short line from `$(call SAY,...)`, such as `CXX  <=  sdk/tlibc/foo.cpp` or `LINK =>  build/linux/sgx_sign`, and its command is silenced with `$(Q)`.
`make V=1` prints every command instead, which is what a packager diagnosing a failure with a newer toolchain needs; CI builds with it.
The rules are in `.github/instructions/build.instructions.md` and the implementation is `verbose.mk`.
CI's `check-make-verbosity.sh` already rejects a build step that prints its command or has no `SAY` line in its recipe, loud housekeeping, a hand-written `CC <= foo.c` echo, colour codes outside a terminal check, a bare `@` on a line that runs a command, and an assignment to `VERBOSE`, so do not re-report those.
Spend the review on what it cannot see:

- **A message line that also does something.**
  The lint is line-based and ignores shell quoting, so a bare `@` passes whenever the line starts with `echo`, `printf`, `exit`, `true`, `:`, `#` or `$(info ...)`.
  It does not see what follows: `@echo x; rm y`, `@echo x > file`, `@echo $$(cmd)`, `$(shell ...)` or `@$(info x) cc ...` hide that command under `V=1`.
- **A recipe line the lint does not read as one.**
  It checks tab-indented lines only, so an inline recipe (`target: ; @cmd`) and an `@` line in a `define` body that is not tab-indented go unchecked.
- **A build step the lint does not recognise.**
  It matches the usual tool names, not a project-specific wrapper, a `$(call ...)` macro or a variable that runs the toolchain.
  Such a step must still be silenced with `$(Q)` and announced with `SAY`.
- **A wrong tag or arrow.**
  Compiles use `CC`/`CXX`/`AS` with `<=` and the source (`$<`); everything else uses `=>` and the file produced, which for a phony target is the real output rather than `$@`.
- **A sub-build without both levels.**
  CMake gets them from `VERBOSE`; do not force `CMAKE_VERBOSE_MAKEFILE` on.
  An automake project needs `AM_DEFAULT_VERBOSITY=0` on its `$(MAKE)` line.
  Ninja run directly, Meson, Cargo or a wrapper script that runs the compiler needs its own quiet and verbose modes wired to `V=1`.
- **A makefile that runs without `buildenv.mk` gets an empty `$(Q)` and `SAY`.**
  That covers a standalone makefile and one that includes an installed SDK's `buildenv.mk`; unless it includes `verbose.mk` or defines both fallbacks, it prints every command and no short lines.
  Probe it: `make -s -C <dir> --eval 'qprobe: ; @echo "Q=[$(Q)]"' qprobe` must print `Q=[@]`, and `Q=[]` with `V=1`.
- **Discarded diagnostics.**
  `2>/dev/null`, `>/dev/null 2>&1`, `-s`/`--silent`, `MAKEFLAGS += -s` or `.SILENT:` on a compile, link, archive or sub-make step throws away the error a packager needs, and `V=1` cannot bring it back.
  The accepted alternative for a genuinely noisy component is a log under `$(BUILD_DIR)` that the failure path prints and points to, and that `clean` removes (`SUBMAKE_STDERR` in `sdk/Makefile.source`).
  Silencing a probe such as `command -v`, `git rev-parse` or `test -f` is fine.
- **A second verbosity mechanism.**
  A component-local `Q` or `SAY`, a private `*VERBOSE` variable or a differently named knob splits the interface; point at `verbose.mk` instead.

`make -n` prints `@` and `$(Q)` lines too, so it cannot show what a normal run hides; use the probe above, the lint, or a real run of the affected target with and without `V=1`.

Do not flag:

- Sub-make lines (`$(MAKE) -C dir`) and structural steps (packaging scripts, `git` during preparation, coverage tools) that print as they are.
- A message that adds information rather than restating a step: an error, a hint, a test result such as `RUN => app [OK]`.
- A bare `@`, a loud command or a hand-written progress line in `SampleCode/`, in the makefiles shipped inside the installer, in the automake `Makefile.am`/`Makefile.in` templates, or in the vendored ittnotify makefile.
  They are excluded on purpose; changing the installer's makefiles would change the installer payload.

## Severity

Discarding a build step's compiler or sub-make errors with no way to recover them is **Medium**: nobody downstream can diagnose that failure.
A build step that `V=1` cannot reveal is **Medium** as well; a missing or wrong `SAY` line, or a loud command in the default output, is **Low**.

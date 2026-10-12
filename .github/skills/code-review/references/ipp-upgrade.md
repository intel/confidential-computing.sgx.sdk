# Reviewing Intel IPP crypto updates

Apply this checklist when a change touches any part of the coordinated Intel
Cryptography Primitives Library (IPP) integration, especially:

- `external/ippcp_internal/ipp-crypto` or its gitlink revision;
- `external/ippcp_internal/0001-Cryptography-Primitives-for-SGX.patch`;
- `build_infrastructure/download_prebuilt.sh`;
- `external/ippcp_internal/inc/sgx_ippcp.h`; or
- `sdk/tlibcrypto/ipp/ipp_disp/intel64/`.

An IPP source-only bump is usually incomplete. Unless the pull request explains
why a step does not apply, review the source, prebuilt libraries, generated
dispatchers, and SGX API mappings as one coordinated dependency update.

## Optimized libraries

The optimized prebuilt must match the updated IPP source and contain all three
CVE-2020-0551 variants:

- `no_mitigation/libippcp.a`;
- `cve_2020_0551_load/libippcp.a`; and
- `cve_2020_0551_cf/libippcp.a`.

Check that `build_infrastructure/download_prebuilt.sh` selects the corresponding
prebuilt version and checksum file. Building the three variants and the
reproducible-build entry point are documented in
`external/ippcp_internal/README.md`. Publishing release artifacts is an Intel
release process outside this repository and is not part of public contribution
review.

## Generated dispatchers

Run `make disp` from `external/ippcp_internal/` after building the updated IPP
library. Run it in a clean copy or preserve the pre-generation tree for
comparison: the generator overwrites dispatcher sources and can silently remove
intentional manual changes.

Review the generated delta rather than accepting it mechanically. In particular:

- new public IPP APIs should have matching dispatcher sources;
- removed APIs should not leave stale dispatcher sources;
- ISA selection should remain consistent with neighboring dispatchers; and
- manual workarounds should remain unless their removal is explicitly in scope
  and independently validated.

The generator does not update
`external/ippcp_internal/inc/sgx_ippcp.h`. Add a mapping from every new public
IPP API to its `sgx_disp_` wrapper and check that no generated dispatcher is left
unreachable through the SGX header.

## Validation

Require evidence that:

1. the no-mitigation, `LOAD`, and `CF` IPP variants build;
2. the resulting dispatcher tree was compared with the generator output;
3. every public IPP API has both a dispatcher source and an SGX macro mapping;
4. `libsgx_disp.a` and `libsgx_tcrypto.a` build with the updated headers and
   optimized libraries; and
5. behavior affected by an added or removed workaround was tested on hardware
   supporting the relevant ISA path.

Do not treat a successful default-flavor build as evidence for the two mitigated
variants. Do not infer that a generated file is correct merely because it
compiles: generation can produce valid code while dropping an SGX-specific
manual guard.
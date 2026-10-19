#!/usr/bin/env bash
#
# Copyright(c) 2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

# Check the build-output rules in verbose.mk: a build step prints one short
# $(call SAY,...) line and is silenced with $(Q), so `make V=1` shows every
# command. One grep per rule; see the messages below for what each flags.
#
# Line-based on purpose: a best-effort guard against accidental regressions,
# not a make or shell parser, so a message line that also runs something
# (`@echo x; rm y`) passes. Review covers the rest
# (.github/skills/code-review/references/build-output.md).

set -uo pipefail
# die often runs in a pipeline stage, a subshell whose exit does not stop the
# script, so it also leaves $tmp/.failed for the main shell to check.
die() { echo "check-make-verbosity: $*" >&2; [ -z "${tmp:-}" ] || touch "$tmp/.failed"; exit 2; }

top=$(git rev-parse --show-toplevel) || die "not in a git checkout"
cd "$top" || die "cannot enter $top"
tmp=$(mktemp -d) || die "mktemp failed"
trap 'rm -rf "$tmp"' EXIT
scope=(
    '*Makefile*' '*.mk'
    # Shipped to users as-is: changing them changes the release payload.
    ':!:SampleCode/' ':!:common/buildenv.mk' ':!:build_infrastructure/linux/installer/'
    # Autotools templates: automake has its own silent rules (AM_V_*).
    ':!:*.am' ':!:*.in'
    # Vendored third-party code. Submodules are listed as gitlinks, not files.
    ':!:external/vtune/'
    # Defines Q, SAY and VERBOSE, so it is the one place allowed to.
    ':!:verbose.mk'
)
git ls-files -z -- "${scope[@]}" >"$tmp/.files" || die "git ls-files failed"
mapfile -d '' files <"$tmp/.files"
[ ${#files[@]} -gt 0 ] || die "no makefiles found"

# Join each backslash-continued line onto its first line, leaving blank lines
# behind so line numbers still match, and check that scratch copy instead.
# A recipe line that is only a shell comment runs nothing, so blank it too.
for f in "${files[@]}"; do
    mkdir -p "$tmp/$(dirname "$f")" &&
    awk 'function flush() { if ($0 ~ /^\t[ \t]*[-+@]*[ \t]*#/) $0 = ""
                            print; for (; n > 0; n--) print ""; buf = "" }
         /\\$/ { buf = buf substr($0, 1, length($0) - 1) " "; n++; next }
         { $0 = buf $0; flush() }
         END { if (n) { $0 = buf; n--; flush() } }' "$f" >"$tmp/$f" ||
        die "cannot read $f"
done
cd "$tmp" || die "cannot enter $tmp"

# Patterns (POSIX ERE), each matched against a whole makefile line.
RECIPE=$'^\t''[[:space:]]*[-+]*'                # a recipe line, up to its @ or $(Q)
QUIET='(\$\(Q\)|@)'
# A command word: at the start, or after && || ; ( (and then/else/do there),
# past VAR=value. Quoted text and a trailing # comment are not searched.
CMD='(([^"'\''#]|[^[:space:]"'\''#]#|"[^"]*"|'\''[^'\'']*'\'')*(&&|\|\||;|\()([[:space:]]*(then|else|do)[[:space:]])?)?[[:space:]]*([A-Za-z_][A-Za-z0-9_]*=[^ ]*[[:space:]]+)*"?'
STEP='(\$\((CC|CXX|AR|LD|AS|OBJCOPY|STRIP|RANLIB|EDGER8R|SGX_EDGER8R|SGX_ENCLAVE_SIGNER)\)|\$\(call rename_nip_sections|([^ ]*/)?(cmake|ocamlbuild|gcc|g\+\+|cc|c\+\+|ar|ld|objcopy|strip|ranlib|openssl|patch|configure|autogen\.sh)([ ,;)"]|$))'
HOUSE='(\$\((CP|MKDIR|RM|LN|MV)\)|(cp|mkdir|rm|mv|ln|touch)([ ;)"]|$))'
MESSAGE='(["'\'']?(echo|printf|exit|true|:)["'\'']?([[:space:];]|$)|#|\$\((info|warning|error) )'
TAG='(CC|CXX|AS|AR|LD|LINK|GEN|SIGN|OBJCOPY|STRIP|EDL|\$\((CC|CXX|AR|LD|AS)\))'

# lines PATTERN: the matching lines, as file:line:text.
# not PATTERN: drop the lines whose text matches.
lines() { grep -HnE -- "$1" "${files[@]}"; [ $? -le 1 ] || die "grep failed"; }
not() {
    local re=$1
    [ "${re:0:1}" != '^' ] || re="^[^:]+:[0-9]+:${re#^}"
    grep -vE -- "$re"; [ $? -le 1 ] || die "grep failed"
}
report() { sed "s/\$/    <- $1/"; }

{
    lines "$RECIPE@" | not "$RECIPE@[-+@]*[[:space:]]*$MESSAGE" |
        report 'bare @ on a command; use $(Q)'
    lines "$RECIPE$QUIET?[[:space:]]*(echo|printf)[[:space:]]+[\"']?[[:space:]]*(\\\$\([A-Za-z_]+\)[[:space:]]*)?$TAG[[:space:]]*(<=|=>)" |
        report 'hand-written progress line; use $(call SAY,...)'
    lines "$RECIPE$CMD$STEP" | not "$RECIPE($QUIET|\\\$\(call SAY,)" |
        report 'build step prints its command; silence it with $(Q) and add $(call SAY,...)'
    lines "$RECIPE$CMD$HOUSE" | not "$RECIPE($QUIET|\\\$\(call SAY,)" |
        report 'housekeeping prints its command; silence it with $(Q)'
    lines '\\(033|e|x1[bB])\[' | not '(\[|test)[[:space:]]+-t[[:space:]]+1' |
        report 'colour escape codes outside a `[ -t 1 ]` check'
    lines '^[[:space:]]*((override|export)[[:space:]]+)*[A-Za-z_][A-Za-z0-9_.-]*[[:space:]]*[:?+!]?=[[:space:]]*[-+]*@' |
        report 'value starts with @; use $(Q)'
    lines $'^([^\t#=]*:[[:space:]]*)?[[:space:]]*((override|export|private)[[:space:]]+)*VERBOSE[[:space:]]*[:?+!]?=' |
        report 'assigns VERBOSE, which belongs to CMake; use V or $(Q)'

    # A recipe with a silenced build step needs a SAY line somewhere in it.
    # A recipe runs from a rule line to the next line that is not a recipe,
    # a comment or a conditional; `clean` rules and define bodies are exempt.
    STEP_LINE="$RECIPE$QUIET$CMD$STEP" awk '
        function done() {
            if (step && !say && rule !~ /clean/) print step "    <- build step without a $(call SAY,...) line"
            step = say = 0
        }
        FNR == 1 { done(); indef = 0 }
        /^[[:space:]]*((override|export)[[:space:]]+)*define([[:space:]]|$)/ { indef = 1 }
        /^[[:space:]]*endef/ { indef = 0; next }
        indef || /^[[:space:]]*($|#|ifn?eq|ifn?def|else|endif)/ { next }
        !/^\t/ { done(); rule = $0; next }
        /\$\(call SAY,/ { say = 1 }
        !step && $0 ~ ENVIRON["STEP_LINE"] { step = FILENAME ":" FNR ":" $0 }
        END { done() }
    ' "${files[@]}" || die "awk failed"
} >"$tmp/.findings"
[ ! -e "$tmp/.failed" ] || exit 2

# One finding per line (the first rule that matched), in file order.
findings=$(awk -F: '!seen[$1 ":" $2]++' "$tmp/.findings" | sort -t: -k1,1 -k2,2n) \
    || die "failed to post-process findings"
if [ -n "$findings" ]; then
    printf '%s\n' "$findings"
    echo "$(wc -l <<<"$findings") finding(s) against the build-output rules in verbose.mk."
    exit 1
fi
echo "OK: ${#files[@]} makefiles follow the build-output rules in verbose.mk."

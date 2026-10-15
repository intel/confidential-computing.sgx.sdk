#!/usr/bin/env python3
#
# Copyright(c) 2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

"""Check that `make V=1` can still show every build command (see verbose.mk).

Flags, in the tracked makefiles:
  - recipe lines silenced with a bare `@` that run a command: use `$(Q)`.
    A bare `@` is fine on lines that only print a message (echo, printf, exit,
    or a chain of those) and do nothing else: no other command, command
    substitution (including make's $(shell ...)) or file redirection. Recipe
    templates and `@` lines inside `define` count too, and so does an inline
    recipe after `;` on a rule line (`target: ; @cmd`);
  - variables whose value starts with `@` (a silenced recipe fragment);
  - assignments to VERBOSE, global or target-specific, outside verbose.mk: it is
    CMake's switch.

It guards against accidental regressions in ordinary makefiles; it is not
meant to see through deliberately obfuscated ones.

Exits non-zero and lists file:line for each finding. Run from anywhere in the
repository. `--self-test` checks the checker against the fixtures below instead.
"""
import re
import subprocess
import sys

# Not converted on purpose: SampleCode and the makefiles shipped inside the
# installer (changing them changes the installer payload), the automake
# templates (automake has its own V=1), and the vendored ittnotify makefile.
EXCLUDE = re.compile(
    r'^(SampleCode/|build_infrastructure/linux/installer/|common/buildenv\.mk$'
    r'|external/vtune/)|\.(am|in)$')
MAKEFILE = re.compile(r'(^|/)(Makefile[^/]*|[^/]*\.mk)$')
SILENT_RECIPE = re.compile(r'^\t[-+]*@[-+@]*\s*(.*)$')
MESSAGE = re.compile(r'^(echo\b|printf\b|exit\b|#|\$\((info|warning|error) |:(\s|$)|true\b)')
SILENT_VAR = re.compile(r'^\s*[A-Za-z_][A-Za-z0-9_.-]*\s*[:?+!]?=\s*[-+]*@')
VERBOSE_ASSIGN = re.compile(
    r'^(\s*|[^\t#=]*?:\s*)((override|export|private)\s+)*VERBOSE\s*[:?+!]?=')
# make runs $(shell ...) while expanding the line, wherever it sits in the shell text.
MAKE_SHELL = re.compile(r'\$[({]shell[\s)}]')


# Outside quotes, these run another command or touch a file. `>&2`-style fd
# duplications are removed first: they only move the message to stderr.
SIDE_EFFECT = re.compile(r'[;&|<>]')
FD_DUP = re.compile(r'[0-9]*[<>]&[0-9-]')


def scan_shell(cmd):
    """Split a recipe line the way sh quotes it.

    Returns the text outside quotes, and whether a command substitution
    (`...` or $(...), written $$( in a makefile) runs anywhere: outside
    quotes or inside double quotes, but not inside single quotes.
    """
    outside, quote, i = [], None, 0
    substitutes = MAKE_SHELL.search(cmd) is not None
    while i < len(cmd):
        c = cmd[i]
        if quote == "'":
            if c == "'":
                quote = None
        elif c == '\\':
            i += 2
            continue
        elif c == '`' or cmd.startswith('$$(', i):
            substitutes = True
        elif quote == '"':
            if c == '"':
                quote = None
        elif c in '\'"':
            quote = c
        else:
            outside.append(c)
        i += 1
    return ''.join(outside), substitutes


def message_only(cmd):
    """True when a recipe line only prints or exits, so a bare `@` hides nothing."""
    if not MESSAGE.match(cmd) and not MESSAGE.match((first_word(cmd) or '') + ' '):
        return False
    if cmd.startswith('#'):  # a shell comment: the rest of the line never runs
        return True
    if MAKE_SHELL.search(cmd):
        return False
    if cmd.startswith('$('):
        # $(info ...) and friends expand to nothing, so anything after the
        # closing parenthesis is a command that runs.
        depth = 0
        for i, c in enumerate(cmd):
            depth += (c == '(') - (c == ')')
            if depth == 0 and c == ')':
                return not cmd[i + 1:].strip()
        return False
    _, substitutes = scan_shell(cmd)
    if substitutes:
        return False
    # A chain such as `echo "ERROR: ..."; echo "hint"; exit 1` is still only a
    # message: every command in it has to be one, with no pipe or file redirection.
    # The command word is read with its quotes removed, so `"touch" x` is a touch.
    for segment in shell_segments(cmd):
        outside, _ = scan_shell(segment)
        if SIDE_EFFECT.search(FD_DUP.sub('', outside)):
            return False
        word = first_word(segment)
        if word is not None and not MESSAGE.match(word + ' '):
            return False
    return True


def shell_segments(cmd):
    """Split a recipe line at the `;`, `&&` and `||` that sh sees, quotes kept."""
    segments, start, quote, i = [], 0, None, 0
    while i < len(cmd):
        c = cmd[i]
        if quote == "'":
            quote = None if c == "'" else quote
        elif c == '\\':
            i += 2
            continue
        elif quote == '"':
            quote = None if c == '"' else quote
        elif c in '\'"':
            quote = c
        elif c == ';' or cmd.startswith('&&', i) or cmd.startswith('||', i):
            segments.append(cmd[start:i])
            i += 1 if c == ';' else 2
            start = i
            continue
        i += 1
    segments.append(cmd[start:])
    return segments


def first_word(segment):
    """The command word of a shell command, quotes removed; None when empty."""
    word, quote, started = [], None, False
    for c in segment.lstrip():
        if quote:
            if c == quote:
                quote = None
            else:
                word.append(c)
        elif c in '\'"':
            quote, started = c, True
        elif c.isspace():
            break
        else:
            word.append(c)
            started = True
    return ''.join(word) if started else None


def logical_lines(lines):
    """Yield (line number, text) with backslash continuations joined."""
    start, parts = None, []
    for num, line in enumerate(lines, 1):
        if start is None:
            start = num
        if line.endswith('\\'):
            parts.append(line[:-1])
            continue
        parts.append(line)
        yield start, ' '.join(parts)
        start, parts = None, []
    if parts:
        yield start, ' '.join(parts)


def inline_recipe(line):
    """The recipe after `;` on a rule line (`target: prereqs ; recipe`), else None.

    Colons, semicolons and `=` inside $(...) or ${...} do not count, so function
    calls, variable assignments and target-specific variables are not mistaken
    for a rule with an inline recipe.
    """
    if line.startswith('\t'):
        return None
    depth, colon = 0, None
    for i, c in enumerate(line):
        if c in '({':
            depth += 1
        elif c in ')}':
            depth = max(0, depth - 1)
        elif depth == 0 and c == '#':
            return None
        elif depth == 0 and c == '=':
            return None  # an assignment, or a target-specific variable
        elif depth == 0 and c == ':' and colon is None:
            if line[i + 1:i + 2] == '=' or line[i + 1:i + 3] == ':=':
                return None
            colon = i
        elif depth == 0 and c == ';' and colon is not None:
            return line[i + 1:]
    return None


def check(lines):
    findings, in_define = [], 0
    for num, line in logical_lines(lines):
        stripped = line.strip()
        if re.match(r'(override\s+|export\s+)*define\b', stripped):
            in_define += 1
            continue
        if stripped == 'endef':
            in_define = max(0, in_define - 1)
            continue
        inline = inline_recipe(line)
        if inline is not None:
            line = '\t' + inline.lstrip()
        elif in_define and re.match(r'[-+]*@', line):
            # A `define` body expanded into a recipe: `@...` silences it there.
            line = '\t' + line
        recipe = SILENT_RECIPE.match(line)
        if recipe and not message_only(recipe.group(1)):
            findings.append((num, 'silenced with a bare @; use $(Q)'))
        elif SILENT_VAR.match(line):
            findings.append((num, 'value starts with @; use $(Q)'))
        elif VERBOSE_ASSIGN.match(line):
            findings.append((num, 'assigns VERBOSE, which belongs to CMake; use V or $(Q)'))
    return findings


# (makefile text, line numbers expected to be flagged)
FIXTURES = [
    ('x:\n\t@$(CC) -c a.c\n\t@echo "CC a.c"\n\t@exit 1\n\t@# note; rm z\n', [2]),
    ('x:\n\t@echo hi; cc -c x.c\n\t@echo generated > out.txt\n\t@echo < in\n', [2, 3, 4]),
    ('x:\n\t@echo "a; b > c" >&2\n\t@echo ok 2>&1\n\t@echo escaped \\; semicolon\n', []),
    ('x:\n\t@echo $$(id)\n\t@echo "rev: $$(git rev-parse HEAD)"\n\t@echo "`id`"\n', [2, 3, 4]),
    ("x:\n\t@echo 'literal $$(not run) `nor this`'\n\t@echo \"it's \\\"q\\\" $(CC)\"\n", []),
    ('x:\n\t@echo continued \\\n\t  ; rm -rf y\n', [2]),
    ('define tpl\n\t+@$$(MAKE) -f x\nendef\n', [2]),
    ('FRAG = @$(CC) -c a.c\nVERBOSE := 0\noverride export VERBOSE = 1\n', [1, 2, 3]),
    ('x: ; @$(CC) -c a.c\n$(OBJS): %.o: %.c ; @$(CC) -c $<\ny: z ;@echo ok\nw: ;\n', [1, 2]),
    ('A := a; @b\nt: V = a ; @b\n$(error ERROR: x; @y)\nx:: ; @$(AR) rcs $@\n', [4]),
    ('x: ; $(Q)$(CC) -c a.c\n', []),
    ('x:\n\t@$(info preparing) cc -c a.c\n\t@$(info preparing)\n\t@$(warning a (b) c)\n', [2]),
    ('x:\n\t@echo "ERROR: a; b"; echo "hint" >&2; exit 1\n\t@echo a && exit 1 || true\n'
     '\t@echo a; rm -f b\n\t@echo a | tee log\n\t@exit 1; cc -c a.c\n', [4, 5, 6]),
    ('x:\n\t@echo ready; "touch" "artifact"\n\t@echo b; "$(MAKE)" "components"\n'
     '\t@"echo" "a; b"; \'exit\' 1\n\t@echo "ready"; echo "done; really" >&2\n', [2, 3]),
    ('x:\n\t@echo "rev: $(shell git rev-parse HEAD)"\n\t@$(info $(shell id))\n'
     "\t@echo '${shell id}'\n\t@echo shell is fine\n", [2, 3, 4]),
    ('sdk: VERBOSE :=\nx y: export VERBOSE = 1\n%.o: override VERBOSE ?=\nV_SDK := VERBOSE\n', [1, 2, 3]),
    ('define RUN\n@$(CC) -c a.c\n-@rm x\n@echo fine\nnot a recipe @here\nendef\n', [2, 3]),
]


def self_test():
    failures = 0
    for text, expected in FIXTURES:
        got = [num for num, _ in check(text.split('\n'))]
        if got != expected:
            failures += 1
            print(f'FAIL: expected lines {expected}, got {got}, for:\n{text}')
    print(f'{len(FIXTURES) - failures}/{len(FIXTURES)} self-test fixtures pass.')
    return 1 if failures else 0


def main():
    if '--self-test' in sys.argv[1:]:
        return self_test()
    top = subprocess.run(['git', 'rev-parse', '--show-toplevel'], capture_output=True,
                         text=True, check=True).stdout.strip()
    files = subprocess.run(['git', '-C', top, 'ls-files'], capture_output=True, text=True,
                           check=True).stdout.split('\n')
    total = 0
    for path in files:
        # verbose.mk defines Q and VERBOSE, so it is the one place allowed to.
        if not MAKEFILE.search(path) or EXCLUDE.search(path) or path == 'verbose.mk':
            continue
        with open(f'{top}/{path}', encoding='utf-8') as fh:
            for num, why in check(fh.read().split('\n')):
                print(f'{path}:{num}: {why}')
                total += 1
    if total:
        print(f'{total} finding(s): `make V=1` would not show these commands. See verbose.mk.')
    return 1 if total else 0


if __name__ == '__main__':
    sys.exit(main())

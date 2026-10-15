#!/usr/bin/env python3
#
# Copyright(c) 2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

"""Check the build-output rules in verbose.mk.

By default each build step prints one short `$(call SAY,...)` line, such as
`CXX  <=  foo.cpp`, and its command is silenced with $(Q); `make V=1` prints the
commands instead. Flags, in the tracked makefiles:
  - a build step (compiler, assembler, linker, archiver, objcopy, code
    generator, signer, openssl, cmake, configure) that is not silenced with
    $(Q), or whose recipe has no $(call SAY,...) line. Sub-makes, `clean`
    targets and the steps after the first in a recipe need no tag;
  - housekeeping (cp, mkdir, rm, mv, ln, touch) that is not silenced with $(Q);
  - a hand-written progress line (`CC <= foo.c`, `LINK => libfoo.a`): use SAY;
  - colour escape codes outside a `[ -t 1 ]` terminal check;
  - a bare `@` on a line that runs a command. A bare `@` is fine only on a line
    that prints a message (echo, printf, exit, $(info ...), or a chain of
    those) and does nothing else: no other command, command substitution
    (including make's $(shell ...)) or file redirection. Recipe templates and
    `@` lines inside `define` count, and so does an inline recipe after `;` on
    a rule line (`target: ; @cmd`);
  - a variable whose value starts with `@` (a silenced recipe fragment);
  - an assignment to VERBOSE, global or target-specific, outside verbose.mk: it
    is CMake's switch.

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
SILENT_RECIPE = re.compile(r'^\t[ \t]*[-+]*@[-+@]*\s*(.*)$')
MESSAGE = re.compile(r'^(echo\b|printf\b|exit\b|#|\$\((info|warning|error) |:(\s|$)|true\b)')
SILENT_VAR = re.compile(r'^\s*[A-Za-z_][A-Za-z0-9_.-]*\s*[:?+!]?=\s*[-+]*@')
VERBOSE_ASSIGN = re.compile(
    r'^(\s*|[^\t#=]*?:\s*)((override|export|private)\s+)*VERBOSE\s*[:?+!]?=')
# make runs $(shell ...) while expanding the line, wherever it sits in the shell text.
MAKE_SHELL = re.compile(r'\$[({]shell[\s)}]')
RECIPE = re.compile(r'^\t[ \t]*[-+]*(\$\$?\(Q\)|@)?[-+@]*\s*(.*)$')
SAY_CALL = re.compile(r'^\$\$?\(call SAY,')
# The first word of a shell command that is a build step.
BUILD_STEP = re.compile(
    r'^(\$\$?\((CC|CXX|AR|LD|AS|OBJCOPY|STRIP|RANLIB|EDGER8R|SGX_EDGER8R|SGX_ENCLAVE_SIGNER)\)'
    r'|\$\$?\(call rename_nip_sections'
    r'|(\S*/)?(cmake|ocamlbuild|gcc|g\+\+|cc|c\+\+|ar|ld|objcopy|strip|ranlib|openssl|patch'
    r'|configure|autogen\.sh))(\s|,|$)')
HOUSEKEEPING = re.compile(r'^(\$\((CP|MKDIR|RM|LN|MV)\)|cp|mkdir|rm|mv|ln|touch)(\s|$)')
SHELL_KEYWORDS = {'then', 'else', 'elif', 'do', 'if', 'while', 'until', '!', '{', '('}
ENV_ASSIGN = re.compile(r'^[A-Za-z_][A-Za-z0-9_]*=')
PROGRESS = re.compile(
    r'^(echo|printf)\s+["\']?\s*(\$\$?\(\w+\)\s*)?'
    r'(CC|CXX|CPP|AS|AR|LD|LINK|GEN|SIGN|OBJCOPY|STRIP|EDL|\$\$?\((CC|CXX|AR|LD|AS)\))\s*(<=|=>)')
COLOUR = re.compile(r'\\(033|e|x1[bB])\[')
TTY_CHECK = re.compile(r'(\[|test)\s+-t\s+1')
DIRECTIVE = re.compile(r'^\s*(ifeq|ifneq|ifdef|ifndef|else|endif|define|endef)\b')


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
    # A chain such as `echo "ERROR: ..."; echo "hint"; exit 1` is still only a
    # message: every command in it has to be one, with no pipe, file redirection
    # or command substitution. The command word is read with its quotes removed,
    # so `"touch" x` is a touch.
    for segment in shell_segments(cmd):
        outside, substitutes = scan_shell(segment)
        if substitutes or SIDE_EFFECT.search(FD_DUP.sub('', outside)):
            return False
        word = first_word(segment)
        if word is not None and not MESSAGE.match(word + ' '):
            return False
    return True


def shell_segments(cmd, pipes=False):
    """Split a recipe line at the `;`, `&&` and `||` (and `|` with pipes) that sh sees, quotes kept.

    An unquoted `#` that starts a word begins a shell comment, which ends the line.
    """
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
        elif c == '#' and (i == 0 or cmd[i - 1] in ' \t;&|('):
            break
        elif c == ';' or cmd.startswith('&&', i) or cmd.startswith('||', i):
            segments.append(cmd[start:i])
            i += 1 if c == ';' else 2
            start = i
            continue
        elif pipes and c == '|':
            segments.append(cmd[start:i])
            start = i + 1
        i += 1
    segments.append(cmd[start:i])
    return segments


def split_word(segment):
    """(first word with its quotes removed, the rest of the text); word is None when empty."""
    segment = segment.lstrip()
    word, quote, started = [], None, False
    for i, c in enumerate(segment):
        if quote:
            if c == quote:
                quote = None
            else:
                word.append(c)
        elif c in '\'"':
            quote, started = c, True
        elif c.isspace():
            return ''.join(word), segment[i:]
        else:
            word.append(c)
            started = True
    return (''.join(word) if started else None), ''


def first_word(segment):
    """The command word of a shell command, quotes removed; None when empty."""
    return split_word(segment)[0]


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




def commands(cmd):
    """The commands in a recipe line: shell keywords, `cd` and env assignments dropped.

    Each starts with its command word, quotes removed (`"$(CC)"` reads as $(CC)),
    followed by the text of its arguments that sits outside quotes.
    """
    out = []
    for segment in shell_segments(cmd, pipes=True):
        # A subshell's parentheses can touch the words: `(cd d && make x)`.
        segment = segment.strip()
        while segment.startswith('('):
            segment = segment[1:].lstrip()
        while segment.endswith(')') and segment.count(')') > segment.count('('):
            segment = segment[:-1].rstrip()
        word, rest = split_word(segment)
        while word is not None and (word in SHELL_KEYWORDS or ENV_ASSIGN.match(word)):
            word, rest = split_word(rest)
        if word is not None and word != 'cd':
            out.append((word + ' ' + scan_shell(rest)[0].strip()).strip())
    return out


def is_build_step(cmd):
    return any(BUILD_STEP.match(c) for c in commands(cmd))


def is_housekeeping(cmd):
    return any(HOUSEKEEPING.match(c) for c in commands(cmd))


def rule_target(line):
    """The target part of a rule line, or None when the line is not a rule.

    A target-specific assignment (`x: CFLAGS += -g`) is not a rule: no recipe follows it.
    """
    if line.startswith('\t') or DIRECTIVE.match(line) or line.lstrip().startswith('#'):
        return None
    depth, colon = 0, None
    for i, c in enumerate(line):
        if c in '({':
            depth += 1
        elif c in ')}':
            depth = max(0, depth - 1)
        elif depth == 0 and c == '=':
            return None
        elif depth == 0 and colon is not None and c in ';#':
            break
        elif depth == 0 and c == ':' and colon is None:
            if line[i + 1:i + 2] == '=' or line[i + 1:i + 3] == ':=':
                return None
            colon = i
    return None if colon is None else line[:colon]


def check(lines):
    findings, in_define = [], 0
    target, block, in_rule = '', None, False

    def close():
        if block and block['quiet_step'] and not block['say'] and 'clean' not in target:
            findings.append((block['quiet_step'], 'build step without a $(call SAY,...) line'))

    def check_statement(num, line):
        if SILENT_VAR.match(line):
            findings.append((num, 'value starts with @; use $(Q)'))
        elif VERBOSE_ASSIGN.match(line):
            findings.append((num, 'assigns VERBOSE, which belongs to CMake; use V or $(Q)'))
        elif COLOUR.search(line) and not TTY_CHECK.search(line):
            findings.append((num, 'colour escape codes outside a `[ -t 1 ]` check'))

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
            close()
            target, block = rule_target(line) or '', {'quiet_step': None, 'say': False}
            in_rule = True
            line = '\t' + inline.lstrip()
        elif in_define and re.match(r'[-+]*@', line):
            # A `define` body expanded into a recipe: `@...` silences it there.
            line = '\t' + line
        elif line.startswith('\t') and not in_rule and not in_define:
            # GNU make reads a tab-indented line as a recipe only after a rule;
            # elsewhere (e.g. an assignment inside ifeq) it is a makefile statement.
            check_statement(num, line)
            continue
        if not line.startswith('\t'):
            if line.strip() and not line.lstrip().startswith('#') and not DIRECTIVE.match(line):
                close()
                block = None
                found = rule_target(line)
                in_rule = found is not None
                if found is not None:
                    target = found
            check_statement(num, line)
            continue
        if block is None:
            block = {'quiet_step': None, 'say': False}
        m = RECIPE.match(line)
        prefix, cmd = m.group(1), m.group(2)
        if SAY_CALL.match(cmd):
            block['say'] = True
            continue
        silent = SILENT_RECIPE.match(line)
        if silent and not message_only(silent.group(1)):
            findings.append((num, 'silenced with a bare @; use $(Q)'))
        elif PROGRESS.match(cmd):
            findings.append((num, 'hand-written progress line; use $(call SAY,...)'))
        elif COLOUR.search(line) and not TTY_CHECK.search(line):
            findings.append((num, 'colour escape codes outside a `[ -t 1 ]` check'))
        elif is_build_step(cmd):
            if not prefix:
                findings.append((num, 'build step prints its command; silence it with $(Q) and add $(call SAY,...)'))
            elif block['quiet_step'] is None and not in_define:
                # A define body is a fragment; the recipe that expands it announces it.
                block['quiet_step'] = num
        elif is_housekeeping(cmd) and not prefix:
            findings.append((num, 'housekeeping prints its command; silence it with $(Q)'))
    close()
    return findings


# (makefile text, line numbers expected to be flagged)
FIXTURES = [
    ('x:\n\t@$(CC) -c a.c\n\t@echo "hello"\n\t@exit 1\n\t@# note; rm z\n', [2]),
    ('x:\n\t@echo hi; cc -c x.c\n\t@echo generated > out.txt\n\t@echo < in\n', [2, 3, 4]),
    ('x:\n\t@echo "a; b > c" >&2\n\t@echo ok 2>&1\n\t@echo escaped \\; semicolon\n', []),
    ('x:\n\t@echo $$(id)\n\t@echo "rev: $$(git rev-parse HEAD)"\n\t@echo "`id`"\n', [2, 3, 4]),
    ("x:\n\t@echo 'literal $$(not run) `nor this`'\n\t@echo \"it's \\\"q\\\" $(CC)\"\n", []),
    ('x:\n\t@echo continued \\\n\t  ; rm -rf y\n', [2]),
    ('define tpl\n\t+@$$(MAKE) -f x\nendef\n', [2]),
    ('FRAG = @$(CC) -c a.c\nVERBOSE := 0\noverride export VERBOSE = 1\n', [1, 2, 3]),
    ('x: ; @$(CC) -c a.c\n$(OBJS): %.o: %.c ; @$(CC) -c $<\ny: z ;@echo ok\nw: ;\n', [1, 2]),
    ('A := a; @b\nt: V = a ; @b\n$(error ERROR: x; @y)\nx:: ; @$(AR) rcs $@\n', [4]),
    ('x:\n\t@$(info preparing) cc -c a.c\n\t@$(info preparing)\n\t@$(warning a (b) c)\n', [2]),
    # build steps: silenced with $(Q) and announced with SAY, once per recipe
    ('a.o: a.c\n\t$(call SAY,CC,<=,$<)\n\t$(Q)$(CC) -c $< -o $@\n\t$(Q)$(call rename_nip_sections,$@)\n', []),
    ('a.o: a.c\n\t$(CC) -c $< -o $@\nb.o: b.c\n\t$(Q)$(CC) -c $< -o $@\n', [2, 4]),
    ('l.a: a.o\n\t$(Q)cd d && $(AR) x y.a\n\t$(Q)CFLAGS= ./configure\nk: ; $(Q)openssl genrsa -out k\n', [2, 4]),
    ('x:\n\tset -e; for d in a; do $(MAKE) -C $$d; done\n\t$(MAKE) -C y\n\tgit submodule update\n', []),
    ('clean:\n\t$(Q)ocamlbuild -clean\n\t$(Q)$(RM) a.o\n', []),
    ('x:\n\t$(MKDIR) $@\n\trm -f a.o\n\t$(Q)$(CP) a b\n\t$(Q)./check-lvi-mitigation-toolchain.sh $(CC)\n', [2, 3]),
    ('ifeq ($(A),1)\n\tBuild_Mode = HW\nendif\n', []),
    # progress lines, colour
    ('x:\n\t@echo "CC   <=  $<"\n\t@echo "$(CXX) <= $@"\n\techo "LINK =>  $@"\n\t@echo "RUN  =>  app [OK]"\n', [2, 3, 4]),
    ('GREEN := \\033[1;32m\nx:\n\t@printf "\\e[0m"\n', [1, 3]),
    ('x:\n\t$(Q)if [ -t 1 ]; then C=\'\\033[1;32m\'; else C=; fi; \\\n\tprintf "$$C done"\n', []),
    ('x:\n\t@echo "ERROR: a; b"; echo "hint" >&2; exit 1\n\t@echo a && exit 1 || true\n'
     '\t@echo a; rm -f b\n\t@echo a | tee log\n\t@exit 1; cc -c a.c\n', [4, 5, 6]),
    ('x:\n\t@echo ready; "touch" "artifact"\n\t@echo b; "$(MAKE)" "components"\n'
     '\t@"echo" "a; b"; \'exit\' 1\n\t@echo "ready"; echo "done; really" >&2\n', [2, 3]),
    ('x:\n\t@echo "rev: $(shell git rev-parse HEAD)"\n\t@$(info $(shell id))\n'
     "\t@echo '${shell id}'\n\t@echo shell is fine\n", [2, 3, 4]),
    ('sdk: VERBOSE :=\nx y: export VERBOSE = 1\n%.o: override VERBOSE ?=\nV_SDK := VERBOSE\n', [1, 2, 3]),
    ('define RUN\n@$(CC) -c a.c\n-@rm x\n@echo fine\nnot a recipe @here\nendef\n', [2, 3]),
    # GNU make skips spaces/tabs after the recipe tab before reading @, - or +
    ('a.o: a.c\n\t    @$(CC) -c a.c\nb.o: b.c\n\t \t$(CC) -c b.c\nc:\n\t  @echo ok\n', [2, 4]),
    # a quoted command word is still the command
    ('a.o: a.c\n\t"$(CC)" -c a.c\nb.o: b.c\n\t$(Q)"$(CC)" -c b.c\nc.a:\n\t$(Q)X="a b" \'$(AR)\' rcs $@\n', [2, 4, 6]),
    # outside a rule, a tab-indented line is a makefile statement, not a recipe
    ('ifeq ($(A),1)\n\tVERBOSE := 0\n\tFRAG = @$(CC) -c a.c\nendif\nx:\nifeq ($(A),1)\n\t$(CC) -c a.c\nendif\n', [2, 3, 7]),
    # a subshell's parentheses may touch the command words
    ('l:\n\t$(Q)test -f x || (cd b && CFLAGS="-g" ../autogen.sh)\nm:\n\t$(Q)(cd b && $(CC) -c a.c)\n', [2, 4]),
    ('define COMPILE\n\t$(Q)$(CC) -c a.c\nendef\ndefine LOUD\n\t$(CC) -c a.c\nendef\n'
     'x:\n\t$(call SAY,CC,<=,a.c)\n\t$(COMPILE)\n', [5]),
    ('x: CFLAGS += -g\n\tVERBOSE := 0\n\tFRAG = @$(CC) -c a.c\ny: z # c=d\n\t$(CC) -c a.c\n', [2, 3, 5]),
    # a shell comment runs nothing; `#` inside a word or quotes is no comment
    ('x:\n\t@# Example: cc -c a.c; cc -c b.c\n\t$(Q)echo ready # example; cc -c b.c\n\t@echo a # $$(id); rm x\n'
     '\t@echo a#b; rm x\n\t@echo "# x"; rm y\n', [5, 6]),
    # housekeeping anywhere in the line
    ('x:\n\tset -e; mkdir -p out\n\t$(Q)set -e; mkdir -p out\n\t$(MAKE) -C y && touch z\n', [2, 4]),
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
        print(f'{total} finding(s) against the build-output rules in verbose.mk.')
    return 1 if total else 0


if __name__ == '__main__':
    sys.exit(main())

#!/usr/bin/env python3
"""
Blackwood static checker for Luau sources.

Why this exists: the official Luau toolchain (luau-analyze / luau-lsp / selene)
is not always available (e.g. in sandboxed CI or cloud sessions). This script has
no dependencies beyond Python 3.8+ and catches the most common classes of errors
in hand-written Luau before the code ever reaches Roblox Studio:

  1. Syntax structure: unbalanced blocks (function/if/for/while/do/repeat ... end/until),
     unbalanced brackets, unterminated strings/comments, misplaced then/else/elseif.
  2. require() paths: resolves `script.Parent.X`, `game:GetService("S"):WaitForChild("X")`
     and local aliases against the Rojo project tree (default.project.json).
  3. Module members: `Alias.Member` / `Alias:Method` where Alias = require(<module>)
     must exist in the module's exported table (nested for table-literal configs).
  4. Remote names/directions: NetServer/NetClient usages must match Net/Remotes.luau.
  5. Identifier typos: lower-case identifiers used but never declared in the file.
  6. ModuleScripts must end with a top-level `return`.
  7. Localization: every key-like string literal ("hud.health") and every key built from
     data (doc.<id>.title, settings.category.<name>, ...) must exist in the German table;
     German and English must have the same keys and the same {placeholders}.
  8. Sound names passed to AudioController.Play / the "PlaySound" remote must have a slot
     in Config/Audio.Sounds.

It is NOT a type checker. Run luau-lsp / selene as well when they are available.

Usage: python3 tools/luau_check.py [--verbose]
Exit code 0 = no errors.
"""
from __future__ import annotations

import json
import os
import re
import sys
from dataclasses import dataclass, field

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

KEYWORDS = {
    "and", "break", "do", "else", "elseif", "end", "false", "for", "function", "if", "in",
    "local", "nil", "not", "or", "repeat", "return", "then", "true", "until", "while",
}

OPERATORS = [
    "...", "..=", "//=", "::", "->", "==", "~=", "<=", ">=", "..", "+=", "-=", "*=", "/=",
    "%=", "^=", "//", "+", "-", "*", "/", "%", "^", "#", "&", "|", "<", ">", "=", "(", ")",
    "{", "}", "[", "]", ";", ":", ",", ".", "?", "@",
]

# Tokens after which an `if` keyword starts an if-EXPRESSION rather than a statement.
EXPR_PREV_OPS = {
    "=", "(", ",", "{", "[", "..", "+", "-", "*", "/", "//", "%", "^", "==", "~=", "<", ">",
    "<=", ">=", "+=", "-=", "*=", "/=", "//=", "%=", "^=", "..=", "#",
}
EXPR_PREV_KEYWORDS = {"return", "and", "or", "not", "in", "until"}

LOWER_GLOBALS = {
    "game", "workspace", "script", "plugin", "shared", "task", "math", "string", "table", "os",
    "coroutine", "debug", "utf8", "bit32", "buffer", "vector", "print", "warn", "error", "assert",
    "pcall", "xpcall", "typeof", "type", "require", "tick", "time", "elapsedTime", "wait", "delay",
    "spawn", "select", "pairs", "ipairs", "next", "tostring", "tonumber", "setmetatable",
    "getmetatable", "rawget", "rawset", "rawequal", "rawlen", "unpack", "settings", "gcinfo",
    "newproxy", "self", "_G", "number", "boolean", "any", "unknown", "never", "thread",
    "userdata", "export", "continue", "nil",
}

# Capitalized globals the Roblox engine provides. Any other capitalized name that is used
# like a module (Name.member or Name:Method()) must be declared in the file, usually by a
# require; forgetting that require crashes the script at runtime.
UPPER_GLOBALS = {
    "Enum", "Instance", "Vector3", "Vector2", "Vector3int16", "Vector2int16", "CFrame",
    "Color3", "BrickColor", "UDim", "UDim2", "Rect", "Ray", "Region3", "Region3int16",
    "TweenInfo", "NumberRange", "NumberSequence", "NumberSequenceKeypoint", "ColorSequence",
    "ColorSequenceKeypoint", "RaycastParams", "OverlapParams", "PhysicalProperties", "Random",
    "DateTime", "Font", "Faces", "Axes", "PathWaypoint", "SharedTable", "Content",
    "CatalogSearchParams", "FloatCurveKey", "RotationCurveKey", "ValueCurveKey",
    "DockWidgetPluginGuiInfo", "SecurityCapabilities", "Path2DControlPoint",
}


@dataclass
class Tok:
    kind: str  # name, keyword, number, string, op, eof
    value: str
    line: int


@dataclass
class FileReport:
    path: str
    errors: list = field(default_factory=list)

    def err(self, line, msg):
        self.errors.append(f"{self.path}:{line}: {msg}")


# --------------------------------------------------------------------------- tokenizer

NAME_RE = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")
NUM_RE = re.compile(
    r"0[xX][0-9a-fA-F_]+|0[bB][01_]+|(?:\d[\d_]*(?:\.[\d_]*)?|\.\d[\d_]*)(?:[eE][+-]?\d+)?"
)


def long_bracket_level(src, i):
    """If src[i:] starts a long bracket '[' '='* '[', return its level, else -1."""
    if src[i] != "[":
        return -1
    j = i + 1
    while j < len(src) and src[j] == "=":
        j += 1
    if j < len(src) and src[j] == "[":
        return j - i - 1
    return -1


def tokenize(src: str, rep: FileReport):
    toks = []
    i, line, n = 0, 1, len(src)
    while i < n:
        c = src[i]
        if c == "\n":
            line += 1
            i += 1
            continue
        if c in " \t\r\f\v":
            i += 1
            continue
        if src.startswith("--", i):
            lvl = long_bracket_level(src, i + 2) if i + 2 < n else -1
            if lvl >= 0:
                close = "]" + "=" * lvl + "]"
                end = src.find(close, i)
                if end < 0:
                    rep.err(line, "unterminated long comment")
                    return toks
                line += src.count("\n", i, end)
                i = end + len(close)
            else:
                end = src.find("\n", i)
                i = n if end < 0 else end
            continue
        if c in "\"'":
            start_line = line
            j = i + 1
            while True:
                if j >= n:
                    rep.err(start_line, "unterminated string")
                    return toks
                ch = src[j]
                if ch == "\\":
                    if j + 1 < n and src[j + 1] == "\n":
                        line += 1
                    if j + 1 < n and src[j + 1] == "z":
                        j += 2
                        while j < n and src[j] in " \t\r\n":
                            if src[j] == "\n":
                                line += 1
                            j += 1
                        continue
                    j += 2
                    continue
                if ch == "\n":
                    rep.err(start_line, "unterminated string (newline in string literal)")
                    line += 1
                    j += 1
                    break
                if ch == c:
                    j += 1
                    break
                j += 1
            toks.append(Tok("string", src[i + 1:j - 1], start_line))
            i = j
            continue
        if c == "`":
            start_line = line
            j = i + 1
            depth = 0
            while True:
                if j >= n:
                    rep.err(start_line, "unterminated interpolated string")
                    return toks
                ch = src[j]
                if ch == "\n":
                    line += 1
                if depth == 0:
                    if ch == "\\":
                        j += 2
                        continue
                    if ch == "`":
                        j += 1
                        break
                    if ch == "{":
                        depth = 1
                else:
                    if ch in "\"'":
                        k = j + 1
                        while k < n and src[k] != ch:
                            k += 2 if src[k] == "\\" else 1
                        j = k
                    elif ch == "{":
                        depth += 1
                    elif ch == "}":
                        depth -= 1
                j += 1
            toks.append(Tok("string", src[i + 1:j - 1], start_line))
            i = j
            continue
        if c == "[":
            lvl = long_bracket_level(src, i)
            if lvl >= 0:
                close = "]" + "=" * lvl + "]"
                end = src.find(close, i)
                if end < 0:
                    rep.err(line, "unterminated long string")
                    return toks
                body = src[i + lvl + 2:end]
                toks.append(Tok("string", body, line))
                line += src.count("\n", i, end)
                i = end + len(close)
                continue
        if c.isdigit() or (c == "." and i + 1 < n and src[i + 1].isdigit()):
            m = NUM_RE.match(src, i)
            if m and m.end() > i:
                toks.append(Tok("number", m.group(0), line))
                i = m.end()
                continue
        m = NAME_RE.match(src, i)
        if m:
            v = m.group(0)
            toks.append(Tok("keyword" if v in KEYWORDS else "name", v, line))
            i = m.end()
            continue
        for op in OPERATORS:
            if src.startswith(op, i):
                toks.append(Tok("op", op, line))
                i += len(op)
                break
        else:
            rep.err(line, f"unexpected character {c!r}")
            i += 1
    toks.append(Tok("eof", "", line))
    return toks


# --------------------------------------------------------------------------- structure

OPENERS = {"(": ")", "[": "]", "{": "}"}
CLOSERS = {v: k for k, v in OPENERS.items()}


def check_structure(toks, rep: FileReport, is_module: bool):
    stack = []  # entries: (kind, line)
    prev = None
    expr_after_else = False
    last_top_return = None
    for idx, t in enumerate(toks):
        if t.kind == "eof":
            break
        v = t.value
        top = stack[-1][0] if stack else None
        if t.kind == "keyword":
            if v == "if":
                is_expr = False
                if prev is not None:
                    if prev.kind == "op" and prev.value in EXPR_PREV_OPS:
                        is_expr = True
                    elif prev.kind == "keyword" and prev.value in EXPR_PREV_KEYWORDS:
                        is_expr = True
                    elif prev.kind == "keyword" and prev.value == "then" and top == "ifexpr":
                        is_expr = True
                    elif prev.kind == "keyword" and prev.value == "else" and expr_after_else:
                        is_expr = True
                stack.append(("ifexpr" if is_expr else "if", t.line))
            elif v == "then":
                if top not in ("if", "ifexpr"):
                    rep.err(t.line, f"'then' without matching 'if' (inside {top})")
            elif v == "elseif":
                if top not in ("if", "ifexpr"):
                    rep.err(t.line, f"'elseif' without matching 'if' (inside {top})")
            elif v == "else":
                if top == "ifexpr":
                    stack.pop()
                elif top != "if":
                    rep.err(t.line, f"'else' without matching 'if' (inside {top})")
            elif v in ("for", "while"):
                stack.append(("loophead", t.line))
            elif v == "do":
                if top == "loophead":
                    stack[-1] = ("loop", stack[-1][1])
                else:
                    stack.append(("do", t.line))
            elif v == "function":
                stack.append(("function", t.line))
            elif v == "repeat":
                stack.append(("repeat", t.line))
            elif v == "until":
                if top != "repeat":
                    rep.err(t.line, f"'until' without matching 'repeat' (inside {top})")
                else:
                    stack.pop()
            elif v == "end":
                if top in ("if", "loop", "do", "function"):
                    stack.pop()
                else:
                    rep.err(t.line, f"unexpected 'end' (inside {top})")
                    if stack:
                        stack.pop()
            elif v == "return" and not stack:
                last_top_return = t.line
        elif t.kind == "op":
            if (v == "(" and prev is not None and prev.line < t.line
                    and (prev.kind in ("name", "string", "number")
                         or (prev.kind == "op" and prev.value in (")", "]", "}")))):
                rep.err(t.line, "ambiguous syntax: line starts with '(' after an expression "
                                "(parsed as a call); assign to a local first")
            if v in OPENERS:
                stack.append((v, t.line))
            elif v in CLOSERS:
                if top == CLOSERS[v]:
                    stack.pop()
                else:
                    # unwind if-expressions closed implicitly (cannot happen in valid code)
                    rep.err(t.line, f"unexpected '{v}' (inside {top} opened at line "
                                    f"{stack[-1][1] if stack else '?'})")
                    if stack:
                        stack.pop()
        expr_after_else = t.kind == "keyword" and v == "else" and top == "ifexpr"
        prev = t
    for kind, line in stack:
        rep.err(line, f"unclosed '{kind}'")
    if is_module and last_top_return is None:
        rep.err(toks[-1].line, "ModuleScript has no top-level return")


# --------------------------------------------------------------------------- rojo tree

@dataclass
class Node:
    name: str
    cls: str
    file: str | None = None
    children: dict = field(default_factory=dict)


def script_class_for(fname):
    if fname.endswith(".server.luau") or fname.endswith(".server.lua"):
        return "Script"
    if fname.endswith(".client.luau") or fname.endswith(".client.lua"):
        return "LocalScript"
    return "ModuleScript"


def strip_ext(fname):
    for suf in (".server.luau", ".client.luau", ".server.lua", ".client.lua", ".luau", ".lua"):
        if fname.endswith(suf):
            return fname[: -len(suf)]
    return None


PROJECT_ERRORS = []


def build_from_path(name, path, node_cls_override=None):
    full = os.path.join(ROOT, path)
    if not os.path.exists(full):
        PROJECT_ERRORS.append(f"default.project.json: $path '{path}' does not exist")
        return Node(name, node_cls_override or "Folder")
    if os.path.isfile(full):
        return Node(name, script_class_for(full), file=full)
    node = Node(name, node_cls_override or "Folder")
    for entry in sorted(os.listdir(full)):
        efull = os.path.join(full, entry)
        if os.path.isdir(efull):
            node.children[entry] = build_from_path(entry, os.path.join(path, entry))
            continue
        base = strip_ext(entry)
        if base is None:
            continue
        if base == "init":
            node.cls = script_class_for(entry)
            node.file = efull
            continue
        node.children[base] = Node(base, script_class_for(entry), file=efull)
    return node


def build_project_node(name, spec):
    cls = spec.get("$className", "Folder")
    if "$path" in spec:
        node = build_from_path(name, spec["$path"], spec.get("$className"))
    else:
        node = Node(name, cls)
    for key, child in spec.items():
        if key.startswith("$"):
            continue
        node.children[key] = build_project_node(key, child)
    return node


def index_files(node, path, out):
    if node.file:
        out[os.path.normpath(node.file)] = (tuple(path), node)
    for cname, child in node.children.items():
        index_files(child, path + [cname], out)


def lookup(root, path):
    node = root
    for part in path:
        if part not in node.children:
            return None
        node = node.children[part]
    return node


# --------------------------------------------------------------------------- path exprs

def eval_path_expr(toks, i, end, aliases, file_path):
    """Evaluate tokens[i:end] as an instance path. Returns tuple path or None (unknown)."""
    if i >= end:
        return None
    t = toks[i]
    if t.kind != "name":
        return None
    if t.value == "script":
        path = list(file_path)
    elif t.value == "game":
        path = []
    elif t.value in aliases and aliases[t.value] is not None:
        path = list(aliases[t.value])
    else:
        return None
    i += 1
    while i < end:
        t = toks[i]
        if t.kind == "op" and t.value == "." and i + 1 < end and toks[i + 1].kind == "name":
            nm = toks[i + 1].value
            if nm == "Parent":
                if not path:
                    return None
                path.pop()
            else:
                path.append(nm)
            i += 2
            continue
        if (t.kind == "op" and t.value == ":" and i + 3 < end + 1 and toks[i + 1].kind == "name"
                and toks[i + 2].value == "("):
            method = toks[i + 1].value
            if method not in ("WaitForChild", "FindFirstChild", "GetService"):
                return None
            if i + 3 >= end or toks[i + 3].kind != "string":
                return None
            arg = toks[i + 3].value
            j = i + 4
            if j < end and toks[j].value == ",":
                j += 2  # timeout / recursive flag
            if j >= end or toks[j].value != ")":
                return None
            path.append(arg)
            i = j + 1
            continue
        return None
    return tuple(path)


def find_close(toks, i):
    """toks[i] is an opener; return index of its matching closer."""
    depth = 0
    for j in range(i, len(toks)):
        v = toks[j].value
        if toks[j].kind == "op" and v in OPENERS:
            depth += 1
        elif toks[j].kind == "op" and v in CLOSERS:
            depth -= 1
            if depth == 0:
                return j
    return len(toks) - 1


# --------------------------------------------------------------------------- exports

def is_if_expression(toks, i, stack, expr_after_else):
    prev = toks[i - 1] if i > 0 else None
    top = stack[-1] if stack else None
    if prev is None:
        return False
    if prev.kind == "op" and prev.value in EXPR_PREV_OPS:
        return True
    if prev.kind == "keyword" and prev.value in EXPR_PREV_KEYWORDS:
        return True
    if prev.kind == "keyword" and prev.value == "then" and top == "ifexpr":
        return True
    return prev.kind == "keyword" and prev.value == "else" and expr_after_else


def block_end(toks, start):
    """toks[start] is a block opener keyword (e.g. 'function'); return index of its closing 'end'."""
    stack = []
    expr_after_else = False
    for j in range(start, len(toks)):
        t = toks[j]
        v = t.value
        top = stack[-1] if stack else None
        if t.kind == "keyword":
            if v == "if":
                stack.append("ifexpr" if is_if_expression(toks, j, stack, expr_after_else) else "if")
            elif v == "else" and top == "ifexpr":
                stack.pop()
            elif v in ("for", "while"):
                stack.append("loophead")
            elif v == "do":
                if top == "loophead":
                    stack[-1] = "loop"
                else:
                    stack.append("do")
            elif v in ("function", "repeat"):
                stack.append(v)
            elif v == "until" and top == "repeat":
                stack.pop()
                if not stack:
                    return j
            elif v == "end" and stack:
                stack.pop()
                if not stack:
                    return j
        expr_after_else = t.kind == "keyword" and v == "else" and top == "ifexpr"
    return len(toks) - 1


def table_keys(toks, open_idx):
    """Parse a table constructor starting at toks[open_idx] == '{'. Returns dict key -> subtree|None
    and dict key -> (start, end) token ranges of values."""
    close = find_close(toks, open_idx)
    keys, ranges = {}, {}
    pure = True
    i = open_idx + 1
    while i < close:
        t = toks[i]
        if (t.kind == "name" and toks[i + 1].value == "=" and toks[i - 1].value in ("{", ",", ";")):
            key = t.value
            vstart = i + 2
            # find end of value: next ',' or ';' at depth 0
            j = vstart
            while j < close:
                tv = toks[j]
                if tv.kind == "op" and tv.value in OPENERS:
                    j = find_close(toks, j) + 1
                    continue
                if tv.kind == "keyword" and tv.value == "function":
                    j = block_end(toks, j) + 1
                    continue
                if tv.kind == "op" and tv.value in (",", ";"):
                    break
                j += 1
            ranges[key] = (vstart, j)
            if toks[vstart].value == "{" and find_close(toks, vstart) == j - 1:
                sub, _, sub_pure = table_keys(toks, vstart)
                # Only treat nested tables as closed key sets when they are plain records.
                keys[key] = sub if (sub_pure and sub) else None
            else:
                keys[key] = None
            i = j + 1
            continue
        if t.kind == "op" and t.value in (",", ";"):
            i += 1
            continue
        # positional entry or [expr] = value -> not a plain record
        pure = False
        if t.kind == "op" and t.value in OPENERS:
            i = find_close(toks, i) + 1
            continue
        i += 1
    return keys, ranges, pure


def module_exports(toks):
    """Return exported key tree for a module, or None if unknown/dynamic."""
    tree = _module_exports(toks)
    if tree is None:
        return None
    # exported types are referenced as Module.TypeName in annotations
    for i, t in enumerate(toks[:-2]):
        if t.kind == "name" and t.value == "export" and toks[i + 1].value == "type":
            tree.setdefault(toks[i + 2].value, None)
    return tree if tree else None


def _module_exports(toks):
    # Find final top-level return.
    k = len(toks) - 2  # skip eof
    if k < 1:
        return None
    # `return NAME` at end
    if toks[k].kind == "name" and toks[k - 1].value == "return":
        ret = toks[k].value
        exports = {}
        for i, t in enumerate(toks[:-1]):
            if t.kind == "name" and t.value == ret and (i == 0 or toks[i - 1].value not in (".", ":")):
                nxt = toks[i + 1]
                if nxt.value == "[":
                    return None  # dynamic keys -> cannot check
                if nxt.value in (".", ":") and toks[i + 2].kind == "name":
                    fld = toks[i + 2].value
                    after = toks[i + 3].value
                    if toks[i - 1].value == "function":
                        exports.setdefault(fld, None)
                    elif after == "=":
                        sub = None
                        if toks[i + 4].value == "{":
                            k2, _, pure2 = table_keys(toks, i + 4)
                            sub = k2 if (pure2 and k2) else None
                        if fld in exports and exports[fld] != sub:
                            exports[fld] = None  # assigned more than once -> do not check deeper
                        else:
                            exports[fld] = sub
                # local NAME = { ... }
                if nxt.value == "=" and toks[i - 1].value == "local" and toks[i + 2].value == "{":
                    keys = table_keys(toks, i + 2)[0]
                    exports.update(keys)
                if nxt.value == "=" and toks[i + 2].value == "setmetatable":
                    if toks[i + 3].value == "(" and toks[i + 4].value == "{":
                        keys = table_keys(toks, i + 4)[0]
                        exports.update(keys)
        return exports
    # `return { ... }` at end
    if toks[k].value == "}":
        # find matching open
        depth = 0
        for j in range(k, -1, -1):
            v = toks[j].value
            if toks[j].kind == "op" and v in CLOSERS:
                depth += 1
            elif toks[j].kind == "op" and v in OPENERS:
                depth -= 1
                if depth == 0:
                    if toks[j - 1].value == "return":
                        return table_keys(toks, j)[0]
                    return None
    return None


# --------------------------------------------------------------------------- identifiers

def collect_declared(toks):
    declared = set()
    n = len(toks)
    for i, t in enumerate(toks):
        if t.kind != "keyword":
            continue
        if t.value == "local":
            if toks[i + 1].value == "function":
                declared.add(toks[i + 2].value)
                continue
            line = t.line
            j = i + 1
            expect_name = True
            depth = 0
            while j < n and toks[j].line == line:
                tv = toks[j]
                if tv.value in ("(", "{", "[") and tv.kind == "op":
                    depth += 1
                elif tv.value in (")", "}", "]") and tv.kind == "op":
                    depth -= 1
                if depth == 0 and tv.value == "=" and tv.kind == "op":
                    break
                if depth == 0 and tv.kind == "name" and expect_name:
                    declared.add(tv.value)
                    expect_name = False
                if depth == 0 and tv.value == ",":
                    expect_name = True
                j += 1
        elif t.value == "function":
            if toks[i + 1].kind == "name" and toks[i + 2].value not in (".", ":"):
                declared.add(toks[i + 1].value)
            j = i + 1
            while j < n and toks[j].value != "(":
                j += 1
            close = find_close(toks, j)
            for k in range(j + 1, close):
                if toks[k].kind == "name" and toks[k - 1].value in ("(", ",") and _depth_ok(toks, j, k):
                    declared.add(toks[k].value)
        elif t.value == "for":
            j = i + 1
            while j < n and toks[j].value not in ("in", "=", "do"):
                if toks[j].kind == "name" and toks[j - 1].value in ("for", ","):
                    declared.add(toks[j].value)
                j += 1
    return declared


def _depth_ok(toks, open_idx, k):
    depth = 0
    for x in range(open_idx, k):
        v = toks[x].value
        if toks[x].kind == "op" and v in OPENERS:
            depth += 1
        elif toks[x].kind == "op" and v in CLOSERS:
            depth -= 1
    return depth == 1


def check_module_name(toks, i, declared, rep: FileReport):
    """A capitalized name used as Name.member or Name:Method(...) must be declared."""
    name = toks[i].value
    if name in declared or name in UPPER_GLOBALS:
        return
    prev = toks[i - 1] if i > 0 else None
    if prev is not None and prev.kind == "op" and prev.value in (".", ":", "::", "->", "?"):
        return  # a field or a type annotation, not a variable
    if prev is not None and prev.kind == "keyword" and prev.value in ("type", "function"):
        return
    nxt = toks[i + 1]
    if nxt.kind != "op":
        return
    if nxt.value == ".":
        if toks[i + 2].kind != "name":
            return
    elif nxt.value == ":":
        # Name:Method(...) is a call; "Name: Type" (a table type field) is not
        after = toks[i + 3] if i + 3 < len(toks) else None
        if toks[i + 2].kind != "name" or after is None:
            return
        if not (after.value in ("(", "{") or after.kind == "string"):
            return
    else:
        return
    rep.err(toks[i].line, f"'{name}' is used like a module but never declared in this file (missing require?)")


# Modules the bootstrap scripts (Main.server.luau / Main.client.luau) run Init() and Start()
# on, without arguments.
LIFECYCLE_MODULES = ("src/server/Services/", "src/client/Controllers/", "src/server/Net/NetServer.luau")


def check_lifecycle(toks, rep: FileReport):
    """Init/Start of a bootstrapped module are called without arguments, so an API function
    with that name and parameters (e.g. QuestService.Start(questId)) is a name clash."""
    path = rep.path.replace(os.sep, "/")
    if not path.startswith(LIFECYCLE_MODULES):
        return
    for i in range(len(toks) - 5):
        t = toks[i]
        if t.kind != "keyword" or t.value != "function":
            continue
        if toks[i + 2].value != "." or toks[i + 3].value not in ("Init", "Start"):
            continue
        if toks[i + 4].value == "(" and toks[i + 5].value != ")":
            rep.err(t.line, f"{toks[i + 1].value}.{toks[i + 3].value} takes parameters, but the bootstrap "
                            f"calls it without arguments; give the API function another name")


def check_identifiers(toks, rep: FileReport):
    declared = collect_declared(toks)
    brace_stack = []
    for i, t in enumerate(toks):
        if t.kind == "op" and t.value in OPENERS:
            brace_stack.append(t.value)
        elif t.kind == "op" and t.value in CLOSERS and brace_stack:
            brace_stack.pop()
        if t.kind != "name":
            continue
        name = t.value
        if not name[0].islower() and name[0] != "_":
            check_module_name(toks, i, declared, rep)
            continue
        if name in declared or name in LOWER_GLOBALS:
            continue
        prev = toks[i - 1] if i > 0 else None
        nxt = toks[i + 1]
        if prev is not None and prev.value in (".", ":", "::", "->", "?") and prev.kind == "op":
            continue
        if nxt.value == ":" or nxt.value == "?":
            continue
        if nxt.value == "=" and brace_stack and brace_stack[-1] == "{":
            continue
        if prev is not None and prev.kind == "name" and prev.value in ("type",):
            continue
        rep.err(t.line, f"identifier '{name}' is used but never declared in this file")


# --------------------------------------------------------------------------- main

# --------------------------------------------------------------------------- localization

KEY_RE = re.compile(r"^[a-z_][A-Za-z0-9_]*\.[A-Za-z0-9_.]+$")
PLACEHOLDER_RE = re.compile(r"\{([A-Za-z0-9_]+)\}")
LOCALIZATION_DIR = os.path.normpath(os.path.join(ROOT, "src/shared/Localization"))


def string_table(toks, rep: FileReport):
    """Flat `return { ["key"] = "a" .. "b", ... }` -> {key: (text, line)}."""
    out = {}
    n = len(toks)
    for i in range(n - 4):
        if toks[i].value == "[" and toks[i].kind == "op" and toks[i + 1].kind == "string" \
                and toks[i + 2].value == "]" and toks[i + 3].value == "=":
            key = toks[i + 1].value
            parts = []
            j = i + 4
            while j < n and toks[j].kind == "string":
                parts.append(toks[j].value)
                if toks[j + 1].value == "..":
                    j += 2
                else:
                    break
            if not parts:
                rep.err(toks[i].line, f"localization value for '{key}' is not a plain string")
            if key in out:
                rep.err(toks[i].line, f"duplicate localization key '{key}'")
            out[key] = ("".join(parts), toks[i].line)
    return out


def read_source(rel):
    path = os.path.join(ROOT, rel)
    if not os.path.exists(path):
        return ""
    with open(path, encoding="utf-8") as fh:
        return fh.read()


def derived_keys():
    """Keys the code builds at runtime from data ("doc." .. id .. ".title", ...)."""
    keys = {}

    def need(key, origin):
        keys.setdefault(key, origin)

    docs = read_source("src/shared/Data/Documents.luau")
    for doc_id in re.findall(r"^\t([a-z_][a-z0-9_]*) = \{", docs, re.M):
        need(f"doc.{doc_id}.title", "Data/Documents.luau")
        need(f"doc.{doc_id}.body", "Data/Documents.luau")
    settings = read_source("src/shared/Config/Settings.luau")
    m = re.search(r"Categories = \{([^}]*)\}", settings)
    for name in re.findall(r'"([A-Za-z]+)"', m.group(1) if m else ""):
        need(f"settings.category.{name.lower()}", "Config/Settings.luau")
    pause = read_source("src/client/UI/PauseMenu.luau")
    m = re.search(r"local TABS = \{([^}]*)\}", pause)
    for name in re.findall(r'"([A-Za-z]+)"', m.group(1) if m else ""):
        need(f"pause.tab.{name.lower()}", "UI/PauseMenu.luau")
    loading = read_source("src/first/LoadingScreen.client.luau")
    m = re.search(r"local TIP_COUNT = (\d+)", loading)
    for index in range(1, int(m.group(1)) + 1 if m else 1):
        need(f"loading.tip.{index}", "LoadingScreen.client.luau")
    tutorial = read_source("src/client/Controllers/TutorialController.luau")
    m = re.search(r"local HINT_ACTIONS = \{(.*?)\n\}", tutorial, re.S)
    for hint_id in re.findall(r"^\t([a-z_]+) =", m.group(1) if m else "", re.M):
        need(f"hint.{hint_id}", "TutorialController.luau")
    for device in ("keyboard", "gamepad", "touch"):
        need(f"hint.move.{device}", "TutorialController.luau")
    for root, _, files in os.walk(os.path.join(ROOT, "src")):
        for fname in files:
            if fname.endswith(".luau"):
                src = read_source(os.path.join(root, fname))
                for item_id in re.findall(r'Interactive\.StoryItem\([^,]+,\s*"([a-z_0-9]+)"', src):
                    need(f"item.{item_id}", fname)
    # Phase 6: every item has a name and a description; inventory categories have headings
    items = read_source("src/shared/Data/Items.luau")
    for item_id in re.findall(r"^\t([a-z_][a-z0-9_]*) = \{", items, re.M):
        need(f"item.{item_id}", "Data/Items.luau")
        need(f"item.{item_id}.desc", "Data/Items.luau")
    inventory = read_source("src/shared/Config/Inventory.luau")
    m = re.search(r"CategoryOrder = \{([^}]*)\}", inventory)
    for name in re.findall(r'"([A-Za-z]+)"', m.group(1) if m else ""):
        need(f"inv.category.{name.lower()}", "Config/Inventory.luau")
    return keys


def check_localization(parsed, reports):
    tables = {}
    for lang in ("de", "en"):
        path = os.path.join(LOCALIZATION_DIR, lang + ".luau")
        entry = parsed.get(path)
        if entry is None:
            PROJECT_ERRORS.append(f"src/shared/Localization/{lang}.luau: missing language table")
            return
        tables[lang] = (string_table(entry[0], entry[3]), entry[3])
    de, de_rep = tables["de"]
    en, en_rep = tables["en"]

    for key, (text, line) in de.items():
        if not KEY_RE.match(key):
            de_rep.err(line, f"'{key}' is not a valid localization key (lower-case dotted)")
        if key not in en:
            de_rep.err(line, f"key '{key}' is missing in en.luau")
        elif set(PLACEHOLDER_RE.findall(text)) != set(PLACEHOLDER_RE.findall(en[key][0])):
            en_rep.err(en[key][1], f"placeholders of '{key}' differ from de.luau")
    for key, (_, line) in en.items():
        if key not in de:
            en_rep.err(line, f"key '{key}' does not exist in de.luau (German is the primary table)")

    used = set()
    for fpath, (toks, _, _, rep) in parsed.items():
        if os.path.normpath(os.path.dirname(fpath)) == LOCALIZATION_DIR:
            continue
        for t in toks:
            if t.kind == "string" and KEY_RE.match(t.value) and not t.value.endswith("."):
                used.add(t.value)
                if t.value not in de:
                    rep.err(t.line, f"localization key '{t.value}' does not exist in de.luau")
    for key, origin in derived_keys().items():
        used.add(key)
        if key not in de:
            PROJECT_ERRORS.append(f"{origin}: derived localization key '{key}' does not exist in de.luau")
    optional = re.compile(r"^doc\.[a-z0-9_]+\.subtitle$")
    unused = sorted(k for k in de if k not in used and not optional.match(k))
    for key in unused:
        print(f"note: localization key '{key}' is never referenced")


def check_sounds(parsed):
    audio = read_source("src/shared/Config/Audio.luau")
    m = re.search(r"\n\tSounds = \{(.*?)\n\t\}", audio, re.S)
    slots = set(re.findall(r"^\t\t([A-Za-z0-9_]+) = \{", m.group(1) if m else "", re.M))
    if not slots:
        PROJECT_ERRORS.append("src/shared/Config/Audio.luau: could not read the Sounds table")
        return
    for fpath, (toks, _, _, rep) in parsed.items():
        for i, t in enumerate(toks[:-5]):
            name = None
            if t.value == "AudioController" and toks[i + 1].value == "." and toks[i + 2].value == "Play" \
                    and toks[i + 3].value == "(" and toks[i + 4].kind == "string":
                name = toks[i + 4].value
            elif t.kind == "string" and t.value == "PlaySound" and toks[i + 1].value == "," \
                    and toks[i + 2].kind == "string":
                name = toks[i + 2].value
            if name is not None and name not in slots:
                rep.err(t.line, f"sound '{name}' has no slot in Config/Audio.Sounds")


def main():
    verbose = "--verbose" in sys.argv
    with open(os.path.join(ROOT, "default.project.json"), encoding="utf-8") as fh:
        project = json.load(fh)
    root = build_project_node("game", project["tree"])
    file_index = {}
    index_files(root, [], file_index)

    reports = []
    parsed = {}
    for fpath, (ipath, node) in sorted(file_index.items()):
        rep = FileReport(os.path.relpath(fpath, ROOT))
        with open(fpath, encoding="utf-8") as fh:
            src = fh.read()
        toks = tokenize(src, rep)
        if not toks or toks[-1].kind != "eof":
            reports.append(rep)
            continue
        check_structure(toks, rep, node.cls == "ModuleScript")
        check_identifiers(toks, rep)
        check_lifecycle(toks, rep)
        parsed[fpath] = (toks, ipath, node, rep)
        reports.append(rep)

    exports_by_file = {f: module_exports(p[0]) for f, p in parsed.items() if p[2].cls == "ModuleScript"}

    # remotes
    remotes_file = os.path.normpath(os.path.join(ROOT, "src/shared/Net/Remotes.luau"))
    remote_dirs = {}
    if remotes_file in parsed:
        rtoks = parsed[remotes_file][0]
        for i in range(len(rtoks) - 1, -1, -1):
            if rtoks[i].value == "return" and rtoks[i + 1].value == "{":
                keys, ranges, _ = table_keys(rtoks, i + 1)
                for key, (s, e) in ranges.items():
                    direction = None
                    for x in range(s, e):
                        if rtoks[x].value == "Direction" and rtoks[x + 1].value == "=":
                            direction = rtoks[x + 2].value
                    remote_dirs[key] = direction
                break

    for fpath, (toks, ipath, node, rep) in parsed.items():
        aliases = {}
        module_alias = {}
        n = len(toks)
        for i, t in enumerate(toks):
            # local NAME = <path expr> | require(<path expr>)
            if t.value == "local" and t.kind == "keyword" and toks[i + 1].kind == "name" \
                    and toks[i + 2].value == "=":
                name = toks[i + 1].value
                j = i + 3
                line = toks[j].line
                end = j
                while end < n and toks[end].line == line and toks[end].kind != "eof":
                    end += 1
                if toks[j].value == "require" and toks[j + 1].value == "(":
                    close = find_close(toks, j + 1)
                    p = eval_path_expr(toks, j + 2, close, aliases, ipath)
                    if p is not None:
                        target = lookup(root, p)
                        if target is not None and target.file:
                            module_alias[name] = os.path.normpath(target.file)
                else:
                    aliases[name] = eval_path_expr(toks, j, end, aliases, ipath)
            if t.kind == "name" and t.value == "require" and toks[i + 1].value == "(":
                close = find_close(toks, i + 1)
                p = eval_path_expr(toks, i + 2, close, aliases, ipath)
                if p is None:
                    if verbose:
                        print(f"note: {rep.path}:{t.line}: unresolved require (dynamic)")
                    continue
                target = lookup(root, p)
                if target is None:
                    rep.err(t.line, "require target not found in Rojo tree: " + ".".join(p))
                elif target.cls != "ModuleScript":
                    rep.err(t.line, f"require target is a {target.cls}, not a ModuleScript: "
                                    + ".".join(p))
            # remotes
            if t.kind == "name" and t.value in ("NetServer", "NetClient") and toks[i + 1].value in (".", ":") \
                    and toks[i + 3].value == "(" and toks[i + 4].kind == "string":
                method = toks[i + 2].value
                rname = toks[i + 4].value
                if rname not in remote_dirs:
                    rep.err(t.line, f"unknown remote '{rname}'")
                else:
                    d = remote_dirs[rname]
                    to_server_use = (t.value == "NetServer" and method == "On") or \
                                    (t.value == "NetClient" and method == "Fire")
                    to_client_use = (t.value == "NetServer" and method.startswith("Fire")) or \
                                    (t.value == "NetClient" and method == "On")
                    if to_server_use and d != "ToServer":
                        rep.err(t.line, f"remote '{rname}' is {d} but used as ToServer")
                    if to_client_use and d != "ToClient":
                        rep.err(t.line, f"remote '{rname}' is {d} but used as ToClient")

        # module member references
        for i, t in enumerate(toks):
            if t.kind != "name" or t.value not in module_alias:
                continue
            if i > 0 and toks[i - 1].value in (".", ":") and toks[i - 1].kind == "op":
                continue
            if toks[i - 1].value == "local":
                continue
            tree = exports_by_file.get(module_alias[t.value])
            j = i
            chain = [t.value]
            while tree is not None and toks[j + 1].value in (".", ":") and toks[j + 2].kind == "name":
                key = toks[j + 2].value
                chain.append(key)
                if key not in tree:
                    rep.err(toks[j + 2].line, f"'{'.'.join(chain)}' does not exist in module "
                                              f"{os.path.relpath(module_alias[t.value], ROOT)}")
                    break
                tree = tree[key]
                if toks[j + 1].value == ":":
                    break
                j += 2

    check_localization(parsed, reports)
    check_sounds(parsed)

    total = 0
    for e in PROJECT_ERRORS:
        print(e)
        total += 1
    for rep in reports:
        for e in rep.errors:
            print(e)
            total += 1
    print(f"\nChecked {len(parsed)} Luau files: {total} error(s).")
    return 1 if total else 0


if __name__ == "__main__":
    sys.exit(main())

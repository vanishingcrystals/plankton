#!/usr/bin/env python3
# mkhelp.py - builds docs/plankton.hlp
#
#   python3 tools/mkhelp.py KBDOCS OUT
#
# KBDOCS is the docs folder of kbc (MANUAL.md, COMMANDS.md, RUNTIME.md and
# keywords.ini).  The Plankton and Zelle pages come from docs/src/*.txt,
# which are already in the help format.
#
# Help format, one topic after another:
#   @topic ID
#   @title Title
#   @keys WORD|WORD          words F1 finds this topic by
#   text...                  {label|ID} is a link, `x` is code,
#                            # starts a heading, a tab starts program text

import os
import re
import sys

WIDTH = 70

here = os.path.dirname(os.path.abspath(__file__))
src_dir = os.path.join(here, "..", "docs", "src")


def vis_len(s):
    """Length on screen: links show their label, backticks don't show."""
    s = re.sub(r"\{([^|{}]*)\|[^{}]*\}", r"\1", s)
    return len(s.replace("`", ""))


def wrap(text, width, first="", rest=""):
    words = text.split()
    lines, cur = [], first
    cur_has = False
    for w in words:
        if cur_has and vis_len(cur) + 1 + vis_len(w) > width:
            lines.append(cur)
            cur, cur_has = rest + w, True
        else:
            cur = cur + (" " if cur_has else "") + w
            cur_has = True
    if cur_has:
        lines.append(cur)
    return lines


def inline(s, links):
    s = s.replace("**", "")
    s = re.sub(r"(?<![\w*])\*([^*\s][^*]*)\*(?![\w*])", r"\1", s)
    s = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", s)
    for name, target in links:
        s = s.replace(name, "{%s|%s}" % (name, target))
    return s


def table(rows):
    rows = [[c.strip().replace("`", "").replace("**", "") for c in r] for r in rows]
    n = max(len(r) for r in rows)
    rows = [r + [""] * (n - len(r)) for r in rows]
    widths = [max(len(r[i]) for r in rows) for i in range(n)]
    out = []
    if sum(widths) + 2 * (n - 1) + 2 <= WIDTH:
        for k, r in enumerate(rows):
            out.append("  " + "  ".join(r[i].ljust(widths[i]) for i in range(n)).rstrip())
            if k == 0:
                out.append("  " + "  ".join("-" * widths[i] for i in range(n)))
        return out
    # too wide for the window: each row as a little paragraph
    head = rows[0]
    for r in rows[1:]:
        out.append("  " + r[0])
        for i in range(1, n):
            if r[i]:
                label = head[i] + ": " if head[i] else ""
                out.extend(wrap(label + r[i], WIDTH, "      ", "      "))
    return out


def md_to_help(lines, links):
    """Markdown lines to help body lines."""
    out = []
    para = []
    i = 0

    def flush():
        if para:
            text = inline(" ".join(para), links)
            m = re.match(r"^([*-]|\d+\.)\s+(.*)", text)
            if m:
                lead = "- " if m.group(1) in "*-" else m.group(1) + " "
                out.extend(wrap(m.group(2), WIDTH, "  " + lead, "  " + " " * len(lead)))
            else:
                out.extend(wrap(text, WIDTH))
            para.clear()

    while i < len(lines):
        l = lines[i].rstrip("\n")
        if l.startswith("```"):
            flush()
            i += 1
            while i < len(lines) and not lines[i].startswith("```"):
                out.append("\t" + lines[i].rstrip("\n").replace("\t", "    "))
                i += 1
            i += 1
            out.append("")
            continue
        if l.startswith("|"):
            flush()
            rows = []
            while i < len(lines) and lines[i].startswith("|"):
                cells = lines[i].strip().strip("|").split("|")
                if not all(re.match(r"^\s*:?-+:?\s*$", c) for c in cells):
                    rows.append(cells)
                i += 1
            out.extend(table(rows))
            out.append("")
            continue
        if l.startswith("#"):
            flush()
            out.append("# " + inline(l.lstrip("#").strip(), []))
            i += 1
            continue
        if not l.strip():
            flush()
            if out and out[-1] != "":
                out.append("")
            i += 1
            continue
        if re.match(r"^\s*([*-]|\d+\.)\s+", l):
            flush()
        para.append(l.strip())
        i += 1
    flush()
    while out and out[-1] == "":
        out.pop()
    return out


def split_sections(text, level):
    """[(heading, [lines])], with the text before the first heading as ''."""
    mark = "#" * level + " "
    secs = [("", [])]
    for l in text.splitlines():
        if l.startswith(mark):
            secs.append((l[len(mark):].strip(), []))
        else:
            secs[-1][1].append(l)
    return secs


def slug(s):
    return re.sub(r"[^A-Z0-9]+", "-", s.upper()).strip("-")


topics = []          # (id, title, keys, body lines)
key_owner = {}


def add(tid, title, body, keys=()):
    ks = []
    for k in keys:
        k = k.upper()
        if k and k not in key_owner:
            key_owner[k] = tid
            ks.append(k)
    topics.append((tid, title, ks, body))


def main():
    kbdocs, out_path = sys.argv[1], sys.argv[2]
    read = lambda n: open(os.path.join(kbdocs, n), encoding="utf-8").read()
    links = [("RUNTIME.md", "RUNTIME"), ("COMMANDS.md", "COMMANDS")]

    language_words = set()
    for l in read("keywords.ini").splitlines():
        if "=" in l and not l.startswith(";"):
            name, _, params = l.split("=", 2)
            if params == "*keyword*":
                language_words.add(name.upper())

    # ---- commands: one topic for each, one for each group
    cmd_secs = split_sections(read("COMMANDS.md"), 2)
    intro = md_to_help(cmd_secs[0][1][1:], links)
    group_links = []
    for head, body in cmd_secs[1:]:
        if head == "Index":
            continue
        gid = "COMMANDS-" + slug(head)
        group_links.append((head, gid))
        subs = split_sections("\n".join(body), 3)
        gbody = md_to_help(subs[0][1], links)
        if gbody:
            gbody.append("")
        for name, cbody in subs[1:]:
            cid = "CMD-" + slug(name)
            gbody.append("  {%s|%s}" % (name, cid))
            lines = [l for l in cbody if l.strip() != "---"]
            text = md_to_help(lines, links)
            # "See also: A, B" lines link to those commands
            for k, l in enumerate(text):
                if l.startswith("See also:"):
                    names = [x.strip() for x in l[9:].split(",")]
                    text[k] = "See also: " + ", ".join("{%s|CMD-%s}" % (x, slug(x)) for x in names if x)
            text = ["# " + name, ""] + text + ["", "{%s|%s}" % (head, gid)]
            keys = [name] + (name.split() if len(name.split()) > 1 and all(len(w) <= 4 for w in name.split()) else [])
            add(cid, name, text, keys)
        add(gid, head, ["# " + head, ""] + gbody, [])
    add("COMMANDS", "Command reference",
        ["# Command reference", ""] + intro + [""] + ["  {%s|%s}" % g for g in group_links], ["COMMANDS"])

    # ---- the manual: one topic a chapter
    man = split_sections(read("MANUAL.md"), 2)
    chapters = []
    for head, body in man[1:]:
        m = re.match(r"^(\d+)\.\s*(.*)", head)
        if not m:
            continue
        tid = "MANUAL-" + m.group(1)
        chapters.append((head, tid))
        keys = set()
        for l in body:
            if l.startswith("### "):
                for w in re.findall(r"\b[A-Z][A-Z0-9_]+\b", l):
                    if w in language_words:
                        keys.add(w)
        for w in re.findall(r"\b[A-Z][A-Z0-9_]+\b", head):
            if w in language_words:
                keys.add(w)
        text = md_to_help(body, links)
        add(tid, head, ["# " + head, ""] + text, sorted(keys))
    head_lines = man[0][1]
    title = head_lines[0].lstrip("#").strip() if head_lines else "Manual"
    intro = md_to_help(head_lines[1:], links)
    add("MANUAL", title, ["# " + title, ""] + intro + [""] + ["  {%s|%s}" % c for c in chapters], ["MANUAL"])

    # ---- runtime notes
    rt = split_sections(read("RUNTIME.md"), 2)
    parts = []
    for head, body in rt[1:]:
        tid = "RUNTIME-" + slug(head)
        parts.append((head, tid))
        keys = ["PANIC", "PANICS"] if "Panic" in head else (["KERR", "ERRORS"] if "error" in head else [])
        add(tid, head, ["# " + head, ""] + md_to_help(body, links), keys)
    title = rt[0][1][0].lstrip("#").strip() if rt[0][1] else "Runtime"
    add("RUNTIME", title, ["# " + title, ""] + md_to_help(rt[0][1][1:], links) + [""] +
        ["  {%s|%s}" % p for p in parts], ["RUNTIME"])

    # ---- the pages written for the help directly
    for name in ("plankton.txt", "zelle.txt"):
        cur = None
        for l in open(os.path.join(src_dir, name), encoding="utf-8").read().splitlines():
            if l.startswith("@topic "):
                cur = [l[7:].strip(), "", [], []]
                topics.append(cur)
            elif l.startswith("@title ") and cur:
                cur[1] = l[7:].strip()
            elif l.startswith("@keys ") and cur:
                for k in l[6:].split("|"):
                    k = k.strip().upper()
                    if k and k not in key_owner:
                        key_owner[k] = cur[0]
                        cur[2].append(k)
            elif cur:
                cur[3].append(l)
        # prose paragraphs are wrapped again to the window's width
        for t in topics:
            if not isinstance(t, list):
                continue
            body, para = [], []
            for l in t[3] + [""]:
                if l and l[0] not in " \t#-@{" and not l.startswith("\t"):
                    para.append(l)
                    continue
                if para:
                    body.extend(wrap(" ".join(para), WIDTH))
                    para = []
                body.append(l)
            t[3] = body[:-1]

    add("CONTENTS", "Contents", [
        "# Plankton help", "",
        "  {Using Plankton|PLANKTON-HELP}",
        "  {Keys|PLANKTON-KEYS}",
        "", "kalkülBASIC", "",
        "  {The manual|MANUAL}",
        "  {Command reference|COMMANDS}",
        "  {Runtime: errors, panics, exit codes|RUNTIME}",
        "  {Zelle class library|ZELLE}",
        "", "Shift+F1 shows the index of every topic.",
    ], ["CONTENTS", "HELP"])

    ids = {t[0] for t in topics}
    bad = []
    for t in topics:
        for l in t[3]:
            if l.startswith("\t"):
                continue
            for m in re.finditer(r"\{([^|{}]*)\|([^{}]*)\}", l):
                if m.group(2) not in ids:
                    bad.append((t[0], m.group(2)))
    if bad:
        for b in bad:
            print("broken link in %s: %s" % b, file=sys.stderr)
        sys.exit(1)

    with open(out_path, "w", encoding="utf-8", newline="\r\n") as f:
        f.write("; plankton.hlp - made by tools/mkhelp.py; edit the sources, not this file\n")
        for tid, title, keys, body in topics:
            f.write("@topic %s\n" % tid)
            f.write("@title %s\n" % (title or tid))
            if keys:
                f.write("@keys %s\n" % "|".join(keys))
            for l in body:
                f.write(l.rstrip() + "\n")
    long_lines = sum(1 for t in topics for l in t[3] if not l.startswith("\t") and vis_len(l) > WIDTH + 2)
    print("%d topics, %d keys, %d long lines" % (len(topics), len(key_owner), long_lines))


main()

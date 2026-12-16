#!/usr/bin/env python3
"""Builds a collection of one-pagers: a contents page and one folder per page.

    collection.py <manifest.tsv> <collection folder>

The manifest has two header lines and then one line per page, tab-separated:

    #title<TAB>the collection's title
    #lead<TAB>one line on what a one-pager is
    group<TAB>slug<TAB>source page<TAB>date<TAB>title<TAB>summary<TAB>note

The script copies each source page that exists to <folder>/<slug>/index.html.
Each copy gets an "All one-pagers" link at its top and previous and next links
at its foot. A source page that does not exist yet is listed as pending, with
no link. The script reads each page's title from its <h1>, and takes the
manifest's title for a pending page. It reads the mode from the page's
element of class "mode": a line that says "before" is "before the feature",
any other line is "generic pattern", and no line is "after the feature". `note` is optional and is printed beside the
mode, for example "detailed technical note". Run the script again whenever a
source page changes: it rewrites every copy and the contents page, and then
checks that every link between them resolves. It exits 1 when one does not.
"""
import html
import pathlib
import re
import sys

NAV_CSS = """<style>
.op-nav{font:500 15px/1.3 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;font-family:var(--sans,system-ui,sans-serif);display:flex;flex-wrap:wrap;gap:8px 28px;justify-content:space-between;margin:0}
.op-nav.op-top{margin:-20px 0 22px}
.op-nav.op-foot{margin:44px 0 0;padding-top:18px;border-top:1px solid;border-color:var(--rule,currentColor)}
.op-nav a{display:inline-flex;flex-direction:column;justify-content:center;min-height:44px;color:inherit;text-decoration:underline;text-underline-offset:3px;text-decoration-thickness:1px}
.op-nav a small{font-size:13px;opacity:.75;text-decoration:none}
.op-nav a:focus-visible{outline:2px solid;outline-offset:3px;border-radius:4px}
.op-nav .op-next{text-align:right;margin-left:auto;align-items:flex-end}
</style>
"""

TOC_CSS = """
.toc{margin:0;padding:0;list-style:none}
.toc li{padding:18px 0;margin:0;max-width:none;border-top:1px solid var(--rule)}
.toc li:first-child{border-top:0;padding-top:4px}
.toc li::before{content:none}
.toc a.t,.toc span.t{display:inline-flex;align-items:center;min-height:44px;font-size:21px;font-weight:600;color:var(--ink);letter-spacing:-0.01em}
.toc a.t{text-decoration:underline;text-decoration-color:var(--accent);text-underline-offset:4px;text-decoration-thickness:2px}
.toc a.t:focus-visible{outline:2px solid var(--accent);outline-offset:3px;border-radius:4px}
.toc span.t{color:var(--muted)}
.toc p{margin:2px 0 8px;max-width:44em}
.toc .tags{display:flex;flex-wrap:wrap;gap:6px 8px;margin:0;font:14px/1.3 var(--mono);color:var(--muted)}
.toc .tags span{border:1px solid var(--rule);border-radius:6px;padding:3px 8px}
.toc .tags span.before{border-style:dashed;border-color:var(--line)}
.toc .tags span.pending{border-color:var(--accent);color:var(--accent)}
"""


def esc(text):
    return html.escape(text, quote=True)


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    manifest = pathlib.Path(sys.argv[1])
    out = pathlib.Path(sys.argv[2])
    skeleton = pathlib.Path(__file__).resolve().parent.parent / "skeleton.html"
    title, lead, entries = "One-pagers", "", []
    for line in manifest.read_text().splitlines():
        cells = line.split("\t")
        if not line.strip():
            continue
        if cells[0] == "#title":
            title = cells[1]
        elif cells[0] == "#lead":
            lead = cells[1]
        elif not line.startswith("#"):
            cells += [""] * (7 - len(cells))
            entries.append(dict(zip(["group", "slug", "source", "date", "title", "summary", "note"], cells)))

    for e in entries:
        src = pathlib.Path(e["source"]).expanduser()
        e["text"] = src.read_text() if src.is_file() else None
        if e["text"]:
            m = re.search(r"<h1[^>]*>(.*?)</h1>", e["text"], re.S)
            if m:
                e["title"] = re.sub(r"<[^>]*>", "", m.group(1)).strip()
            m = re.search(r'class="mode"[^>]*>(.*?)<', e["text"], re.S)
            line = m.group(1).lower() if m else ""
            e["mode"] = "before the feature" if "before" in line else "generic pattern" if m else "after the feature"
    ready = [e for e in entries if e["text"]]

    for i, e in enumerate(ready):
        prev = ready[i - 1] if i > 0 else None
        nxt = ready[i + 1] if i + 1 < len(ready) else None
        top = '<nav class="op-nav op-top" aria-label="Collection"><a href="../index.html">All one-pagers</a></nav>\n'
        foot = '<nav class="op-nav op-foot" aria-label="Previous and next one-pager">'
        if prev:
            foot += f'<a class="op-prev" href="../{prev["slug"]}/index.html"><small>Previous</small>{esc(prev["title"])}</a>'
        if nxt:
            foot += f'<a class="op-next" href="../{nxt["slug"]}/index.html"><small>Next</small>{esc(nxt["title"])}</a>'
        foot += "</nav>\n"
        text = e["text"]
        text = text.replace("</head>", NAV_CSS + "</head>", 1)
        if re.search(r"<main[^>]*>", text):
            text = re.sub(r"(<main[^>]*>)", lambda m: m.group(1) + "\n" + top, text, count=1)
            head, sep, tail = text.rpartition("</main>")
            text = head + foot + sep + tail
        else:
            text = re.sub(r"(<body[^>]*>)", lambda m: m.group(1) + "\n" + top, text, count=1)
            cut = text.rfind("<script")
            cut = cut if cut > text.find("<body") else text.rfind("</body>")
            text = text[:cut] + foot + text[cut:]
        folder = out / e["slug"]
        folder.mkdir(parents=True, exist_ok=True)
        (folder / "index.html").write_text(text)

    skel = skeleton.read_text()
    head = skel[: skel.index("</head>")]
    head = re.sub(r"<title>.*?</title>", f"<title>{esc(title)}</title>", head)
    described = "; ".join(e["title"] for e in entries)
    head = re.sub(r'<meta name="claude:search" content=".*?">', f'<meta name="claude:search" content="{esc(title)}. {esc(lead)} The pages: {esc(described)}.">', head)
    head = head.replace("</style>", TOC_CSS + "</style>")
    body = [f"<header>\n  <h1>{esc(title)}</h1>\n  <p class=\"lead\">{esc(lead)}</p>\n  <p class=\"meta\">{len(ready)} of {len(entries)} pages" + ("" if len(ready) == len(entries) else f" &middot; {len(entries) - len(ready)} pending") + "</p>\n</header>\n"]
    groups = []
    for e in entries:
        if e["group"] not in groups:
            groups.append(e["group"])
    for n, g in enumerate(groups):
        body.append(f'<section{" class=\"first\"" if n == 0 else ""}>\n  <h2>{esc(g)}</h2>\n  <ul class="toc">')
        for e in entries:
            if e["group"] != g:
                continue
            if e["text"]:
                name = f'<a class="t" href="{e["slug"]}/index.html">{esc(e["title"])}</a>'
                tags = f'<span class="{"after" if e["mode"].startswith("after") else "before"}">{e["mode"]}</span>'
            else:
                name = f'<span class="t">{esc(e["title"])}</span>'
                tags = '<span class="pending">pending</span>'
            if e["date"]:
                tags += f'<span>{esc(e["date"])}</span>'
            if e["note"]:
                tags += f'<span>{esc(e["note"])}</span>'
            body.append(f'    <li>{name}\n      <p>{esc(e["summary"])}</p>\n      <p class="tags">{tags}</p></li>')
        body.append("  </ul>\n</section>\n")
    page = head + "</head>\n<body>\n<main>\n\n" + "\n".join(body) + "\n</main>\n</body>\n</html>\n"
    out.mkdir(parents=True, exist_ok=True)
    (out / "index.html").write_text(page)

    broken = 0
    for f in [out / "index.html"] + [out / e["slug"] / "index.html" for e in ready]:
        for href in re.findall(r'<a[^>]+href="([^"#]+)"', f.read_text()):
            if re.match(r"[a-z]+:", href):
                continue
            if not (f.parent / href).resolve().is_file():
                print(f"BROKEN  {f}: {href}")
                broken += 1
    for e in entries:
        print(("copied  " if e["text"] else "PENDING ") + e["slug"])
    print(f"{len(ready)} of {len(entries)} pages, {broken} broken links, {out / 'index.html'}")
    sys.exit(1 if broken else 0)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Make the website's Privacy, Terms, Safety and Licence pages from the documents.

Run it after changing PRIVACY.md, TERMS.md, SAFETY.md or a licence. With --check it changes
nothing, and fails if a page does not match its document.
"""

import html
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REPO = "https://github.com/BijoySarkar19/zordar"
SITE = "https://zordar-game.vercel.app"
FOLDER = ROOT / "website/landing"
PAGES = {
    "privacy": ("PRIVACY.md", "Privacy", "What ZORDAR uses, where it goes and how long it is kept. No account, no adverts, and no camera video or location uploaded to the internet."),
    "terms": ("TERMS.md", "Terms", "The terms for playing the official ZORDAR app and using its website, in plain words."),
    "safety": ("SAFETY.md", "Safety", "How to play ZORDAR safely: preparing the room, moving with care, flashing lights and playing outdoors."),
    "licence": ("LICENSE", "Licence", "ZORDAR's code is under the Apache License 2.0, and its art and sound are under CC BY 4.0. Read the full text."),
}


def inline(text):
    """Links, bold and code inside one line of text."""
    text = html.escape(text, quote=False)

    def link(match):
        label, target = match.groups()
        for name, (source, _, _) in PAGES.items():
            if target == source:
                target = f"{name}.html"
        if not target.startswith(("https://", "#")) and not target.endswith(".html"):
            target = f"{REPO}/blob/main/{target}"
        return f'<a href="{html.escape(target)}">{label}</a>'

    text = re.sub(r"&lt;(https://[^&\s]+)&gt;", r'<a href="\1">\1</a>', text)
    text = re.sub(r"\[([^\]]+)\]\(([^)\s]+)\)", link, text)
    text = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", text)
    return re.sub(r"`(.+?)`", r"<code>\1</code>", text)


def table(lines):
    rows = [[inline(cell.strip()) for cell in line.strip("|").split("|")] for line in lines]
    head, body = rows[0], rows[2:]
    out = ['<table role="table"><thead role="rowgroup"><tr role="row">']
    out += [f'<th role="columnheader" scope="col">{cell}</th>' for cell in head]
    out.append('</tr></thead><tbody role="rowgroup">')
    for row in body:
        cells = "".join(f'<td role="cell" data-label="{head[i]}">{cell}</td>' for i, cell in enumerate(row))
        out.append(f'<tr role="row">{cells}</tr>')
    return "".join(out) + "</tbody></table>"


def convert(markdown):
    """Returns the title, the lines before the first heading, the headings and the text."""
    title, intro, sections, body = "", [], [], []
    for block in re.split(r"\n\s*\n", markdown.strip()):
        lines = block.splitlines()
        if lines[0].startswith("# "):
            title = lines[0][2:]
        elif lines[0].startswith("## "):
            name = lines[0][3:]
            anchor = re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")
            sections.append((anchor, inline(name)))
            body.append(f'<h2 id="{anchor}">{inline(name)}</h2>')
        elif lines[0].startswith("|"):
            body.append(table(lines))
        elif all(line.startswith("- ") for line in lines):
            body.append("<ul>" + "".join(f"<li>{inline(line[2:])}</li>" for line in lines) + "</ul>")
        elif re.match(r"[#>*+]|\d+\. |```|- ", lines[0]):
            sys.exit(f"This script cannot convert: {lines[0]}")
        else:
            (body if sections else intro).append(f"<p>{inline(' '.join(lines))}</p>")
    return title, intro, sections, body


def licence():
    """The art licence first, because it is short, then the exact Apache text."""
    _, art, sections, body = convert((ROOT / "LICENSE-ART.md").read_text(encoding="utf-8"))
    sections.insert(0, ("art-and-sound", "Art and sound"))
    body = ['<h2 id="art-and-sound">Art and sound</h2>', *art, *body]
    sections.append(("code", "Code: Apache License 2.0"))
    body.append('<h2 id="code">Code: Apache License 2.0</h2>')
    for block in re.split(r"\n\s*\n", (ROOT / "LICENSE").read_text(encoding="utf-8").strip("\n")):
        text = html.escape(" ".join(line.strip() for line in block.splitlines()), quote=False)
        text = re.sub(r"(http://\S+)", r'<a href="\1">\1</a>', text)
        heading = re.match(r"   (\d+)\. ([^.]+)\.", block)
        if heading:
            number, name = heading.groups()
            sections.append((f"section-{number}", f"{number}. {name}"))
            body.append(f'<h3 id="section-{number}">{number}. {name}.</h3>')
            text = text[heading.end() - 3:].strip()
            if not text:
                continue
        elif block.startswith("   APPENDIX"):
            body.append(f"<h3>{text}</h3>")
            continue
        body.append(f'<p{" class=" + chr(34) + "sub" + chr(34) if re.match(r"[(][a-d][)]", text) else ""}>{text}</p>')
    intro = ["<p>The code, the artwork and the name each have their own rules. All of them are below in full.</p>"]
    return "Licence", intro, sections, body


BACK = '<a class="bk" href="./"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m14.5 5-7 7 7 7"/></svg>Back to home</a>'

STYLE = """
@font-face{font-family:Unbounded;src:url(assets/unbounded.woff2) format("woff2");font-weight:200 900;font-display:swap}
@font-face{font-family:Archivo;src:url(assets/archivo.woff2) format("woff2");font-weight:100 900;font-display:swap}
:root{--night:#0A0F3D;--blue:#2A47FF;--amber:#FFC53D;--pad:clamp(18px,4.5vw,64px)}
*{box-sizing:border-box;min-width:0}html{scroll-behavior:smooth;scroll-padding-top:88px}
body{margin:0;background:#fff;color:var(--night);font:18px/1.6 Archivo,system-ui,sans-serif}
h1,h2,h3{font-family:Unbounded,system-ui,sans-serif;font-weight:700;line-height:1.12;margin:0;text-wrap:balance}
.w{max-width:1320px;margin-inline:auto;padding-inline:var(--pad)}a{color:inherit;text-underline-offset:4px}:focus-visible{outline:3px solid var(--amber);outline-offset:4px;border-radius:6px}main :focus-visible{outline-color:var(--blue)}
.skip{position:absolute;left:16px;top:-80px;background:#fff;color:var(--night);padding:12px 18px;border-radius:12px;z-index:50}.skip:focus{top:12px}
.bar{position:sticky;top:0;z-index:20;background:#1B33DD;color:#fff}.bar .w{display:flex;flex-wrap:wrap;align-items:center;column-gap:clamp(16px,2.4vw,32px);min-height:64px}.bar .lg{margin-inline-end:auto}.lg svg{display:block;height:26px;width:auto}.bar a{text-decoration:none;font-weight:600;padding:12px 0}.bar a:not(.lg):hover,.bar [aria-current]{text-decoration:underline;text-underline-offset:6px;text-decoration-thickness:3px;text-decoration-color:var(--amber)}
.bar a.bk{display:inline-flex;align-items:center;gap:8px;min-height:44px;padding:0 18px 0 12px;border-radius:22px;background:#ffffff24;margin-inline-end:auto;white-space:nowrap}.bar a.bk:hover{background:#ffffff3d;text-decoration:none}.bk svg{width:20px;height:20px}.bar .lg{margin-inline-end:0}
.top{background:linear-gradient(#1B33DD,#2A47FF 60%,#5C7BFF);color:#fff;padding-block:clamp(36px,6vw,84px)}.top h1{font-size:clamp(34px,5.4vw,72px)}.top p{margin:18px 0 0;max-width:62ch}
.doc{display:grid;grid-template-columns:minmax(0,250px) minmax(0,1fr);gap:clamp(28px,6vw,100px);padding-block:clamp(36px,5vw,76px)}
.toc{position:sticky;top:96px;align-self:start;max-height:calc(100vh - 120px);overflow:auto;scrollbar-width:thin;scrollbar-color:var(--blue) transparent}.toc ol{list-style:none;margin:0;padding:0}.toc li{margin:0;padding:0}.toc a{display:block;padding:9px 0;text-decoration:none;font-weight:600;line-height:1.3}.toc a:hover{text-decoration:underline;text-decoration-thickness:2px}
article>h2{font-size:clamp(23px,2.5vw,33px);margin:56px 0 14px}article>h2:first-child{margin-top:0}article>p,article>ul{max-width:68ch;margin:0 0 18px}article{overflow-wrap:break-word}article>h3{font-size:clamp(18px,1.6vw,21px);margin:34px 0 10px}article>.sub{padding-inline-start:28px}article ul{padding-inline-start:22px}li{margin-bottom:9px;padding-inline-start:4px}li::marker{color:var(--blue)}
table{width:100%;border-collapse:collapse;font-size:16px;line-height:1.45;margin:0 0 18px}th{text-align:start;padding:0 18px 12px 0;border-bottom:3px solid var(--blue)}td{vertical-align:top;padding:14px 18px 14px 0;border-bottom:2px solid #0A0F3D1f}td:first-child{font-weight:700}
footer{background:var(--night);color:#fff;padding-block:40px}footer .w{display:flex;flex-wrap:wrap;gap:8px 26px;align-items:center}footer .lg{margin-inline-end:auto}footer a{padding:10px 0}
@media(max-width:860px){.doc{grid-template-columns:minmax(0,1fr)}.toc{position:static;max-height:none;font-size:16px;border-bottom:2px solid #0A0F3D1f;padding-bottom:20px}
.toc ol{display:grid;grid-template-columns:1fr 1fr;column-gap:20px}
table,tbody,tr,td{display:block}thead{position:absolute;width:1px;height:1px;overflow:hidden;clip-path:inset(50%)}tr{border-bottom:3px solid var(--blue);padding-block:16px}td{border:0;padding:3px 0}td:first-child{font-size:19px}td:not(:first-child)::before{content:attr(data-label);display:block;font-size:14px;font-weight:600;color:#4A5590;margin-top:8px}}
@media(max-width:560px){html{scroll-padding-top:128px}.bar .lg{flex:1 0 calc(100% - 190px);padding:12px 0}.bar a.bk{margin:8px 0 0;padding:0 12px 0 8px;gap:5px}.bar .w{column-gap:14px;padding-bottom:2px}}
@media(prefers-reduced-motion:reduce){html{scroll-behavior:auto}}
@media print{.bar,.toc,footer{display:none}.doc{display:block}.top{background:none;color:inherit;padding:0}}
"""


def page(name, logos):
    source, short, description = PAGES[name]
    title, intro, sections, body = licence() if name == "licence" else convert((ROOT / source).read_text(encoding="utf-8"))
    menu = "".join(
        f'<a href="{other}.html"{" aria-current=" + chr(34) + "page" + chr(34) if other == name else ""}>{PAGES[other][1]}</a>'
        for other in PAGES
    )
    contents = "".join(f'<li><a href="#{anchor}">{text}</a></li>' for anchor, text in sections)
    lines = [
        "<!DOCTYPE html>",
        f"<!-- Made from {source} by scripts/make_legal_pages.py. Change that file, not this one. -->",
        '<html lang="en">',
        "<head>",
        '<meta charset="utf-8">',
        '<meta name="viewport" content="width=device-width,initial-scale=1">',
        f"<title>{title} | ZORDAR</title>",
        f'<meta name="description" content="{description}">',
        f'<link rel="canonical" href="{SITE}/{name}">',
        f'<meta property="og:type" content="website"><meta property="og:url" content="{SITE}/{name}"><meta property="og:title" content="ZORDAR: {title}"><meta property="og:description" content="{description}"><meta property="og:image" content="{SITE}/assets/preview.png"><meta name="twitter:card" content="summary_large_image">',
        '<meta name="theme-color" content="#1B33DD"><link rel="icon" href="assets/icon.svg" type="image/svg+xml"><link rel="apple-touch-icon" href="assets/icon.png">',
        f"<style>{STYLE}</style>",
        "</head>",
        "<body>",
        '<a class="skip" href="#main">Skip to the page</a>',
        f'<header class="bar"><div class="w"><a class="lg" href="./" aria-label="ZORDAR home">{logos[0]}</a>{BACK}{menu}</div></header>',
        '<main id="main">',
        f'<div class="top"><div class="w"><h1>{title}</h1>{"".join(intro)}</div></div>',
        f'<div class="w doc"><nav class="toc" aria-label="On this page"><ol>{contents}</ol></nav>',
        "<article>",
        *body,
        "</article></div>",
        "</main>",
        f'<footer><div class="w"><a class="lg" href="./" aria-label="ZORDAR home">{logos[1]}</a>{menu.replace(" aria-current=" + chr(34) + "page" + chr(34), "")}<a href="{REPO}">GitHub</a></div></footer>',
        "<script>if(/\\.vercel\\.app$/.test(location.hostname)){const s=document.createElement('script');s.defer=true;s.src='/_vercel/insights/script.js';document.head.append(s)}</script>",
        '<script src="assets/top.js" defer></script>',
        "</body>",
        "</html>",
        "",
    ]
    return "\n".join(lines)


def main():
    home = (ROOT / "website/landing/index.html").read_text(encoding="utf-8")
    logos = re.findall(r'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 768 160".*?</svg>', home, re.S)
    old = []
    for name in PAGES:
        text = page(name, logos)
        path = FOLDER / f"{name}.html"
        if path.exists() and path.read_text(encoding="utf-8") == text:
            continue
        old.append(path.relative_to(ROOT).as_posix())
        if "--check" not in sys.argv:
            path.write_text(text, encoding="utf-8", newline="\n")
    if "--check" in sys.argv and old:
        print("Out of date. Run python3 scripts/make_legal_pages.py:", *old, sep="\n")
        return 1
    print("Updated: " + ", ".join(old) if old else "Every page matches its document")
    return 0


if __name__ == "__main__":
    sys.exit(main())

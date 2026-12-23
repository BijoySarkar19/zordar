#!/usr/bin/env python3
"""Make the website's Privacy, Terms, Safety and Licence pages from the documents.

It also writes the same header and footer into the landing, download, report and contact pages. Run it after
changing PRIVACY.md, TERMS.md, SAFETY.md, a licence, or the header or footer below. With
--check it changes nothing, and fails if a page is out of date.
"""

import html
import json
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


BACK = '<a class="bk" href="./" aria-label="Back to home"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m14.5 5-7 7 7 7"/></svg><span>Back to home</span></a>'
# Shown by top.js, because it does nothing without it. The footer has every link too.
MENU = '<button class="mb" type="button" aria-label="Menu" aria-expanded="false" aria-controls="menu" hidden><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" aria-hidden="true"><path d="M4 6H20"/><path d="M4 12H20"/><path d="M4 18H20"/></svg></button>'
SOUND = '<button class="snd" id="snd" aria-pressed="true"><i><b></b><b></b><b></b></i><span>Sound on</span></button>'
GET = '<a class="get" href="download.html">Download</a>'
FOOTER = {
    "Game": [("./#play", "See it in play"), ("./#guns", "Guns"), ("laser-tag-at-home.html", "Laser tag at home"), ("./#faq", "Questions"), ("download.html", "Download")],
    "Project": [(REPO, "Source code"), (f"{REPO}/blob/main/CONTRIBUTING.md", "Help to build it"), ("report.html", "Report a problem"), ("contact.html", "Contact us")],
    "Rules": [(f"{name}.html", PAGES[name][1]) for name in PAGES],
}


def header(name, logo):
    """The header of one page. Its links are for that page; the rest is the same everywhere."""
    if name == "index":
        links = [("#play", "See it"), ("#guns", "Guns"), ("#build", "Build it"), ("#faq", "Questions")]
    elif name == "download":
        links = [("#steps", "Install steps"), ("#devices", "Devices"), ("./#faq", "Questions"), (REPO, "GitHub")]
    elif name == "laser-tag-at-home":
        links = [("#start", "Start a match"), ("#players", "Players"), ("safety.html", "Safety"), ("./#faq", "Questions")]
    elif name == "report":
        links = [("#form", "Write a report"), (f"{REPO}/issues", "Known problems"), ("contact.html", "Contact us"), ("./#faq", "Questions")]
    elif name == "contact":
        links = [("#form", "Write to us"), ("report.html", "Report a problem"), ("privacy.html", "Privacy"), ("./#faq", "Questions")]
    else:
        links = [(f"{other}.html", PAGES[other][1]) for other in PAGES]
    menu = "".join(
        f'<a href="{to}"{" aria-current=" + chr(34) + "page" + chr(34) if to == name + ".html" else ""}>{text}</a>' for to, text in links
    )
    if name != "download":
        menu += '<a class="small" href="download.html">Download</a>'
    home = "#top" if name == "index" else "./"
    return (
        f'<header class="bar"><div class="w"><a class="lg" href="{home}" aria-label="ZORDAR home">{logo}</a>'
        + ("" if name == "index" else BACK)
        + MENU
        + f'<nav id="menu" aria-label="Main">{menu}</nav>'
        + (SOUND if name == "index" else "")
        + ("" if name == "download" else GET)
        + "</div></header>"
    )


def footer(logo):
    columns = "".join(
        f'<nav aria-label="{title}"><h2>{title}</h2><ul>' + "".join(f'<li><a href="{to}">{text}</a></li>' for to, text in links) + "</ul></nav>"
        for title, links in FOOTER.items()
    )
    return (
        f'<footer><div class="w"><div class="ft"><div class="fb"><a class="lg" href="./" aria-label="ZORDAR home">{logo}</a>'
        '<p>Free laser tag for up to 12 friends. Your house is the arena.</p><a class="get" href="download.html">Download for Android</a></div>'
        f'{columns}</div><div class="credit"><p>Created by Bijoy Sarkar. Code under Apache 2.0, art under CC BY 4.0.</p>'
        "<p>For players aged 13 and over, with a parent\u2019s permission if under 18. Pictures show planned designs, not the finished game.</p></div></div></footer>"
    )


STYLE = """
@font-face{font-family:Unbounded;src:url(assets/unbounded.woff2) format("woff2");font-weight:200 900;font-display:swap}
@font-face{font-family:Archivo;src:url(assets/archivo.woff2) format("woff2");font-weight:100 900;font-display:swap}
:root{--night:#0A0F3D;--blue:#2A47FF;--amber:#FFC53D;--pad:clamp(18px,4.5vw,64px)}
*{box-sizing:border-box;min-width:0}html{scroll-behavior:smooth}
body{margin:0;background:#fff;color:var(--night);font:18px/1.6 Archivo,system-ui,sans-serif}
h1,h2,h3{font-family:Unbounded,system-ui,sans-serif;font-weight:700;line-height:1.12;margin:0;text-wrap:balance}
.w{max-width:1320px;margin-inline:auto;padding-inline:var(--pad)}a{color:inherit;text-underline-offset:4px}:focus-visible{outline:3px solid var(--amber);outline-offset:4px;border-radius:6px}main :focus-visible{outline-color:var(--blue)}
.skip{position:absolute;left:16px;top:-80px;background:#fff;color:var(--night);padding:12px 18px;border-radius:12px;z-index:50}.skip:focus{top:12px}
.top{background:linear-gradient(#1B33DD,#2A47FF 60%,#5C7BFF);color:#fff;padding-block:clamp(36px,6vw,84px)}.top h1{font-size:clamp(34px,5.4vw,72px)}.top p{margin:18px 0 0;max-width:62ch}
.doc{display:grid;grid-template-columns:minmax(0,250px) minmax(0,1fr);gap:clamp(28px,6vw,100px);padding-block:clamp(36px,5vw,76px)}
.toc{position:sticky;top:96px;align-self:start;max-height:calc(100vh - 120px);overflow:auto;scrollbar-width:thin;scrollbar-color:var(--blue) transparent}.toc ol{list-style:none;margin:0;padding:0}.toc li{margin:0;padding:0}.toc a{display:block;padding:9px 0;text-decoration:none;font-weight:600;line-height:1.3}.toc a:hover{text-decoration:underline;text-decoration-thickness:2px}
article>h2{font-size:clamp(23px,2.5vw,33px);margin:56px 0 14px}article>h2:first-child{margin-top:0}article>p,article>ul{max-width:68ch;margin:0 0 18px}article{overflow-wrap:break-word}article>h3{font-size:clamp(18px,1.6vw,21px);margin:34px 0 10px}article>.sub{padding-inline-start:28px}article ul{padding-inline-start:22px}li{margin-bottom:9px;padding-inline-start:4px}li::marker{color:var(--blue)}
table{width:100%;border-collapse:collapse;font-size:16px;line-height:1.45;margin:0 0 18px}th{text-align:start;padding:0 18px 12px 0;border-bottom:3px solid var(--blue)}td{vertical-align:top;padding:14px 18px 14px 0;border-bottom:2px solid #0A0F3D1f}td:first-child{font-weight:700}
@media(max-width:860px){.doc{grid-template-columns:minmax(0,1fr)}.toc{position:static;max-height:none;font-size:16px;border-bottom:2px solid #0A0F3D1f;padding-bottom:20px}
.toc ol{display:grid;grid-template-columns:1fr 1fr;column-gap:20px}
table,tbody,tr,td{display:block}thead{position:absolute;width:1px;height:1px;overflow:hidden;clip-path:inset(50%)}tr{border-bottom:3px solid var(--blue);padding-block:16px}td{border:0;padding:3px 0}td:first-child{font-size:19px}td:not(:first-child)::before{content:attr(data-label);display:block;font-size:14px;font-weight:600;color:#4A5590;margin-top:8px}}
@media(prefers-reduced-motion:reduce){html{scroll-behavior:auto}}
@media print{.toc{display:none}.doc{display:block}.top{background:none;color:inherit;padding:0}}
"""


def page(name, logos):
    source, short, description = PAGES[name]
    title, intro, sections, body = licence() if name == "licence" else convert((ROOT / source).read_text(encoding="utf-8"))
    contents = "".join(f'<li><a href="#{anchor}">{text}</a></li>' for anchor, text in sections)
    lines = [
        "<!DOCTYPE html>",
        f"<!-- Made from {source} by scripts/make_legal_pages.py. Change that file, not this one. -->",
        '<html lang="en">',
        "<head>",
        '<meta charset="utf-8">',
        '<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">',
        f"<title>{title} | ZORDAR</title>",
        f'<meta name="description" content="{description}">',
        f'<link rel="canonical" href="{SITE}/{name}">',
        f'<meta property="og:type" content="website"><meta property="og:url" content="{SITE}/{name}"><meta property="og:title" content="ZORDAR: {title}"><meta property="og:description" content="{description}"><meta property="og:image" content="{SITE}/assets/preview.jpg"><meta property="og:image:width" content="1280"><meta property="og:image:height" content="640"><meta property="og:image:alt" content="ZORDAR: a player in a helmet aims a phone, with the words Your house is the arena"><meta property="og:site_name" content="ZORDAR"><meta name="twitter:card" content="summary_large_image">',
        '<meta name="theme-color" content="#1B33DD"><link rel="icon" href="assets/icon.svg" type="image/svg+xml"><link rel="apple-touch-icon" href="assets/icon.png">',
        f"<style>{STYLE}</style>",
        '<link rel="stylesheet" href="assets/frame.css">',
        "</head>",
        "<body>",
        '<a class="skip" href="#main">Skip to the page</a>',
        header(name, logos[0]),
        '<main id="main">',
        f'<div class="top"><div class="w"><h1>{title}</h1>{"".join(intro)}</div></div>',
        f'<div class="w doc"><nav class="toc" aria-label="On this page"><ol>{contents}</ol></nav>',
        "<article>",
        *body,
        "</article></div>",
        "</main>",
        footer(logos[1]),
        "<script>if(/\\.vercel\\.app$/.test(location.hostname)){const s=document.createElement('script');s.defer=true;s.src='/_vercel/insights/script.js';document.head.append(s)}</script>",
        '<script src="assets/top.js" defer></script>',
        "</body>",
        "</html>",
        "",
    ]
    return "\n".join(lines)


def framed(name, logos):
    """The landing, download, report or contact page with the header and footer put in."""
    text = (FOLDER / f"{name}.html").read_text(encoding="utf-8")
    for tag, new in (("header", header(name, logos[0])), ("footer", footer(logos[1]))):
        text, count = re.subn(rf"<{tag}[ >].*?</{tag}>", lambda _: new, text, flags=re.S)
        if count != 1:
            sys.exit(f"{name}.html needs one {tag}, and has {count}")
    if name == "index":
        rules = json.loads((ROOT / "docs/game_rules.json").read_text(encoding="utf-8"))["damage"]
        for gun, title in (("rifle", "Rifle"), ("smg", "SMG"), ("shotgun", "Shotgun"), ("sniper", "Sniper")):
            bars = "".join(
                f'<span>{part.title()}<i style="--v:{value}%"></i><b>{value}</b></span>' for part, value in rules[gun].items()
            )
            text, count = re.subn(
                rf'(<h3>{title}</h3><span class="dmg">)(?:<span>.*?</span>)+(?=</span>)', lambda m: m[1] + bars, text
            )
            if count != 1:
                sys.exit(f"index.html needs one damage list for the {title}, and has {count}")
            # The guns on the page fire as fast as those in the game.
            tuned = (ROOT / "app/lib/rules/tuning.dart").read_text(encoding="utf-8")
            gap = re.search(rf"Gun\.{gun}: GunTuning\(.*?shotGap: (\d+)", tuned, re.S)[1]
            text, count = re.subn(
                rf'(<button )(?:data-gap="\d+" )?(aria-label="Fire the {title}")',
                lambda m: f'{m[1]}data-gap="{gap}" {m[2]}', text, flags=re.I,
            )
            if count != 1:
                sys.exit(f"index.html needs one button for the {title}, and has {count}")
    return text


def main():
    home = (ROOT / "website/landing/index.html").read_text(encoding="utf-8")
    logos = re.findall(r'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 768 160".*?</svg>', home, re.S)
    old = []
    for name in ("index", "download", "laser-tag-at-home", "report", "contact", *PAGES):
        text = page(name, logos) if name in PAGES else framed(name, logos)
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

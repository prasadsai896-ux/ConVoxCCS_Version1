import html
import pathlib
import re

root = pathlib.Path(__file__).resolve().parent
css = """
@page { size: A4; margin: 16mm 14mm 18mm 14mm; }
* { box-sizing: border-box; }
body { font-family: "Segoe UI", Calibri, Arial, sans-serif; color: #1a2332; line-height: 1.45; font-size: 11pt; margin: 0; }
h1 { font-size: 22pt; color: #0b3a66; margin: 0 0 8px; line-height: 1.2; }
.lead { color: #334155; margin: 0 0 18px; }
h2 { font-size: 14pt; color: #0b3a66; margin: 22px 0 8px; border-bottom: 2px solid #d6e2f0; padding-bottom: 4px; page-break-after: avoid; }
p { margin: 0 0 10px; }
ul, ol { margin: 0 0 12px; padding-left: 22px; }
li { margin: 0 0 4px; }
code { font-family: Consolas, monospace; font-size: 9.5pt; background: #f1f5f9; padding: 0 3px; }
table { width: 100%; border-collapse: collapse; margin: 8px 0 14px; page-break-inside: avoid; }
th, td { border: 1px solid #c5d4e6; padding: 6px 8px; vertical-align: top; text-align: left; word-wrap: break-word; }
th { background: #0b3a66; color: white; font-weight: 600; }
tr:nth-child(even) td { background: #f7fafc; }
.footer { margin-top: 24px; color: #64748b; font-size: 9pt; }
"""


def inline(text):
    text = html.escape(text)
    text = re.sub(r"`([^`]+)`", r"<code>\1</code>", text)
    text = re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", text)
    return text


def convert(md):
    lines = md.splitlines()
    out = []
    i = 0
    while i < len(lines):
        line = lines[i]
        if line.startswith("# "):
            out.append(f"<h1>{inline(line[2:])}</h1>")
            i += 1
            continue
        if line.startswith("## "):
            out.append(f"<h2>{inline(line[3:])}</h2>")
            i += 1
            continue
        if line.startswith("|"):
            rows = []
            while i < len(lines) and lines[i].startswith("|"):
                cells = [c.strip() for c in lines[i].strip().strip("|").split("|")]
                if not all(set(c) <= set("-: ") for c in cells):
                    rows.append(cells)
                i += 1
            if rows:
                head, body = rows[0], rows[1:]
                parts = ["<table><thead><tr>"]
                parts += [f"<th>{inline(c)}</th>" for c in head]
                parts.append("</tr></thead><tbody>")
                for row in body:
                    parts.append("<tr>" + "".join(f"<td>{inline(c)}</td>" for c in row) + "</tr>")
                parts.append("</tbody></table>")
                out.append("".join(parts))
            continue
        if re.match(r"^\d+\. ", line):
            out.append("<ol>")
            while i < len(lines) and re.match(r"^\d+\. ", lines[i]):
                item = re.sub(r"^\d+\. ", "", lines[i])
                i += 1
                subs = []
                while i < len(lines) and lines[i].startswith("   - "):
                    subs.append(lines[i][5:])
                    i += 1
                block = f"<li>{inline(item)}"
                if subs:
                    block += "<ul>" + "".join(f"<li>{inline(s)}</li>" for s in subs) + "</ul>"
                block += "</li>"
                out.append(block)
            out.append("</ol>")
            continue
        if line.startswith("- "):
            out.append("<ul>")
            while i < len(lines) and lines[i].startswith("- "):
                out.append(f"<li>{inline(lines[i][2:])}</li>")
                i += 1
            out.append("</ul>")
            continue
        if not line.strip():
            i += 1
            continue
        para = [line]
        i += 1
        while i < len(lines) and lines[i].strip() and not lines[i].startswith(("#", "|", "- ")) and not re.match(r"^\d+\. ", lines[i]):
            para.append(lines[i])
            i += 1
        text = inline(" ".join(para))
        if not out or out[-1].startswith("<h1>"):
            out.append(f'<p class="lead">{text}</p>')
        else:
            out.append(f"<p>{text}</p>")
    return "\n".join(out)


for name, title in (
    ("changes-and-fixes.md", "ConVox Dialer changes"),
    ("configuration.md", "ConVox Dialer configuration"),
):
    body = convert((root / name).read_text(encoding="utf-8"))
    page = f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>{html.escape(title)}</title>
<style>{css}</style>
</head>
<body>
{body}
<p class="footer">ConVox CCS dialer. No passwords, tokens, or encryption keys are included.</p>
</body>
</html>
"""
    out = root / name.replace(".md", ".html")
    out.write_text(page, encoding="utf-8")
    print(out)

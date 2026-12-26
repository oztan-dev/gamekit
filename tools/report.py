"""Turn one GameKit CLI log into a self-contained HTML report."""
import argparse
from html import escape
import json
from pathlib import Path
import sys


def render(data):
    def e(v):
        return escape(str(v), quote=True)

    cases = data['cases']
    if data['format'] != 1 or not cases or data['failed'] != sum(not r['passed'] for r in cases):
        raise ValueError("Invalid or inconsistent GameKit report")
    blocks = []
    for case in sorted(cases, key=lambda r: r['passed']):
        rows = []
        for step in case['steps']:
            fields = []
            for key, value in step['expected'].items():
                css = ' class="diff"' if key in step['differences'] else ''
                fields.append(f'<div{css}>{e(key)} · {e(value)} → {e(step["actual"].get(key))}</div>')
            rows.append(f'<tr><td>{e(step["index"])}</td><td>{e(step["label"])}</td>'
                        f'<td>{"".join(fields)}</td><td>{"Pass" if step["passed"] else "Fail"}</td></tr>')
        tag = 'pass' if case['passed'] else 'fail'
        note = case['error'] or (f'First divergence at step {case["first_failure"]}' if not case['passed'] else '')
        blocks.append(f'<details {"" if case["passed"] else "open"}><summary><b class="{tag}">{tag.upper()}</b> '
                      f'{e(case["id"])} · {e(case["title"])}</summary><p>{e(note)}</p>'
                      '<table><thead><tr><th>#</th><th>Step</th><th>Expected → actual</th><th>Result</th></tr></thead>'
                      f'<tbody>{"".join(rows)}</tbody></table></details>')
    return """<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'">
<title>OZTAN · GameKit report</title>
<style>
body{background:#0c1821;color:#eff7fa;font:16px/1.5 system-ui;margin:5vh auto;padding:0 4vw;max-width:970px}
header{letter-spacing:.17em;font-size:13px;color:#8ed6ca}h1{font-size:clamp(26px,5vw,42px);margin:.4em 0}
details{margin:10px 0;background:#162936;border-radius:12px;overflow:auto}
summary{cursor:pointer;padding:16px}b{font:700 12px monospace;letter-spacing:.08em;margin-right:8px}
.pass{color:#88e7c5}.fail,.diff,details p{color:#ffae93}p{margin:0 16px 14px}p:empty{display:none}
table{width:100%;text-align:left;border-collapse:collapse}th,td{border-top:1px solid #335062;padding:10px;vertical-align:top}
th{font-size:13px;color:#afc6d6}td:nth-child(3){font:14px/1.6 monospace}
</style><body><header>OZTAN / GAMEKIT</header>""" + (
        f'<h1>{len(cases)-data["failed"]} passed · {data["failed"]} failed</h1>'
        f'<p>Godot {e(data["engine"])} · {e(data["executions"])} executions</p>'
        + ''.join(blocks) + '</body></html>')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('log', help="UTF-8 CLI output file, or - for stdin")
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    if args.output.suffix.lower() != '.html':
        parser.error("Expected an .html destination")
    raw = sys.stdin.read() if args.log == '-' else Path(args.log).read_text(encoding='utf-8-sig')
    records = [json.loads(line) for line in raw.splitlines() if line.startswith('{')]
    if len(records) != 1:
        parser.error("Expected one JSON summary from the scenario CLI")
    args.output.write_text(render(records[0]), encoding='utf-8')


if __name__ == '__main__':
    main()

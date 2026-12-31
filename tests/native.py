"""Drive the signed UI test build and collect only this run's synthetic output."""

import base64
import datetime
import html
import os
from pathlib import Path
import plistlib
import subprocess
import sys
import uuid

APP = Path("build/Check/UI/Abacus UI Tests.app/Contents")
STATES = ("first-launch", "dashboard", "history", "editor", "validation", "review")
IMAGES = [f"{state}-{layout}-{theme}" for state in STATES
          for layout in ("narrow", "wide") for theme in ("light", "dark")]


def command(*args):
    return subprocess.check_output(args, text=True, timeout=30).strip()


def launch(phase, env, output):
    start = datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    proc = subprocess.Popen([APP / "MacOS/AbacusApp", "-AppleLocale", "en_US", "-AppleLanguages", "(en)"],
                            env=dict(env, ABACUS_PHASE=phase), stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    timed_out = False
    try:
        stdout, stderr = proc.communicate(timeout=120)
    except subprocess.TimeoutExpired:
        proc.kill()
        stdout, stderr = proc.communicate()
        timed_out = True

    lines = []
    for line in stdout.decode(errors="replace").splitlines():
        if line.startswith("PNG "):
            _, name, data = line.split(" ", 2)
            if name not in IMAGES:
                raise ValueError(f"Unexpected capture {name}")
            (output / f"{name}.png").write_bytes(base64.b64decode(data, validate=True))
        else:
            lines.append(line)
            print(line)
    (output / f"{phase}.log").write_text("\n".join(lines))
    diagnostics = stderr.decode(errors="replace")
    predicate = (f'processIdentifier == {proc.pid} AND (messageType IN {{"error","fault"}} '
                 'OR eventMessage CONTAINS[c] "warning" OR subsystem == "com.apple.runtime-issues")')
    try:
        diagnostics += command("/usr/bin/log", "show", "--start", start, "--style", "compact",
                               "--predicate", predicate)
    except subprocess.SubprocessError:
        diagnostics += "Could not query unified log for the test process"
        raise
    finally:
        (output / f"{phase}-diagnostics.log").write_text(diagnostics)
        print(f"{phase} diagnostics for PID {proc.pid}:\n{diagnostics}")
    if timed_out:
        raise RuntimeError(f"{phase} timed out after 120 s")
    if proc.returncode < 0:
        raise RuntimeError(f"{phase} crashed or was killed by signal {-proc.returncode}")
    if proc.returncode or f"PASS {phase}" not in lines:
        raise RuntimeError(f"{phase} failed or exited early (status {proc.returncode})")


def report(output, info):
    version = info["CFBundleShortVersionString"]
    build = f'Abacus UI Tests {version} · {info["DevRevision"]} · {datetime.datetime.now().astimezone():%F %T %Z}'
    system = command("sw_vers") + "\n" + command("swift", "--version")
    page = f"""<!doctype html><html lang="en"><meta charset="utf-8">
<title>Abacus snapshot review</title>
<style>body {{font:16px system-ui;margin:3vw;color:#182130;background:#f6f8fc}}
section {{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:16px}}
figure {{margin:0}} img {{display:block;max-width:100%;border:1px solid #e1e6ed;margin-bottom:8px}}
@media(max-width:760px) {{section {{grid-template-columns:1fr}}}}</style>
<h1>Abacus snapshot review</h1><p>{html.escape(build)}</p><pre>{html.escape(system)}</pre>
<p>Generated with synthetic data. Visual review pending. Open each image at full size.
Check focus, contrast, clipping, signs and cents against the design system.</p>
<a href="exercise-diagnostics.log">Interaction diagnostics</a> ·
<a href="reopen-diagnostics.log">Relaunch diagnostics</a>"""
    for state in STATES:
        page += f"<h2>{state.replace('-', ' ').title()}</h2><section>"
        for name in IMAGES:
            if name.startswith(state + "-"):
                path = output / f"{name}.png"
                if not path.is_file() or not path.stat().st_size:
                    raise RuntimeError(f"Missing {path}")
                page += (f'<figure><a href="{path.name}"><img src="{path.name}" alt="{name}"></a>'
                         f'<figcaption>{name}</figcaption></figure>')
        page += "</section>"
    (output / "index.html").write_text(page + "</html>")
    print(f"Generated {len(IMAGES)} screenshots. Visual inspection required: {output}/index.html")


def main():
    visual = sys.argv[1] == "test-visual"
    output = Path("build/Verification") / sys.argv[1] / str(uuid.uuid4())
    output.mkdir(parents=True)
    info = plistlib.loads((APP / "Info.plist").read_bytes())
    if info["CFBundleIdentifier"] != "com.mingyexia.abacus.uitests":
        raise RuntimeError("Refusing to launch a non-test bundle")
    env = dict(os.environ, ABACUS_RUN=output.name, ABACUS_VISUAL=str(int(visual)))
    print(f"Native results: {output}")
    launch("exercise", env, output)
    launch("reopen", env, output)
    if visual:
        report(output, info)


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        sys.exit(f"FAILED: {error}. Remaining checks skipped.")

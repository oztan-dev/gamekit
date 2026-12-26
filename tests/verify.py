"""Local CI entry point. Requires Godot 4.8 and the Python standard library."""
import json
import os
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
ENGINE = os.getenv("GODOT", "godot")
CLI = "res://addons/oztan_gamekit/cli.gd"


def run(*args, code=0):
    p = subprocess.run([ENGINE, "--headless", *args], cwd=ROOT, timeout=90,
                       capture_output=True, encoding="utf-8", errors="replace")
    log = p.stdout + p.stderr
    if p.returncode != code or "ERROR:" in log or "SCRIPT ERROR" in log:
        raise SystemExit(f"Unexpected exit {p.returncode} for {args}\n{log}")
    return p.stdout


def require(value, message):
    if not value:
        raise SystemExit(message)
    print("PASS", message)


def report(*args, code=0):
    output = run("-s", CLI, "--", *args, code=code)
    return json.loads(next(line for line in output.splitlines() if line.startswith("{")))


if __name__ == "__main__":
    run("--editor", "--quit")
    print("PASS editor import")
    clean = report("--builtin", "--repeat=100")
    require(clean["failed"] == 0 and len(clean["cases"]) == 16 and
            clean["executions"] == 1600, "16 cases x 100")
    broken = report("--case=01", "--faulty", code=1)["cases"][0]
    require(broken["first_failure"] == 3 and broken["steps"][2]["actual"]["balance"] == 120,
            "failure at step 3, balance 120")
    for option in ["--case=00", "--repeat=0", "--repeat=1001", "--invalid"]:
        run("-s", CLI, "--", option, code=2)
    print("PASS invalid arguments")
    for script, marker in [
        ("examples/stamps", '"passed":true'),
        ("tests/provider", "Provider failures: 0"),
        ("tests/lab", "Lab failures: 0"),
        ("demo/test_demo", "Lantern Post disk recovery OK"),
        ("tests/contracts", "failures: 0"),
        ("tests/mutations", "Mutations detected: 5/5"),
        ("tests/panel_test", "Panel smoke test failures: 0"),
        ("tests/restart", "double grant detected"),
    ]:
        out = run("-s", "res://" + script + ".gd")
        require(marker in out, script)
        if script.startswith("tests/"):
            print(out.strip().split("\n\n")[-1])
    run("--quit-after", "5")
    require(report("--repeat=2")["executions"] == 40, "20 project scenarios x 2")
    matrix = report("--matrix")
    require(matrix["executions"] == 144 and matrix["failed"] == 0, "recovery matrix")
    require(report("--simulate") == report("--simulate", "--seed=42"), "repeatable economy")
    require(report("--compare", "--days=5")["first_changed_day"] == 1 and
            not report("--compare", "--price=100")["changed"], "economy divergence")
    for args in [("--matrix", "--builtin"), ("--days=1",), ("--simulate", "--seed=0"),
                 ("--compare", "--days=3651"), ("--faulty", "--case=D01"), ("--matrix", "--matrix")]:
        run("-s", CLI, "--", *args, code=2)
    import sys
    import tempfile
    import zipfile
    sys.path.insert(0, str(ROOT / "tools"))
    from package import build
    from report import render
    broken["title"] = "<script>demo</script>"
    html = render(dict(format=1, cases=[broken], failed=1, executions=1, engine="4.8"))
    require("<script>" not in html and "&lt;script&gt;" in html and "100 → 120" in html,
            "escaped HTML and failure details")
    with tempfile.TemporaryDirectory() as name:
        archive = build()
        require(archive.read_bytes() == build().read_bytes(), "repeatable package")
        with zipfile.ZipFile(archive) as z:
            require(all(n.startswith("addons/oztan_gamekit/") for n in z.namelist()), "addon only")
            z.extractall(name)
        (Path(name) / "project.godot").write_text(
            'config_version=5\n[application]\nconfig/name="GameKitSmoke"\n[editor_plugins]\n'
            'enabled=PackedStringArray("res://addons/oztan_gamekit/plugin.cfg")\n', encoding="utf8")
        run("--path", name, "--editor", "--quit")
        log = run("--path", name, "-s", CLI)
        require(json.loads(log.splitlines()[-1])["executions"] == 16, "clean install")

        # Follow the public quickstart using only the release archive and one file.
        example = (ROOT / "examples/first_provider.gd").read_text(encoding="utf8")
        provider = Path(name) / "first_provider.gd"
        provider.write_text(example, encoding="utf8")
        with (Path(name) / "project.godot").open("a", encoding="utf8") as project:
            project.write('\n[oztan_gamekit]\nprovider="res://first_provider.gd"\n')
        run("--path", name, "--editor", "--quit")
        args = ("--path", name, "-s", CLI, "--", "--case=W01")
        ok = json.loads(run(*args).splitlines()[-1])["cases"][0]
        require(ok["passed"] and [s["actual"]["balance"] for s in ok["steps"]]
                == [100, 100, 120, 120], "first provider installed in clean project")
        provider.write_text(example.replace("if receipts.has(receipt):", "if false:"), encoding="utf8")
        bad = json.loads(run(*args, code=1).splitlines()[-1])["cases"][0]
        require(bad["first_failure"] == 2 and bad["steps"][1]["actual"]["balance"] == 120,
                "first provider detects a duplicate receipt at step 2")

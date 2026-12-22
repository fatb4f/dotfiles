"""Offline integration checks. All source mutations run on disposable copies."""
import copy
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from typing import get_args

from generated import PublicName
from project import ROOT, REPO, cue, project, require, resolve_cue


def reject(args, diagnostic, *, data=None, cwd=ROOT):
    r = subprocess.run(args, cwd=cwd, text=True, capture_output=True,
                       input=json.dumps(data) if data is not None else None)
    require(r.returncode > 0 and diagnostic in r.stderr and "panic:" not in r.stderr,
            f"expected {diagnostic!r} from {args}, got {r.returncode}: {r.stderr}")


def export(package, expression):
    return json.loads(cue("export", package, "-e", expression))


def check():
    cue_bin = resolve_cue()
    print(cue("version").splitlines()[0])
    cue("fmt", "--check", "--files", ".")
    cue("vet", "-c", "./...")
    project(ROOT)
    catalog = export(".", "contract")
    require(tuple(catalog["exports"]) == get_args(PublicName), "Python projection drift")
    require(export(".", "#Build(#Architecture)") == catalog, "build mismatch")
    require(export(".", '#Resolve(#Architecture, "#Build")')["signature"] == "#BuildFn",
            "lookup mismatch")
    cue("vet", "-c", ".", "-d", "#Contract", "json:", "-", source=json.dumps(catalog))
    print("PASS  public API, generated projections, round trip")

    bad = [
        ("duplicate", lambda m: m["model.cue"].append(m["build.cue"][0]), "UniqueItems"),
        ("wrong signature", lambda m: m["build.cue"][2].update(signature="#Contract"), "_functions"),
        ("missing signature", lambda m: m["build.cue"][2].pop("signature"), "signature"),
        ("traversal", lambda m: m.update({"../bad.cue": m.pop("model.cue")}), "field not allowed"),
        ("no registry", lambda m: m.pop("architecture.cue"), "architecture.cue"),
        ("missing root", lambda m: m["architecture.cue"].pop(), "_registry"),
        ("empty fragment", lambda m: m.update({"blank.cue": []}), "length"),
        ("private export", lambda m: m["model.cue"][0].update(name="_secret"), "name"),
        ("extra field", lambda m: m["model.cue"][0].update(unexpected=True), "field not allowed"),
        ("blank doc", lambda m: m["model.cue"][0].update(doc=" "), "doc"),
        ("no functions", lambda m: [m.pop(k) for k in list(m) if any(e["kind"] == "function" for e in m[k])], "MinItems"),
    ]
    for label, mutate, diagnostic in bad:
        spec = copy.deepcopy(catalog["module"])
        mutate(spec["modules"])
        reject([cue_bin, "vet", "-c", ".", "-d", "#Module", "json:", "-"],
               diagnostic, data=spec)

    for key, value in [("owners", {"#Build": "wrong.cue"}),
                       ("exports", list(reversed(catalog["exports"])))]:
        reject([cue_bin, "vet", "-c", ".", "-d", "#Contract", "json:", "-"],
               key, data={**catalog, key: value})

    calls = [
        (".", '#Resolve(#Architecture, "#Unknown")', "#Unknown"),
    ]
    for package, expr, diagnostic in calls:
        reject([cue_bin, "export", package, "-e", expr], diagnostic)
    print(f"PASS  {len(bad)} invalid registries, 2 forged indexes, {len(calls)} invalid call rejected")

    mutations = [
        ("modules/unknown.cue", "package modules\n", "fragment inventory differs"),
        ("modules/model.cue", "\n#Extra: int\n", "public names differ"),
        ("main.cue", "\n#Extra: int\n", "stale projection"),
        ("scripts/generated.py", "\n# stale\n", "stale projection"),
        ("modules/build.cue", None, "must bind its signature"),
    ]
    with tempfile.TemporaryDirectory() as tmp:
        for i, (filename, extra, diagnostic) in enumerate(mutations):
            repo = Path(tmp) / str(i)
            dest = repo / ROOT.relative_to(REPO)
            shutil.copytree(REPO / "cue.mod", repo / "cue.mod")
            for folder in ("modules", "scripts"):
                shutil.copytree(ROOT / folder, dest / folder)
            shutil.copyfile(ROOT / "main.cue", dest / "main.cue")
            path = dest / filename
            if extra is None:
                path.write_text(path.read_text().replace("#BuildFn & _build", "_build"))
            else:
                with path.open("a") as f:
                    f.write(extra)
            reject([sys.executable, "-B", "scripts/project.py"], diagnostic, cwd=dest)
    print(f"PASS  {len(mutations)} drift cases rejected")


if __name__ == "__main__":
    check()

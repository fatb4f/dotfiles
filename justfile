export CUE_BIN := env_var_or_default("CUE_BIN", `command -v cue 2>/dev/null || printf '%s/.local/share/go/bin/cue' "$HOME"`)
cue := CUE_BIN

tree:
    python3 -I .admin/contracts/tree/check.py --cue {{cue}}

vet:
    #!/usr/bin/bash
    set -euo pipefail
    mapfile -t cue_files < <(find .admin/contracts -name '*.cue' | sort)
    {{cue}} fmt --check --files "${cue_files[@]}"
    for pkg in .admin/contracts/*/ .admin/contracts/*/modules/ .admin/contracts/agy/swarm/ .admin/contracts/implementation/schema/; do
        if compgen -G "${pkg}*.cue" >/dev/null; then
            {{cue}} vet -c "./${pkg%/}"
            if [ "${pkg%/}" != ".admin/contracts/foundation" ] && [ "${pkg%/}" != ".admin/contracts/implementation/schema" ]; then
                {{cue}} eval --out json "./${pkg%/}" >/dev/null
            fi
        fi
        if [ -d "${pkg}fixtures/positive" ]; then
            {{cue}} vet -c "./${pkg}fixtures/positive"
            {{cue}} eval --out json "./${pkg}fixtures/positive" >/dev/null
        fi
    done
    neg_count=0
    for neg in .admin/contracts/*/fixtures/negative/*/; do
        [ -d "$neg" ] || continue
        neg_count=$((neg_count + 1))
        if {{cue}} vet -c "./${neg%/}" >/dev/null 2>&1; then
            printf 'ERROR: negative fixture unexpectedly passed: %s\n' "$neg" >&2
            exit 1
        fi
    done
    printf 'vet summary: negative fixtures rejected=%d\n' "$neg_count"
    tmpdir="$(mktemp -d)"
    trap 'rm -rf "$tmpdir"' EXIT
    {{cue}} export ./.admin/contracts/session -e 'artifacts' | python3 -I -c '
    import json, pathlib, sys
    out = pathlib.Path(sys.argv[1])
    for a in json.load(sys.stdin):
        if a["relPath"] in (".local/bin/app2unit", ".local/bin/fuzzel-pane"):
            (out / pathlib.Path(a["relPath"]).name).write_text(a["contents"], encoding="utf-8")
    ' "$tmpdir"
    {{cue}} export ./.admin/contracts/wezterm -e 'artifacts' | python3 -I -c '
    import json, pathlib, sys
    out = pathlib.Path(sys.argv[1])
    for a in json.load(sys.stdin):
        if a["relPath"] == ".local/bin/term-git-mcp":
            (out / pathlib.Path(a["relPath"]).name).write_text(a["contents"], encoding="utf-8")
    ' "$tmpdir"
    dash -n "$tmpdir/app2unit"
    shellcheck -s dash "$tmpdir/app2unit"
    bash -n "$tmpdir/fuzzel-pane"
    shellcheck "$tmpdir/fuzzel-pane"
    dash -n "$tmpdir/term-git-mcp"
    shellcheck "$tmpdir/term-git-mcp"

build:
    python3 -I .admin/contracts/projector/deploy.py --cue {{cue}} --build

check-generated:
    python3 -I .admin/contracts/projector/deploy.py --cue {{cue}} --check-generated

check:
    python3 -I .admin/contracts/projector/deploy.py --cue {{cue}} --check

xdg-audit:
    python3 -I .admin/contracts/projector/deploy.py --cue {{cue}} --check-orphans

deploy:
    python3 -I .admin/contracts/projector/deploy.py --cue {{cue}} --apply --retire-zsh

agy-check:
    python3 -I .admin/contracts/agy/check_live.py --cue {{cue}}

system-check:
    {{cue}} cmd verify ./.admin/contracts/system

tree-test:
    python3 -I -m unittest discover -s .admin/contracts/tree -p 'test_*.py' -v

projector-test:
    python3 -I -m unittest discover -s .admin/contracts/projector -p 'test_*.py' -v

hooks-check:
    python3 -B .admin/contracts/hooks/scripts/project.py

template-check:
    python3 -B .admin/contracts/template/scripts/check.py

schema-check:
    python3 -B .admin/contracts/implementation/schema/check.py

test-hooks:
    uv run --frozen --group test pytest tests/hooks -v

ci: tree vet tree-test projector-test hooks-check template-check schema-check check-generated test-hooks

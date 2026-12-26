cue := "/home/_404/.local/share/go/bin/cue"

tree:
    python3 -I .admin/contracts/tree/check.py --cue {{cue}}

vet:
    #!/usr/bin/bash
    set -euo pipefail
    mapfile -t cue_files < <(find .admin/contracts -name '*.cue' | sort)
    {{cue}} fmt --check --files "${cue_files[@]}"
    for pkg in .admin/contracts/*/; do
        if compgen -G "${pkg}*.cue" >/dev/null; then
            {{cue}} vet -c "./${pkg%/}"
            if [ "${pkg%/}" != ".admin/contracts/foundation" ]; then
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
    dash -n "$tmpdir/app2unit"
    shellcheck -s dash "$tmpdir/app2unit"
    bash -n "$tmpdir/fuzzel-pane"
    shellcheck "$tmpdir/fuzzel-pane"

build:
    python3 -I .admin/contracts/projector/deploy.py --cue {{cue}} --build

check:
    python3 -I .admin/contracts/projector/deploy.py --cue {{cue}} --check

deploy:
    python3 -I .admin/contracts/projector/deploy.py --cue {{cue}} --apply --retire-zsh

agy-check:
    python3 -I .admin/contracts/agy/check_live.py --cue {{cue}}

# dotfiles

Contract-driven personal dotfiles and host-administration repository powered by **CUE v0.18.1** (`@experiment(functions)`), stdlib Python atomic projection, and Antigravity `host-admin` workflow hooks.

## Architecture

```text
.admin/contracts/ (CUE v0.18.1)
  ├── projector/deploy.py ──▶ dist/ (files/, manifest.json, SHA256SUMS)
  │                       ├──▶ generated/actions.json
  │                       └──▶ docs/binds.md
  └── hooks/scripts/project.py ──▶ .agents/hooks.json & swarm_guard.py
                               ├──▶ src/host_admin/modules/hooks_models.py
                               └──▶ .admin/contracts/hooks/build/telemetry/*.yaml
```

- **CUE contracts** define, validate, and render all managed dotfiles artifacts, external compositor actions (Pinnacle), bindings documentation, and hook policies.
- **`deploy.py`** exports the projector manifest, verifies generated artifact parity, checks live `$HOME` drift read-only, and deploys atomically with `0700` backups.
- **`src/host_admin/`** provides the `host-admin` CLI used by `.agents/hooks.json` to enforce Antigravity `workflow-gate` rules.

## Repository Layout

| Path | Purpose |
|---|---|
| `.admin/contracts/` | Authoritative CUE v0.18.1 domain contracts (`foundation`, `session`, `shell`, `wezterm`, `passage`, `connectivity`, `projector`, `tree`, `agy`, `hooks`, `template`, `implementation/schema`) |
| `dist/` | Projected managed dotfiles (`files/`, `manifest.json`, `SHA256SUMS`) |
| `generated/` | Projected external action catalog (`actions.json`, `desktop.external-actions/v1`) |
| `docs/` | Generated bindings reference (`binds.md`) and workflow/tooling docs |
| `editors/` | Plain tracked editor reference configs (`editors/nvim/`, `editors/helix/`) |
| `src/host_admin/` | Python `host-admin` workflow-gate hook runner (`uv`-managed) |
| `tests/hooks/` | Pytest unit, FSM replay, and `swarm_guard` test suite |
| `.agents/` | Projected Antigravity hooks (`hooks.json`, `hooks/swarm_guard.py`, `hooks/run-hook.sh`) |
| `cue.mod/` | CUE module root (`dotfiles.local/admin@v0`) |
| `justfile` | Operator CLI for validation, builds, checks, tests, and deployment |
| `.github/workflows/` | Offline CI workflow (`cue-contracts.yml`) mirroring `just ci` |

## Prerequisites & Toolchain

- **CUE**: `v0.18.1` (required for `@experiment(functions)`); resolved via `$CUE_BIN`, `cue` on `PATH`, or `~/.local/share/go/bin/cue`
- **Python**: `>=3.14,<3.15`
- **uv**: `0.14.0` (manages `.venv` for `host-admin` and `tests/hooks`)
- **just**: task runner
- **Shell linters**: `dash`, `bash`, `shellcheck`

Bootstrap the Python test and hook environment:

```bash
uv sync --frozen --group test
```

## Common Workflows

| Command | Description |
|---|---|
| `just ci` | Full offline CI gate (`tree`, `vet`, `tree-test`, `hooks-check`, `template-check`, `schema-check`, `check-generated`, `test-hooks`) |
| `just tree` | Enforce worktree layout contract (`.admin/contracts/tree/main.cue`) |
| `just vet` | Check CUE formatting, `cue vet -c`, positive/negative fixtures, and shellcheck/syntax on projected scripts |
| `just build` | Export CUE manifest to `dist/`, `generated/actions.json`, and `docs/binds.md` |
| `just check-generated` | Read-only verification that `dist/`, `generated/actions.json`, and `docs/binds.md` match fresh CUE export |
| `just check` | Read-only drift check comparing live `$HOME` against `dist/` |
| `just agy-check` | Read-only drift check comparing live Antigravity settings against `.admin/contracts/agy` |
| `just deploy` | Build, back up live drift to `~/.local/state/dotfiles/backups/<UTC>/`, atomically install to `$HOME`, and retire legacy zsh tombstones |
| `just tree-test` | Run unit tests for `.admin/contracts/tree/check.py` |
| `just hooks-check` | Verify CUE hook projections (`.agents/hooks.json`, `swarm_guard.py`, `hooks_models.py`, Weaver YAML) |
| `just template-check` | Run `.admin/contracts/template` positive and adversarial checks |
| `just schema-check` | Run `.admin/contracts/implementation/schema` positive and adversarial checks |
| `just test-hooks` | Run `uv run --frozen --group test pytest tests/hooks -v` |

Cross-repository hook projection (for enrolled sibling repositories):

```bash
python3 -B .admin/contracts/hooks/scripts/project.py \
  --target pinnacle-desktop \
  --dest-repo ../pinnacle-desktop \
  --write
```

## Deployment & Backup Model

1. **Build**: `just build` exports the CUE projector manifest atomically into `dist/`, `generated/actions.json`, and `docs/binds.md`.
2. **Inspect**: `just check` and `just agy-check` compare live `$HOME` targets read-only without mutating anything.
3. **Apply**: `just deploy` (`deploy.py --apply --retire-zsh`) backs up every modified or retired live target under `0700` `~/.local/state/dotfiles/backups/<UTC>/` and writes replacements via `fsync` + atomic `os.replace`.
4. **Unmanaged boundaries**: `deploy.py` refuses to target `.passage`, `.mullvad-browser/native-messaging-hosts`, `fish_variables`, `.config/{nvim,helix,hypr,pinnacle-desktop,zsh}`, `.zshenv`, `.zprofile`, and `.zshrc`.

## Testing & CI Parity

`.github/workflows/cue-contracts.yml` runs the exact offline `just ci` target on `ubuntu-latest` with pinned CUE `v0.18.1`, `uv` `0.14.0`, Python `3.14`, `just`, `dash`, and `shellcheck`. Running `just ci` locally guarantees full CI parity.

# Dotfiles Agent Workflow

## Scope & Authority Order

These instructions govern all work in this repository.

```text
.admin/contracts/ (CUE v0.18.1 schemas, properties, fixtures)
  -> projected outputs (dist/, generated/actions.json, docs/binds.md,
                        .agents/hooks.json,
                        src/host_admin/modules/hooks_models.py,
                        .admin/contracts/hooks/build/telemetry/*.yaml)
  -> runtime adapters (.admin/contracts/projector/deploy.py, src/host_admin/)
  -> live $HOME (explicit user-initiated `just deploy` only)
```

Never hand-edit generated or projected outputs. Edit the authoritative `.admin/contracts/` CUE source, regenerate (`just build` or `python3 -B .admin/contracts/hooks/scripts/project.py --write`), and verify parity.

## Worktree Contract & Layout Invariants

Enforced by `.admin/contracts/tree/main.cue` and `just tree`:

- All `.cue` files must live under `.admin/contracts/<kebab-name>/...` or `cue.mod/module.cue`.
- Top-level `contracts/`, `chezmoi/`, `shell-wrap/`, and `.codex/` are **forbidden**.
- Excluded non-source prefixes: `.git/`, `.venv/`, `.pytest_cache/`, `.ruff_cache/`, `dist/`, `generated/`.
- Managed deployment (`deploy.py`) enforces `FORBIDDEN_PREFIXES` and never writes to unmanaged `$HOME` surfaces: `.passage`, `.mullvad-browser/native-messaging-hosts`, `fish_variables`, `.config/nvim`, `.config/helix`, `.config/hypr`, `.config/pinnacle-desktop`, `.zshenv`, `.zprofile`, `.zshrc`, `.config/zsh`.
- `editors/nvim/` and `editors/helix/` hold plain tracked editor reference configurations (not projected into `dist/`).

## Swarm & Hook Governance

Enforced by the `agy-admin` plugin (`.agents/plugins.json`), `.admin/contracts/agy/swarm/profile.cue`, and `.admin/contracts/hooks/`:

- **Single writer per worktree**: `maxConcurrentWritersPerWorktree: 1` (never run overlapping writers on the same worktree).
- **Swarm & turn limits**: `maxSubagents: 3`, `maxTurnInvocations: 25`, `maxSwarmSteps: 80` (enforced by `agy-admin`).
- **Blocked models**: `claude-opus` and `claude-sonnet` variants are denied by `agy-admin`.
- **Blocked roles**: `monitor`, `poller`, and `watcher` subagent roles/names are denied.
- **Bounded reads**: unbounded `read_file` calls on text files over 32 KiB are automatically capped to 300 lines.
- **Workflow gate FSM**: `src/host_admin` enforces the 6-gate progression `lint -> precommit -> pr -> review -> merge -> prune` via `.agents/hooks.json` and `.agents/hooks/run-hook.sh` (which resolves `.venv/bin/host-admin` with git worktree fallback and fails closed on `PreToolUse`).
- **Hook projection**: `.admin/contracts/hooks/scripts/project.py` checks/projects `.agents/hooks.json` (`workflow-gate`), `src/host_admin/modules/hooks_models.py`, and Weaver telemetry YAML.

## Change & Qualification Gate

Before reporting completion, run the full offline CI gate:

```bash
just ci
```

`just ci` executes: `tree`, `vet` (format check, `cue vet -c` across all domain and nested packages, positive/negative fixtures, `dash`/`bash`/`shellcheck` checks on projected scripts), `tree-test`, `hooks-check`, `template-check`, `schema-check`, `check-generated` (strict read-only parity of `dist/`, `generated/actions.json`, `docs/binds.md`), and `test-hooks` (`uv run --frozen --group test pytest tests/hooks -v`).

Read-only live-host drift inspection:

```bash
just check
just agy-check
```

**Never run `just deploy` or mutate `$HOME`, `/etc`, or `/usr/local` without explicit user confirmation** (`dryRunDefault: true`, `automaticDeletion: false`).

## Privacy & Safety

- Never commit `.passage` secrets, `~/.local/state/*`, rollout transcripts, or hardcoded `/home/<user>/...` paths into git.
- Never decrypt real Passage entries or read beyond line 1 of `~/.passage/identities` during automated checks.
- Keep commits and patches free of local credentials, host-specific state, and untracked temporary files.

# Shared Python construct completions and pydoc/Rich stdlib explorer plan

## Summary

- Keep the completion-only Python LSP portion unchanged.
- Replace the custom reflection and report framework with a thin `pydoc` +
  Rich CLI.
- Add separate historical and runtime module catalogs backed by the locked
  `stdlibs` package and CPython.
- Preserve the Python learning repository's current no-LSP gate.

## Implementation changes

### Construct completion provider

- Implement the dependency-free `python-constructs-ls` stdio server and a
  versioned TOML catalog containing the 15 agreed static snippets: `fn`,
  `afn`, `cls`, `dc`, `proto`, `enum`, `prop`, `cm`, `gen`, `fixture`,
  `param`, `match`, `try`, `main`, and list `comp`.
- Return snippet completions only for an indented partial or exact trigger on
  an otherwise blank line. Preserve indentation, use stable low-priority
  ordering, and provide `$0` as the final tabstop.
- Configure Helix and Neovim through dotfiles. Keep
  `/home/_404/src/python` excluded: its project-local Helix
  `language-servers = []` remains unchanged, while Neovim declines activation
  when `curriculum/sequence.json` identifies the learning repository.
- Exclude imports, AST-aware generation, code actions, diagnostics, and `.pyi`
  generation from this slice.

### Explorer environment and commands

- Add an `explorer` dependency group in `/home/_404/src/python` containing
  `rich>=14,<15` and `stdlibs>=2026.2.26,<2027`; update `uv.lock`.
- Add `just sync-explorer` for explicit locked installation. Explorer recipes
  use `uv run --frozen --no-sync --group explorer` so the optional dependency
  boundary remains visible.
- Implement one composition CLI behind these recipes:
  - `just py-stdlib <dotted-name>` resolves with `pydoc.locate()` and renders
    plain pydoc documentation.
  - `just py-stdlib <dotted-name> --inspect` calls Rich inspection with public
    attributes, values, docs, signatures, and `methods=True`.
  - `just py-stdlib <dotted-name> --all` calls Rich inspection with `all=True`,
    including private and dunder members.
  - `just py-stdlib search <query>` delegates to `pydoc.apropos()`.
- Keep `python -m pydoc -b` as the documented native browser rather than
  wrapping its server lifecycle.

### Orthogonal catalogs

- `just stdlibs <top-level-module>` queries every locked
  `stdlibs.KNOWN_VERSIONS` snapshot and reports membership versions and
  contiguous spans.
- Label derived boundaries `first-known` and `last-known`, never "introduced"
  or "removed". Include the installed `stdlibs` package version and its
  earliest available Python release as provenance.
- `just stdlib-list` lists the active interpreter's sorted
  `sys.stdlib_module_names`.
- `just stdlib-list --version <major.minor>` lists the locked `stdlibs`
  cross-platform catalog for that release.
- `just stdlib-list --children <package>` resolves the current-runtime package
  and lists immediate submodules through `pkgutil.iter_modules()`.
- Support `--public` to exclude underscore-prefixed names. Reject dotted names
  from historical lookup because the `stdlibs` dataset authorizes top-level
  membership only.
- Keep catalog output textual and terminal-oriented. Deterministic JSON reports
  and a custom object schema are excluded from v1.

## Public interfaces and failure behavior

- `python-constructs-ls`: LSP over stdin and stdout.
- Explorer recipes: `py-stdlib`, `stdlibs`, `stdlib-list`, and
  `sync-explorer`.
- Missing dotted objects, unknown catalog versions, non-package `--children`
  subjects, and invalid option combinations return nonzero status with concise
  stderr diagnostics.
- Unavailable documentation, signatures, or values use native pydoc and Rich
  behavior rather than manufactured placeholders.
- Historical catalog membership remains distinct from actual importability on
  the active platform.

## Validation

- Run the LSP unit tests for protocol framing, catalog validation, lifecycle,
  full document synchronization, indentation, snippet fields, Unicode, and
  stdout purity.
- Parse the Helix TOML, run `stylua --check`, and run the existing headless
  Neovim configuration check.
- Test nested resolution and documentation for `pathlib.Path.read_text`.
  Verify that `--inspect` and `--all` select the intended Rich options.
- Patch `pydoc.apropos()` in unit tests to verify search delegation without a
  full environment scan.
- Verify known catalog boundaries such as `pathlib`, `graphlib`, and `tomllib`,
  plus an absent name and invalid release.
- Verify runtime module output is sorted, `--public` filtering works, and
  `email` child discovery includes known submodules.
- In `/home/_404/src/python`, run the focused pytest, Ruff, and ty checks, then
  `just verify` to confirm the frozen curriculum remains unchanged.
- Manually accept `dc` in Helix and Neovim outside the learning repository and
  verify tabstop traversal. Confirm neither client activates the provider
  inside the gated learning repository.

## Assumptions

- `just` remains the learning repository's public command contract; no
  globally installed `py-stdlib` executable is added.
- Rich and `stdlibs` remain opt-in through the `explorer` group rather than
  entering the default development environment.
- The `stdlibs` package is a versioned historical claim source, while
  `sys.stdlib_module_names` and `pkgutil` describe the active interpreter.
- TOML is used for the snippet catalog because the server can load it with
  Python's standard library.
- Import-dependent snippets leave imports to the user or semantic Python
  server.
- Existing dirty dotfiles changes and untracked Python intelligence plans
  remain untouched.
- No `.codex/codex-profile` files change, so its contract and qualification
  gates are not applicable.

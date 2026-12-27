# Neovim System Tooling

LazyVim manages Neovim plugins (`mason.nvim` is disabled in `editors/nvim/lua/plugins/system-tooling.lua`). Language servers, linters, and formatters are installed outside Neovim on the host.

## Shell Environment

Bash login startup (`.bash_profile`, `.bashrc`) and Fish (`~/.config/fish/conf.d/00-env.fish`) load `environment.d` variables and keep `GOBIN` (`${XDG_DATA_HOME:-$HOME/.local/share}/go/bin`) and `~/.local/bin` on `PATH`.

## Active Neovim Language Servers & Formatters

### CUE (pinned `v0.18.1`, `@experiment(functions)`)

`editors/nvim/lua/plugins/lang-cue.lua` invokes `~/.local/share/go/bin/cue` for both `cue lsp serve` and `nvim-lint`:

```bash
export GOBIN="${GOBIN:-${XDG_DATA_HOME:-$HOME/.local/share}/go/bin}"
mkdir -p "$GOBIN"
go install cuelang.org/go/cmd/cue@v0.18.1
cue version
```

### Python (`uv`, `ruff`, `ty`)

`editors/nvim/lua/plugins/lang-python.lua` launches `ruff` and `ty` via `uv` and uses `uv.nvim` (`uv run --frozen --no-sync python`):

```bash
uv --version
```

### Lua (`stylua`, `selene`)

Configuration files live directly at `editors/nvim/.stylua.toml`, `editors/nvim/.selene.toml`, and `editors/nvim/.luarc.json`.

### Bash (`bashls`)

`editors/nvim/lua/plugins/system-tooling.lua` runs `bash-language-server` via `bunx --bun --no-install`:

```bash
bun add -g bash-language-server
```

### Go (`gopls`)

`gopls` is configured with `mason = false` in `editors/nvim/lua/plugins/system-tooling.lua`:

```bash
export GOBIN="${GOBIN:-${XDG_DATA_HOME:-$HOME/.local/share}/go/bin}"
mkdir -p "$GOBIN"
go install golang.org/x/tools/gopls@latest
```

## Optional Host-Level Tooling

Additional CLI formatters/linters not directly pinned by `editors/nvim/lua/plugins/`:

- **Go**: `sudo pacman -S --needed golangci-lint` and `go install github.com/go-delve/delve/cmd/dlv@latest mvdan.cc/gofumpt@latest golang.org/x/tools/cmd/goimports@latest`
- **Rust**: `rustup component add rust-analyzer rustfmt clippy`
- **Web/Docs**: `bun add -g prettier`

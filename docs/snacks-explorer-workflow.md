# Snacks Explorer Project Workflow

## Core invariant

```text
WezTerm owns project/session topology and terminal pane lifecycle.
Neovim owns editor-local file exploration through Snacks explorer.
WezTerm native actions own terminal pane focus and resize mechanics.
`~/.config/projects.seed` is the curated project catalog shared by WezTerm and Neovim.
```

## Authority matrix

| Surface | Owns | Must not own |
|---|---|---|
| WezTerm project registry | Project identity, roots, cwd, and editor env | Editor buffer state |
| WezTerm sessionizer | Workspace selection and `SwitchToWorkspace` | Neovim project topology |
| Shared project seed | Curated project membership and order | Workspace or editor-session lifecycle |
| Neovim Snacks project picker | Editor-local project directory and session restore | WezTerm workspace selection |
| WezTerm native pane actions | Split, close, zoom, select, focus, and resize terminal panes | Launching project applications |
| Neovim Snacks explorer | Editor-local file browsing, reveal, preview, filesystem operations | WezTerm project/session selection |
| Neovim smart-splits | Editor-local split navigation and resize, with `multiplexer_integration = "wezterm"` edge crossing into WezTerm panes | Project/session topology or terminal pane lifecycle |

## Request flow

| User action | Route | Expected result |
|---|---|---|
| `Alt+s` sessionizer | WezTerm sessionizer | Project workspace selected or spawned |
| `<leader>fp` | Snacks project picker | Seeded editor project selected; home is excluded |
| `Ctrl+Shift+S` / `Ctrl+Shift+D` | `SplitPane` right / down | A shell pane opens without launching an application |
| `Ctrl+Shift+Z` | `TogglePaneZoomState` | Active pane toggles between zoomed and tiled |
| `Ctrl+Shift+W` | `CloseCurrentPane` | Active pane closes after confirmation |
| `Ctrl+Shift+O` | `PaneSelect` | Visual in-tab pane selection overlay opens with pane IDs |
| `Alt+o` | `InputSelector` | Fuzzy-select any pane across all WezTerm windows and tabs |
| `Alt+Space` | `fuzzel-pane --pane-id <id>` | Launch desktop or terminal app into a split of the active pane |
| `<leader>e` / `<leader>fe` | `Snacks.explorer({ cwd = session_root() })` | Project-root explorer (`TERM_PROJECT_ROOT` fallback `LazyVim.root()`) opens in Neovim |
| `<leader>E` / `<leader>fE` | `Snacks.explorer()` | Current working directory explorer opens in Neovim |
| `Ctrl+Shift+h/j/k/l` | `ActivatePaneDirection` | Focus an adjacent terminal pane |
| `Ctrl+Shift+Alt+h/j/k/l`, then `1…9` | Percentage callback -> `AdjustPaneSize` | Resize by 10%…90% of the active pane width or height |

## Validation commands

```bash
stylua --check editors/nvim
stylua --check dist/files/.config/wezterm/wezterm.lua dist/files/.config/wezterm/modules/*.lua dist/files/.config/wezterm/modules/*/*.lua
nvim --headless -u editors/nvim/init.lua --cmd 'set rtp^=editors/nvim' +qa
```

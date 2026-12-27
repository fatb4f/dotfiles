# WezTerm & Pinnacle Bindings

This is the effective WezTerm and Pinnacle compositor binding set for workspace, window, tab, pane, and system-layer management. It includes configured bindings, active WezTerm defaults, and CUE-derived compositor external actions.

## sessionizer/window

| Binding | Action |
|---|---|
| `Alt+s` | Open the sessionizer. |
| `Alt+p` | Open the Python learning workspace (Helix and a terminal in `~/src/python`). |
| `Alt+9` | Open the fuzzy workspace launcher. |
| `Ctrl+Shift+N` | Open a new window. |
| `Alt+Enter` | Toggle full screen. |
| `Ctrl+Shift+P` | Open the command palette. |
| `Ctrl+Shift+R` | Reload the WezTerm configuration. |
| `Ctrl+Shift+E` | Open the active pane's scrollback in Neovim. |

## tab

| Binding | Action |
|---|---|
| `Ctrl+Shift+T` | Open a new tab. |
| `Ctrl+Tab` | Activate the next tab. |
| `Ctrl+Shift+Tab` | Activate the previous tab. |
| `Ctrl+PageDown` | Activate the next tab. |
| `Ctrl+PageUp` | Activate the previous tab. |
| `Ctrl+Shift+PageDown` | Move the active tab right. |
| `Ctrl+Shift+PageUp` | Move the active tab left. |
| `Ctrl+Shift+1…8` | Activate tab 1…8. |
| `Ctrl+Shift+9` | Activate the last tab. |

`Ctrl+Shift+W` is intentionally assigned to pane close rather than tab close. Closing the last pane in a tab also closes that tab.

## pane

| Binding | Action |
|---|---|
| `Shift+Enter` | Send `Ctrl+j` to the active pane. |
| `Ctrl+Shift+S` | Split right, launching the configured shell. |
| `Ctrl+Shift+D` | Split down, launching the configured shell. |
| `Ctrl+Shift+Z` | Toggle zoom for the active pane. |
| `Ctrl+Shift+W` | Close the active pane after confirmation. |
| `Ctrl+Shift+O` | Open visual in-tab pane selection with pane IDs. |
| `Alt+o` | Fuzzy-select any pane across all WezTerm windows and tabs. |
| `Alt+Space` | Launch `fuzzel-pane` for the active WezTerm pane. |
| `Ctrl+Shift+h/j/k/l` | Activate the pane left/down/up/right. |
| `Ctrl+Shift+Left/Down/Up/Right` | Activate the pane in the arrow direction. |
| `Ctrl+Shift+Alt+h/j/k/l`, then `1…9` | Resize left/down/up/right by 10%…90% of the active pane's current width or height. |

The percentage resize prefix is active for two seconds. Horizontal directions use the pane's column count; vertical directions use its visible row count. An unrecognized follow-up key cancels the pending resize.

## desktop/compositor (Pinnacle)

| Binding | Action |
|---|---|
| `Mod+p` | Pick a password from Passage (`passage-fuzzel`). |
| `Mod+s` | Enter the `system` modal layer (connectivity and audio menus/TUIs; `Escape` exits). |
| `Mod+h` | Focus `eDP-1` (internal display) and move the pointer to it. |
| `Mod+l` | Focus `HDMI-A-1` (external display) and move the pointer to it. |
| `Mod+Shift+h` | Send the active WezTerm pane or window to `eDP-1` (internal display), following focus and moving the pointer. |
| `Mod+Shift+l` | Send the active WezTerm pane or window to `HDMI-A-1` (external display), following focus and moving the pointer. |

## compositor/system (Pinnacle `system` layer)

| Binding | Action |
|---|---|
| `w` | Wi-Fi quick menu. |
| `Shift+w` | Wi-Fi TUI (impala). |
| `b` | Bluetooth quick menu. |
| `Shift+b` | Bluetooth TUI (bluetui). |
| `a` | Audio quick menu. |
| `Shift+a` | Audio mixer TUI (wiremix). |
| `v` | WireGuard VPN TUI. |
| `Escape` | Exit the `system` modal layer. |

Press `Mod+s` to enter the Pinnacle `system` layer, then press one of the keys above.

# WezTerm & Pinnacle Bindings

This is the effective WezTerm and Pinnacle compositor binding set for workspace, window, tab, pane, and system-layer management, plus `rclone` and Google Shared Drive CLI references. It includes configured bindings, active WezTerm defaults, and CUE-derived compositor external actions.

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
| `Mod+Space` | Open the `fuzzel` window switcher across all tags and outputs, switching to the selected window's tag, focusing its output, and raising it. |
| `Mod+1` | Switch to the `terminal` tag on the focused output. |
| `Mod+2` | Switch to the `browser` tag on the focused output. |
| `Mod+Ctrl+1` | Toggle the `terminal` tag on the focused output to view tags together. |
| `Mod+Ctrl+2` | Toggle the `browser` tag on the focused output to view tags together. |
| `Mod+Shift+1` | Move the focused window to the `terminal` tag. |
| `Mod+Shift+2` | Move the focused window to the `browser` tag. |
| `Mod+Tab` | Switch to the previous tag on the focused output. |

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

## rclone (one-way Drive mirror)

| Command | Description |
|---|---|
| `rclone listremotes` | List configured rclone remotes (expected: `gdrive-kernel:`). |
| `rclone lsd gdrive-kernel:` | List top-level pillars on the scoped Drive remote (`kernel/`, `brains/`, `projects/`). |
| `rclone lsf gdrive-kernel:kernel/ --recursive` | List mirrored plain-text files under `kernel/` on Drive. |
| `rclone cat --drive-skip-gdocs gdrive-kernel:kernel/CONTRACTS.sha256` | Read the mirrored `CONTRACTS.sha256` manifest from Drive. |
| `just sync-drive-dry` | Preview the one-way Git -> Drive `rclone` mirror from `~/src/kernel` without modifying Drive. |
| `just sync-drive` | Run `ci` and apply the fail-closed, rate-limited one-way Git -> Drive mirror from `~/src/kernel`. |
| `just verify-drive-parity` | Verify SHA-256 parity between `CONTRACTS.sha256` and Drive mirrors from `~/src/kernel`. |

Mirror guardrails in `~/src/kernel/scripts/sync_drive.sh`: `--tpslimit 4 --tpslimit-burst 8 --drive-pacer-min-sleep 100ms --drive-pacer-burst 50 --fast-list --drive-skip-gdocs`. Drive-only pillars (`brains/`, `projects/`) are never modified.

## shared drive (`gdrive readonly`)

| Command | Description |
|---|---|
| `gdrive readonly shared-drives` | List Google Shared Drives accessible to the signed-in account. |
| `gdrive readonly ls --max 50` | List root Drive files (bounded to 50 items; omit `--max` for unlimited). |
| `gdrive readonly ls FOLDER_ID --max 50` | List items inside a Drive folder (bounded to 50 items). |
| `gdrive readonly tree FOLDER_ID` | Display the recursive folder tree for a Drive folder. |
| `gdrive readonly search --name-contains "QUERY"` | Search Drive files by name. |
| `gdrive readonly info FILE_ID` | Show metadata for a Drive file or folder. |
| `gdrive readonly url FILE_ID` | Print the web URL for a Drive file or folder. |
| `gdrive readonly export FILE_ID out.md --format md` | Export a Google Doc to Markdown (`pdf`, `docx`, `txt`, `md`, `html`). |
| `gdrive readonly download FILE_ID --out path` | Download a file without converting it. |
| `gdrive readonly audit-permissions FOLDER_ID` | Recursively audit sharing permissions under a folder. |
| `gdrive readonly quota` | Show Drive storage quota usage. |

Under `gdriveMode: "readonly-only"` (enforced by `agy-admin`), use `gdrive readonly` exclusively and do not run `gdrive mutate`.

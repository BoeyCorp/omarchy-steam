# Steam for Omarchy

A bar widget for the Omarchy shell. It shows a quick-launch list of the
games and apps that are installed in your local Steam library.

The plugin reads the Steam `appmanifest_*.acf` files directly, so the list
works while Steam is closed. It finds all Steam library folders, including
the Flatpak Steam install.

![The Steam popup on the Omarchy bar, with two installed games](assets/preview.png)

## Install

```bash
ln -s ~/Projects/omarchy-steam ~/.config/omarchy/plugins/boeycorp.steam
omarchy-shell shell rescanPlugins
omarchy plugin enable boeycorp.steam
```

## Controls

| Input | Action |
|---|---|
| Left-click icon | Open or close the popup |
| Middle-click icon | Launch the first game in the list |
| Right-click icon | Open the Steam library |
| Click a row | Launch the game |
| `j` / `k`, arrows | Move the cursor |
| `Enter` / `Space` | Launch the selected game |
| `1`–`9` | Launch the game with that number |
| `s` | Open the Steam library |
| `r` | Read the library again |
| `Esc` | Close the popup |

## Settings

Set these in the widget entry in `~/.config/omarchy/shell.json`, or with
`omarchy bar set boeycorp.steam <key> <value>`.

| Key | Default | Description |
|---|---|---|
| `sortBy` | `recent` | `recent` (last played first) or `name` |
| `showTools` | `false` | Show Proton, Steam Linux Runtime and redistributables |
| `maxItems` | `20` | Maximum number of rows |

## IPC

```bash
omarchy-shell boeycorp.steam toggle
omarchy-shell boeycorp.steam refresh
omarchy-shell boeycorp.steam launch 3393110
```

The scanner also works alone: `bin/steam-library [--tools]` prints JSON.

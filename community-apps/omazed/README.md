# Omazed (Omaxian port)

Keeps the [Zed](https://zed.dev) editor's theme in step with the Omarchy theme.
Omazed builds `~/.config/zed/themes/omazed.json` from the active palette
(`~/.local/state/omarchy/current/theme/colors.toml`) and rebuilds it on every
`omarchy-theme-set`.

Port of [APS6/omazed](https://github.com/APS6/omazed) **2.3.0**
(upstream commit `2a3cf40`, full SHA in `.omaxian-upstream-commit`). Upstream's
own notes are in [`README.upstream.md`](README.upstream.md).

Omazed is plain bash: nothing is compiled or downloaded. `omazed`,
`omazed-generator.sh`, `omazed-font.sh`, `omazed-theme.tpl` and `uninstall.sh`
are upstream's files with the patches below. `install.sh` is Omaxian's.

## Omaxian deltas

| Upstream (Omarchy / Hyprland) | This port |
| ----------------------------- | --------- |
| `yay -S omazed` (or upstream `install.sh`), then `omazed setup` | `./install.sh`: same `~/.local/bin` layout, apt deps, then `omazed setup` |
| Installed with Zed by Install → Editor (`omarchy-install-editor-zed`) | Not in the menu; install Zed yourself (below) |
| `omarchy hyprland window transparency` = glassy → `blurred` Zed windows | `detect_window_appearance` always returns `opaque` (`omazed`) |
| Font from `omarchy font current` | `omarchy-font-current` when present, else `fc-match monospace` (`omazed-font.sh`). Omaxian has no font switcher, so the `font-set` hook never fires |
| `uninstall.sh` leaves `~/.config/omarchy/hooks/theme-set.d/omazed` | Also removes it, so theme switches stop calling a missing `omazed` |
| Theme switches run `omarchy-hook theme-set` | Same: Omaxian's `omarchy-theme-set` runs `omarchy-hook` |

## Requirements

- Omaxian with `omarchy-hook` in `$OMARCHY_PATH/bin` (run `./scripts/deploy.sh`
  on an older install). Without it Zed only updates when you run `omazed sync`.
- `jq`, `fontconfig` (from `omaxian.deps.json`), plus bash, awk and GNU grep.
- Zed. It is not packaged in Debian; zed.dev's installer puts `zed` in
  `~/.local/bin`:

  ```bash
  curl -f https://zed.dev/install.sh | sh
  ```

  Omazed writes to `~/.config/zed`, which a Flatpak Zed may not read.

## Install

```bash
./community-apps/omazed/install.sh             # scripts + `omazed setup`
./community-apps/omazed/install.sh --no-setup  # scripts only
./community-apps/omazed/install.sh --skip-apt
```

`omazed setup` writes `~/.config/omarchy/hooks/theme-set.d/omazed` and
`font-set.d/omazed`, generates the theme, and the first time only sets Zed's
`"theme"` to `Omazed` in `~/.config/zed/settings.json`. After that it leaves
your Zed theme choice alone.

## Smoke check

```bash
omazed sync                                   # regenerate now
ls -l ~/.config/zed/themes/omazed.json
ls -l ~/.config/omarchy/hooks/theme-set.d/omazed
omarchy-theme-set <another-theme>             # omazed.json changes; Zed reloads it
```

## Uninstall

```bash
./community-apps/omazed/uninstall.sh
```

Removes the scripts from `~/.local/bin`, `~/.local/share/omazed` and the hooks.
`~/.config/zed/themes/omazed.json` and Zed's `"theme"` setting are left for you
to review.

## License

MIT, see [`LICENSE`](LICENSE).

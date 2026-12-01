# Omamail (Omaxian port)

Native mail and calendar app for Gmail, Outlook, HEY, JMAP and IMAP mailboxes,
with multiple accounts and keyboard navigation.

Port of [huacnlee/omamail](https://github.com/huacnlee/omamail) **0.14.4**
(upstream commit `b7d0566`, full SHA in `.omaxian-upstream-commit`).

Since 0.13 Omamail is a standalone app built with
[NSH](https://nsh.dev), not a shell plugin. This port installs upstream's Linux
release binary (checksum pinned in `install.sh`) and ships a small bar widget
that opens it. It replaces the former `community-plugins/omamail` port.

## Omaxian deltas

| Upstream (Omarchy / Hyprland) | This port |
| ----------------------------- | --------- |
| `curl …/install.sh \| sh` (latest release) | `./install.sh`: pinned release, same `~/.local` layout, apt deps |
| `omarchy plugin add` of the repo for the bar entry | `plugin/` here, copied to `~/.config/omarchy/plugins/omamail/` |
| Bar entry opens the project site when the app is missing | Opens these notes |
| Default mail client: `mailto:` plus `SUPER+SHIFT+E` in `~/.config/hypr/bindings.lua` | `mailto:` works; i3 does not read that file, so add the binds below |
| Theme and font size from Omarchy | Unchanged (`~/.local/state/omarchy/current/`, `shell.toml`) |

## Requirements

- x86_64 or aarch64, glibc 2.39 or newer (Devuan Excalibur / Debian trixie)
- GTK 4.14+ and WebKitGTK 6.0 (in `omaxian.deps.json`)
- A running Secret Service such as `gnome-keyring` for passwords and tokens

## Install

```bash
community-apps/omamail/install.sh
```

Then enable **Omamail** in Settings → Bar if it is not already there.

Omamail offers its own updates and installs them in place. Running
`install.sh` again keeps a copy that is newer than the pin.

### Coming from the 0.12 plugin port

`install.sh` replaces the old plugin with the bar widget, keeping its id, so
the bar entry stays. It also repoints the old `mailto:` registration and
`99-omamail-default-mail.conf` binds at the app. Upstream says accounts and
settings carry over to the new app. The old backend files under `~/.local/share/omamail/`
are left alone.

### Key bindings (optional)

In a file under `~/.config/i3/config.d/`:

```text
bindsym Mod4+Shift+e exec --no-startup-id ~/.local/bin/omamail-app
bindsym Mod4+Shift+Mod1+e exec --no-startup-id ~/.local/bin/omamail-app mailto:
```

## Smoke check

1. `omamail-app` opens a window on i3.
2. Add an account, quit, reopen: the account is still signed in.
3. The bar widget opens the app.
4. `xdg-open mailto:someone@example.com` opens a draft once Omamail is the
   default mail client.
5. Theme switch updates the colours.

## Uninstall

```bash
rm -rf ~/.local/share/omamail/Omamail ~/.config/omarchy/plugins/omamail
rm -f ~/.local/bin/omamail-app ~/.local/share/applications/dev.huacnlee.omamail*.desktop
```

Accounts and settings stay in `~/.config/omamail/`.

## License

MIT (upstream), see `LICENSE`.

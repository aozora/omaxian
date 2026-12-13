# Chezmoi Hound (Omaxian port)

Dotfile drift in the Omaxian bar, for [chezmoi](https://www.chezmoi.io/). Port of
[dadofsambonzuki/chezmoi-hound](https://github.com/dadofsambonzuki/chezmoi-hound)
(upstream commit `0054c80`, plugin version `1.2.2`).

The bar shows a drive icon and one number: managed files edited in `$HOME`, plus uncommitted
paths in the source repo, plus unpushed commits. The panel lists them and can
capture and commit, push, apply the source, ignore a path, or undo one of the
latest commits. An AI agent can suggest the commit message.

![Chezmoi Hound panel](preview.png)

Plugin id: `io.github.dadofsambonzuki.chezmoi-hound` (unchanged). Optional — not
installed by `./deploy.sh`. See [`../README.md`](../README.md) for the catalog
install pattern. The
[upstream README](https://github.com/dadofsambonzuki/chezmoi-hound#readme) covers
the panel and its actions in full.

## Omaxian deltas

| Upstream (Omarchy) | This port |
| ------------------ | --------- |
| Terminal helper called from `/usr/bin` | Found on `PATH`; arguments shell-quoted for the port's helper |
| Sandbox links `/lib64 → usr/lib`, `/sbin → usr/bin` | `usr/lib64` and `usr/sbin` (without this no agent can start) |
| Sandbox mounts systemd-resolved's `resolv.conf` | Mounts whatever `/etc/resolv.conf` links to under `/run` |
| Tests use the author's home paths | `hound-apply-check.sh` runs from any checkout |
| `hound-credcheck.sh` | Not shipped (author-specific; rewrites `~/.hermes/.env`) |
| **commit** runs `chezmoi add` on a changed folder, taking everything in it | Adds the folder alone (`--recursive=false`); a mode it cannot record is reported |

## Dependencies

`chezmoi`, `git` and `bubblewrap` (see `omaxian.deps.json`). AI suggestions also
need a supported agent CLI: `claude`, `codex`, `gemini`, `opencode` or
`hermes`. The default is the one chosen with `omarchy-default-agent`.

## Install

From the Omaxian repo root:

```bash
./scripts/install-community-plugins.sh io.github.dadofsambonzuki.chezmoi-hound
```

### Update

```bash
omarchy-plugin-update io.github.dadofsambonzuki.chezmoi-hound \
  --from community-plugins/io.github.dadofsambonzuki.chezmoi-hound
```

## Settings

Set them in the panel. Leave the source directory empty to use chezmoi's own;
otherwise give an **absolute** path (`~` is not expanded). The bar item is hidden
while nothing has drifted unless "show the count when everything is clean" is on.

## Security notes

- The buttons commit, push, and (**apply**) overwrite files in `$HOME`.
- Asking for a suggestion sends the dotfile diff to the agent's provider. The
  agent runs in a `bubblewrap` sandbox with an empty home, its own credential
  and network access.
- If that credential comes from an environment variable (such as
  `ANTHROPIC_API_KEY`), upstream passes it on the `bwrap` command line, where
  other local users can read it from the process list while the agent runs.

## Check

```bash
sh community-plugins/io.github.dadofsambonzuki.chezmoi-hound/tests/hound-apply-check.sh
# needs chezmoi; uses a throwaway $HOME
sh community-plugins/io.github.dadofsambonzuki.chezmoi-hound/tests/hound-add-check.sh
```

## License

MIT, © upstream author. See [`LICENSE`](LICENSE).

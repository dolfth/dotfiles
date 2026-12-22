# dotfiles

This repository configures two Macs with [mise](https://mise.jdx.dev).

- `mca`: laptop
- `gza`: desktop for development and local AI

The checkout is `~/.config/mise`.

## Manual

### Bootstrap a Mac

Sign in to the App Store first. The `mas:` packages need a signed-in account and apps in the purchase history.

```fish
# Create a Secure Enclave identity and SSH handle.
sc_auth create-ctk-identity -l gza -k p-256-ne -t none
set -gx SSH_SK_PROVIDER /usr/lib/ssh-keychain.dylib
cd ~/.ssh && ssh-keygen -w /usr/lib/ssh-keychain.dylib -K -N ''
mv id_ecdsa_sk_rk_gza id_ecdsa_sk
mv id_ecdsa_sk_rk_gza.pub id_ecdsa_sk.pub
ssh-keygen -q -c -C gza -f id_ecdsa_sk

# Add the public key to GitHub, then test SSH.
pbcopy < ~/.ssh/id_ecdsa_sk.pub
ssh -T git@github.com

# Install Homebrew and follow its next steps.
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# Install mise and add ~/.local/bin to PATH.
curl -fsSL https://mise.run | sh
# Use this if the installed mise is older than min_version.
env MISE_MINIMUM_RELEASE_AGE=1h mise self-update

# Clone the repository and bootstrap this Mac.
mise bootstrap --adopt 'git@github.com:dolfth/dotfiles.git?ref=main' -E gza --save-env
```

Bootstrap installs packages, dotfiles, system settings, LaunchAgents, and extensions. It also installs host-specific apps on gza.

Run these attended steps:

- `mise run dev-agents && mise run system-check` in a terminal. `dev-agents` skips off gza.
- Click **Install** in the Apple Intelligence profile.
- Approve LuxMini's LED helper on its first launch.

LinearMouse's **Start at Login** is registered in `mise.toml`. No manual tick is needed.

### SSH

The Mac keys are Secure Enclave identities. `~/.ssh/id_ecdsa_sk` is a handle. `SSH_SK_PROVIDER` points SSH and `ssh-keygen` to the chip. The private key has no backup.

`[bootstrap.ssh.authorized_keys.dolf]` lists login keys. Bootstrap writes them to `~/.ssh/authorized_keys` in `exact` mode.

Use `mise bootstrap ssh apply --dry-run` to preview key removals. Add rotated Mac keys to both `keys` and `vars.ssh_keys`. Remove retired keys from both lists and from account or deploy keys.

`nwa` is not bootstrapped from this repository. Its flake owns `authorized_keys`. `nwa-health` checks Tailscale and TCP port 22 without SSH.

### Daily use

```fish
cd ~/.config/mise
mise bootstrap
mise dot status
mise dot diff
git commit -am "…"
git push
```

Commits and tags are signed by you with the Secure Enclave handle in `~/.ssh/id_ecdsa_sk`. macOS may ask for Touch ID. `git push` publishes them; it does not sign them.

`mise dot status` lists file state. `mise dot diff` previews changes. `mise dot files <path>` explains each state.

`mise bootstrap --update` fast-forwards the checkout and reruns bootstrap. `mise bootstrap unapply` removes a host or module.

### Fleet sync

```fish
cd ~/.config/mise
mise bootstrap remote --adopt 'git@github.com:dolfth/dotfiles.git?ref=main' --update
```

The hosts are in `[bootstrap.remote.hosts]`. `--update` fast-forwards each checkout before bootstrap.

gza pulls `refs/tags/live` every 30 minutes. It accepts only fast-forward commits signed by keys in `vars.ssh_keys`. A failed apply rolls back and retries with increasing waits.

Ship a commit to gza:

```fish
git tag -f -a -s live HEAD -m "live: describe the commit"
git push --force origin live
```

Check the pull with `mise bootstrap pull status`. The daemon runs hooks and tasks as root. User files and packages apply as `dolf`. TTY-gated steps remain attended.

### Desktop services (gza)

`llama-swap` listens on `0.0.0.0:9292`. Its LaunchAgent keeps one model resident. A request for another model stops the current engine and starts the requested one.

| Model | Engine | Loopback port |
|---|---|---:|
| Muse Glimmer 1.5 30B | splash | 8000 |
| Qwen3.8 Flash-Next | splash | 8100 |
| Mistral 5 Nano Preview | splash | 8200 |
| Mistral 5 Nano (oMLX) | oMLX | 8300 |

All model servers bind to loopback. Only `llama-swap` faces the tailnet.

oMLX is a pool backend on port 8300. It has no separate LaunchAgent. Do not start it manually beside another engine.

The wired-memory limit in `mise.gza.toml` makes the pool single-tenant. Two resident models can crash each other's Metal clients.

Bootstrap seeds `~/.config/llama-swap/api_key` and renders the door config and auth file. `auth.yaml` stores the key as SHA-256. To rotate the key, write the new key to `api_key`, then run `mise bootstrap`.

Logs go to `~/Library/Logs/llama-swap.log`.

## Reference tables

### Configuration

| File | Loads when | Holds |
|---|---|---|
| `mise.toml` | always | Shared config, packages, dotfiles, hooks, and fleet inventory |
| `mise.mca.toml` | `mca` selected | Laptop identity and FileVault check |
| `mise.gza.toml` | `gza` selected | Desktop packages, services, power, and agent state |
| `mise.lock` | install and CI | Base tool URLs and checksums |
| `mise.gza.lock` | gza install and CI | gza tool URLs and checksums |
| `miserc.local.toml` | never committed | Local host selection |

Homebrew installs tapped servers. Mise installs other tools from GitHub releases. Update pins with `mise upgrade` and `MISE_ENV=gza mise lock`.

### Files (`[dotfiles]`)

| Source | Target | Mode | Notes |
|---|---|---|---|
| `zshenv` | `~/.zshenv` | copy | PATH, editor, and SSH provider |
| `zshrc` | `~/.zshrc` | copy | Starts fish |
| `ssh_config` | `~/.ssh/config` | copy 0600 | Avoid permission exposure |
| `fish/config.fish` | `~/.config/fish/config.fish` | copy | Mise activation and SSH provider |
| `fish/functions/*.fish` | `~/.config/fish/functions/` | symlink | Upgrade and tailnet helpers |
| `starship.toml.tera` | `~/.config/starship.toml` | render | Per-host appearance |
| `git/config` | `~/.config/git/config` | symlink | Secure Enclave signing |
| `git/allowed_signers.tera` | `~/.config/git/allowed_signers` | render | Public keys from `ssh_keys` |
| `ghostty/config` | `~/.config/ghostty/config` | symlink | Nerd Font glyphs |
| `aerospace/aerospace.toml` | `~/.config/aerospace/aerospace.toml/pinned` | merge | App-owned layout |
| `herdr/config.toml` | `~/.config/herdr/config.toml` | copy | gza; the app rewrites it |
| `linearmouse.json` | `~/.config/linearmouse/linearmouse.json/initial` | merge | Missing keys only |
| `handy/settings_store.json` | `~/Library/Application Support/com.pais.handy/settings_store.json` | symlink | Commit in-app edits |
| `omp/agent/config.yml` | `~/.omp/agent/config.yml` | symlink | gza; commit `/settings` changes |
| `omp/agent/models.yml.tera` | `~/.omp/agent/models.yml` | root render | gza model catalog |
| `llama-swap/config.yaml.tera` | `~/.config/llama-swap/config.yaml` | root render | gza front door |
| `llama-swap/auth.yaml.tera` | `~/.config/llama-swap/auth.yaml` | root render | gza SHA-256 key and grants |

Undeclared files are left alone. `symlink` is the default. `copy` writes a file. `render` expands a template. `root render` uses the root files phase for secrets. `merge` changes only repository keys.

`zshenv` and `zshrc` are copies because the sandbox denies symlinked repository files. To remove a deployed file, declare `mode = "absent"` before `mise dot unapply`.

### The omp agent sandbox (gza)

Use `omp` for daily work or `local-omp` for offline work. `dev-agents` installs both wrappers and profiles. `omp-unsandboxed` is explicit.

| Source | Target | Notes |
|---|---|---|
| `nono/omp.json` | `/usr/local/etc/nono/omp.json` | Daily profile |
| generated from `omp.json` and `vars.omp_base` | `/usr/local/etc/nono/local-omp.json` | Offline profile |
| `nono/omp-wrapper.sh` | `/usr/local/bin/omp` | Sandboxes `omp` |
| `nono/local-omp-wrapper.sh` | `/usr/local/bin/local-omp` | Offline state and model-host filtering |
| `nono/AGENTS-sandbox.md` | `~/.omp/agent/AGENTS.md` and the local profile tree | Sandbox note |

### Tasks and hooks (`mise-tasks/`)

| Task | Hook | Purpose |
|---|---|---|
| `bootstrap` | bootstrap | Heal agents and seed the door key |
| `dev-agents` | final, gza | Install and check the omp sandbox |
| `system-check` | final | Apply non-declarative macOS settings |
| `check` | hooks and final | Verify config, dotfiles, LaunchAgents, and freshness |
| `inventory` | manual | Write an app-state manifest |
| `audit` | weekly | Check tool updates and advisories |
| `ha-monitor` | daily, gza | Read-only Home Assistant monitor |
| `ha-repair` | daily, gza | Repair Home Assistant state |
| `ha-report` | daily, gza | Combine HA reports into the ntfy digest |
| `ha-update` | weekly, gza | Install pending HA updates |
| `nwa-health` | daily, gza | Check nwa without SSH |

Script headers and `agent-jobs/` briefs hold detailed operating notes. Use `mise tasks ls --tag gza` to list host tasks.

## Known problems

- `-E <name>` affects one command. Use `--save-env` to write `miserc.local.toml`. Put that file only in `~/.config/mise/`.
- Do not change the login shell to fish. `~/.zshrc` starts fish, but `$SHELL` stays POSIX.
- If SSH signing reports `No FIDO SecurityKeyProvider specified`, set `SSH_SK_PROVIDER=/usr/lib/ssh-keychain.dylib`. Bare launchd jobs and GUI processes need it too.
- To download a handle, use `ssh-keygen -w /usr/lib/ssh-keychain.dylib -K -N ''`. Without `-K`, no handle is downloaded. Without `-K` and `-t`, a software Ed25519 key may be created instead.
- Before replacing a Mac with the same hostname, remove the old Mac from the tailnet. Rotate keys in `[bootstrap.ssh.authorized_keys.dolf]` and `vars.ssh_keys`.
- Do not run `mise bootstrap --upgrade` on gza. It can install LuxMini's older pinned version over a Sparkle update.

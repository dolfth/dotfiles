# dotfiles

Two repo configures two Macs with [mise](https://mise.jdx.dev):

- `mca`, a laptop
- `gza`, a desktop for development and local ai.

This repo is checked out as `~/.config/mise`, which is where mise reads
its global config.

- Update one machine: edit, commit, push, run `mise bootstrap` there.
- Update every machine: `mise bootstrap remote` from any one of them.
- Add a machine: follow the bootstrap below.

## Bootstrap a Mac

**Sign in to the App Store first.** The App Store entries (`mas:`
packages in `mise.toml`) cannot download until the machine is signed in.
An App Store app must also already be in the purchase history.

```bash
# 1. Secure Enclave identity for this machine, then its ssh handle in
#    ~/.ssh. The provider makes ssh and ssh-keygen talk to the chip.
#    -t bio asks Touch ID per signature: fine on a laptop, wrong for
#    unattended jobs. The PIN prompt: press Enter (empty).
sc_auth create-ctk-identity -l gza -k p-256-ne -t none
export SSH_SK_PROVIDER=/usr/lib/ssh-keychain.dylib
cd ~/.ssh && ssh-keygen -w /usr/lib/ssh-keychain.dylib -K -N ''
mv id_ecdsa_sk_rk_gza id_ecdsa_sk && mv id_ecdsa_sk_rk_gza.pub id_ecdsa_sk.pub
ssh-keygen -q -c -C gza -f id_ecdsa_sk

# 2. Paste the key under GitHub → Settings → SSH and GPG keys
pbcopy < ~/.ssh/id_ecdsa_sk.pub

# 3. Check if the key is working
ssh -T git@github.com

# 4. Install Homebrew from the official installer and run the
#    installer's "Next steps". The installer installs the Command Line
#    Tools first when they are missing.
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# 5. Install mise from its own release channel; it lands in ~/.local/bin.
#    Follow the installer's next steps to put ~/.local/bin on PATH
#    (fish: fish_add_path ~/.local/bin), then open a new shell.
curl -fsSL https://mise.run | sh

#    The installer lets a release age 24 hours before picking it. When
#    mise.toml's min_version is newer than what landed, close the gap:
env MISE_MINIMUM_RELEASE_AGE=1h mise self-update

# 6. Bootstrap the machine; -E names the environment, the machine
#    name, so mise loads mise.<ENV>.toml; --save-env records the
#    selection in miserc.local.toml
mise bootstrap --adopt 'git@github.com:dolfth/dotfiles.git?ref=main' -E gza --save-env
```

The last step clones the repo into `~/.config/mise` and runs the
bootstrap: the Command Line Tools when missing, then the packages
(`[bootstrap.packages]`: brew formulae, casks, and App Store apps),
dotfiles, the system settings, the launchd agents, the vscodium
extensions, and, on gza, the LuxMini app, the herdr extensions and the
omp sandbox.

Three things need a user present at the Mac:

- `mise run dev-agents && mise run system-check`; the sudo parts need a
  TTY. `dev-agents` skips off gza.
- The Apple Intelligence task opens a profile in System Settings; needs
  a manual click on "Install".
- LuxMini asks once for the LED helper's admin approval, on the app's
  first launch.

LinearMouse's "Start at Login" needs no tick. The login items
declaration in `mise.toml` registers it.

## SSH between hosts

The Mac keys are Secure Enclave identities. The private key never leaves
the chip, `~/.ssh/id_ecdsa_sk` is a handle and `SSH_SK_PROVIDER` (zshenv,
config.fish, the ssh-carrying plist) points ssh at it. The key has no
backup by design. A dead machine means a new identity and a key rotation
(see Known problems).

The `[bootstrap.ssh.authorized_keys.dolf]` table in `mise.toml` lists
the keys. `mise bootstrap` writes those to `~/.ssh/authorized_keys` in
`exact` mode.

Over SSH, mise refuses an apply that would drop the session key.
`mise bootstrap ssh apply --dry-run` lists every key it would remove, by
fingerprint, and shows the diff. The signing list is `vars.ssh_keys`,
governing commit verification (`allowed_signers`). Put a rotated Mac
key into the `keys` list and into `vars.ssh_keys`. To retire a machine,
drop its key from the table, from `vars.ssh_keys`, and from the account
or deploy keys. Keys added by hand do not survive the next bootstrap.

The NixOS server nwa is not bootstrapped from this repo. Its flake owns
authorized_keys. It runs Tailscale SSH, whose first connection from a
new key prints an approval URL. This key can be approved persistently in
the Tailscale admin console, or every unattended probe (the `nwa-health`
agent) waits on approval.

After a power cut gza will restart automatically. For unlocking FileVault
remotely gza keeps password auth (`man apple_ssh_and_filevault`) as keys
are inside the FileVault volume.

## Day to day

```bash
# To apply everything (hooks + packages + dotfiles):
cd ~/.config/mise && mise bootstrap

# To see the file list; `mise dot diff` previews changes
mise dot status

# To commit and push
git commit -am "…"; git push

# To ship to the gza pull daemon, move the tag it follows
git tag -f live && git push -f origin live
```

To audit coverage, `mise dot files <path>` shows per-file state
`tracked`/`excluded`/`omitted`/`untracked`/`partial` and why.

mise is no longer a brew package. On a host that still has the brew
copy: run the step 5 installer, then `brew uninstall mise`. Prove the
cutover with `command -v mise`: it must report `~/.local/bin/mise`. On
gza the daemon's own copy (`/usr/local/libexec/mise-real/mise`) is a
release binary; a brew-copied one is re-seeded the same way, as root.
`up` runs `mise self-update` and keeps the interactive copy current.

`mise bootstrap --update` fast-forwards `~/.config/mise` with
`git pull --ff-only` and re-runs the whole bootstrap from the new
commit. If a diverged checkout stops the run: pull by hand, then re-run.

When a machine leaves the fleet or a module is retired:
`mise bootstrap unapply` removes the dotfiles, packages, and services.

## Fleet sync

Any machine can orchestrate a sync by:

```bash
cd ~/.config/mise
mise bootstrap remote --adopt 'git@github.com:dolfth/dotfiles.git?ref=main' --update
```

This connects over SSH to every machine in the `[bootstrap.remote.hosts]`
inventory (`mise.toml`) and, on each one, adopts this checkout as its
`~/.config/mise`. The `--update` option fast-forwards an existing
checkout so a host behind `main` does not re-apply its stale commit. It
then runs the full `mise bootstrap` there.

gza converges by itself, with no inbound ssh. `mise bootstrap pull
install` (root) installed the LaunchDaemon
`/Library/LaunchDaemons/dev.mise.bootstrap-pull.plist`. It fetches
`refs/tags/live` every 30 minutes and applies a commit only when a key
from the `ssh_keys` var signed it and it fast-forwards the last applied
commit. A failed apply rolls back to the last good commit and retries
with doubling waits, up to a day. `mise bootstrap pull status` shows
the applied commit, the last run, and the last error; the state tree is
`/var/db/mise/bootstrap-pull`. A push to `main` reaches gza only when
you move `live` to it.

The daemon acts for dolf: Homebrew, per-user defaults, LaunchAgents,
dotfiles, and tools apply as dolf. Hooks and tasks run as root, so the
final hook skips its user-task chain in a daemon run. Everything a TTY
gates -- the sudo parts of `system-check`, the plugin deploys -- stays
an attended step.

Three root files carry the daemon:

| Path | Role |
|---|---|
| `/usr/local/libexec/mise` | The wrapper from `pull/mise-wrapper.sh`. It reads the llama-swap key from `/Users/dolf/.config/llama-swap/api_key`, falls back to the secrets file below when that file is absent, then execs the real binary. Re-install: `sudo install -o root -g wheel -m 755 pull/mise-wrapper.sh /usr/local/libexec/mise` |
| `/usr/local/etc/mise-pull-secrets.env` | Root 0600. Exports `LLAMA_SWAP_KEY` for the root phases. The wrapper reads it only while the key file is absent: the first daemon runs on a fresh host, before the bootstrap task seeds the key file. launchd starts the daemon with a clean environment, `secret()` reads the process environment only, and the account's parts never see root-only secrets. That is why the three secret-bearing configs render in the root files phase |
| `/usr/local/libexec/mise-real/mise` | The real release binary. `--self-update` keeps it current (release signature checked, 24 h age gate), so no mise upgrade step exists for the daemon. An update replaces this realpath, so the wrapper survives it |

The fetch uses the read-only GitHub deploy key `gza-pull` at
`/var/root/.ssh/id_ed25519`. Every later `pull install` must pass
`--mise-bin /usr/local/libexec/mise`, or it re-pins to the real binary
and drops the wrapper from the plist.

## Config layout

| File | Loads when | Holds |
|---|---|---|
| `mise.toml` | always | the config both Macs share: fallback identity vars (host/accent/icon), `omp_base`, tailnet and `ssh_keys`, the pared `[tools]` pin, the shared package list (`[bootstrap.packages]`), macOS defaults, the machine-wide update policy, the LinearMouse login item, the sudo pam file, the Application Firewall, `$EDITOR`/`$VISUAL` (helix), shared dotfiles, the syncthing, tailscale and audit LaunchAgents, the bootstrap hooks, the fleet inventory for sync |
| `mise.mca.toml` | `mca` selected | the laptop: host identity vars and the FileVault expect check |
| `mise.gza.toml` | `gza` selected | the desktop: the four desktop brew packages (splash, llama-swap, herdr, nono), the llama-swap LaunchAgent (restart gated on pool idle), the wired-limit LaunchDaemon and the desktop power profile, plus the six agent-job clocks, the herdr, llama-swap and omp configs, the three root-rendered service configs and the `llama_swap_key` secret declaration, `WIRED_LIMIT_MB`, the LuxMini macos-app pin and pref, the omp `[tools]` pin, the FileVault expect check and the three agent-job state dirs under `~/.local/state/agent-jobs` |
| `mise.lock` | `mise install`, CI | committed lockfile: the download URL and sha256 of every base tool, per platform |
| `mise.gza.lock` | `mise install` with `gza`, CI | committed lockfile: the same for the tools the gza module declares |
| `miserc.local.toml` | never committed | this machine's selection: `env = ["<host>"]` |

Homebrew installs the tapped servers. The dotfiles, tasks and hooks,
launchd agents and macOS defaults are mise's. LuxMini has no formula.
mise installs its pinned, checksum-verified DMG through the macos-app
package manager, declared in the gza module. omp and pared (the Apple
Intelligence removal) have no formula either: mise installs both from
their GitHub releases, declared as `[tools]` entries. The entry is the
pin, the backend verifies every download against the checksums the
release publishes, and the committed lockfiles record URL and digest.
dev-agents copies the mise-installed omp binary root:wheel to
`/usr/local/bin/omp-unsandboxed`; apple-intelligence calls the pared
binary in place. A bump is `mise upgrade` plus `MISE_ENV=gza mise
lock`, and CI's `mise lock --check` fails a pin whose lockfile stayed
behind.

## Files (`[dotfiles]`)

| Source | Target | Mode | Notes |
|---|---|---|---|
| `zshenv` | `~/.zshenv` | copy | the brew PATH, `$EDITOR` and the `SSH_SK_PROVIDER` export for `$SHELL -c` child shells where mosh's ssh finds `mosh-server` |
| `zshrc` | `~/.zshrc` | copy | starts fish |
| `ssh_config` | `~/.ssh/config` | copy 0600 | a symlink would expose the repo file's permissions to ssh |
| `fish/config.fish` | `~/.config/fish/config.fish` | symlink | the mise activation block and the interactive shell's `SSH_SK_PROVIDER` |
| `fish/functions/*.fish` | `~/.config/fish/functions/` | symlink | `up` for upgrades, `mkd` for new directory, `tstat` for tailnet peers, `port` for holder of a port |
| `starship.toml.tera` | `~/.config/starship.toml` | render | per-host accent and icon from the vars |
| `git/config` | `~/.config/git/config` | symlink | signs commits and tags with the Secure Enclave handle `~/.ssh/id_ecdsa_sk` |
| `git/allowed_signers.tera` | `~/.config/git/allowed_signers` | render | every host's public key (the `ssh_keys` var) |
| `ghostty/config` | `~/.config/ghostty/config` | symlink | Nerd Font, so starship's glyphs render |
| `aerospace/aerospace.toml` | `~/.config/aerospace/aerospace.toml` | merge | AeroSpace rewrites the file itself when the layout changes in-app |
| `herdr/config.toml` | `~/.config/herdr/config.toml` | copy | gza; herdr rewrites the file itself (reset-keys, first-run wizard) |
| `linearmouse.json` | `~/.config/linearmouse/linearmouse.json` | merge | fills only the missing keys; LinearMouse owns the file afterwards |
| `handy/settings_store.json` | `~/Library/Application Support/com.pais.handy/settings_store.json` | symlink | Handy saves the store with a plain write, so in-app edits land in the repo: commit them. Where Handy already ran, `mise dot add` adopts the live file first |
| `omp/agent/config.yml` | `~/.omp/agent/config.yml` | symlink | gza; `/settings` changes flow back into the repo: commit them |
| `omp/agent/models.yml.tera` | `~/.omp/agent/models.yml` | root render | gza; the pool's catalog, one endpoint behind llama-swap (see Desktop services). The root files phase renders the key (see Fleet sync) |
| `llama-swap/config.yaml.tera` | `~/.config/llama-swap/config.yaml` | root render | gza; the pool's front door (see Desktop services). The root files phase renders the key (see Fleet sync) |
| `llama-swap/auth.yaml.tera` | `~/.config/llama-swap/auth.yaml` | root render | gza; the door's key file and the key's grants (see Desktop services). The root files phase renders the key as its SHA-256, so neither the key nor its hash sits in the repo (see Fleet sync) |

Modes: symlink is the mise default; copy writes the file; render expands
the `.tera` template first; root render expands the same template, but
the root `[bootstrap.files]` phase writes the file at the named owner
and mode -- the template renders a bootstrap secret, and the account's
parts never see root-only secrets; merge rewrites only the repo's keys,
at the target file's top level, and leaves the app's own keys alone --
the id after the target path (`pinned`, `initial`) names the merge, it
is not a key in the file. `zshenv`/`zshrc` copy where the default would
symlink: the omp sandbox denies `~/.zshrc`, and a deny follows a symlink
into the repo, denying the agent the repo's own copy.

Rows without a host apply to every machine. Files on disk that no module
declares are left alone. To delete a deployed file, declare it
`mode = "absent"`. `mise dot unapply` removes what the config still
declares, so run it before deleting a declaration, not after.

### The omp agent sandbox (gza)

There are two ways to run omp in a nono sandbox: `omp` and `local-omp`.
Each is a root:wheel wrapper plus a nono profile under `/usr/local`
installed by `dev-agents`. The ssh-capable `nwa-omp` is retired: nwa
pushes its health report over syncthing, so no entry needs ssh (T54).

| Source | Target | Notes |
|---|---|---|
| `nono/omp.json` | `/usr/local/etc/nono/omp.json` | the daily Seatbelt profile, installed by copy since the agent must not edit its own sandbox. Denies `~/.omp/profiles` (the offline profiles' state) and `/usr/bin/ssh` |
| generated from `omp.json` + `vars.omp_base` | `/usr/local/etc/nono/local-omp.json` | the offline profile: allow-list of the model host only, so the two profiles cannot drift |
| `nono/omp-wrapper.sh` | `/usr/local/bin/omp` | the name on PATH is the wrapper, so `omp` launches are sandboxed; the unsandboxed one is an explicit `omp-unsandboxed` |
| `nono/local-omp-wrapper.sh` | `/usr/local/bin/local-omp` | offline work: `OMP_PROFILE=local` relocates sessions, logs and memory into `~/.omp/profiles/local`, which the daily profile denies. Runs `nono run` -- the allow-list filter needs the supervisor's proxy |
| `nono/AGENTS-sandbox.md` | `~/.omp/agent/AGENTS.md` and the local profile tree | the note each agent loads |

## Tasks and hooks (`mise-tasks/`)

| Task | Hook | Does |
|---|---|---|
| `defaults-snapshot` | pre-packages | hashes the defaults domains the UI reads, before bootstrap writes them |
| `bootstrap` | the `bootstrap` slot | self-heals the `dev.mise.*` agents: loads what is not loaded, kickstarts dead ones, reports the port holders; seeds the llama-swap API key. The agent state trees moved to `[bootstrap.directories]` in `mise.gza.toml`. No-op off macOS; on mca it heals audit |
| `herdr-plugins` | final | installs tab-rename, registers the tsk board plugin, installs the tsk agent skill; no-op where herdr is absent |
| `vscode-extensions` | final | the vscodium extensions; no-op where codium is absent |
| `dev-agents` | final (gza) | installs the omp sandbox and machine-checks its invariants (the 1--11 list in the script's header): the mise-installed omp binary copied to `/usr/local/bin/omp-unsandboxed` when its version moves, root:wheel profiles and wrappers under `/usr/local`, the shadowing brew omp removed, `sign.pub`/`known_hosts` and the `local` state tree seeded, the retired `nwa` tree removed. `dev-agents check` is the sudo-free half; the install needs a TTY |
| `system-check` | final | the non-declarative macOS settings: FDA-gated app defaults, the Downloads Dock tile, hostname, the tailnet resolvers in resolv.conf, the laptop battery/AC pmset split; the desktop adds the Screen Sharing reload and Remote Login. Firewall, the wired-limit daemon, the desktop power profile, the update policy, the Bluetooth menu item, the Touch ID sudo file, the LinearMouse login item, the Screen Sharing key and the FileVault expect check are bootstrap declarations now. The sudo part needs a TTY; Dock/Finder restart only when a domain they read changed |
| `apple-intelligence` | final | pared, the mise install: every feature off (Siri included), the managed profile kept installed (one System Settings click), downloaded models removed. Apple-silicon macOS 27+ only |
| `finder-favorites` | final | sidebar Favorites := exactly the visible `$HOME` directories; Finder stores them as an LSSharedFileList archive, so the task writes through that API -- no-interaction flags, 90 s watchdog, a converged list is a no-op |
| `inventory` | manual (Macs) | the diffable manifest of this Mac's app state, each line annotated with its owner (`repo`, `brew:<token>`, `sync`, `?`); the diff of the two Macs is the transfer backlog. Refuses inside the omp sandbox -- run it in a terminal |
| `check` | git hooks + final | the repo self-test, six legs (its header); the pre-commit/pre-push hooks refuse unchecked trees via a tree-hash marker, the dot-diff leg asserts this run converged, the heartbeat legs catch dead schedules, the auth-file leg compares the rendered key hash with the seeded key. A GitHub Actions workflow re-runs the portable legs on every push, mise at the `min_version` floor; the same gate runs `mise lock --check`, offline, so a moved pin without a lockfile refresh fails |
| `audit` | weekly agent (Macs, Wed 09:30) | the supply-chain pulse: `mise outdated` lists a newer release for every `[tools]` entry, `mise audit` matches every installed version against OSV.dev and fails on any advisory. One heartbeat line per run in `~/Library/Logs/audit.log`, whose age `check` reads as the agent's liveness; a failure raises a notification. `mise upgrade` is the response |
| `ha-monitor` | daily agents (gza) | the read-only Home Assistant check: the HA repo is the work dir (its AGENTS.md and read-only MCP are the context), only the notes and the report draft writable (brief: `agent-jobs/ha-monitor.md`). State and the shared harness (`report`, `profile`, dry-run) live in `~/.local/state/agent-jobs/` and `mise-tasks/_agent-job.sh` |
| `ha-update` | weekly agents (gza) | installs pending HA updates over the API -- ordered, backup-first, stop at the first failure (brief: `agent-jobs/ha-update.md`). It mutates HA: the network allow-list is the write guard |
| `nwa-health` | daily agents (gza) | the external check of nwa without ssh (brief: `agent-jobs/nwa-health.md`): a root timer on nwa writes a report daily into the send-only syncthing share `~/code/nwa-health`, and this task reads the synced copy; the model writes notes and report from it -- supervised, ssh denied, empty allow-list |

Tasks run on every `mise bootstrap`. The macOS-only tasks carry the
`macos` tag and the gza agent jobs carry `gza`, so a group can be
selected explicitly -- `mise run --tag macos`, `mise tasks ls --tag
gza`. `--output summary` collapses a multi-task run to one line per
pass; with `task.logs = true` a failed task's full output is kept for
`mise tasks log NAME`.

The pre-packages hook opens with the config gate: `mise run
config-gate`. The check task and the CI workflow call the same task. It
fails the run when the config does not parse or holds an unknown field
or key. A typo'd key only warns on its own; brew, downloads and the
system check would then run.

Values the tasks need but the repo must not carry live outside it: the
HA address at `~/.config/ha/host` (gza, copied from nwa's HA repo), and
the tailnet domain, which the tasks read from the resolver Tailscale
installs (`scutil --dns`). A job missing its value skips and says so in
the heartbeat.

## Desktop services (gza)

`llama-swap` (port 9292) is the inference proxy. Its LaunchAgent keeps
one of the two splash servers resident. The Qwen4 35B is on
127.0.0.1:8000, the Flash-Next on 127.0.0.1:8100. Qwen4 takes text
input only; the Flash-Next also takes images. A request naming the
other model ID stops the running engine, loads the requested one, then
answers. The engines bind loopback; only llama-swap faces the tailnet.

The GPU wired-memory limit (the 96 GiB fuse, declared as the
`wired-limit` LaunchDaemon in `mise.gza.toml`) makes the pool
single-tenant. Loading two OOM-crash each other's Metal clients.

Bootstrap task restarts a dead llama-swap on every run and seeds the
API key in `~/.config/llama-swap/api_key`, outside this repo. That file
is the single source of the key: the daemon's wrapper reads it at run
time. Rotate by writing the file, then apply with one bootstrap run: the same
run re-renders the door config and the key file. No
second sync step exists. Upgrading with `up` restarts llama-swap when
the llama-swap or splash keg moves.

The door checks that key through an `auth` hook chain. The `authFile`
hook reads `~/.config/llama-swap/auth.yaml`, which the same run renders
from the same secret. That file holds the key only as its SHA-256, plus
the grants of the one key: `root`, which is full access. The repo holds
no key and no hash. `mise run check` compares the rendered digest with
the seeded key. The `apiKeys` hook behind `authFile` holds the plain key,
and it answers while the auth file is broken: a broken file makes the door
refuse every key in it. llama-swap reads the file again when it changes,
so a key edit needs no restart. At startup a missing or invalid file stops
the door.
Logs: `~/Library/Logs/llama-swap.log`. The model server's own output
lands there too, because the rendered door config sets `logToStdout:
upstream`.

The same box hosts the scheduled omp agent jobs: `ha-monitor` (04:38,
reported 12:03 via ntfy), `ha-update` (Fri 02:33, reported 06:03), and
`nwa-health` (06:13, reported 12:03, probing nwa over Tailscale SSH).

## Known problems

- Setting `-E <name>` sets the environment for that one command.
  `--save-env` is what writes it to `miserc.local.toml` for every later
  mise command. Without `-E` the hook, on a fresh checkout, selects the
  module matching the machine's hostname, or leaves the selection empty
  and prints the available names; a re-run of the bootstrap loads
  whatever the file now says.
- mise reads `miserc.local.toml` only from `~/.config/mise/`. A copy one
  level up is silently ignored: the vars fall back to the base values and
  the host module's dotfiles never deploy.
- Do not `chsh` to fish. `~/.zshrc` starts fish for interactive sessions,
  so `$SHELL` stays POSIX for software that runs `$SHELL -c '...'`.
- `No FIDO SecurityKeyProvider specified` (or a signature that will not
  verify as ECDSA-SK): the context lacks `SSH_SK_PROVIDER`. zsh and fish set
  it; bare launchd jobs and GUI processes get neither. Only nwa-health sshes
  from launchd and carries the var in its plist; add it to any future job
  that signs or sshes.
- Re-downloading the handle: `ssh-keygen -w /usr/lib/ssh-keychain.dylib -K
  -N ''` -- the `-K` is the download. Without it ssh-keygen enrolls a new
  identity (fails: feature not supported), and without `-K` *and* `-t` it
  silently writes a software ed25519 key pair. A real handle's `.pub` starts
  with `sk-ecdsa-sha2-nistp256@openssh.com`.
- The CTK identity's certificate shows a `Valid To` one year out
  (`sc_auth list-ctk-identities -t ssh`), and ssh-keychain serves the *valid*
  identities. Behavior past expiry is untested; renew the certificate in
  place with `sc_auth create-ctk-csr` + sign + `import-ctk-certificate`, or
  create a fresh identity and rotate it like a replaced machine.
- To replace a machine under the same hostname, take the old box off
  the tailnet first, *before* step 4. The system-check task sets the
  hostname and the agents register under it, so two live `gza`s split
  MagicDNS. Then swap the key: a fresh identity and handle per bootstrap
  steps 1 and 2, the new `~/.ssh/id_ecdsa_sk.pub` goes into the `keys` list of
  `[bootstrap.ssh.authorized_keys.dolf]` in `mise.toml`. Tailscale SSH
  asks approval for the new key once -- approve it persistently or the
  probes hang. nwa's key belongs in `ssh_keys` only: never in the
  `keys` list, never on the account, only on its repos as a read-only
  deploy key. Commits signed by an unlisted key fail verification on
  the other hosts.
- ssh offers only default-named identities (`id_ed25519`, `id_ecdsa`,
  `id_rsa`), or names an ssh config gives. The pull daemon reads no ssh
  config, so root's deploy key sits at `/var/root/.ssh/id_ed25519` with
  a default name. A proof of root's fetch must strip the login shell's
  identity: `sudo env -i HOME=/var/root PATH=/usr/bin:/bin git
  ls-remote <url> HEAD`. A plain `sudo git ls-remote` may still reach
  your agent and prove nothing.
- mise 2026.12.0 runs every `[bootstrap.directories]` entry through
  the sudo helper. `status` and `--dry-run` need it too, so an entry
  breaks an unattended run. The agent-job state dirs therefore stay
  mkdirs in the `bootstrap` task.
- Do not run `mise bootstrap --upgrade` on gza. The LuxMini macos-app
  entry installs its declared version over the app's own Sparkle
  update, and that pin can be older. Raise the pin instead.

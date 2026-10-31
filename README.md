# Dotfiles

Portable terminal and development configuration for three standalone Home Manager profiles:

- `laptop`: common terminal environment plus desktop utilities and CachyOS-specific Umbriel/Noctalia configuration
- `work-wsl`: common terminal environment plus small WSL environment adjustments
- `server`: common terminal environment with no desktop dependencies

The repository must be cloned at `~/dotfiles`. See [INVENTORY.md](INVENTORY.md) for the inspected source, ownership decisions, and migration actions.

Profile usernames are declared beside the targets in `flake.nix`. They currently use `adams`; change the relevant target there before onboarding a machine with a different account name.

## Ownership model

### Native OS package manager

The OS owns the machine: the Umbriel, Noctalia, and Noctalia Greeter packages, Wayland portals, PipeWire, display/login tools, drivers, Bluetooth, Docker and other system services, GUI applications, and system-wide fonts. This repository does not turn Arch, WSL, or a VPS into NixOS.

The laptop profile manages standalone user configuration and its user-level font default. Its `home/cachyos.nix` layer owns the editable Umbriel and Noctalia configuration while their packages and system integration remain native-OS-owned. Noctalia automatically syncs its appearance to an installed greeter; greetd configuration, greeter state, and display-manager activation remain native system state.

### Home Manager

Home Manager owns stable portable CLI programs and user configuration:

- zsh (login shell, set by bootstrap) and Bash, Git, OpenSSH, Neovim, tmux, Herdr with Auto Title, btop, lazydocker, lazygit, fzf, ripgrep, fd, jq, zoxide, starship, mise, bat, eza, GitHub CLI, and 1Password CLI
- editable files under `config/`, including portable Herdr, Herdr Auto Title, lazygit, GitHub CLI, and OpenCode preferences
- desktop-only terminal, Compose, `ai-usagebar`, `kvm-toggle`, WhatsApp web-app launcher, and JetBrains Mono Nerd Font configuration
- CachyOS-specific editable Umbriel and Noctalia configuration

Herdr is the default multiplexer: Home Manager installs it from the pinned nixpkgs, builds the pinned Auto Title plugin, links that plugin into Herdr, and manages their portable configuration. Auto Title names tabs and panes from their directory, Git branch, foreground process, SSH host, or agent task; agent tasks take precedence in split layouts, while manual names remain authoritative. Logs, sessions, plugin registry state, manual-name state, release notes, and generated color files remain machine-local. Interactive zsh starts or reattaches to the persistent Herdr session in plain terminals (not inside tmux, Herdr, or VS Code). Set `HERDR_AUTOSTART=0` to skip it for one terminal. Home Manager also applies the portable lazygit theme on every profile while leaving Noctalia's duplicate generated theme file machine-local.

Portable terminal tools use semantic ANSI colors and the terminal's default foreground and background instead of a shared RGB palette. The terminal profile therefore owns the actual shades: Alacritty or Foot on the laptop, Windows Terminal for WSL, and the connecting terminal for a server. Neovim, Herdr, tmux, Starship, lazygit, bat, and OpenCode follow that host palette; btop uses its 16-color TTY mode.

The common profile manages an SSH client configuration for GitHub. The laptop profile exposes Arch's package-provided SSH agent socket; private keys, agent enablement, `known_hosts`, and GitHub credentials remain machine-local.

Most terminal behavior is in `home/common.nix`. `home/desktop.nix`, `home/wsl.nix`, and `home/server.nix` contain explicit profile differences; `home/cachyos.nix` adds native-desktop configuration to the laptop profile.

### mise

`config/mise/config.toml` owns fast-moving global developer CLIs: Claude Code, Codex, Gemini CLI, OpenCode, oh-my-pi, and uv. Run `mise up` to update them. `MISE_UPGRADE_AUTO_PRUNE=false` is exported by Home Manager so old tool versions remain until an explicit `mise prune`.

A repository owns its language/runtime versions. Node, pnpm, Python, Go, Terraform, and project-specific tools belong in that repository's `mise.toml`, not in `home/packages.nix` or the global mise config.

Example project config:

```toml
[tools]
node = "24"
pnpm = "10"
python = "3.13"
uv = "latest"
```

Then run:

```bash
mise trust
mise install
```

## Bootstrap a machine

Install the OS first, including `git` and `curl`, then:

```bash
git clone <repo-url> ~/dotfiles
cd ~/dotfiles
./bootstrap
```

Profile detection chooses:

1. `work-wsl` when the kernel identifies WSL
2. `laptop` when the current session is Umbriel
3. `server` otherwise

Select explicitly when detection is not what you want:

```bash
./bootstrap laptop
./bootstrap work-wsl
./bootstrap server
```

The bootstrap installs only Nix when it is missing, runs the repository-pinned standalone Home Manager, then installs global mise tools. Managed zsh and Bash login and interactive startup source the single-user Nix profile, so later bootstrap runs reuse the installation. Home Manager cannot change the login shell, so the bootstrap uses an executable system zsh listed in `/etc/shells`. The `work-wsl` profile changes the account through `sudo chsh` because unprivileged `chsh` can be denied by the WSL distribution's account setup. When native zsh is installed but not registered in `/etc/shells`, bootstrap prints the exact registration command instead of passing an invalid path to `chsh`; rerun bootstrap after registration. The bootstrap does not install desktop or system packages. Before activation, Home Manager's supported `-b` option renames colliding regular files and directories with a timestamped `hm-backup-*` extension instead of deleting them. Home Manager deliberately refuses to back up foreign symlinks, so the managed `.inputrc` explicitly replaces an existing link while leaving that link's target untouched. Inspect without changing anything:

```bash
./bootstrap laptop --check
```

### SSH and GitHub

Home Manager installs OpenSSH on every profile and configures `github.com` to use the `git` user, the conventional `~/.ssh/id_ed25519` key, and an available SSH agent. The laptop profile points `SSH_AUTH_SOCK` at Arch's package-provided user socket. Enable that socket once on a laptop:

```bash
systemctl --user enable --now ssh-agent.socket
```

Create a unique, passphrase-protected key on each machine; never copy a private key into this repository:

```bash
install -d -m 700 ~/.ssh
ssh-keygen -t ed25519 -a 100 -f ~/.ssh/id_ed25519 -C "$USER@$(hostname)"
ssh-add ~/.ssh/id_ed25519
gh auth login --git-protocol ssh --web
ssh -T git@github.com
```

Open a new login shell after the first laptop activation so `SSH_AUTH_SOCK` is present. WSL and server profiles deliberately do not start a user service; use their existing agent or agent forwarding. GitHub CLI stores authentication in the excluded `~/.config/gh/hosts.yml`.

### Home Manager checks

Evaluate and build every profile without activating one:

```bash
nix flake check
```

The `laptop`, `work-wsl`, and `server` checks build their respective Home Manager activation packages.

### Container smoke test

With a working Docker daemon, exercise the fresh-user `work-wsl` bootstrap in an Arch container:

```bash
./tests/container-bootstrap
```

The build installs Nix through `bootstrap`, activates Home Manager twice, verifies representative managed links, confirms that a pre-existing Git config is backed up exactly once, exercises the `.inputrc` foreign-symlink cutover, and proves reactivation is idempotent. It empties the mise tool list only inside the image so the bootstrap test does not download unrelated third-party CLIs.

A container does not emulate the WSL kernel, Windows interop, systemd, or `wslview`. It validates the Arch userspace, Nix installation, Home Manager activation, and collision handling; the real WSL instance still needs a final smoke run.

### CachyOS laptop prerequisites

Use the native package manager for the desktop stack. The managed configuration expects:

- Umbriel (`umbriel-git`, including `xdg-desktop-portal-umbriel-git`), Noctalia, and `noctalia-greeter`
- Foot or Alacritty
- Firefox and Nautilus for the configured launch bindings
- Chromium for the managed WhatsApp web-app launcher
- 1Password from the official `1password` AUR package
- VLC from the signed CachyOS repository
- Obsidian from the signed Arch repository
- the `capitaine-cursors` cursor theme
- `ddcutil` and working DDC permissions for `kvm-toggle`

The laptop profile installs JetBrains Mono Nerd Font, makes it the per-user Fontconfig default for monospace, sans-serif, and serif families, and selects it explicitly in Foot and Alacritty. It also creates a WhatsApp launcher that opens `https://web.whatsapp.com/` in Chromium's app mode with the official web-app icon. Its CachyOS layer links `~/.config/umbriel/config.toml` and `~/.config/noctalia` to editable repository sources; Noctalia's generated `~/.config/umbriel/noctalia.toml` remains machine-local beside the managed config. Umbriel starts Noctalia, uses the scrolling layout, preserves the established application, workspace, media, screenshot, and session bindings where Umbriel has equivalents, and uses the built-in Noctalia theme template. Noctalia turns the displays off after ten idle minutes without locking the session and restores them on activity; manual locking remains available through the Umbriel binding. Home Manager intentionally does not install the compositor, shell, portal, or GUI applications such as Chromium, 1Password, VLC, and Obsidian; it does not enable or replace current user systemd units or manage system desktop infrastructure. Bootstrap retains timestamped backups of colliding managed files. Install the native packages, apply the laptop profile, then select **Umbriel** in the display manager.

The laptop profile also installs `ai-usagebar` and `ai-usagebar-tui` from the pinned upstream flake. The Noctalia community plugin `felipeartur/ai-usagebar` consumes that executable; Noctalia owns plugin enablement, widget placement, and generated plugin state, while provider credentials and the generated `~/.config/ai-usagebar/config.toml` remain machine-local.

#### Noctalia Greeter

The greeter is native system infrastructure, not a Home Manager service. Install it and let the package pull in greetd:

```bash
sudo pacman -Syu noctalia-greeter
command -v noctalia-greeter-session
```

Merge these values into `/etc/greetd/config.toml`; keep the package's existing `[terminal]` section and any unrelated settings:

```toml
[default_session]
command = "/usr/bin/noctalia-greeter-session"
user = "greeter"
```

Initialize the package-owned state, grant `adams` passwordless access only to the constrained appearance-sync action, and replace SDDM at the next boot:

```bash
sudo noctalia-greeter-apply-appearance --setup-system
sudo noctalia-greeter passwordless-sync enable adams
sudo systemctl disable sddm.service
sudo systemctl enable greetd.service
sudo reboot
```

Do not use `disable --now` from the graphical session: that would terminate the current desktop. After reboot, select **Umbriel** once; Noctalia Greeter remembers that session. The managed `[shell.greeter_sync]` setting copies Noctalia's wallpaper, palette, font, and output layout when they change. `/var/lib/noctalia-greeter/greeter.toml`, `sync.toml`, copied wallpapers, and the systemd service selection remain machine-local.

If the greeter does not start, switch to a TTY and inspect `systemctl status greetd`. To restore SDDM for the next boot:

```bash
sudo systemctl disable greetd.service
sudo systemctl enable sddm.service
sudo reboot
```

### WSL prerequisites

Use an Arch-based WSL distribution with `git`, `curl`, `sudo`, and native zsh. Home Manager owns the portable zsh package and configuration; the native executable only provides a system-registered login shell. Bootstrap uses `sudo chsh` for that account-level change because unprivileged `chsh` may be denied in WSL. The profile installs no desktop stack and no user services. When `wslview` is already available, it becomes `BROWSER`; otherwise no browser integration is forced.

The WSL profile does not manage the terminal font or color palette because Windows Terminal renders both on the Windows host. Install JetBrains Mono Nerd Font on Windows, select `JetBrainsMono Nerd Font` as the Windows Terminal profile's font face, and choose any terminal color scheme whose ANSI slots retain their conventional meanings. Shared terminal tools consume those ANSI colors automatically; installing a font or terminal theme inside WSL would affect only Linux GUI applications such as WSLg clients.

If activation stops during `checkLinkTargets`, no managed links have been changed yet; correct the reported ownership conflict and rerun `./bootstrap work-wsl`. A completed Nix installation is reused automatically.

### VPS prerequisites

Create the normal user, install `git` and `curl`, clone to `~/dotfiles`, and run `./bootstrap server`. The profile contains no graphical package or service.

## Apply and update

Apply a profile directly:

```bash
home-manager switch --flake "$HOME/dotfiles#laptop"
home-manager switch --flake "$HOME/dotfiles#work-wsl"
home-manager switch --flake "$HOME/dotfiles#server"
```

Update Home Manager and Nix packages for the active profile:

```bash
nup
```

`nup` updates `~/dotfiles/flake.lock` and applies the profile named by
`DOTFILES_PROFILE`, which Home Manager sets to `laptop`, `work-wsl`, or
`server`.

Update global mise-managed tools:

```bash
mup
mise prune
```

Project runtimes are updated from inside that project, after editing its `mise.toml`:

```bash
mise install
```

## Editable out-of-store links

Home Manager normally copies file content into the immutable Nix store. These modules instead use `config.lib.file.mkOutOfStoreSymlink` for actively edited configuration. For example:

```nix
"nvim".source = config.lib.file.mkOutOfStoreSymlink
  "${config.home.homeDirectory}/dotfiles/config/nvim";
```

After one profile activation, `~/.config/nvim` points at `~/dotfiles/config/nvim`. Editing `~/dotfiles/config/nvim/init.lua` takes effect immediately; another `home-manager switch` is unnecessary. A switch is required when changing Nix modules, package lists, profile membership, or adding/removing managed links.

The stable `~/dotfiles` path is an invariant. Do not activate this flake from another checkout path and expect the editable links to follow it.

## Add configuration

### Add a dotfile

1. Put its editable source under `config/<tool>/`.
2. Add an out-of-store link in `home/common.nix` or the appropriate profile module.
3. Apply that profile once.

Example:

```nix
xdg.configFile."mytool".source = outOfStore "config/mytool";
```

Use a normal Home Manager-managed file for tiny generated/static values that are not edited directly.

### Add a stable portable CLI

Add its nixpkgs attribute to `home/packages.nix`, then apply the profile:

```nix
home.packages = with pkgs; [
  # existing packages
  shellcheck
];
```

Desktop applications and tools requiring system integration remain native OS packages.

### Add a fast-moving global CLI

Add it to `[tools]` in `config/mise/config.toml`, using `mise registry <name>` to confirm the backend, then run `mise install`. Do not put language versions there merely for convenience.

### Add a repository-specific tool

Create or edit that project's `mise.toml` and commit it with the project. This dotfiles repository should not know which Node, Python, Go, pnpm, or Terraform version another repository requires.

## Migration safety

Configuration sources are copied into this repository before Home Manager takes ownership. On first activation, Home Manager preserves colliding regular files and directories as timestamped `hm-backup-*` paths rather than deleting them. Generated wrappers in `~/.local/bin`, inactive terminal variants, package-provided systemd units, OpenCode package/lock files, qalc application state, hardware-specific `hyprmoncfg`, GnuPG state, and credential-bearing GitHub `hosts.yml` remain outside this repository.

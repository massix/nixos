# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

This is a personal Nix **Flake** managing NixOS + macOS machines with Home Manager.
`trunk` is the main branch (not `main`/`master`).

## Machines

- **elendil** — NixOS on a Microsoft Surface Pro (`x86_64-linux`): a NixOS
  *system* config plus a home config. Uses a custom Zen + linux-surface kernel
  from `pkgs/kernel/`.
- **mgengarelli** — macOS (`aarch64-darwin`): **Home Manager + nix-darwin**
  (`darwinConfigurations.work-darwin`, `system/work-darwin/`). Homebrew (via
  nix-darwin) manages GUI apps; agenix decrypts a system-level secret (Cloudflare
  CA cert) at activation, separate from the home-manager-level `homeage` pipeline.
- **massi@mithrandir** — macOS (`aarch64-darwin`): **Home Manager + nix-darwin**
  (`darwinConfigurations.mithrandir`, `system/mithrandir/`). Homebrew (via
  nix-darwin) manages GUI apps. CLI tools and dotfiles via Home Manager.
- **mgengarelli@curunir** — macOS (`x86_64-darwin`) on a Surface Laptop 3
  running OpenCore. **Home Manager + nix-darwin** (Homebrew for GUI apps).
  Uses a pinned nixpkgs (`nixos-26.05`) because nixpkgs dropped
  `x86_64-darwin` support after that release. Overlays are disabled
  (`pkgSet pinned "x86_64-darwin" false`) — see `flake.nix`.
  **`curunir` and `mgengarelli@curunir` (x86_64-darwin) ARE built in CI** —
  on the `macos-26-intel` runner. nixpkgs dropped `x86_64-darwin` after
  nixos-26.05, hence the `pinned` input.

State version: `24.05`. Systems: `x86_64-linux`, `aarch64-darwin`, `x86_64-darwin`.

## Commands

```bash
# Doctor: verify required tools are installed
just doctor
# Lint (statix + deadnix + luacheck + yamllint + actionlint + just)
just lint
# Format nix + lua + yaml + just; or check without writing
just format
just check-format

# Validate ALL configs — REQUIRED after any .nix change
just check                       # nix flake check --no-build --all-systems
just check-build                 # nix flake check (builds)
just show                        # list every configuration/output

# Build (does not apply)
just build mgengarelli    # macOS home
just build massi@elendil  # linux home
just build elendil        # NixOS system
just build work-darwin    # macOS system (work)
just build mithrandir     # macOS system (mithrandir)

# Apply (only with explicit authorization — see rules below)
just switch elendil              # NixOS system
just switch-home mgengarelli     # home config

# Update flake inputs
just update                      # all inputs
just upgrade                     # update then check

# CI parity (local)
just ci

# Debug an evaluated value
nix eval --raw '.#homeConfigurations.mgengarelli.config.<attr>'
```

Raw `nix build` lines still useful:

```bash
nix build ".#homeConfigurations.mgengarelli.activationPackage"          # macOS home
nix build ".#homeConfigurations.\"massi@elendil\".activationPackage"    # linux home
nix build ".#nixosConfigurations.elendil.config.system.build.toplevel"  # NixOS system
nix build ".#darwinConfigurations.work-darwin.config.system.build.toplevel"  # macOS system (work)
nix build ".#darwinConfigurations.mithrandir.config.system.build.toplevel"  # macOS system (mithrandir)
```

`direnv` (`.envrc` = `use flake`) loads the devShell with all linters and
language servers. There is no unit-test suite — `nix flake check` is the test.

### CI parity

`just ci` runs `lint` + `check-format` + `check` (the all-systems evaluation).
CI runs the same `lint` + `check-format` in its `lint` job, then adds the
per-target builds on their matching runner OS (`ubuntu-latest`, `macos-26`
arm64, `macos-26-intel` x86_64). Recipe groups: `meta`, `lint`,
`format`, `check`, `build`, `host`, `update`, `ci`.

## Rules

- **Run `just check` after editing any `.nix` file** — it catches errors before
  a build.
- **Never** run `nixos-rebuild`/`home-manager switch`, `git commit`, or
  `git push` without explicit authorization. Present a plan and wait for sign-off.
- If asked to make changes while on `trunk`, **propose creating and switching to
  a branch first**.
- **Planning-first**: analyze → draft a task list → present it → execute only
  after sign-off.
- **Be direct**: don't be sycophantic ("Excellent idea!"). Challenge weak
  requests and push toward productive brainstorming during planning.
- **Secrets**: never log or expose `.age` contents, keys, or tokens; treat
  `.env`, `*.key`, `*.pem`, `secrets/*` as off-limits.

## Architecture (the big picture)

### Evaluation flow — `flake.nix`
A per-system bundle is built by `pkgSet system` (`config` + the **overlay
list** + the resulting `pkgs` + `helpers` imported from `lib/`). Outputs are then
assembled:
- `darwinSet` → `homeConfigurations."mgengarelli"` (extraModule `./home/work-darwin`)
  and `darwinConfigurations.work-darwin` (agenix + `./system/work-darwin`)
- `curunirSet` → `homeConfigurations."mgengarelli@curunir"` (extraModule `./home/curunir`)
  and `darwinConfigurations.curunir` (nix-darwin + Homebrew)
- `linuxSet` → `nixosConfigurations."elendil"` + `homeConfigurations."massi@elendil"` (extraModule `./home/elendil`)
- `commonStuff` (via `flake-utils`) → `devShells.default` and `packages` (from `pkgs/`).

### `lib/default.nix` — `mkHome` / `mkSystem`
Every configuration goes through one of these two factory functions.
- `mkHome` injects a **base module list** shared by both home configs
  (`secrets`, `neovim`, `cli-tools.nix`, `fish.nix`, `fonts.nix`, `git.nix`,
  `devops.nix`, `firefox.nix`, `ghostty.nix`, `opencode`, `claude-code`), then
  appends per-host `extraModules`. **To add a home module globally, add it to
  this list.** It also sets home-level `nix`/`homeage`/`home` defaults and an
  `nvd diff` activation report.
- `mkSystem` wraps `nixpkgs.lib.nixosSystem` with shared `nix` GC/cache settings.

### The `massix.*` module convention
Each module in `home/modules/` defines options under `options.massix.<name>`
(an `enable = mkEnableOption` plus settings) and gates everything behind
`config = mkIf cfg.enable {...}`. The base list in `lib/` *imports* modules;
the host entrypoints — `home/work-darwin/default.nix` (macOS work),
`home/mithrandir/default.nix` (macOS mithrandir), `home/curunir/default.nix`
(macOS curunir), and `home/elendil/default.nix` (Linux) — *enable & configure*
them via the `massix.<name>` namespace.

### Secrets pipeline (`homeage` + shell catalogue)
Secrets are age-encrypted `.age` files decrypted at activation by **homeage**
(configured in `lib/default.nix`; identity at `~/.age/key.txt`, mount differs
darwin vs linux). A module declares
`homeage.file.<name> = { source = ./secrets/x.age; symlinks = [ "~/.x" ]; }`.
For values a program needs as an **environment variable** (e.g. MCP tokens),
the shell-agnostic catalogue `massix.cli-tools.environment.secretFiles`
(`home/modules/cli-tools.nix`) lists `{ name, file; }` pairs — currently
`GH_MCP_TOKEN` and `JIRA_MCP_TOKEN` (hosts may add more, e.g. `GITLAB_MCP_TOKEN`).
The fish module renders that catalogue with `set -gx` in `interactiveShellInit`.
The `zshenv` module (`massix.zshenv.enable`, enabled on the three macOS hosts
only) renders the same catalogue into `~/.zshenv`, read by every zsh including
the non-interactive `zsh -c` spawned by GUI apps such as opencode-desktop (home-manager's
own zsh module is disabled globally, so the file is owned there). Each entry is
exported only if its file is readable, and only the file *path* is in the nix
store. Trade-off: every process started from any zsh inherits these tokens.

### AI assistant / MCP module pattern
`opencode`, `claude-code` (and the `gemini` placeholder) share a pattern: a
`massix.<tool>` module with an `mcps` enum option selecting from a catalogue of
MCP server definitions, filtered to the enabled ones and serialized to a
read-only JSON config. Secrets are emitted as `${ENV_VAR}` placeholders the tool
expands at launch — never inlined. The catalogue is duplicated per tool because
each tool's config schema differs.

Platform-specific packages that may not build everywhere (e.g. `mcp-atlassian`
on `x86_64-darwin`) are exposed as `mkPackageOption` so host configs can override
them with stubs. See `massix.opencode.mcp-atlassian-package` for an example.

**opencode agents** (`massix.opencode.agents.enable`, v2 dialect only): Zeus
is the read-only orchestrator that scopes requests into tasks, plans acceptance
criteria, and delegates — never designs the solution and never writes. Athena
owns configuration/DevOps and Poseidon owns code/development; both own the
investigation and design of their change and treat a prescribed implementation
as intent to verify rather than a spec to copy. Hades remains the quick helper
and the only agent that performs git writes. Prompts live in
`home/modules/opencode/agents/*.md` (read via `builtins.readFile`, so new files
must be `git add`ed before flake evaluation); the permission rules and per-agent
`models` options are in `home/modules/opencode/default.nix`. Each `models`
option is an ordered, non-empty fallback chain: the first entry is the agent's
`model`, the rest are used by Zeus to re-launch a subagent (via the `subagent`
tool's `model` parameter) when its provider is out of credits or unavailable
(OpenCode has no native fallback). The module generates a "Model fallback
chains" section from these lists and appends it to Zeus's prompt; for Zeus
himself the extra entries are only suggested to the user (`/models`). The
`opencode/*` free entries are privacy-safe picks and time-limited, so their IDs
may need updating. Zeus and Hades no
longer share a ruleset: Zeus = `zeusRules` (edit denied, shell allowed except the
`zeusShellDeny` list of write commands; the prompt forbids modifications); Hades =
full rights plus `gitAskRules` (destructive git ops prompt via `ask`).
`agents.hideBuiltins` disables OpenCode's built-in `build` and `plan` agents.

`claude-code` is special in *how* it loads config: Claude Code mutates
`~/.claude.json` and `~/.claude/settings.json`, so neither can be a read-only
nix symlink. The module instead writes `~/.claude/mcp.json` +
`~/.claude/nix-settings.json` and ships a `claudeWrapped` `writeShellApplication`
installed as `claude`, which bakes `--mcp-config … --settings …` (plus
`--strict-mcp-config` when enabled) into every invocation — no shell alias, so
Neovim plugins and scripts get the same config (`home/modules/claude-code/default.nix`).

### Neovim configuration (module loading + symlinking)
`home/modules/neovim/default.nix` is the module; it also `imports = [ ./languages ]`,
which contributes every LSP server / formatter / linter as `home.packages` plus
`yamllint`/`yamlfmt` config. Key mechanics:

- **The Lua config is NOT copied into the nix store.** Instead it is exposed via
  an **out-of-store symlink**: `~/.config/nvim/lua` →
  `${xdg.configHome}/nixos/home/modules/neovim/files/lua` (built with
  `config.lib.file.mkOutOfStoreSymlink` and the `mkAbsolutePath` helper). This
  assumes the repo is checked out at `~/.config/nixos`, and means **editing a
  `files/lua/massix/*.lua` file takes effect on the next nvim launch with no
  rebuild**. Only `lua/`, a generated `.luarc.json`, and the spell files are
  linked — deliberately *not* the whole `~/.config/nvim` dir (linking the whole
  dir breaks the plugin manager), so nvim keeps that dir writable.
- **Plugins are managed at runtime, not by Nix.** `programs.neovim.initLua`
  bootstraps `mini.nvim` by `git clone`ing it into
  `~/.local/share/nvim/site/pack/deps/start/mini.nvim` on first run, then uses
  `mini.deps` to manage the rest. Nix only provides the neovim package + system
  tools (tree-sitter, ripgrep, fzf, luarocks, clipboard, …).
- **Lua entry flow**: `initLua` → `require("massix.entrypoint").configure()`
  (`files/lua/massix/entrypoint/init.lua`). That pulls in the `massix` aggregator
  (`files/lua/massix/init.lua`) and runs three phases — synchronous
  options/keybindings/autocmds, then `MiniDeps.now(...)` for startup-critical
  plugins, then `MiniDeps.later(...)` for deferred ones. Each `massix.<feature>()`
  call maps to a `files/lua/massix/<feature>.lua` module.
- `.luarc.json` is **generated by Nix** (`generateLuarc`) so the Lua language
  server resolves the neovim runtime + plugin paths. Spell files (it/en/fr) are
  fetched as derivations and symlinked into `~/.config/nvim/spell`.

### Zed editor (`massix.zed-editor`)
`home/modules/zed-editor/default.nix` configures Zed as a third editor next to
Neovim and Helix (enabled on mithrandir and work-darwin). The app itself is a
Homebrew cask in `system/<host>/default.nix` (`package = null`); Nix generates
a read-only `settings.json` with `mutableUser* = false`, and `cfg.settings`
merges last over the generated defaults. Language servers and formatters mirror
the Neovim/Helix catalogues using absolute store paths (needed for a
Dock-launched GUI app); with `lsp.<id>.binary.path` set, Zed skips adapter
default args, so `binary.arguments` are explicit. `nixd.*` selects the local
flake's option sources, `opencode acp` is declared as a custom ACP agent, and
extensions/grammars are runtime downloads outside Nix.

Deviations: efm linting is deferred (Zed has no efm extension, so yamllint,
statix, deadnix, hadolint, luacheck, pylint, dotenv-linter and actionlint are
not Zed diagnostics), `defaultEditor` stays off (`EDITOR=nvim`), and Helix-style
modal editing is opt-in via `massix.zed-editor.helixMode` (default false;
`helix_mode` + `vim.use_system_clipboard = "never"`). Toggling modes inside Zed
cannot persist to the read-only `settings.json`. `massix.zshenv`'s `~/.zshrc`
only execs fish for interactive terminals, so Zed's `zsh -l -i -c` env capture
sees `~/.zshenv` secrets; `terminal.shell` is fish and `load_direnv = "direct"`.

### Custom packages & overlays
`pkgs/` holds custom derivations (`kernel`, `tanzu`, `tridentctl`), exposed as
flake `packages` and re-injected as an overlay (`(_: _: self.packages.${system})`)
so they appear as `pkgs.<name>` everywhere. Other overlays in `flake.nix`: NUR,
ghostty, purescript, plus `overrideAttrs` workarounds (nushell/direnv
`doCheck = false`, a KDE `plasma-workspace` XDG_DATA_DIRS fix).

## Repository layout

```
flake.nix            # entry point: pkgSet, overlays, darwin/linux/common outputs
justfile             # task runner: every CI command is a recipe here
.yamllint.yaml       # repo-level yamllint config
.yamlfmt             # repo-level yamlfmt config
lib/                 # mkHome / mkSystem factories + shared utilities
pkgs/                # custom derivations (kernel, tanzu, tridentctl)
home/
  modules/           # massix.* home modules (neovim, cli-tools, fish, opencode, claude-code, ...)
  work-darwin/       # macOS (mgengarelli) host config
  mithrandir/        # macOS (massi@mithrandir) host config
  curunir/           # macOS (mgengarelli@curunir) host config
  elendil/           # linux (massi@elendil) host config
system/work-darwin/  # nix-darwin system config for mgengarelli (Homebrew + agenix)
system/mithrandir/   # nix-darwin system config for mithrandir (Homebrew)
system/elendil/      # NixOS system config for the Surface Pro
.github/workflows/   # CI
```

## Code style

- **Nix**: idiomatic — prefer `lib`/builtins/Nixpkgs functions and the module
  system over custom code; use `lib.mkIf`/`lib.mkMerge` over ad-hoc conditionals;
  keep functions pure. Format with `nixfmt` (RFC style). Files: `kebab-case.nix`.
- **Lua** (`home/modules/neovim/files/`): 2-space indent, 120 col, `snake_case`
  vars/functions, `PascalCase` modules, always `local` at module scope. Format
  with `stylua`; lint with `luacheck`. Files: `snake_case.lua`.
- **YAML**: 2-space indent; `yamlfmt`/`yamllint`; `actionlint` for workflows.

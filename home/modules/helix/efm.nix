{ pkgs }:
let
  yamlFormat = pkgs.formats.yaml { };

  # Helix cannot run linters, only LSP servers.  efm-langserver wraps the
  # command line linters Neovim runs through nvim-lint and publishes their
  # output as LSP diagnostics.  Only linters that read the buffer from stdin
  # (or at least print a parsable `file:line` format) are wired up here;
  # commands are bare names, resolved through PATH like the language servers
  # (the binaries come from `home/modules/neovim/languages`).
  yamllint = {
    lint-command = "yamllint -f parsable -";
    lint-stdin = true;
    lint-ignore-exit-code = true;
    lint-source = "yamllint";
    lint-formats = [
      "%f:%l:%c: [%trror] %m"
      "%f:%l:%c: [%tarning] %m"
    ];
  };

  actionlint = {
    lint-command = "actionlint -oneline -no-color -";
    lint-stdin = true;
    lint-ignore-exit-code = true;
    lint-source = "actionlint";
    lint-formats = [ "%f:%l:%c: %m" ];
  };

  statix = {
    lint-command = "statix check --stdin --format errfmt";
    lint-stdin = true;
    lint-ignore-exit-code = true;
    lint-source = "statix";
    lint-formats = [ "%f>%l:%c:%t:%n:%m" ];
  };

  hadolint = {
    lint-command = "hadolint --no-color -";
    lint-stdin = true;
    lint-ignore-exit-code = true;
    lint-source = "hadolint";
    lint-formats = [ "%f:%l %m" ];
  };

  luacheck = {
    lint-command = "luacheck --formatter plain --codes --filename \${INPUT} -";
    lint-stdin = true;
    lint-ignore-exit-code = true;
    lint-source = "luacheck";
    lint-formats = [ "%f:%l:%c: %m" ];
  };

  pylint = {
    lint-command = "pylint --from-stdin \${INPUT} --msg-template '{path}:{line}:{column}: {msg_id}: {msg} ({symbol})'";
    lint-stdin = true;
    lint-ignore-exit-code = true;
    lint-source = "pylint";
    lint-formats = [ "%f:%l:%c: %m" ];
  };

  # dotenv-linter has no stdin mode: it lints the file on disk, so only on save.
  dotenv-linter = {
    lint-command = "dotenv-linter check --plain --skip-updates \${INPUT}";
    lint-on-save = true;
    lint-ignore-exit-code = true;
    lint-source = "dotenv-linter";
    lint-formats = [ "%f:%l %m" ];
  };

  # Keys are the LSP language ids sent by Helix (the Helix language names).
  languages = {
    yaml = [ yamllint ];
    docker-compose = [ yamllint ];
    gitlab-ci = [ yamllint ];
    github-actions = [
      yamllint
      actionlint
    ];
    ansible = [ yamllint ];
    nix = [ statix ];
    dockerfile = [ hadolint ];
    lua = [ luacheck ];
    python = [ pylint ];
    env = [ dotenv-linter ];
  };
in
{
  configFile = yamlFormat.generate "efm-langserver.yaml" {
    version = 2;
    inherit languages;
  };
}

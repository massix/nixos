local M = {}

M.formatter = function()
  MiniDeps.add({ source = "stevearc/conform.nvim" })
  MiniDeps.add({ source = "mfussenegger/nvim-lint" })
  local autoformat = true

  require("conform").setup({
    formatters_by_ft = {
      bash = { "shellcheck" },
      clojure = { "cljfmt" },
      fish = { "fish_indent" },
      gleam = { "gleam" },
      go = { "gofumpt" },
      hcl = { "packer_fmt" },
      java = { "google-java-format" },
      javascript = { "prettier" },
      json = { "json_expanded" },
      jsonc = { "json_expanded" },
      just = { "just" },
      lua = { "stylua" },
      nix = { "nixfmt" },
      python = { "ruff_format" },
      rust = { "rustfmt" },
      typescript = { "prettier" },
      typst = { "typstyle" },
      yaml = { "yamlfmt" },
    },
    formatters = {
      -- Every object and array expanded, comments kept (JSONC).  Same
      -- arguments as the Zed and Helix modules.  `biome` comes from nix, not
      -- from a project's node_modules, since `--json-formatter-expand` needs a
      -- recent version.
      json_expanded = {
        command = "biome",
        stdin = true,
        args = {
          "format",
          "--stdin-file-path",
          "$FILENAME",
          "--json-formatter-expand=always",
          "--json-formatter-indent-style=space",
          "--json-formatter-indent-width=2",
          "--json-parse-allow-comments=true",
          "--json-parse-allow-trailing-commas=true",
        },
      },
    },
    default_format_opts = { lsp_format = "fallback", timeout_ms = 2000 },
    format_on_save = function(_)
      if autoformat then
        return {}
      else
        return
      end
    end,
  })

  vim.filetype.add({
    pattern = {
      [".*/.github/workflows/.*%.yml"] = "yaml.ghaction",
      [".*/.github/workflows/.*%.yaml"] = "yaml.ghaction",
    },
  })

  require("lint").linters_by_ft = {
    yaml = { "yamllint" },
    terraform = { "tfsec", "trivy", "terraform_validate" },
    nix = { "statix", "deadnix" },
    dockerfile = { "hadolint" },
    fish = { "fish" },
    bash = { "shellcheck" },
    sh = { "shellcheck" },
    go = { "golangcilint" },
    ghaction = { "actionlint" },
    lua = { "luacheck" },
    ansible = { "ansible_lint" },
    git = { "gitlint" },
    dotenv = { "dotenv_linter" },
    editorconfig = { "editorconfig-checker" },
    gitcommit = { "commitlint" },
    python = { "pylint" },
    clojure = { "clj-kondo" },
  }

  vim.api.nvim_create_autocmd({ "BufWritePost" }, {
    callback = function()
      require("lint").try_lint()
    end,
  })

  require("which-key").add({
    { "<leader>cF", group = "format" },
    {
      "<leader>cFf",
      function()
        require("conform").format({ lsp_fallback = true })
      end,
      desc = "Format Document",
    },
    {
      "<leader>cFt",
      function()
        autoformat = not autoformat
        if autoformat then
          vim.notify("Autoformatting on")
        else
          vim.notify("Autoformatting off")
        end
      end,
      desc = "Toggle Autoformatting",
    },
  })
end

return M

vim.g.mapleader = " "

--------------------------------------------------------------------------
-- General settings
--------------------------------------------------------------------------
vim.opt.updatetime = 250

-- Reload a buffer from disk when another process changes the underlying
-- file, as long as this buffer has no unsaved local edits - `checktime`'s
-- own behavior, not reimplemented here, so a modified buffer still gets
-- the usual "changed since editing started" prompt instead of being
-- silently overwritten. `autoread` alone is a no-op in terminal Vim/Neovim
-- without something to actually trigger `checktime` - it only checks on
-- specific events, it doesn't poll. FocusGained catches switching back to
-- the terminal from outside (if the terminal forwards focus events - not
-- guaranteed through tmux/herdr panes), BufEnter catches switching
-- buffers/windows inside Neovim itself, and CursorHold/CursorHoldI (after
-- `updatetime` ms idle, set above) catches sitting on an unchanged buffer
-- while another process edits the file underneath it.
vim.opt.autoread = true
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold", "CursorHoldI" }, {
  desc = "Reload buffers changed on disk by another process",
  callback = function()
    if vim.fn.mode() ~= "c" then
      vim.cmd("checktime")
    end
  end,
})
vim.api.nvim_create_autocmd("FileChangedShellPost", {
  desc = "Notify after a buffer is auto-reloaded from disk",
  callback = function()
    vim.notify("File changed on disk, buffer reloaded", vim.log.levels.WARN)
  end,
})

vim.opt.tabstop = 2
vim.opt.shiftwidth = 2
vim.opt.softtabstop = 2
vim.opt.expandtab = true

vim.opt.number = true

vim.opt.listchars = { trail = "·", tab = "»·" }
vim.opt.list = true

vim.opt.swapfile = false

-- Route the unnamed register to the system clipboard so yank/delete/paste
-- always hits it -- no separate register to think about, and it's what
-- lets you move text between vim buffers and other tmux/herdr panes.
vim.opt.clipboard = "unnamed,unnamedplus"

-- Copy via OSC 52 (forced, since autodetection is unreliable through
-- ssh + herdr), but paste from the local unnamed register: herdr forwards
-- OSC 52 writes but doesn't answer reads, so the stock osc52 paste would
-- stall ~10s on every p/P waiting for a response that never comes.
-- External content comes in via the terminal's own paste (bracketed
-- paste) instead.
vim.g.clipboard = {
  name = "OSC 52",
  copy = {
    ["+"] = require("vim.ui.clipboard.osc52").copy("+"),
    ["*"] = require("vim.ui.clipboard.osc52").copy("*"),
  },
  paste = {
    ["+"] = function() return vim.split(vim.fn.getreg('"'), "\n") end,
    ["*"] = function() return vim.split(vim.fn.getreg('"'), "\n") end,
  },
}

vim.opt.scrolloff = 3

vim.opt.ignorecase = true
vim.opt.smartcase = true

vim.keymap.set({ "n", "x", "o" }, "j", "gj", { desc = "Move by display line" })
vim.keymap.set({ "n", "x", "o" }, "k", "gk", { desc = "Move by display line" })

vim.keymap.set("n", "<Space>", ":nohlsearch<Bar>:echo<CR>", { silent = true, desc = "Clear search highlight" })

vim.keymap.set("n", "<leader>d", '"=strftime("%a %m/%e/%Y")<CR>P', { desc = "Insert timestamp" })

vim.keymap.set("n", "<leader>e", "a<%=  %><esc>hhi", { desc = "Insert ERB output tag" })
vim.keymap.set("n", "<leader>E", "a<%  %><esc>hhi", { desc = "Insert ERB tag" })

-- Send the visual selection to the todo app through `todo-add` (on PATH
-- where it's installed): the first line becomes the title, the rest the
-- description. The same <leader>t as .vimrc's CreateTodoFromSelection, which
-- Neovim doesn't read. getregion() returns exactly what's selected in any
-- visual mode - characterwise, linewise (V) or block - so there are no
-- column bounds to trim by hand.
vim.keymap.set("x", "<leader>t", function()
  local lines = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = vim.fn.mode() })
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
  if vim.fn.executable("todo-add") == 0 then
    vim.notify("todo-add isn't on PATH", vim.log.levels.ERROR)
    return
  end
  local result = vim.trim(vim.fn.system("todo-add", table.concat(lines, "\n")))
  vim.notify(result, vim.v.shell_error == 0 and vim.log.levels.INFO or vim.log.levels.ERROR)
end, { desc = "Send selection to todo-add" })

--------------------------------------------------------------------------
-- Colors
--------------------------------------------------------------------------
vim.opt.termguicolors = true

-- Hand-extracted from danilo-augusto/vim-afterglow -- see colors/afterglow.lua
vim.cmd.colorscheme("afterglow")

vim.opt.cursorline = true
vim.opt.cursorcolumn = true
vim.opt.colorcolumn = "80,100,120"

--------------------------------------------------------------------------
-- Resolve symlinked buffers to their real path (e.g. ~/.config/nvim/init.lua,
-- symlinked from this dotfiles repo via install_dotfiles.sh). Without this,
-- opening a file through a symlink and later reaching the same file by its
-- real path (e.g. via fzf-lua) creates two separate buffers for one file,
-- which fzf-lua can't reconcile ("Unable to add buffer").
--------------------------------------------------------------------------
vim.api.nvim_create_autocmd("BufReadPost", {
  desc = "Resolve symlinks to a single canonical buffer per file",
  callback = function(args)
    if vim.bo[args.buf].buftype ~= "" then return end
    local name = vim.api.nvim_buf_get_name(args.buf)
    local real = vim.loop.fs_realpath(name)
    if real and real ~= name then
      pcall(vim.api.nvim_buf_set_name, args.buf, real)
    end
  end,
})

--------------------------------------------------------------------------
-- Plugin manager (lazy.nvim)
--------------------------------------------------------------------------
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.loop.fs_stat(lazypath) then
  vim.fn.system({
    "git", "clone", "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable",
    lazypath,
  })
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  {
    "nvim-treesitter/nvim-treesitter",
    -- `main` is a full, incompatible rewrite of the plugin (no more
    -- `configs.setup`; highlight/indent are enabled per-filetype below
    -- instead of via a config table) and requires Neovim 0.12+, which is
    -- what install_neovim_binary (scripts/dev_box/lib/neovim.sh) tracks -
    -- see that file for why this box doesn't stay on an older pinned
    -- Neovim release. `master`, the old API this used to run on, is frozen
    -- for 0.10/0.11 and stopped tracking Neovim's core treesitter changes,
    -- which is what broke highlighting here (main.lua:596 `attempt to call
    -- method 'range' (a nil value)`) once install_neovim_binary moved this
    -- box to 0.12.
    branch = "main",
    lazy = false,
    build = ":TSUpdate",
    dependencies = {
      -- Treesitter-aware replacement for tpope/vim-endwise -- auto-inserts
      -- "end"/"endif"/etc. by reading the real syntax tree instead of
      -- regex, so it works reliably for Ruby and Lua under Neovim.
      "RRethy/nvim-treesitter-endwise",
    },
    config = function()
      -- Parser names, per `:h nvim-treesitter-supported-languages` - what
      -- `install()` and `:TSUpdate` take.
      local parsers = {
        "bash", "css", "elixir", "embedded_template", "erlang", "go",
        "html", "javascript", "json", "lua", "markdown", "markdown_inline",
        "perl", "python", "query", "ruby", "tsx", "typescript", "vim",
        "vimdoc", "yaml",
      }
      require("nvim-treesitter").install(parsers)

      -- Buffer filetypes to attach treesitter to - not the same list as
      -- `parsers` above: markdown_inline has no buffer of its own (only
      -- reached via injection from markdown), and embedded_template/tsx/
      -- vimdoc are parser names whose filetypes are actually eruby/
      -- typescriptreact/help.
      local filetypes = {
        "bash", "css", "elixir", "eruby", "erlang", "go",
        "html", "javascript", "json", "lua", "markdown",
        "perl", "python", "query", "ruby", "typescriptreact", "typescript",
        "vim", "help", "yaml",
      }
      vim.api.nvim_create_autocmd("FileType", {
        pattern = filetypes,
        callback = function()
          vim.treesitter.start()
          -- Indentation support is still marked experimental upstream but
          -- was already relied on here under `master`'s indent.enable.
          vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
        end,
      })
    end,
  },
  {
    "christoomey/vim-tmux-navigator",
    lazy = false,
    init = function()
      -- vim-herdr-navigation (below) maps Ctrl-h/j/k/l unconditionally and
      -- falls back to :TmuxNavigate* commands itself, so we only want
      -- tmux-navigator's commands, not its own competing keymaps.
      vim.g.tmux_navigator_no_mappings = 1
    end,
  },
  {
    "ibhagwan/fzf-lua",
    keys = {
      { "<C-p>", "<cmd>FzfLua files<cr>", desc = "Find files" },
    },
    opts = {},
  },
  {
    "lewis6991/gitsigns.nvim",
    opts = {
      on_attach = function(bufnr)
        vim.keymap.set("n", "<leader>gb", require("gitsigns").toggle_current_line_blame,
          { buffer = bufnr, desc = "Toggle git blame" })
      end,
    },
  },
  {
    "windwp/nvim-autopairs",
    event = "InsertEnter",
    opts = {},
  },
  {
    "kylechui/nvim-surround",
    version = "^4.0.0",
    event = "VeryLazy",
    opts = {},
  },
  {
    "saghen/blink.cmp",
    -- v2 is under active development with breaking changes; pin to the
    -- stable v1 line (ships prebuilt fuzzy-matcher binaries).
    version = "1.*",
    dependencies = { "rafamadriz/friendly-snippets" },
    ---@module 'blink.cmp'
    ---@type blink.cmp.Config
    opts = {
      -- "enter" preset maps <CR> to accept the selected item (falling back
      -- to a normal newline when nothing's selected/menu is closed).
      keymap = { preset = "enter" },
      appearance = { nerd_font_variant = "mono" },
      completion = {
        documentation = { auto_show = false },
        -- Auto-highlight the top match so <CR> accepts it immediately,
        -- without needing to navigate to it first.
        list = { selection = { preselect = true } },
      },
      sources = { default = { "path", "snippets", "buffer" } },
      fuzzy = { implementation = "prefer_rust_with_warning" },
    },
    opts_extend = { "sources.default" },
  },
  {
    -- File-type icons for fzf-lua and oil.nvim (both auto-detect and use
    -- this if it's present -- no extra config needed on their end).
    -- Needs a Nerd Font selected as the terminal's font to render
    -- correctly; see lib/neovim.sh's install_nerd_font.
    "nvim-tree/nvim-web-devicons",
    opts = {},
  },
  {
    -- Symbol outline sidebar, runs off treesitter (no LSP in this setup)
    -- -- orienting fast in a large/unfamiliar file without hunting line
    -- by line, e.g. after an AI-generated edit.
    "stevearc/aerial.nvim",
    keys = {
      { "<leader>a", "<cmd>AerialToggle<cr>", desc = "Toggle symbol outline" },
    },
    opts = {},
  },
  {
    "stevearc/oil.nvim",
    keys = {
      -- oil takes over the current window/buffer rather than opening a
      -- split or float, so open a fresh tab first to keep it out of the
      -- way of whatever's already open. Seed it with the directory of the
      -- buffer that was current beforehand -- tabnew's new buffer is
      -- unnamed, so a bare `:Oil` there would fall back to nvim's launch
      -- cwd instead. If oil's already the current buffer (i.e. its own
      -- tab), close that tab instead of stacking another one -- symmetric
      -- with the tabnew that opened it.
      {
        "<leader>n",
        function()
          if vim.bo.filetype == "oil" then
            vim.cmd("tabclose")
            return
          end
          local dir = vim.fn.expand("%:p:h")
          vim.cmd("tabnew")
          vim.cmd("Oil " .. vim.fn.fnameescape(dir))
        end,
        desc = "Open oil (new tab)",
      },
    },
    opts = {
      view_options = {
        show_hidden = true,
      },
    },
  },
  {
    "nvim-lualine/lualine.nvim",
    opts = {
      -- "auto" derives a theme from the current colorscheme's own highlight
      -- groups (Normal, StatusLine, etc.) -- afterglow doesn't ship a
      -- dedicated lualine theme, so this is what picks up its palette.
      options = { theme = "auto" },
      -- Drop encoding/fileformat/filetype (the default lualine_x); keep
      -- mode, branch/diff/diagnostics, filename, progress, and location.
      sections = { lualine_x = {} },
    },
  },
  {
    "stevearc/conform.nvim",
    event = { "BufWritePre" },
    cmd = { "ConformInfo" },
    -- A machine can add formatters without editing this file by providing
    -- lua/local_conform.lua, returning any of `formatters`, `formatters_by_ft`
    -- (which replaces the entry for that filetype) and `timeout_ms_by_ft`. The
    -- work overlay uses it to format projects inside their dev containers.
    opts = function()
      local has_local, local_conform = pcall(require, "local_conform")
      if not has_local then local_conform = {} end

      local timeout_ms_by_ft = local_conform.timeout_ms_by_ft or {}

      return {
        formatters = local_conform.formatters or {},
        formatters_by_ft = vim.tbl_extend("force", {
          elixir = { "mix" },
        }, local_conform.formatters_by_ft or {}),
        format_on_save = function(bufnr)
          return { timeout_ms = timeout_ms_by_ft[vim.bo[bufnr].filetype] or 500 }
        end,
      }
    end,
  },
  {
    "iamcco/markdown-preview.nvim",
    ft = { "markdown" },
    cmd = { "MarkdownPreviewToggle", "MarkdownPreview", "MarkdownPreviewStop" },
    build = function() vim.fn["mkdp#util#install"]() end,
    keys = {
      -- <leader>m, not the plugin's own suggested <C-p> -- that's already
      -- bound to fzf-lua's file finder above.
      { "<leader>m", "<cmd>MarkdownPreviewToggle<cr>", desc = "Toggle markdown preview" },
    },
  },
  {
    "folke/snacks.nvim",
    lazy = false,
    priority = 1000,
    ---@type snacks.Config
    opts = {
      -- Only the notifier module -- nicer vim.notify() popups. Every other
      -- snacks.nvim feature (dashboard, picker, etc.) stays off since it's
      -- not listed here.
      notifier = {},
    },
  },
})

--------------------------------------------------------------------------
-- vim-herdr-navigation (Ctrl-h/j/k/l across herdr panes, tmux panes, and
-- Neovim splits - https://github.com/paulbkim-dev/vim-herdr-navigation)
-- Falls back to tmux-navigator when outside herdr, and to plain wincmd
-- when outside both, so this works everywhere.
-- Globbed since herdr installs plugins under a path with a content hash.
--
-- Inside tmux, tmux is the multiplexer around this Neovim even when herdr is
-- further out (an app started from herdr that runs tmux): HERDR_PANE_ID is
-- inherited there, and vim-herdr-navigation checks it before TMUX, so it
-- would move focus in herdr instead of tmux. tmux-navigator takes the keys
-- there instead.
--------------------------------------------------------------------------
local inside_tmux = vim.env.TMUX ~= nil and vim.env.TMUX ~= ""
local herdr_nav = vim.fn.glob("~/.config/herdr/plugins/github/vim-herdr-navigation-*/editor/nvim.lua")
if herdr_nav ~= "" and not inside_tmux then
  dofile(vim.fn.expand(herdr_nav))
else
  for key, direction in pairs({ h = "Left", j = "Down", k = "Up", l = "Right" }) do
    vim.keymap.set("n", "<C-" .. key .. ">", "<cmd>TmuxNavigate" .. direction .. "<cr>",
      { silent = true, desc = "Navigate " .. direction:lower() .. " (Neovim split or tmux pane)" })
  end
end

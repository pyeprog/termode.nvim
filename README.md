# termode.nvim

English · [简体中文](README.zh-CN.md)

<p align="center">
  <img src="raccoon.png" alt="termode">
</p>

## Why Neovim’s built-in terminal sucks (biased for sure!)

- Can you `ciw` to change a word? `"ap` to paste from register a? Bro, try `i` to insert at your cursor spot! Can you do that?
- Seriously, do you know how to get out of Terminal insert mode at the first place without any help?
- Auto-close a quote or a bracket? don't you think about it.  😂
- colorscheme? Shell LSP? what the f\*k is that dude. 😭😭
- You put your settings, aliases, and functions in `~/.bashrc? Open `:terminal`, type `ll`, and a “command not found.” slap on your face. Bro WTF!
- You don't know how many shell you opened, how to attach to the last one, right? I get you bro!
- `:qa` → terminal job still running → `:qa!`. Just every f\*king time.

You don't need those fancy super plugin, all you need is just smooth input experience and shell management, is that too much to ask?
This time let us finish this for once and for all.

## Install

### lazy.nvim

```lua
{
  "pyeprog/termode.nvim",
  main = "termode",
  lazy = false,
  opts = {},
}
```

### Native Neovim package

Run `:echo stdpath("data")` to find your data directory. Place or symlink the plugin under `site/pack/local/opt/termode` inside it, then add these lines to `init.lua`. [Neovim packages](https://neovim.io/doc/user/pack/)

```lua
vim.cmd.packadd("termode")
require("termode").setup()
```

## Usage

<p align="center">
  <img src="vertical.png" alt="vertical">
  <p> vertical layout </p>
</p>

<p align="center">
  <img src="horizontal.png" alt="horizontal">
  <p> horizontal layout </p>
</p>

<p align="center">
  <img src="float.png" alt="float">
  <p> float layout </p>
</p>

Run `:TermodeHelp` to see the commands and your configured bindings.

```text
vertical layout
+----------------------+--------------------------------------------+
|                      | $ git status --short                       |  <- shell output
|         your         |  M README.md                               |
|         code         |                                            |
|                      | ~/src/termode              exec: Enter ... |
|                      +--------------------------------------------+
|                      | git diff -- README.md                      |  <- command input
|                      | [1:zsh]   2:server                         |  <- shell sessions
+----------------------+--------------------------------------------+
```

| Action | Default key or command |
|---|---|
| Open help | `<leader>t?` in Normal mode, or `:TermodeHelp`. |
| Close help | Press `q` in the help popup. |
| Show or hide the terminal (opens the draft in Normal mode) | `<leader>tt` or `:Termode` |
| Focus the cmd draft in Insert mode | `<leader>ti`. From the output pane, press `i`, `a`, `A`, `o`, `O`, `R`, `s`, `S`, or `C`. |
| Select a shell | Click its label, or prefix `<leader>tt`, `<leader>ti`, or `<leader>tI` with a number. `2<leader>ti` creates shell 2 if needed. |
| Run the whole cmd  | Enter, Ctrl-S, or `:w` |
| Complete in the draft | Tab in Insert mode. Bash and zsh use the session’s shell completion rules. In the menu, use Tab or ↑/↓ to select, Enter to accept, and Ctrl-E to cancel. Git branch completion requires Git’s shell completions. |
| Insert a newline   | Shift-Enter in Insert mode |
| Move up / recall an older command | ↑ or Ctrl-P. At the first line, press again to recall the previous command. |
| Move down / recall a newer command | ↓ or Ctrl-N. At the last line, press again to recall the next command. |
| Send keystrokes directly to the shell | `<leader>tI`, Alt-I in the draft, or `I` in the output pane |
| Leave interactive mode | Ctrl-[ |
| Interrupt the foreground command | Ctrl-C in Normal mode in either pane |
| Create / close a session | `:TermodeNew` / `:TermodeClose`. Closing a shell selects its left neighbor, or its right neighbor if it was first. The last shell closes the panel. |
| Start a shell in a directory | `:TermodeNew ~/src/api`. Directory arguments support Tab completion. With no argument, the shell starts in Neovim’s current working directory. |
| Start a shell beside the current file | `<leader>tf` in Normal mode, or `:TermodeNew %:p:h`. From either pane, termode uses this tab’s last editor window. An unnamed buffer gives an error and leaves the sessions as they are. |
| Use the shell directory in Neovim | `` <leader>t` `` / `:TermodeCd tab` sets the current tab’s directory. `<leader>t~` / `:TermodeCd global` sets the global directory. `:TermodeCd` defaults to global. |
| Previous / next session | `:TermodePrev` / `:TermodeNext` |
| Rename / renumber a session | `<leader>tr` / `<leader>t#`, or `:TermodeRename [name]` / `:TermodeRenumber [number]` |
| Switch layouts | `<leader>tl` or `:TermodeLayout` cycles through layouts. Pass `vertical`, `horizontal`, or `float` to pick one. |

## Configuration

These are all the options and their defaults. Pass them to lazy.nvim as `opts`, or to `require("termode").setup({...})`.

```lua
opts = {
  shell = nil,
  shell_args = { "-l" }, -- start a login shell(load all profile and rc) by default, switch to {} if you don't want it

  layout = "vertical", -- vertical / horizontal / float
  -- Float width and height are independent fractions of the editor size, each in (0, 1].
  float_width = 0.8,
  float_height = 0.8,
  show_hints = true, -- Show key hints in the path bar.
  -- Let :qa close termode shells. Neovim still checks for unsaved files.
  force_close_terminal = true,

  toggle_key = "<leader>tt",
  focus_key = "<leader>ti",
  interact_key = "<leader>tI",
  rename_key = "<leader>tr",
  renumber_key = "<leader>t#",
  layout_key = "<leader>tl",
  help_key = "<leader>t?", -- Global Normal mode

  submit_key = { "<CR>", "<C-s>" },
  complete_key = "<Tab>", -- Set to false to keep your own Insert-mode Tab mapping.
  newline_key = "<S-CR>", -- Use "<C-j>" if your terminal sends Enter for both keys.
  history_prev_keys = { "<C-p>", "<Up>" },
  history_next_keys = { "<C-n>", "<Down>" },
  interrupt_key = "<C-c>",
  input_interact_key = "<M-i>",
  output_interact_key = "I",
  leave_interact_key = "<C-[>",
  output_focus_keys = { "i", "a", "A", "o", "O", "R", "s", "S", "C" },

  cd_key = "<leader>t~", tcd_key = "<leader>t`",
  new_file_dir_key = "<leader>tf",
  new_key = false, close_key = false,
  prev_key = false, next_key = false,
  vertical_key = false, horizontal_key = false, float_key = false,
}
```

## Shell LSP

The cmd draft uses your shell’s filetype. If you want lsp support, install Shuck which supports sh, Bash, and zsh. 

Add this to your lazy.nvim plugin specs:

```lua
{
  "mason-org/mason-lspconfig.nvim",
  dependencies = {
    { "mason-org/mason.nvim", opts = {} },
    "neovim/nvim-lspconfig",
  },
  opts = { ensure_installed = { "shuck" } },
}
```
In ex-mode `:LspInstall bash` or `:LspInstall zsh`
Once it finishes, run `:checkhealth vim.lsp` to check that Shuck is attached. 
Press Ctrl-X Ctrl-O for LSP completion. Tab uses shell completion.

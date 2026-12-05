# termode.nvim

English · [简体中文](README.zh-CN.md)

<p align="center">
  <img src="img/raccoon.png" alt="termode">
</p>

## Why Neovim’s built-in terminal sucks (biased for sure!) <img src="img/paw-prints.png" width="28" alt="">

- Can you `ciw` to change a word? `"ap` to paste from register a? Bro, try `i` to insert at your cursor spot! Can you do that?
- Seriously, do you know how to get out of Terminal insert mode at the first place without any help?
- Auto-close a quote or a bracket? don't you think about it.  😂
- colorscheme? Shell LSP? what the f\*k is that dude. 😭
- You put your settings, aliases, and functions in `~/.bashrc`. Open `:terminal`, type `ll`, and Bash hits you with “command not found.” Seriously?
- You don't know how many shell you opened, how to attach to the last one, right? I get you bro!
- `:qa` → terminal job still running → `:qa!`. Just every f\*king time.

You don't need those fancy super plugin, all you need is just smooth input experience and shell management, is that too much to ask?
This time let us finish this for once and for all.

## What you get with termode.nvim

*The idea is to make the terminal work the way your hands already expect it to.*

- The command line is a Neovim buffer. Edit a multiline command with your usual motions, plugins, colorscheme, LSP, and autocomplete.
- Press Tab for completions from your running Bash or zsh session. Vim’s own completions work alongside it: try `<C-x><C-o>` for suggestions from your language server or `<C-x><C-f>` for file paths.
- Each shell starts as a login shell by default, so it picks up the settings and tools from your login configuration.
- Keep your shells in one panel. Click a label or use a keybinding to jump between them.
- Four layouts to fit your coding vibe.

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

## Layout

<p align="center">
  <img src="img/vertical.png" alt="vertical">
  <span> vertical layout </span>
</p>

<p align="center">
  <img src="img/horizontal.png" alt="horizontal">
  <span> horizontal layout </span>
</p>

<p align="center">
  <img src="img/float.png" alt="float">
  <span> float layout </span>
</p>

<p align="center">
  <img src="img/tab.png" alt="tab">
  <span> tab layout </span>
</p>

## Usage <img src="img/keyboard.png" width="32" alt="">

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
| Search command history | Alt-R in the input buffer. Type to filter this session’s submitted commands, newest first. Enter recalls the selection for editing. Ctrl-E restores the draft. |
| Move up / recall an older command | ↑ or Ctrl-P. At the first line, press again to recall the previous command. |
| Move down / recall a newer command | ↓ or Ctrl-N. At the last line, press again to recall the next command. |
| Send keystrokes directly to the shell | `<leader>tI`, Alt-I in the draft, or `I` in the output pane |
| Leave interactive mode | Ctrl-[ |
| Interrupt the foreground command | Ctrl-C in Normal mode in either pane |
| Create / close a session | `:TermodeNew` / `:TermodeClose`. Closing a shell selects its left neighbor, or its right neighbor if it was first. The last shell closes the panel. |
| Start a shell in a directory | `:TermodeNew ~/src/api`. Directory arguments support Tab completion. With no argument, the shell starts in Neovim’s current working directory. |
| Start a shell beside the current file | `<leader>tf` in Normal mode, or `:TermodeNew %:p:h`. From either pane, termode uses this tab’s last editor window. An unnamed buffer gives an error and leaves the sessions as they are. |
| Use the shell directory in Neovim | `<leader>t~` / `:TermodeCd tab` sets the current tab’s directory. `` <leader>t` `` / `:TermodeCd global` sets the global directory. `:TermodeCd` defaults to global. |
| Previous / next session | `<leader>t<` / `<leader>t>` or `:TermodePrev` / `:TermodeNext`. Stops at either end. |
| Rename / renumber a session | `<leader>tr` / `<leader>t#`, or `:TermodeRename [name]` / `:TermodeRenumber [number]` |
| Switch layouts | `<leader>tl` or `:TermodeLayout` cycles through layouts. Pass `vertical`, `horizontal`, `float`, or `tab` to pick one. Tab layout opens a full-screen terminal tab. Toggle it to return to the editor. |

Switching sessions or layouts focuses the command draft in Normal mode.

## Configuration

These are all the options and their defaults. Pass them to lazy.nvim as `opts`, or to `require("termode").setup({...})`.

```lua
opts = {
  shell = nil,
  shell_args = { "-l" }, -- start a login shell(load all profile and rc) by default, switch to {} if you don't want it

  layouts = { "vertical", "horizontal", "float", "tab" }, -- The first layout is the default. All tabs open the terminal in the last selected layout. <leader>tl cycles in this order.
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
  history_search_key = "<M-r>",
  history_prev_keys = { "<C-p>", "<Up>" },
  history_next_keys = { "<C-n>", "<Down>" },
  interrupt_key = "<C-c>",
  input_interact_key = "<M-i>",
  output_interact_key = "I",
  leave_interact_key = "<C-[>",
  output_focus_keys = { "i", "a", "A", "o", "O", "R", "s", "S", "C" },

  cd_key = "<leader>t`", tcd_key = "<leader>t~",
  new_file_dir_key = "<leader>tf",
  new_key = false, close_key = false,
  prev_key = "<leader>t<", next_key = "<leader>t>",
  vertical_key = false, horizontal_key = false, float_key = false, tab_key = false,
}
```

## Shell LSP

The command draft uses your shell’s filetype. Shuck supports sh, Bash, and zsh. Mason installs it, and mason-lspconfig enables the configuration provided by nvim-lspconfig. [mason-lspconfig.nvim](https://github.com/mason-org/mason-lspconfig.nvim) · [Shuck configuration](https://github.com/neovim/nvim-lspconfig/blob/master/lsp/shuck.lua)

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

On the first run, open `:Mason` to see installation progress. Once it finishes, run `:checkhealth vim.lsp` from the termode input buffer to check that Shuck is attached. Press Ctrl-X Ctrl-O for LSP completion and Tab for shell completion.

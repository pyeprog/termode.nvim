# termode.nvim

English · [简体中文](README.zh-CN.md)

termode.nvim lets you write and run shell commands in Neovim.

- **Edit commands with Vim motions.** Change an argument with `ciw`, paste from a register, or edit several lines before pressing Enter.
- **Get suggestions and catch mistakes.** [Configure a shell language server](#config-shell-lsp) for LSP completion and diagnostics as you type.
- **Manage multiple shell sessions.** Keep a server running in one shell and run tests in another. Switch by name or number.
- **Keep working directories in sync.** Run `cd` in the shell and the current Neovim tab follows. Change directories in Neovim and termode finds or starts a shell there.

## Main features

### Edit multiline commands

<img src="img/1.gif" width="100%" alt="Edit multiline commands">

Press `<leader>ti` to open the input buffer. Type a command, press Esc, then use `ciw` to change an argument or `"ap` to paste from register a. In Insert mode, press Shift-Enter to add a line and Enter to run the whole command.

---

### Complete commands and search history

<img src="img/2.gif" width="100%" alt="Complete commands and search history">

Tab uses the running shell’s completion rules. Alt-R searches command history much like Ctrl-R in a shell. With a shell language server configured, press Ctrl-X Ctrl-O for syntax-aware completion.

---

### Manage shell sessions

<img src="img/3.gif" width="100%" alt="Manage shell sessions">

Start a new shell session with `<leader>tn`. Switch between sessions with `<leader>t<` or `<leader>t>`. Use `<leader>tr` to rename a session and `<leader>t#` to change its number. Jump directly to session 2 with `2<leader>ti`.

---

### Return to a recent directory

<img src="img/4.gif" width="100%" alt="Return to a recent directory">

Press `<leader>tj`, type part of a path, and press Tab to find matching directories in your history. Press Enter to switch to the selected directory. Your directory history is saved across Neovim restarts.

---

### Use interactive terminal programs

<img src="img/5.gif" width="100%" alt="Use interactive terminal programs">

Press Alt-I in the input buffer to send keys directly to the terminal. Scroll through a man page or control `htop`, then press `Ctrl-[` to leave interactive mode.

---

### Open files in the current Neovim instance

<img src="img/6.gif" width="100%" alt="Open files in the current Neovim instance">

Run `\e README.md` in the shell. The backslash bypasses any shell alias named `e`. You can also select a whole error message in the output in Visual mode and press Enter to jump to the reported location.

---

### Keep working directories in sync

<img src="img/7.gif" width="100%" alt="Keep working directories in sync">

Run `cd` in the shell to update the current Neovim tab’s working directory. When you switch tabs or run `:cd` or `:tcd`, termode reuses a shell in the target directory, starting one if needed.

---

### Switch layouts

<img src="img/8.gif" width="100%" alt="Switch layouts">

Press `<leader>tl` to cycle through a vertical split, a horizontal split, a floating window, and a dedicated terminal tab.

---

## Why I built termode

I spend much of my day switching between Vim and a shell. I edit a few lines, run a test, read the output, and go back to the code. Neovim’s built-in `:terminal` lets me do all of that in one window, but I kept running into the same problems.

When editing a long command, I’d reach for `ciw` to replace an argument or `"ap` to paste a path I’d just copied from my code. In `:terminal`, the shell handles the command line. Switching to Normal mode let me browse the output, but I couldn’t use those same Vim commands to edit what I was about to run.

With several shells open, I had to remember which one was running the server, which one I used for tests, and which buffer held the shell I’d just left. Switching projects added another step. After I ran `cd` in the shell, Neovim still had its old working directory. To open a file by relative path in the new project, I had to change directories again in Neovim. If I switched projects in Neovim first, I had to find the right shell.

I wanted to edit commands the way I edit code while keeping my shell’s completion and history. When I returned to a project, I wanted to pick up where I’d left off in the same shell. That’s why I built termode.

## Install

### Using lazy.nvim

```lua
{
  "pyeprog/termode.nvim",
  main = "termode",
  lazy = false,
  opts = {},
}
```

See [Configuration](#configuration) for all available options.

### Using Neovim’s built-in package manager

Run `:echo stdpath("data")` to find Neovim’s data directory. Install the plugin at `site/pack/local/opt/termode` under that directory, or create a symlink there pointing to the plugin. Then add these lines to `init.lua`. See [Neovim packages](https://neovim.io/doc/user/pack/) for details.

```lua
vim.cmd.packadd("termode")
require("termode").setup()
```

## Layouts

Press `<leader>tl` or run `:TermodeLayout` to cycle through layouts. To choose one directly, run a command such as `:TermodeLayout float`.

| Vertical split | Horizontal split |
|---|---|
| ![Vertical split](img/vertical.png) | ![Horizontal split](img/horizontal.png) |
| Floating window | Terminal tab |
| ![Floating window](img/float.png) | ![Terminal tab](img/tab.png) |

All four layouts support multiline commands.

## Quick start

1. Press `<leader>t?` to see the available commands and key bindings. Press `q` to close help.
2. Press `<leader>ti` to open the panel in Insert mode.
3. Type `git status --short` and press Enter. The output appears above the input.
4. Press Alt-R to search your history. Select `git status --short` and press Enter to bring it back for editing.

## Controls

| Action | Default key or command |
|---|---|
| Show or hide the panel | `<leader>tt` or `:Termode` |
| Cycle through layouts | `<leader>tl` or `:TermodeLayout` |
| Choose a layout | `:TermodeLayout vertical`, `:TermodeLayout horizontal`, `:TermodeLayout float`, or `:TermodeLayout tab`. Use Tab to complete the name. |
| Edit the command in Insert mode | `<leader>ti`. From the output pane, press `i`, `a`, `A`, `o`, `O`, or `s`. |
| Send keystrokes directly to the shell | `<leader>tI`, Alt-I in the input buffer, or `I` in the output pane |
| Leave interactive mode | Ctrl-[ |
| Interrupt the foreground command | Ctrl-C in Normal mode in either pane |
| Open help | `<leader>t?` in Normal mode, or `:TermodeHelp`. |
| Close help | Press `q` in the help popup. |

In the `tab` layout, press `<leader>tt` in the terminal tab to return to the previous editor tab.

### Editing and history

| Action | Default key or command |
|---|---|
| Run the entire command | Enter or Ctrl-S in Normal, Insert, or Visual mode, or `:w`. In Visual mode, termode runs the entire buffer even if you select only part of it. |
| Insert a newline | Shift-Enter in Insert mode |
| Scroll output from the input buffer | In Normal mode, use Ctrl-B / Ctrl-F to page up / down or Ctrl-U / Ctrl-D for half pages. Focus stays in the input buffer. Counts work too, e.g. `3<C-b>` scrolls up three pages. |
| Complete a command | Press Tab in Insert mode to use the current Bash or Zsh session’s completion rules. In the menu, use Tab or ↑/↓ to select, Enter to accept, and Ctrl-E to cancel. To complete branch names, enable Git completion in your shell. |
| Search history | Alt-R, then type to filter. Enter loads a command for editing. Ctrl-E restores the draft. |
| Navigate history matches | Press Alt-R again or Tab for the next match. Use ↑ / ↓ or Ctrl-P / Ctrl-N to move through the list. |
| Accept a history or completion item | Press Enter, Ctrl-S, or Ctrl-Y to insert the selected item. Press Enter again to run the command. |
| Move up / recall an older command | ↑ or Ctrl-P. At the first line, press again to recall the previous command. |
| Move down / recall a newer command | ↓ or Ctrl-N. At the last line, press again to recall the next command. |

Alt-R searches both the commands you’ve run from the input buffer and your Bash or Zsh history, including entries loaded at startup. With an empty query, commands from the input buffer appear first. The menu shows up to 16 matches.

### Output and files

| Action | Default key or command |
|---|---|
| Clear the pending shell command and edit the draft | `cc`, `C`, `S`, `r`, or `R` in Normal mode in the output pane |
| Clear the pending shell command and stay in output | `dd` or `D` in Normal mode in the output pane |
| Paste from a register into the input buffer | In the output pane, press `p` in Normal mode to paste after the input cursor, or `P` to paste before it. The cursor lands at the start of the pasted text with `p` and at the end with `P`. You can specify a register and a count, as in `"a2p`. |
| Open a file from the output | Select a path or a multiline error message in Visual mode and press Enter. |
| Open a file from the shell | Run `\e README.md` in a termode shell to open the file in the current Neovim instance. Set `open_command` to rename `e`. |

Run `\e README.md:42:5` or select `README.md:42:5` in the output and press Enter to jump to the fifth character on line 42. Lines and columns start at 1 and stop at the last line or character. Omit the column to jump to the start of the line. An existing filename containing colons takes precedence.

Selections also support `File "src/my app.py", line 12, column 3` and `src/main.py L12 C3`. Termode tries the whole selection first, then paths in single quotes, double quotes or backticks, then unquoted paths with extensions. It opens the first existing file in each group, resolving relative paths from the shell's working directory. If nothing matches, the selection stays active.

In Visual mode, Neovim opens the file directly, preserving both the input draft and any pending shell command.

### Sessions

Each shell label shows its directory name, `~` for home, or `/` for root. A manual rename takes precedence.

| Action | Default key or command |
|---|---|
| Create / close a session | `<leader>tn` / `<leader>tx` or `:TermodeNew` / `:TermodeClose`. When you close a session, termode returns to the most recently used remaining session in this tab, if available. Closing the last session hides the panel. |
| Close by number or name | `:TermodeClose 4 5 6` or `:TermodeClose 4 build "api server"`. Separate arguments with spaces. Tab completes numbers and full names. Double-quote names containing spaces or consisting only of digits. A name matches only the lowest-numbered session with that exact name. Repeated or missing targets are ignored. |
| Close all sessions | `:TermodeCloseAll` ends every Termode session in this Neovim instance, including hidden sessions. It closes the panels across all tabs and keeps editor windows open. |
| Select a shell | Click its label between the output and input panes, or prefix `<leader>tt`, `<leader>ti`, or `<leader>tI` with a number. `2<leader>ti` creates shell 2 if needed. |
| Toggle a numbered session | `:2Termode` or `2<leader>tt` shows session 2 or hides the panel if session 2 is already visible. |
| Switch by name | `<leader>ts` pre-fills `:TermodeSwitch `. Tab completes names and quotes those containing spaces. `:TermodeSwitch build 2` selects the second `build` in ascending session number order. Omit the index or use 0 for the first match. Larger indices stop at the last match. `:TermodeSwitch "build 2" 3` selects the third session named `build 2`. An exact match keeps the panel open. Unknown names never create sessions. |
| Previous / next session | `<leader>t<` / `<leader>t>` or `:TermodePrev` / `:TermodeNext`. Navigation stops at either end. |
| Rename / renumber a session | `<leader>tr` / `<leader>t#`, or `:TermodeRename [name]` / `:TermodeRenumber [number]` |
| Start a shell in a directory | `:TermodeNew ~/src/api`. Directory arguments support Tab completion. With no argument, the shell starts in Neovim’s current working directory. |
| Start a shell in the current file’s directory | `<leader>tf` in Normal mode, or `:TermodeNew %:p:h`. From either pane, termode uses the last editor window you visited in this tab. If the buffer has no filename, termode reports an error without creating a session. |

Omit the name or number to get a prompt. Choose an unused positive session number.

### Working directories

Selecting a shell or changing its directory updates the current tab’s working directory. Switching tabs or running `:cd` or `:tcd` reuses a shell in the target directory, starting one if needed. If the panel is hidden, termode waits until you reopen it to find a matching shell.

Set `sync_cwd = false` to keep Neovim and shell directories independent. Each tab remembers its last shell. New shells still start in the current working directory unless you specify another path. Shell directory tracking, history, and relative paths still work.

| Action | Default key or command |
|---|---|
| Jump to a visited directory | `<leader>tj` pre-fills `:TermodeCd `. Type part of a path, press Tab for fuzzy completion or Ctrl-D to list matches, then press Enter to change the current tab’s working directory. Directory history carries over to new Neovim sessions. |
| Clear saved directory history | `:TermodeClearCwdHistory` clears the directory list shared by all sessions. |
| Set the global working directory | Use Neovim’s native command `` :cd `=getcwd(-1, 0)` `` to set the global directory to the current tab’s directory. |

## Configuration

These are all the options and their defaults. Pass them to lazy.nvim as `opts`, or to `require("termode").setup({...})`.

```lua
opts = {
  shell = nil,
  open_command = "e", -- Shell command for opening files in Neovim.
  shell_args = { "-l" }, -- Start a login shell by default. Use {} to omit the login flag.

  layouts = { "vertical", "horizontal", "float", "tab" }, -- The first layout is the default. All tabs open the terminal in the last selected layout. <leader>tl cycles in this order.
  -- Float width and height are independent fractions of the editor size, each in (0, 1].
  float_width = 0.8,
  float_height = 0.8,
  shell_highlight = "#FFAF00", -- Background color of the selected session label. Use a #RRGGBB color or false to disable highlighting.
  show_hints = true, -- Show the help shortcut in the input footer.
  sync_cwd = true, -- Keep the shell and the current tab in the same directory.
  -- Allow :qa to close termode shells. Neovim still checks for unsaved files.
  force_close_terminal = true,

  toggle_key = "<leader>tt",
  switch_key = "<leader>ts",
  focus_key = "<leader>ti",
  interact_key = "<leader>tI",
  rename_key = "<leader>tr",
  renumber_key = "<leader>t#",
  layout_key = "<leader>tl",
  help_key = "<leader>t?", -- Global Normal mode

  submit_key = { "<CR>", "<C-s>" },
  output_open_file_key = "<CR>", -- Open the selected file in output Visual mode. Set to false to disable.
  complete_key = "<Tab>", -- Set to false to keep your own Insert-mode Tab mapping.
  newline_key = "<S-CR>", -- Use "<C-j>" if your terminal sends Enter for both keys.
  history_search_key = "<M-r>",
  history_prev_keys = { "<C-p>", "<Up>" },
  history_next_keys = { "<C-n>", "<Down>" },
  interrupt_key = "<C-c>",
  input_interact_key = "<M-i>",
  output_interact_key = "I",
  leave_interact_key = "<C-[>",
  output_focus_keys = { "i", "a", "A", "o", "O", "s" },
  output_change_keys = { "cc", "C", "S", "r", "R" },
  output_delete_keys = { "dd", "D" },

  jump_key = "<leader>tj",
  new_file_dir_key = "<leader>tf",
  new_key = "<leader>tn", close_key = "<leader>tx",
  prev_key = "<leader>t<", next_key = "<leader>t>",
  vertical_key = false, horizontal_key = false, float_key = false, tab_key = false,
}
```

## Config Shell LSP

Shell completion works without any extra plugins. Press Tab to get suggestions from your running Bash or Zsh session. For suggestions based on the code in your input buffer and diagnostics as you type, you can also connect a language server through Neovim’s built-in Language Server Protocol (LSP) client.

### What each tool does

- [Shuck](https://github.com/ewhauser/shuck) is the language server. It analyzes sh, Bash, and Zsh code and sends suggestions and diagnostics to Neovim.
- [Mason](https://github.com/mason-org/mason.nvim) installs the Shuck executable and makes it available to Neovim.
- [nvim-lspconfig](https://github.com/neovim/nvim-lspconfig/blob/master/lsp/shuck.lua) tells Neovim how to start Shuck and which filetypes it supports.
- [mason-lspconfig](https://github.com/mason-org/mason-lspconfig.nvim) connects Mason to Neovim’s LSP client. It asks Mason to install the servers you list and enables installed servers by default.

### Set up Shuck with lazy.nvim

This example assumes Neovim 0.11.3 or later and [lazy.nvim](https://lazy.folke.io/). If you already use mason-lspconfig, add `"shuck"` to your existing `ensure_installed` list and skip to step 2.

1. **Add the plugins.** Put this entry alongside termode in your lazy.nvim plugin list, outside termode’s `opts` table.

   ```lua
   {
     "mason-org/mason-lspconfig.nvim",
     dependencies = {
       { "mason-org/mason.nvim", opts = {} },
       "neovim/nvim-lspconfig",
     },
     opts = { ensure_installed = { "shuck" } },
   },
   ```

2. **Install the plugins.** Save your configuration, restart Neovim, and run `:Lazy install`. Restart Neovim once installation finishes.
3. **Check the server installation.** Run `:Mason` and look for `shuck` under installed packages. If it’s missing, run `:MasonInstall shuck`.
4. **Check the connection.** Press `<leader>ti` to open the termode input buffer, then press Esc and run `:checkhealth vim.lsp`. Look for `shuck` under active clients. If it’s missing, run `:set filetype?` in the input buffer. The filetype should be `sh`, `bash`, or `zsh`. If you disabled automatic activation in mason-lspconfig, add `vim.lsp.enable("shuck")` after your plugin setup and restart Neovim.
5. **Try completion.** In the input buffer, enter Insert mode and start typing a shell command. Press Ctrl-X followed by Ctrl-O to request suggestions from Shuck. Press Tab instead to use the shell’s own completion rules.

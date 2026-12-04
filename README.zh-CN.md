# termode.nvim

[English](README.md) · 简体中文

<p align="center">
  <img src="img/raccoon.png" alt="termode">
</p>

## 为什么nvim原生terminal是臭狗屎(biased for sure!) <img src="img/paw-prints.png" width="28" alt="">

- 在 Terminal 模式里，用 `ciw` 改一个词？用 `"ap` 从寄存器 a 粘贴？朋友，这玩意连在正确的位置insert都做不到好吧。
- 你知道怎么退出terminal insert mode吗？我是说，不用搜索就知道吗？
- 引号和括号补全？木有啊😂
- color scheme？shell LSP support？真的木有啊😭
- 配置、alias、function 都写在 `~/.bashrc` 里了，打开 `:terminal` 敲个 `ll`，「command not found」你气不气？
- 管理切换shell真的很麻烦，bro
- `:qa` 永远卡在 running terminal 上，`:qa` → failed → `:qa!`，just every f*king time!

你不需要那些fancy super plugin, 你只需要一个丝滑可编辑的cmd输入环境和方便的shell管理，这难道要求很高吗？
这一次让我们一了百了的解决这个问题吧。

## termode.nvim有什么 <img src="img/keyboard.png" width="32" alt="">

> *Philosophy: ergonomic design, just work as you expect*

- 原生的cmd编辑体验，啥都能用(包括插件、color-scheme、lsp和auto-complete)，当然还有多行编辑(因为cmd输入就是一个buffer...)
- bash / zsh 的tab补全接进去了，你还可以同时使用vim的补全，比如用 `<c-x><c-o>` 补全关键词, `<c-x><c-f>` 补全文件路径等等。
- 默认使用登录模式启动shell，所以你开的shell，有你的全部配置和工具
- 极简的shell管理和展示
- 4种layout，足够融入到你的coding vibe里

## 安装

### lazy.nvim

```lua
{
  "pyeprog/termode.nvim",
  main = "termode",
  lazy = false,
  opts = {},
}
```

### Neovim 原生包

运行 `:echo stdpath("data")` 查看数据目录，把插件放到或软链接到该目录下的 `site/pack/local/opt/termode`，然后在 `init.lua` 加入以下两行。[Neovim 包文档](https://neovim.io/doc/user/pack/)

```lua
vim.cmd.packadd("termode")
require("termode").setup()
```

## 布局

<p align="center">
  <img src="img/vertical.png" alt="vertical">
  <span> vertical布局 </span>
</p>

<p align="center">
  <img src="img/horizontal.png" alt="horizontal">
  <span> horizontal布局 </span>
</p>

<p align="center">
  <img src="img/float.png" alt="float">
  <span> float布局 </span>
</p>

<p align="center">
  <img src="img/tab.png" alt="tab">
  <span> tab布局 </span>
</p>

## Usage <img src="img/keyboard.png" width="32" alt="">

运行 `:TermodeHelp` 查看命令和当前绑定。

```text
vertical layout
+----------------------+--------------------------------------------+
|                      | $ git status --short                       |  <- what you get from your cmd
|         your         |  M README.md                               |
|         code         |                                            |
|                      | ~/src/termode              exec: Enter ... |
|                      +--------------------------------------------+
|                      | git diff -- README.md                      |  <- command input
|                      | [1:zsh]   2:server                         |  <- shell sessions
+----------------------+--------------------------------------------+
```

| 操作 | 默认按键 / 命令 |
|---|---|
| 打开帮助 | Normal 模式按 `<leader>t?`，或运行 `:TermodeHelp`。 |
| 关闭帮助 | 在帮助弹窗中按 `q`。 |
| 显示 / 隐藏终端（打开时聚焦输入区，停在 Normal 模式） | `<leader>tt` 或 `:Termode` |
| 聚焦输入区并进入 Insert 模式 | `<leader>ti`；在输出区按 `i`、`a`、`A`、`o`、`O`、`R`、`s`、`S` 或 `C` |
| 指定会话 | 点击底部标签；也可在 `<leader>tt`、`<leader>ti`、`<leader>tI` 前加编号，如 `2<leader>ti`。不存在时创建 |
| 执行命令 | Enter、Ctrl-S 或 `:w` |
| 草稿补全 | Insert 模式按 Tab，候选来自当前 Bash 或 zsh 会话的补全规则。菜单里用 Tab 或 ↑/↓ 选择，Enter 确认，Ctrl-E 取消。补 Git 分支需要 shell 已加载 Git 补全。 |
| 在草稿中换行 | Insert 模式按 Shift-Enter |
| 搜索命令历史 | 在输入区按 Alt-R，输入关键字筛选当前会话从输入区提交过的命令，最近的排在最前。Enter 将选中命令填回草稿，Ctrl-E 恢复原草稿。 |
| 向上 / 上一条历史 | ↑ 或 Ctrl-P；在首行再按，回到上一条命令 |
| 向下 / 下一条历史 | ↓ 或 Ctrl-N；在末行再按，回到下一条命令 |
| 以交互模式进入终端 | `<leader>tI`；输入区按 Alt-I，输出区按 `I` |
| 退出交互模式 | Ctrl-[ |
| 中断前台命令 | 输入区或输出区的 Normal 模式按 Ctrl-C |
| 新建 / 结束当前会话 | `:TermodeNew` / `:TermodeClose`。关闭后优先切到左侧会话，最左侧会话关闭时切到右侧。最后一个会话退出时关闭面板。 |
| 在指定目录新建 shell | `:TermodeNew ~/src/api`，目录支持 Tab 补全。省略参数时使用 Neovim 当前工作目录。 |
| 在当前文件所在目录新建 shell | Normal 模式按 `<leader>tf`，或运行 `:TermodeNew %:p:h`。从面板调用时取本标签页最近的编辑窗口；文件未命名时会提示并取消创建。 |
| 将当前 shell 的目录用于 Neovim | `` <leader>t` `` / `:TermodeCd tab` 设置当前标签页的目录；`<leader>t~` / `:TermodeCd global` 设置全局目录。省略参数时默认全局。 |
| 上一个 / 下一个会话 | `<leader>t<` / `<leader>t>` 或 `:TermodePrev` / `:TermodeNext`. 到边界时停在当前会话。 |
| 改名 / 改编号 | `<leader>tr` / `<leader>t#`，或 `:TermodeRename [名称]` / `:TermodeRenumber [编号]` |
| 切换布局 | `<leader>tl` 或 `:TermodeLayout` 循环切换；加 `vertical`、`horizontal`、`float` 或 `tab` 可直接指定。tab 布局独占一个标签页，再按终端开关键返回编辑窗口。 |

切换会话或布局后，焦点落在输入区，停在 Normal 模式。

## 配置

以下为全部配置项及默认值。传给 lazy.nvim 的 `opts` 或 `require("termode").setup({...})` 即可。

```lua
opts = {
  shell = nil,
  shell_args = { "-l" },  -- 默认打开login shell(默认读rc和profile文件)，如果你不想要，置成{}即可

  layouts = { "vertical", "horizontal", "float", "tab" }, -- 首项为初始布局。各标签页打开终端时共用最近选中的布局，<leader>tl 按列表顺序循环。
  -- 浮窗宽、高分别占编辑区的比例，取值均为 (0, 1]。
  float_width = 0.8,
  float_height = 0.8,
  show_hints = true, -- 在路径栏显示当前按键提示
  -- :qa 时允许结束 termode 的 shell；未保存的普通文件仍会触发提示。
  force_close_terminal = true,

  toggle_key = "<leader>tt",
  focus_key = "<leader>ti",
  interact_key = "<leader>tI",
  rename_key = "<leader>tr",
  renumber_key = "<leader>t#",
  layout_key = "<leader>tl",
  help_key = "<leader>t?", -- 全局 Normal 模式

  submit_key = { "<CR>", "<C-s>" },
  complete_key = "<Tab>", -- 设为 false 可使用自己的 Insert 模式 Tab 映射。
  newline_key = "<S-CR>", -- 终端无法区分 Enter 和 Shift-Enter 时可改为 "<C-j>"
  history_search_key = "<M-r>",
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
  prev_key = "<leader>t<", next_key = "<leader>t>",
  vertical_key = false, horizontal_key = false, float_key = false, tab_key = false,
}
```

## Shell LSP

输入区沿用当前 shell 的 filetype。Shuck 支持 sh、Bash 和 zsh。用 Mason 安装，由 mason-lspconfig 自动启用 nvim-lspconfig 提供的配置。[mason-lspconfig.nvim](https://github.com/mason-org/mason-lspconfig.nvim) · [Shuck 配置](https://github.com/neovim/nvim-lspconfig/blob/master/lsp/shuck.lua)

把这项加入 lazy.nvim 的插件列表：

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

首次安装进度可在 `:Mason` 查看。安装完成后，在 termode 输入区运行 `:checkhealth vim.lsp` 检查 Shuck 是否已连接，按 Ctrl-X Ctrl-O 触发 LSP 补全。Tab 使用 shell 补全。

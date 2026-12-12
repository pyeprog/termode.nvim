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
|                      | [1:src]  [2:server]                        |  <- shell sessions
+----------------------+--------------------------------------------+
```

shell 标签显示当前目录名，主目录显示 `~`，根目录显示 `/`。手动改名优先。终端标签页名为 `termode`，自定义 tabline 可读取 `t:termode_title`。

| 操作 | 默认按键 / 命令 |
|---|---|
| 打开帮助 | Normal 模式按 `<leader>t?`，或运行 `:TermodeHelp`。 |
| 关闭帮助 | 在帮助弹窗中按 `q`。 |
| 显示 / 隐藏终端（打开时聚焦输入区，停在 Normal 模式） | `<leader>tt` 或 `:Termode` |
| 聚焦输入区并进入 Insert 模式 | `<leader>ti`；在输出区按 `i`、`a`、`A`、`o`、`O` 或 `s` |
| 清空终端待执行命令，进入输入区编辑 | 输出区 Normal 模式按 `cc`、`C`、`S`、`r` 或 `R` |
| 清空终端待执行命令，留在原处 | 输出区 Normal 模式按 `dd` 或 `D` |
| 把寄存器内容粘贴到输入区 | 输出区 Normal 模式按 `p` 粘贴在输入区光标之后，光标落在粘贴内容的开头。按 `P` 粘贴在光标之前，光标落在粘贴内容的末尾。 |
| 打开选中的文件 | shell 处于空提示符时，在输出区用 Visual 模式选中文件路径，按回车通过 `\e` 打开文件。相对路径以 shell 当前目录为准，输入区草稿保留。目录和无效路径会被忽略。 |
| 指定会话 | 点击终端与输入区之间的 shell 标签；也可在 `<leader>tt`、`<leader>ti`、`<leader>tI` 前加编号，如 `2<leader>ti`。不存在时创建 |
| 执行命令 | Enter、Ctrl-S 或 `:w` |
| 草稿补全 | Insert 模式按 Tab，候选来自当前 Bash 或 zsh 会话的补全规则。菜单里用 Tab 或 ↑/↓ 选择，Enter 确认，Ctrl-E 取消。补 Git 分支需要 shell 已加载 Git 补全。 |
| 在草稿中换行 | Insert 模式按 Shift-Enter |
| 搜索命令历史 | 在输入区按 Alt-R，可搜索当前输入区提交的命令，以及 Bash 或 Zsh 的历史（包括启动时加载的旧记录）。查询为空时优先显示输入区记录，各来源内按从新到旧排列；输入关键词后搜索全部记录，菜单最多显示 16 条。默认选中紧邻光标的最佳匹配，上弹时按 ↑、下弹时按 ↓ 可选下一条。Enter 将选中命令填回草稿，Ctrl-E 恢复原草稿。 |
| 向上 / 上一条历史 | ↑ 或 Ctrl-P；在首行再按，回到上一条命令 |
| 向下 / 下一条历史 | ↓ 或 Ctrl-N；在末行再按，回到下一条命令 |
| 以交互模式进入终端 | `<leader>tI`；输入区按 Alt-I，输出区按 `I` |
| 退出交互模式 | Ctrl-[ |
| 中断前台命令 | 输入区或输出区的 Normal 模式按 Ctrl-C |
| 新建 / 结束当前会话 | `<leader>tn` / `<leader>tx` 或 `:TermodeNew` / `:TermodeClose`。关闭后优先回到本标签页最近使用的其他会话。最后一个会话退出时关闭面板。 |
| 在指定目录新建 shell | `:TermodeNew ~/src/api`，目录支持 Tab 补全。省略参数时使用 Neovim 当前工作目录。 |
| 在当前文件所在目录新建 shell | Normal 模式按 `<leader>tf`，或运行 `:TermodeNew %:p:h`。从面板调用时取本标签页最近的编辑窗口；文件未命名时会提示并取消创建。 |
| 自动同步工作目录 | 切换 shell 或改变其目录时，当前标签页的工作目录随之更新。切换标签页或执行 `:cd`、`:tcd` 时，面板优先复用目标目录的 shell，没有匹配才新建。隐藏面板时，匹配推迟到下次打开。 |
| 设置全局工作目录 | 用 Neovim 内置命令 `` :cd `=getcwd(-1, 0)` `` 将全局目录设为当前标签页的目录。 |
| 跳到访问过的目录 | `<leader>tj` 预填 `:TermodeCd `。输入路径片段，按 Tab 模糊补全或 Ctrl-D 查看候选，回车切换当前标签页的 cwd。目录历史跨会话保存，新开的 Neovim 也能补全以前访问过的目录。 |
| 清空目录历史 | `:TermodeClearCwdHistory` 清空所有会话共享的目录列表。 |
| 上一个 / 下一个会话 | `<leader>t<` / `<leader>t>` 或 `:TermodePrev` / `:TermodeNext`. 到边界时停在当前会话。 |
| 改名 / 改编号 | `<leader>tr` / `<leader>t#`，或 `:TermodeRename [名称]` / `:TermodeRenumber [编号]` |
| 切换布局 | `<leader>tl` 或 `:TermodeLayout` 循环切换；加 `vertical`、`horizontal`、`float` 或 `tab` 可直接指定。纵向和横向分屏在各编辑标签页共用开关。tab 布局复用同一个终端标签页，在其中再次切换会返回刚才的编辑标签页。离开浮窗所在标签页时，浮窗自动收起。 |

切换会话或布局后，焦点落在输入区，停在 Normal 模式。

## 配置

以下为全部配置项及默认值。传给 lazy.nvim 的 `opts` 或 `require("termode").setup({...})` 即可。

```lua
opts = {
  shell = nil,
  open_command = "e", -- 在 termode 的 shell 里用 `e 文件名` 在当前 Neovim 打开文件；可自己设定命令名
  shell_args = { "-l" },  -- 默认打开login shell(默认读rc和profile文件)，如果你不想要，置成{}即可

  layouts = { "vertical", "horizontal", "float", "tab" }, -- 首项为初始布局。各标签页打开终端时共用最近选中的布局，<leader>tl 按列表顺序循环。
  -- 浮窗宽、高分别占编辑区的比例，取值均为 (0, 1]。
  float_width = 0.8,
  float_height = 0.8,
  shell_highlight = "#FFAF00", -- 选中 shell 的标签背景色。可设为 #RRGGBB 颜色值，或设为 false 关闭高亮。
  show_hints = true, -- 在输入区底栏右侧显示帮助快捷键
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
  output_open_file_key = "<CR>", -- 在输出区的 Visual 模式打开选中的文件，可设为 false 关闭。
  complete_key = "<Tab>", -- 设为 false 可使用自己的 Insert 模式 Tab 映射。
  newline_key = "<S-CR>", -- 终端无法区分 Enter 和 Shift-Enter 时可改为 "<C-j>"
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

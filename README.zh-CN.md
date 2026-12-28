# termode.nvim

[English](README.md) · 简体中文

termode.nvim 让你在 Neovim 里编写和运行 shell 命令。

- **用 Vim 操作编辑命令。** 用 `ciw` 修改参数，从寄存器粘贴内容，或写好多行命令后按回车一起执行。
- **边写边补全、查错。** [配置 shell 语言服务器](#config-shell-lsp)后，就能在输入命令时使用 LSP 补全并查看错误提示。
- **管理多个 shell 会话。** 一个会话跑服务，另一个跑测试，按名称或编号切换。
- **自动同步工作目录。** 在 shell 里执行 `cd`，当前 Neovim 标签页会跟着切换目录。在 Neovim 里切换目录，termode 会在目标目录复用或新建会话。

## 主要功能

### 编辑多行命令

<img src="img/1.gif" width="100%" alt="编辑多行命令">

按 `<leader>ti` 打开输入区。输入命令后按 Esc，用 `ciw` 修改参数，或用 `"ap` 粘贴寄存器 a 的内容。在插入模式下按 Shift-Enter 换行，按 Enter 执行整条命令。

---

### 补全命令与搜索历史

<img src="img/2.gif" width="100%" alt="补全命令与搜索历史">

按 Tab 使用当前 shell 的补全规则。按 Alt-R 搜索命令历史，用法类似 shell 中的 Ctrl-R。配置好 shell 语言服务器后，按 Ctrl-X Ctrl-O 可根据语法补全命令。

---

### 管理多个 shell 会话

<img src="img/3.gif" width="100%" alt="管理多个 shell 会话">

按 `<leader>tn` 新建会话，用 `<leader>t<` 和 `<leader>t>` 左右切换。按 `<leader>tr` 改名，按 `<leader>t#` 改编号。也可以按编号直接跳转，例如用 `2<leader>ti` 进入 2 号会话。

---

### 快速返回访问过的目录

<img src="img/4.gif" width="100%" alt="快速返回访问过的目录">

按 `<leader>tj`，输入部分路径，按 Tab 模糊匹配历史目录，按 Enter 切换过去。重启 Neovim 后仍能找到之前的项目目录。

---

### 操作交互式程序

<img src="img/5.gif" width="100%" alt="操作交互式程序">

在输入区按 Alt-I 进入原生终端交互模式，直接用键盘翻阅 man 手册或操作 `htop`。按 `Ctrl-[` 退出交互模式。

---

### 在当前 Neovim 中打开文件

<img src="img/6.gif" width="100%" alt="在当前 Neovim 中打开文件">

在 shell 中执行 `\e README.md`。开头的反斜杠可以绕过 shell 中已有的 `e` 别名。也可以在输出区用可视模式选中整段报错，按 Enter 跳到文件中的对应位置。

---

### 双向同步工作目录

<img src="img/7.gif" width="100%" alt="双向同步工作目录">

在 shell 中执行 `cd`，当前 Neovim 标签页的工作目录会随之更新。切换标签页或执行 `:cd`、`:tcd` 时，termode 会复用目标目录下的 shell，找不到才新建。

---

### 切换布局

<img src="img/8.gif" width="100%" alt="切换布局">

按 `<leader>tl`，在纵向分屏、横向分屏、浮窗和独立终端标签页之间循环切换。

---

## 我为什么写了 termode

我平时写代码，几乎一直在 Vim 和 shell 之间来回切换。改几行代码，跑一次测试，看完输出，再回去改。Neovim 内置的 `:terminal` 让我可以在同一个窗口里做这些事，但有几件事每天都要反复处理。

写长命令时，我习惯用 `ciw` 换掉一个参数，用 `"ap` 粘贴刚从代码里复制的路径。可在 `:terminal` 里，命令行由 shell 处理。切回普通模式，我能浏览输出，却没法直接用这些操作编辑还没执行的命令。

同时开着几个 shell 时，我还得记住哪个在跑服务，哪个用来跑测试，刚才用的那个又在哪个缓冲区。切换项目更麻烦。在 shell 里 `cd` 到另一个项目后，Neovim 的工作目录还停在原处。要在新项目里按相对路径打开文件，我得在 Neovim 里再切一次目录。反过来，从 Neovim 切换项目时，我又得去找对应的 shell。

我希望能像编辑代码一样编辑命令，保留 shell 的补全和历史记录，也能在切回一个项目时，接着用上次留在那个目录里的 shell。这就是我写 termode 的初衷。

## 安装

### 使用 lazy.nvim

```lua
{
  "pyeprog/termode.nvim",
  main = "termode",
  lazy = false,
  opts = {},
}
```

完整选项见[配置](#配置)。

### 使用 Neovim 内置包管理器

运行 `:echo stdpath("data")` 查看数据目录，把插件放到或软链接到该目录下的 `site/pack/local/opt/termode`，然后在 `init.lua` 加入以下两行。[Neovim 包文档](https://neovim.io/doc/user/pack/)

```lua
vim.cmd.packadd("termode")
require("termode").setup()
```

## 布局

按 `<leader>tl` 或运行 `:TermodeLayout` 循环切换布局。也可以直接指定布局，例如 `:TermodeLayout float`。

| 纵向分屏 | 横向分屏 |
|---|---|
| ![纵向分屏](img/vertical.png) | ![横向分屏](img/horizontal.png) |
| 浮窗 | 独立标签页 |
| ![浮窗](img/float.png) | ![独立标签页](img/tab.png) |

四种布局都支持输入多行命令。

## 快速上手

1. 按 `<leader>t?` 查看命令和快捷键，按 `q` 关闭帮助。
2. 按 `<leader>ti` 打开面板，进入输入区的插入模式。
3. 输入 `git status --short`，按 Enter 执行。结果显示在输入区上方。
4. 按 Alt-R 搜索历史记录，选中 `git status --short`，按 Enter 将命令填回输入区继续编辑。

## 常用操作

| 操作 | 默认按键 / 命令 |
|---|---|
| 显示或隐藏面板 | `<leader>tt` 或 `:Termode` |
| 循环切换布局 | `<leader>tl` 或 `:TermodeLayout` |
| 指定布局 | `:TermodeLayout vertical`、`:TermodeLayout horizontal`、`:TermodeLayout float` 或 `:TermodeLayout tab`。按 Tab 补全布局名。 |
| 聚焦输入区并进入插入模式 | `<leader>ti`，也可以在输出区按 `i`、`a`、`A`、`o`、`O` 或 `s` |
| 以交互模式进入终端 | `<leader>tI`。输入区按 Alt-I，输出区按 `I` |
| 退出交互模式 | Ctrl-[ |
| 中断前台命令 | 输入区或输出区的普通模式下按 Ctrl-C |
| 打开帮助 | 普通模式按 `<leader>t?`，或运行 `:TermodeHelp`。 |
| 关闭帮助 | 在帮助弹窗中按 `q`。 |

在 `tab` 布局的终端标签页中按 `<leader>tt`，返回之前的编辑标签页。

### 编辑与历史记录

| 操作 | 默认按键 / 命令 |
|---|---|
| 执行整条命令 | 普通、插入或可视模式按 Enter 或 Ctrl-S，也可用 `:w`。即使只选中一部分，也会执行整个输入区。 |
| 在草稿中换行 | 插入模式按 Shift-Enter |
| 在输入区翻看输出 | 普通模式下，Ctrl-B / Ctrl-F 向上 / 向下翻一页，Ctrl-U / Ctrl-D 向上 / 向下翻半页。焦点留在输入区。支持数字前缀，例如 `3<C-b>` 向上翻三页。 |
| 命令补全 | 插入模式按 Tab，候选来自当前 Bash 或 Zsh 会话的补全规则。菜单里用 Tab 或 ↑/↓ 选择，Enter 确认，Ctrl-E 取消。补 Git 分支需要 shell 已加载 Git 补全。 |
| 搜索命令历史 | 按 Alt-R 后输入关键词。Enter 将选中的命令填回输入区，Ctrl-E 恢复原草稿。 |
| 浏览历史候选 | 再按 Alt-R 或 Tab 选择下一项。用 ↑ / ↓ 或 Ctrl-P / Ctrl-N 上下移动。 |
| 确认历史或补全候选 | Enter、Ctrl-S 或 Ctrl-Y 将选中项填入输入区。再按 Enter 执行。 |
| 向上 / 上一条历史 | ↑ 或 Ctrl-P。在首行再按，回到上一条命令 |
| 向下 / 下一条历史 | ↓ 或 Ctrl-N。在末行再按，回到下一条命令 |

Alt-R 会搜索当前输入区提交的命令，以及 Bash 或 Zsh 的历史记录，包括启动时加载的旧记录。搜索框为空时优先显示输入区记录，菜单最多显示 16 条。

### 输出区与文件

| 操作 | 默认按键 / 命令 |
|---|---|
| 清空终端待执行命令，进入输入区编辑 | 在输出区的普通模式下按 `cc`、`C`、`S`、`r` 或 `R` |
| 清空终端待执行命令，留在原处 | 在输出区的普通模式下按 `dd` 或 `D` |
| 把寄存器内容粘贴到输入区 | 在输出区的普通模式下按 `p` 粘贴在输入区光标之后，光标落在粘贴内容的开头。按 `P` 粘贴在光标之前，光标落在粘贴内容的末尾。可指定寄存器和次数，如 `"a2p`。 |
| 从输出区打开文件 | 用可视模式选中路径或包含路径的多行报错，按 Enter。 |
| 从 shell 打开文件 | 在 termode 的 shell 中执行 `\e README.md`，在当前 Neovim 中打开文件。命令名可通过 `open_command` 修改。 |

在 shell 中执行 `\e README.md:42:5`，或在输出区选中 `README.md:42:5` 并按 Enter，即可跳到第 42 行第 5 个字符。行列号从 1 开始，超出范围时停在最后一行或最后一个字符。省略列号时跳到行首。含冒号的完整文件名优先。

选区也支持 `File "src/my app.py", line 12, column 3` 和 `src/main.py L12 C3`。Termode 先尝试完整选区，再查找单引号、双引号或反引号包裹的路径，最后查找带后缀的普通路径。每一类都取第一个存在的文件，相对路径以 shell 当前目录为准。没有匹配时保留选区。

可视模式下由 Neovim 直接打开文件，保留输入区草稿和 shell 中尚未执行的命令。

### 会话管理

shell 标签显示当前目录名，主目录显示 `~`，根目录显示 `/`。手动改名优先。

| 操作 | 默认按键 / 命令 |
|---|---|
| 新建 / 结束当前会话 | `<leader>tn` / `<leader>tx` 或 `:TermodeNew` / `:TermodeClose`。关闭后优先回到本标签页最近使用的其他会话。最后一个会话退出时关闭面板。 |
| 按编号或名称关闭 | `:TermodeClose 4 5 6` 或 `:TermodeClose 4 build "api server"`。用空格分隔，按 Tab 补全编号和完整名称。含空格或纯数字的名称用双引号括起。重名时只关闭编号最小的会话，忽略重复或不存在的目标。 |
| 关闭全部会话 | `:TermodeCloseAll` 结束当前 Neovim 实例中的所有 Termode 会话，包括隐藏的会话，并关闭所有标签页中的终端面板。编辑窗口保留。 |
| 指定会话 | 点击终端与输入区之间的 shell 标签，也可在 `<leader>tt`、`<leader>ti`、`<leader>tI` 前加编号，如 `2<leader>ti`。对应会话不存在时会自动创建。 |
| 显示或隐藏指定会话 | `:2Termode` 或 `2<leader>tt` 显示 2 号会话。若面板已显示该会话，则隐藏面板。 |
| 按名称跳转 | `<leader>ts` 预填 `:TermodeSwitch `，按 Tab 补全，含空格的名称会自动加双引号。重名时按会话编号升序排列，`:TermodeSwitch build 2` 跳到第二个 `build`。省略序号或填 0 选第一个，超出数量选最后一个。`:TermodeSwitch "build 2" 3` 跳到第三个名为 `build 2` 的会话。精确匹配，选中当前会话时面板保持打开，找不到时不创建会话。 |
| 上一个 / 下一个会话 | `<leader>t<` / `<leader>t>` 或 `:TermodePrev` / `:TermodeNext`。到边界时停在当前会话。 |
| 改名 / 改编号 | `<leader>tr` / `<leader>t#`，或 `:TermodeRename [名称]` / `:TermodeRenumber [编号]` |
| 在指定目录新建 shell | `:TermodeNew ~/src/api`，目录支持 Tab 补全。省略参数时使用 Neovim 当前工作目录。 |
| 在当前文件所在目录新建 shell | 普通模式按 `<leader>tf`，或运行 `:TermodeNew %:p:h`。从面板调用时取本标签页最近的编辑窗口。文件未命名时会提示并取消创建。 |

省略名称或编号时会弹出输入框。新编号须为未占用的正整数。

### 工作目录

切换 shell 或改变其目录时，当前标签页的工作目录随之更新。切换标签页或执行 `:cd`、`:tcd` 时，面板优先复用目标目录的 shell，没有匹配才新建。隐藏面板时，匹配推迟到下次打开。

设置 `sync_cwd = false` 可让 Neovim 和 shell 各自维护工作目录。每个标签页会记住上次使用的 shell。新建 shell 时，未指定路径则使用当前工作目录。shell 目录追踪、目录历史和相对路径解析仍然有效。

| 操作 | 默认按键 / 命令 |
|---|---|
| 跳到访问过的目录 | `<leader>tj` 预填 `:TermodeCd `。输入路径片段，按 Tab 模糊补全或 Ctrl-D 查看候选，回车切换当前标签页的工作目录。重启 Neovim 后仍可使用目录历史。 |
| 清空目录历史 | `:TermodeClearCwdHistory` 清空所有会话共享的目录列表。 |
| 设置全局工作目录 | 用 Neovim 内置命令 `` :cd `=getcwd(-1, 0)` `` 将全局目录设为当前标签页的目录。 |

## 配置

以下为全部配置项及默认值。传给 lazy.nvim 的 `opts` 或 `require("termode").setup({...})` 即可。

```lua
opts = {
  shell = nil,
  open_command = "e", -- 在 Neovim 中打开文件的 shell 命令名。
  shell_args = { "-l" }, -- 默认启动登录 shell。设为 {} 可省略 -l。

  layouts = { "vertical", "horizontal", "float", "tab" }, -- 首项为初始布局。各标签页打开终端时共用最近选中的布局，<leader>tl 按列表顺序循环。
  -- 浮窗宽、高分别占编辑区的比例，取值均为 (0, 1]。
  float_width = 0.8,
  float_height = 0.8,
  shell_highlight = "#FFAF00", -- 选中 shell 的标签背景色。可设为 #RRGGBB 颜色值，或设为 false 关闭高亮。
  show_hints = true, -- 在输入区底栏右侧显示帮助快捷键
  sync_cwd = true, -- 同步 shell 与当前标签页的工作目录。
  -- 允许 :qa 结束 termode 的 shell。Neovim 仍会检查未保存的文件。
  force_close_terminal = true,

  toggle_key = "<leader>tt",
  switch_key = "<leader>ts",
  focus_key = "<leader>ti",
  interact_key = "<leader>tI",
  rename_key = "<leader>tr",
  renumber_key = "<leader>t#",
  layout_key = "<leader>tl",
  help_key = "<leader>t?", -- 全局普通模式

  submit_key = { "<CR>", "<C-s>" },
  output_open_file_key = "<CR>", -- 在输出区的可视模式打开选中的文件，可设为 false 关闭。
  complete_key = "<Tab>", -- 设为 false 可使用自己的插入模式 Tab 映射。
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

## Config Shell LSP

使用 shell 补全无需额外安装插件。按 Tab 就能获取当前 Bash 或 Zsh 会话提供的候选项。如果还希望根据输入区的代码获取补全建议，并在输入时看到错误提示，可以通过 Neovim 内置的语言服务器协议（LSP）客户端连接语言服务器。

### 各个工具的作用

- [Shuck](https://github.com/ewhauser/shuck) 是语言服务器，负责分析 sh、Bash 和 Zsh 代码，向 Neovim 提供补全建议和诊断信息。
- [Mason](https://github.com/mason-org/mason.nvim) 负责安装 Shuck 的可执行文件，让 Neovim 能找到它。
- [nvim-lspconfig](https://github.com/neovim/nvim-lspconfig/blob/master/lsp/shuck.lua) 提供 Shuck 的启动配置，告诉 Neovim 如何启动它，以及在哪些文件类型中使用它。
- [mason-lspconfig](https://github.com/mason-org/mason-lspconfig.nvim) 连接 Mason 和 Neovim 的 LSP 客户端。它让 Mason 安装你列出的语言服务器，默认会自动启用已安装的服务器。

### 使用 lazy.nvim 配置 Shuck

以下示例使用 Neovim 0.11.3 或更高版本及 [lazy.nvim](https://lazy.folke.io/)。如果你已经在用 mason-lspconfig，把 `"shuck"` 加入现有的 `ensure_installed` 列表，然后从第 2 步继续。

1. **添加插件。** 将以下配置放进 lazy.nvim 的插件列表，与 termode 的配置并列。不要放进 termode 的 `opts` 表中。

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

2. **安装插件。** 保存配置，重启 Neovim，运行 `:Lazy install`。安装完成后再重启一次 Neovim。
3. **确认服务器已安装。** 运行 `:Mason`，在已安装列表中查找 `shuck`。如果没找到，运行 `:MasonInstall shuck`。
4. **检查连接。** 按 `<leader>ti` 打开 termode 输入区，按 Esc 后运行 `:checkhealth vim.lsp`。在活跃客户端列表中查找 `shuck`。如果没找到，回到输入区运行 `:set filetype?`，确认文件类型为 `sh`、`bash` 或 `zsh`。如果你关闭了 mason-lspconfig 的自动启用功能，请在插件配置之后加上 `vim.lsp.enable("shuck")`，然后重启 Neovim。
5. **试用补全。** 在输入区进入插入模式，输入一段 shell 命令。先按 Ctrl-X，再按 Ctrl-O，获取 Shuck 的补全建议。按 Tab 仍然使用 shell 自带的补全规则。

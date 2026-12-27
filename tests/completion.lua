-- Run from the repository root with nvim --clean --headless -l tests/completion.lua
local fn = vim.fn
local root = fn.getcwd()
local tmp = fn.tempname()
fn.mkdir(tmp .. "/space folder", "p")
fn.mkdir(tmp .. "/second", "p")
fn.writefile({ [[source "$HOME/.bashrc"]] }, tmp .. "/.bash_profile")
fn.writefile({ "PS1='ready> '", "HISTCONTROL=ignorespace" }, tmp .. "/.bashrc")
fn.writefile({ "PROMPT='ready> '" }, tmp .. "/.zshrc")
-- Ensure gre<Tab> has multiple matches even on a minimal PATH.
for _, rc in ipairs({ "/.bashrc", "/.zshrc" }) do
  fn.writefile({ "gretmode() { :; }" }, tmp .. rc, "a")
end
local old_command = "echo termode-history"
local recent_command = "echo t-e-r-m-o-d-e-history"
for _, name in ipairs({ "bash", "zsh" }) do
  fn.writefile({ 'HISTFILE="$HOME/' .. name .. '-history"', 'HISTSIZE=1000', 'SAVEHIST=1000' }, tmp .. "/." .. name .. "rc", "a")
end
local repo = tmp .. "/second"
local function git(...)
  local args = { "git", "-C", repo, ... }
  assert(vim.system(args):wait().code == 0)
end
git("init", "-q")
git("-c", "user.name=Termode", "-c", "user.email=test@localhost", "commit", "-qm", "test", "--allow-empty")
git("branch", "termode-topic")
local git_bash = vim.env.GIT_COMPLETION_BASH
for _, path in ipairs({ "/Library/Developer/CommandLineTools/usr/share/git-core/git-completion.bash",
  "/usr/share/bash-completion/completions/git" }) do
  if not git_bash and fn.filereadable(path) == 1 then git_bash = path end
end
local function check(shell, login)
  local short, long, fuzzy = "uv run pip", "uv run python train.py --steps 1000", "echo uv run p"
  fn.writefile({ old_command, recent_command, short, long, fuzzy }, tmp .. "/" .. fn.fnamemodify(shell, ":t") .. "-history")
  local job = fn.jobstart({ vim.v.progpath, "--clean", "--headless", "--embed", "-i", "NONE" },
    { rpc = true, cwd = tmp, env = { HOME = tmp, ZDOTDIR = tmp } })
  local function call(method, ...) return vim.rpcrequest(job, method, ...) end
  local function lua(code, ...) return call("nvim_exec_lua", code, { ... }) end
  local function keys(text) call("nvim_input", text) end
  local function draft() return call("nvim_buf_get_lines", 0, 0, -1, false) end
  local function wait(test, label)
    assert(vim.wait(6500, test, 30), shell .. " " .. label .. ": " .. vim.inspect(draft()) .. " " ..
      lua("return vim.fn.execute('messages') .. vim.inspect(vim.api.nvim_buf_get_lines(vim.fn.winbufnr(vim.fn.winnr('k')),0,-1,false))"))
  end
  lua([[local root, shell, login = ...
    vim.opt.runtimepath:prepend(root)
    vim.o.shell = "/bin/sh"
    vim.o.columns = 200
    local opts = { shell = shell }
    if not login then opts.shell_args = {} end
    require("termode").setup(opts)
    require("termode").focus()
  ]], root, shell, login)
  wait(function() return call("nvim_get_mode").mode == "i" end, "insert mode")
  local history = "termode://history/" .. call("nvim_get_current_buf")
  local function history_open() return lua("return vim.fn.bufwinid(...) > 0", history) end
  keys("<M-r>")
  wait(history_open, "history on first search")
  keys("termode-history<CR>")
  wait(function() return draft()[1] == old_command end, "rank persisted history")
  keys("<CR>")
  wait(function() return draft()[1] == "" end, "submit recalled history")
  keys("<M-r>")
  wait(history_open, "merged history")
  local occurrences = lua([[local count = 0
    local name, command = ...
    for _, word in ipairs(vim.api.nvim_buf_get_lines(vim.fn.bufnr(name), 0, -1, false)) do
      if word == command then count = count + 1 end
    end
    return count]], history, old_command)
  assert(occurrences == 1)
  keys("<C-e>")
  for rank, expected in ipairs({ long, short, fuzzy }) do
    keys("<C-u>uv run p<M-r>")
    wait(history_open, "prefix search")
    keys(("<Tab>"):rep(rank - 1) .. "<CR>")
    wait(function() return draft()[1] == expected end, "expected history match " .. expected)
  end
  keys("<C-u>")
  local direct = "echo directhistory"
  lua([[local output = vim.fn.winbufnr(vim.fn.winnr("k"))
    vim.api.nvim_chan_send(vim.b[output].terminal_job_id, (...) .. "\n")]], direct)
  keys("cd spa<Tab>")
  wait(function() return draft()[1]:match("space\\ folder/") end, "directory completion")
  keys("<C-u>directhistory<M-r>")
  wait(history_open, "history typed directly in the shell")
  keys("<CR>")
  wait(function() return draft()[1] == direct end, "recall direct shell command")
  local function set(lines, row, col)
    call("nvim_buf_set_lines", 0, 0, -1, false, lines)
    call("nvim_win_set_cursor", 0, { row, col })
  end
  set({ "echo first", "cd spa; echo after" }, 2, 6)
  keys("<Tab>")
  wait(function() return vim.deep_equal(draft(), { "echo first", "cd space\\ folder/; echo after" }) end, "multiline suffix")
  set({ 'cd "spa"; echo after' }, 1, 7)
  keys("<Tab>")
  wait(function() return draft()[1] == 'cd "space folder/"; echo after' end, "quoted directory")
  assert(lua("return vim.bo.filetype") == fn.fnamemodify(shell, ":t"))
  local bash = shell:match("bash$")
  local probe = bash and "shopt -q login_shell" or "[[ -o login ]]"
  local startup = probe .. " && echo mode=login || echo mode=ordinary"
  set({ startup }, 1, #startup)
  keys("<CR>")
  local expected = login and "mode=login" or "mode=ordinary"
  wait(function()
    return lua([[local buf = vim.fn.winbufnr(vim.fn.winnr("k"))
      return vim.tbl_contains(vim.api.nvim_buf_get_lines(buf, 0, -1, false), ...)]], expected)
  end, "shell login state")
  if bash then
    fn.delete(tmp .. "/history-check")
    keys([[history -w "$HOME/history-check"<CR>]])
    wait(function() return fn.filereadable(tmp .. "/history-check") == 1 end, "history snapshot")
    local history = table.concat(fn.readfile(tmp .. "/history-check"), "\n")
    assert(history:find(startup, 1, true) and not history:find("TERMODE_BASH_INIT", 1, true) and not history:find("/shell/completion.bash", 1, true), history)
  end
  local install = shell:match("bash$") and "complete -W 'first second' tmprobe" or
    "compdef '_values candidates first second' tmprobe"
  set({ install }, 1, #install)
  keys("<CR>")
  wait(function()
    return lua([[local buf=vim.fn.winbufnr(vim.fn.winnr("k"))
      return table.concat(vim.api.nvim_buf_get_lines(buf,0,-1,false),"\n"):find(...,1,true) ~= nil]], install)
  end, "registered completion")
  vim.wait(250)
  set({ "tmprobe s" }, 1, 9)
  keys("<Tab>")
  wait(function() return draft()[1]:match("^tmprobe second%s*$") end, "session completion")
  local function popup() return lua("return vim.fn.pumvisible()") == 1 end
  set({ "gre" }, 1, 3)
  keys("<Tab>")
  wait(popup, "native command menu")
  local info = lua("return vim.fn.complete_info()")
  local target
  for i, item in ipairs(info.items) do
    if vim.trim(item.word) == "grep" then target = i - 1; break end
  end
  assert(target, vim.inspect(info.items))
  for _ = 1, (target - info.selected) % (#info.items + 1) do keys("<C-n>") end
  keys("<CR>")
  wait(function() return not popup() and draft()[1]:match("^grep%s*$") end, "accept grep")
  assert(call("nvim_win_get_cursor", 0)[2] == #draft()[1])
  keys("X")
  wait(function() return draft()[1]:match("^grep%s*X$") end, "insert after candidate")
  set({ "echo first", "tmprobe ; echo after" }, 2, 8)
  keys("<Tab>")
  wait(popup, "multiline native menu")
  keys("<Down><C-e>")
  wait(function() return not popup() and vim.deep_equal(draft(), { "echo first", "tmprobe ; echo after" }) end,
    "cancel completion")
  if shell:match("zsh$") or git_bash then
    local command = "cd second"
    if shell:match("bash$") then command = "source " .. fn.shellescape(git_bash) .. " && " .. command end
    set({ command }, 1, #command)
    keys("<CR>")
    wait(function() return lua([[return vim.wo[vim.fn.win_getid(vim.fn.winnr("k"))].statusline:find("/second",1,true) ~= nil]]) end, "shell cwd")
    set({ "git switch termode-t" }, 1, #"git switch termode-t")
    keys("<Tab>")
    wait(function() return draft()[1]:match("^git switch termode%-topic%s*$") end, "Git branch completion")
  end
  set({ "cd nothing-matches-this" }, 1, #"cd nothing-matches-this")
  keys("<Tab>")
  vim.wait(250)
  assert(draft()[1] == "cd nothing-matches-this")
  lua("vim.cmd.TermodeClose()")
  fn.jobstop(job)
end
local shells = { "/bin/bash", "/bin/zsh" }
local bash = fn.exepath("bash")
if bash ~= "/bin/bash" and bash ~= "" then shells[#shells + 1] = bash end
for _, shell in ipairs(shells) do
  check(shell, true)
  check(shell, false)
end
print("termode shell completion tests passed")

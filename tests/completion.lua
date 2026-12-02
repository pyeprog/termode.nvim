-- Run from the repository root with nvim --clean --headless -l tests/completion.lua
local fn = vim.fn
local root = fn.getcwd()
local tmp = fn.tempname()
fn.mkdir(tmp .. "/space folder", "p")
fn.mkdir(tmp .. "/second", "p")
fn.writefile({ "PS1='ready> '" }, tmp .. "/.bashrc")
fn.writefile({ "PROMPT='ready> '" }, tmp .. "/.zshrc")
-- Ensure gre<Tab> has multiple matches even on a minimal PATH.
for _, rc in ipairs({ "/.bashrc", "/.zshrc" }) do
  fn.writefile({ "gretmode() { :; }" }, tmp .. rc, "a")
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
local function check(shell)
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
  lua([[local root, shell = ...
    vim.opt.runtimepath:prepend(root)
    vim.o.shell = shell
    vim.o.columns = 200
    require("termode").setup()
    vim.cmd.Termode()
  ]], root, shell)
  wait(function() return call("nvim_get_mode").mode == "i" end, "insert mode")
  keys("cd spa<Tab>")
  wait(function() return draft()[1]:match("space\\ folder/") end, "directory completion")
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
for _, shell in ipairs(shells) do check(shell) end
print("termode shell completion tests passed")

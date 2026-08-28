local M = {}
local health = vim.health or require("health")

M.check = function()
  health.start("boilerplate_plugin")
  health.ok("Lua module loaded")

  local version = vim.version()
  local ok = version.major > 0 or (version.major == 0 and version.minor >= 10)
  if ok then
    health.ok(string.format("Neovim %d.%d.%d (>= 10.0)", version.major, version.minor, version.patch))
  else
    health.warn(string.format("Neovim %d.%d.%d; plugin targets >= 10.0", version.major, version.minor, version.patch))
  end

  local ok
  if vim.treesitter.language.add then
    ok = pcall(vim.treesitter.language.add, "cpp")
  else
    ok = pcall(vim.treesitter.language.require_language, "cpp")
  end
  if ok then
    health.ok("tree-sitter cpp parser available (required for :BoilerplateImpl)")
  else
    health.error("tree-sitter cpp parser missing; run :TSInstall cpp (required for :BoilerplateImpl)")
  end
end

return M

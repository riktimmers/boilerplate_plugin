local config = require("boilerplate_plugin.config")
local impl = require("boilerplate_plugin.impl")

local M = {}
M.options = nil
M._impl_keymap = nil

function M._opfunc(_type)
  local s = vim.fn.line("'[")
  local e = vim.fn.line("']")
  impl.implement(0, s, e)
end

function M.set_impl_keymap(key)
  if M._impl_keymap and M._impl_keymap ~= "" then
    pcall(vim.keymap.del, "v", M._impl_keymap)
  end
  M._impl_keymap = key
  if key and key ~= "" then
    vim.keymap.set("v", key, function()
      vim.o.operatorfunc = "v:lua.require'boilerplate_plugin'._opfunc"
      vim.api.nvim_feedkeys("g@", "x", false)
    end, { silent = true })
  end
end

function M.setup(opts)
  M.options = config.merge(opts)

  if M.options.greet_on_setup then
    vim.notify(M.options.greeting, vim.log.levels.INFO)
  end

  M.set_impl_keymap(M.options.impl_keymap)
end

function M.impl_keymap_set()
  return M._impl_keymap ~= nil
end

function M.hello(name)
  name = name or M.options.greeting_target
  local msg = string.format("%s, %s!", M.options.greeting, name)
  vim.notify(msg, vim.log.levels.INFO)
  return msg
end

function M.echo_runtime()
  local version = vim.version()
  vim.notify(
    string.format("Neovim %d.%d.%d", version.major, version.minor, version.patch),
    vim.log.levels.INFO
  )
end

function M.implement(bufnr, line1, line2)
  return impl.implement(bufnr, line1, line2)
end

return M

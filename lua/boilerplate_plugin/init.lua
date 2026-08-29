local config = require("boilerplate_plugin.config")
local impl = require("boilerplate_plugin.impl")

local M = {}
M.options = nil
M._impl_keymap = nil

function M._visual_range()
  local mode = vim.fn.mode()
  local s, e
  if mode == "v" or mode == "V" or mode == "\22" then
    local a = vim.fn.getpos("v")
    local b = vim.fn.getpos(".")
    if a[2] > b[2] or (a[2] == b[2] and a[3] > b[3]) then
      a, b = b, a
    end
    s, e = a[2], b[2]
  else
    s = vim.fn.line("'<")
    e = vim.fn.line("'>")
  end
  return s, e
end

function M._from_visual()
  local s, e = M._visual_range()
  impl.implement(0, s, e)
end

function M.set_impl_keymap(key)
  if M._impl_keymap and M._impl_keymap ~= "" then
    pcall(vim.keymap.del, "v", M._impl_keymap)
  end
  M._impl_keymap = key
  if key and key ~= "" then
    vim.keymap.set({ "v", "x" }, key, function()
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "x", false)
      M._from_visual()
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

local loaded = false
function M._autoload()
  if loaded then
    return
  end
  loaded = true

  vim.api.nvim_create_user_command("BoilerplateImpl", function(opts)
    local l1 = opts.line1 or vim.fn.line("'<")
    local l2 = opts.line2 or vim.fn.line("'>")
    M.implement(0, l1, l2)
  end, {
    range = true,
    desc = "Implement selected C++ declarations in a .cpp file",
  })

  vim.api.nvim_create_user_command("BoilerplateHello", function(opts)
    M.hello(opts.args ~= "" and opts.args or nil)
  end, {
    nargs = "?",
    desc = "Greet via boilerplate_plugin",
  })

  vim.api.nvim_create_user_command("BoilerplateRuntime", function()
    M.echo_runtime()
  end, {
    desc = "Print current Neovim runtime version",
  })

  vim.keymap.set("n", "<Plug>(BoilerplateHello)", function()
    M.hello()
  end, { silent = true })

  vim.keymap.set({ "v", "x" }, "<Plug>(BoilerplateImpl)", function()
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "x", false)
    M._from_visual()
  end, { silent = true })

  if not M._impl_keymap then
    M.set_impl_keymap(config.defaults.impl_keymap)
  end
end

return M

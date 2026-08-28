local M = {}

M.defaults = {
  greeting = "Hello",
  greeting_target = "world",
  greet_on_setup = false,
  header_exts = { "h", "hpp", "hh", "hxx", "h++" },
  impl_indent = "  ",
  impl_open_target = false,
  impl_src_dir = "src",
  impl_keymap = "<leader>gi",
}

function M.merge(opts)
  opts = opts or {}
  return vim.tbl_deep_extend("force", {}, M.defaults, opts)
end

return M

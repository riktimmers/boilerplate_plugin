local config = require("boilerplate_plugin.config")

local M = {}

local function node_text(node, buf)
  if node.text then
    return node:text(buf)
  end
  return vim.treesitter.get_node_text(node, buf)
end

local function ensure_cpp_parser()
  if vim.treesitter.language.add then
    return pcall(vim.treesitter.language.add, "cpp")
  end
  return pcall(vim.treesitter.language.require_language, "cpp")
end

local function relative_path(from_dir, to_file)
  from_dir = vim.fn.fnamemodify(from_dir, ":p"):gsub("/$", "")
  to_file = vim.fn.fnamemodify(to_file, ":p")
  local from = vim.split(from_dir, "/")
  local to = vim.split(to_file, "/")
  local i = 1
  while i <= #from and i <= #to and from[i] == to[i] do
    i = i + 1
  end
  local parts = {}
  for _ = i, #from do
    table.insert(parts, "..")
  end
  for j = i, #to do
    table.insert(parts, to[j])
  end
  return table.concat(parts, "/")
end

local function include_path_for(header_path, target)
  local p = vim.fn.fnamemodify(header_path, ":p")
  local rel = p:gsub(".*/include/", "")
  if rel ~= p then
    return rel
  end
  return relative_path(vim.fn.fnamemodify(target, ":h"), header_path)
end

local function opts()
  local ok, p = pcall(require, "boilerplate_plugin")
  local user = (ok and p.options) or nil
  return vim.tbl_deep_extend("force", {}, config.defaults, user or {})
end

local function byte_off(buf, ar, ac, tr, tc)
  if tr == ar then
    return tc - ac
  end
  local off = 0
  for r = ar, tr - 1 do
    local line = vim.api.nvim_buf_get_lines(buf, r, r + 1, false)[1] or ""
    off = off + #line + 1
  end
  return off - ac + tc
end

local function range_text(buf, sr, sc, er, ec)
  local lines = vim.api.nvim_buf_get_text(buf, sr, sc, er, ec, {})
  return table.concat(lines, "\n")
end

local function walk(node, fn)
  fn(node)
  for i = 0, node:named_child_count() - 1 do
    walk(node:named_child(i), fn)
  end
end

local function find_class(node, buf)
  local p = node:parent()
  while p do
    if p:type() == "class_specifier" or p:type() == "struct_specifier" then
      for i = 0, p:named_child_count() - 1 do
        local c = p:named_child(i)
        if c:type() == "type_identifier" then
          return node_text(c, buf)
        end
      end
    end
    p = p:parent()
  end
  return nil
end

local function is_func_decl(node, buf)
  local has_fd, has_body = false, false
  for i = 0, node:named_child_count() - 1 do
    local c = node:named_child(i)
    if c:type() == "function_declarator" then
      has_fd = true
    elseif c:type() == "compound_statement" then
      has_body = true
    end
  end
  if not has_fd or has_body then
    return false
  end
  local txt = node_text(node, buf):gsub(";%s*$", "")
  if txt:match("=%s*0%s*$") or txt:match("=%s*default%s*$") or txt:match("=%s*delete%s*$") then
    return false
  end
  return true
end

local function signature_for(decl, buf)
  local dsr, dsc, der, dec = decl:range()
  local text = range_text(buf, dsr, dsc, der, dec)

  local fdecl
  for i = 0, decl:named_child_count() - 1 do
    local c = decl:named_child(i)
    if c:type() == "function_declarator" then
      fdecl = c
      break
    end
  end
  if not fdecl then
    return nil
  end

  local name_node = fdecl:named_child(0)
  if not name_node then
    return nil
  end
  local nsr, nsc = name_node:range()
  local noff = byte_off(buf, dsr, dsc, nsr, nsc)

  local removals = {}
  walk(decl, function(n)
    if n:type() ~= "optional_parameter_declaration" then
      return
    end
    local count = n:named_child_count()
    if count == 0 then
      return
    end
    local val = n:named_child(count - 1)
    local eq
    for i = 0, n:child_count() - 1 do
      local c = n:child(i)
      if not c:named() and node_text(c, buf) == "=" then
        eq = c
        break
      end
    end
    if eq and val then
      local esr, esc = eq:range()
      local _, _, ver, vec = val:range()
      table.insert(removals, {
        byte_off(buf, dsr, dsc, esr, esc),
        byte_off(buf, dsr, dsc, ver, vec),
      })
    end
  end)
  table.sort(removals, function(a, b)
    return a[1] > b[1]
  end)
  for _, r in ipairs(removals) do
    text = text:sub(1, r[1]) .. text:sub(r[2] + 1)
  end

  text = text:gsub(";%s*$", ""):gsub("%s+$", "")
  text = text
    :gsub("%s+%(", "(")
    :gsub("(%S)%s+%)", "%1)")
    :gsub("%s+,", ",")
    :gsub(",%s+", ", ")

  local cls = find_class(decl, buf)
  if cls then
    text = text:sub(1, noff) .. cls .. "::" .. text:sub(noff + 1)
  end

  return text
end

local update_cmake

local function write_target(target, header_path, stubs)
  target = vim.fn.fnamemodify(target, ":p")
  vim.fn.mkdir(vim.fn.fnamemodify(target, ":h"), "p")

  local target_dir = vim.fn.fnamemodify(target, ":h")
  local inc_path = include_path_for(header_path, target)
  local inc = '#include "' .. inc_path .. '"'

  local loaded_buf = vim.fn.bufnr(target)
  loaded_buf = loaded_buf ~= -1 and loaded_buf or nil

  local lines
  if loaded_buf then
    lines = vim.api.nvim_buf_get_lines(loaded_buf, 0, -1, false)
  elseif vim.fn.filereadable(target) == 1 then
    lines = vim.fn.readfile(target)
  else
    lines = {}
  end
  if #lines == 1 and lines[1] == "" then
    lines = {}
  end

  local has_inc, last_inc = false, 0
  for i, l in ipairs(lines) do
    if l:match("^%s*#include") then
      last_inc = i
      if l:find(inc_path, 1, true) then
        has_inc = true
      end
    end
  end
  if not has_inc then
    if last_inc > 0 then
      table.insert(lines, last_inc + 1, inc)
    else
      table.insert(lines, 1, inc)
    end
  end

  local added = {}
  for _, stub in ipairs(stubs) do
    local sig = stub:match("^(.-) %{")
    local dup = false
    for _, l in ipairs(lines) do
      if l:sub(1, #sig) == sig then
        dup = true
        break
      end
    end
    if not dup then
      table.insert(added, stub)
    end
  end

  if #added == 0 then
    vim.notify("boilerplate_plugin: selected function(s) already implemented in " .. target, vim.log.levels.INFO)
    if opts().impl_open_target then
      vim.cmd("edit " .. vim.fn.fnameescape(target))
    end
    return 0
  end

  if #lines > 0 and lines[#lines] ~= "" then
    table.insert(lines, "")
  end
  for _, l in ipairs(vim.split(table.concat(added, "\n\n"), "\n")) do
    table.insert(lines, l)
  end

  if loaded_buf then
    vim.api.nvim_buf_set_lines(loaded_buf, 0, -1, false, lines)
    vim.api.nvim_buf_call(loaded_buf, function()
      vim.cmd("write")
    end)
    vim.cmd("checktime " .. vim.fn.fnameescape(target))
  else
    vim.fn.writefile(lines, target)
  end

  if opts().impl_open_target then
    vim.cmd("edit " .. vim.fn.fnameescape(target))
  end

  if #added > 0 then
    local stem = vim.fn.fnamemodify(header_path, ":t:r")
    update_cmake(target, opts().cmake_var_prefix .. stem)
  end

  return #added
end

local function find_cmake(start_path)
  local dir = vim.fn.fnamemodify(start_path, ":p:h")
  while dir and dir ~= "" and dir ~= "/" do
    local candidate = dir .. "/" .. opts().cmake_lists_name
    if vim.fn.filereadable(candidate) == 1 then
      return candidate
    end
    dir = vim.fn.fnamemodify(dir, ":h")
  end
  return nil
end

local function esc_pattern(s)
  return s:gsub("([^%w_])", "%%%1")
end

local function is_set_line(line, var)
  local rest = line:match("^%s*set%s*%(%s*" .. esc_pattern(var) .. "(.*)$")
  if rest == nil then
    return false
  end
  return not rest:match("^[%w_]")
end

local function add_to_named_set(lines, setvar, entry)
  local si = nil
  for i, l in ipairs(lines) do
    if is_set_line(l, setvar) then
      si = i
      break
    end
  end
  if not si then
    return false
  end
  local ei = si
  while ei <= #lines do
    if lines[ei]:find(")", 1, true) then
      break
    end
    ei = ei + 1
  end
  for j = si, ei do
    if lines[j]:find(entry, 1, true) then
      return false
    end
  end
  if ei == si then
    lines[si] = lines[si]:gsub("%s*%)%s*$", " " .. entry .. ")")
  else
    local indent = "    "
    for j = si + 1, ei - 1 do
      local m = lines[j]:match("^(%s*)%S")
      if m then
        indent = m
        break
      end
    end
    table.insert(lines, ei, indent .. entry)
  end
  return true
end

function update_cmake(target, var)
  if not opts().cmake_update then
    return
  end

  local cmake = find_cmake(target)
  if not cmake then
    vim.notify(
      "boilerplate_plugin: no " .. opts().cmake_lists_name .. " found; skipping CMake update",
      vim.log.levels.WARN
    )
    return
  end

  local cmake_dir = vim.fn.fnamemodify(cmake, ":p:h")
  local rel = relative_path(cmake_dir, target)

  local loaded = vim.fn.bufnr(cmake)
  loaded = loaded ~= -1 and loaded or nil

  local lines
  if loaded then
    lines = vim.api.nvim_buf_get_lines(loaded, 0, -1, false)
  elseif vim.fn.filereadable(cmake) == 1 then
    lines = vim.fn.readfile(cmake)
  else
    return
  end

  local code_var = opts().cmake_code_var
  local code_i = nil
  for i, l in ipairs(lines) do
    if is_set_line(l, code_var) then
      code_i = i
      break
    end
  end

  local start_i = nil
  for i, l in ipairs(lines) do
    if is_set_line(l, var) then
      start_i = i
      break
    end
  end

  local changed = false

  if not start_i then
    local insert_at = #lines + 1
    if code_i then
      insert_at = code_i
    else
      for i, l in ipairs(lines) do
        if l:match("^%s*add_executable%s*%(") or l:match("^%s*add_library%s*%(") then
          insert_at = i
          break
        end
      end
    end
    table.insert(lines, insert_at, "set(" .. var .. " " .. rel .. ")")
    changed = true
  else
    local end_i = start_i
    while end_i <= #lines do
      if lines[end_i]:find(")", 1, true) then
        break
      end
      end_i = end_i + 1
    end

    local exists = false
    for j = start_i, end_i do
      if lines[j]:find(rel, 1, true) then
        exists = true
        break
      end
    end
    if not exists then
      if end_i == start_i then
        lines[start_i] = lines[start_i]:gsub("%s*%)%s*$", " " .. rel .. ")")
      else
        local indent = "    "
        for j = start_i + 1, end_i - 1 do
          local m = lines[j]:match("^(%s*)%S")
          if m then
            indent = m
            break
          end
        end
        table.insert(lines, end_i, indent .. rel)
      end
      changed = true
    end
  end

  if add_to_named_set(lines, code_var, opts().cmake_code_wrap:format(var)) then
    changed = true
  end

  if not changed then
    return
  end

  if loaded then
    vim.api.nvim_buf_set_lines(loaded, 0, -1, false, lines)
    vim.api.nvim_buf_call(loaded, function()
      vim.cmd("write")
    end)
    vim.cmd("checktime " .. vim.fn.fnameescape(cmake))
  else
    vim.fn.writefile(lines, cmake)
  end
  vim.notify("boilerplate_plugin: updated CMake: " .. var .. " -> " .. cmake, vim.log.levels.INFO)
end

function M.implement(bufnr, line1, line2)
  bufnr = bufnr or 0

  if not ensure_cpp_parser() then
    vim.notify(
      "boilerplate_plugin: C++ tree-sitter parser missing. Install it (e.g. :TSInstall cpp) and retry.",
      vim.log.levels.ERROR
    )
    return
  end

  local name = vim.api.nvim_buf_get_name(bufnr)
  local ext = vim.fn.fnamemodify(name, ":e"):lower()
  if not vim.tbl_contains(opts().header_exts, ext) then
    vim.notify("boilerplate_plugin: not a C++ header (ext: " .. (ext or "?") .. ")", vim.log.levels.ERROR)
    return
  end

  if not line1 or not line2 then
    line1, line2 = vim.fn.line("'<"), vim.fn.line("'>")
  end
  local sel_sr, sel_er = line1 - 1, line2 - 1

  local parser = vim.treesitter.get_parser(bufnr, "cpp")
  local root = parser:parse()[1]:root()

  local decls = {}
  walk(root, function(n)
    if not (n:type() == "declaration" or n:type() == "field_declaration") then
      return
    end
    if not is_func_decl(n, bufnr) then
      return
    end
    local sr, _, er = n:range()
    local last = (er > sr) and (er - 1) or sr
    if sr <= sel_er and last >= sel_sr then
      table.insert(decls, n)
    end
  end)

  if #decls == 0 then
    vim.notify("boilerplate_plugin: no function declarations in selection", vim.log.levels.WARN)
    return
  end

  local stubs = {}
  for _, d in ipairs(decls) do
    local sig = signature_for(d, bufnr)
    if sig then
      table.insert(stubs, sig .. " {\n" .. opts().impl_indent .. "\n}")
    end
  end
  if #stubs == 0 then
    return
  end

  local stem = vim.fn.fnamemodify(name, ":t:r")
  local dir = vim.fn.fnamemodify(name, ":h")
  local src = opts().impl_src_dir
  local target_dir = dir:gsub("include", src)
  local default_target = target_dir .. "/" .. stem

  vim.ui.input({
    prompt = "Implement in .cpp: ",
    default = default_target,
    completion = "file",
  }, function(input)
    if not input or input == "" then
      return
    end
    if not input:match("%.cpp$") then
      input = input .. ".cpp"
    end
    local n = write_target(input, name, stubs)
    if n and n > 0 then
      vim.notify(
        string.format("boilerplate_plugin: implemented %d function(s) in %s", n, input),
        vim.log.levels.INFO
      )
    end
  end)
end

return M

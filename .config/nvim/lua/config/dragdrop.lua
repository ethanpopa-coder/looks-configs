-- Open files dragged from the OS file manager into Neovim.
--
-- A terminal (e.g. kitty) delivers a dropped file as a bracketed paste, which
-- Neovim hands to the overridable `vim.paste()` handler. When the pasted text
-- is nothing but existing file paths, open them instead of pasting the text.
-- See :h vim.paste().
local M = {}

local orig_paste = vim.paste

-- Turn one pasted line into an absolute path, or nil if it isn't a real file.
local function to_path(s)
  s = s:gsub("^%s+", ""):gsub("%s+$", "")
  if s == "" then
    return nil
  end
  if s:match("^file://") then
    s = vim.uri_to_fname(s)
  else
    s = vim.uri_decode(s)
  end
  s = s:gsub("\\ ", " ") -- some terminals escape spaces in dropped paths
  if (s:sub(1, 1) == '"' and s:sub(-1) == '"') or (s:sub(1, 1) == "'" and s:sub(-1) == "'") then
    s = s:sub(2, -2)
  end
  s = vim.fn.expand(s) -- expand ~
  if s == "" then
    return nil
  end
  if vim.fn.filereadable(s) == 1 or vim.fn.isdirectory(s) == 1 then
    return vim.fn.fnamemodify(s, ":p")
  end
  return nil
end

-- Return the list of paths if *every* non-blank pasted line is an existing
-- file/dir, otherwise nil (meaning: treat it as an ordinary paste).
local function dropped_paths(lines)
  local paths = {}
  for _, line in ipairs(lines) do
    if line:match("%S") then
      local p = to_path(line)
      if not p then
        return nil
      end
      paths[#paths + 1] = p
    end
  end
  return #paths > 0 and paths or nil
end

-- Open a single file in the current window, unless that window is busy with a
-- modified buffer, in which case use a new tab so nothing is lost.
local function edit_file(path)
  local buf = vim.api.nvim_get_current_buf()
  local busy = vim.bo[buf].modified or vim.bo[buf].buftype ~= ""
  if busy then
    vim.cmd.tabedit(vim.fn.fnameescape(path))
  else
    vim.cmd.edit(vim.fn.fnameescape(path))
  end
end

local function open(paths)
  local files, dirs = {}, {}
  for _, p in ipairs(paths) do
    if vim.fn.isdirectory(p) == 1 then
      dirs[#dirs + 1] = p
    else
      files[#files + 1] = p
    end
  end

  if #files > 0 then
    edit_file(files[1])
    for i = 2, #files do
      vim.cmd.badd(vim.fn.fnameescape(files[i]))
    end
  elseif #dirs > 0 then
    local ok, snacks = pcall(require, "snacks")
    if ok and snacks.explorer then
      snacks.explorer({ cwd = dirs[1] })
    else
      vim.cmd.edit(vim.fn.fnameescape(dirs[1]))
    end
  end

  local names = {}
  for _, p in ipairs(paths) do
    names[#names + 1] = vim.fn.fnamemodify(p, ":t")
  end
  vim.notify(
    ("Opened %d dropped %s: %s"):format(#paths, #paths == 1 and "item" or "items", table.concat(names, ", ")),
    vim.log.levels.INFO,
    { title = "Drag & Drop" }
  )
end

function M.setup()
  vim.paste = function(lines, phase)
    -- A drop is a single "non-streaming" paste (phase == -1). Only hijack it
    -- from normal/visual mode, so pasting a path as text keeps working.
    if phase == -1 and vim.fn.mode():match("^[nvV\22]") then
      local paths = dropped_paths(lines)
      if paths then
        vim.schedule(function()
          open(paths)
        end)
        return true
      end
    end
    return orig_paste(lines, phase)
  end
end

return M

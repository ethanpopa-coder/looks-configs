-- Render `**bold**` inline in every filetype, not just Markdown.
--
-- The `b` visual mapping inserts real `**` markers. Markdown files get rendered
-- by render-markdown.nvim; this module covers all other filetypes by concealing
-- the markers and highlighting the text between them as bold.
local M = {}

local ns = vim.api.nvim_create_namespace("user_bold")
local group = vim.api.nvim_create_augroup("UserBold", { clear = true })
local queued = {}

local function clear(buf)
  if vim.api.nvim_buf_is_valid(buf) then
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  end
end

function M.render(buf)
  buf = buf or vim.api.nvim_get_current_buf()
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end

  clear(buf)

  local found = false
  for row, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
    local init = 1
    while true do
      local s, e, inner = line:find("%*%*([^%*\n]-)%*%*", init)
      if not s then
        break
      end

      -- Render any non-empty marker pair, including selections that kept
      -- surrounding spaces (e.g. `**  text  **`).
      if inner:find("%S") then
        found = true
        local r = row - 1
        vim.api.nvim_buf_set_extmark(buf, ns, r, s - 1, { end_col = s + 1, conceal = "" })
        vim.api.nvim_buf_set_extmark(buf, ns, r, s + 1, { end_col = e - 2, hl_group = "@markup.strong" })
        vim.api.nvim_buf_set_extmark(buf, ns, r, e - 2, { end_col = e, conceal = "" })
      end

      init = e + 1
    end
  end

  if found then
    for _, win in ipairs(vim.fn.win_findbuf(buf)) do
      vim.api.nvim_set_option_value("conceallevel", 2, { win = win, scope = "local" })
      -- Conceal the markers on the cursor line too, in every mode.
      vim.api.nvim_set_option_value("concealcursor", "nvic", { win = win, scope = "local" })
    end
  end
end

local function schedule(buf)
  if queued[buf] then
    return
  end
  queued[buf] = true
  vim.defer_fn(function()
    queued[buf] = nil
    M.render(buf)
  end, 50)
end

function M.setup()
  vim.api.nvim_create_autocmd({ "BufWinEnter", "BufEnter", "BufReadPost", "FileType", "TextChanged", "InsertLeave" }, {
    group = group,
    callback = function(args)
      schedule(args.buf)
    end,
  })

  -- Render buffers that were already open when this module loaded.
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) then
      schedule(buf)
    end
  end
end

return M

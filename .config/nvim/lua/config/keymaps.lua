-- Toggle bold (**text**) on the current visual selection.
-- Pressing `b` in visual mode wraps the selection in `**`, or removes the
-- surrounding `**` when the selection is already bold.
vim.keymap.set("x", "b", function()
  local mode = vim.fn.mode()
  local is_linewise = mode == "V"

  local esc = vim.api.nvim_replace_termcodes("<Esc>", true, false, true)
  vim.api.nvim_feedkeys(esc, "x", false)

  local buf = vim.api.nvim_get_current_buf()
  local start_mark = vim.api.nvim_buf_get_mark(buf, "<")
  local end_mark = vim.api.nvim_buf_get_mark(buf, ">")
  local row1, col1 = start_mark[1], start_mark[2]
  local row2, col2 = end_mark[1], end_mark[2]

  if row1 == 0 or row2 == 0 then
    return
  end

  -- Linewise selections cover whole lines. `'>` may hold MAXCOL for them, so
  -- clamp the end column to the last character of the last selected line.
  local first_buf_line = vim.api.nvim_buf_get_lines(buf, row1 - 1, row1, false)[1] or ""
  local last_buf_line = vim.api.nvim_buf_get_lines(buf, row2 - 1, row2, false)[1] or ""
  col2 = math.min(col2, #last_buf_line - 1)
  local end_col = math.min(col2 + 1, #last_buf_line)

  if is_linewise then
    col1 = 0
  end

  local lines = vim.api.nvim_buf_get_text(buf, row1 - 1, col1, row2 - 1, end_col, {})
  local text = table.concat(lines, "\n")
  if text == "" then
    return
  end

  local rep_row, rep_col = row1 - 1, col1
  local rep_end_row, rep_end_col = row2 - 1, end_col

  -- When the Markdown markers are concealed, selecting the visible word does
  -- not include the `**` around it, so also detect markers just outside.
  local inner_bold = #text > 4 and text:sub(1, 2) == "**" and text:sub(-2) == "**"
  local outer_bold = col1 >= 2
    and first_buf_line:sub(col1 - 1, col1) == "**"
    and last_buf_line:sub(end_col + 1, end_col + 2) == "**"

  local new_text
  if inner_bold then
    new_text = text:sub(3, -3) -- unbold
  elseif outer_bold then
    new_text = text -- unbold by removing the surrounding markers
    rep_col = rep_col - 2
    rep_end_col = rep_end_col + 2
  else
    new_text = "**" .. text .. "**" -- bold
  end

  local new_lines = vim.split(new_text, "\n", { plain = true })
  vim.api.nvim_buf_set_text(buf, rep_row, rep_col, rep_end_row, rep_end_col, new_lines)

  -- Leave the cursor at the end of the bolded text.
  local last_line = new_lines[#new_lines]
  local last_col = #new_lines > 1 and #last_line or rep_col + #last_line
  -- `nvim_win_set_cursor` uses 1-based rows, unlike buffer marks.
  vim.api.nvim_win_set_cursor(0, { rep_row + #new_lines, last_col })

  -- Make the change show up immediately, also outside Markdown buffers.
  require("config.bold").render(buf)
end, { desc = "Toggle bold" })

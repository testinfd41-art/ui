--!nonstrict
-- Small bar entry: click to open the full Todo Manager panel.

local function getCounts()
  local raw = noctalia.readFile(noctalia.pluginDataDir() .. "/tasks.json")
  if raw == nil then return 0, 0 end

  local ok, data = pcall(function()
    return noctalia.json.decode(raw)
  end)
  if not ok or type(data) ~= "table" or type(data.tasks) ~= "table" then
    return 0, 0
  end

  local open = 0
  local overdue = 0
  local today = os.date("%Y-%m-%d")
  for _, task in ipairs(data.tasks) do
    if not task.completed and not task.parentId then
      open += 1
      if type(task.due) == "string" and task.due ~= "" and task.due < today then
        overdue += 1
      end
    end
  end
  return open, overdue
end

function update()
  local open, overdue = getCounts()
  barWidget.setGlyph("chart-area-line-filled")
  if overdue > 0 then
    barWidget.setText(tostring(open) .. " · " .. tostring(overdue) .. "!")
  else
    barWidget.setText(tostring(open))
  end
end

function onClick()
  noctalia.togglePanel("chris/todo-manager:panel")
end

--!nonstrict
-- Todo Manager for Noctalia v5.
-- Local-first storage: noctalia.pluginDataDir()/tasks.json

local DATA_FILE = "tasks.json"
local data = { version = 1, nextId = 1, tasks = {}, lists = { "Personal", "Work", "Study" } }
local view = "Today"
local searchQuery = ""
local selectedList = "All"
local editor = nil
local statusText = ""
local sortMode = "Due date"
local filterPriority = "All"
local showSubtasks = true

local views = { "Today", "Upcoming", "Inbox", "All", "Overdue", "Completed" }
local priorities = { "None", "Low", "Medium", "High", "Urgent" }
local recurrences = { "None", "Daily", "Weekly", "Monthly" }
local sortModes = { "Due date", "Priority", "Created" }

local function dataPath()
  return noctalia.pluginDataDir() .. "/" .. DATA_FILE
end

local function save()
  local ok, encoded = pcall(function()
    return noctalia.json.encode(data, true)
  end)
  if not ok or encoded == nil then
    statusText = "Could not encode task data."
    return false
  end
  local wrote, err = noctalia.writeFile(dataPath(), encoded)
  if not wrote then
    statusText = "Save failed: " .. tostring(err or "unknown error")
    return false
  end
  statusText = "Saved"
  return true
end

local function load()
  local raw = noctalia.readFile(dataPath())
  if raw == nil or raw == "" then
    save()
    return
  end

  local ok, decoded = pcall(function()
    return noctalia.json.decode(raw)
  end)
  if ok and type(decoded) == "table" then
    if type(decoded.tasks) == "table" then data.tasks = decoded.tasks end
    if type(decoded.lists) == "table" then data.lists = decoded.lists end
    if type(decoded.nextId) == "number" then data.nextId = decoded.nextId end
    data.version = 1
  else
    statusText = "Data file is invalid; new data was started. Your original file was not overwritten."
    noctalia.notifyError("Todo Manager", statusText)
  end
end

local function today()
  return os.date("%Y-%m-%d")
end

local function newId()
  local id = tostring(data.nextId)
  data.nextId += 1
  return id
end

local function findTask(id)
  for index, task in ipairs(data.tasks) do
    if tostring(task.id) == tostring(id) then return task, index end
  end
  return nil, nil
end

local function trim(value)
  return noctalia.string.trim(tostring(value or ""))
end

local function parseTags(value)
  local tags = {}
  for tag in string.gmatch(value or "", "[^,]+") do
    local cleaned = trim(tag)
    if cleaned ~= "" then table.insert(tags, cleaned) end
  end
  return tags
end

local function tagsText(tags)
  if type(tags) ~= "table" then return "" end
  return table.concat(tags, ", ")
end

local function validDate(value)
  if value == "" then return true end
  if not string.match(value, "^%d%d%d%d%-%d%d%-%d%d$") then return false end
  local y, m, d = string.match(value, "^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
  local stamp = os.time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 })
  return os.date("%Y-%m-%d", stamp) == value
end

local function addDays(dateText, amount)
  local y, m, d = string.match(dateText, "^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
  if not y then return today() end
  local stamp = os.time({ year = tonumber(y), month = tonumber(m), day = tonumber(d) + amount, hour = 12 })
  return os.date("%Y-%m-%d", stamp)
end

local function nextDue(dateText, recurrence)
  if recurrence == "Daily" then return addDays(dateText, 1) end
  if recurrence == "Weekly" then return addDays(dateText, 7) end
  if recurrence == "Monthly" then
    local y, m, d = string.match(dateText, "^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    if not y then return "" end
    local nextMonth = tonumber(m) + 1
    local nextYear = tonumber(y)
    if nextMonth > 12 then nextMonth = 1; nextYear += 1 end
    local first = os.time({ year = nextYear, month = nextMonth, day = 1, hour = 12 })
    local lastDay = tonumber(os.date("%d", os.time({ year = nextYear, month = nextMonth + 1, day = 0, hour = 12 })))
    local day = math.min(tonumber(d), lastDay)
    return string.format("%04d-%02d-%02d", nextYear, nextMonth, day)
  end
  return ""
end

local function addTask(title, due, priority, listName, tags, recurrence, notes, parentId)
  title = trim(title)
  if title == "" then
    statusText = "Give the task a title first."
    render()
    return
  end
  due = trim(due)
  if not validDate(due) then
    statusText = "Use a valid date in YYYY-MM-DD format."
    render()
    return
  end

  table.insert(data.tasks, {
    id = newId(),
    title = title,
    due = due,
    priority = priority or "None",
    list = listName or "Inbox",
    tags = parseTags(tags or ""),
    recurrence = recurrence or "None",
    notes = trim(notes or ""),
    parentId = parentId,
    completed = false,
    createdAt = os.time(),
    completedAt = 0,
  })
  save()
  statusText = "Task added"
end

local function completeTask(id)
  local task = findTask(id)
  if not task then return end

  task.completed = not task.completed
  if task.completed then
    task.completedAt = os.time()
    if task.recurrence and task.recurrence ~= "None" and task.due ~= "" then
      local nextDate = nextDue(task.due, task.recurrence)
      if nextDate ~= "" then
        addTask(task.title, nextDate, task.priority, task.list, tagsText(task.tags),
          task.recurrence, task.notes, task.parentId)
      end
    end
  else
    task.completedAt = 0
  end
  save()
  render()
end

local function deleteTask(id)
  local _, index = findTask(id)
  if not index then return end

  -- Remove the selected task and its direct children.
  local kept = {}
  for _, task in ipairs(data.tasks) do
    if tostring(task.id) ~= tostring(id) and tostring(task.parentId or "") ~= tostring(id) then
      table.insert(kept, task)
    end
  end
  data.tasks = kept
  save()
  render()
end

local function matchesView(task)
  if view == "Completed" then
    return task.completed
  end

  if task.completed then
    return false
  end

  if view == "Today" then
    return task.due == today()
        or (task.due == "" and (task.list or "Inbox") == "Inbox")
  end

  if view == "Upcoming" then
    return task.due ~= "" and task.due > today()
  end

  if view == "Inbox" then
    return (task.list or "Inbox") == "Inbox"
  end

  if view == "Overdue" then
    return task.due ~= "" and task.due < today()
  end

  if view == "All" then
    return true
  end

  return true
end

local function contains(haystack, needle)
  if needle == "" then return true end
  return string.find(string.lower(haystack or ""), string.lower(needle), 1, true) ~= nil
end

local function taskMatches(task)
  if not matchesView(task) then return false end
  if selectedList ~= "All" and task.list ~= selectedList then return false end
  if filterPriority ~= "All" and task.priority ~= filterPriority then return false end
  if not contains(task.title, searchQuery)
      and not contains(task.notes, searchQuery)
      and not contains(tagsText(task.tags), searchQuery) then
    return false
  end
  return true
end

local function priorityRank(priority)
  for i, value in ipairs(priorities) do
    if value == priority then return i end
  end
  return 1
end

local function sortedTasks()
  local result = {}
  for _, task in ipairs(data.tasks) do
    if taskMatches(task) and not task.parentId then
      table.insert(result, task)
    end
  end

  table.sort(result, function(a, b)
    if sortMode == "Priority" then
      if priorityRank(a.priority) ~= priorityRank(b.priority) then
        return priorityRank(a.priority) > priorityRank(b.priority)
      end
    elseif sortMode == "Created" then
      return (a.createdAt or 0) > (b.createdAt or 0)
    end

    local ad = a.due or ""
    local bd = b.due or ""
    if ad == "" then ad = "9999-99-99" end
    if bd == "" then bd = "9999-99-99" end
    if ad ~= bd then return ad < bd end
    return tostring(a.id) < tostring(b.id)
  end)
  return result
end

local function countOpen()
  local total, done, overdue = 0, 0, 0
  for _, task in ipairs(data.tasks) do
    if not task.parentId then
      if task.completed then
        done += 1
      else
        total += 1
        if task.due ~= "" and task.due < today() then overdue += 1 end
      end
    end
  end
  return total, done, overdue
end

local function startEdit(task)
  editor = {
    id = task and task.id or nil,
    title = task and task.title or "",
    due = task and task.due or "",
    priority = task and task.priority or "None",
    list = task and task.list or "Inbox",
    tags = task and tagsText(task.tags) or "",
    recurrence = task and task.recurrence or "None",
    notes = task and task.notes or "",
  }
  render()
end

local function listOptions()
  local options = { "Inbox" }
  for _, name in ipairs(data.lists) do
    if name ~= "Inbox" then table.insert(options, name) end
  end
  return options
end

local function selectedIndex(options, value)
  for i, option in ipairs(options) do
    if option == value then return i - 1 end
  end
  return 0
end

local function addSubtask(parent)
  editor = {
    id = nil, parentId = parent.id, title = "", due = parent.due or "",
    priority = parent.priority or "None", list = parent.list or "Inbox",
    tags = "", recurrence = "None", notes = "",
  }
  render()
end

local function taskRow(task)
  local children = {
    ui.button({
      glyph = task.completed and "check-circle-2" or "circle",
      variant = "ghost",
      onClick = function() completeTask(task.id) end,
    }),
    ui.column({ flexGrow = 1, gap = 2 }, {
      ui.label({
        text = task.title,
        fontWeight = task.parentId and "normal" or "medium",
        color = task.completed and "on_surface_variant" or "on_surface",
      }),
      ui.label({
        text = (task.due ~= "" and ("Due " .. task.due) or "No due date")
          .. "  ·  " .. (task.list or "Inbox")
          .. (task.recurrence ~= "None" and ("  ·  " .. task.recurrence) or ""),
        fontSize = 11,
        color = task.due ~= "" and task.due < today() and not task.completed and "error" or "on_surface_variant",
      }),
      (task.notes ~= "" or (task.tags and #task.tags > 0))
        and ui.label({
          text = (task.notes ~= "" and task.notes or "")
            .. ((task.notes ~= "" and task.tags and #task.tags > 0) and "  ·  " or "")
            .. tagsText(task.tags),
          fontSize = 11,
          color = "on_surface_variant",
        }) or ui.label({ text = "", fontSize = 1 }),
    }),
    ui.label({
      text = task.priority ~= "None" and task.priority or "",
      fontSize = 11,
      color = (task.priority == "Urgent" or task.priority == "High") and "error"
        or task.priority == "Medium" and "tertiary" or "on_surface_variant",
    }),
    ui.button({ glyph = "pencil", variant = "ghost", onClick = function() startEdit(task) end }),
    ui.button({ glyph = "plus", variant = "ghost", onClick = function() addSubtask(task) end }),
    ui.button({ glyph = "close", variant = "ghost", onClick = function() deleteTask(task.id) end }),
  }

  return ui.row({ align = "center", gap = 6 }, children)
end

local function editorView()
  if editor == nil then return nil end

  local editing = editor.id ~= nil
  local lists = listOptions()

  return ui.column({ gap = 9 }, {
    ui.row({ align = "center", justify = "space_between" }, {
      ui.label({ text = editing and "Edit task" or (editor.parentId and "New subtask" or "New task"),
        fontSize = 16, fontWeight = "bold", flexGrow = 1 }),
      ui.button({ glyph = "x", variant = "ghost", onClick = function() editor = nil; render() end }),
    }),
    ui.input({ key = "task-title-" .. tostring(editor.id or "new"), value = editor.title,
      placeholder = "Task title", onChange = function(value) if editor then editor.title = value end end }),
    ui.row({ gap = 8 }, {
      ui.column({ flexGrow = 1, gap = 4 }, {
        ui.label({ text = "Due date · YYYY-MM-DD", fontSize = 11, color = "on_surface_variant" }),
        ui.input({ key = "task-due-" .. tostring(editor.id or "new"), value = editor.due,
          placeholder = "2026-11-20", onChange = function(value) if editor then editor.due = value end end }),
      }),
      ui.column({ flexGrow = 1, gap = 4 }, {
        ui.label({ text = "Priority", fontSize = 11, color = "on_surface_variant" }),
        ui.select({ options = priorities, selectedIndex = selectedIndex(priorities, editor.priority),
          onChange = "onPriorityChange" }),
      }),
    }),
    ui.row({ gap = 8 }, {
      ui.column({ flexGrow = 1, gap = 4 }, {
        ui.label({ text = "List", fontSize = 11, color = "on_surface_variant" }),
        ui.select({ options = lists, selectedIndex = selectedIndex(lists, editor.list),
          onChange = "onListChange" }),
      }),
      ui.column({ flexGrow = 1, gap = 4 }, {
        ui.label({ text = "Repeat", fontSize = 11, color = "on_surface_variant" }),
        ui.select({ options = recurrences, selectedIndex = selectedIndex(recurrences, editor.recurrence),
          onChange = "onRecurrenceChange" }),
      }),
    }),
    ui.input({ key = "task-tags-" .. tostring(editor.id or "new"), value = editor.tags,
      placeholder = "Tags, comma separated", onChange = function(value) if editor then editor.tags = value end end }),
    ui.input({ key = "task-notes-" .. tostring(editor.id or "new"), value = editor.notes,
      placeholder = "Notes / description", onChange = function(value) if editor then editor.notes = value end end }),
    ui.row({ justify = "end", gap = 8 }, {
      ui.button({ text = "Cancel", variant = "ghost",
        onClick = function() editor = nil; render() end }),
      ui.button({ text = editing and "Save changes" or "Add task", variant = "primary",
        onClick = "onSaveTask" }),
    }),
  })
end


function render()
  local openCount, doneCount, overdueCount = countOpen()
  local tasks = sortedTasks()
  local viewButtons = {}

  -- Horizontal navigation buttons
  for _, name in ipairs(views) do
    local label = name
    table.insert(viewButtons, ui.button({
      text = label,
      variant = view == label and "primary" or "ghost",
      onClick = function()
        view = label
        editor = nil
        render()
      end,
    }))
  end

  local taskNodes = {}

  if #tasks == 0 then
    table.insert(taskNodes, ui.column({ align = "center", gap = 8 }, {
      ui.glyph({ name = "check-check", size = 28, color = "on_surface_variant" }),
      ui.label({
        text = "Nothing here. Enjoy the breathing room.",
        color = "on_surface_variant"
      }),
    }))
  else
    for _, task in ipairs(tasks) do
      table.insert(taskNodes, taskRow(task))

      if task.parentId == nil then
        local children = {}

        for _, child in ipairs(data.tasks) do
          if tostring(child.parentId or "") == tostring(task.id) and showSubtasks then
            table.insert(children,
              ui.row({ padding = { left = 24 } }, { taskRow(child) })
            )
          end
        end

        for _, childNode in ipairs(children) do
          table.insert(taskNodes, childNode)
        end
      end
    end
  end

  local listChoices = { "All" }
  for _, name in ipairs(data.lists) do
    table.insert(listChoices, name)
  end

  local body = {
    -- Header
    ui.row({ align = "center", gap = 8 }, {
      ui.column({ flexGrow = 1, gap = 2 }, {
        ui.label({ text = "Todo", fontSize = 21, fontWeight = "bold" }),
        ui.label({
          text = os.date("%A, %d %B") .. "  ·  " .. tostring(openCount) .. " open",
          fontSize = 11,
          color = "on_surface_variant"
        }),
      }),
      ui.button({
        glyph = "plus",
        text = "New task",
        variant = "primary",
        onClick = function() startEdit(nil) end
      }),
      ui.button({
        text = "Clear completed",
        glyph = "trash",
        variant = "ghost",
        onClick = "onClearCompleted"
      }),
      ui.button({
        glyph = "x",
        variant = "ghost",
        onClick = function() panel.close() end
      }),
    }),

    -- Statistics
    ui.row({ gap = 7 }, {
      ui.column({ flexGrow = 1, gap = 1 }, {
        ui.label({ text = tostring(openCount), fontSize = 18, fontWeight = "bold" }),
        ui.label({ text = "Open", fontSize = 10, color = "on_surface_variant" }),
      }),
      ui.column({ flexGrow = 1, gap = 1 }, {
        ui.label({
          text = tostring(doneCount),
          fontSize = 18,
          fontWeight = "bold",
          color = "primary"
        }),
        ui.label({ text = "Completed", fontSize = 10, color = "on_surface_variant" }),
      }),
      ui.column({ flexGrow = 1, gap = 1 }, {
        ui.label({
          text = tostring(overdueCount),
          fontSize = 18,
          fontWeight = "bold",
          color = overdueCount > 0 and "error" or "on_surface"
        }),
        ui.label({ text = "Overdue", fontSize = 10, color = "on_surface_variant" }),
      }),
    }),

    -- Horizontal navigation
    ui.scroll({ direction = "horizontal", gap = 4 }, {
      ui.row({ gap = 6 }, viewButtons),
    }),

    -- Search and list filter
    ui.row({ gap = 6 }, {
      ui.column({ flexGrow = 1 }, {
        ui.input({
          key = "todo-search",
          placeholder = "Search tasks, notes, tags…",
          value = searchQuery,
          onSubmit = "onSearchSubmit"
        }),
      }),
      ui.select({
        options = listChoices,
        selectedIndex = selectedIndex(listChoices, selectedList),
        onChange = "onListFilterChange"
      }),
    }),

    -- Priority and sorting
    ui.row({ align = "center", gap = 6 }, {
      ui.select({
        options = { "All", "Low", "Medium", "High", "Urgent" },
        selectedIndex = selectedIndex(
          { "All", "Low", "Medium", "High", "Urgent" },
          filterPriority
        ),
        onChange = "onPriorityFilterChange"
      }),
      ui.select({
        options = sortModes,
        selectedIndex = selectedIndex(sortModes, sortMode),
        onChange = "onSortChange"
      }),
      ui.button({
        text = showSubtasks and "Hide subtasks" or "Show subtasks",
        variant = "ghost",
        onClick = function()
          showSubtasks = not showSubtasks
          render()
        end
      }),
    }),
  }

  -- Editor or task list
  if editor ~= nil then
    table.insert(body,
      ui.scroll({ flexGrow = 1, gap = 9 }, { editorView() })
    )
  else
    table.insert(body,
      ui.scroll({ flexGrow = 1, gap = 9 }, taskNodes)
    )
  end

  if statusText ~= "" then
    table.insert(body, ui.label({
      text = statusText,
      fontSize = 10,
      color = "on_surface_variant"
    }))
  end

  panel.render(ui.column({ flexGrow = 1, gap = 12 }, body))
end

function onOpen(_context)
  load()
  render()
end

function onTitleSubmit(value) if editor then editor.title = value end end
function onDueSubmit(value) if editor then editor.due = trim(value) end end
function onTagsSubmit(value) if editor then editor.tags = value end end
function onNotesSubmit(value) if editor then editor.notes = value end end

function onPriorityChange(index)
  if editor then editor.priority = priorities[(tonumber(index) or 0) + 1] or "None"; render() end
end

function onListChange(index)
  if editor then editor.list = listOptions()[(tonumber(index) or 0) + 1] or "Inbox"; render() end
end

function onRecurrenceChange(index)
  if editor then editor.recurrence = recurrences[(tonumber(index) or 0) + 1] or "None"; render() end
end

function onSearchSubmit(value)
  searchQuery = trim(value)
  render()
end

function onListFilterChange(index)
  local options = { "All" }
  for _, name in ipairs(data.lists) do table.insert(options, name) end
  selectedList = options[(tonumber(index) or 0) + 1] or "All"
  render()
end

function onPriorityFilterChange(index)
  local options = { "All", "Low", "Medium", "High", "Urgent" }
  filterPriority = options[(tonumber(index) or 0) + 1] or "All"
  render()
end

function onSortChange(index)
  sortMode = sortModes[(tonumber(index) or 0) + 1] or "Due date"
  render()
end

function onSaveTask()
  if not editor then return end
  local e = editor

  if trim(e.title) == "" then
    statusText = "Task title cannot be empty."
    render()
    return
  end
  if not validDate(trim(e.due)) then
    statusText = "Use YYYY-MM-DD for the due date."
    render()
    return
  end

  if e.id then
    local task = findTask(e.id)
    if task then
      task.title = trim(e.title)
      task.due = trim(e.due)
      task.priority = e.priority
      task.list = e.list
      task.tags = parseTags(e.tags)
      task.recurrence = e.recurrence
      task.notes = trim(e.notes)
    end
  else
    addTask(e.title, e.due, e.priority, e.list, e.tags, e.recurrence, e.notes, e.parentId)
  end

  editor = nil
  save()
  render()
end

function onClearCompleted()
  local kept = {}
  for _, task in ipairs(data.tasks) do
    if not task.completed then table.insert(kept, task) end
  end
  data.tasks = kept
  save()
  render()
end
load()


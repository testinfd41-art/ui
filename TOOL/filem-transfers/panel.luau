local status = require("./lib/status.luau")

local MAX_CARDS = 20

local function statusColor(job)
  if job.status == "failed" then
    return "error"
  elseif job.status == "completed" then
    return "primary"
  end
  return "on_surface_variant"
end

local function statusGlyph(job)
  if job.status == "running" then
    return "sync_alt"
  elseif job.status == "queued" then
    return "schedule"
  elseif job.status == "completed" then
    return "check_circle"
  elseif job.status == "failed" then
    return "error"
  elseif job.status == "cancelled" then
    return "cancel"
  end
  return "sync_alt"
end

local function activeCard(job)
  local progress = status.formatProgress(job)
  local details = {
    ui.row({ gap = 8, align = "center" }, {
      ui.glyph({ name = statusGlyph(job), size = 16, color = "primary" }),
      ui.label({ text = job.operation .. " · " .. job.status, fontWeight = "bold", flexGrow = 1 }),
      ui.label({ text = progress .. "%", color = "primary", fontWeight = "bold" }),
    }),
    ui.label({ text = status.route(job), color = "on_surface_variant", maxLines = 1 }),
    ui.progress({
      progress = progress / 100,
      fill = "primary",
      track = "surface",
      height = 6,
    }),
    ui.row({ gap = 10, align = "center" }, {
      ui.label({
        text = job.completedFiles .. " / " .. job.totalFiles .. " files",
        color = "on_surface_variant",
        flexGrow = 1,
      }),
      ui.label({ text = status.formatSize(job), color = "on_surface_variant" }),
    }),
  }

  local meta = {}
  if job.bytesPerSecond > 0 then
    table.insert(meta, status.formatSpeed(job.bytesPerSecond))
  end
  local eta = status.eta(job)
  if eta then
    table.insert(meta, status.formatDuration(eta) .. " left")
  end
  if #meta > 0 then
    table.insert(details, ui.label({
      text = table.concat(meta, "  ·  "),
      color = "on_surface_variant",
    }))
  end

  if job.currentItem ~= "" then
    table.insert(details, ui.label({
      text = job.currentItem,
      color = "on_surface_variant",
      fontSize = 11,
      maxLines = 1,
    }))
  end

  return ui.column({
    key = job.id,
    gap = 6,
    padding = 10,
    fill = "surface",
    radius = 8,
  }, details)
end

local function finishedCard(job)
  local details = {
    ui.row({ gap = 8, align = "center" }, {
      ui.glyph({ name = statusGlyph(job), size = 16, color = statusColor(job) }),
      ui.label({ text = job.operation .. " · " .. job.status, fontWeight = "bold", flexGrow = 1 }),
    }),
    ui.label({ text = status.route(job), color = "on_surface_variant", maxLines = 1 }),
  }
  if job.error ~= "" then
    table.insert(details, ui.label({ text = job.error, color = "error", maxLines = 2 }))
  elseif job.summary ~= "" then
    table.insert(details, ui.label({ text = job.summary, color = "on_surface_variant", maxLines = 2 }))
  end
  return ui.column({
    key = job.id,
    gap = 6,
    padding = 10,
    fill = "surface",
    radius = 8,
  }, details)
end

local function sectionTitle(text, count)
  return ui.label({
    text = text .. " (" .. count .. ")",
    fontSize = 12,
    fontWeight = "bold",
    color = "on_surface_variant",
  })
end

local function overallBar(agg)
  local parts = {}
  if agg.speed > 0 then
    table.insert(parts, status.formatSpeed(agg.speed))
  end
  if agg.eta then
    table.insert(parts, status.formatDuration(agg.eta) .. " left")
  end
  local summary = #parts > 0 and table.concat(parts, "  ·  ") or "Working…"

  return ui.column({ gap = 6, padding = 10, fill = "surface", radius = 8 }, {
    ui.row({ gap = 8, align = "center" }, {
      ui.label({ text = "Overall", fontWeight = "bold", flexGrow = 1 }),
      ui.label({ text = agg.percent .. "%", color = "primary", fontWeight = "bold" }),
    }),
    ui.progress({ progress = agg.percent / 100, fill = "primary", track = "surface", height = 6 }),
    ui.label({ text = summary, color = "on_surface_variant" }),
  })
end

-- Finished jobs the user cleared (hidden until Filem reuses the id).
local dismissed = {}

local function visibleJobs()
  local jobs = {}
  for _, job in ipairs(status.readJobs()) do
    if status.isActive(job) or not dismissed[job.id] then
      table.insert(jobs, job)
    end
  end
  return jobs
end

local function render()
  local jobs = visibleJobs()
  local active = status.activeJobs(jobs)
  local finished = status.finishedJobs(jobs)

  local header = {
    ui.label({ text = "Filem transfers", fontSize = 16, fontWeight = "bold", flexGrow = 1 }),
  }
  if #finished > 0 then
    table.insert(header, ui.button({ glyph = "delete_sweep", tooltip = "Clear finished", onClick = "clearFinished" }))
  end
  table.insert(header, ui.button({ text = "Open Filem", onClick = "openFilem" }))
  table.insert(header, ui.button({ glyph = "close", tooltip = "Close", onClick = "closePanel" }))

  local content = {
    ui.row({ gap = 8, align = "center" }, header),
  }

  if #jobs == 0 then
    table.insert(content, ui.label({
      text = "No active Filem transfers.",
      color = "on_surface_variant",
      flexGrow = 1,
    }))
    panel.render(ui.column({ flexGrow = 1, gap = 12 }, content))
    return
  end

  local cards = {}
  local shown = 0

  if #active > 1 then
    table.insert(cards, overallBar(status.aggregate(active)))
  end

  if #active > 0 then
    table.insert(cards, sectionTitle("Active", #active))
    for _, job in ipairs(active) do
      if shown >= MAX_CARDS then
        break
      end
      table.insert(cards, activeCard(job))
      shown = shown + 1
    end
  end

  if #finished > 0 and shown < MAX_CARDS then
    table.insert(cards, sectionTitle("Finished", #finished))
    for _, job in ipairs(finished) do
      if shown >= MAX_CARDS then
        break
      end
      table.insert(cards, finishedCard(job))
      shown = shown + 1
    end
  end

  local hidden = #jobs - shown
  if hidden > 0 then
    table.insert(cards, ui.label({
      text = "+" .. hidden .. " more not shown",
      color = "on_surface_variant",
      fontSize = 11,
    }))
  end

  table.insert(content, ui.scroll({ flexGrow = 1, gap = 10 }, cards))
  panel.render(ui.column({ flexGrow = 1, gap = 12 }, content))
end

function onOpen()
  render()
end

function update()
  noctalia.setUpdateInterval(1000)
  render()
end

function clearFinished()
  for _, job in ipairs(status.readJobs()) do
    if not status.isActive(job) then
      dismissed[job.id] = true
    end
  end
  render()
end

function closePanel()
  panel.close()
end

function openFilem()
  local started = noctalia.runAsync({ "filem" })
  if not started then
    noctalia.notifyError("Filem", "Could not start Filem.")
  end
end

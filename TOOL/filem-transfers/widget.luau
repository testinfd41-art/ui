local status = require("./lib/status.luau")

local PANEL_ID = "testinfd41-art/filem-transfers:manager"

local function idleView()
  barWidget.render(ui.row({ gap = 5, align = "center" }, {
    ui.glyph({ name = "server", size = 16, color = "on_surface_variant" }),
  }))
  barWidget.setTooltip({ { key = "Status", value = "No active transfers" } })
end

local function render()
  barWidget.setVisible(true)

  local jobs = status.readJobs()
  local active = status.activeJobs(jobs)
  local job = active[1]

  if job == nil then
    -- Surface failures briefly so they aren't missed when nothing is running.
    local failed = 0
    for _, j in ipairs(jobs) do
      if j.status == "failed" then
        failed = failed + 1
      end
    end
    if failed > 0 then
      barWidget.render(ui.row({ gap = 5, align = "center" }, {
        ui.glyph({ name = "error", size = 14, color = "error" }),
        ui.label({ text = failed .. " failed", fontSize = 12, fontWeight = "medium", color = "error" }),
      }))
      barWidget.setTooltip({ { key = "Status", value = failed .. " transfer(s) failed" } })
      return
    end
    idleView()
    return
  end

  local agg = status.aggregate(active)
  local label
  if #active > 1 then
    label = #active .. " transfers · " .. agg.percent .. "%"
  elseif job.status == "queued" then
    label = job.operation .. " queued"
  else
    label = job.operation .. " " .. status.formatProgress(job) .. "%"
  end

  barWidget.render(ui.row({ gap = 5, align = "center" }, {
    ui.glyph({ name = "server", size = 16, color = "primary" }),
  }))

  local tooltip = {}
  if #active > 1 then
    table.insert(tooltip, { key = "Active", value = tostring(#active) .. " transfers" })
    table.insert(tooltip, { key = "Overall", value = agg.percent .. "%" })
    if agg.sizeKnown then
      table.insert(tooltip, {
        key = "Size",
        value = status.formatBytes(agg.bytesCompleted) .. " / " .. status.formatBytes(agg.totalBytes),
      })
    end
    if agg.speed > 0 then
      table.insert(tooltip, { key = "Speed", value = status.formatSpeed(agg.speed) })
    end
    if agg.eta then
      table.insert(tooltip, { key = "ETA", value = status.formatDuration(agg.eta) })
    end
  else
    table.insert(tooltip, {
      key = job.operation,
      value = job.status == "running" and (status.formatProgress(job) .. "%") or "Queued",
    })
    table.insert(tooltip, { key = "From", value = status.basename(job.currentItem ~= "" and job.currentItem or job.source) })
    table.insert(tooltip, { key = "To", value = status.basename(job.destination) })
    if job.sizeKnown then
      table.insert(tooltip, { key = "Size", value = status.formatSize(job) })
    end
    if job.bytesPerSecond > 0 then
      table.insert(tooltip, { key = "Speed", value = status.formatSpeed(job.bytesPerSecond) })
    end
    local eta = status.eta(job)
    if eta then
      table.insert(tooltip, { key = "ETA", value = status.formatDuration(eta) })
    end
  end
  barWidget.setTooltip(tooltip)
end

function update()
  noctalia.setUpdateInterval(1000)
  render()
end

function onClick()
  noctalia.togglePanel(PANEL_ID)
end

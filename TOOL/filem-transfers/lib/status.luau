local M = {}

local MAX_STATUS_AGE_MS = 5000
local MAX_SNAPSHOT_FILES = 16
local MAX_JOBS = 200

local STATUS_ORDER = {
  running = 1,
  queued = 2,
  failed = 3,
  cancelled = 4,
  completed = 5,
}

local function str(value)
  if type(value) == "string" then
    return value
  end
  return ""
end

local function num(value)
  return tonumber(value) or 0
end

local function clamp(value, low, high)
  if value < low then
    return low
  elseif value > high then
    return high
  end
  return value
end

local function statusDirectory()
  local cacheHome = noctalia.getenv("XDG_CACHE_HOME")
  if cacheHome == nil or cacheHome == "" or cacheHome:sub(1, 1) ~= "/" then
    local home = noctalia.getenv("HOME") or ""
    cacheHome = home .. "/.cache"
  end
  return cacheHome .. "/filem/noctalia"
end

local function isFresh(snapshot, now)
  local updatedAt = tonumber(snapshot.updatedAtMs)
  return updatedAt ~= nil
    and updatedAt <= now + MAX_STATUS_AGE_MS
    and now - updatedAt <= MAX_STATUS_AGE_MS
end

-- Fill in safe defaults so the UI never concatenates or renders nil.
local function normalize(job, index, snapshotTime)
  local id = str(job.id)
  if id == "" then
    id = "job-" .. tostring(index)
  end
  return {
    id = id,
    operation = str(job.operation) ~= "" and job.operation or "Transfer",
    status = str(job.status) ~= "" and job.status or "queued",
    source = str(job.source),
    destination = str(job.destination),
    currentItem = str(job.currentItem),
    error = str(job.error),
    summary = str(job.summary),
    progress = clamp(num(job.progress), 0, 1),
    completedFiles = math.floor(num(job.completedFiles)),
    totalFiles = math.floor(num(job.totalFiles)),
    bytesCompleted = num(job.bytesCompleted),
    totalBytes = num(job.totalBytes),
    bytesPerSecond = num(job.bytesPerSecond),
    sizeKnown = job.sizeKnown == true,
    startedAtMs = num(job.startedAtMs),
    snapshotMs = snapshotTime,
  }
end

function M.readJobs()
  local directory = statusDirectory()
  local files = noctalia.listDir(directory)
  if type(files) ~= "table" then
    return {}
  end

  local now = noctalia.nowMs()
  local byId = {}
  local jobs = {}
  local filesRead = 0

  for _, name in ipairs(files) do
    if filesRead >= MAX_SNAPSHOT_FILES then
      break
    end
    if type(name) == "string" and name:match("^transfers%-%d+%.json$") then
      filesRead = filesRead + 1
      local contents = noctalia.readFile(directory .. "/" .. name)
      if contents ~= nil then
        local ok, snapshot = pcall(noctalia.json.decode, contents)
        if ok
          and type(snapshot) == "table"
          and snapshot.schema == 1
          and type(snapshot.jobs) == "table"
          and isFresh(snapshot, now)
        then
          local snapshotTime = num(snapshot.updatedAtMs)
          for index, raw in ipairs(snapshot.jobs) do
            if type(raw) == "table" then
              local job = normalize(raw, index, snapshotTime)
              -- Same job id in two snapshots: keep the newest one.
              local existing = byId[job.id]
              if existing == nil or job.snapshotMs >= existing.snapshotMs then
                byId[job.id] = job
              end
            end
          end
        end
      end
    end
  end

  for _, job in pairs(byId) do
    table.insert(jobs, job)
    if #jobs >= MAX_JOBS then
      break
    end
  end

  table.sort(jobs, function(left, right)
    local leftOrder = STATUS_ORDER[left.status] or 6
    local rightOrder = STATUS_ORDER[right.status] or 6
    if leftOrder ~= rightOrder then
      return leftOrder < rightOrder
    end
    if left.startedAtMs ~= right.startedAtMs then
      return left.startedAtMs > right.startedAtMs
    end
    return left.id < right.id
  end)

  return jobs
end

function M.isActive(job)
  return job.status == "running" or job.status == "queued"
end

function M.activeJobs(jobs)
  local active = {}
  for _, job in ipairs(jobs) do
    if M.isActive(job) then
      table.insert(active, job)
    end
  end
  return active
end

function M.finishedJobs(jobs)
  local finished = {}
  for _, job in ipairs(jobs) do
    if not M.isActive(job) then
      table.insert(finished, job)
    end
  end
  return finished
end

function M.basename(path)
  if type(path) ~= "string" or path == "" then
    return ""
  end
  local trimmed = path:gsub("/+$", "")
  return trimmed:match("([^/]+)$") or trimmed
end

-- "source → destination" with graceful fallbacks.
function M.route(job)
  local source = M.basename(job.currentItem ~= "" and job.currentItem or job.source)
  local destination = M.basename(job.destination)
  if source ~= "" and destination ~= "" then
    return source .. " → " .. destination
  end
  if source ~= "" then
    return source
  end
  if destination ~= "" then
    return destination
  end
  return job.summary
end

function M.formatBytes(bytes)
  local value = tonumber(bytes) or 0
  if value >= 1024 * 1024 * 1024 then
    return string.format("%.1f GB", value / (1024 * 1024 * 1024))
  elseif value >= 1024 * 1024 then
    return string.format("%.1f MB", value / (1024 * 1024))
  elseif value >= 1024 then
    return string.format("%d KB", math.floor(value / 1024))
  end
  return string.format("%d B", math.floor(value))
end

function M.formatProgress(job)
  return math.floor(clamp(tonumber(job.progress) or 0, 0, 1) * 100)
end

function M.formatSize(job)
  if job.sizeKnown ~= true then
    return "Calculating size"
  end
  return M.formatBytes(job.bytesCompleted)
    .. " / "
    .. M.formatBytes(job.totalBytes)
end

function M.formatSpeed(bytesPerSecond)
  local value = tonumber(bytesPerSecond) or 0
  if value >= 1024 * 1024 then
    return string.format("%.1f MB/s", value / (1024 * 1024))
  elseif value >= 1024 then
    return string.format("%d KB/s", math.floor(value / 1024))
  end
  return string.format("%d B/s", math.floor(value))
end

function M.formatDuration(seconds)
  local total = math.floor(tonumber(seconds) or 0)
  if total < 0 then
    total = 0
  end
  if total >= 3600 then
    return string.format("%dh %02dm", math.floor(total / 3600), math.floor((total % 3600) / 60))
  elseif total >= 60 then
    return string.format("%dm %02ds", math.floor(total / 60), total % 60)
  end
  return string.format("%ds", total)
end

-- Seconds remaining for one job, or nil when it can't be estimated.
function M.eta(job)
  if job.status ~= "running" or job.sizeKnown ~= true then
    return nil
  end
  local speed = tonumber(job.bytesPerSecond) or 0
  local remaining = (tonumber(job.totalBytes) or 0) - (tonumber(job.bytesCompleted) or 0)
  if speed <= 0 or remaining <= 0 then
    return nil
  end
  return remaining / speed
end

-- Combined stats across all active jobs.
function M.aggregate(active)
  local result = {
    count = #active,
    percent = 0,
    speed = 0,
    eta = nil,
    sizeKnown = false,
    bytesCompleted = 0,
    totalBytes = 0,
  }
  if #active == 0 then
    return result
  end

  local allKnown = true
  local progressSum = 0
  for _, job in ipairs(active) do
    result.speed = result.speed + (job.bytesPerSecond or 0)
    progressSum = progressSum + (job.progress or 0)
    if job.sizeKnown == true and job.totalBytes > 0 then
      result.bytesCompleted = result.bytesCompleted + job.bytesCompleted
      result.totalBytes = result.totalBytes + job.totalBytes
    else
      allKnown = false
    end
  end

  if allKnown and result.totalBytes > 0 then
    result.sizeKnown = true
    result.percent = math.floor(clamp(result.bytesCompleted / result.totalBytes, 0, 1) * 100)
    local remaining = result.totalBytes - result.bytesCompleted
    if result.speed > 0 and remaining > 0 then
      result.eta = remaining / result.speed
    end
  else
    result.percent = math.floor(clamp(progressSum / #active, 0, 1) * 100)
  end
  return result
end

return M

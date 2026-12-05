-- Shelf panel for Noctalia v5.5.
-- Stores only paths and basic metadata in Noctalia's private plugin data folder.

local items = {}
local pathInput = ""
local inputRevision = 0
local dataPath = nil
local loaded = false

local function notify(message)
    noctalia.notify("Shelf", message)
end

local function saveItems()
    if not dataPath then
        return false
    end

    local ok, err = noctalia.writeFile(dataPath, noctalia.json.encode({ items = items }))
    if not ok then
        noctalia.log("Shelf: could not save data: " .. tostring(err))
        notify("Could not save the shelf.")
        return false
    end

    return true
end

local function loadItems()
    local dir, err = noctalia.pluginDataDir()
    if not dir then
        noctalia.log("Shelf: could not access plugin data directory: " .. tostring(err))
        items = {}
        return
    end

    dataPath = dir .. "/shelf.json"
    local raw = noctalia.readFile(dataPath)

    if raw and raw ~= "" then
        local ok, decoded = pcall(function()
            return noctalia.json.decode(raw)
        end)

        if ok and type(decoded) == "table" and type(decoded.items) == "table" then
            items = decoded.items
        else
            noctalia.log("Shelf: saved data was invalid; starting with an empty list.")
            items = {}
        end
    else
        items = {}
    end
end

local function baseName(path)
    local clean = string.gsub(path, "/+$", "")
    return string.match(clean, "([^/]+)$") or clean
end

local function openPath(path)
    if not noctalia.fileExists(path) then
        notify("This item no longer exists.")
        return
    end

    if not noctalia.commandExists("xdg-open") then
        notify("xdg-open is not available.")
        return
    end

    local started = noctalia.runAsync({ "xdg-open", path })
    if not started then
        notify("Could not open this item.")
    end
end

local function removeItem(index)
    if index < 1 or index > #items then
        return
    end

    table.remove(items, index)
    saveItems()
    renderPanel()
end

local function addPath(path)
    path = tostring(path or "")
    path = string.gsub(path, "^%s+", "")
    path = string.gsub(path, "%s+$", "")

    if path == "" then
        notify("Enter a file or folder path first.")
        return
    end

    path = noctalia.expandPath(path)

    if not noctalia.fileExists(path) then
        notify("That path does not exist.")
        return
    end

    for _, item in ipairs(items) do
        if item.path == path then
            notify("That item is already on the shelf.")
            return
        end
    end

    local info = noctalia.fileInfo(path)
    table.insert(items, {
        path = path,
        name = baseName(path),
        isDir = info ~= nil and info.isDir == true
    })

    pathInput = ""
    inputRevision = inputRevision + 1
    saveItems()
    renderPanel()
end

function onPathChanged(value)
    pathInput = value
end

function onAddPath()
    addPath(pathInput)
end

function onClearShelf()
    items = {}
    saveItems()
    renderPanel()
end

function renderPanel()
    local content = {}

    table.insert(content, ui.row({ gap = 8, align = "center" }, {
        ui.column({ flexGrow = 1, gap = 2 }, {
            ui.label({ text = "Shelf", fontSize = 20, fontWeight = "bold" }),
            ui.label({
                text = tostring(#items) .. (#items == 1 and " item" or " items"),
                color = "secondary",
                fontSize = 12
            })
        }),
        ui.button({ text = "Clear", variant = "ghost", enabled = #items > 0, onClick = "onClearShelf" }),
        ui.button({ glyph = "x", variant = "ghost", tooltip = "Close", onClick = "onCloseShelf" })
    }))

    table.insert(content, ui.separator({ thickness = 1, color = "outline_variant" }))

    table.insert(content, ui.label({
        text = "Add a local file or folder using its full path.",
        color = "secondary",
        fontSize = 12
    }))

    table.insert(content, ui.row({ gap = 8, align = "center" }, {
        ui.input({
            key = "shelf-path-" .. tostring(inputRevision),
            value = pathInput,
            placeholder = "/home/chris/Downloads/file.pdf",
            flexGrow = 1,
            onChange = "onPathChanged",
            onSubmit = "onAddPath"
        }),
        ui.button({ text = "Add", variant = "primary", onClick = "onAddPath" })
    }))

    table.insert(content, ui.separator({ thickness = 1, color = "outline_variant" }))

    local rows = {}

    if #items == 0 then
        table.insert(rows, ui.column({ gap = 8, padding = 18, align = "center" }, {
            ui.glyph({ name = "layers", size = 30, color = "secondary" }),
            ui.label({ text = "Your shelf is empty", fontSize = 15, fontWeight = "medium" }),
            ui.label({
                text = "Add a path above. Shelf stores references only; your original files stay where they are.",
                color = "secondary",
                fontSize = 12
            })
        }))
    else
        for index, item in ipairs(items) do
            local itemPath = tostring(item.path or "")
            local itemName = tostring(item.name or baseName(itemPath))
            local kind = item.isDir and "folder" or "file"

            table.insert(rows, ui.row({
                key = "shelf-item-" .. tostring(index),
                gap = 8,
                align = "center",
                padding = 8,
                radius = 10,
                fill = "surface_container"
            }, {
                ui.glyph({
                    name = item.isDir and "folder" or "file",
                    size = 20,
                    color = "primary"
                }),
                ui.column({ flexGrow = 1, gap = 2 }, {
                    ui.label({ text = itemName, fontSize = 13, fontWeight = "medium" }),
                    ui.label({ text = itemPath, fontSize = 10, color = "secondary" })
                }),
                ui.button({
                    glyph = "external-link",
                    variant = "ghost",
                    tooltip = "Open",
                    onClick = function()
                        openPath(itemPath)
                    end
                }),
                ui.button({
                    glyph = "x",
                    variant = "ghost",
                    tooltip = "Remove from Shelf",
                    onClick = function()
                        removeItem(index)
                    end
                })
            }))
        end
    end

    table.insert(content, ui.scroll({
        flexGrow = 1,
        gap = 8
    }, rows))

    panel.render(ui.column({
        gap = 12,
        padding = 16,
        fill = "surface"
    }, content))
end

function onOpen()
    if not loaded then
        loadItems()
        loaded = true
    end
    renderPanel()
end

function onCloseShelf()
    panel.close()
end

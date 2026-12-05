-- Shelf bar widget for Noctalia v5.5.
-- The widget only reads the local Shelf index. It never accesses the network.

local function itemCount()
    local dir = noctalia.pluginDataDir()
    if not dir then
        return 0
    end

    local raw = noctalia.readFile(dir .. "/shelf.json")
    if not raw or raw == "" then
        return 0
    end

    local ok, decoded = pcall(function()
        return noctalia.json.decode(raw)
    end)

    if not ok or type(decoded) ~= "table" or type(decoded.items) ~= "table" then
        return 0
    end

    return #decoded.items
end

function update()
    noctalia.setUpdateInterval(5000)

    local count = itemCount()
    barWidget.setGlyph("layers")
    barWidget.setText(count > 0 and tostring(count) or "")
end

function onClick()
    noctalia.togglePanel("chris/shelf:panel")
end

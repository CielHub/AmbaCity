-- GrowCity Probe v10 -- buru PENULIS input gerak:
-- 1) Scan konstanta semua fungsi game: siapa yang menyentuh field
--    "movingX" / "jumpEvent" / "worldMoveVector" / "isJumping"
--    (akses field di Luau selalu meninggalkan nama field sebagai konstanta)
-- 2) Bedah tabel state klien GameClient (dari upvalue tryUse): semua kunci
--    + sub-tabel yang berbau input/gerak + field yang memegang aktor
-- 3) Upvalue + konstanta onItemSelected (buat jalur seleksi item)
-- Jalanin SAAT di dalam world. Hasil: panel + otomatis disalin ke clipboard.

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")

local lines = {}
local function add(s) table.insert(lines, tostring(s)) end
add("== GROWCITY PROBE v10 ==")

local function keyDump(t, cap)
    if type(t) ~= "table" then return "(" .. type(t) .. ")" end
    local ks = {}
    for k in pairs(t) do table.insert(ks, k) end
    table.sort(ks, function(a, b) return tostring(a) < tostring(b) end)
    local parts = {}
    for i, k in ipairs(ks) do
        if i > (cap or 30) then table.insert(parts, "...(" .. #ks .. ")") break end
        local v = rawget(t, k)
        local tv = type(v)
        if tv == "table" then
            local n = 0
            for _ in pairs(v) do n = n + 1 end
            table.insert(parts, tostring(k) .. "=tbl(" .. n .. ")")
        elseif tv == "number" or tv == "string" or tv == "boolean" then
            local s = tostring(v)
            if #s > 14 then s = s:sub(1, 14) .. "~" end
            table.insert(parts, tostring(k) .. "=" .. s)
        else
            table.insert(parts, tostring(k) .. "=" .. tv)
        end
    end
    return table.concat(parts, ", ")
end

local function fnName(fn)
    local ok, info = pcall(debug.info, fn, "n")
    return (ok and info ~= "" and info) or "?"
end

local WATCH = { movingX = true, jumpEvent = true, worldMoveVector = true, isJumping = true }
local INTEREST = { jump = true, left = true, right = true, down = true, move = true,
    dir = true, input = true, key = true, press = true, axis = true, stick = true, touch = true }

if not getgc then
    add("getgc: TIDAK ADA")
else
    local okG, all = pcall(getgc, true)
    if not okG or type(all) ~= "table" then all = {} end
    add("getgc: " .. #all .. " objek")

    local tryUse, onItemSelected
    local hits = {}
    for _, v in ipairs(all) do
        if type(v) == "function" then
            local skip = false
            if isexecutorclosure then
                local okE, isE = pcall(isexecutorclosure, v)
                if okE and isE then skip = true end
            end
            if not skip then
                local nm = fnName(v)
                if nm == "tryUse" and not tryUse then tryUse = v end
                if nm == "onItemSelected" and not onItemSelected then onItemSelected = v end
                if getconstants then
                    local okC, cs = pcall(getconstants, v)
                    if okC and type(cs) == "table" then
                        local found = {}
                        for _, c in ipairs(cs) do
                            if type(c) == "string" and WATCH[c] then found[c] = true end
                        end
                        local nf = 0
                        for _ in pairs(found) do nf = nf + 1 end
                        if nf > 0 and #hits < 14 then
                            local tags, extra = {}, {}
                            for f in pairs(found) do table.insert(tags, f) end
                            for _, c in ipairs(cs) do
                                if type(c) == "string" and INTEREST[c:lower()] then
                                    table.insert(extra, c)
                                end
                            end
                            table.insert(hits, "FN " .. nm .. " [" .. table.concat(tags, "+") .. "]"
                                .. (#extra > 0 and (" extra: " .. table.concat(extra, ",")) or ""))
                        end
                    end
                end
            end
        end
    end
    add("-- fungsi penyentuh field input --")
    if #hits == 0 then add("(tidak ada)") end
    for _, h in ipairs(hits) do add(h) end

    -- bedah state klien dari upvalue tryUse
    if tryUse and getupvalues then
        local okU, ups = pcall(getupvalues, tryUse)
        if okU and type(ups) == "table" then
            for name, u in pairs(ups) do
                if type(u) == "table" and rawget(u, "MobileUI") ~= nil then
                    add("STATE KLIEN (up " .. tostring(name) .. "): " .. keyDump(u, 90))
                    for k, sub in pairs(u) do
                        if type(sub) == "table" then
                            if rawget(sub, "userId") == LocalPlayer.UserId then
                                add("  field " .. tostring(k) .. " = AKTOR")
                            else
                                local lk = tostring(k):lower()
                                if lk:find("input") or lk:find("move") or lk:find("key")
                                    or lk:find("touch") or lk:find("ctrl") or lk:find("joy") then
                                    add("  sub " .. tostring(k) .. ": " .. keyDump(sub, 24))
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    -- onItemSelected
    if onItemSelected then
        add("onItemSelected ketemu")
        if getupvalues then
            local okU, ups = pcall(getupvalues, onItemSelected)
            if okU and type(ups) == "table" then
                for name, u in pairs(ups) do
                    local tu = type(u)
                    if tu == "table" then
                        add("  up " .. tostring(name) .. "=tbl{" .. keyDump(u, 10) .. "}")
                    elseif tu == "function" then
                        add("  up " .. tostring(name) .. "=fn(" .. fnName(u) .. ")")
                    else
                        add("  up " .. tostring(name) .. "=" .. tu .. " " .. tostring(u))
                    end
                end
            end
        end
        if getconstants then
            local okC, cs = pcall(getconstants, onItemSelected)
            if okC and type(cs) == "table" then
                local strs = {}
                for _, c in ipairs(cs) do
                    if type(c) == "string" and #c <= 32 then table.insert(strs, c) end
                end
                if #strs > 0 then add("  konstanta: " .. table.concat(strs, " | ")) end
            end
        end
    else
        add("onItemSelected: tidak ketemu by name")
    end
end

-- ---------- keluaran ----------
for _, s in ipairs(lines) do print(s) end
pcall(function()
    local f = setclipboard or toclipboard
    if type(f) == "function" then f(table.concat(lines, "\n")) end
end)
if PlayerGui then
    pcall(function()
        local old = PlayerGui:FindFirstChild("GrowCityProbe")
        if old then old:Destroy() end
        local gui = Instance.new("ScreenGui")
        gui.Name = "GrowCityProbe"
        gui.ResetOnSpawn = false
        local frame = Instance.new("ScrollingFrame")
        frame.Size = UDim2.new(0, 580, 0, 420)
        frame.Position = UDim2.new(0, 10, 0, 40)
        frame.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
        frame.BackgroundTransparency = 0.12
        frame.BorderSizePixel = 0
        frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
        frame.CanvasSize = UDim2.new(0, 0, 0, 0)
        frame.ScrollBarThickness = 6
        frame.Parent = gui
        local layout = Instance.new("UIListLayout")
        layout.SortOrder = Enum.SortOrder.LayoutOrder
        layout.Parent = frame
        for i, s in ipairs(lines) do
            local lb = Instance.new("TextLabel")
            lb.Size = UDim2.new(1, -8, 0, 15)
            lb.BackgroundTransparency = 1
            lb.TextColor3 = Color3.fromRGB(220, 255, 220)
            lb.Font = Enum.Font.Code
            lb.TextSize = 13
            lb.TextXAlignment = Enum.TextXAlignment.Left
            lb.Text = s
            lb.LayoutOrder = i
            lb.Parent = frame
        end
        gui.Parent = PlayerGui
    end)
end

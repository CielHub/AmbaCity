-- GrowCity Probe v4 -- berburu struktur internal GrowCity yang setara dengan
-- yang dicari findRefs AmbaHub (World / Inventory / State / Menu):
-- scan getgc untuk kandidat world & inventory & state-holder, dump kunci
-- modul-modul penting, isi folder Remotes, dan isi workspace.World.
-- Jalanin SAAT di dalam world. Hasil: panel + otomatis disalin ke clipboard.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
local Shared = ReplicatedStorage:FindFirstChild("Shared")

local lines = {}
local function add(s) table.insert(lines, tostring(s)) end
add("== GROWCITY PROBE v4 ==")

local function keyDump(t, cap)
    if type(t) ~= "table" then return "(" .. type(t) .. ")" end
    local ks = {}
    for k in pairs(t) do table.insert(ks, k) end
    table.sort(ks, function(a, b) return tostring(a) < tostring(b) end)
    local parts = {}
    for i, k in ipairs(ks) do
        if i > (cap or 36) then table.insert(parts, "...") break end
        local v = rawget(t, k)
        local tv = type(v)
        if tv == "table" then
            local n = 0
            for _ in pairs(v) do n = n + 1 end
            table.insert(parts, tostring(k) .. "=tbl(" .. n .. ")")
        elseif tv == "number" or tv == "string" or tv == "boolean" then
            local s = tostring(v)
            if #s > 18 then s = s:sub(1, 18) .. "~" end
            table.insert(parts, tostring(k) .. "=" .. s)
        else
            table.insert(parts, tostring(k) .. "=" .. tv)
        end
    end
    return table.concat(parts, ", ")
end

local function reqShared(name)
    local m = Shared and Shared:FindFirstChild(name)
    if not m then return nil, "tidak ada" end
    local ok, r = pcall(require, m)
    if ok then return r, "OK" end
    return nil, "require gagal: " .. tostring(r):sub(1, 60)
end

-- ---------- modul-modul penting ----------
local function dumpModule(label, t, deep)
    if type(t) ~= "table" then
        add(label .. ": bukan table (" .. type(t) .. ")")
        return
    end
    add(label .. ": " .. keyDump(t, 40))
    if deep then
        local n = 0
        for k, v in pairs(t) do
            if type(v) == "table" and n < 6 then
                n = n + 1
                add("  " .. label .. "." .. tostring(k) .. ": " .. keyDump(v, 24))
            end
        end
    end
end

local invMod = reqShared("Inventory")
dumpModule("MOD Inventory", invMod, true)
local wmMod = reqShared("WorldMenu")
if wmMod then
    dumpModule("MOD WorldMenu", wmMod, true)
else
    -- WorldMenu mungkin bersarang; cari di loaded modules
    add("MOD WorldMenu: tidak ada di Shared langsung")
end
for _, nm in ipairs({ "WorldGen", "WorldCodec", "TileRenderer", "TreeRenderer", "Splice", "Collision" }) do
    local m = reqShared(nm)
    if m then dumpModule("MOD " .. nm, m, false) end
end

-- modul yang cuma ada di daftar loaded (bukan di Shared)
do
    local wanted = { HarvestYields = true, PlayerPhysics = true, PlayerMotion = true, PlayerRenderer = true, WorldMenu = true }
    local okGLM, mods = pcall(getloadedmodules)
    if okGLM and type(mods) == "table" then
        for _, m in ipairs(mods) do
            if wanted[m.Name] then
                local ok, r = pcall(require, m)
                if ok and type(r) == "table" then
                    dumpModule("LOADED " .. m.Name, r, m.Name == "WorldMenu")
                    wanted[m.Name] = nil
                end
            end
        end
    end
end

-- ---------- folder Remotes & workspace.World ----------
do
    local rem = ReplicatedStorage:FindFirstChild("Remotes") or ReplicatedStorage:FindFirstChild("WorldRemotes")
    if rem then
        local parts = {}
        for _, c in ipairs(rem:GetChildren()) do
            table.insert(parts, c.Name .. "(" .. c.ClassName .. ")")
        end
        add("Remotes (" .. #parts .. "): " .. table.concat(parts, ", "))
    else
        add("Remotes: TIDAK ADA")
    end
    local wf = workspace:FindFirstChild("World")
    if wf then
        local parts = {}
        for i, c in ipairs(wf:GetChildren()) do
            if i > 30 then table.insert(parts, "...") break end
            table.insert(parts, c.Name .. "(" .. c.ClassName .. ")")
        end
        add("workspace.World (" .. #wf:GetChildren() .. " anak): " .. table.concat(parts, ", "))
    else
        add("workspace.World: TIDAK ADA")
    end
end

-- ---------- scan getgc ----------
if not getgc then
    add("getgc: TIDAK ADA di executor ini (findRefs tidak bisa jalan)")
else
    local okG, all = pcall(getgc, true)
    if not okG or type(all) ~= "table" then
        add("getgc: error / hasil bukan table")
        all = {}
    end
    add("getgc: " .. #all .. " objek")
    local worldCands, invInst, stateCands = {}, {}, {}
    local tileKeys = { fg = true, bg = true, tiles = true, tile = true, grid = true, cells = true, map = true, layout = true }
    for _, v in ipairs(all) do
        if type(v) == "table" then
            -- kandidat world
            local score = 0
            for k in pairs(tileKeys) do
                if type(rawget(v, k)) == "table" then score = score + 2 end
            end
            if type(rawget(v, "w")) == "number" and type(rawget(v, "h")) == "number" then score = score + 2 end
            if type(rawget(v, "width")) == "number" and type(rawget(v, "height")) == "number" then score = score + 2 end
            if rawget(v, "spawn") ~= nil then score = score + 2 end
            if type(rawget(v, "name")) == "string" then score = score + 1 end
            if score >= 4 then table.insert(worldCands, { t = v, s = score }) end
            -- instans inventory (metatable == modul Inventory)
            if invMod and getmetatable(v) == invMod then
                table.insert(invInst, v)
            end
            -- kandidat state-holder: fungsi state() -> {x, y, ...}
            local st = rawget(v, "state")
            if type(st) == "function" and #stateCands < 5 then
                local okS, s = pcall(st)
                if okS and type(s) == "table" and type(s.x) == "number" and type(s.y) == "number" then
                    table.insert(stateCands, { holder = v, state = s })
                end
            end
        end
    end
    table.sort(worldCands, function(a, b) return a.s > b.s end)
    add("kandidat WORLD: " .. #worldCands)
    for i, c in ipairs(worldCands) do
        if i > 8 then break end
        add("  W" .. i .. " (skor " .. c.s .. "): " .. keyDump(c.t, 36))
    end
    add("instans INVENTORY: " .. #invInst)
    for i, v in ipairs(invInst) do
        if i > 3 then break end
        add("  INV" .. i .. ": " .. keyDump(v, 36))
    end
    add("kandidat STATE-HOLDER: " .. #stateCands)
    for i, c in ipairs(stateCands) do
        add("  S" .. i .. " holder: " .. keyDump(c.holder, 24))
        add("  S" .. i .. " state : " .. keyDump(c.state, 30))
    end
end

-- ---------- keluaran: print + clipboard + panel ----------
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

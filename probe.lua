-- GrowCity Probe v5 -- tiga pertanyaan sisa:
-- A) format sel fg/bg di world (angka id item, atau table?)
-- B) objek pemain lokal (yang punya x, y, vx, vy) ada di mana?
-- C) upvalue fungsi gerak (PlayerMotion.step dkk): state pemain jadi upvalue?
-- D) instans Inventory: isi counts/order + sifat 'changed'
-- Jalanin SAAT di dalam world. Hasil: panel + otomatis disalin ke clipboard.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
local Shared = ReplicatedStorage:FindFirstChild("Shared")

local lines = {}
local function add(s) table.insert(lines, tostring(s)) end
add("== GROWCITY PROBE v5 ==")

local function keyDump(t, cap)
    if type(t) ~= "table" then return "(" .. type(t) .. ")" end
    local ks = {}
    for k in pairs(t) do table.insert(ks, k) end
    table.sort(ks, function(a, b) return tostring(a) < tostring(b) end)
    local parts = {}
    for i, k in ipairs(ks) do
        if i > (cap or 30) then table.insert(parts, "...") break end
        local v = rawget(t, k)
        local tv = type(v)
        if tv == "table" then
            local n = 0
            for _ in pairs(v) do n = n + 1 end
            table.insert(parts, tostring(k) .. "=tbl(" .. n .. ")")
        elseif tv == "number" or tv == "string" or tv == "boolean" then
            local s = tostring(v)
            if #s > 16 then s = s:sub(1, 16) .. "~" end
            table.insert(parts, tostring(k) .. "=" .. s)
        else
            table.insert(parts, tostring(k) .. "=" .. tv)
        end
    end
    return table.concat(parts, ", ")
end

local function cellText(c)
    local t = type(c)
    if t == "number" or t == "string" or t == "boolean" then return tostring(c) end
    if t == "table" then return "tbl{" .. keyDump(c, 6) .. "}" end
    return t
end

if not getgc then
    add("getgc: TIDAK ADA")
else
    local okG, all = pcall(getgc, true)
    if not okG or type(all) ~= "table" then all = {} end
    add("getgc: " .. #all .. " objek")

    -- A) world + format sel
    local world
    for _, v in ipairs(all) do
        if type(v) == "table"
            and type(rawget(v, "fg")) == "table" and type(rawget(v, "bg")) == "table"
            and type(rawget(v, "w")) == "number" and type(rawget(v, "h")) == "number"
            and rawget(v, "spawn") ~= nil and type(rawget(v, "name")) == "string" then
            world = v
            break
        end
    end
    if world then
        add("WORLD ketemu: name=" .. tostring(world.name) .. " w=" .. world.w .. " h=" .. world.h)
        for _, y in ipairs({ 0, 30, 35, 36, 45, 59 }) do
            local row = world.fg[y]
            if type(row) == "table" then
                local cells = {}
                for x = 30, 34 do table.insert(cells, cellText(row[x])) end
                add("  fg[" .. y .. "][30..34]: " .. table.concat(cells, " | "))
            else
                add("  fg[" .. y .. "]: " .. type(row))
            end
        end
        local brow = world.bg[36]
        if type(brow) == "table" then
            local cells = {}
            for x = 30, 34 do table.insert(cells, cellText(brow[x])) end
            add("  bg[36][30..34]: " .. table.concat(cells, " | "))
        end
        add("  tileMeta: " .. keyDump(world.tileMeta, 10))
        add("  lock: " .. keyDump(world.lock, 12))
    else
        add("WORLD: tidak ketemu di getgc")
    end

    -- B) objek pemain: x, y, vx, vy numerik
    local found = 0
    for _, v in ipairs(all) do
        if type(v) == "table"
            and type(rawget(v, "x")) == "number" and type(rawget(v, "y")) == "number"
            and type(rawget(v, "vx")) == "number" and type(rawget(v, "vy")) == "number" then
            found = found + 1
            if found <= 5 then
                add("PEMAIN? " .. found .. ": " .. keyDump(v, 30))
            end
        end
    end
    add("objek x/y/vx/vy: " .. found)

    -- D) instans inventory
    local invMod
    do
        local m = Shared and Shared:FindFirstChild("Inventory")
        if m then local ok, r = pcall(require, m) if ok then invMod = r end end
    end
    if invMod then
        for _, v in ipairs(all) do
            if type(v) == "table" and getmetatable(v) == invMod then
                add("INV counts: " .. keyDump(v.counts, 20))
                add("INV order : " .. keyDump(v.order, 20))
                local ch = rawget(v, "changed")
                add("INV changed: typeof=" .. typeof(ch))
                if ch ~= nil then
                    local okC, conn = pcall(function() return ch.Connect end)
                    add("INV changed.Connect bisa diambil: " .. tostring(okC and conn ~= nil))
                end
                break
            end
        end
    end
end

-- C) upvalue fungsi gerak & render
local function dumpUps(label, fn)
    if type(fn) ~= "function" then
        add(label .. ": bukan function")
        return
    end
    local ups
    local okU, res = pcall(function()
        if getupvalues then return getupvalues(fn) end
        if debug and debug.getupvalues then return debug.getupvalues(fn) end
        return nil
    end)
    if okU then ups = res end
    if type(ups) ~= "table" then
        add(label .. ": upvalue tidak bisa dibaca")
        return
    end
    local parts = {}
    for name, v in pairs(ups) do
        local tv = type(v)
        if tv == "table" then
            local tag = ""
            if type(rawget(v, "fg")) == "table" then tag = " <== WORLD?" end
            if type(rawget(v, "x")) == "number" and type(rawget(v, "vx")) == "number" then tag = " <== PEMAIN?" end
            table.insert(parts, tostring(name) .. "=tbl{" .. keyDump(v, 10) .. "}" .. tag)
        else
            table.insert(parts, tostring(name) .. "=" .. tv)
        end
    end
    table.sort(parts)
    add(label .. " upvalues (" .. #parts .. "):")
    for _, p in ipairs(parts) do add("    " .. p) end
end

do
    local byName = {}
    local okGLM, mods = pcall(getloadedmodules)
    if okGLM and type(mods) == "table" then
        for _, m in ipairs(mods) do byName[m.Name] = m end
    end
    local function modTab(name)
        local m = Shared and Shared:FindFirstChild(name)
        if not m and byName[name] then m = byName[name] end
        if not m then return nil end
        local ok, r = pcall(require, m)
        if ok and type(r) == "table" then return r end
        return nil
    end
    local pm = modTab("PlayerMotion")
    if pm then
        dumpUps("PlayerMotion.step", pm.step)
        dumpUps("PlayerMotion.water", pm.water)
    else
        add("PlayerMotion: tidak bisa di-require")
    end
    local tr = modTab("TileRenderer")
    if tr then
        dumpUps("TileRenderer.renderWorld", tr.renderWorld)
        add("TileRenderer.lastLocal: " .. tostring(tr.lastLocalX) .. ", " .. tostring(tr.lastLocalY))
    end
    local pp = modTab("PlayerPhysics")
    if pp then add("PlayerPhysics.GAME: " .. keyDump(pp.GAME, 20)) end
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

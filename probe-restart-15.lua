-- PROBE RESTART-15: Petakan GERAK VERTIKAL (fondasi navigasi multi-baris)
-- FASE A (read-only):
--   * Peta grid di sekitar pemain (solid dari ItemDB.solid).
--   * Sensus skema ItemDB: semua nama field yang ada di entri item +
--     cari item berbau vertikal (ladder/platform/door/stair/rope/vine).
--   * Daftar fungsi BuildRules yang relevan sama jangkauan/gerak.
-- FASE B (tes gerak, VIM, semua tombol selalu dilepas):
--   TES S     : tahan S 0,8 dtk di tempat -> y berubah? (drop-through?)
--   TES JATUH : cari tepi terdekat (<=8 tile) yang di bawahnya ada
--               lantai -> jalan ke sana, ukur jatuh berapa tile.
--   TES NAIK  : cari anak tangga 1 tile terdekat -> jalan + lompat,
--               ukur apakah baris pemain naik 1.
-- Tiap tes yang spot-nya tidak ketemu DILEWATI dengan catatan (pindah
-- posisi lalu jalankan ulang). Vonis dari DELTA POSISI (TileRenderer),
-- bukan dari rasa. Berdiri di platform yang punya: lantai lebih rendah
-- di samping + satu block setinggi badan di dekatmu = hasil maksimal.

local P = { lines = {} }
local function add(s)
    s = tostring(s)
    P.lines[#P.lines + 1] = s
    print("[R15] " .. s)
end

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local VIM = game:GetService("VirtualInputManager")
local LP = Players.LocalPlayer
local Shared = RS:WaitForChild("Shared", 15)

add("=== PROBE RESTART-15 : GERAK VERTIKAL ===")
add("Waktu lokal executor: " .. os.date("%Y-%m-%d %H:%M:%S"))
add("PlaceId: " .. tostring(game.PlaceId) .. " | User: " .. tostring(LP and LP.Name))
add("")

--------------------------------------------------------------------
-- REFS
--------------------------------------------------------------------
local function reqModule(nm)
    local m = Shared and Shared:FindFirstChild(nm)
    if not m then return nil end
    local ok, res = pcall(require, m)
    if ok and type(res) == "table" then return res end
    return nil
end
local ItemDB = reqModule("ItemDB")
local BuildRules = reqModule("BuildRules")
local TileClass = reqModule("TileRenderer")

local function scanGc()
    if type(getgc) ~= "function" then return nil end
    local ok, res = pcall(getgc, true)
    if ok and type(res) == "table" then return res end
    local ok2, res2 = pcall(getgc)
    if ok2 and type(res2) == "table" then return res2 end
    return nil
end
local function isInstOf(o, classTbl)
    if type(o) ~= "table" or not classTbl then return false end
    local mt = getmetatable(o)
    return type(mt) == "table" and (mt == classTbl or mt.__index == classTbl)
end

local world, tileInst = nil, nil
local gcArr = scanGc()
if gcArr then
    for _, o in ipairs(gcArr) do
        if type(o) == "table" then
            if not world and type(o.fg) == "table" and type(o.bg) == "table" and o.w == 100 and o.h == 60 then
                world = o
            elseif not tileInst and isInstOf(o, TileClass) then
                if type(o.localX) == "number" or type(o.lastLocalX) == "number" then tileInst = o end
            end
        end
    end
end
add("world: " .. (world and tostring(world.name) or "TIDAK"))
add("TileRenderer: " .. (tileInst and "KETEMU" or "TIDAK"))
add("ItemDB: " .. (ItemDB and "KETEMU" or "TIDAK"))

local function pos()
    if not tileInst then return nil, nil end
    local x = (type(tileInst.localX) == "number") and tileInst.localX or tileInst.lastLocalX
    local y = (type(tileInst.localY) == "number") and tileInst.localY or tileInst.lastLocalY
    if type(x) == "number" and type(y) == "number" then return x, y end
    return nil, nil
end
local function myTile()
    local x, y = pos()
    if not x then return nil, nil end
    return math.floor(x - 0.5), math.floor(y - 0.5)
end
local function fgAt(tx, ty)
    if not world then return 0 end
    if type(world.fg) == "table" and type(world.fg[ty + 1]) == "table" then
        return world.fg[ty + 1][tx + 1] or 0
    end
    return 0
end
local function entryOf(id)
    if not ItemDB then return nil end
    local e = ItemDB[id] or ItemDB[tostring(id)]
    if type(e) == "table" then return e end
    return nil
end
local function isSolid(tx, ty)
    local id = fgAt(tx, ty)
    if id == 0 then return false end
    local e = entryOf(id)
    if e and e.solid ~= nil then return e.solid == true end
    return true -- fg terisi & tidak ada info -> anggap solid
end

--------------------------------------------------------------------
-- FASE A
--------------------------------------------------------------------
add("")
add("=== FASE A : READ-ONLY ===")
local tx0, ty0 = myTile()
add("tile pemain: " .. tostring(tx0) .. ", " .. tostring(ty0))
if tx0 then
    add("peta sekitar (baris y " .. tostring(ty0 - 4) .. ".." .. tostring(ty0 + 4) .. ", #=solid, +=fg non-solid, .=kosong, P=pemain):")
    for y = ty0 - 4, ty0 + 4 do
        local row = {}
        for x = tx0 - 8, tx0 + 8 do
            local ch = "."
            if x == tx0 and y == ty0 then
                ch = "P"
            else
                local id = fgAt(x, y)
                if id ~= 0 then ch = isSolid(x, y) and "#" or "+" end
            end
            row[#row + 1] = ch
        end
        add("  y=" .. tostring(y) .. " " .. table.concat(row))
    end
end

if ItemDB then
    local keyCount, fieldSet = 0, {}
    for _, e in pairs(ItemDB) do
        if type(e) == "table" then
            keyCount = keyCount + 1
            for k in pairs(e) do fieldSet[k] = true end
        end
    end
    local fields = {}
    for k in pairs(fieldSet) do fields[#fields + 1] = tostring(k) end
    table.sort(fields)
    add("skema ItemDB (" .. tostring(keyCount) .. " entri): field = " .. table.concat(fields, ", "))
    local pats = { "ladder", "platform", "door", "stair", "rope", "vine", "elevator", "portal", "sign", "checkpoint" }
    local hits = {}
    for id, e in pairs(ItemDB) do
        if type(e) == "table" and type(e.name) == "string" then
            local low = string.lower(e.name)
            for _, pat in ipairs(pats) do
                if low:find(pat, 1, true) then
                    hits[#hits + 1] = tostring(id) .. "=" .. e.name .. " (solid=" .. tostring(e.solid) .. ", kind=" .. tostring(e.kind) .. ")"
                    break
                end
            end
        end
    end
    table.sort(hits)
    add("item berbau vertikal (" .. tostring(#hits) .. ", maks 30):")
    for i = 1, math.min(#hits, 30) do add("  " .. hits[i]) end
end

if BuildRules then
    local fns = {}
    for k, v in pairs(BuildRules) do
        if type(v) == "function" then fns[#fns + 1] = tostring(k) end
    end
    table.sort(fns)
    add("fungsi BuildRules: " .. table.concat(fns, ", "))
end

--------------------------------------------------------------------
-- FASE B: TES GERAK
--------------------------------------------------------------------
local KEYMAP = { A = Enum.KeyCode.A, D = Enum.KeyCode.D, S = Enum.KeyCode.S, Space = Enum.KeyCode.Space }
local function key(name, down)
    local kc = KEYMAP[name]
    if kc then pcall(function() VIM:SendKeyEvent(down, kc, false, game) end) end
end
local function sampleFor(seconds, interval)
    local samples = {}
    local t = 0
    while t < seconds do
        local x, y = pos()
        if x then samples[#samples + 1] = { x = x, y = y } end
        task.wait(interval or 0.1)
        t = t + (interval or 0.1)
    end
    return samples
end
local function warnBanner(txt)
    local g = nil
    pcall(function()
        g = Instance.new("ScreenGui")
        g.Name = "GCProbeWarn15"
        g.ResetOnSpawn = false
        local parent = nil
        if type(gethui) == "function" then pcall(function() parent = gethui() end) end
        if not parent then parent = LP:WaitForChild("PlayerGui") end
        g.Parent = parent
        local lb = Instance.new("TextLabel")
        lb.Size = UDim2.new(0.9, 0, 0, 60)
        lb.Position = UDim2.new(0.05, 0, 0.12, 0)
        lb.BackgroundColor3 = Color3.fromRGB(150, 30, 30)
        lb.TextColor3 = Color3.fromRGB(255, 255, 255)
        lb.Font = Enum.Font.Code
        lb.TextSize = 20
        lb.Text = txt
        lb.Parent = g
    end)
    return g
end

add("")
add("=== FASE B : TES GERAK ===")
if not (world and tileInst) then
    add("refs tidak lengkap — FASE B dilewati.")
else
    -- TES S ------------------------------------------------------------
    do
        local _, yA = pos()
        add("TES S mulai 2 detik lagi — diam di tempat...")
        task.wait(2)
        key("S", true)
        task.wait(0.8)
        key("S", false)
        task.wait(0.4)
        local _, yB = pos()
        if yA and yB then
            add("TES S: y " .. string.format("%.2f", yA) .. " -> " .. string.format("%.2f", yB)
                .. " (delta " .. string.format("%.2f", yB - yA) .. ")"
                .. ((yB - yA) > 0.3 and " -> S MENURUNKAN pemain (drop-through / turun)" or " -> S tidak menurunkan (lantai solid biasa / tidak ada efek)"))
        else
            add("TES S: posisi tidak terbaca")
        end
    end

    -- TES JATUH ----------------------------------------------------------
    do
        local tx, ty = myTile()
        local edge = nil
        if tx then
            for _, dir in ipairs({ 1, -1 }) do
                for d = 1, 8 do
                    local x = tx + dir * d
                    if not isSolid(x, ty + 1) and fgAt(x, ty + 1) == 0 then
                        -- cari lantai pendaratan di kolom x
                        for yy = ty + 2, math.min(ty + 14, 59) do
                            if isSolid(x, yy) then
                                edge = { x = x, dir = dir, landY = yy }
                                break
                            end
                        end
                    end
                    if edge then break end
                end
                if edge then break end
            end
        end
        if not edge then
            add("TES JATUH: LEWATI — tidak ada tepi (lantai putus <=8 tile dengan pendaratan di bawahnya).")
        else
            local g = warnBanner("TES JATUH - JANGAN SENTUH KONTROL!")
            add("TES JATUH: tepi di x=" .. tostring(edge.x) .. " (arah " .. (edge.dir > 0 and "D" or "A")
                .. "), lantai pendaratan y=" .. tostring(edge.landY) .. ". Jalan 3,5 detik...")
            task.wait(1)
            local _, yStart = pos()
            key(edge.dir > 0 and "D" or "A", true)
            local samples = sampleFor(3.5, 0.1)
            key(edge.dir > 0 and "D" or "A", false)
            local txEnd, tyEnd = myTile()
            local _, yEnd = pos()
            if g then pcall(function() g:Destroy() end) end
            add("TES JATUH: tile akhir " .. tostring(txEnd) .. "," .. tostring(tyEnd)
                .. " y " .. string.format("%.2f", yStart or -1) .. " -> " .. string.format("%.2f", yEnd or -1)
                .. ((tyEnd and ty and tyEnd > ty) and (" -> JATUH " .. tostring(tyEnd - ty) .. " tile, mendarat di baris " .. tostring(tyEnd)) or " -> tidak jatuh (cek peta/tepi)"))
        end
    end

    -- TES NAIK 1 TILE ----------------------------------------------------
    do
        local tx, ty = myTile()
        local stepSpot = nil
        if tx then
            for _, dir in ipairs({ 1, -1 }) do
                for d = 1, 8 do
                    local sx = tx + dir * d
                    if isSolid(sx, ty) and fgAt(sx, ty - 1) == 0 then
                        -- jalur antara pemain & tangga harus bersih di baris badan
                        local clear = true
                        for i = 1, d - 1 do
                            if isSolid(tx + dir * i, ty) then clear = false break end
                        end
                        if clear then stepSpot = { x = sx, dir = dir } break end
                    end
                end
                if stepSpot then break end
            end
        end
        if not stepSpot then
            add("TES NAIK: LEWATI — tidak ada anak tangga 1 tile yang bersih <=8 tile (block setinggi badan dengan ruang kosong di atasnya).")
        else
            local g = warnBanner("TES NAIK - JANGAN SENTUH KONTROL!")
            add("TES NAIK: tangga di x=" .. tostring(stepSpot.x) .. " (arah " .. (stepSpot.dir > 0 and "D" or "A") .. "). Jalan + lompat...")
            task.wait(1)
            local dirName = stepSpot.dir > 0 and "D" or "A"
            key(dirName, true)
            local t = 0
            local jumped = 0
            while t < 3.2 do
                local px = pos()
                if px and math.abs(px - (stepSpot.x + 0.5)) < 1.3 and jumped < 4 then
                    key("Space", true)
                    task.wait(0.15)
                    key("Space", false)
                    jumped = jumped + 1
                    t = t + 0.15
                end
                task.wait(0.08)
                t = t + 0.08
            end
            key(dirName, false)
            task.wait(0.5)
            local txEnd, tyEnd = myTile()
            if g then pcall(function() g:Destroy() end) end
            add("TES NAIK: tile akhir " .. tostring(txEnd) .. "," .. tostring(tyEnd)
                .. " (awal " .. tostring(tx) .. "," .. tostring(ty) .. ", lompat " .. tostring(jumped) .. "x)"
                .. ((tyEnd and ty and tyEnd == ty - 1) and " -> NAIK 1 TILE BERHASIL" or " -> belum naik (lihat peta; mungkin tangga butuh pendekatan lain)"))
        end
    end
end

add("")
add("=== SELESAI PROBE RESTART-15 ===")
add("Tempel SELURUH hasil ini ke chat (tombol SALIN di panel).")

--------------------------------------------------------------------
-- PANEL (pola RESTART-11/13/14)
--------------------------------------------------------------------
local text = table.concat(P.lines, "\n")
pcall(function()
    if type(setclipboard) == "function" then setclipboard(text)
    elseif type(toclipboard) == "function" then toclipboard(text) end
end)

pcall(function()
    local gui = Instance.new("ScreenGui")
    gui.Name = "GCProbeRestart15"
    gui.ResetOnSpawn = false
    local parent = nil
    if type(gethui) == "function" then pcall(function() parent = gethui() end) end
    if not parent then parent = LP:WaitForChild("PlayerGui") end
    gui.Parent = parent

    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0.92, 0, 0.86, 0)
    frame.Position = UDim2.new(0.04, 0, 0.07, 0)
    frame.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
    frame.BorderSizePixel = 1
    frame.Parent = gui

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -170, 0, 34)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.fromRGB(255, 220, 120)
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Font = Enum.Font.Code
    title.TextSize = 16
    title.Text = "  PROBE RESTART-15 : VERTIKAL"
    title.Parent = frame

    local copyBtn = Instance.new("TextButton")
    copyBtn.Size = UDim2.new(0, 80, 0, 30)
    copyBtn.Position = UDim2.new(1, -166, 0, 2)
    copyBtn.BackgroundColor3 = Color3.fromRGB(40, 90, 40)
    copyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    copyBtn.Font = Enum.Font.Code
    copyBtn.TextSize = 14
    copyBtn.Text = "SALIN"
    copyBtn.Parent = frame
    copyBtn.MouseButton1Click:Connect(function()
        pcall(function()
            if type(setclipboard) == "function" then setclipboard(text)
            elseif type(toclipboard) == "function" then toclipboard(text) end
        end)
        copyBtn.Text = "TERSALIN"
    end)

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 80, 0, 30)
    closeBtn.Position = UDim2.new(1, -82, 0, 2)
    closeBtn.BackgroundColor3 = Color3.fromRGB(120, 40, 40)
    closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    closeBtn.Font = Enum.Font.Code
    closeBtn.TextSize = 14
    closeBtn.Text = "TUTUP"
    closeBtn.Parent = frame
    closeBtn.MouseButton1Click:Connect(function() gui:Destroy() end)

    local box = Instance.new("TextBox")
    box.Size = UDim2.new(1, -12, 1, -46)
    box.Position = UDim2.new(0, 6, 0, 40)
    box.BackgroundColor3 = Color3.fromRGB(10, 10, 12)
    box.TextColor3 = Color3.fromRGB(220, 220, 220)
    box.Font = Enum.Font.Code
    box.TextSize = 13
    box.TextXAlignment = Enum.TextXAlignment.Left
    box.TextYAlignment = Enum.TextYAlignment.Top
    box.MultiLine = true
    box.ClearTextOnFocus = false
    box.TextEditable = false
    box.Text = text
    box.Parent = frame
end)

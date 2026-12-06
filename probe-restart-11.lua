-- PROBE RESTART-11 : TES step() SELEKSI + tryPlace TUNGGAL (GrowCity)
-- RESTART-9 menemukan pemilih slot cepat resmi: qb:step(dir) menggeser
-- index 1..4 lalu select() internal (tanpa toggleTool). Probe ini:
--   1) memutar step(1) sampai qb:selectedId() == block yang assigned
--      (GERBANG: kalau tidak tercapai, tryPlace TIDAK dipanggil),
--   2) menaruh SATU block foreground via tryPlace(tx+1, ty+1),
--   3) vonis dari delta dunia: fg tile target berubah + stok block -1,
--   4) mengembalikan index ke posisi awal via step() lagi.
-- Block tes: Dirt (id 2, solid, BUKAN background) kalau assigned &
-- berstok; kalau tidak ada, block foreground assigned lain yang berstok.
-- Cave Background (id 14, background=true) SENGAJA TIDAK dipakai di
-- sini - itu jalur layer bg terpisah, dites sesudah foreground terbukti.
-- Syarat: berdiri di tanah datar, di samping ada tile KOSONG (fg=0)
-- yang berpijak / bersebelahan block. Selama tes JANGAN BERGERAK.
-- Jalankan SEKALI. Biaya tes: 1 block (bisa di-break lagi sesudahnya).

local P = { lines = {} }

local function add(s)
    s = tostring(s)
    P.lines[#P.lines + 1] = s
    print("[GCPROBE11] " .. s)
end

local function countPairs(t)
    if type(t) ~= "table" then return -1 end
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

local function fmt(n)
    if type(n) ~= "number" then return tostring(n) end
    return string.format("%.3f", n)
end

--------------------------------------------------------------------
add("=== PROBE RESTART-11 : TES step() + tryPlace ===")
add("Waktu lokal executor: " .. os.date("%Y-%m-%d %H:%M:%S"))
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer
local Shared = RS:FindFirstChild("Shared")
add("PlaceId: " .. tostring(game.PlaceId) .. " | User: " .. tostring(LP and LP.Name))

do
    if type(getgc) == "function" then
        local ok, res = pcall(getgc, true)
        if ok and type(res) == "table" then P.gc = res
        else
            local ok2, res2 = pcall(getgc)
            if ok2 and type(res2) == "table" then P.gc = res2 end
        end
    end
end
if not P.gc then add("getgc TIDAK TERSEDIA - probe berhenti") end

do
    local function req(nm)
        local m = Shared and Shared:FindFirstChild(nm)
        if not m then return nil end
        local ok, res = pcall(require, m)
        if ok and type(res) == "table" then return res end
        return nil
    end
    P.itemDB = req("ItemDB")
    P.qbClass = req("Quickbar")
    P.tileClass = req("TileRenderer")
    P.treeClass = req("TreeRenderer")
end

local function findWorld()
    if P.world then return P.world end
    if not P.gc then return nil end
    for _, o in ipairs(P.gc) do
        if type(o) == "table" and type(o.fg) == "table" and type(o.bg) == "table" and o.w == 100 and o.h == 60 then
            P.world = o
            return o
        end
    end
    return nil
end

local function findInv()
    if P.inv then return P.inv end
    if not P.gc then return nil end
    for _, o in ipairs(P.gc) do
        if type(o) == "table" and type(o.counts) == "table" and type(o.order) == "table" then
            P.inv = o
            return o
        end
    end
    return nil
end

local function findInst(classTbl, storeKey)
    if P[storeKey] then return P[storeKey] end
    if not (P.gc and classTbl) then return nil end
    for _, o in ipairs(P.gc) do
        if type(o) == "table" then
            local mt = getmetatable(o)
            if type(mt) == "table" and (mt == classTbl or mt.__index == classTbl) then
                P[storeKey] = o
                return o
            end
        end
    end
    return nil
end

local function findTileInstance()
    if P.tileInst then return P.tileInst end
    if not (P.gc and P.tileClass) then return nil end
    local fallback = nil
    for _, o in ipairs(P.gc) do
        if type(o) == "table" then
            local mt = getmetatable(o)
            if type(mt) == "table" and (mt == P.tileClass or mt.__index == P.tileClass) then
                if type(o.localX) == "number" and type(o.localY) == "number" then
                    P.tileInst = o
                    return o
                end
                if not fallback and type(o.lastLocalX) == "number" then fallback = o end
            end
        end
    end
    P.tileInst = fallback
    return fallback
end

local function readPos()
    local inst = findTileInstance()
    if inst then
        local x = (type(inst.localX) == "number") and inst.localX or inst.lastLocalX
        local y = (type(inst.localY) == "number") and inst.localY or inst.lastLocalY
        return x, y
    end
    return nil, nil
end

local function findTryUse()
    if P.tryUseFn then return P.tryUseFn end
    if not P.gc then return nil end
    for _, o in ipairs(P.gc) do
        if type(o) == "function" then
            local okS, src = pcall(debug.info, o, "s")
            if okS and type(src) == "string" and src:find("GameClient", 1, true) then
                local okN, nm = pcall(debug.info, o, "n")
                if okN and nm == "tryUse" then
                    P.tryUseFn = o
                    return o
                end
            end
        end
    end
    return nil
end

local function harvestFn(wantName)
    local tu = findTryUse()
    if tu then
        local okU, ups = pcall(debug.getupvalues, tu)
        if okU and type(ups) == "table" then
            for _, v in pairs(ups) do
                if type(v) == "function" then
                    local okN, nm = pcall(debug.info, v, "n")
                    if okN and nm == wantName then return v, "upvalue tryUse" end
                end
            end
        end
    end
    return nil, nil
end

local function tileAt(w, x, y)
    local fg, bg = 0, 0
    if type(w.fg) == "table" and type(w.fg[y + 1]) == "table" then fg = w.fg[y + 1][x + 1] or 0 end
    if type(w.bg) == "table" and type(w.bg[y + 1]) == "table" then bg = w.bg[y + 1][x + 1] or 0 end
    return fg, bg
end

local function itemInfo(id)
    local e = P.itemDB and (P.itemDB[id] or P.itemDB[tostring(id)])
    if type(e) == "table" then return e.name or "?", e.hits, e.kind, e.background end
    return "?", nil, nil, nil
end

local function snapTrees()
    local inst = findInst(P.treeClass, "treeInst")
    local out = {}
    if inst and type(inst.trees) == "table" then
        for k, t in pairs(inst.trees) do
            if type(t) == "table" then out[k] = { id = t.id, x = t.x, y = t.y, s = t.s, g = t.g } end
        end
    end
    return out
end

local function invCount(id)
    local inv = findInv()
    if inv and inv.counts then return inv.counts[id] or inv.counts[tostring(id)] or 0 end
    return 0
end

local function qbSelectedId(qb)
    local fn = qb and qb.selectedId
    if type(fn) == "function" then
        local ok, res = pcall(fn, qb)
        if ok then return res end
    end
    return nil
end

-- putar step(1) sampai kondisi tercapai; log tiap langkah. kondisi: fn(qb) -> bool
local function stepUntil(qb, label, condFn, maxSteps)
    local steps = 0
    while not condFn() and steps < maxSteps do
        local ok, err = pcall(qb.step, qb, 1)
        steps = steps + 1
        task.wait(0.2)
        add("  [" .. label .. "] step " .. tostring(steps) .. ": pcall=" .. tostring(ok)
            .. (ok and "" or (" err=" .. tostring(err):sub(1, 100)))
            .. " -> index=" .. tostring(rawget(qb, "index"))
            .. " selectedId()=" .. tostring(qbSelectedId(qb)))
    end
    return condFn(), steps
end

--------------------------------------------------------------------
add("")
add("--- PERSIAPAN ---")
local world = findWorld()
add("world: " .. (world and tostring(world.name) or "TIDAK KETEMU"))
add("inventory ketemu: " .. (findInv() and "YA" or "TIDAK"))
local qb = findInst(P.qbClass, "qbInst")
add("quickbar: " .. (qb and "KETEMU" or "TIDAK KETEMU"))
local posX, posY = readPos()
add("posisi aktor: " .. fmt(posX) .. ", " .. fmt(posY))
local tryPlace, srcPlace = harvestFn("tryPlace")
add("tryPlace: " .. (tryPlace and ("KETEMU via " .. tostring(srcPlace)) or "TIDAK KETEMU"))

if not (world and qb and posX and tryPlace) then
    add("PRASYARAT KURANG - tes dibatalkan.")
else
    local px, py = math.floor(posX - 0.5), math.floor(posY - 0.5)
    add("tile pemain (koreksi -0.5): " .. tostring(px) .. ", " .. tostring(py))
    local assigned = rawget(qb, "assigned") or {}
    local parts = {}
    for i = 1, 4 do parts[#parts + 1] = tostring(i) .. "=" .. tostring(assigned[i]) end
    add("assigned: " .. table.concat(parts, ", "))
    local origIndex = rawget(qb, "index")
    add("index awal: " .. tostring(origIndex) .. " | selectedId() awal: " .. tostring(qbSelectedId(qb)))

    local blockSlot, blockId = nil, nil
    local function isPlaceable(id)
        if not id then return false end
        local nm, _, kind, isBg = itemInfo(id)
        if kind == "seed" or kind == "tool" then return false end
        if isBg then return false end
        return invCount(id) > 0
    end
    -- prioritas 1: Dirt (id 2) - block foreground paling aman buat tes
    for i = 1, 4 do
        if assigned[i] == 2 and isPlaceable(2) then blockSlot, blockId = i, 2 break end
    end
    -- prioritas 2: block foreground assigned lain yang berstok
    if not blockSlot then
        for i = 1, 4 do
            local id = assigned[i]
            if isPlaceable(id) then
                blockSlot, blockId = i, id
                break
            end
        end
    end
    if blockSlot then
        local nm = itemInfo(blockId)
        add("block buat tes: slot " .. tostring(blockSlot) .. " id=" .. tostring(blockId) .. " (" .. tostring(nm) .. ") stok=" .. tostring(invCount(blockId)))
    end

    if not blockSlot then
        add("TIDAK ADA block foreground assigned & berstok - tes dibatalkan.")
        add("(Dirt id 2 di slot cepat + berstok adalah setup ideal; Cave Background id 14 tidak dipakai di tes ini karena itu layer bg.)")
    else
        local trees0 = snapTrees()
        local function treeAt(tx, ty)
            for k, t in pairs(trees0) do
                if (t.x == tx and t.y == ty) or (t.x == tx + 1 and t.y == ty + 1) then return k end
            end
            return nil
        end
        local offs = { { 1, 0 }, { -1, 0 }, { 1, -1 }, { -1, -1 }, { 2, 0 }, { -2, 0 }, { 0, -1 } }
        local T = nil
        for _, o in ipairs(offs) do
            local tx, ty = px + o[1], py + o[2]
            local fg = tileAt(world, tx, ty)
            local fgBelow = tileAt(world, tx, ty + 1)
            local fgLeft = tileAt(world, tx - 1, ty)
            local fgRight = tileAt(world, tx + 1, ty)
            if fg == 0 and (fgBelow ~= 0 or fgLeft ~= 0 or fgRight ~= 0) and not treeAt(tx, ty) then
                T = { x = tx, y = ty }
                break
            end
        end
        if not T then
            add("TARGET PLACE TIDAK ADA: tidak ada tile kosong (fg=0) yang berpijak/bersebelahan block di sekitar pemain.")
            add("Berdiri di tanah datar dengan tile kosong di kanan/kiri, lalu jalankan ulang.")
        else
            local fg0, bg0 = tileAt(world, T.x, T.y)
            add("TARGET (koordinat tabel): tile " .. tostring(T.x) .. ", " .. tostring(T.y)
                .. " -> panggilan tryPlace(" .. tostring(T.x + 1) .. ", " .. tostring(T.y + 1) .. ")")
            add("isi target sebelum: fg=" .. tostring(fg0) .. " bg=" .. tostring(bg0))
            add("pohon awal (" .. tostring(countPairs(trees0)) .. "):")
            for k, t in pairs(trees0) do
                add("  key=" .. tostring(k) .. " id=" .. tostring(t.id) .. " @ " .. tostring(t.x) .. "," .. tostring(t.y))
            end
            local stock0 = invCount(blockId)

            local warnGui = nil
            pcall(function()
                warnGui = Instance.new("ScreenGui")
                warnGui.Name = "GCProbeWarn11"
                warnGui.ResetOnSpawn = false
                local parent = nil
                if type(gethui) == "function" then pcall(function() parent = gethui() end) end
                if not parent then parent = LP:WaitForChild("PlayerGui") end
                warnGui.Parent = parent
                local lb = Instance.new("TextLabel")
                lb.Size = UDim2.new(0.9, 0, 0, 60)
                lb.Position = UDim2.new(0.05, 0, 0.12, 0)
                lb.BackgroundColor3 = Color3.fromRGB(150, 30, 30)
                lb.TextColor3 = Color3.fromRGB(255, 255, 255)
                lb.Font = Enum.Font.Code
                lb.TextSize = 20
                lb.Text = "TES STEP+PLACE - JANGAN BERGERAK!"
                lb.Parent = warnGui
            end)
            add("TES mulai 3 detik lagi - JANGAN BERGERAK...")
            task.wait(3)

            -- FASE 1: seleksi via step()
            add("--- FASE SELEKSI (step) ---")
            local gateOk = stepUntil(qb, "pilih", function() return qbSelectedId(qb) == blockId end, 6)
            if not gateOk then
                add("VONIS: GAGAL GERBANG - step() tidak mengantar selectedId() ke block; tryPlace TIDAK dipanggil.")
            else
                add("gerbang LOLOS: selectedId()=" .. tostring(blockId) .. " di index=" .. tostring(rawget(qb, "index")))
                -- FASE 2: tanam
                local okP, errP = pcall(tryPlace, T.x + 1, T.y + 1)
                add("tryPlace(" .. tostring(T.x + 1) .. ", " .. tostring(T.y + 1) .. "): pcall=" .. tostring(okP) .. (okP and "" or (" err=" .. tostring(errP):sub(1, 120))))
                task.wait(1.2)
                local stock1 = invCount(blockId)
                local fgT, bgT = tileAt(world, T.x, T.y)
                add("")
                add("--- HASIL ---")
                add("stok block " .. tostring(blockId) .. ": " .. tostring(stock0) .. " -> " .. tostring(stock1))
                add("fg tile target sesudah: " .. tostring(fgT) .. " (target: " .. tostring(blockId) .. ")")
                add("bg tile target sesudah: " .. tostring(bgT) .. " (sebelum: " .. tostring(bg0) .. ", harusnya tidak berubah)")
                if fgT == blockId and stock1 == stock0 - 1 then
                    add("VONIS: TERBUKTI - step() seleksi + tryPlace(tx+1, ty+1) menaruh block & memotong 1 stok.")
                elseif fgT == blockId or stock1 == stock0 - 1 then
                    add("VONIS: SEBAGIAN - ada perubahan (lihat di atas), tapi tidak lengkap dua-duanya.")
                else
                    add("VONIS: SELEKSI OK, PLACE BELUM TERBUKTI - fg target tidak berubah & stok tidak berkurang.")
                end
            end

            -- FASE 3: kembalikan index awal
            if type(origIndex) == "number" then
                add("--- KEMBALIKAN INDEX ke " .. tostring(origIndex) .. " ---")
                stepUntil(qb, "balik", function() return rawget(qb, "index") == origIndex end, 6)
                add("index akhir=" .. tostring(rawget(qb, "index")) .. " selectedId()=" .. tostring(qbSelectedId(qb)))
            end
            if warnGui then pcall(function() warnGui:Destroy() end) end
            add("TES SELESAI - boleh bergerak lagi.")
        end
    end
end

--------------------------------------------------------------------
add("")
add("=== SELESAI PROBE RESTART-11 ===")
add("Tempel SELURUH hasil ini ke chat (tombol SALIN di panel).")

--------------------------------------------------------------------
-- PANEL (sama seperti RESTART-1..9)
--------------------------------------------------------------------
local text = table.concat(P.lines, "\n")
pcall(function()
    if type(setclipboard) == "function" then setclipboard(text)
    elseif type(toclipboard) == "function" then toclipboard(text) end
end)

pcall(function()
    local gui = Instance.new("ScreenGui")
    gui.Name = "GCProbeRestart11"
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
    title.Text = "  PROBE RESTART-11 : STEP + PLACE"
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

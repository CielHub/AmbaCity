-- PROBE RESTART-5 : TES AKSI TUNGGAL tryBreak (GrowCity)
-- Probe PERTAMA yang mengubah isi world: memukul SATU tile di samping
-- pemain sampai pecah, sambil mengukur delta dunia (isi tile, inventory,
-- pohon, drop) SEBELUM vs SESUDAH. Vonis diambil dari delta, BUKAN dari
-- nilai balik fungsi.
-- Syarat: berdiri TEPAT di samping block yang bisa dihancurkan (mis. Dirt)
-- di kanan atau kiri, di tanah datar. Selama tes JANGAN BERGERAK.
-- Jalankan SEKALI.

local P = { lines = {} }

local function add(s)
    s = tostring(s)
    P.lines[#P.lines + 1] = s
    print("[GCPROBE5] " .. s)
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
add("=== PROBE RESTART-5 : TES tryBreak TUNGGAL ===")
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

-- modul via require (murah, sudah ter-load)
do
    local function req(nm)
        local m = Shared and Shared:FindFirstChild(nm)
        if not m then return nil end
        local ok, res = pcall(require, m)
        if ok and type(res) == "table" then return res end
        return nil
    end
    P.itemDB = req("ItemDB")
    P.rules = req("BuildRules")
    P.tileClass = req("TileRenderer")
    P.treeClass = req("TreeRenderer")
    P.dropClass = req("DropRenderer")
end

-- cari sekali, cache (jangan scan ulang 172rb objek)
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

local function readPos()
    local inst = findTileInstance()
    if inst then
        local x = (type(inst.localX) == "number") and inst.localX or inst.lastLocalX
        local y = (type(inst.localY) == "number") and inst.localY or inst.lastLocalY
        return x, y
    end
    return nil, nil
end

local function harvestFn(wantName)
    -- panen dari upvalue tryUse dulu (jalur resmi), cadangan: scan getgc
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
    if P.gc then
        for _, o in ipairs(P.gc) do
            if type(o) == "function" then
                local okS, src = pcall(debug.info, o, "s")
                if okS and type(src) == "string" and src:find("GameClient", 1, true) then
                    local okN, nm = pcall(debug.info, o, "n")
                    if okN and nm == wantName then return o, "scan getgc" end
                end
            end
        end
    end
    return nil, nil
end

local function tileAt(w, x, y)
    -- koordinat tile 0-based; fg/bg = baris [y+1][x+1]
    local fg, bg = 0, 0
    if type(w.fg) == "table" and type(w.fg[y + 1]) == "table" then fg = w.fg[y + 1][x + 1] or 0 end
    if type(w.bg) == "table" and type(w.bg[y + 1]) == "table" then bg = w.bg[y + 1][x + 1] or 0 end
    return fg, bg
end

local function itemInfo(id)
    local e = P.itemDB and (P.itemDB[id] or P.itemDB[tostring(id)])
    if type(e) == "table" then return e.name or "?", e.hits end
    return "?", nil
end

local function snapInv()
    local inv = findInv()
    local out = {}
    if inv then for id, c in pairs(inv.counts) do out[id] = c end end
    return out
end

local function snapDrops()
    local inst = findInst(P.dropClass, "dropInst")
    local out = {}
    if inst and type(inst.drops) == "table" then
        for k, d in pairs(inst.drops) do
            if type(d) == "table" then out[k] = { id = d.id, n = d.n, x = d.x, y = d.y, uid = d.uid } end
        end
    end
    return out
end

local function snapTrees()
    local inst = findInst(P.treeClass, "treeInst")
    local out = {}
    if inst and type(inst.trees) == "table" then
        for k, t in pairs(inst.trees) do
            if type(t) == "table" then out[k] = { id = t.id, x = t.x, y = t.y } end
        end
    end
    return out
end

--------------------------------------------------------------------
add("")
add("--- PERSIAPAN ---")
local world = findWorld()
local inv0 = snapInv()
add("world: " .. (world and tostring(world.name) or "TIDAK KETEMU"))
add("inventory ketemu: " .. (findInv() and "YA" or "TIDAK"))
local posX, posY = readPos()
add("posisi: " .. fmt(posX) .. ", " .. fmt(posY))
local punchEvery = (P.rules and P.rules.PUNCH_EVERY) or 0.22
add("PUNCH_EVERY game: " .. tostring(punchEvery))
local tryBreak, srcBreak = harvestFn("tryBreak")
add("tryBreak: " .. (tryBreak and ("KETEMU via " .. tostring(srcBreak)) or "TIDAK KETEMU"))

if not (world and posX and tryBreak) then
    add("PRASYARAT KURANG - tes dibatalkan. Pastikan di dalam world & ada block di samping.")
else
    local px, py = math.floor(posX), math.floor(posY)
    add("tile pemain: " .. tostring(px) .. ", " .. tostring(py))
    add("grid sekitar (fg id) [baris y, kolom x relatif ke pemain]:")
    for dy = -1, 1 do
        local row = {}
        for dx = -2, 2 do
            local fg = tileAt(world, px + dx, py + dy)
            row[#row + 1] = tostring(fg)
        end
        add("  y" .. string.format("%+d", dy) .. ": " .. table.concat(row, " | "))
    end

    -- pilih target: fg bisa dihancurkan dulu, lalu bg
    local offs = { { 1, 0 }, { -1, 0 }, { 1, -1 }, { -1, -1 }, { 0, -1 }, { 1, 1 }, { -1, 1 }, { 0, 1 } }
    local T = nil
    for _, o in ipairs(offs) do
        local tx, ty = px + o[1], py + o[2]
        local fg, bg = tileAt(world, tx, ty)
        if fg ~= 0 then
            local nm, hits = itemInfo(fg)
            if hits and hits > 0 then T = { x = tx, y = ty, layer = "fg", id = fg, name = nm, hits = hits }; break end
        end
        if not T and bg ~= 0 then
            local nm, hits = itemInfo(bg)
            if hits and hits > 0 then T = { x = tx, y = ty, layer = "bg", id = bg, name = nm, hits = hits } end
        end
        if T and T.layer == "fg" then break end
    end

    if not T then
        add("TARGET TIDAK ADA: tidak ada block yang bisa dihancurkan di 8 tile sekitar pemain.")
        add("Berdiri TEPAT di samping Dirt/block farm lain, lalu jalankan ulang probe ini.")
    else
        add("TARGET: tile " .. tostring(T.x) .. ", " .. tostring(T.y) .. " layer=" .. T.layer
            .. " id=" .. tostring(T.id) .. " (" .. tostring(T.name) .. ") hits=" .. tostring(T.hits))
        -- pohon di target?
        local trees0 = snapTrees()
        local treeAtTarget = nil
        for k, t in pairs(trees0) do
            if t.x == T.x and t.y == T.y then treeAtTarget = k end
        end
        if treeAtTarget then add("  target juga berisi POHON (key " .. tostring(treeAtTarget) .. ") - jalur panen mungkin yang jalan") end
        local drops0 = snapDrops()
        add("snapshot awal: drops=" .. tostring(countPairs(drops0)) .. " trees=" .. tostring(countPairs(trees0)))

        -- label peringatan
        local warnGui = nil
        pcall(function()
            warnGui = Instance.new("ScreenGui")
            warnGui.Name = "GCProbeWarn5"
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
            lb.Text = "TES BREAK - JANGAN BERGERAK!"
            lb.Parent = warnGui
        end)
        add("TES mulai 3 detik lagi - JANGAN BERGERAK...")
        task.wait(3)

        local maxHits = math.min((T.hits or 3) + 3, 10)
        local changed = false
        local hitDone = 0
        for i = 1, maxHits do
            hitDone = i
            local ok, err = pcall(tryBreak, T.x, T.y)
            add("  pukulan " .. tostring(i) .. ": pcall=" .. tostring(ok) .. (ok and "" or (" err=" .. tostring(err):sub(1, 120))))
            task.wait(punchEvery + 0.08)
            local fg, bg = tileAt(world, T.x, T.y)
            local nowId = (T.layer == "fg") and fg or bg
            add("    isi tile sesudahnya: fg=" .. tostring(fg) .. " bg=" .. tostring(bg))
            if nowId ~= T.id then changed = true; break end
        end

        task.wait(1.0) -- beri waktu drop muncul & server mengunci hasil
        local inv1 = snapInv()
        local drops1 = snapDrops()
        local trees1 = snapTrees()
        local fgF, bgF = tileAt(world, T.x, T.y)
        add("")
        add("--- HASIL ---")
        add("tile target akhir: fg=" .. tostring(fgF) .. " bg=" .. tostring(bgF) .. " (awal id " .. T.layer .. "=" .. tostring(T.id) .. ")")
        -- delta inventory
        local dparts = {}
        for id, c1 in pairs(inv1) do
            local c0 = inv0[id] or 0
            if c1 ~= c0 then dparts[#dparts + 1] = tostring(id) .. ": " .. tostring(c0) .. "->" .. tostring(c1) end
        end
        for id, c0 in pairs(inv0) do
            if inv1[id] == nil then dparts[#dparts + 1] = tostring(id) .. ": " .. tostring(c0) .. "->0" end
        end
        add("delta inventory: " .. (#dparts > 0 and table.concat(dparts, ", ") or "(tidak berubah)"))
        -- delta drops
        local newDrops = {}
        for k, d in pairs(drops1) do
            if not drops0[k] then newDrops[#newDrops + 1] = "uid=" .. tostring(d.uid) .. " id=" .. tostring(d.id) .. " n=" .. tostring(d.n) .. " @ " .. fmt(d.x) .. "," .. fmt(d.y) end
        end
        add("drop baru: " .. (#newDrops > 0 and table.concat(newDrops, " ; ") or "(tidak ada)"))
        add("pohon: " .. tostring(countPairs(trees0)) .. " -> " .. tostring(countPairs(trees1)))
        add("pukulan dilakukan: " .. tostring(hitDone))
        if changed then
            add("VONIS: TERBUKTI - tryBreak(x, y) mengubah isi tile. Jalur break RESMI.")
        elseif treeAtTarget and not trees1[treeAtTarget] then
            add("VONIS: TERBUKTI (panen) - pohon di target hilang sesudah tryBreak.")
        else
            add("VONIS: BELUM TERBUKTI - tile tidak berubah. Lihat data di atas buat diagnosis.")
        end
        if warnGui then pcall(function() warnGui:Destroy() end) end
        add("TES SELESAI - boleh bergerak lagi.")
    end
end

--------------------------------------------------------------------
add("")
add("=== SELESAI PROBE RESTART-5 ===")
add("Tempel SELURUH hasil ini ke chat (tombol SALIN di panel).")

--------------------------------------------------------------------
-- PANEL (sama seperti RESTART-1..4)
--------------------------------------------------------------------
local text = table.concat(P.lines, "\n")
pcall(function()
    if type(setclipboard) == "function" then setclipboard(text)
    elseif type(toclipboard) == "function" then toclipboard(text) end
end)

pcall(function()
    local gui = Instance.new("ScreenGui")
    gui.Name = "GCProbeRestart5"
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
    title.Text = "  PROBE RESTART-5 : TES tryBreak"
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

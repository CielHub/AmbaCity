-- PROBE RESTART-6 : KONFIRMASI OFFSET +1 tryBreak (GrowCity)
-- RESTART-5 membuktikan tryBreak BEKERJA tapi koordinatnya 1-BASED:
-- panggilan (50,36) memecahkan tile tabel (49,35). Probe ini mengonfirmasi
-- dengan sengaja: target dipilih dari tabel 0-based, dipanggil dengan
-- tryBreak(tx+1, ty+1), dan yang dipantau adalah tile target yang BENAR
-- plus DIFF SELURUH GRID fg/bg (tile mana pun yang berubah ketahuan).
-- Syarat: berdiri TEPAT di samping block yang bisa dihancurkan (mis. Dirt)
-- di kanan atau kiri, selevel badan. Selama tes JANGAN BERGERAK.
-- Jalankan SEKALI.

local P = { lines = {} }

local function add(s)
    s = tostring(s)
    P.lines[#P.lines + 1] = s
    print("[GCPROBE6] " .. s)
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
add("=== PROBE RESTART-6 : KONFIRMASI OFFSET +1 tryBreak ===")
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
    P.rules = req("BuildRules")
    P.tileClass = req("TileRenderer")
    P.treeClass = req("TreeRenderer")
    P.dropClass = req("DropRenderer")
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
    -- koordinat tile TABEL 0-based; fg/bg = baris [y+1][x+1] (terverifikasi video RESTART-5)
    local fg, bg = 0, 0
    if type(w.fg) == "table" and type(w.fg[y + 1]) == "table" then fg = w.fg[y + 1][x + 1] or 0 end
    if type(w.bg) == "table" and type(w.bg[y + 1]) == "table" then bg = w.bg[y + 1][x + 1] or 0 end
    return fg, bg
end

local function snapGrid(w)
    -- salinan penuh fg+bg buat diff sesudah tes
    local out = {}
    for y = 0, 59 do
        local rowF, rowB = {}, {}
        for x = 0, 99 do
            local fg, bg = tileAt(w, x, y)
            rowF[x] = fg
            rowB[x] = bg
        end
        out[y] = { f = rowF, b = rowB }
    end
    return out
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
add("posisi aktor: " .. fmt(posX) .. ", " .. fmt(posY))
local punchEvery = (P.rules and P.rules.PUNCH_EVERY) or 0.22
add("PUNCH_EVERY game: " .. tostring(punchEvery))
local tryBreak, srcBreak = harvestFn("tryBreak")
add("tryBreak: " .. (tryBreak and ("KETEMU via " .. tostring(srcBreak)) or "TIDAK KETEMU"))

if not (world and posX and tryBreak) then
    add("PRASYARAT KURANG - tes dibatalkan. Pastikan di dalam world & ada block di samping.")
else
    -- tile pemain versi KOREKSI (dari bukti video RESTART-5: pos 49.449/35.999 -> tile 48/35)
    local px, py = math.floor(posX - 0.5), math.floor(posY - 0.5)
    add("tile pemain (koreksi -0.5): " .. tostring(px) .. ", " .. tostring(py)
        .. "  [floor mentah: " .. tostring(math.floor(posX)) .. ", " .. tostring(math.floor(posY)) .. "]")
    add("grid sekitar (fg id) [baris y, kolom x relatif ke tile koreksi]:")
    for dy = -1, 1 do
        local row = {}
        for dx = -2, 2 do
            local fg = tileAt(world, px + dx, py + dy)
            row[#row + 1] = tostring(fg)
        end
        add("  y" .. string.format("%+d", dy) .. ": " .. table.concat(row, " | "))
    end

    -- pilih target: utamakan SELEVEL badan (dy=0), lalu atas, lalu bawah
    local offs = { { 1, 0 }, { -1, 0 }, { 1, -1 }, { -1, -1 }, { 0, -1 }, { 2, 0 }, { -2, 0 }, { 1, 1 }, { -1, 1 }, { 0, 1 } }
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
        add("TARGET TIDAK ADA: tidak ada block yang bisa dihancurkan di sekitar pemain.")
        add("Berdiri TEPAT di samping Dirt/block (selevel badan), lalu jalankan ulang probe ini.")
    else
        add("TARGET (koordinat tabel): tile " .. tostring(T.x) .. ", " .. tostring(T.y) .. " layer=" .. T.layer
            .. " id=" .. tostring(T.id) .. " (" .. tostring(T.name) .. ") hits=" .. tostring(T.hits))
        add("PANGGILAN yang akan dipakai: tryBreak(" .. tostring(T.x + 1) .. ", " .. tostring(T.y + 1) .. ")  [offset +1]")
        local trees0 = snapTrees()
        local drops0 = snapDrops()
        local grid0 = snapGrid(world)
        add("snapshot awal: drops=" .. tostring(countPairs(drops0)) .. " trees=" .. tostring(countPairs(trees0)))

        local warnGui = nil
        pcall(function()
            warnGui = Instance.new("ScreenGui")
            warnGui.Name = "GCProbeWarn6"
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
            lb.Text = "TES BREAK +1 - JANGAN BERGERAK!"
            lb.Parent = warnGui
        end)
        add("TES mulai 3 detik lagi - JANGAN BERGERAK...")
        task.wait(3)

        local maxHits = math.min((T.hits or 3) + 3, 10)
        local changed = false
        local hitDone = 0
        local brokeAt = nil
        for i = 1, maxHits do
            hitDone = i
            local ok, err = pcall(tryBreak, T.x + 1, T.y + 1)
            add("  pukulan " .. tostring(i) .. ": pcall=" .. tostring(ok) .. (ok and "" or (" err=" .. tostring(err):sub(1, 120))))
            task.wait(punchEvery + 0.08)
            local fg, bg = tileAt(world, T.x, T.y)
            local nowId = (T.layer == "fg") and fg or bg
            add("    isi tile TARGET sesudahnya: fg=" .. tostring(fg) .. " bg=" .. tostring(bg))
            if nowId ~= T.id then changed = true; brokeAt = i; break end
        end

        task.wait(1.2) -- beri waktu drop muncul & server mengunci hasil
        local inv1 = snapInv()
        local drops1 = snapDrops()
        local trees1 = snapTrees()
        local grid1 = snapGrid(world)
        local fgF, bgF = tileAt(world, T.x, T.y)
        add("")
        add("--- HASIL ---")
        add("tile target akhir: fg=" .. tostring(fgF) .. " bg=" .. tostring(bgF) .. " (awal id " .. T.layer .. "=" .. tostring(T.id) .. ")")
        if brokeAt then add("pecah di pukulan ke-" .. tostring(brokeAt) .. " (hits item=" .. tostring(T.hits) .. ")") end
        -- diff SELURUH grid
        local diffs = {}
        for y = 0, 59 do
            for x = 0, 99 do
                local a, b = grid0[y], grid1[y]
                if a.f[x] ~= b.f[x] then diffs[#diffs + 1] = "fg (" .. tostring(x) .. "," .. tostring(y) .. "): " .. tostring(a.f[x]) .. "->" .. tostring(b.f[x]) end
                if a.b[x] ~= b.b[x] then diffs[#diffs + 1] = "bg (" .. tostring(x) .. "," .. tostring(y) .. "): " .. tostring(a.b[x]) .. "->" .. tostring(b.b[x]) end
                if #diffs >= 40 then break end
            end
            if #diffs >= 40 then break end
        end
        add("diff seluruh grid (" .. tostring(#diffs) .. " tile berubah):")
        if #diffs == 0 then add("  (tidak ada tile yang berubah)") end
        for _, d in ipairs(diffs) do add("  " .. d) end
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
        local newDrops = {}
        for k, d in pairs(drops1) do
            if not drops0[k] then newDrops[#newDrops + 1] = "uid=" .. tostring(d.uid) .. " id=" .. tostring(d.id) .. " n=" .. tostring(d.n) .. " @ " .. fmt(d.x) .. "," .. fmt(d.y) end
        end
        add("drop baru: " .. (#newDrops > 0 and table.concat(newDrops, " ; ") or "(tidak ada)"))
        add("pohon: " .. tostring(countPairs(trees0)) .. " -> " .. tostring(countPairs(trees1)))
        add("pukulan dilakukan: " .. tostring(hitDone))
        if changed then
            add("VONIS: TERBUKTI - tryBreak(tx+1, ty+1) memecahkan tile tabel (tx, ty). Offset +1 RESMI.")
        else
            add("VONIS: BELUM TERBUKTI - tile target tidak berubah. Cek diff grid di atas: tile mana yang berubah?")
        end
        if warnGui then pcall(function() warnGui:Destroy() end) end
        add("TES SELESAI - boleh bergerak lagi.")
    end
end

--------------------------------------------------------------------
add("")
add("=== SELESAI PROBE RESTART-6 ===")
add("Tempel SELURUH hasil ini ke chat (tombol SALIN di panel).")

--------------------------------------------------------------------
-- PANEL (sama seperti RESTART-1..5)
--------------------------------------------------------------------
local text = table.concat(P.lines, "\n")
pcall(function()
    if type(setclipboard) == "function" then setclipboard(text)
    elseif type(toclipboard) == "function" then toclipboard(text) end
end)

pcall(function()
    local gui = Instance.new("ScreenGui")
    gui.Name = "GCProbeRestart6"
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
    title.Text = "  PROBE RESTART-6 : KONFIRMASI OFFSET +1"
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

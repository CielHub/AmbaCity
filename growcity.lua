-- GrowCity v0.5.0 (Jalur Restart) — SELECT BEBAS (ASSIGN) + FARMER BEBAS SEED
-- v0.5.0: Gc.selectId naik kelas — item yang belum di slot cepat
-- di-ASSIGN otomatis (qb:assign(id, nil), terbukti R14: menimpa slot
-- aktif & langsung terpilih; ada verifikasi + 1x retry buat throttle
-- ±0,5 dtk). Farmer tidak lagi menolak seed yang belum assigned.
-- v0.4.0: Tab Farmer (gaya Farmer k.lua): panen pohon RIPE saja
-- (isRipe game, terbukti R13) -> collect drop dengan jalan melewati
-- (magnet) -> tanam ulang + tanam tile kosong berpijak di baris yang
-- sama. Siklus per-pohon; Farmer tetap jalan & pindai ulang berkala.
-- v0.3.0: navigasi horizontal presisi tile (Gc.moveTo) — jalan pakai
-- VIM dengan umpan balik posisi TileRenderer, berhenti di tengah tile
-- tujuan, lompat otomatis kalau terhalang tembok 1 tile (apex lompat
-- terukur 1,33 tile di R4). Tombol tesnya ada di Tab Tes Aksi.
-- Mesinnya sama persis dengan v0.1.0 yang TERBUKTI di dalam game
-- (Probe RESTART-1..11 + tes panel v0.1.0):
--   * Refs hidup via getgc: world (fg/bg 100x60), inventory, instans
--     Quickbar/TileRenderer/TreeRenderer/DropRenderer.
--   * Fungsi aksi dipanen dari upvalue tryUse: tryBreak/tryPlant/tryPlace.
--   * Koordinat aksi 1-BASED: tile tabel (tx,ty) dipanggil (tx+1, ty+1).
--     Baca grid 0-based: fg[y+1][x+1]. Tile pemain = floor(posisi - 0.5).
--   * Seleksi item: qb:step(1) putar index 1..4 + gerbang qb:selectedId().
--   * Gerak: VirtualInputManager SendKeyEvent (A/D/W/S/Space).
-- Yang BARU di v0.2.0: tampilan WindUI seperti AmbaHub/k.lua (window,
-- grup sidebar, tab, paragraf status, tombol, slider) — Tab Status
-- (data hidup), Tab Tes Aksi (break/tanam/taruh tile kanan via API),
-- Tab Setelan (2 slider yang benar-benar terhubung ke mesin).
-- Kalau WindUI gagal dimuat, script jatuh ke panel polos v0.1 (fallback).
-- Folder config in-game proyek ini: KzoyzCity.

local Gc = {}
Gc.version = "0.5.0"
Gc.alive = true
Gc.refs = {}
Gc.api = {}
Gc.log = {}
Gc.cfg = { punchExtraMs = 80, actionWaitMs = 800 }
Gc.ui = {}

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local VIM = game:GetService("VirtualInputManager")
local LP = Players.LocalPlayer
local Shared = RS:WaitForChild("Shared", 15)

local function logLine(s)
    s = tostring(s)
    Gc.log[#Gc.log + 1] = s
    if #Gc.log > 30 then table.remove(Gc.log, 1) end
    print("[GrowCity] " .. s)
    if Gc._setLog then pcall(Gc._setLog, s) end
end

--------------------------------------------------------------------
-- PENEMU REFS HIDUP (pola Probe RESTART, terbukti)
--------------------------------------------------------------------
local function scanGc()
    if type(getgc) ~= "function" then return nil end
    local ok, res = pcall(getgc, true)
    if ok and type(res) == "table" then return res end
    local ok2, res2 = pcall(getgc)
    if ok2 and type(res2) == "table" then return res2 end
    return nil
end

local function reqModule(nm)
    local m = Shared and Shared:FindFirstChild(nm)
    if not m then return nil end
    local ok, res = pcall(require, m)
    if ok and type(res) == "table" then return res end
    return nil
end

local function isInstOf(o, classTbl)
    if type(o) ~= "table" or not classTbl then return false end
    local mt = getmetatable(o)
    return type(mt) == "table" and (mt == classTbl or mt.__index == classTbl)
end

function Gc.refresh()
    local gc = scanGc()
    if not gc then logLine("getgc tidak tersedia!") return false end
    local R = Gc.refs
    R.itemDB = R.itemDB or reqModule("ItemDB")
    R.rules = R.rules or reqModule("BuildRules")
    R.qbClass = R.qbClass or reqModule("Quickbar")
    R.tileClass = R.tileClass or reqModule("TileRenderer")
    R.treeClass = R.treeClass or reqModule("TreeRenderer")
    R.dropClass = R.dropClass or reqModule("DropRenderer")

    R.world, R.inv, R.qb, R.tile, R.tree, R.drop = nil, nil, nil, nil, nil, nil
    local tryUseFn = nil
    for _, o in ipairs(gc) do
        local t = type(o)
        if t == "table" then
            if not R.world and type(o.fg) == "table" and type(o.bg) == "table" and o.w == 100 and o.h == 60 then
                R.world = o
            elseif not R.inv and type(o.counts) == "table" and type(o.order) == "table" then
                R.inv = o
            elseif not R.qb and isInstOf(o, R.qbClass) then
                R.qb = o
            elseif not R.tile and isInstOf(o, R.tileClass) then
                if type(o.localX) == "number" or type(o.lastLocalX) == "number" then R.tile = o end
            elseif not R.tree and isInstOf(o, R.treeClass) then
                R.tree = o
            elseif not R.drop and isInstOf(o, R.dropClass) then
                R.drop = o
            end
        elseif t == "function" and not tryUseFn then
            local okS, src = pcall(debug.info, o, "s")
            if okS and type(src) == "string" and src:find("GameClient", 1, true) then
                local okN, nm = pcall(debug.info, o, "n")
                if okN and nm == "tryUse" then tryUseFn = o end
            end
        end
    end

    if tryUseFn then
        local okU, ups = pcall(debug.getupvalues, tryUseFn)
        if okU and type(ups) == "table" then
            for _, v in pairs(ups) do
                if type(v) == "function" then
                    local okN, nm = pcall(debug.info, v, "n")
                    if okN and (nm == "tryBreak" or nm == "tryPlant" or nm == "tryPlace") then
                        Gc.api[nm] = v
                    end
                end
            end
        end
    end

    local okAll = R.world and R.inv and R.qb and Gc.api.tryBreak and Gc.api.tryPlant and Gc.api.tryPlace
    logLine("Refs: world=" .. (R.world and tostring(R.world.name) or "-")
        .. " inv=" .. (R.inv and "OK" or "-")
        .. " qb=" .. (R.qb and "OK" or "-")
        .. " tile=" .. (R.tile and "OK" or "-")
        .. " tree=" .. (R.tree and "OK" or "-")
        .. " drop=" .. (R.drop and "OK" or "-")
        .. " aksi=" .. ((Gc.api.tryBreak and Gc.api.tryPlant and Gc.api.tryPlace) and "OK" or "-"))
    return okAll and true or false
end

local function refsBroken()
    local R = Gc.refs
    if not (R.world and type(R.world.fg) == "table" and type(R.world.bg) == "table") then return true end
    if not (R.inv and type(R.inv.counts) == "table") then return true end
    if not R.qb then return true end
    if R.drop and type(R.drop.drops) ~= "table" then return true end
    if R.tree and type(R.tree.trees) ~= "table" then return true end
    return false
end

--------------------------------------------------------------------
-- API DASAR (semua pola TERBUKTI di probe restart)
--------------------------------------------------------------------
function Gc.pos()
    local inst = Gc.refs.tile
    if inst then
        local x = (type(inst.localX) == "number") and inst.localX or inst.lastLocalX
        local y = (type(inst.localY) == "number") and inst.localY or inst.lastLocalY
        if type(x) == "number" and type(y) == "number" then return x, y end
    end
    return nil, nil
end

function Gc.tile()
    local x, y = Gc.pos()
    if not x then return nil, nil end
    return math.floor(x - 0.5), math.floor(y - 0.5)
end

function Gc.tileAt(tx, ty)
    local w = Gc.refs.world
    if not w then return 0, 0 end
    local fg, bg = 0, 0
    if type(w.fg) == "table" and type(w.fg[ty + 1]) == "table" then fg = w.fg[ty + 1][tx + 1] or 0 end
    if type(w.bg) == "table" and type(w.bg[ty + 1]) == "table" then bg = w.bg[ty + 1][tx + 1] or 0 end
    return fg, bg
end

function Gc.itemEntry(id)
    local db = Gc.refs.itemDB
    if not db then return nil end
    local e = db[id] or db[tostring(id)]
    if type(e) == "table" then return e end
    return nil
end

function Gc.itemName(id)
    local e = Gc.itemEntry(id)
    return (e and e.name) or ("id" .. tostring(id))
end

function Gc.invCount(id)
    local inv = Gc.refs.inv
    if inv and inv.counts then return inv.counts[id] or inv.counts[tostring(id)] or 0 end
    return 0
end

function Gc.selectedId()
    local qb = Gc.refs.qb
    if qb and type(qb.selectedId) == "function" then
        local ok, res = pcall(qb.selectedId, qb)
        if ok then return res end
    end
    return nil
end

-- Assign item ke slot cepat (jalur tap backpack, terbukti R14):
-- qb:assign(id, nil) menimpa slot index aktif & langsung memilihnya.
-- Ada kemungkinan throttle ±0,5 dtk -> verifikasi + 1x retry.
function Gc.assignId(id)
    local qb = Gc.refs.qb
    local cls = Gc.refs.qbClass
    if not qb or not cls or type(cls.assign) ~= "function" then
        return false, "assign tidak tersedia"
    end
    if Gc.invCount(id) <= 0 then
        return false, "item " .. tostring(id) .. " tidak ada di inventory"
    end
    for attempt = 1, 2 do
        local ok, err = pcall(cls.assign, qb, id, nil)
        if not ok then return false, "assign error: " .. tostring(err) end
        task.wait(0.4)
        if Gc.selectedId() == id then return true end
        task.wait(0.6) -- jeda throttle sebelum percobaan kedua
    end
    return false, "assign tidak mengubah pilihan ke " .. tostring(id)
end

-- Pilih item APA PUN dari inventory: assigned -> step (R10/R11);
-- belum assigned -> assign dulu (R14), sesudahnya pasti terpilih.
function Gc.selectId(id)
    local qb = Gc.refs.qb
    if not qb then return false, "quickbar belum ketemu" end
    if Gc.selectedId() == id then return true end
    local assigned = rawget(qb, "assigned") or {}
    local found = false
    for i = 1, 4 do if assigned[i] == id then found = true break end end
    if not found then
        return Gc.assignId(id)
    end
    for _ = 1, 6 do
        local ok = pcall(qb.step, qb, 1)
        if not ok then return false, "step error" end
        task.wait(0.2)
        if Gc.selectedId() == id then return true end
    end
    return false, "selectedId tidak mencapai " .. tostring(id)
end

-- Cari id pertama di inventory (assigned atau tidak) yang cocok predikat.
function Gc.findInventory(pred)
    local inv = Gc.refs.inv
    if not inv or type(inv.order) ~= "table" then return Gc.findAssigned(pred) end
    for _, id in ipairs(inv.order) do
        local e = Gc.itemEntry(id)
        if e and Gc.invCount(id) > 0 and pred(e, id) then return id end
    end
    return nil
end

-- Cari id assigned pertama yang cocok dengan predikat (buat tombol tes).
function Gc.findAssigned(pred)
    local qb = Gc.refs.qb
    if not qb then return nil end
    local assigned = rawget(qb, "assigned") or {}
    for i = 1, 4 do
        local id = assigned[i]
        local e = id and Gc.itemEntry(id)
        if e and Gc.invCount(id) > 0 and pred(e, id) then return id end
    end
    return nil
end

function Gc.treeAt(tx, ty)
    -- rekaman pohon memakai koordinat 1-based (terbukti R10)
    local inst = Gc.refs.tree
    if inst and type(inst.trees) == "table" then
        for k, t in pairs(inst.trees) do
            if type(t) == "table" and t.x == tx + 1 and t.y == ty + 1 then return k, t end
        end
    end
    return nil, nil
end

-- Daftar semua pohon sebagai koordinat tabel: { {tx=, ty=, rec=}, ... }
function Gc.treesList()
    local out = {}
    local inst = Gc.refs.tree
    if inst and type(inst.trees) == "table" then
        for _, t in pairs(inst.trees) do
            if type(t) == "table" and type(t.x) == "number" and type(t.y) == "number" then
                out[#out + 1] = { tx = t.x - 1, ty = t.y - 1, rec = t }
            end
        end
    end
    return out
end

-- Ripe menurut GAME sendiri: TreeRenderer.isRipe(tree, os.time()) — R13.
function Gc.isRipe(rec)
    local cls = Gc.refs.treeClass
    if cls and type(cls.isRipe) == "function" and type(rec) == "table" then
        local ok, res = pcall(cls.isRipe, rec, os.time())
        if ok and type(res) == "boolean" then return res end
    end
    return nil
end

-- Pukul tile tabel (tx,ty) sampai isi berubah / pohon hilang. Terbukti R6.
function Gc.breakTile(tx, ty)
    local fn = Gc.api.tryBreak
    if not fn then return false, "tryBreak belum ketemu" end
    local fg0 = Gc.tileAt(tx, ty)
    local e = Gc.itemEntry(fg0)
    local _, tree0 = Gc.treeAt(tx, ty)
    local maxHits = 10
    if tree0 then maxHits = 25
    elseif e and e.hits and e.hits > 0 then maxHits = math.min(e.hits + 3, 12) end
    local every = (Gc.refs.rules and Gc.refs.rules.PUNCH_EVERY) or 0.22
    for _ = 1, maxHits do
        pcall(fn, tx + 1, ty + 1)
        task.wait(every + (Gc.cfg.punchExtraMs / 1000))
        local fgNow = Gc.tileAt(tx, ty)
        local _, treeNow = Gc.treeAt(tx, ty)
        if tree0 and not treeNow then return true end
        if not tree0 and fgNow ~= fg0 then return true end
    end
    return false, "tile tidak berubah sesudah " .. tostring(maxHits) .. " pukulan"
end

-- Tanam seed di tile tabel (tx,ty); seed dipilih via selectId (bebas). R10.
function Gc.plantTile(tx, ty, seedId)
    local fn = Gc.api.tryPlant
    if not fn then return false, "tryPlant belum ketemu" end
    local okSel, errSel = Gc.selectId(seedId)
    if not okSel then return false, errSel end
    local ok, err = pcall(fn, tx + 1, ty + 1)
    if not ok then return false, tostring(err) end
    task.wait(Gc.cfg.actionWaitMs / 1000)
    local fgNow = Gc.tileAt(tx, ty)
    local _, treeNow = Gc.treeAt(tx, ty)
    if fgNow == seedId or treeNow then return true end
    return false, "pohon tidak muncul di target"
end

-- Taruh block di tile tabel (tx,ty); block dipilih via selectId (bebas). R11.
function Gc.placeTile(tx, ty, id)
    local fn = Gc.api.tryPlace
    if not fn then return false, "tryPlace belum ketemu" end
    local okSel, errSel = Gc.selectId(id)
    if not okSel then return false, errSel end
    local ok, err = pcall(fn, tx + 1, ty + 1)
    if not ok then return false, tostring(err) end
    task.wait(math.max(0.3, Gc.cfg.actionWaitMs / 1000 - 0.2))
    local fgNow, bgNow = Gc.tileAt(tx, ty)
    if fgNow == id or bgNow == id then return true end
    return false, "block tidak muncul di target"
end

--------------------------------------------------------------------
-- GERAK (VIM, terbukti R4)
--------------------------------------------------------------------
local KEYMAP = { A = Enum.KeyCode.A, D = Enum.KeyCode.D, W = Enum.KeyCode.W, S = Enum.KeyCode.S, Space = Enum.KeyCode.Space }

-- Manajemen tombol tahan: satu arah pada satu waktu, selalu dilepas.
local heldKeyName = nil
local function pressKey(name)
    if heldKeyName == name then return end
    if heldKeyName then
        local old = KEYMAP[heldKeyName]
        if old then pcall(function() VIM:SendKeyEvent(false, old, false, game) end) end
        heldKeyName = nil
    end
    local kc = KEYMAP[name]
    if not kc then return end
    pcall(function() VIM:SendKeyEvent(true, kc, false, game) end)
    heldKeyName = name
end
local function releaseKey()
    if heldKeyName then
        local kc = KEYMAP[heldKeyName]
        if kc then pcall(function() VIM:SendKeyEvent(false, kc, false, game) end) end
        heldKeyName = nil
    end
end
Gc._releaseKey = releaseKey

function Gc.holdKey(keyName, seconds)
    if not KEYMAP[keyName] then return false end
    pressKey(keyName)
    task.wait(seconds or 0.3)
    releaseKey()
    return true
end

function Gc.jump()
    return Gc.holdKey("Space", 0.15)
end

--------------------------------------------------------------------
-- NAVIGASI moveTo (horizontal presisi tile; lompat rintangan 1 tile)
-- Tile tx menempati posisi x di [tx+0.5, tx+1.5) -> target tengah
-- tx+1.0, toleransi berhenti 0.25 tile. Deteksi macet: posisi nyaris
-- tidak berubah 0.35 dtk sambil tombol ditahan -> lompat (maks 6x).
--------------------------------------------------------------------
Gc.navCancel = false
function Gc.stopMove()
    Gc.navCancel = true
    releaseKey()
end

function Gc.moveTo(tx, timeout)
    Gc.navCancel = false
    local px0 = Gc.pos()
    if not px0 then return false, "posisi belum terbaca" end
    local target = tx + 1.0
    local dist = math.abs(target - px0)
    local deadline = os.clock() + (timeout or (dist / 5 + 3))
    local lastX, stuckT, jumps = px0, 0, 0
    while Gc.alive and not Gc.navCancel and os.clock() < deadline do
        local px = Gc.pos()
        if px then
            local dx = target - px
            if math.abs(dx) <= 0.25 then
                releaseKey()
                return true
            end
            pressKey(dx > 0 and "D" or "A")
            if math.abs(px - lastX) < 0.02 then
                stuckT = stuckT + 0.05
                if stuckT >= 0.35 then
                    stuckT = 0
                    jumps = jumps + 1
                    if jumps > 6 then
                        releaseKey()
                        return false, "terhalang (sudah lompat 6x)"
                    end
                    pcall(function() VIM:SendKeyEvent(true, Enum.KeyCode.Space, false, game) end)
                    task.wait(0.15)
                    pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.Space, false, game) end)
                end
            else
                stuckT = 0
            end
            lastX = px
        end
        task.wait(0.05)
    end
    releaseKey()
    if Gc.navCancel then return false, "dibatalkan" end
    local ctxNow = Gc.tile()
    if ctxNow == tx then return true end
    return false, "timeout sebelum sampai"
end

--------------------------------------------------------------------
-- FARMER (v0.4) — per baris tempat berdiri, siklus per-pohon:
-- panen ripe -> collect drop (jalan melewati) -> tanam ulang.
-- Sesudah putaran: tanam tile kosong berpijak lain di baris yang sama,
-- lalu tunggu & pindai ulang selama toggle masih nyala.
--------------------------------------------------------------------
Gc.farmer = {
    running = false,
    seedId = nil,
    harvest = true,
    plant = true,
    collect = true,
    harvestMs = 600,
    plantMs = 600,
    status = "-",
    nHarvest = 0,
    nPlant = 0,
}
local F = Gc.farmer

local function fStatus(s)
    F.status = s
    logLine("Farmer: " .. s)
end

-- Berdiri di samping tile (tx): coba kiri dulu / kanan dulu sesuai posisi.
local function approachTile(tx)
    local myTx = Gc.tile()
    if not myTx then return false end
    if math.abs(myTx - tx) <= 1 then return true end
    local first, second = tx - 1, tx + 1
    if myTx > tx then first, second = tx + 1, tx - 1 end
    if Gc.moveTo(first) then return true end
    if not F.running then return false end
    if Gc.moveTo(second) then return true end
    return false
end

local function dropsNear(cx, cy, radius)
    local out = {}
    local inst = Gc.refs.drop
    if inst and type(inst.drops) == "table" then
        for _, d in pairs(inst.drops) do
            if type(d) == "table" and type(d.x) == "number" and type(d.y) == "number" then
                if math.abs(d.x - (cx + 0.5)) <= radius and math.abs(d.y - (cy + 0.5)) <= 2 then
                    out[#out + 1] = d
                end
            end
        end
    end
    return out
end

local function collectAround(tx, ty)
    local drops = dropsNear(tx, ty, 3)
    for _, d in ipairs(drops) do
        if not F.running then return end
        local dtx = math.floor(d.x - 0.5)
        if Gc.tile() ~= dtx then Gc.moveTo(dtx) end
        task.wait(0.25)
    end
end

function Gc.startFarmer()
    if F.running then return end
    if not (Gc.refs.world and Gc.refs.tree and Gc.api.tryBreak) then
        fStatus("refs belum lengkap — tunggu terhubung dulu")
        return
    end
    if F.plant then
        if not F.seedId then
            fStatus("pilih dulu seed untuk ditanam")
            if Gc.ui.farmerToggle then pcall(function() Gc.ui.farmerToggle:SetValue(false) end) end
            return
        end
        if Gc.invCount(F.seedId) <= 0 then
            fStatus("stok seed " .. tostring(F.seedId) .. " habis — Farmer berhenti")
            if Gc.ui.farmerToggle then pcall(function() Gc.ui.farmerToggle:SetValue(false) end) end
            return
        end
        -- Seed bebas: assign otomatis kalau belum di slot cepat (R14).
        local okSel, errSel = Gc.selectId(F.seedId)
        if not okSel then
            fStatus("gagal memilih seed: " .. tostring(errSel))
            if Gc.ui.farmerToggle then pcall(function() Gc.ui.farmerToggle:SetValue(false) end) end
            return
        end
        fStatus("seed " .. tostring(F.seedId) .. " " .. Gc.itemName(F.seedId) .. " siap di slot cepat")
    end
    F.running = true
    fStatus("mulai...")
    task.spawn(function()
        while F.running and Gc.alive do
            local _, myTy = Gc.tile()
            if not myTy then
                fStatus("posisi belum terbaca, tunggu...")
                task.wait(2)
            else
                local didWork = false
                -- 1) PANEN pohon ripe di baris ini, per-pohon
                if F.harvest then
                    local ripe = {}
                    for _, t in ipairs(Gc.treesList()) do
                        if t.ty == myTy and Gc.isRipe(t.rec) == true then ripe[#ripe + 1] = t end
                    end
                    local myTx = Gc.tile()
                    table.sort(ripe, function(a, b) return math.abs(a.tx - (myTx or 0)) < math.abs(b.tx - (myTx or 0)) end)
                    for _, t in ipairs(ripe) do
                        if not F.running then break end
                        fStatus("jalan ke pohon ripe di " .. tostring(t.tx) .. "," .. tostring(t.ty))
                        if approachTile(t.tx) then
                            if Gc.selectedId() ~= 18 then Gc.selectId(18) end
                            fStatus("panen pohon " .. tostring(t.rec.id) .. " di " .. tostring(t.tx) .. "," .. tostring(t.ty))
                            local okH = Gc.breakTile(t.tx, t.ty)
                            if okH then
                                F.nHarvest = F.nHarvest + 1
                                didWork = true
                                task.wait(F.harvestMs / 1000)
                                if F.collect and F.running then
                                    fStatus("collect drop di sekitar " .. tostring(t.tx))
                                    collectAround(t.tx, t.ty)
                                end
                                if F.plant and F.running and Gc.invCount(F.seedId) > 0 then
                                    local fgNow = Gc.tileAt(t.tx, t.ty)
                                    if fgNow == 0 then
                                        fStatus("tanam ulang " .. tostring(F.seedId) .. " di " .. tostring(t.tx) .. "," .. tostring(t.ty))
                                        local okP = Gc.plantTile(t.tx, t.ty, F.seedId)
                                        if okP then F.nPlant = F.nPlant + 1 end
                                        task.wait(F.plantMs / 1000)
                                    end
                                end
                            else
                                fStatus("panen gagal di " .. tostring(t.tx) .. "," .. tostring(t.ty) .. " — lanjut")
                                task.wait(0.5)
                            end
                        else
                            fStatus("pohon di " .. tostring(t.tx) .. " tidak terjangkau — lewati")
                        end
                    end
                end
                -- 2) TANAM tile kosong berpijak lain di baris ini
                if F.running and F.plant and F.seedId and Gc.invCount(F.seedId) > 0 then
                    local myTx2 = Gc.tile()
                    local empties = {}
                    for tx = 0, 99 do
                        local fgE = Gc.tileAt(tx, myTy)
                        if fgE == 0 then
                            local fgBelow = Gc.tileAt(tx, myTy + 1)
                            local _, treeThere = Gc.treeAt(tx, myTy)
                            if fgBelow ~= 0 and not treeThere then empties[#empties + 1] = tx end
                        end
                    end
                    table.sort(empties, function(a, b) return math.abs(a - (myTx2 or 0)) < math.abs(b - (myTx2 or 0)) end)
                    for _, tx in ipairs(empties) do
                        if not F.running then break end
                        if Gc.invCount(F.seedId) <= 0 then
                            fStatus("stok seed habis")
                            break
                        end
                        if approachTile(tx) then
                            fStatus("tanam " .. tostring(F.seedId) .. " di lahan kosong " .. tostring(tx) .. "," .. tostring(myTy))
                            local okP = Gc.plantTile(tx, myTy, F.seedId)
                            if okP then
                                F.nPlant = F.nPlant + 1
                                didWork = true
                            end
                            task.wait(F.plantMs / 1000)
                        end
                    end
                end
                if F.running and not didWork then
                    fStatus("tidak ada pohon ripe — menunggu & pindai ulang (panen " .. tostring(F.nHarvest) .. ", tanam " .. tostring(F.nPlant) .. ")")
                    local w = 0
                    while F.running and w < 5 do task.wait(1) w = w + 1 end
                elseif F.running then
                    fStatus("putaran selesai (panen " .. tostring(F.nHarvest) .. ", tanam " .. tostring(F.nPlant) .. ") — pindai ulang")
                    task.wait(1)
                end
            end
        end
        fStatus("berhenti (panen " .. tostring(F.nHarvest) .. ", tanam " .. tostring(F.nPlant) .. ")")
    end)
end

function Gc.stopFarmer()
    if not F.running then return end
    F.running = false
    Gc.stopMove()
end

--------------------------------------------------------------------
-- TEKS STATUS (dipakai WindUI & panel fallback)
--------------------------------------------------------------------
local function fmtN(n)
    if type(n) ~= "number" then return "?" end
    return string.format("%.2f", n)
end

local function statusText()
    local R = Gc.refs
    local lines = {}
    local function yn(v) return v and "OK" or "--" end
    lines[#lines + 1] = "World : " .. (R.world and tostring(R.world.name) or "-")
    lines[#lines + 1] = "Refs  : World " .. yn(R.world) .. " | Inv " .. yn(R.inv) .. " | QB " .. yn(R.qb)
        .. " | Aksi " .. yn(Gc.api.tryBreak and Gc.api.tryPlant and Gc.api.tryPlace)
    lines[#lines + 1] = "        Tile " .. yn(R.tile) .. " | Pohon " .. yn(R.tree) .. " | Drop " .. yn(R.drop)
    local px, py = Gc.pos()
    local tx, ty = Gc.tile()
    lines[#lines + 1] = "Pos   : " .. fmtN(px) .. ", " .. fmtN(py) .. "   Tile: " .. tostring(tx) .. ", " .. tostring(ty)
    local sel = Gc.selectedId()
    local qb = R.qb
    lines[#lines + 1] = "Pilih : [" .. tostring(qb and rawget(qb, "index")) .. "] " .. tostring(sel) .. " " .. (sel and Gc.itemName(sel) or "")
    if tx then
        local fgR = Gc.tileAt(tx + 1, ty)
        local fgB = Gc.tileAt(tx, ty + 1)
        lines[#lines + 1] = "Kanan : fg=" .. tostring(fgR) .. " " .. (fgR ~= 0 and Gc.itemName(fgR) or "")
        lines[#lines + 1] = "Bawah : fg=" .. tostring(fgB) .. " " .. (fgB ~= 0 and Gc.itemName(fgB) or "")
    end
    local nTree, nDrop, nearDrop = 0, 0, nil
    if R.tree and type(R.tree.trees) == "table" then for _ in pairs(R.tree.trees) do nTree = nTree + 1 end end
    if R.drop and type(R.drop.drops) == "table" then
        for _, d in pairs(R.drop.drops) do
            if type(d) == "table" then
                nDrop = nDrop + 1
                if px and type(d.x) == "number" and type(d.y) == "number" then
                    local dist = math.sqrt((d.x - px) ^ 2 + (d.y - py) ^ 2)
                    if not nearDrop or dist < nearDrop.dist then nearDrop = { id = d.id, dist = dist } end
                end
            end
        end
    end
    lines[#lines + 1] = "Pohon : " .. tostring(nTree) .. "   Drop: " .. tostring(nDrop)
        .. (nearDrop and (" (terdekat id " .. tostring(nearDrop.id) .. ", " .. fmtN(nearDrop.dist) .. " tile)") or "")
    lines[#lines + 1] = "Stok  : Seed15=" .. tostring(Gc.invCount(15)) .. " | Dirt=" .. tostring(Gc.invCount(2))
        .. " | CaveBG=" .. tostring(Gc.invCount(14)) .. " | Seed3=" .. tostring(Gc.invCount(3))
    return table.concat(lines, "\n")
end

--------------------------------------------------------------------
-- UI: WINDUI (utama) / PANEL POLOS (fallback)
--------------------------------------------------------------------
local Window = nil
local fallbackGui, fallbackLabel = nil, nil

local function safeUi(fn)
    local ok, err = pcall(fn)
    if not ok then warn("[GrowCity] UI error: " .. tostring(err)) end
end

local function setTestResult(s)
    if Gc.ui.testResult then pcall(function() Gc.ui.testResult:SetDesc(tostring(s)) end) end
    logLine("Tes: " .. tostring(s))
end

local function buildWindUI(WindUI)
    Window = WindUI:CreateWindow({
        Title = "GrowCity",
        Icon = "sprout",
        Author = "v" .. Gc.version .. " | Restart",
        Folder = "KzoyzCity",
        Size = UDim2.fromOffset(640, 380),
        Theme = "Dark",
        Transparent = true,
        SideBarWidth = 150,
        ToggleKey = Enum.KeyCode.Insert,
    })
    pcall(function()
        Window:EditOpenButton({ Title = "GrowCity", Icon = "sprout", Draggable = true, OnlyMobile = false })
    end)
    Gc.ui.window = Window

    local groups = {}
    for _, g in ipairs({
        { key = "farm", title = "Farming", icon = "sprout", opened = true },
        { key = "setel", title = "Setelan", icon = "settings" },
    }) do
        local ok, sec = pcall(function() return Window:Section({ Title = g.title, Icon = g.icon, Opened = g.opened == true }) end)
        if ok and type(sec) == "table" and type(sec.Tab) == "function" then groups[g.key] = sec end
    end
    local function makeTab(title, icon, group)
        local parent = (group and groups[group]) or Window
        local ok, tab = pcall(function() return parent:Tab({ Title = title, Icon = icon }) end)
        if ok and tab then return tab end
        return Window:Tab({ Title = title })
    end
    local function box(tab, title, opened)
        local ok, sec = pcall(function()
            return tab:Section({ Title = title, Box = true, BoxBorder = true, Opened = opened == true })
        end)
        if ok and type(sec) == "table" and type(sec.Toggle) == "function" then return sec end
        pcall(function() tab:Section({ Title = title }) end)
        return tab
    end
    local function notify(title, content)
        pcall(function() WindUI:Notify({ Title = title, Content = content, Duration = 3, Icon = "info" }) end)
    end
    Gc.ui.notify = notify

    -- TAB STATUS ------------------------------------------------------------
    local statusTab = makeTab("Status", "activity", "farm")
    safeUi(function()
        Gc.ui.status = statusTab:Paragraph({ Title = "Status", Desc = "Menghubungkan..." })
    end)
    safeUi(function()
        Gc.ui.logPar = statusTab:Paragraph({ Title = "Log", Desc = "-" })
    end)
    Gc._setLog = function(s)
        if Gc.ui.logPar then pcall(function() Gc.ui.logPar:SetDesc(s) end) end
    end
    safeUi(function()
        statusTab:Button({
            Title = "Scan Ulang Refs",
            Desc = "Cari ulang world / inventory / quickbar / fungsi aksi",
            Callback = function()
                logLine("Rescan manual...")
                local okAll = Gc.refresh()
                notify("GrowCity", okAll and "Refs lengkap." or "Refs belum lengkap, coba lagi sesudah masuk world.")
            end,
        })
    end)
    safeUi(function()
        statusTab:Button({
            Title = "Tutup Script",
            Desc = "Unload GrowCity (window + semua loop berhenti)",
            Callback = function() Gc.unload() end,
        })
    end)

    -- TAB TES AKSI ----------------------------------------------------------
    local testTab = makeTab("Tes Aksi", "flask-conical", "farm")
    safeUi(function()
        testTab:Paragraph({
            Title = "Cara Pakai",
            Desc = "Berdiri di tanah datar. Semua tombol bekerja di TILE KANAN karakter (tile pemain +1, 0) memakai API yang sudah terbukti di probe restart.",
        })
    end)
    safeUi(function()
        Gc.ui.testResult = testTab:Paragraph({ Title = "Hasil Tes", Desc = "-" })
    end)
    local function rightTile()
        local tx, ty = Gc.tile()
        if not tx then return nil end
        return tx + 1, ty
    end
    safeUi(function()
        testTab:Button({
            Title = "Pecahkan Tile Kanan",
            Desc = "breakTile di tile kanan (pukulan = hits item)",
            Callback = function()
                local tx, ty = rightTile()
                if not tx then setTestResult("posisi belum terbaca") return end
                local fg = Gc.tileAt(tx, ty)
                setTestResult("memukul tile " .. tostring(tx) .. "," .. tostring(ty) .. " (fg=" .. tostring(fg) .. ")...")
                local ok, err = Gc.breakTile(tx, ty)
                setTestResult(ok and ("BERHASIL: tile " .. tostring(tx) .. "," .. tostring(ty) .. " pecah") or ("GAGAL: " .. tostring(err)))
            end,
        })
    end)
    safeUi(function()
        testTab:Button({
            Title = "Tanam Seed di Tile Kanan",
            Desc = "Seed pertama yang berstok di inventory (selectId bebas: step/assign + tryPlant)",
            Callback = function()
                local tx, ty = rightTile()
                if not tx then setTestResult("posisi belum terbaca") return end
                local seedId = Gc.findInventory(function(e) return e.kind == "seed" end)
                if not seedId then setTestResult("tidak ada seed berstok di inventory") return end
                setTestResult("menanam seed " .. tostring(seedId) .. " di " .. tostring(tx) .. "," .. tostring(ty) .. "...")
                local ok, err = Gc.plantTile(tx, ty, seedId)
                setTestResult(ok and ("BERHASIL: seed " .. tostring(seedId) .. " tertanam") or ("GAGAL: " .. tostring(err)))
            end,
        })
    end)
    safeUi(function()
        testTab:Button({
            Title = "Taruh Block di Tile Kanan",
            Desc = "Block foreground pertama yang berstok di inventory (selectId bebas: step/assign + tryPlace)",
            Callback = function()
                local tx, ty = rightTile()
                if not tx then setTestResult("posisi belum terbaca") return end
                local blkId = Gc.findInventory(function(e) return e.kind ~= "seed" and e.kind ~= "tool" and e.background ~= true end)
                if not blkId then setTestResult("tidak ada block fg berstok di inventory") return end
                setTestResult("menaruh block " .. tostring(blkId) .. " di " .. tostring(tx) .. "," .. tostring(ty) .. "...")
                local ok, err = Gc.placeTile(tx, ty, blkId)
                setTestResult(ok and ("BERHASIL: block " .. tostring(blkId) .. " terpasang") or ("GAGAL: " .. tostring(err)))
            end,
        })
    end)

    safeUi(function()
        testTab:Button({
            Title = "Jalan 5 Tile ke Kanan",
            Desc = "Tes moveTo: berhenti pas di tile +5 (lompat kalau terhalang 1 tile)",
            Callback = function()
                local tx, ty = Gc.tile()
                if not tx then setTestResult("posisi belum terbaca") return end
                setTestResult("jalan ke tile " .. tostring(tx + 5) .. "...")
                task.spawn(function()
                    local ok, err = Gc.moveTo(tx + 5)
                    local nowTx = Gc.tile()
                    setTestResult(ok and ("BERHASIL: berhenti di tile " .. tostring(nowTx) .. " (target " .. tostring(tx + 5) .. ")")
                        or ("GAGAL jalan: " .. tostring(err) .. " (berhenti di " .. tostring(nowTx) .. ")"))
                end)
            end,
        })
    end)
    safeUi(function()
        testTab:Button({
            Title = "Jalan 5 Tile ke Kiri",
            Desc = "Tes moveTo: berhenti pas di tile -5",
            Callback = function()
                local tx, ty = Gc.tile()
                if not tx then setTestResult("posisi belum terbaca") return end
                setTestResult("jalan ke tile " .. tostring(tx - 5) .. "...")
                task.spawn(function()
                    local ok, err = Gc.moveTo(tx - 5)
                    local nowTx = Gc.tile()
                    setTestResult(ok and ("BERHASIL: berhenti di tile " .. tostring(nowTx) .. " (target " .. tostring(tx - 5) .. ")")
                        or ("GAGAL jalan: " .. tostring(err) .. " (berhenti di " .. tostring(nowTx) .. ")"))
                end)
            end,
        })
    end)
    safeUi(function()
        testTab:Button({
            Title = "Berhenti Jalan",
            Desc = "Batalkan moveTo yang sedang jalan + lepas semua tombol",
            Callback = function()
                Gc.stopMove()
                setTestResult("navigasi dibatalkan")
            end,
        })
    end)

    -- TAB FARMER ------------------------------------------------------------
    local farmerTab = makeTab("Farmer", "tractor", "farm")
    local fBoxCtl = box(farmerTab, "Kontrol", true)
    local fBoxSeed = box(farmerTab, "Seed", true)
    local fBoxSpeed = box(farmerTab, "Kecepatan", false)
    safeUi(function()
        Gc.ui.farmerStatus = farmerTab:Paragraph({ Title = "Status Farmer", Desc = "-" })
    end)
    safeUi(function()
        Gc.ui.farmerToggle = fBoxCtl:Toggle({
            Title = "Jalankan Farmer",
            Desc = "Panen pohon siap & tanam seed otomatis (baris tempat berdiri)",
            Value = false,
            Callback = function(on)
                if on then Gc.startFarmer() else Gc.stopFarmer() end
            end,
        })
    end)
    safeUi(function()
        fBoxCtl:Toggle({
            Title = "Auto Harvest",
            Desc = "Hanya pohon yang sudah siap (ripe)",
            Value = F.harvest,
            Callback = function(on) F.harvest = on end,
        })
    end)
    safeUi(function()
        fBoxCtl:Toggle({
            Title = "Auto Plant",
            Desc = "Tanam ulang bekas panen + tile kosong berpijak di baris yang sama",
            Value = F.plant,
            Callback = function(on) F.plant = on end,
        })
    end)
    safeUi(function()
        fBoxCtl:Toggle({
            Title = "Auto Collect",
            Desc = "Jalan melewati drop sesudah panen (magnet)",
            Value = F.collect,
            Callback = function(on) F.collect = on end,
        })
    end)
    safeUi(function()
        Gc.ui.seedDropdown = fBoxSeed:Dropdown({
            Title = "Seed untuk ditanam",
            Desc = "Hanya seed yang ada di inventori",
            Values = { "(memuat...)" },
            Callback = function(opt)
                local id = tonumber(string.match(opt or "", "%[(%d+)%]$"))
                if id then
                    F.seedId = id
                    logLine("Farmer: seed dipilih " .. tostring(id) .. " " .. Gc.itemName(id))
                end
            end,
        })
    end)
    safeUi(function()
        fBoxSeed:Button({
            Title = "Refresh daftar seed",
            Callback = function()
                if Gc.populateSeeds then Gc.populateSeeds() end
            end,
        })
    end)
    safeUi(function()
        fBoxSpeed:Slider({
            Title = "Speed Harvest (ms)",
            Desc = "Jeda setelah tiap panen",
            Step = 10,
            Value = { Min = 140, Max = 2000, Default = F.harvestMs },
            Callback = function(v)
                v = tonumber(v)
                if v then F.harvestMs = math.floor(v) end
            end,
        })
    end)
    safeUi(function()
        fBoxSpeed:Slider({
            Title = "Speed Plant (ms)",
            Desc = "Jeda setelah tiap tanam seed",
            Step = 10,
            Value = { Min = 140, Max = 2000, Default = F.plantMs },
            Callback = function(v)
                v = tonumber(v)
                if v then F.plantMs = math.floor(v) end
            end,
        })
    end)

    -- TAB SETELAN -----------------------------------------------------------
    local setTab = makeTab("Setelan", "settings", "setel")
    safeUi(function()
        setTab:Slider({
            Title = "Jeda Ekstra Pukulan (ms)",
            Desc = "Ditambahkan di atas PUNCH_EVERY game saat breakTile",
            Step = 10,
            Value = { Min = 0, Max = 300, Default = Gc.cfg.punchExtraMs },
            Callback = function(v)
                v = tonumber(v)
                if v then Gc.cfg.punchExtraMs = v end
            end,
        })
    end)
    safeUi(function()
        setTab:Slider({
            Title = "Jeda Verifikasi Aksi (ms)",
            Desc = "Waktu tunggu sesudah tanam/taruh sebelum hasil dicek",
            Step = 50,
            Value = { Min = 300, Max = 2000, Default = Gc.cfg.actionWaitMs },
            Callback = function(v)
                v = tonumber(v)
                if v then Gc.cfg.actionWaitMs = v end
            end,
        })
    end)
    safeUi(function()
        setTab:Paragraph({
            Title = "Info",
            Desc = "GrowCity v" .. Gc.version .. " (jalur restart). Mesin: refs getgc + tryUse. UI: WindUI (gaya AmbaHub). Fitur farming menyusul di atas inti ini.",
        })
    end)
end

local function buildFallbackPanel()
    local parent = nil
    if type(gethui) == "function" then pcall(function() parent = gethui() end) end
    if not parent then parent = LP:WaitForChild("PlayerGui") end
    local old = parent:FindFirstChild("GrowCityPanel")
    if old then old:Destroy() end
    fallbackGui = Instance.new("ScreenGui")
    fallbackGui.Name = "GrowCityPanel"
    fallbackGui.ResetOnSpawn = false
    fallbackGui.Parent = parent
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 360, 0, 230)
    frame.Position = UDim2.new(0, 12, 0, 90)
    frame.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
    frame.BorderSizePixel = 1
    frame.Parent = fallbackGui
    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -46, 0, 30)
    title.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
    title.TextColor3 = Color3.fromRGB(255, 220, 120)
    title.Font = Enum.Font.Code
    title.TextSize = 15
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Text = "  GrowCity v" .. Gc.version .. " (fallback)"
    title.Parent = frame
    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 38, 0, 26)
    closeBtn.Position = UDim2.new(1, -40, 0, 2)
    closeBtn.BackgroundColor3 = Color3.fromRGB(120, 40, 40)
    closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    closeBtn.Font = Enum.Font.Code
    closeBtn.TextSize = 11
    closeBtn.Text = "X"
    closeBtn.Parent = frame
    closeBtn.MouseButton1Click:Connect(function() Gc.unload() end)
    fallbackLabel = Instance.new("TextLabel")
    fallbackLabel.Size = UDim2.new(1, -12, 1, -42)
    fallbackLabel.Position = UDim2.new(0, 6, 0, 36)
    fallbackLabel.BackgroundTransparency = 1
    fallbackLabel.TextColor3 = Color3.fromRGB(220, 220, 220)
    fallbackLabel.Font = Enum.Font.Code
    fallbackLabel.TextSize = 13
    fallbackLabel.TextXAlignment = Enum.TextXAlignment.Left
    fallbackLabel.TextYAlignment = Enum.TextYAlignment.Top
    fallbackLabel.Text = "Menghubungkan (WindUI gagal dimuat)..."
    fallbackLabel.Parent = frame
    Gc._setLog = function(s) logLineSilent(s) end
end

function logLineSilent(_) end

-- Isi dropdown seed Farmer dari inventory (seed yang berstok saja).
function Gc.populateSeeds()
    local dd = Gc.ui.seedDropdown
    if not dd then return end
    local values = {}
    local inv = Gc.refs.inv
    if inv and inv.order then
        for _, id in ipairs(inv.order) do
            local e = Gc.itemEntry(id)
            if e and e.kind == "seed" and Gc.invCount(id) > 0 then
                values[#values + 1] = tostring(e.name) .. " [" .. tostring(id) .. "]"
            end
        end
    end
    if #values == 0 then values = { "(tidak ada seed)" } end
    local ok = pcall(function() dd:Refresh(values) end)
    if not ok then
        pcall(function() dd:SetValues(values) end)
    end
    logLine("Daftar seed Farmer diperbarui (" .. tostring(#values) .. " pilihan)")
end

function Gc.unload()
    Gc.alive = false
    Gc.stopFarmer()
    Gc.stopMove()
    if Window then pcall(function() Window:Destroy() end) Window = nil end
    if fallbackGui then pcall(function() fallbackGui:Destroy() end) fallbackGui = nil end
    local genv = (getgenv and getgenv()) or _G
    if genv.GrowCity == Gc then genv.GrowCity = nil end
    print("[GrowCity] unload")
end

--------------------------------------------------------------------
-- BOOT
--------------------------------------------------------------------
local genv = (getgenv and getgenv()) or _G
if genv.GrowCity and genv.GrowCity.unload then pcall(genv.GrowCity.unload) end
genv.GrowCity = Gc

local windOk, WindUI = false, nil
do
    local ok, res = pcall(function()
        return loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()
    end)
    if ok and type(res) == "table" and type(res.CreateWindow) == "function" then
        windOk, WindUI = true, res
    end
end

if windOk then
    local okBuild = pcall(buildWindUI, WindUI)
    if not okBuild then
        warn("[GrowCity] WindUI gagal dibangun — pakai panel fallback")
        buildFallbackPanel()
    end
else
    warn("[GrowCity] WindUI gagal dimuat — pakai panel fallback")
    buildFallbackPanel()
end

logLine("Boot GrowCity v" .. Gc.version .. " (restart core, UI " .. (windOk and "WindUI" or "fallback") .. ")")

task.spawn(function()
    local tries = 0
    while Gc.alive and tries < 30 do
        if Gc.refresh() then break end
        tries = tries + 1
        task.wait(1)
    end
    if Gc.refs.world then
        logLine("Terhubung. Status hidup.")
        if Gc.populateSeeds then Gc.populateSeeds() end
        if Gc.ui.notify then Gc.ui.notify("GrowCity", "Terhubung ke " .. tostring(Gc.refs.world.name) .. " — semua refs OK.") end
    else
        logLine("Refs belum lengkap — pakai tombol Scan Ulang sesudah masuk world.")
    end
end)

task.spawn(function()
    local watch = 0
    while Gc.alive do
        local ok, txt = pcall(statusText)
        if ok then
            if Gc.ui.status then pcall(function() Gc.ui.status:SetDesc(txt) end) end
            if fallbackLabel and fallbackGui and fallbackGui.Parent then fallbackLabel.Text = txt end
        end
        if Gc.ui.farmerStatus then
            local fTxt = F.status .. " | Panen: " .. tostring(F.nHarvest) .. " | Tanam: " .. tostring(F.nPlant)
                .. " | Seed: " .. (F.seedId and (tostring(F.seedId) .. " " .. Gc.itemName(F.seedId) .. " (stok " .. tostring(Gc.invCount(F.seedId)) .. ")") or "-")
            pcall(function() Gc.ui.farmerStatus:SetDesc(fTxt) end)
        end
        watch = watch + 1
        if watch >= 6 then
            watch = 0
            if refsBroken() then
                logLine("Refs putus — rescan...")
                Gc.refresh()
            end
        end
        task.wait(0.5)
    end
end)

return Gc

-- GrowCity v0.7.0 (Jalur Restart) — FACTORY / PABRIK
-- v0.7.0: Tab Factory porting siklus Pabrik k.lua — PANEN (seed
-- ditahan, baris dicatat) -> BREAK (block >= breakAt: place+break di
-- posisi break sampai habis / seed cap 190) -> TANAM (ikuti baris
-- panen) -> TUNGGU. Ada Urutan Panen + Zona Kerja (Akun ke / Jumlah
-- akun). Block dicari otomatis dari seed. Drop seed BELUM termasuk
-- (aksi drop item belum teruji di GrowCity).
-- v0.6.4: ATURAN GERAK PORTING k.lua
-- v0.6.4: model gerakan v0.6.0-0.6.3 terlalu lemah (cuma bisa naik
-- kalau lantai PAS 2 baris) -> "tidak ada jalan" di world yang
-- lantainya 3 baris / berlubang selevel. Sekarang aturan geraknya
-- porting A* k.lua AmbaHub: walk, fall, gap (lompat lubang 1-2),
-- jump (lompat naik 1-3 tile ruang terbuka), stair (tangga lahan
-- lorong beratap; arah ditekan sesudah badan naik 0,7 tile), +
-- tembus one-way. Eksekutor per-jenis langkah ala k.lua. Dites lokal
-- (VM Lua): 10 skenario LOLOS — regresi lama + lantai 3-apart via
-- ujung berselang + gap jurang + padat 27 lantai.
-- v0.6.3: A* CEPAT (HEAP + PETA CACHE)
-- v0.6.3: cap 1.500 di v0.6.2 KEKETATAN buat world besar (rute jauh
-- dipaksa menyerah -> karakter tidak gerak sama sekali). Sekarang:
-- findPath membangun peta solid/oneway/stance SEKALI per pencarian
-- (tabel lokal) + antrean prioritas binary heap; cap 20.000 cuma
-- pengaman. Terverifikasi lokal (VM Lua): 13 skenario — jalan jauh,
-- naik 3 lantai lewat lubang, tembus one-way, jatuh tepi, target
-- terkurung -> nil, world padat 27 lantai rute 627 langkah ketemu.
-- Lompat di-hold & tampilkan rute dari v0.6.2 tetap.
-- v0.6.2: (temuan user 7 Des) lompat di game ini variabel — makin lama
-- Space ditahan makin tinggi. Tap 0,15 dtk lama = lompatan pendek,
-- gagal naik 1 tile -> siklus replan diam. Sekarang Space DI-HOLD
-- sampai puncak lompatan (dilepas saat mulai turun / maks 0,5 dtk) di
-- jumpToStance, moveTo, dan Gc.jump. A* dikasih cap ekspansi 1500
-- node (target jauh/tak terjangkau langsung menyerah, bukan mikir
-- lama). Gc.describePath + Gc.onPlan: rencana rute ditampilkan di
-- status sebelum jalan ("jalan kanan 5 -> jatuh -> lompat naik").
-- v0.6.1: FIX MACET FASE TANAM
-- v0.6.1: fase tanam TIDAK lagi memanggil Gc.treeAt (pemindaian getgc
-- penuh) untuk setiap tile — daftar posisi pohon diambil SEKALI jadi
-- treeSet lalu dicek lokal. Di v0.6.0 world besar = ribuan scan berat
-- berturut-turut -> karakter diam lama seperti macet.
-- v0.6.0: NAVIGASI A* + FARMER MULTI-BARIS
-- v0.6.0: pathfinding di atas graf "tile berdiri" (stance) — gerakan
-- jalan / jatuh lewat tepi / lompat naik 1 / tembus one-way ke atas
-- (model dari R15) — dieksekusi per segmen (moveTo + lompat terjadwal,
-- replan maks 3x). Farmer memakai navigateTo: panen & tanam di SEMUA
-- baris, bukan cuma baris tempat berdiri.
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
Gc.version = "0.7.0"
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
    -- Lompat variabel: tahan Space lebih lama = lebih tinggi (user 7 Des).
    return Gc.holdKey("Space", 0.35)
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
                    -- Space DI-HOLD 0,35 dtk: lompat variabel, tap pendek kurang tinggi.
                    pcall(function() VIM:SendKeyEvent(true, Enum.KeyCode.Space, false, game) end)
                    task.wait(0.35)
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
-- PATHFINDING A* DI ATAS GRAF STANCE
-- Stance = tile badan (x,y) yang bisa dipijak: tile (x,y+1) adalah
-- ground (fg solid ATAU one-way/platform) dan tile badan tidak solid.
-- Gerakan (v0.6.4, porting k.lua): walk, fall, gap, jump 1-3, stair.
--------------------------------------------------------------------
local function navEntry(id)
    return Gc.itemEntry(id)
end
local function navSolid(tx, ty)
    if tx < 0 or tx > 99 or ty < 0 or ty > 59 then return true end
    local fg = Gc.tileAt(tx, ty)
    if fg == 0 then return false end
    local e = navEntry(fg)
    if e and e.solid ~= nil then return e.solid == true end
    return true
end
local function navOneWay(tx, ty)
    if tx < 0 or tx > 99 or ty < 0 or ty > 59 then return false end
    local fg = Gc.tileAt(tx, ty)
    if fg == 0 then return false end
    local e = navEntry(fg)
    if e and (e.oneWay == true or e.platform == true) then return true end
    return false
end
local function navGround(tx, ty) -- tile ini bisa jadi lantai pijakan
    return navSolid(tx, ty) or navOneWay(tx, ty)
end
local function navStance(tx, ty) -- pemain bisa berdiri dengan badan di (tx,ty)
    if tx < 0 or tx > 99 or ty < 1 or ty > 58 then return false end
    if navSolid(tx, ty) then return false end
    return navGround(tx, ty + 1)
end

function Gc.findPath(sx, sy, tx, ty)
    -- v0.6.4: aturan gerakan PORTING dari A* k.lua (AmbaHub/Growlock):
    --   walk  : geser 1 tile ke stance sebelah
    --   fall  : jalan ke pinggir lalu jatuh ke stance di bawah
    --   gap   : lompati lubang 1-2 tile (mendarat selevel / lebih rendah)
    --   jump  : lompat naik 1-3 tile di ruang terbuka (kepala bebas)
    --   stair : tangga lahan — naik 1-2 tile ke lorong beratap pas
    --           (lubang di atas kepala, mendarat di lantai atas sebelah)
    --   + tembus one-way lurus ke atas (khas GrowCity).
    -- Peta solid/oneway/stance dihitung SEKALI per pencarian (v0.6.3)
    -- dan antrean prioritas binary heap tetap dipakai.
    local solid, oneway, stance = {}, {}, {}
    for y = 0, 59 do
        solid[y] = {}
        oneway[y] = {}
        stance[y] = {}
        for x = 0, 99 do
            local fg = Gc.tileAt(x, y)
            local s, ow = false, false
            if fg ~= 0 then
                local e = Gc.itemEntry(fg)
                if e then
                    s = e.solid == true
                    ow = e.oneWay == true or e.platform == true
                    if e.solid == nil and not ow then s = true end
                else
                    s = true
                end
            end
            solid[y][x] = s
            oneway[y][x] = ow
        end
    end
    local function isOpen(x, y) -- tile badan bisa ditempati (tidak padat)
        if x < 0 or x > 99 or y < 0 or y > 59 then return false end
        return not solid[y][x]
    end
    local function isGround(x, y)
        if x < 0 or x > 99 or y < 0 or y > 59 then return false end
        return solid[y][x] or oneway[y][x]
    end
    for y = 1, 58 do
        for x = 0, 99 do
            stance[y][x] = (not solid[y][x]) and isGround(x, y + 1)
        end
    end
    if not (stance[ty] and stance[ty][tx]) then return nil end
    if not (stance[sy] and stance[sy][sx]) then return nil end
    local function key(x, y) return y * 100 + x end
    local function heur(x, y) return math.abs(x - tx) + math.abs(y - ty) * 2 end
    local gScore = { [key(sx, sy)] = 0 }
    local came, kindOf = {}, {}
    local closed = {}
    -- binary heap berdasarkan f terkecil
    local heap = {}
    local function hpush(node)
        heap[#heap + 1] = node
        local i = #heap
        while i > 1 do
            local p = math.floor(i / 2)
            if heap[p].f <= heap[i].f then break end
            heap[p], heap[i] = heap[i], heap[p]
            i = p
        end
    end
    local function hpop()
        local top = heap[1]
        local last = heap[#heap]
        heap[#heap] = nil
        if #heap > 0 then
            heap[1] = last
            local i = 1
            while true do
                local l, r, m = i * 2, i * 2 + 1, i
                if l <= #heap and heap[l].f < heap[m].f then m = l end
                if r <= #heap and heap[r].f < heap[m].f then m = r end
                if m == i then break end
                heap[i], heap[m] = heap[m], heap[i]
                i = m
            end
        end
        return top
    end
    hpush({ x = sx, y = sy, g = 0, f = heur(sx, sy) })
    local expansions = 0
    while #heap > 0 and expansions < 20000 do
        local cur = hpop()
        local ck = key(cur.x, cur.y)
        if not closed[ck] then
            closed[ck] = true
            expansions = expansions + 1
            if cur.x == tx and cur.y == ty then
                local path = {}
                local cx, cy = tx, ty
                while cx and cy do
                    table.insert(path, 1, { x = cx, y = cy, kind = kindOf[key(cx, cy)] })
                    local p = came[key(cx, cy)]
                    cx, cy = p and p.x, p and p.y
                end
                return path
            end
            local x, y = cur.x, cur.y
            local function relax(nx2, ny2, cost, kind)
                local nk = key(nx2, ny2)
                if closed[nk] then return end
                local ng = cur.g + cost
                if not gScore[nk] or ng < gScore[nk] then
                    gScore[nk] = ng
                    came[nk] = { x = x, y = y }
                    kindOf[nk] = kind
                    hpush({ x = nx2, y = ny2, g = ng, f = ng + heur(nx2, ny2) })
                end
            end
            for dirIdx = 1, 2 do
                local dir = (dirIdx == 1) and 1 or -1
                local ax = x + dir
                if ax >= 0 and ax <= 99 then
                    if isOpen(ax, y) then
                        if stance[y][ax] then
                            relax(ax, y, 1, "walk")
                        else
                            -- jatuh: jalan melewati tepi, cari stance pendaratan
                            local fy = y + 1
                            while fy <= 58 and isOpen(ax, fy) and not stance[fy][ax] do
                                fy = fy + 1
                            end
                            if fy <= 58 and isOpen(ax, fy) and stance[fy][ax] then
                                relax(ax, fy, 1 + 0.5 * (fy - y), "fall")
                            end
                            -- lompati lubang 1-2 tile (ancang-ancang perlu
                            -- ruang kepala 2 tile di atas tile awal)
                            if isOpen(x, y - 1) and isOpen(x, y - 2) then
                                for dist = 2, 3 do
                                    local mx = x + (dist - 1) * dir
                                    if mx < 0 or mx > 99 then break end
                                    if not (isOpen(mx, y) and isOpen(mx, y - 1) and isOpen(mx, y - 2)) then break end
                                    if dist == 3 and stance[y][mx] then break end
                                    local bx = x + dist * dir
                                    if bx < 0 or bx > 99 then break end
                                    if isOpen(bx, y - 1) and isOpen(bx, y - 2) then
                                        for k = 0, 2 do
                                            if not isOpen(bx, y + k) then break end
                                            if stance[y + k] and stance[y + k][bx] then
                                                relax(bx, y + k, dist + 0.5 + 0.5 * k, "gap")
                                                break
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                    -- lompat naik 1-3 tile (ruang terbuka: kolom di atas
                    -- kepala dan di atas tujuan harus bebas)
                    for dy = 1, 3 do
                        if not isOpen(x, y - dy) then break end
                        if isOpen(x, y - dy - 1) and isOpen(ax, y - dy)
                            and (stance[y - dy] and stance[y - dy][ax]) and isOpen(ax, y - dy - 1) then
                            relax(ax, y - dy, 1 + 1.5 * dy, "jump")
                        end
                    end
                    -- tangga lahan: naik 1-2 tile ke lorong beratap pas
                    for dy = 1, 2 do
                        if isOpen(x, y - 1) and (dy == 1 or isOpen(x, y - 2)) and isOpen(ax, y - dy)
                            and (stance[y - dy] and stance[y - dy][ax])
                            and not (isOpen(x, y - dy - 1) and isOpen(ax, y - dy - 1)) then
                            relax(ax, y - dy, 3 + 1.5 * dy, "stair")
                        end
                    end
                end
            end
            -- tembus one-way lurus ke atas (platform di atas kepala)
            if y >= 2 and oneway[y - 1][x] and stance[y - 2][x] then
                relax(x, y - 2, 2, "jump")
            end
        end
    end
    return nil
end

-- Eksekusi langkah lompat (jump / stair) ala k.lua: Space DI-HOLD
-- sampai puncak (lompat variabel), dilepas saat mulai turun atau
-- sesudah 0,7 dtk. Buat "stair" (lorong beratap), tombol arah baru
-- ditekan SESUDAH badan naik 0,7 tile — kalau terlalu cepat, kepala
-- kebentur block tujuan dan jatuh lagi.
local function execJumpStep(a, b, kind)
    local myTx, myTy = Gc.tile()
    if myTx ~= a.x or myTy ~= a.y then return false end
    local dir = b.x - a.x
    local dirName = nil
    if dir > 0 then dirName = "D" elseif dir < 0 then dirName = "A" end
    local startPx, startPy = Gc.pos()
    if not startPx then return false end
    releaseKey()
    task.wait(0.05)
    local lateDir = (kind == "stair") and dirName ~= nil
    if dirName and not lateDir then pressKey(dirName) end
    pcall(function() VIM:SendKeyEvent(true, Enum.KeyCode.Space, false, game) end)
    local spaceHeld, dirPressed = true, not lateDir
    local holdStart = os.clock()
    local minPy = startPy
    local function cleanup()
        if spaceHeld then
            spaceHeld = false
            pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.Space, false, game) end)
        end
        releaseKey()
    end
    local deadline = os.clock() + 2.4
    while Gc.alive and not Gc.navCancel and os.clock() < deadline do
        local px, py = Gc.pos()
        local cx, cy = Gc.tile()
        if cx == b.x and cy == b.y then
            cleanup()
            return true
        end
        if py then
            if py < minPy then minPy = py end
            if spaceHeld and (py > minPy + 0.08 or os.clock() - holdStart > 0.7) then
                spaceHeld = false
                pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.Space, false, game) end)
            end
            if lateDir and not dirPressed and py <= startPy - 0.7 then
                dirPressed = true
                pressKey(dirName)
            end
        end
        task.wait(0.05)
    end
    cleanup()
    local cx, cy = Gc.tile()
    return cx == b.x and cy == b.y
end

-- Eksekusi langkah gap (lompat lubang) ala k.lua: lari ancang-ancang,
-- lompat saat melewati titik lepas (0,6 tile dari tengah tile awal ke
-- arah lubang), Space di-hold sampai puncak / turun 1 tile.
local function execGapStep(a, b)
    local myTx, myTy = Gc.tile()
    if myTx ~= a.x or myTy ~= a.y then return false end
    local dir = (b.x > a.x) and 1 or -1
    local dirName = (dir > 0) and "D" or "A"
    local startPx, startPy = Gc.pos()
    if not startPx then return false end
    local takeoff = (a.x + 1.0) + dir * 0.6
    pressKey(dirName)
    local jumped, spaceHeld = false, false
    local holdStart, minPy = 0, startPy
    local function cleanup()
        if spaceHeld then
            spaceHeld = false
            pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.Space, false, game) end)
        end
        releaseKey()
    end
    local deadline = os.clock() + 2.4
    while Gc.alive and not Gc.navCancel and os.clock() < deadline do
        local px, py = Gc.pos()
        local cx, cy = Gc.tile()
        if jumped and cx == b.x and cy == b.y then
            cleanup()
            return true
        end
        if px and not jumped then
            if (px - takeoff) * dir >= 0 then
                jumped = true
                spaceHeld = true
                holdStart = os.clock()
                minPy = py or startPy
                pcall(function() VIM:SendKeyEvent(true, Enum.KeyCode.Space, false, game) end)
            end
        elseif spaceHeld and py then
            if py < minPy then minPy = py end
            if py > minPy + 0.08 or py <= startPy - 1.0 or os.clock() - holdStart > 0.6 then
                spaceHeld = false
                pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.Space, false, game) end)
            end
        end
        task.wait(0.05)
    end
    cleanup()
    local cx, cy = Gc.tile()
    return cx == b.x and cy == b.y
end

-- Eksekusi satu path: langkah walk/fall digabung jadi lari moveTo,
-- langkah jump/stair/gap dieksekusi sendiri-sendiri.
local function executePath(path)
    local i = 2
    while i <= #path do
        if not Gc.alive or Gc.navCancel then return false end
        local a, b = path[i - 1], path[i]
        local kind = b.kind
        if kind == "jump" or kind == "stair" then
            if not execJumpStep(a, b, kind) then return false end
            task.wait(0.15)
            i = i + 1
        elseif kind == "gap" then
            if not execGapStep(a, b) then return false end
            task.wait(0.15)
            i = i + 1
        else
            -- jalan/jatuh: perluas lari selama langkah berikutnya juga
            -- walk/fall dan arah x tidak berbalik
            local runTarget = b
            local j = i
            while j + 1 <= #path do
                local nk = path[j + 1].kind
                if nk ~= "walk" and nk ~= "fall" and nk ~= nil then break end
                if (path[j + 1].x - path[j].x) * (runTarget.x - a.x) < 0 then break end
                j = j + 1
                runTarget = path[j]
            end
            local okMove = Gc.moveTo(runTarget.x)
            if Gc.navCancel then return false end
            local cx, cy = Gc.tile()
            if not okMove or cx ~= runTarget.x or cy ~= runTarget.y then
                return false -- minta replan dari posisi sebenarnya
            end
            i = j + 1
        end
    end
    return true
end

-- Ringkasan rute buat manusia: "jalan kanan 5 -> jatuh -> lompat naik".
function Gc.describePath(path)
    if not path or #path < 2 then return "sudah di tujuan" end
    local parts = {}
    local i = 2
    while i <= #path do
        local a, b = path[i - 1], path[i]
        local kind = b.kind
        if kind == "gap" then
            parts[#parts + 1] = "lompat lubang"
            i = i + 1
        elseif kind == "jump" or kind == "stair" or (kind == nil and b.y < a.y) then
            parts[#parts + 1] = "lompat naik"
            i = i + 1
        elseif kind == "fall" or (kind == nil and b.y > a.y) then
            parts[#parts + 1] = "jatuh"
            i = i + 1
        else
            local dirSign = (b.x > a.x) and 1 or -1
            local n = 0
            while i <= #path do
                local p, c = path[i - 1], path[i]
                if c.kind ~= "walk" or (c.x - p.x) ~= dirSign then break end
                n = n + 1
                i = i + 1
            end
            if n == 0 then n = 1 i = i + 1 end
            parts[#parts + 1] = "jalan " .. (dirSign > 0 and "kanan" or "kiri") .. " " .. tostring(n)
        end
    end
    return table.concat(parts, " -> ")
end

-- Navigasi penuh ke tile badan (tx, ty): A* + eksekusi + replan maks 3x.
-- Gc.onPlan(desc, tx, ty) dipanggil sekali dengan rencana rute pertama.
function Gc.navigateTo(tx, ty)
    Gc.navCancel = false
    local sx0, sy0 = Gc.tile()
    if not sx0 then return false, "posisi tidak terbaca" end
    if sx0 == tx and sy0 == ty then return true end
    local deadline = os.clock() + 90
    local replans = 0
    local planned = false
    while Gc.alive and not Gc.navCancel and os.clock() < deadline do
        local sx, sy = Gc.tile()
        if sx == tx and sy == ty then releaseKey() return true end
        local path = Gc.findPath(sx, sy, tx, ty)
        if not path then
            return false, "tidak ada jalan ke " .. tostring(tx) .. "," .. tostring(ty)
        end
        if not planned then
            planned = true
            if Gc.onPlan then pcall(Gc.onPlan, Gc.describePath(path), tx, ty) end
        end
        if executePath(path) then
            local fx, fy = Gc.tile()
            if fx == tx and fy == ty then return true end
        end
        releaseKey()
        replans = replans + 1
        if replans > 3 then return false, "eksekusi jalan gagal sesudah replan 3x" end
        task.wait(0.3)
    end
    releaseKey()
    if Gc.navCancel then return false, "dibatalkan" end
    return false, "timeout navigasi"
end

--------------------------------------------------------------------
-- FARMER — SEMUA baris (navigasi A*), siklus per-pohon:
-- panen ripe -> collect drop (jalan melewati) -> tanam ulang.
-- Sesudah putaran: tanam tile kosong berpijak di baris mana pun
-- (maks 80/putaran), lalu tunggu & pindai ulang selama toggle nyala.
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
    skip = {},
}
local F = Gc.farmer

local function fStatus(s)
    F.status = s
    logLine("Farmer: " .. s)
end

-- Berdiri di samping tile (tx, ty) memakai navigateTo (A* multi-baris).
-- Coba sisi terdekat dulu; kalau jalannya tidak ada, coba sisi lain.
local function approachTile(tx, ty)
    local myTx, myTy = Gc.tile()
    if not myTx then return false end
    if myTy == ty and math.abs(myTx - tx) <= 1 then return true end
    local first, second = tx - 1, tx + 1
    if myTx > tx then first, second = tx + 1, tx - 1 end
    if navStance(first, ty) and Gc.navigateTo(first, ty) then return true end
    if not F.running then return false end
    if navStance(second, ty) and Gc.navigateTo(second, ty) then return true end
    -- terakhir: berdiri TEPAT di kolom tile-nya (pohon non-solid bisa se-kolom)
    if navStance(tx, ty) and Gc.navigateTo(tx, ty) then return true end
    return false
end
Gc.approachTile = approachTile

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
    if Gc.factory and Gc.factory.running then Gc.stopFactory() end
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
    Gc.onPlan = function(desc, tx, ty)
        fStatus("rute ke " .. tostring(tx) .. "," .. tostring(ty) .. ": " .. desc)
    end
    fStatus("mulai...")
    task.spawn(function()
        while F.running and Gc.alive do
            local _, myTy = Gc.tile()
            if not myTy then
                fStatus("posisi belum terbaca, tunggu...")
                task.wait(2)
            else
                local didWork = false
                F.skip = {}
                -- 1) PANEN pohon ripe di SEMUA baris, per-pohon
                if F.harvest then
                    local ripe = {}
                    for _, t in ipairs(Gc.treesList()) do
                        if Gc.isRipe(t.rec) == true then ripe[#ripe + 1] = t end
                    end
                    local myTx = Gc.tile()
                    table.sort(ripe, function(a, b)
                        local da = math.abs(a.ty - myTy) * 8 + math.abs(a.tx - (myTx or 0))
                        local db = math.abs(b.ty - myTy) * 8 + math.abs(b.tx - (myTx or 0))
                        return da < db
                    end)
                    for _, t in ipairs(ripe) do
                        if not F.running then break end
                        fStatus("navigasi ke pohon ripe di " .. tostring(t.tx) .. "," .. tostring(t.ty))
                        if approachTile(t.tx, t.ty) then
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
                            fStatus("pohon di " .. tostring(t.tx) .. "," .. tostring(t.ty) .. " tidak terjangkau — lewati")
                            F.skip[t.tx .. "," .. t.ty] = true
                        end
                    end
                end
                -- 2) TANAM tile kosong berpijak di SEMUA baris (maks 80/putaran)
                if F.running and F.plant and F.seedId and Gc.invCount(F.seedId) > 0 then
                    local myTx2 = Gc.tile()
                    -- Posisi pohon diambil SEKALI (v0.6.1) — JANGAN panggil
                    -- Gc.treeAt per tile (itu pemindaian getgc penuh).
                    local treeSet = {}
                    for _, t in ipairs(Gc.treesList()) do treeSet[t.tx .. "," .. t.ty] = true end
                    local empties = {}
                    for ty2 = 1, 58 do
                        for tx = 0, 99 do
                            local fgE = Gc.tileAt(tx, ty2)
                            if fgE == 0 and navGround(tx, ty2 + 1) then
                                if not treeSet[tx .. "," .. ty2] and not F.skip[tx .. "," .. ty2] then
                                    empties[#empties + 1] = { tx = tx, ty = ty2 }
                                end
                            end
                        end
                    end
                    table.sort(empties, function(a, b)
                        local da = math.abs(a.ty - myTy) * 8 + math.abs(a.tx - (myTx2 or 0))
                        local db = math.abs(b.ty - myTy) * 8 + math.abs(b.tx - (myTx2 or 0))
                        return da < db
                    end)
                    local plantedThisPhase = 0
                    for _, spot in ipairs(empties) do
                        if not F.running then break end
                        if plantedThisPhase >= 80 then break end
                        if Gc.invCount(F.seedId) <= 0 then
                            fStatus("stok seed habis")
                            break
                        end
                        if approachTile(spot.tx, spot.ty) then
                            fStatus("tanam " .. tostring(F.seedId) .. " di lahan kosong " .. tostring(spot.tx) .. "," .. tostring(spot.ty))
                            local okP = Gc.plantTile(spot.tx, spot.ty, F.seedId)
                            if okP then
                                F.nPlant = F.nPlant + 1
                                didWork = true
                                plantedThisPhase = plantedThisPhase + 1
                            end
                            task.wait(F.plantMs / 1000)
                        else
                            F.skip[spot.tx .. "," .. spot.ty] = true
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
    Gc.onPlan = nil
    Gc.stopMove()
end

--------------------------------------------------------------------
-- FACTORY / PABRIK (v0.7.0) — porting siklus Pabrik k.lua:
--   PANEN : panen semua pohon ripe di zona; seed DITAHAN (tidak
--           ditanam ulang di fase ini); baris panen dicatat.
--   BREAK : kalau block >= breakAt (atau pohon habis total, atau
--           seed hampir penuh): pergi ke posisi break, place+break
--           block di tile kerja samping posisi sampai block habis.
--   TANAM : tanam seed ke tile kosong — baris bekas panen dulu
--           (Ikuti Baris Panen), lalu baris zona lainnya.
--   TUNGGU: tunggu ada pohon ripe lagi, kembali ke PANEN.
-- Zona Kerja: baris lahan dibagi rata dari atas antar akun
-- (zoneIndex/zoneCount), persis konsep Zona Kerja AmbaHub.
-- Drop seed TIDAK termasuk v0.7.0 (aksi drop item belum teruji).
--------------------------------------------------------------------
Gc.factory = {
    running = false,
    phase = "-",
    seedId = nil,
    blockId = nil,
    breakAt = 170,
    cap = 190,
    breakX = -1,
    breakY = -1,
    order = "Terdekat",
    zoneIndex = 1,
    zoneCount = 1,
    status = "-",
    nHarvest = 0,
    nPlant = 0,
    nBreak = 0,
    harvestRows = {},
}
local P = Gc.factory

local function pStatus(s)
    P.status = s
    logLine("Factory: " .. s)
end

-- Cari block dari seed: field ItemDB -> nama (buang " Seed") -> id-1.
function Gc.blockOfSeed(seedId)
    if not seedId then return nil end
    local e = Gc.itemEntry(seedId)
    if e then
        for _, f in ipairs({ "block", "blockId", "item", "itemId", "growsInto" }) do
            if type(e[f]) == "number" and e[f] > 0 then return e[f] end
        end
        if type(e.name) == "string" then
            local base = e.name:gsub(" Seed$", "")
            if base ~= e.name then
                local db = Gc.refs.itemDB
                if db then
                    for id, ent in pairs(db) do
                        if type(ent) == "table" and ent.name == base then
                            return tonumber(id)
                        end
                    end
                end
            end
        end
    end
    if seedId > 1 and Gc.itemEntry(seedId - 1) then return seedId - 1 end
    return nil
end

-- Semua baris yang punya pohon atau tile tanam-able, menaik.
local function factoryRows()
    local rows, seen = {}, {}
    for _, t in ipairs(Gc.treesList()) do
        if not seen[t.ty] then
            seen[t.ty] = true
            rows[#rows + 1] = t.ty
        end
    end
    for ty = 1, 58 do
        if not seen[ty] then
            for tx = 0, 99 do
                if Gc.tileAt(tx, ty) == 0 and navGround(tx, ty + 1) then
                    seen[ty] = true
                    rows[#rows + 1] = ty
                    break
                end
            end
        end
    end
    table.sort(rows)
    return rows
end

-- Irisan zona akun ini dari daftar baris (dari atas).
local function zoneSlice(rows)
    if (P.zoneCount or 1) <= 1 or #rows == 0 then return rows end
    local per = math.ceil(#rows / P.zoneCount)
    local k = P.zoneIndex or 1
    if k < 1 then k = 1 end
    if k > P.zoneCount then k = P.zoneCount end
    local out = {}
    local from = (k - 1) * per + 1
    local to = math.min(#rows, k * per)
    for i = from, to do out[#out + 1] = rows[i] end
    return out
end

local function sortTreesFactory(list, myTx, myTy)
    if P.order == "Bawah dulu" then
        table.sort(list, function(a, b)
            if a.ty ~= b.ty then return a.ty > b.ty end
            return a.tx < b.tx
        end)
    elseif P.order == "Atas dulu" then
        table.sort(list, function(a, b)
            if a.ty ~= b.ty then return a.ty < b.ty end
            return a.tx < b.tx
        end)
    else
        table.sort(list, function(a, b)
            local da = math.abs(a.ty - myTy) * 8 + math.abs(a.tx - myTx)
            local db = math.abs(b.ty - myTy) * 8 + math.abs(b.tx - myTx)
            return da < db
        end)
    end
end

local function collectDropsFactory(tx, ty)
    local drops = dropsNear(tx, ty, 3)
    for _, d in ipairs(drops) do
        if not P.running then return end
        local dtx = math.floor(d.x - 0.5)
        if Gc.tile() ~= dtx then Gc.moveTo(dtx) end
        task.wait(0.25)
    end
end

local function factoryPlantPhase(inZone)
    P.phase = "TANAM"
    -- Urutan baris: baris panen dulu (sesuai urutan panen), lalu sisa zona.
    local orderedRows, seenRow = {}, {}
    for _, ry in ipairs(P.harvestRows) do
        if inZone[ry] and not seenRow[ry] then
            seenRow[ry] = true
            orderedRows[#orderedRows + 1] = ry
        end
    end
    local rest = factoryRows()
    if P.order == "Bawah dulu" then
        table.sort(rest, function(a, b) return a > b end)
    else
        table.sort(rest)
    end
    for _, ry in ipairs(rest) do
        if inZone[ry] and not seenRow[ry] then
            seenRow[ry] = true
            orderedRows[#orderedRows + 1] = ry
        end
    end
    local treeSet = {}
    for _, t in ipairs(Gc.treesList()) do treeSet[t.tx .. "," .. t.ty] = true end
    local planted = 0
    for _, ry in ipairs(orderedRows) do
        if not P.running then return end
        if Gc.invCount(P.seedId) <= 0 then
            pStatus("TANAM: seed habis")
            return
        end
        local xs = {}
        for tx = 0, 99 do
            if Gc.tileAt(tx, ry) == 0 and navGround(tx, ry + 1) and not treeSet[tx .. "," .. ry] then
                xs[#xs + 1] = tx
            end
        end
        if P.order == "Terdekat" then
            local myTx = Gc.tile()
            table.sort(xs, function(a, b) return math.abs(a - (myTx or 0)) < math.abs(b - (myTx or 0)) end)
        end
        for _, tx in ipairs(xs) do
            if not P.running then return end
            if planted >= 200 then return end
            if Gc.invCount(P.seedId) <= 0 then
                pStatus("TANAM: seed habis")
                return
            end
            if approachTile(tx, ry) then
                pStatus("TANAM: tanam di " .. tostring(tx) .. "," .. tostring(ry))
                local okP = Gc.plantTile(tx, ry, P.seedId)
                if okP then
                    P.nPlant = P.nPlant + 1
                    planted = planted + 1
                    treeSet[tx .. "," .. ry] = true
                end
                task.wait(F.plantMs / 1000)
            end
        end
    end
end

local function factoryBreakPhase(blockId)
    P.phase = "BREAK"
    if P.breakX < 0 then
        pStatus("BREAK dilewati: posisi break belum diatur (atur di Tab Factory)")
        return
    end
    pStatus("BREAK: jalan ke posisi break " .. tostring(P.breakX) .. "," .. tostring(P.breakY))
    if not Gc.navigateTo(P.breakX, P.breakY) then
        pStatus("BREAK: posisi break tidak terjangkau — fase dilewati")
        return
    end
    local wtx = nil
    for _, cand in ipairs({ P.breakX + 1, P.breakX - 1 }) do
        if cand >= 0 and cand <= 99 and Gc.tileAt(cand, P.breakY) == 0 and navGround(cand, P.breakY + 1) then
            wtx = cand
            break
        end
    end
    if not wtx then
        pStatus("BREAK: tidak ada tile kerja kosong di samping posisi break")
        return
    end
    local lastAct = os.clock()
    while P.running and Gc.alive do
        if Gc.invCount(blockId) <= 0 then
            pStatus("BREAK: block habis")
            break
        end
        if Gc.invCount(P.seedId) >= P.cap then
            pStatus("BREAK: seed hampir penuh (cap " .. tostring(P.cap) .. ") — berhenti break")
            break
        end
        if os.clock() - lastAct > 8 then
            pStatus("BREAK: 8 detik tanpa aksi — fase selesai")
            break
        end
        local myTx, myTy = Gc.tile()
        if myTx ~= P.breakX or myTy ~= P.breakY then
            if not Gc.navigateTo(P.breakX, P.breakY) then break end
        end
        pStatus("BREAK: place+break " .. Gc.itemName(blockId) .. " (sisa block " .. tostring(Gc.invCount(blockId)) .. ")")
        local okPlace = Gc.placeTile(wtx, P.breakY, blockId)
        if okPlace then
            local okBreak = Gc.breakTile(wtx, P.breakY)
            if okBreak then
                P.nBreak = P.nBreak + 1
                lastAct = os.clock()
                Gc.moveTo(wtx)
                task.wait(0.25)
                Gc.moveTo(P.breakX)
            end
        end
        task.wait(0.2)
    end
end

local function factoryLoop()
    while P.running and Gc.alive do
        local blockId = P.blockId or Gc.blockOfSeed(P.seedId)
        P.blockId = blockId
        local rows = zoneSlice(factoryRows())
        local inZone = {}
        for _, ry in ipairs(rows) do inZone[ry] = true end
        -- ===== PANEN =====
        P.phase = "PANEN"
        P.harvestRows = {}
        local rowSet = {}
        local ripe = {}
        for _, t in ipairs(Gc.treesList()) do
            if inZone[t.ty] and Gc.isRipe(t.rec) == true then ripe[#ripe + 1] = t end
        end
        local myTx, myTy = Gc.tile()
        sortTreesFactory(ripe, myTx or 0, myTy or 0)
        if #ripe == 0 then
            pStatus("PANEN: tidak ada pohon ripe di zona")
        end
        for _, t in ipairs(ripe) do
            if not P.running then break end
            pStatus("PANEN: navigasi ke pohon " .. tostring(t.tx) .. "," .. tostring(t.ty))
            if approachTile(t.tx, t.ty) then
                local okB = Gc.breakTile(t.tx, t.ty)
                if okB then
                    P.nHarvest = P.nHarvest + 1
                    if not rowSet[t.ty] then
                        rowSet[t.ty] = true
                        P.harvestRows[#P.harvestRows + 1] = t.ty
                    end
                    collectDropsFactory(t.tx, t.ty)
                end
                task.wait(F.harvestMs / 1000)
            else
                pStatus("PANEN: pohon " .. tostring(t.tx) .. "," .. tostring(t.ty) .. " tidak terjangkau — lewati")
            end
        end
        if not P.running then break end
        -- ===== BREAK? =====
        if blockId then
            local blockCount = Gc.invCount(blockId)
            local seedCount = Gc.invCount(P.seedId)
            local totalTrees = #Gc.treesList()
            if blockCount > 0 and (blockCount >= P.breakAt or totalTrees == 0 or seedCount >= P.cap - 10) then
                factoryBreakPhase(blockId)
            end
        end
        if not P.running then break end
        -- ===== TANAM =====
        if Gc.invCount(P.seedId) > 0 then
            factoryPlantPhase(inZone)
        else
            P.phase = "TANAM"
            pStatus("TANAM dilewati: seed habis")
        end
        if not P.running then break end
        -- ===== TUNGGU =====
        P.phase = "TUNGGU"
        pStatus("TUNGGU: menunggu pohon siap...")
        local waited = 0
        while P.running and Gc.alive and waited < 600 do
            local anyRipe = false
            for _, t in ipairs(Gc.treesList()) do
                if inZone[t.ty] and Gc.isRipe(t.rec) == true then
                    anyRipe = true
                    break
                end
            end
            if anyRipe then break end
            task.wait(3)
            waited = waited + 3
        end
    end
end

function Gc.startFactory()
    if P.running then return end
    if not (Gc.refs.world and Gc.refs.tree and Gc.api.tryBreak) then
        pStatus("refs belum lengkap — tunggu terhubung dulu")
        return
    end
    if not P.seedId then
        pStatus("pilih dulu seed pabrik")
        if Gc.ui.factoryToggle then pcall(function() Gc.ui.factoryToggle:SetValue(false) end) end
        return
    end
    if Gc.invCount(P.seedId) <= 0 and #Gc.treesList() == 0 then
        pStatus("seed habis & tidak ada pohon — isi seed dulu")
        if Gc.ui.factoryToggle then pcall(function() Gc.ui.factoryToggle:SetValue(false) end) end
        return
    end
    local okSel, errSel = Gc.selectId(P.seedId)
    if not okSel then
        pStatus("gagal memilih seed: " .. tostring(errSel))
        if Gc.ui.factoryToggle then pcall(function() Gc.ui.factoryToggle:SetValue(false) end) end
        return
    end
    P.blockId = Gc.blockOfSeed(P.seedId)
    if F.running then Gc.stopFarmer() end
    P.running = true
    Gc.onPlan = function(desc, tx, ty)
        pStatus("rute ke " .. tostring(tx) .. "," .. tostring(ty) .. ": " .. desc)
    end
    pStatus("mulai... (block: " .. (P.blockId and (tostring(P.blockId) .. " " .. Gc.itemName(P.blockId)) or "tidak ketemu") .. ")")
    task.spawn(function()
        local ok, err = pcall(factoryLoop)
        if not ok then pStatus("ERROR: " .. tostring(err)) end
        P.running = false
        P.phase = "-"
        Gc.onPlan = nil
        if Gc.ui.factoryToggle then pcall(function() Gc.ui.factoryToggle:SetValue(false) end) end
    end)
end

function Gc.stopFactory()
    if not P.running then return end
    P.running = false
    P.phase = "-"
    Gc.onPlan = nil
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

    safeUi(function()
        Gc.ui.navInput = testTab:Input({
            Title = "Target Navigasi A* (x,y)",
            Desc = "Contoh: 20,33 — tile badan tujuan (lihat Tab Status buat tile-mu)",
            Value = "",
            Placeholder = "x,y",
            Callback = function(text) Gc.ui.navTargetText = text end,
        })
    end)
    safeUi(function()
        testTab:Button({
            Title = "Jalan ke Target (A*)",
            Desc = "Navigasi penuh: jalan, jatuh, lompat naik antar lantai",
            Callback = function()
                local text = Gc.ui.navTargetText or ""
                local xs, ys = string.match(text, "(%d+)%D+(%d+)")
                if not xs then setTestResult("format target salah — isi 'x,y' dulu di kotak Target Navigasi") return end
                local txT, tyT = tonumber(xs), tonumber(ys)
                setTestResult("navigasi ke " .. tostring(txT) .. "," .. tostring(tyT) .. "...")
                task.spawn(function()
                    Gc.onPlan = function(desc)
                        setTestResult("rute ke " .. tostring(txT) .. "," .. tostring(tyT) .. ": " .. desc)
                    end
                    local ok, err = Gc.navigateTo(txT, tyT)
                    Gc.onPlan = nil
                    local nowTx, nowTy = Gc.tile()
                    setTestResult(ok and ("BERHASIL: sampai di tile " .. tostring(nowTx) .. "," .. tostring(nowTy))
                        or ("GAGAL navigasi: " .. tostring(err) .. " (posisi " .. tostring(nowTx) .. "," .. tostring(nowTy) .. ")"))
                end)
            end,
        })
    end)
    safeUi(function()
        testTab:Button({
            Title = "Ke Pohon Ripe Terdekat",
            Desc = "Navigasi ke samping pohon ripe paling dekat (tes A* + isRipe)",
            Callback = function()
                local myTx, myTy = Gc.tile()
                if not myTx then setTestResult("posisi belum terbaca") return end
                local best, bestD = nil, math.huge
                for _, t in ipairs(Gc.treesList()) do
                    if Gc.isRipe(t.rec) == true then
                        local d = math.abs(t.ty - myTy) * 8 + math.abs(t.tx - myTx)
                        if d < bestD then best, bestD = t, d end
                    end
                end
                if not best then setTestResult("tidak ada pohon ripe terbaca") return end
                setTestResult("navigasi ke pohon ripe di " .. tostring(best.tx) .. "," .. tostring(best.ty) .. "...")
                task.spawn(function()
                    Gc.onPlan = function(desc, tx2, ty2)
                        setTestResult("rute ke " .. tostring(tx2) .. "," .. tostring(ty2) .. ": " .. desc)
                    end
                    local ok = Gc.approachTile(best.tx, best.ty)
                    Gc.onPlan = nil
                    local nowTx, nowTy = Gc.tile()
                    setTestResult(ok and ("BERHASIL: berhenti di " .. tostring(nowTx) .. "," .. tostring(nowTy) .. " (samping pohon " .. tostring(best.tx) .. "," .. tostring(best.ty) .. ")")
                        or ("GAGAL mencapai pohon (posisi " .. tostring(nowTx) .. "," .. tostring(nowTy) .. ")"))
                end)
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
            Desc = "Panen pohon siap & tanam seed otomatis (semua baris, navigasi A*)",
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
        if Gc.populateFactorySeeds then Gc.populateFactorySeeds() end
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

    -- TAB FACTORY -----------------------------------------------------------
    local factoryTab = makeTab("Factory", "factory", "factory")
    local pBoxCtl = box(factoryTab, "Kontrol", true)
    local pBoxBreak = box(factoryTab, "Posisi Break", true)
    safeUi(function()
        Gc.ui.factoryStatus = factoryTab:Paragraph({ Title = "Status Factory", Desc = "-" })
    end)
    safeUi(function()
        Gc.ui.factoryToggle = pBoxCtl:Toggle({
            Title = "Jalankan Factory",
            Desc = "Siklus PANEN -> BREAK -> TANAM -> TUNGGU ala Pabrik k.lua (seed ditahan pas panen)",
            Value = false,
            Callback = function(on)
                if on then Gc.startFactory() else Gc.stopFactory() end
            end,
        })
    end)
    safeUi(function()
        Gc.ui.factorySeedDropdown = pBoxCtl:Dropdown({
            Title = "Seed pabrik",
            Desc = "Block-nya dicari otomatis (contoh: Dirt Seed -> Dirt)",
            Values = { "(memuat...)" },
            Callback = function(opt)
                local id = tonumber(string.match(opt or "", "%[(%d+)%]$"))
                if id then
                    P.seedId = id
                    P.blockId = Gc.blockOfSeed(id)
                    logLine("Factory: seed dipilih " .. tostring(id) .. " " .. Gc.itemName(id)
                        .. " | block " .. (P.blockId and (tostring(P.blockId) .. " " .. Gc.itemName(P.blockId)) or "?"))
                end
            end,
        })
    end)
    safeUi(function()
        pBoxCtl:Button({
            Title = "Refresh daftar seed",
            Callback = function()
                if Gc.populateFactorySeeds then Gc.populateFactorySeeds() end
            end,
        })
    end)
    safeUi(function()
        pBoxCtl:Dropdown({
            Title = "Urutan panen",
            Desc = "Terdekat / Bawah dulu / Atas dulu (sapu per baris)",
            Values = { "Terdekat", "Bawah dulu", "Atas dulu" },
            Value = P.order,
            Callback = function(opt)
                if opt then P.order = opt end
            end,
        })
    end)
    safeUi(function()
        pBoxCtl:Slider({
            Title = "Mulai BREAK saat block >=",
            Desc = "Fase break jalan saat block hasil panen mencapai angka ini",
            Step = 10,
            Value = { Min = 20, Max = 199, Default = P.breakAt },
            Callback = function(v)
                v = tonumber(v)
                if v then P.breakAt = math.floor(v) end
            end,
        })
    end)
    safeUi(function()
        pBoxCtl:Slider({
            Title = "Akun ke (Zona Kerja)",
            Desc = "Nomor akun ini di world yang sama; baris dibagi rata dari atas",
            Step = 1,
            Value = { Min = 1, Max = 20, Default = P.zoneIndex },
            Callback = function(v)
                v = tonumber(v)
                if v then P.zoneIndex = math.floor(v) end
            end,
        })
    end)
    safeUi(function()
        pBoxCtl:Slider({
            Title = "Jumlah akun (Zona Kerja)",
            Desc = "Berapa akun kerja bareng di world ini; 1 = zona mati (semua baris sendiri)",
            Step = 1,
            Value = { Min = 1, Max = 20, Default = P.zoneCount },
            Callback = function(v)
                v = tonumber(v)
                if v then P.zoneCount = math.floor(v) end
            end,
        })
    end)
    safeUi(function()
        pBoxBreak:Button({
            Title = "Pakai posisi sekarang untuk break",
            Desc = "Berdiri di tempat break (tile kerja = kosong di kanan/kiri posisi ini), lalu tekan",
            Callback = function()
                local tx, ty = Gc.tile()
                if not tx then
                    logLine("Factory: posisi belum terbaca")
                    return
                end
                P.breakX, P.breakY = tx, ty
                pStatus("posisi break diatur ke " .. tostring(tx) .. "," .. tostring(ty))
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

function Gc.populateFactorySeeds()
    local dd = Gc.ui.factorySeedDropdown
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
    logLine("Daftar seed Factory diperbarui (" .. tostring(#values) .. " pilihan)")
end

function Gc.unload()
    Gc.alive = false
    Gc.stopFarmer()
    if Gc.stopFactory then Gc.stopFactory() end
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
        if Gc.ui.factoryStatus then
            local pTxt = "Fase " .. P.phase .. " | " .. P.status
                .. " | Panen: " .. tostring(P.nHarvest) .. " | Tanam: " .. tostring(P.nPlant) .. " | Break: " .. tostring(P.nBreak)
                .. " | Seed: " .. (P.seedId and (tostring(P.seedId) .. " " .. Gc.itemName(P.seedId) .. " (stok " .. tostring(Gc.invCount(P.seedId)) .. ")") or "-")
                .. " | Block: " .. (P.blockId and (tostring(P.blockId) .. " " .. Gc.itemName(P.blockId) .. " (stok " .. tostring(Gc.invCount(P.blockId)) .. ")") or "-")
                .. " | Break di: " .. (P.breakX >= 0 and (tostring(P.breakX) .. "," .. tostring(P.breakY)) or "belum diatur")
            pcall(function() Gc.ui.factoryStatus:SetDesc(pTxt) end)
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

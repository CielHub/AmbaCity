-- GrowCity v1.0.0 (REBUILD — basis k.lua) — LANGKAH 1: FONDASI
-- Jalur restart v0.1.0-v0.7.0 DIBUANG (keputusan user 7 Des 2026).
-- Rebuild ini memakai k.lua (AmbaHub v5.9.9.6, terbukti di Growlock)
-- sebagai cetak biru: logika & mesinnya disalin, lapisan sentuh game
-- diganti adapter GrowCity hasil probe R1-R15 (lihat REBUILD.md di
-- workspace growcity-rebuild).
-- Langkah 1 berisi:
--   * inti adapter yang TERBUKTI: scan refs (world/inv/qb/tile/tree/
--     drop/ItemDB), aksi tryBreak/tryPlant/tryPlace (1-based),
--     selectId bebas (qb:assign), posisi dari TileRenderer.
--   * SHIM k.lua + tumpukan gerak k.lua UTUH: A* (walk/fall/gap/
--     jump 1-3/stair/pillar) + eksekutor per langkah + walkTo.
--     playerState dihitung dari posisi + kinematika turunan.
--   * UI WindUI gaya k.lua: tab Status, Tes Gerak, Setelan.
-- Langkah berikutnya: 2 Auto Farm (farmLoop), 3 Farmer, 4 Pabrik.
-- Folder config in-game proyek ini: KzoyzCity.

local Gc = {}
Gc.version = "1.0.0"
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
-- GERAK: PORTING TUMPUKAN GERAK k.lua (AmbaHub) di atas SHIM GrowCity
-- Logika disalin dari k.lua (astar baris 3087+, eksekutor 3390+,
-- walkTo 5653) — yang diganti hanya lapisan sentuh game:
--   Refs.World  -> Gc.refs.world (grid fg/bg GrowCity, 100x60)
--   ItemDB      -> Gc.itemEntry (ItemDB GrowCity)
--   playerState -> dihitung dari Gc.pos() (TileRenderer localX/localY)
--                  + kinematika turunan (vx/vy/grounded dari delta posisi)
--   AutoInput   -> penekan VIM A/D/Space/S per frame (di bawah)
--   guard titik drop (Pabrik) -> belum ada di Langkah 1 (guardIdx=nil)
--   pillar/scaffold -> nonaktif (useBlock selalu false di Langkah 1)
--------------------------------------------------------------------
local Move = { Homing = false, Placed = 0 }
Gc.move = Move
Gc.moveStatus = "-"

local floor, abs = math.floor, math.abs
local function alive() return Gc.alive end

local function fgIdAt(x, y)
    local fg = Gc.tileAt(x, y)
    return fg or 0
end

local function fgItemAt(x, y)
    local id = fgIdAt(x, y)
    if id ~= 0 then return Gc.itemEntry(id) end
    return nil
end

-- Tile padat? (sama logika k.lua, aturan GrowCity: entry tanpa field
-- solid yang bukan platform/one-way dianggap padat)
local function solidAt(x, y)
    local w = Gc.refs.world
    if not w then return true end
    local W, H = w.w or 100, w.h or 60
    if x < 0 or x >= W or y >= H then return true end
    if y < 0 then return false end
    local it = fgItemAt(x, y)
    if not it then return false end
    if it.combiner then
        local ok, shut = pcall(function() return w.combinerShut(x, y) end)
        return (not ok) or (shut and true or false)
    end
    if it.vip then
        local ok, may = pcall(function() return w.vipMay(x, y) end)
        return not (ok and may)
    end
    if it.entrance then
        return true -- pintu/gerbang: anggap padat (aman) di GrowCity
    end
    if it.solid == true then return true end
    if it.solid == nil and not (it.platform or it.oneWay) then return true end
    return false
end

local function hazardAt(x, y)
    local it = fgItemAt(x, y)
    return it ~= nil and (it.deadly or it.hurts or it.laser) and true or false
end

local function platformAt(x, y)
    local it = fgItemAt(x, y)
    return it ~= nil and (it.platform or it.oneWay) and true or false
end

local function openAt(x, y)
    return not solidAt(x, y) and not hazardAt(x, y)
end

local function realSupport(x, y)
    return not hazardAt(x, y + 1) and (solidAt(x, y + 1) or platformAt(x, y + 1))
end

-- Boleh taruh block di sini? (versi sederhana Langkah 1)
local function placeOk(x, y)
    local w = Gc.refs.world
    if not w then return false end
    local W, H = w.w or 100, w.h or 60
    if x < 0 or y < 0 or x >= W or y >= H then return false end
    return fgIdAt(x, y) == 0
end

local function scaffoldId() return nil end
local function placeScaffold(_, _) return false end

--------------------------------------------------------------------
-- playerState SHIM: k.lua membaca {x, y, vx, vy, grounded, dead}.
-- GrowCity cuma memberi posisi (Gc.pos, satuan tile, tengah tile
-- (tx,ty) = (tx+1.0, ty+1.0)). Konversi ke konvensi k.lua:
--   s.x = px - 0.5   (tengah tile tx = tx+0.5, node = floor(s.x))
--   s.y = py + 0.025 (node = floor(s.y - 0.475) = baris badan)
-- vx/vy diturunkan dari delta posisi antar panggilan; grounded =
-- ada pijakan di bawah node & |vy| kecil.
--------------------------------------------------------------------
local kin = { x = nil, y = nil, vx = 0, vy = 0, t = 0 }
local function playerState()
    local px, py = Gc.pos()
    if not px then return nil end
    local sx, sy = px - 0.5, py + 0.025
    local now = os.clock()
    if kin.x and now > kin.t then
        local dt = now - kin.t
        if dt > 0.001 and dt < 0.5 then
            kin.vx = (sx - kin.x) / dt
            kin.vy = (sy - kin.y) / dt
        end
    end
    kin.x, kin.y, kin.t = sx, sy, now
    local nx, ny = floor(sx), floor(sy - 0.475)
    local grounded = realSupport(nx, ny) and abs(kin.vy) < 1.2
    return { x = sx, y = sy, vx = kin.vx, vy = kin.vy, grounded = grounded, dead = false, active = true }
end
Gc._playerState = playerState

local function startNode(s)
    local ny = floor(s.y - 0.475)
    local nx = floor(s.x)
    if realSupport(nx, ny) then return nx, ny end
    local a, b = floor(s.x - 0.3), floor(s.x + 0.3 - 0.0001)
    for _, c in ipairs({ a, b }) do
        if c ~= nx and realSupport(c, ny) then return c, ny end
    end
    return nx, ny
end

--------------------------------------------------------------------
-- INPUT OTOMATIS (pola AutoInput k.lua): status tombol ditulis para
-- eksekutor, loop ini yang menekan/melepas VIM tiap frame.
--------------------------------------------------------------------
local AutoInput = { left = false, right = false, jump = false, down = false, active = false }
Gc.autoInput = AutoInput
local appliedKey = {}
local function applyKey(name, kc, down)
    if appliedKey[name] == down then return end
    appliedKey[name] = down
    pcall(function() VIM:SendKeyEvent(down, kc, false, game) end)
end
task.spawn(function()
    while Gc.alive do
        if AutoInput.active then
            applyKey("A", Enum.KeyCode.A, AutoInput.left)
            applyKey("D", Enum.KeyCode.D, AutoInput.right)
            applyKey("Space", Enum.KeyCode.Space, AutoInput.jump)
            applyKey("S", Enum.KeyCode.S, AutoInput.down)
        else
            applyKey("A", Enum.KeyCode.A, false)
            applyKey("D", Enum.KeyCode.D, false)
            applyKey("Space", Enum.KeyCode.Space, false)
            applyKey("S", Enum.KeyCode.S, false)
        end
        task.wait()
    end
end)

local function releaseInput()
    AutoInput.left, AutoInput.right, AutoInput.jump, AutoInput.down = false, false, false, false
end

local function autoOn()
    return Gc.alive and AutoInput.active
end

local function autoBegin()
    AutoInput.active = true
end

local function autoEnd()
    AutoInput.active = false
    releaseInput()
end

local function frame()
    task.wait()
    return autoOn()
end

local function waitAuto(ms)
    task.wait(math.max(ms or 0, 30) / 1000)
    return autoOn()
end

local function setMoveStatus(t)
    Gc.moveStatus = t
end

function Gc.stopMove()
    Move.Homing = false
    autoEnd()
end

-- ---------- Antrian prioritas untuk A* (verbatim k.lua) ----------
local function heapPush(hf, hi, n, f, i)
    n = n + 1
    local k = n
    while k > 1 do
        local p = floor(k / 2)
        if hf[p] <= f then break end
        hf[k], hi[k] = hf[p], hi[p]
        k = p
    end
    hf[k], hi[k] = f, i
    return n
end

local function heapPop(hf, hi, n)
    local top = hi[1]
    local lf, li = hf[n], hi[n]
    hf[n], hi[n] = nil, nil
    n = n - 1
    if n > 0 then
        local k = 1
        while true do
            local c = k * 2
            if c > n then break end
            if c < n and hf[c + 1] < hf[c] then c = c + 1 end
            if lf <= hf[c] then break end
            hf[k], hi[k] = hf[c], hi[c]
            k = c
        end
        hf[k], hi[k] = lf, li
    end
    return top, n
end

-- ---------- A* (verbatim k.lua, guard titik drop menyusul Langkah 4) ----------
local MAX_EXPAND = 8000
local BLOCK_COST = 2
local BadEdge = {}

local function reachOffsets(R)
    return floor(R), math.ceil(-R + 0.025), floor(R + 0.025)
end

local function astar(sx, sy, goals, gx, gy, R, useBlock)
    local w = Gc.refs.world
    if not w then return nil, false, {} end
    local W, H = w.w or 100, w.h or 60
    local WH = W * H
    local dxm, dyLo, dyHi = reachOffsets(R)
    local oC, sC, bC = {}, {}, {}
    local guardIdx = nil -- Langkah 4: zona larangan titik drop (Pabrik)

    local function open(x, y)
        if x < 0 or x >= W or y >= H then return false end
        if y < 0 then return true end
        local i = y * W + x
        if i == guardIdx then return false end
        local v = oC[i]
        if v == nil then
            v = openAt(x, y)
            oC[i] = v
        end
        return v
    end

    local function sup(x, y)
        if x < 0 or x >= W or y < 0 or y >= H then return false end
        local i = y * W + x
        local v = sC[i]
        if v == nil then
            v = realSupport(x, y)
            sC[i] = v
        end
        return v
    end

    local function buildable(x, y)
        if not useBlock or x < 0 or x >= W or y < 0 or y >= H then return false end
        local i = y * W + x
        local v = bC[i]
        if v == nil then
            v = placeOk(x, y)
            bC[i] = v
        end
        return v
    end

    local function h(x, y)
        local dx = abs(gx - x) - R
        local dyRaw = gy - y
        local dy = abs(dyRaw) - R
        local vw = (dyRaw < 0) and 1.5 or 0.5
        return (dx > 0 and dx or 0) + vw * (dy > 0 and dy or 0)
    end

    local function isGoal(nx, ny)
        if goals.maxY and ny > goals.maxY then return false end
        for ty = ny + dyLo, ny + dyHi do
            if ty >= 0 and ty < H then
                local base = ty * W
                for tx = nx - dxm, nx + dxm do
                    if tx >= 0 and tx < W and goals[base + tx] and not (tx == nx and ty == ny + 1)
                        and not (goals.noSelf and tx == nx and ty == ny)
                        and not (goals.los and ty - ny >= 2 and not open(tx, ny + 1))
                        and not (goals.los and ny - ty >= 2 and not open(tx, ny - 1)) then
                        return true
                    end
                end
            end
        end
        return false
    end

    local ex, ey, ek, ec, eb = {}, {}, {}, {}, {}
    local n = 0
    local function add(x, y, kind, cost, build)
        n = n + 1
        ex[n], ey[n], ek[n], ec[n], eb[n] = x, y, kind, cost, build
    end

    local function expand(x, y)
        n = 0
        for s = -1, 1, 2 do
            local ax = x + s
            if open(ax, y) then
                if sup(ax, y) then
                    add(ax, y, "walk", 1, false)
                else
                    if buildable(ax, y + 1) then
                        add(ax, y, "walk", 1 + BLOCK_COST, true)
                    end
                    local fy = y + 1
                    while fy < H and fy - y <= 40 and open(ax, fy) and not sup(ax, fy) do
                        fy = fy + 1
                    end
                    if fy < H and open(ax, fy) and sup(ax, fy) then
                        add(ax, fy, "fall", 1 + 0.5 * (fy - y), false)
                    end
                    if open(x, y - 1) and open(x, y - 2) then
                        for dist = 2, 3 do
                            local mx = x + (dist - 1) * s
                            if not (open(mx, y) and open(mx, y - 1) and open(mx, y - 2)) then break end
                            if dist == 3 and sup(mx, y) then break end
                            local bx = x + dist * s
                            if open(bx, y - 1) and open(bx, y - 2) then
                                for k = 0, 2 do
                                    if not open(bx, y + k) then break end
                                    if sup(bx, y + k) then
                                        add(bx, y + k, "gap", dist + 0.5 + 0.5 * k, false)
                                        break
                                    end
                                end
                            end
                        end
                    end
                end
            end
            for dy = 1, 3 do
                if not open(x, y - dy) then break end
                if open(x, y - dy - 1) and open(ax, y - dy) and sup(ax, y - dy) and open(ax, y - dy - 1) then
                    add(ax, y - dy, "jump", 1 + 1.5 * dy, false)
                end
            end
            for dy = 1, 2 do
                if open(x, y - 1) and (dy == 1 or open(x, y - 2)) and open(ax, y - dy) and sup(ax, y - dy)
                    and not (open(x, y - dy - 1) and open(ax, y - dy - 1)) then
                    add(ax, y - dy, "stair", 3 + 1.5 * dy, false)
                end
            end
        end
        if useBlock and open(x, y - 1) and open(x, y - 2) and open(x, y - 3) and buildable(x, y) then
            add(x, y - 1, "pillar", 2 + BLOCK_COST, true)
        end
        return n
    end

    local startI = sy * W + sx
    local g, came, kind, buildOf, closed = { [startI] = 0 }, {}, {}, {}, {}
    local hf, hi, hn = {}, {}, 0
    hn = heapPush(hf, hi, hn, h(sx, sy), startI)
    local expanded = 0
    local now = os.clock()

    while hn > 0 do
        local cur
        cur, hn = heapPop(hf, hi, hn)
        if not closed[cur] then
            closed[cur] = true
            local cx, cy = cur % W, floor(cur / W)
            if isGoal(cx, cy) then
                local path = {}
                local i = cur
                while i ~= startI do
                    local p = came[i]
                    table.insert(path, 1, {
                        fx = p % W, fy = floor(p / W), x = i % W, y = floor(i / W),
                        kind = kind[i], build = buildOf[i], key = p * WH + i,
                    })
                    i = p
                end
                return path, false, closed
            end
            expanded = expanded + 1
            if expanded > MAX_EXPAND then return nil, false, closed end
            if expanded % 400 == 0 then
                task.wait()
                if not autoOn() then return nil, false, closed end
            end
            local gc = g[cur]
            local cnt = expand(cx, cy)
            for k = 1, cnt do
                local ni = ey[k] * W + ex[k]
                if not closed[ni] then
                    local bad = BadEdge[cur * WH + ni]
                    if not (bad and bad > now) then
                        local ng = gc + ec[k]
                        local old = g[ni]
                        if old == nil or ng < old then
                            g[ni], came[ni], kind[ni], buildOf[ni] = ng, cur, ek[k], eb[k]
                            hn = heapPush(hf, hi, hn, ng + h(ex[k], ey[k]), ni)
                        end
                    end
                end
            end
        end
    end
    return nil, true, closed
end
Gc._astar = astar

-- ---------- Eksekutor langkah (verbatim k.lua, sintaks Lua standar) ----------
local function steerX(s, targetX, tol)
    local dx = targetX - s.x
    local vx = s.vx or 0
    local decel = s.grounded and 48 or 17
    local dir = 0
    if abs(dx) > tol then
        dir = dx > 0 and 1 or -1
        if vx * dir > 0 and (vx * vx) / (2 * decel) >= abs(dx) - tol * 0.5 then
            dir = 0
        end
    end
    AutoInput.left = dir < 0
    AutoInput.right = dir > 0
end

local function execWalk(tx, ty)
    local cx = tx + 0.5
    local s0 = playerState()
    if not s0 then return false end
    local limit = 1.5 + abs(cx - s0.x) * 0.35
    local t0 = os.clock()
    while frame() do
        local s = playerState()
        if not s or s.dead then return false end
        local nx, ny = floor(s.x), floor(s.y - 0.475)
        if s.grounded and ny ~= ty then return false end
        steerX(s, cx, 0.1)
        if nx == tx and abs(s.x - cx) <= 0.2 and s.grounded and abs(s.vx or 0) < 2 then
            AutoInput.left, AutoInput.right = false, false
            return true
        end
        if os.clock() - t0 > limit then return false end
    end
    return false
end

local function execFall(e)
    local cx = e.x + 0.5
    local limit = 1.5 + 0.3 * (e.y - e.fy)
    local t0 = os.clock()
    while frame() do
        local s = playerState()
        if not s or s.dead then return false end
        steerX(s, cx, 0.1)
        if s.grounded then
            local nx, ny = floor(s.x), floor(s.y - 0.475)
            if ny == e.y then
                if nx == e.x and abs(s.x - cx) <= 0.25 then return true end
            elseif ny ~= e.fy then
                return false
            end
        end
        if os.clock() - t0 > limit then return false end
    end
    return false
end

local function execJump(e)
    if not execWalk(e.fx, e.fy) then return false end
    local dy = e.fy - e.y
    local top = e.y + 1
    local releaseY = top - ((dy == 1) and 0 or 0.4)
    local cx = e.x + 0.5
    releaseInput()
    if not frame() then return false end
    AutoInput.jump = true
    local t0 = os.clock()
    local airborne = false
    while frame() do
        local s = playerState()
        if not s or s.dead then return false end
        if not s.grounded then airborne = true end
        if AutoInput.jump and (s.y <= releaseY or (airborne and (s.vy or 0) >= 0)) then
            AutoInput.jump = false
        end
        if s.y <= top + 0.25 then
            steerX(s, cx, 0.1)
        else
            steerX(s, e.fx + 0.5, 0.15)
        end
        if airborne and s.grounded then
            local nx, ny = floor(s.x), floor(s.y - 0.475)
            if ny == e.y then
                if nx == e.x and abs(s.x - cx) <= 0.25 then
                    AutoInput.jump = false
                    return true
                end
            else
                return false
            end
        end
        if not airborne and os.clock() - t0 > 0.35 then return false end
        if os.clock() - t0 > 1.8 then return false end
    end
    return false
end

local function execGap(e)
    if not execWalk(e.fx, e.fy) then return false end
    local s0 = playerState()
    if not s0 then return false end
    local dir = (e.x > e.fx) and 1 or -1
    local takeoff = e.fx + 0.5 + dir * 0.6
    local startY = s0.y
    local cx = e.x + 0.5
    releaseInput()
    local t0 = os.clock()
    local jumped, airborne, jumpAt = false, false, 0
    while frame() do
        local s = playerState()
        if not s or s.dead then return false end
        if not jumped then
            AutoInput.left, AutoInput.right = dir < 0, dir > 0
            if (s.x - takeoff) * dir >= 0 or not s.grounded then
                jumped, jumpAt = true, os.clock()
                AutoInput.jump = s.grounded
            end
        else
            if not s.grounded then airborne = true end
            if AutoInput.jump and (s.y <= startY - 1 or (airborne and (s.vy or 0) >= 0)) then
                AutoInput.jump = false
            end
            steerX(s, cx, 0.1)
            if airborne and s.grounded then
                local nx, ny = floor(s.x), floor(s.y - 0.475)
                if ny == e.y then
                    if nx == e.x and abs(s.x - cx) <= 0.25 then return true end
                else
                    return false
                end
            end
            if not airborne and os.clock() - jumpAt > 0.35 then return false end
        end
        if os.clock() - t0 > 2.2 then return false end
    end
    return false
end

-- Tangga lahan: rapat ke dinding, lompat, arah ditekan SESUDAH badan naik.
local function execStair(e)
    if not execWalk(e.fx, e.fy) then return false end
    local dir = (e.x > e.fx) and 1 or -1
    local top = e.y + 1
    local hug = e.fx + 0.5 + dir * 0.17
    for try = 1, 3 do
        local t0 = os.clock()
        while frame() do
            local s = playerState()
            if not s or s.dead then return false end
            steerX(s, hug, 0.03)
            if abs(s.x - hug) <= 0.06 and abs(s.vx or 0) < 1 then break end
            if os.clock() - t0 > 0.8 then break end
        end
        releaseInput()
        if not frame() then return false end
        local s0 = playerState()
        if not s0 then return false end
        local y0 = s0.y
        AutoInput.jump = true
        t0 = os.clock()
        local airborne, landed = false, nil
        while frame() do
            local s = playerState()
            if not s or s.dead then return false end
            if not s.grounded then airborne = true end
            if AutoInput.jump and (s.y <= top - 0.1 or (airborne and (s.vy or 0) >= 0)) then
                AutoInput.jump = false
            end
            local press = (try == 1 and s.y <= top + 0.02) or (try == 2 and s.y <= y0 - 0.15) or (try == 3 and s.y <= top + 0.25)
            if airborne and press then
                AutoInput.right, AutoInput.left = dir > 0, dir < 0
            else
                steerX(s, hug, 0.03)
            end
            if airborne and s.grounded then
                landed = floor(s.y - 0.475)
                break
            end
            if not airborne and os.clock() - t0 > 0.35 then break end
            if os.clock() - t0 > 1.8 then break end
        end
        releaseInput()
        if landed == e.y then
            return execWalk(e.x, e.y)
        end
        if landed ~= nil and landed ~= e.fy then return false end
        if not execWalk(e.fx, e.fy) then return false end
    end
    return false
end
Move.execStair = execStair

local function execPillar(e)
    if not execWalk(e.fx, e.fy) then return false end
    if fgIdAt(e.fx, e.fy) ~= 0 then return false end
    releaseInput()
    if not frame() then return false end
    AutoInput.jump = true
    local t0 = os.clock()
    local placed, airborne = false, false
    while frame() do
        local s = playerState()
        if not s or s.dead then return false end
        if not s.grounded then airborne = true end
        steerX(s, e.fx + 0.5, 0.12)
        if AutoInput.jump and (s.y < e.fy - 0.9 or (airborne and (s.vy or 0) >= 0)) then
            AutoInput.jump = false
        end
        if not placed and airborne and s.y < e.fy - 0.25 and ((s.vy or 0) > -6 or s.y < e.fy - 0.8) then
            placed = placeScaffold(e.fx, e.fy)
            if not placed then return false end
        end
        if s.grounded and airborne then
            local nx, ny = floor(s.x), floor(s.y - 0.475)
            return placed and nx == e.x and ny == e.y
        end
        if not airborne and os.clock() - t0 > 0.35 then return false end
        if os.clock() - t0 > 1.8 then return false end
    end
    return false
end

local function followPath(path)
    local i = 1
    while i <= #path do
        if not autoOn() then return false end
        local e = path[i]
        local last, ok = i, false
        if e.kind == "walk" then
            local dir = e.x - e.fx
            while path[last + 1] and path[last + 1].kind == "walk" and (path[last + 1].x - path[last + 1].fx) == dir do
                last = last + 1
            end
            local anyBuild = false
            for j = i, last do
                if path[j].build then
                    anyBuild = true
                    break
                end
            end
            if anyBuild then
                ok = true
                for j = i, last do
                    local st = path[j]
                    if st.build and not realSupport(st.x, st.y) then
                        setMoveStatus(("Taruh block pijakan (%d,%d)"):format(st.x, st.y + 1))
                        if not placeScaffold(st.x, st.y + 1) or not waitAuto(120) then
                            ok = false
                            break
                        end
                    end
                    if not execWalk(st.x, st.y) then
                        ok = false
                        break
                    end
                end
            else
                setMoveStatus(("Jalan ke (%d,%d)"):format(path[last].x, path[last].y))
                ok = execWalk(path[last].x, path[last].y)
            end
        elseif e.kind == "pillar" then
            setMoveStatus(("Naik pakai block ke (%d,%d)"):format(e.x, e.y))
            ok = execPillar(e)
        elseif e.kind == "fall" then
            setMoveStatus(("Turun ke (%d,%d)"):format(e.x, e.y))
            ok = execFall(e)
        elseif e.kind == "jump" then
            setMoveStatus(("Lompat ke (%d,%d)"):format(e.x, e.y))
            ok = execJump(e)
        elseif e.kind == "gap" then
            setMoveStatus(("Lompati lubang ke (%d,%d)"):format(e.x, e.y))
            ok = execGap(e)
        elseif e.kind == "stair" then
            setMoveStatus(("Naik tangga ke (%d,%d)"):format(e.x, e.y))
            ok = execStair(e)
        end
        releaseInput()
        if not ok then
            BadEdge[e.key] = os.clock() + ((e.kind == "stair") and 5 or 20)
            return false
        end
        i = last + 1
    end
    return true
end

-- Jalan ke 1 tile tertentu (verbatim walkTo k.lua, shim disesuaikan).
local function walkTo(tx, ty, maxSec)
    local w = Gc.refs.world
    if not w then return false end
    local W, H = w.w or 100, w.h or 60
    if tx < 0 or ty < 0 or tx >= W or ty >= H then return false end
    Move.Homing = true
    autoBegin()
    local goal = { [ty * W + tx] = true }
    local t0, ok = os.clock(), false
    while alive() and Move.Homing and os.clock() - t0 < (maxSec or 30) do
        local s = playerState()
        if not s or s.dead then
            task.wait(0.3)
        else
            local sx, sy = startNode(s)
            if sx == tx and sy == ty and s.grounded then
                ok = true
                break
            end
            local path = astar(sx, sy, goal, tx, ty, 0.5, false)
            if not path then break end
            if #path > 0 then followPath(path) end
            releaseInput()
            task.wait(0.15)
        end
    end
    Move.Homing = false
    autoEnd()
    return ok
end
Gc.walkTo = walkTo

--------------------------------------------------------------------
-- UI (WindUI, gaya k.lua) — Langkah 1: Status + Tes Gerak + Setelan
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

local testTarget = { x = 50, y = 35 }

local function buildWindUI(WindUI)
    Window = WindUI:CreateWindow({
        Title = "GrowCity",
        Icon = "sprout",
        Author = "v" .. Gc.version .. " | Rebuild (k.lua)",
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
                Gc.refresh()
            end,
        })
    end)
    safeUi(function()
        statusTab:Button({
            Title = "Unload Script",
            Desc = "Matikan GrowCity & tutup window",
            Callback = function()
                Gc.unload()
            end,
        })
    end)

    -- TAB TES GERAK -----------------------------------------------------------
    local testTab = makeTab("Tes Gerak", "footprints", "farm")
    local tBox = box(testTab, "Jalan ke Target (walkTo k.lua)", true)
    safeUi(function()
        Gc.ui.testResult = testTab:Paragraph({ Title = "Hasil Tes", Desc = "-" })
    end)
    safeUi(function()
        tBox:Slider({
            Title = "Target X",
            Step = 1,
            Value = { Min = 0, Max = 99, Default = testTarget.x },
            Callback = function(v)
                v = tonumber(v)
                if v then testTarget.x = math.floor(v) end
            end,
        })
    end)
    safeUi(function()
        tBox:Slider({
            Title = "Target Y",
            Step = 1,
            Value = { Min = 0, Max = 59, Default = testTarget.y },
            Callback = function(v)
                v = tonumber(v)
                if v then testTarget.y = math.floor(v) end
            end,
        })
    end)
    safeUi(function()
        tBox:Button({
            Title = "Jalan ke Target",
            Desc = "A* + eksekutor k.lua (walk/fall/jump/gap/stair)",
            Callback = function()
                local tx, ty = testTarget.x, testTarget.y
                setTestResult(("jalan ke (%d,%d)..."):format(tx, ty))
                task.spawn(function()
                    local ok = Gc.walkTo(tx, ty, 45)
                    local cx, cy = Gc.tile()
                    setTestResult(("walkTo (%d,%d): %s — posisi akhir tile %s,%s"):format(
                        tx, ty, ok and "SAMPAI" or "GAGAL", tostring(cx), tostring(cy)))
                end)
            end,
        })
    end)
    safeUi(function()
        tBox:Button({
            Title = "Berhenti",
            Desc = "Hentikan gerakan yang sedang jalan",
            Callback = function()
                Gc.stopMove()
                setTestResult("dihentikan manual")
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
            Desc = "GrowCity v" .. Gc.version .. " — REBUILD basis k.lua. Langkah 1: fondasi adapter + tumpukan gerak k.lua. Auto Farm, Farmer & Pabrik menyusul bertahap.",
        })
    end)
end

local function buildFallbackPanel()
    local pg = LP and LP:FindFirstChildOfClass("PlayerGui")
    if not pg then return end
    local gui = Instance.new("ScreenGui")
    gui.Name = "GrowCityFallback"
    gui.ResetOnSpawn = false
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.fromOffset(430, 120)
    lbl.Position = UDim2.fromOffset(10, 10)
    lbl.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
    lbl.TextColor3 = Color3.fromRGB(235, 235, 235)
    lbl.TextSize = 13
    lbl.Font = Enum.Font.Code
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextYAlignment = Enum.TextYAlignment.Top
    lbl.Text = "GrowCity: panel fallback"
    lbl.Parent = gui
    gui.Parent = pg
    fallbackGui, fallbackLabel = gui, lbl
end

--------------------------------------------------------------------
-- TEKS STATUS
--------------------------------------------------------------------
local function statusText()
    local R = Gc.refs
    local lines = {}
    lines[#lines + 1] = "GrowCity v" .. Gc.version .. " (Rebuild, basis k.lua)"
    lines[#lines + 1] = "World: " .. (R.world and tostring(R.world.name) or "-")
        .. " | Inv: " .. (R.inv and "OK" or "-")
        .. " | QB: " .. (R.qb and "OK" or "-")
        .. " | Tile: " .. (R.tile and "OK" or "-")
        .. " | Pohon: " .. (R.tree and "OK" or "-")
        .. " | Aksi: " .. ((Gc.api.tryBreak and Gc.api.tryPlace and Gc.api.tryPlant) and "OK" or "-")
    local px, py = Gc.pos()
    if px then
        local tx, ty = Gc.tile()
        lines[#lines + 1] = ("Posisi: %.2f, %.2f (tile %d, %d)"):format(px, py, tx, ty)
    else
        lines[#lines + 1] = "Posisi: belum terbaca"
    end
    lines[#lines + 1] = "Gerak: " .. tostring(Gc.moveStatus)
    return table.concat(lines, "\n")
end

function Gc.unload()
    Gc.alive = false
    if Gc.stopMove then Gc.stopMove() end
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

task.spawn(function()
    local tries = 0
    while Gc.alive and tries < 30 do
        if Gc.refresh() then break end
        tries = tries + 1
        task.wait(1)
    end
    if Gc.refs.world then
        logLine("Terhubung. Status hidup.")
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
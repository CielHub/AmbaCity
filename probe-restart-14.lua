-- PROBE RESTART-14: Jalur ASSIGN — pilih item di LUAR slot cepat
-- Target uji: Dirt Seed id 3 (ada di backpack/cells, BELUM assigned).
-- Yang sudah diketahui (R7/R9):
--   * assigned = {18, 14, 15, 2}; step() cuma bisa memilih di dalam
--     assigned. Item luar assigned belum bisa dipilih script.
--   * assign(params=3: self, id, ?) = jalur tap cell backpack:
--     memasukkan id ke assigned + set index + select + memanggil
--     callback onItemSelected -> GameClient selectItem(id).
-- Isi probe:
--   FASE A (read-only): bedah method assign (constants/upvalue),
--     kejar callback onItemSelected -> fungsi selectItem di tabel
--     state GameClient, bedah juga.
--   FASE B (tes terkontrol, gerbang ketat): panggil kandidat SATU per
--     SATU, berhenti di kandidat pertama yang berdampak:
--       1) qb:assign(3, nil)
--       2) selectItem(3) langsung (kalau ketemu)
--     Sesudah tiap panggilan: baca-balik assigned/index/selectedId.
--   FASE C: catat layout assigned AKHIR apa adanya. PERHATIAN: tes ini
--     MEMANG mungkin mengubah isi slot cepat (itu yang dibuktikan);
--     layout awal dicetak di hasil sebagai patokan pemulihan manual.
-- Gerbang batal: id 3 tidak berstok / sudah assigned / qb tidak ketemu
-- -> FASE B dilewati, cuma bedah yang jalan.

local P = { lines = {} }
local function add(s)
    s = tostring(s)
    P.lines[#P.lines + 1] = s
    print("[R14] " .. s)
end

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer
local Shared = RS:WaitForChild("Shared", 15)

add("=== PROBE RESTART-14 : JALUR ASSIGN (target id 3) ===")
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
local QBClass = reqModule("Quickbar")
local ItemDB = reqModule("ItemDB")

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

local qb, inv = nil, nil
local gcArr = scanGc()
if gcArr then
    for _, o in ipairs(gcArr) do
        if type(o) == "table" then
            if not qb and isInstOf(o, QBClass) then
                qb = o
            elseif not inv and type(o.counts) == "table" and type(o.order) == "table" then
                inv = o
            end
        end
    end
end
add("quickbar: " .. (qb and "KETEMU" or "TIDAK"))
add("inventory: " .. (inv and "KETEMU" or "TIDAK"))

local function qbSelectedId()
    if qb and type(qb.selectedId) == "function" then
        local ok, res = pcall(qb.selectedId, qb)
        if ok then return res end
    end
    return nil
end
local function invCount(id)
    if inv and inv.counts then return inv.counts[id] or inv.counts[tostring(id)] or 0 end
    return 0
end
local function dumpQb(tag)
    if not qb then add(tag .. ": qb tidak ada") return end
    local a = rawget(qb, "assigned") or {}
    add(tag .. ": assigned={1=" .. tostring(a[1]) .. ", 2=" .. tostring(a[2]) .. ", 3=" .. tostring(a[3]) .. ", 4=" .. tostring(a[4])
        .. "} index=" .. tostring(rawget(qb, "index")) .. " selectedId()=" .. tostring(qbSelectedId())
        .. " toolId=" .. tostring(rawget(qb, "toolId")))
    local cells = rawget(qb, "cells")
    if type(cells) == "table" then
        local parts = {}
        for i = 1, 20 do
            local c = cells[i]
            local cid = nil
            if type(c) == "table" then cid = c.id or c.itemId or c[1] end
            if cid then parts[#parts + 1] = tostring(i) .. "=" .. tostring(cid) end
        end
        add(tag .. ": cells: " .. table.concat(parts, ", "))
    end
end

--------------------------------------------------------------------
-- ALAT BEDAH FUNGSI
--------------------------------------------------------------------
local function fnInfo(fn, label)
    add("--- " .. label .. " ---")
    local okA, np, va = pcall(debug.info, fn, "a")
    if okA then add("  params=" .. tostring(np) .. (va and " (vararg)" or "")) end
    local okC, cs = pcall(debug.getconstants, fn)
    if okC and type(cs) == "table" then
        local list = {}
        for _, c in pairs(cs) do
            local tc = type(c)
            if tc == "string" or tc == "number" or tc == "boolean" then list[#list + 1] = tostring(c) end
        end
        table.sort(list)
        add("  constants(" .. tostring(#list) .. "): " .. table.concat(list, ", "))
    end
    local okU, ups = pcall(debug.getupvalues, fn)
    if okU and type(ups) == "table" then
        local n = 0
        for _ in pairs(ups) do n = n + 1 end
        add("  upvalues=" .. tostring(n))
        for i, v in pairs(ups) do
            local tv = type(v)
            local desc = tv
            if tv == "number" or tv == "string" or tv == "boolean" then
                desc = tv .. "=" .. tostring(v)
            elseif tv == "function" then
                local okN, nm = pcall(debug.info, v, "n")
                desc = "function " .. tostring(okN and nm or "?")
            elseif tv == "table" then
                local cnt = 0
                for _ in pairs(v) do cnt = cnt + 1 end
                desc = "table(" .. tostring(cnt) .. " key)"
                if v == qb then desc = desc .. " == QB HIDUP" end
                if v == inv then desc = desc .. " == INVENTORY HIDUP" end
            end
            add("    up[" .. tostring(i) .. "] " .. desc)
        end
        return ups
    end
    return nil
end

--------------------------------------------------------------------
-- FASE A: BEDAH assign + selectItem
--------------------------------------------------------------------
add("")
add("=== FASE A : BEDAH (read-only) ===")
local assignFn = QBClass and QBClass.assign
add("Quickbar.assign: " .. (assignFn and "KETEMU" or "TIDAK"))
local selectItemFn = nil
if assignFn then
    local ups = fnInfo(assignFn, "method assign")
    -- kejar callback onItemSelected di upvalue assign
    if ups then
        for i, v in pairs(ups) do
            if type(v) == "function" then
                local okN, nm = pcall(debug.info, v, "n")
                if okN and nm == "onItemSelected" then
                    add("  >> callback onItemSelected ketemu di up[" .. tostring(i) .. "] assign")
                    local ups2 = fnInfo(v, "callback onItemSelected")
                    if ups2 then
                        for _, v2 in pairs(ups2) do
                            if type(v2) == "table" then
                                -- cari selectItem di tabel state GameClient
                                for k3, v3 in pairs(v2) do
                                    if type(v3) == "function" then
                                        local okN3, nm3 = pcall(debug.info, v3, "n")
                                        if (okN3 and nm3 == "selectItem") or k3 == "selectItem" then
                                            selectItemFn = v3
                                            add("  >> selectItem ketemu: key=" .. tostring(k3) .. " di tabel state")
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end
if selectItemFn then
    fnInfo(selectItemFn, "fungsi selectItem (GameClient)")
else
    add("selectItem: TIDAK ketemu lewat jalur upvalue assign (dicoba lagi lewat pindai gc di FASE B bila perlu)")
    -- pindai gc: fungsi bernama selectItem dari GameClient
    if gcArr then
        for _, o in ipairs(gcArr) do
            if type(o) == "function" and not selectItemFn then
                local okN, nm = pcall(debug.info, o, "n")
                if okN and nm == "selectItem" then
                    local okS, src = pcall(debug.info, o, "s")
                    if okS and type(src) == "string" and src:find("GameClient", 1, true) then
                        selectItemFn = o
                        add("selectItem ketemu lewat pindai gc (sumber GameClient)")
                        fnInfo(o, "fungsi selectItem (GameClient)")
                    end
                end
            end
        end
    end
end

--------------------------------------------------------------------
-- FASE B: TES TERKONTROL
--------------------------------------------------------------------
add("")
add("=== FASE B : TES ASSIGN id 3 ===")
local TARGET = 3
dumpQb("SEBELUM")
add("stok id 3: " .. tostring(invCount(TARGET)))
local a0 = qb and (rawget(qb, "assigned") or {}) or {}
local already = false
for i = 1, 4 do if a0[i] == TARGET then already = true end end

local gateOk = qb and invCount(TARGET) > 0 and not already
if already then
    add("id 3 SUDAH assigned — FASE B dilewati (tidak ada yang perlu dibuktikan).")
elseif not gateOk then
    add("GERBANG GAGAL (qb/stok) — FASE B dilewati.")
else
    add("TES mulai 3 detik lagi — layout assigned MUNGKIN berubah, itu tujuannya...")
    task.wait(3)
    local function changed()
        local a = rawget(qb, "assigned") or {}
        for i = 1, 4 do if a[i] == TARGET then return true end end
        return qbSelectedId() == TARGET
    end
    local proven = nil
    -- Kandidat 1: qb:assign(3, nil)
    if assignFn then
        local ok, err = pcall(assignFn, qb, TARGET, nil)
        add("kandidat 1 qb:assign(3, nil): pcall=" .. tostring(ok) .. (ok and "" or (" err=" .. tostring(err):sub(1, 120))))
        task.wait(0.8)
        dumpQb("SESUDAH kandidat 1")
        if changed() then proven = "qb:assign(id, nil)" end
    end
    -- Kandidat 2: selectItem(3)
    if not proven and selectItemFn then
        local ok, err = pcall(selectItemFn, TARGET)
        add("kandidat 2 selectItem(3): pcall=" .. tostring(ok) .. (ok and "" or (" err=" .. tostring(err):sub(1, 120))))
        task.wait(0.8)
        dumpQb("SESUDAH kandidat 2")
        if changed() then proven = "selectItem(id)" end
    end
    add("")
    if proven then
        add("VONIS: TERBUKTI — jalur pilih item luar slot cepat = " .. proven
            .. " (id 3 sekarang assigned dan/atau terpilih; lihat dump SESUDAH).")
    else
        add("VONIS: BELUM TERBUKTI — tidak ada kandidat yang mengubah assigned/selectedId.")
        add("Layout sesudah tes (harusnya sama dengan SEBELUM):")
        dumpQb("AKHIR")
    end
end

add("")
add("CATATAN: kalau slot cepat berubah dan mau balikin manual: tap item")
add("lama di backpack sesuai layout SEBELUM yang tercetak di atas.")
add("=== SELESAI PROBE RESTART-14 ===")
add("Tempel SELURUH hasil ini ke chat (tombol SALIN di panel).")

--------------------------------------------------------------------
-- PANEL (pola RESTART-11/13)
--------------------------------------------------------------------
local text = table.concat(P.lines, "\n")
pcall(function()
    if type(setclipboard) == "function" then setclipboard(text)
    elseif type(toclipboard) == "function" then toclipboard(text) end
end)

pcall(function()
    local gui = Instance.new("ScreenGui")
    gui.Name = "GCProbeRestart14"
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
    title.Text = "  PROBE RESTART-14 : ASSIGN"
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

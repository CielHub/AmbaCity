-- PROBE RESTART-13 (READ-ONLY): Bedah pohon ripe
-- Tujuan: petakan cara tahu pohon SUDAH MATANG (ripe) atau belum:
--   * Bedah class TreeRenderer: method isRipe/info/get (params,
--     constants, upvalue) — isRipe cuma DICEK panggil (predikat murni).
--   * Dump SEMUA field tiap rekaman pohon + bandingkan pohon tua
--     (ditanam lama) vs pohon baru (baru ditanam) -> field jam/umur
--     akan kelihatan bedanya.
--   * Baca semua sumber jam: os.time, tick, server time, field angka
--     di world.
-- READ-ONLY TOTAL: tidak ada tryBreak/tryPlant/tryPlace, tidak ada
-- gerak, tidak ada perubahan state. Aman dijalankan di mana saja.
-- Hasil: panel + otomatis tersalin (tombol SALIN).

local P = { lines = {} }
local function add(s)
    s = tostring(s)
    P.lines[#P.lines + 1] = s
    print("[R13] " .. s)
end

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer
local Shared = RS:WaitForChild("Shared", 15)

add("=== PROBE RESTART-13 : BEDAH POHON RIPE ===")
add("Waktu lokal executor: " .. os.date("%Y-%m-%d %H:%M:%S"))
add("PlaceId: " .. tostring(game.PlaceId) .. " | User: " .. tostring(LP and LP.Name))
add("")

--------------------------------------------------------------------
-- SUMBER JAM
--------------------------------------------------------------------
add("--- SUMBER JAM ---")
add("os.time() = " .. tostring(os.time()))
add("tick() = " .. tostring(tick()))
add("os.clock() = " .. tostring(os.clock()))
pcall(function() add("workspace:GetServerTimeNow() = " .. tostring(workspace:GetServerTimeNow())) end)
add("")

--------------------------------------------------------------------
-- MODUL & REFS
--------------------------------------------------------------------
local function reqModule(nm)
    local m = Shared and Shared:FindFirstChild(nm)
    if not m then return nil end
    local ok, res = pcall(require, m)
    if ok and type(res) == "table" then return res end
    return nil
end
local TreeClass = reqModule("TreeRenderer")
local ItemDB = reqModule("ItemDB")
add("TreeRenderer class: " .. (TreeClass and "KETEMU" or "TIDAK"))
add("ItemDB: " .. (ItemDB and "KETEMU" or "TIDAK"))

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

local world, treeInst = nil, nil
local gcArr = scanGc()
if gcArr then
    for _, o in ipairs(gcArr) do
        if type(o) == "table" then
            if not world and type(o.fg) == "table" and type(o.bg) == "table" and o.w == 100 and o.h == 60 then
                world = o
            elseif not treeInst and isInstOf(o, TreeClass) then
                treeInst = o
            end
        end
    end
end
add("world: " .. (world and tostring(world.name) or "TIDAK"))
add("instans TreeRenderer: " .. (treeInst and "KETEMU" or "TIDAK"))
add("")

if world then
    add("--- FIELD ANGKA/TABEL DI WORLD (kandidat jam global) ---")
    local keys = {}
    for k in pairs(world) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do
        local v = world[k]
        local tv = type(v)
        if tv == "number" or tv == "string" or tv == "boolean" then
            add("  world." .. tostring(k) .. " = " .. tostring(v))
        end
    end
    add("")
end

--------------------------------------------------------------------
-- BEDAH CLASS TreeRenderer
--------------------------------------------------------------------
local function fnInfo(fn)
    local parts = {}
    local okA, np, va = pcall(debug.info, fn, "a")
    if okA then parts[#parts + 1] = "params=" .. tostring(np) .. (va and " vararg" or "") end
    local okC, cs = pcall(debug.getconstants, fn)
    if okC and type(cs) == "table" then
        local list = {}
        for _, c in pairs(cs) do
            local tc = type(c)
            if tc == "string" or tc == "number" or tc == "boolean" then
                list[#list + 1] = tostring(c)
            end
        end
        table.sort(list)
        local shown = {}
        for i = 1, math.min(#list, 40) do shown[#shown + 1] = list[i] end
        parts[#parts + 1] = "constants(" .. tostring(#list) .. "): " .. table.concat(shown, ", ")
    end
    local okU, ups = pcall(debug.getupvalues, fn)
    if okU and type(ups) == "table" then
        local n = 0
        for _ in pairs(ups) do n = n + 1 end
        parts[#parts + 1] = "upvalues=" .. tostring(n)
        for i, v in pairs(ups) do
            local tv = type(v)
            local desc = tv
            if tv == "number" or tv == "string" or tv == "boolean" then desc = tv .. "=" .. tostring(v) end
            if tv == "function" then
                local okN, nm = pcall(debug.info, v, "n")
                desc = "function " .. tostring(okN and nm or "?")
            end
            parts[#parts + 1] = "  up[" .. tostring(i) .. "] " .. desc
        end
    end
    return table.concat(parts, "\n    ")
end

if TreeClass then
    add("--- METHOD TreeRenderer ---")
    local names = {}
    for k, v in pairs(TreeClass) do
        if type(v) == "function" then names[#names + 1] = k end
    end
    table.sort(names)
    for _, nm in ipairs(names) do
        add("method " .. tostring(nm) .. ":")
        add("    " .. fnInfo(TreeClass[nm]))
    end
    add("")
end

--------------------------------------------------------------------
-- DUMP POHON + TES isRipe / info / get
--------------------------------------------------------------------
local function tileAt(tx, ty)
    if not world then return 0, 0 end
    local fg, bg = 0, 0
    if type(world.fg) == "table" and type(world.fg[ty + 1]) == "table" then fg = world.fg[ty + 1][tx + 1] or 0 end
    if type(world.bg) == "table" and type(world.bg[ty + 1]) == "table" then bg = world.bg[ty + 1][tx + 1] or 0 end
    return fg, bg
end

local function dumpVal(v, depth)
    local tv = type(v)
    if tv == "table" then
        if depth and depth > 0 then return "table{...}" end
        local parts = {}
        for k, vv in pairs(v) do
            parts[#parts + 1] = tostring(k) .. "=" .. dumpVal(vv, 1)
            if #parts >= 12 then parts[#parts + 1] = "..." break end
        end
        return "{" .. table.concat(parts, ", ") .. "}"
    end
    return tostring(v)
end

local trees = (treeInst and type(treeInst.trees) == "table") and treeInst.trees or {}
local nTrees = 0
for _ in pairs(trees) do nTrees = nTrees + 1 end
add("--- POHON (" .. tostring(nTrees) .. ") ---")
if nTrees == 0 then
    add("Tidak ada pohon terbaca. Tanam 1 pohon / berdiri dekat pohon, jalankan ulang.")
end

local isRipeFn = TreeClass and TreeClass.isRipe
local infoFn = TreeClass and TreeClass.info
local getFn = TreeClass and TreeClass.get

for k, t in pairs(trees) do
    if type(t) == "table" then
        add("pohon key=" .. tostring(k) .. ":")
        local fkeys = {}
        for fk in pairs(t) do fkeys[#fkeys + 1] = fk end
        table.sort(fkeys, function(a, b) return tostring(a) < tostring(b) end)
        for _, fk in ipairs(fkeys) do
            add("    ." .. tostring(fk) .. " = " .. dumpVal(t[fk]) .. " (" .. type(t[fk]) .. ")")
        end
        if type(t.x) == "number" and type(t.y) == "number" then
            local fg = tileAt(t.x - 1, t.y - 1)
            add("    fg di tile-nya = " .. tostring(fg))
        end
        if ItemDB and t.id then
            local e = ItemDB[t.id] or ItemDB[tostring(t.id)]
            if type(e) == "table" then
                add("    ItemDB[" .. tostring(t.id) .. "]: name=" .. tostring(e.name)
                    .. " kind=" .. tostring(e.kind) .. " grow=" .. tostring(e.grow)
                    .. " maxFruit=" .. tostring(e.maxFruit))
            end
        end
        if isRipeFn then
            local variants = {
                { "Class.isRipe(tree)", function() return isRipeFn(t) end },
                { "Class.isRipe(inst, tree)", function() return isRipeFn(treeInst, t) end },
                { "Class.isRipe(tree, os.time())", function() return isRipeFn(t, os.time()) end },
                { "Class.isRipe(inst, tree, os.time())", function() return isRipeFn(treeInst, t, os.time()) end },
            }
            for _, var in ipairs(variants) do
                local ok, res = pcall(var[2])
                add("    " .. var[1] .. " -> ok=" .. tostring(ok) .. " hasil=" .. (ok and (tostring(res) .. " (" .. type(res) .. ")") or tostring(res):sub(1, 100)))
            end
        end
        if infoFn then
            local variants = {
                { "Class.info(tree)", function() return infoFn(t) end },
                { "Class.info(inst, tree)", function() return infoFn(treeInst, t) end },
            }
            for _, var in ipairs(variants) do
                local ok, res = pcall(var[2])
                add("    " .. var[1] .. " -> ok=" .. tostring(ok) .. " hasil=" .. (ok and dumpVal(res) or tostring(res):sub(1, 100)))
            end
        end
        if getFn and type(t.x) == "number" and type(t.y) == "number" then
            local variants = {
                { "Class.get(x, y)", function() return getFn(t.x, t.y) end },
                { "Class.get(inst, x, y)", function() return getFn(treeInst, t.x, t.y) end },
            }
            for _, var in ipairs(variants) do
                local ok, res = pcall(var[2])
                add("    " .. var[1] .. " -> ok=" .. tostring(ok) .. " hasil=" .. (ok and (type(res) == "table" and ("table (sama dgn rekaman? " .. tostring(res == t) .. ")") or tostring(res)) or tostring(res):sub(1, 100)))
            end
        end
        add("")
    end
end

add("--- PANDUAN VONIS (dibaca Muse) ---")
add("Kalau satu varian isRipe memberi boolean beda antara pohon tua & baru")
add("-> varian itu jalurnya. Field angka yang selisihnya = selisih umur")
add("pohon adalah field jam tanam; bandingkan dengan sumber jam di atas.")
add("")
add("=== SELESAI PROBE RESTART-13 ===")
add("Tempel SELURUH hasil ini ke chat (tombol SALIN di panel).")

--------------------------------------------------------------------
-- PANEL (pola RESTART-11)
--------------------------------------------------------------------
local text = table.concat(P.lines, "\n")
pcall(function()
    if type(setclipboard) == "function" then setclipboard(text)
    elseif type(toclipboard) == "function" then toclipboard(text) end
end)

pcall(function()
    local gui = Instance.new("ScreenGui")
    gui.Name = "GCProbeRestart13"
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
    title.Text = "  PROBE RESTART-13 : BEDAH RIPE"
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

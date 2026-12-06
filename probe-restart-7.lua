-- PROBE RESTART-7 : BEDAH QUICKBAR (GrowCity) - READ-ONLY TOTAL
-- tryPlant/tryPlace memakai item yang SEDANG TERPILIH di Quickbar
-- (selectedId). Probe ini memetakan: (A) method-method class Quickbar
-- (params/constants/upvalue), (B) instans Quickbar HIDUP + semua field-nya
-- (selectedId sekarang, isi slot), (C) kantong tryPlant/tryPlace: upvalue
-- mana yang == instans Quickbar / inventory / world.
-- TIDAK memanggil fungsi aksi apa pun, TIDAK mengubah state.
-- Boleh dijalankan di mana saja di dalam world. Jalankan SEKALI.

local P = { lines = {} }

local function add(s)
    s = tostring(s)
    P.lines[#P.lines + 1] = s
    print("[GCPROBE7] " .. s)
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

local function describe(v, depth)
    local t = type(v)
    if t == "number" then return "num " .. fmt(v) end
    if t == "string" then return "str '" .. v:sub(1, 40) .. "'" end
    if t == "boolean" then return "bool " .. tostring(v) end
    if t == "function" then
        local okN, nm = pcall(debug.info, v, "n")
        return "fn " .. (okN and tostring(nm) or "?")
    end
    if t == "table" then
        if v == P.world then return "tbl == WORLD HIDUP" end
        if v == P.inv then return "tbl == INVENTORY HIDUP" end
        if v == P.qbInst then return "tbl == QUICKBAR HIDUP" end
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        local parts = {}
        local lim = (depth and depth > 0) and 24 or 12
        for i, k in ipairs(keys) do
            if i > lim then parts[#parts + 1] = "..." break end
            local val = v[k]
            local vt = type(val)
            if vt == "table" and depth and depth > 0 then
                parts[#parts + 1] = tostring(k) .. "={" .. describe(val, depth - 1):gsub("^tbl ", "") .. "}"
            elseif vt == "number" or vt == "string" or vt == "boolean" then
                parts[#parts + 1] = tostring(k) .. "=" .. tostring(val)
            else
                parts[#parts + 1] = tostring(k) .. ":" .. vt
            end
        end
        return "tbl[" .. tostring(#keys) .. "] " .. table.concat(parts, ", ")
    end
    return t
end

--------------------------------------------------------------------
add("=== PROBE RESTART-7 : BEDAH QUICKBAR ===")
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

local function findQbInst()
    if P.qbInst then return P.qbInst end
    if not (P.gc and P.qbClass) then return nil end
    for _, o in ipairs(P.gc) do
        if type(o) == "table" then
            local mt = getmetatable(o)
            if type(mt) == "table" and (mt == P.qbClass or mt.__index == P.qbClass) then
                P.qbInst = o
                return o
            end
        end
    end
    return nil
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
                    if okN and nm == wantName then return v end
                end
            end
        end
    end
    return nil
end

local function fnParams(fn)
    local okA, np, va = pcall(debug.info, fn, "a")
    if okA then return tostring(np) .. (va and " +vararg" or "") end
    return "?"
end

local function fnConstants(fn, lim)
    local out = {}
    local okC, cs = pcall(debug.getconstants, fn)
    if okC and type(cs) == "table" then
        for _, c in pairs(cs) do
            local tc = type(c)
            if tc == "string" or tc == "number" or tc == "boolean" then
                out[#out + 1] = tostring(c)
            else
                out[#out + 1] = "<" .. tc .. ">"
            end
            if #out >= (lim or 40) then break end
        end
    end
    return out
end

--------------------------------------------------------------------
findWorld()
findInv()
local qb = findQbInst()

add("")
add("--- A. CLASS Quickbar (method & tanda tangan) ---")
if P.qbClass then
    local names = {}
    for k, v in pairs(P.qbClass) do
        if type(v) == "function" then names[#names + 1] = k end
    end
    table.sort(names)
    add("jumlah method: " .. tostring(#names))
    for _, nm in ipairs(names) do
        local fn = P.qbClass[nm]
        add("  " .. tostring(nm) .. " (params=" .. fnParams(fn) .. ")")
        local cs = fnConstants(fn, 30)
        if #cs > 0 then add("    constants: " .. table.concat(cs, ", ")) end
    end
    -- field non-fungsi di class (default?)
    local cfields = {}
    for k, v in pairs(P.qbClass) do
        if type(v) ~= "function" then cfields[#cfields + 1] = tostring(k) .. "=" .. describe(v, 0) end
    end
    if #cfields > 0 then add("  field class: " .. table.concat(cfields, " ; ")) end
else
    add("class Quickbar TIDAK KETEMU via require")
end

add("")
add("--- B. INSTANS Quickbar HIDUP ---")
if qb then
    add("instans: KETEMU")
    local keys = {}
    for k in pairs(qb) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    add("jumlah field: " .. tostring(#keys))
    for _, k in ipairs(keys) do
        add("  ." .. tostring(k) .. " = " .. describe(qb[k], 1))
    end
else
    add("instans: TIDAK KETEMU via metatable class")
    -- cadangan: tabel yang punya field selectedId + method select
    if P.gc then
        local cand = 0
        for _, o in ipairs(P.gc) do
            if type(o) == "table" and rawget(o, "selectedId") ~= nil then
                cand = cand + 1
                if cand <= 3 then add("  kandidat rawget selectedId: " .. describe(o, 1)) end
            end
        end
        add("  total kandidat selectedId: " .. tostring(cand))
    end
end

add("")
add("--- C. KANTONG tryPlant & tryPlace ---")
for _, want in ipairs({ "tryPlant", "tryPlace" }) do
    local fn = harvestFn(want)
    if fn then
        add(want .. ": KETEMU (params=" .. fnParams(fn) .. ")")
        local cs = fnConstants(fn, 40)
        if #cs > 0 then add("  constants: " .. table.concat(cs, ", ")) end
        local okU, ups = pcall(debug.getupvalues, fn)
        if okU and type(ups) == "table" then
            local idx = {}
            for k in pairs(ups) do idx[#idx + 1] = k end
            table.sort(idx, function(a, b) return tostring(a) < tostring(b) end)
            for _, k in ipairs(idx) do
                add("  up[" .. tostring(k) .. "] = " .. describe(ups[k], 0))
            end
        end
    else
        add(want .. ": TIDAK KETEMU")
    end
end

add("")
add("--- D. RINGKASAN BUAT KEPUTUSAN ---")
if qb then
    add("selectedId sekarang: " .. describe(rawget(qb, "selectedId"), 0))
    add("selectedIndex sekarang: " .. describe(rawget(qb, "selectedIndex"), 0))
    add("selected sekarang: " .. describe(rawget(qb, "selected"), 0))
end
if P.inv then
    local parts = {}
    for _, id in ipairs(P.inv.order or {}) do
        parts[#parts + 1] = tostring(id) .. "x" .. tostring(P.inv.counts[id])
    end
    add("isi inventory (order): " .. table.concat(parts, ", "))
end
add("CATATAN: probe ini read-only; cara MENULIS pilihan (method select vs tulis")
add("field langsung vs tap UI) diputuskan dari data di atas, dites di probe aksi.")

--------------------------------------------------------------------
add("")
add("=== SELESAI PROBE RESTART-7 ===")
add("Tempel SELURUH hasil ini ke chat (tombol SALIN di panel).")

--------------------------------------------------------------------
-- PANEL (sama seperti RESTART-1..6)
--------------------------------------------------------------------
local text = table.concat(P.lines, "\n")
pcall(function()
    if type(setclipboard) == "function" then setclipboard(text)
    elseif type(toclipboard) == "function" then toclipboard(text) end
end)

pcall(function()
    local gui = Instance.new("ScreenGui")
    gui.Name = "GCProbeRestart7"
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
    title.Text = "  PROBE RESTART-7 : BEDAH QUICKBAR"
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

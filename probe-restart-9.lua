-- PROBE RESTART-9 : BURU PEMANGGIL METHOD QUICKBAR (GrowCity) - READ-ONLY
-- RESTART-8 membuktikan clickToolSlot BUKAN pemilih slot cepat (dia handler
-- slot tool, toggle Fist<->Wrench). Probe ini mencari SIAPA yang memanggil
-- select/step/assign/selectedId di game asli & argumen apa yang diteruskan:
--   A. Bedah constants PENUH + upvalue method-method Quickbar.
--   B. Pindai SEMUA fungsi: constants-nya menyebut nama method target?
--   C. Fungsi GameClient/Quickbar yang memegang instans/class Quickbar
--      di upvalue-nya (kandidat handler tombol/keyboard).
--   D. Bedah callback instans onItemSelected (handler GameClient).
-- TIDAK memanggil fungsi game apa pun. Boleh di mana saja di world.

local P = { lines = {} }

local function add(s)
    s = tostring(s)
    P.lines[#P.lines + 1] = s
    print("[GCPROBE9] " .. s)
end

local function fmt(n)
    if type(n) ~= "number" then return tostring(n) end
    return string.format("%.3f", n)
end

local TARGETS = {
    clickToolSlot = true, toggleTool = true, select = true, step = true,
    assign = true, selectedId = true, onItemSelected = true,
    applyPreferences = true,
}

local function describe(v)
    local t = type(v)
    if t == "number" then return "num " .. fmt(v) end
    if t == "string" then return "str '" .. v:sub(1, 40) .. "'" end
    if t == "boolean" then return "bool " .. tostring(v) end
    if t == "function" then
        local okN, nm = pcall(debug.info, v, "n")
        return "fn " .. (okN and tostring(nm) or "?")
    end
    if t == "table" then
        if v == P.qbInst then return "tbl == QUICKBAR HIDUP" end
        if v == P.qbClass then return "tbl == CLASS Quickbar" end
        if v == P.world then return "tbl == WORLD HIDUP" end
        if v == P.inv then return "tbl == INVENTORY HIDUP" end
        local n = 0
        for _ in pairs(v) do n = n + 1 end
        return "tbl[" .. tostring(n) .. "]"
    end
    return t
end

--------------------------------------------------------------------
add("=== PROBE RESTART-9 : BURU PEMANGGIL QUICKBAR ===")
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

local function fnHead(fn)
    local okS, src = pcall(debug.info, fn, "s")
    local okN, nm = pcall(debug.info, fn, "n")
    local okA, np, va = pcall(debug.info, fn, "a")
    return (okS and tostring(src) or "?"), (okN and tostring(nm) or "?"),
        (okA and (tostring(np) .. (va and "+var" or "")) or "?")
end

local function fnConstants(fn, lim)
    local out, strs = {}, {}
    local okC, cs = pcall(debug.getconstants, fn)
    if okC and type(cs) == "table" then
        for _, c in pairs(cs) do
            local tc = type(c)
            if tc == "string" then
                out[#out + 1] = c
                strs[c] = true
            elseif tc == "number" or tc == "boolean" then
                out[#out + 1] = tostring(c)
            else
                out[#out + 1] = "<" .. tc .. ">"
            end
            if #out >= (lim or 80) then break end
        end
    end
    return out, strs
end

local function fnUpvalues(fn)
    local out = {}
    local okU, ups = pcall(debug.getupvalues, fn)
    if okU and type(ups) == "table" then
        for k, v in pairs(ups) do out[k] = v end
    end
    return out
end

local function dumpFn(label, fn, constLim)
    local src, nm, prm = fnHead(fn)
    add(label .. ": " .. nm .. " (params=" .. prm .. ") src=" .. src)
    local cs = fnConstants(fn, constLim or 80)
    if #cs > 0 then add("  constants: " .. table.concat(cs, ", ")) end
    local ups = fnUpvalues(fn)
    local idx = {}
    for k in pairs(ups) do idx[#idx + 1] = k end
    table.sort(idx, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(idx) do
        add("  up[" .. tostring(k) .. "] = " .. describe(ups[k]))
    end
end

--------------------------------------------------------------------
findWorld()
findInv()
local qb = findQbInst()
add("quickbar: " .. (qb and "KETEMU" or "TIDAK KETEMU")
    .. " | index=" .. tostring(qb and rawget(qb, "index"))
    .. " | toolId=" .. tostring(qb and rawget(qb, "toolId")))

add("")
add("--- A. BEDAH METHOD QUICKBAR (constants penuh) ---")
if P.qbClass then
    for _, nm in ipairs({ "select", "step", "assign", "clickToolSlot", "toggleTool", "selectedId" }) do
        local fn = P.qbClass[nm]
        if type(fn) == "function" then
            dumpFn("method " .. nm, fn, 80)
        else
            add("method " .. nm .. ": bukan fungsi / tidak ada")
        end
        add("")
    end
else
    add("class Quickbar tidak ketemu")
end

add("--- B. PEMANGGIL: fungsi yang constants-nya menyebut method target ---")
local hits = {}
local totalFn = 0
if P.gc then
    for _, o in ipairs(P.gc) do
        if type(o) == "function" then
            totalFn = totalFn + 1
            local _, strs = fnConstants(o, 200)
            local mentioned = {}
            for name in pairs(TARGETS) do
                if strs[name] then mentioned[#mentioned + 1] = name end
            end
            if #mentioned > 0 then
                -- kecualikan method Quickbar itu sendiri (sudah dibedah di A)
                local isSelf = false
                if P.qbClass then
                    for _, v in pairs(P.qbClass) do if v == o then isSelf = true break end end
                end
                if not isSelf then
                    hits[#hits + 1] = { fn = o, mentioned = mentioned }
                end
            end
        end
    end
end
add("total fungsi terpindai: " .. tostring(totalFn) .. " | pemanggil ketemu: " .. tostring(#hits))
for i, h in ipairs(hits) do
    if i > 40 then add("  ... (dipotong, total " .. tostring(#hits) .. ")") break end
    local src, nm, prm = fnHead(h.fn)
    add("  [" .. tostring(i) .. "] " .. nm .. " (params=" .. prm .. ") src=" .. src
        .. " menyebut: " .. table.concat(h.mentioned, ", "))
    local cs = fnConstants(h.fn, 60)
    add("      constants: " .. table.concat(cs, ", "))
    local ups = fnUpvalues(h.fn)
    local marks = {}
    for k, v in pairs(ups) do
        if v == P.qbInst then marks[#marks + 1] = "up[" .. tostring(k) .. "]==QB HIDUP" end
        if v == P.qbClass then marks[#marks + 1] = "up[" .. tostring(k) .. "]==CLASS QB" end
    end
    if #marks > 0 then add("      pegang: " .. table.concat(marks, ", ")) end
end

add("")
add("--- C. FUNGSI GameClient/Quickbar YANG MEMEGANG QB DI UPVALUE ---")
local holders = {}
if P.gc then
    for _, o in ipairs(P.gc) do
        if type(o) == "function" then
            local okS, src = pcall(debug.info, o, "s")
            if okS and type(src) == "string" and (src:find("GameClient", 1, true) or src:find("Quickbar", 1, true)) then
                local ups = fnUpvalues(o)
                for _, v in pairs(ups) do
                    if v == P.qbInst or v == P.qbClass then
                        holders[#holders + 1] = o
                        break
                    end
                end
            end
        end
    end
end
add("jumlah: " .. tostring(#holders))
for i, fn in ipairs(holders) do
    if i > 30 then add("  ... (dipotong)") break end
    local src, nm, prm = fnHead(fn)
    local already = false
    for _, h in ipairs(hits) do if h.fn == fn then already = true break end end
    add("  [" .. tostring(i) .. "] " .. nm .. " (params=" .. prm .. ") src=" .. src .. (already and "  (sudah di B)" or ""))
    if not already then
        local cs = fnConstants(fn, 50)
        if #cs > 0 then add("      constants: " .. table.concat(cs, ", ")) end
    end
end

add("")
add("--- D. CALLBACK INSTANS: onItemSelected & kawan-kawan ---")
if qb then
    for _, nm in ipairs({ "onItemSelected", "onWear", "onDrop", "onOpenPack" }) do
        local fn = rawget(qb, nm)
        if type(fn) == "function" then
            dumpFn("callback " .. nm, fn, 80)
            add("")
        else
            add("callback " .. nm .. ": " .. type(fn))
        end
    end
else
    add("instans tidak ketemu")
end

add("CATATAN: dari B/C ketahuan jalur resmi ganti pilihan (keyboard/tombol/")
add("callback). Argumen persisnya dikonfirmasi dari constants pemanggilnya.")

--------------------------------------------------------------------
add("")
add("=== SELESAI PROBE RESTART-9 ===")
add("Tempel SELURUH hasil ini ke chat (tombol SALIN di panel).")

--------------------------------------------------------------------
-- PANEL (sama seperti RESTART-1..8)
--------------------------------------------------------------------
local text = table.concat(P.lines, "\n")
pcall(function()
    if type(setclipboard) == "function" then setclipboard(text)
    elseif type(toclipboard) == "function" then toclipboard(text) end
end)

pcall(function()
    local gui = Instance.new("ScreenGui")
    gui.Name = "GCProbeRestart9"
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
    title.Text = "  PROBE RESTART-9 : BURU PEMANGGIL"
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

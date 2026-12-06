-- PROBE RESTART-4 : GERAK (GrowCity)
-- Bagian A READ-ONLY: berburu tabel state gerak/aktor, isi PlayerPhysics.GAME,
-- bedah PlayerMotion.step, daftar fungsi GameClient yang berhubungan gerak.
-- Bagian B TES HIDUP: menahan tombol D lalu A lalu Spasi via
-- VirtualInputManager, posisi diukur SEBELUM/SESUDAH dari 2 meter berbeda
-- (TileRenderer localX/Y dan upvalue posisi tryUse).
-- *** Selama Bagian B (sekitar 6 detik) JANGAN SENTUH KONTROL APA PUN ***
-- Jalankan SEKALI, di dalam world, berdiri di tempat rata yang aman.

local P = { lines = {} }

local function add(s)
    s = tostring(s)
    P.lines[#P.lines + 1] = s
    print("[GCPROBE4] " .. s)
end

local function countPairs(t)
    if type(t) ~= "table" then return -1 end
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

local function keysOf(t, limit)
    if type(t) ~= "table" then return "(" .. type(t) .. ")" end
    local ks = {}
    for k in pairs(t) do ks[#ks + 1] = tostring(k) end
    table.sort(ks)
    local n = #ks
    limit = limit or 30
    local out = {}
    for i = 1, math.min(n, limit) do out[#out + 1] = ks[i] end
    local s = "keys=" .. tostring(n) .. ": " .. table.concat(out, ", ")
    if n > limit then s = s .. ", ..." end
    return s
end

local function fmt(n)
    if type(n) ~= "number" then return tostring(n) end
    return string.format("%.3f", n)
end

--------------------------------------------------------------------
add("=== PROBE RESTART-4 : GERAK GROWCITY ===")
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

-- class renderer untuk meter posisi
do
    local m = Shared and Shared:FindFirstChild("TileRenderer")
    if m then
        local ok, res = pcall(require, m)
        if ok and type(res) == "table" then P.tileClass = res end
    end
    local m2 = Shared and Shared:FindFirstChild("PlayerPhysics")
    if m2 then
        local ok2, res2 = pcall(require, m2)
        if ok2 and type(res2) == "table" then P.physics = res2 end
    end
    local m3 = Shared and Shared:FindFirstChild("PlayerMotion")
    if m3 then
        local ok3, res3 = pcall(require, m3)
        if ok3 and type(res3) == "table" then P.motion = res3 end
    end
end

-- cache: cari sekali, pakai berkali-kali. getgc isinya ~172rb objek; kalau
-- readPos() nge-scan ulang tiap kali dipanggil (belasan kali selama tes),
-- Delta di HP bakal nge-freeze lama. Jadi instans & fungsi dicari sekali.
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
    -- meter 1: TileRenderer (localX/localY, cadangan lastLocalX/Y)
    local x1, y1 = nil, nil
    local inst = findTileInstance()
    if inst then
        x1 = (type(inst.localX) == "number") and inst.localX or inst.lastLocalX
        y1 = (type(inst.localY) == "number") and inst.localY or inst.lastLocalY
    end
    -- meter 2: upvalue posisi tryUse (fungsi dicari sekali, upvalue dibaca
    -- ulang tiap kali karena nilainya berubah saat karakter bergerak).
    -- Posisi = dua angka BERURUTAN di upvalue (#17/#18 di RESTART-3).
    -- JANGAN diurutkan nilainya: kalau di-sort, 35.999 akan dipasangkan
    -- dengan 31.67 (upvalue lain), bukan 41.198 — x jadi salah.
    local x2, y2 = nil, nil
    local tryUse = findTryUse()
    if tryUse then
        local okU, ups = pcall(debug.getupvalues, tryUse)
        if okU and type(ups) == "table" then
            local idxs = {}
            for k in pairs(ups) do idxs[#idxs + 1] = k end
            table.sort(idxs, function(a, b) return (tonumber(a) or 0) < (tonumber(b) or 0) end)
            for _, k in ipairs(idxs) do
                local nk = (type(k) == "number") and (k + 1) or nil
                local a, b = ups[k], nk and ups[nk] or nil
                if type(a) == "number" and type(b) == "number" then
                    if x1 and y1 and math.abs(a - x1) < 0.6 and math.abs(b - y1) < 0.6 then
                        x2, y2 = a, b
                        break
                    end
                end
            end
            -- cadangan kalau meter 1 kosong: pasangan berurutan yang nilai
            -- keduanya paling dekat permukaan (SurfaceY=36 di BELUGA)
            if not x2 then
                local best = nil
                for _, k in ipairs(idxs) do
                    local nk = (type(k) == "number") and (k + 1) or nil
                    local a, b = ups[k], nk and ups[nk] or nil
                    if type(a) == "number" and type(b) == "number" and b > 20 and b < 50 and a >= 0 and a <= 100 then
                        local d = math.abs(b - 36)
                        if not best or d < best.d then best = { a = a, b = b, d = d } end
                    end
                end
                if best then x2, y2 = best.a, best.b end
            end
        end
    end
    return x1, y1, x2, y2
end

--------------------------------------------------------------------
add("")
add("--- A1. PlayerPhysics.GAME & konstanta ---")
do
    if P.physics then
        if type(P.physics.GAME) == "table" then
            local parts = {}
            local ks = {}
            for k in pairs(P.physics.GAME) do ks[#ks + 1] = k end
            table.sort(ks, function(a, b) return tostring(a) < tostring(b) end)
            for _, k in ipairs(ks) do
                local v = P.physics.GAME[k]
                if type(v) ~= "table" and type(v) ~= "function" then
                    parts[#parts + 1] = tostring(k) .. "=" .. tostring(v)
                else
                    parts[#parts + 1] = tostring(k) .. "=(" .. type(v) .. ")"
                end
            end
            add("  GAME: " .. table.concat(parts, ", "))
        end
        local parts2 = {}
        for _, k in ipairs({ "SPEED", "JUMP", "GRAVITY", "ACCEL", "DECEL", "MAX_FALL", "STEP", "HALF_WIDTH", "HEIGHT" }) do
            if P.physics[k] ~= nil then parts2[#parts2 + 1] = k .. "=" .. tostring(P.physics[k]) end
        end
        add("  konstanta: " .. table.concat(parts2, ", "))
    else
        add("  PlayerPhysics tidak terbaca")
    end
end

add("")
add("--- A2. PlayerMotion.step (constants & upvalues) ---")
do
    local step = P.motion and P.motion.step
    if type(step) ~= "function" then
        add("  step bukan fungsi")
    else
        local np = "?"
        pcall(function() np = debug.info(step, "a") end)
        add("  params=" .. tostring(np))
        local okU, ups = pcall(debug.getupvalues, step)
        if okU and type(ups) == "table" then
            for k, v in pairs(ups) do
                local d = type(v)
                if d == "table" then d = "tbl " .. keysOf(v, 10) end
                add("    upvalue #" .. tostring(k) .. " = " .. d)
            end
        end
        local okC, cons = pcall(debug.getconstants, step)
        if okC and type(cons) == "table" then
            local parts = {}
            for _, cv in pairs(cons) do
                if type(cv) == "string" then parts[#parts + 1] = '"' .. cv:sub(1, 30) .. '"'
                elseif type(cv) == "number" then parts[#parts + 1] = tostring(cv) end
                if #parts >= 40 then break end
            end
            add("    constants: " .. table.concat(parts, ", "))
        end
    end
end

add("")
add("--- A3. TABEL STATE GERAK (kandidat aktor) ---")
do
    if not P.gc then
        add("  dilewati")
    else
        local px, py = readPos()
        add("  posisi acuan: " .. fmt(px) .. ", " .. fmt(py))
        local found = 0
        for _, o in ipairs(P.gc) do
            if type(o) == "table" and type(o.x) == "number" and type(o.y) == "number" then
                if px and math.abs(o.x - px) < 0.6 and math.abs(o.y - py) < 0.6 then
                    found = found + 1
                    if found <= 6 then
                        add("  * kandidat x=" .. fmt(o.x) .. " y=" .. fmt(o.y) .. " | " .. keysOf(o, 45))
                        for _, fk in ipairs({ "movingX", "vx", "vy", "worldMoveVector", "isJumping", "grounded", "face", "dir" }) do
                            if o[fk] ~= nil then
                                local v = o[fk]
                                add("      ." .. fk .. " = " .. (type(v) == "table" and ("tbl " .. keysOf(v, 12)) or tostring(v)))
                            end
                        end
                    end
                end
            end
        end
        add("  total kandidat aktor: " .. tostring(found))
        -- tabel yang punya field controlData / worldMoveVector di mana pun
        local f2 = 0
        for _, o in ipairs(P.gc) do
            if type(o) == "table" and (o.controlData ~= nil or o.worldMoveVector ~= nil) then
                f2 = f2 + 1
                if f2 <= 6 then
                    add("  * pegang controlData/worldMoveVector: " .. keysOf(o, 30))
                    if type(o.controlData) == "table" then add("      controlData: " .. keysOf(o.controlData, 20)) end
                    if type(o.worldMoveVector) == "table" then add("      worldMoveVector: " .. keysOf(o.worldMoveVector, 20)) end
                end
            end
        end
        add("  total pegang controlData/worldMoveVector: " .. tostring(f2))
    end
end

add("")
add("--- A4. FUNGSI GameClient BERBAU GERAK ---")
do
    if not P.gc then
        add("  dilewati")
    else
        local wanted = {
            characterMove = true, writeInputToCS = true, simulateMotion = true,
            jump = true, move = true, stepLocal = true, updateMotion = true,
        }
        local printed = 0
        for _, o in ipairs(P.gc) do
            if type(o) == "function" then
                local okN, nm = pcall(debug.info, o, "n")
                if okN and nm and wanted[nm] and printed < 10 then
                    printed = printed + 1
                    local okS, src = pcall(debug.info, o, "s")
                    local np = "?"
                    pcall(function() np = debug.info(o, "a") end)
                    add("  * " .. nm .. " (sumber: " .. tostring(src):sub(1, 60) .. ") params=" .. tostring(np))
                    local okU, ups = pcall(debug.getupvalues, o)
                    if okU and type(ups) == "table" then
                        for k, v in pairs(ups) do
                            local d = type(v)
                            if d == "table" then d = "tbl " .. keysOf(v, 16) end
                            if d ~= "function" then
                                add("      up #" .. tostring(k) .. " = " .. tostring(d):sub(1, 200))
                            end
                        end
                    end
                end
            end
        end
        add("  fungsi gerak bernama tercetak: " .. tostring(printed))
    end
end

--------------------------------------------------------------------
add("")
add("--- B. TES HIDUP VirtualInputManager ---")
do
    local VIM = nil
    pcall(function() VIM = game:GetService("VirtualInputManager") end)
    if not VIM then
        add("  VirtualInputManager tidak ada - tes dilewati")
    else
        -- label peringatan di layar
        local warnGui = nil
        pcall(function()
            warnGui = Instance.new("ScreenGui")
            warnGui.Name = "GCProbeWarn4"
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
            lb.Text = "TES GERAK - JANGAN SENTUH KONTROL!"
            lb.Parent = warnGui
        end)
        add("  TES mulai 3 detik lagi - JANGAN SENTUH APA PUN...")
        task.wait(3)

        local x0, y0, a0, b0 = readPos()
        add("  posisi AWAL: renderer=" .. fmt(x0) .. "," .. fmt(y0) .. " | tryUse=" .. fmt(a0) .. "," .. fmt(b0))

        local function key(code, down)
            pcall(function() VIM:SendKeyEvent(down, code, false, game) end)
        end

        key(Enum.KeyCode.D, true)
        task.wait(0.7)
        key(Enum.KeyCode.D, false)
        task.wait(0.35)
        local x1, y1, a1, b1 = readPos()
        add("  sesudah tahan D 0.7s: renderer=" .. fmt(x1) .. "," .. fmt(y1) .. " | tryUse=" .. fmt(a1) .. "," .. fmt(b1))
        if x0 and x1 then add("    dx renderer = " .. fmt(x1 - x0)) end
        if a0 and a1 then add("    dx tryUse = " .. fmt(a1 - a0)) end

        key(Enum.KeyCode.A, true)
        task.wait(0.7)
        key(Enum.KeyCode.A, false)
        task.wait(0.35)
        local x2, y2 = readPos()
        add("  sesudah tahan A 0.7s (balik): renderer=" .. fmt(x2) .. "," .. fmt(y2))

        -- tes lompat: contoh y selama 1.2 detik
        local _, yb = readPos()
        key(Enum.KeyCode.Space, true)
        task.wait(0.08)
        key(Enum.KeyCode.Space, false)
        local minY = yb
        for _ = 1, 12 do
            task.wait(0.1)
            local _, yc = readPos()
            if yc and (not minY or yc < minY) then minY = yc end
        end
        local _, ye = readPos()
        add("  tes LOMPAT: y awal=" .. fmt(yb) .. " y terendah=" .. fmt(minY) .. " y akhir=" .. fmt(ye)
            .. " (lompat berhasil kalau y terendah < y awal)")

        if warnGui then pcall(function() warnGui:Destroy() end) end
        add("  TES SELESAI - boleh sentuh kontrol lagi.")
        add("  PENTING: tulis di chat apakah karakter TERLIHAT bergerak/lompat di layar.")
    end
end

--------------------------------------------------------------------
add("")
add("=== SELESAI PROBE RESTART-4 ===")
add("Tempel SELURUH hasil ini ke chat (tombol SALIN di panel).")

--------------------------------------------------------------------
-- PANEL (sama seperti RESTART-1/2/3)
--------------------------------------------------------------------
local text = table.concat(P.lines, "\n")
pcall(function()
    if type(setclipboard) == "function" then setclipboard(text)
    elseif type(toclipboard) == "function" then toclipboard(text) end
end)

pcall(function()
    local gui = Instance.new("ScreenGui")
    gui.Name = "GCProbeRestart4"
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
    title.Text = "  PROBE RESTART-4 : GERAK"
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

-- PROBE RESTART-3 : BEDAH FUNGSI AKSI + INSTANS RENDERER (GrowCity)
-- READ-ONLY: tidak memanggil fungsi game, tidak memanggil remote, tidak
-- menggerakkan karakter. Cuma membaca upvalue/constants fungsi GameClient
-- dan state instans renderer yang sudah hidup.
-- Jalankan SEKALI, di dalam world.

local P = { lines = {} }

local function add(s)
    s = tostring(s)
    P.lines[#P.lines + 1] = s
    print("[GCPROBE3] " .. s)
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

--------------------------------------------------------------------
add("=== PROBE RESTART-3 : BEDAH FUNGSI AKSI & RENDERER ===")
add("Waktu lokal executor: " .. os.date("%Y-%m-%d %H:%M:%S"))
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer
local Shared = RS:FindFirstChild("Shared")
add("PlaceId: " .. tostring(game.PlaceId) .. " | User: " .. tostring(LP and LP.Name))

-- ambil getgc sekali, dipakai semua seksi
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
if not P.gc then add("getgc TIDAK TERSEDIA - probe berhenti"); end

-- jangkar identitas: world hidup & inventory hidup
if P.gc then
    for _, o in ipairs(P.gc) do
        if type(o) == "table" then
            if not P.world and type(o.fg) == "table" and type(o.bg) == "table" and o.w == 100 and o.h == 60 then
                P.world = o
            end
            if not P.inv and type(o.counts) == "table" and type(o.order) == "table" then
                P.inv = o
            end
        end
    end
end
add("Jangkar: world=" .. (P.world and tostring(P.world.name) or "TIDAK KETEMU")
    .. " | inventory=" .. (P.inv and "KETEMU" or "TIDAK KETEMU"))

local function describeVal(v)
    if v == P.world then return "== WORLD HIDUP ==" end
    if v == P.inv then return "== INVENTORY HIDUP ==" end
    local tv = type(v)
    if tv == "table" then
        local extra = ""
        if type(v.trees) == "table" then extra = extra .. " [.trees=" .. tostring(countPairs(v.trees)) .. "]" end
        if type(v.drops) == "table" then extra = extra .. " [.drops=" .. tostring(countPairs(v.drops)) .. "]" end
        if type(v.counts) == "table" then extra = extra .. " [.counts]" end
        if type(v.fg) == "table" then extra = extra .. " [.fg]" end
        return "tbl " .. keysOf(v, 14) .. extra
    elseif tv == "function" then
        local nm = "?"
        pcall(function() nm = debug.info(v, "n") end)
        return "func " .. tostring(nm)
    elseif tv == "userdata" then
        local s = tostring(v)
        pcall(function()
            if typeof(v) == "Instance" then s = v.ClassName .. " '" .. v.Name .. "'" end
        end)
        return s
    elseif tv == "string" then
        return '"' .. v:sub(1, 60) .. '"'
    else
        return tostring(v)
    end
end

--------------------------------------------------------------------
add("")
add("--- A. BEDAH FUNGSI AKSI GameClient ---")
do
    if not P.gc then
        add("  dilewati")
    else
        local targets = { tryUse = true, tryBreak = true, tryPlant = true, tryPlace = true, sendHarvest = true }
        local found = {}
        for _, o in ipairs(P.gc) do
            if type(o) == "function" then
                local okS, src = pcall(debug.info, o, "s")
                if okS and type(src) == "string" and src:find("GameClient", 1, true) then
                    local okN, nm = pcall(debug.info, o, "n")
                    if okN and nm and targets[nm] and not found[nm] then
                        found[nm] = o
                    end
                end
            end
        end
        for _, nm in ipairs({ "tryUse", "tryBreak", "tryPlant", "tryPlace", "sendHarvest" }) do
            local f = found[nm]
            add("")
            if not f then
                add("  [" .. nm .. "] TIDAK KETEMU")
            else
                local np, va = "?", "?"
                pcall(function()
                    local a, b = debug.info(f, "a")
                    np, va = a, b
                end)
                add("  [" .. nm .. "] params=" .. tostring(np) .. " vararg=" .. tostring(va))
                -- constants
                local okC, cons = pcall(debug.getconstants, f)
                if okC and type(cons) == "table" then
                    local parts = {}
                    local idxs = {}
                    for k in pairs(cons) do idxs[#idxs + 1] = k end
                    table.sort(idxs, function(a, b) return tostring(a) < tostring(b) end)
                    for _, k in ipairs(idxs) do
                        local cv = cons[k]
                        local tc = type(cv)
                        if tc == "string" then parts[#parts + 1] = '"' .. cv:sub(1, 40) .. '"'
                        elseif tc == "number" or tc == "boolean" then parts[#parts + 1] = tostring(cv)
                        else parts[#parts + 1] = "(" .. tc .. ")" end
                        if #parts >= 70 then parts[#parts + 1] = "... (dipotong)"; break end
                    end
                    add("    constants(" .. tostring(#idxs) .. "): " .. table.concat(parts, ", "))
                else
                    add("    constants: gagal dibaca")
                end
                -- upvalues
                local okU, ups = pcall(debug.getupvalues, f)
                if okU and type(ups) == "table" then
                    local idxs = {}
                    for k in pairs(ups) do idxs[#idxs + 1] = k end
                    table.sort(idxs, function(a, b) return (tonumber(a) or 0) < (tonumber(b) or 0) end)
                    add("    upvalues(" .. tostring(#idxs) .. "):")
                    for _, k in ipairs(idxs) do
                        add("      #" .. tostring(k) .. " = " .. describeVal(ups[k]))
                    end
                else
                    add("    upvalues: gagal dibaca")
                end
            end
        end
    end
end

--------------------------------------------------------------------
add("")
add("--- B. INSTANS RENDERER HIDUP (via metatable class) ---")
do
    if not P.gc then
        add("  dilewati")
    else
        local classes = {}
        for _, nm in ipairs({ "TileRenderer", "TreeRenderer", "DropRenderer" }) do
            local m = Shared and Shared:FindFirstChild(nm)
            if m then
                local ok, res = pcall(require, m)
                if ok and type(res) == "table" then classes[nm] = res end
            end
        end
        local function isInstance(o, classTbl)
            if type(o) ~= "table" then return false end
            local mt = getmetatable(o)
            if type(mt) == "table" then
                if mt == classTbl then return true end
                if mt.__index == classTbl then return true end
            end
            if o.__index == nil and classTbl.__index == o then return false end
            return false
        end
        for _, nm in ipairs({ "TileRenderer", "TreeRenderer", "DropRenderer" }) do
            local ct = classes[nm]
            add("  [" .. nm .. "]")
            if not ct then
                add("    class tidak terbaca")
            else
                local n = 0
                for _, o in ipairs(P.gc) do
                    if isInstance(o, ct) then
                        n = n + 1
                        if n <= 3 then
                            if nm == "TileRenderer" then
                                add("    * lastLocalX=" .. tostring(o.lastLocalX) .. " lastLocalY=" .. tostring(o.lastLocalY) .. " | " .. keysOf(o, 20))
                            elseif nm == "TreeRenderer" then
                                local tc = countPairs(o.trees)
                                add("    * trees=" .. tostring(tc) .. " | " .. keysOf(o, 20))
                                if type(o.trees) == "table" then
                                    for k, tr in pairs(o.trees) do
                                        add("      contoh tree key=" .. tostring(k) .. ": " .. (type(tr) == "table" and keysOf(tr, 20) or type(tr)))
                                        break
                                    end
                                end
                            elseif nm == "DropRenderer" then
                                local dc = countPairs(o.drops)
                                add("    * drops=" .. tostring(dc) .. " | " .. keysOf(o, 20))
                                if type(o.drops) == "table" then
                                    for k, dr in pairs(o.drops) do
                                        if type(dr) == "table" then
                                            local parts = {}
                                            for fk, fv in pairs(dr) do
                                                if type(fv) ~= "table" and type(fv) ~= "function" then
                                                    parts[#parts + 1] = tostring(fk) .. "=" .. tostring(fv)
                                                else
                                                    parts[#parts + 1] = tostring(fk) .. "=(" .. type(fv) .. ")"
                                                end
                                            end
                                            table.sort(parts)
                                            add("      contoh drop key=" .. tostring(k) .. ": " .. table.concat(parts, ", "))
                                        else
                                            add("      contoh drop key=" .. tostring(k) .. ": " .. type(dr))
                                        end
                                        break
                                    end
                                end
                            end
                        end
                    end
                end
                add("    total instans: " .. tostring(n))
            end
        end
    end
end

--------------------------------------------------------------------
add("")
add("=== SELESAI PROBE RESTART-3 ===")
add("Tempel SELURUH hasil ini ke chat (tombol SALIN di panel).")

--------------------------------------------------------------------
-- PANEL (sama seperti RESTART-1/2)
--------------------------------------------------------------------
local text = table.concat(P.lines, "\n")
pcall(function()
    if type(setclipboard) == "function" then setclipboard(text)
    elseif type(toclipboard) == "function" then toclipboard(text) end
end)

pcall(function()
    local gui = Instance.new("ScreenGui")
    gui.Name = "GCProbeRestart3"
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
    title.Text = "  PROBE RESTART-3 : BEDAH AKSI & RENDERER"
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

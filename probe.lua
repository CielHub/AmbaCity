-- GrowCity Probe v15 -- berburu objek ENGINE CharacterState:
-- writeInputToCS kemungkinan method di objek userdata milik engine
-- (framework Server Authority Roblox), dijangkau via engineInterface.
-- 1) Bedah ControlModule.data.engineInterface (2 kunci) + probe index
--    writeInputToCS di tiap nilai & anaknya
-- 2) Scan getgc: userdata apa pun yang punya member writeInputToCS fungsi
-- 3) Setel tipe worldMoveVector (type vs typeof) + tulis pakai
--    vector.create (tipe Luau vector yang benar) ke tabel VT terkaya
-- 4) TES GERAK LIVE: panggil method CS per Heartbeat 3 detik, ukur dx
-- Berdiri di tempat lapang & aman. Hasil: panel + otomatis tersalin.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")

local lines = {}
local function add(s) table.insert(lines, tostring(s)) end
add("== GROWCITY PROBE v15 ==")

local function keyDump(t, cap)
    if type(t) ~= "table" then return "(" .. type(t) .. ")" end
    local ks = {}
    for k in pairs(t) do table.insert(ks, k) end
    table.sort(ks, function(a, b) return tostring(a) < tostring(b) end)
    local parts = {}
    for i, k in ipairs(ks) do
        if i > (cap or 24) then table.insert(parts, "...") break end
        local v = rawget(t, k)
        local tv = type(v)
        if tv == "table" then
            local n = 0
            for _ in pairs(v) do n = n + 1 end
            table.insert(parts, tostring(k) .. "=tbl(" .. n .. ")")
        elseif tv == "number" or tv == "string" or tv == "boolean" then
            local s = tostring(v)
            if #s > 16 then s = s:sub(1, 16) .. "~" end
            table.insert(parts, tostring(k) .. "=" .. s)
        else
            table.insert(parts, tostring(k) .. "=" .. tv)
        end
    end
    return table.concat(parts, ", ")
end

local function probeCS(obj)
    -- kembalikan fungsi writeInputToCS bila obj memilikinya
    if obj == nil then return nil end
    local ok, r = pcall(function() return obj.writeInputToCS end)
    if ok and type(r) == "function" then return r end
    return nil
end

local function describe(v)
    local t = typeof(v)
    if t == "Instance" then return "Instance " .. v.ClassName .. " '" .. v.Name .. "'" end
    if type(v) == "table" then return "tbl{" .. keyDump(v, 8) .. "}" end
    return t
end

-- 1) engineInterface
local csObj, csMethod
do
    local CM
    local pm = StarterPlayer:FindFirstChild("PlayerModule")
    if pm and pm:FindFirstChild("ControlModule") then
        local ok, r = pcall(require, pm:FindFirstChild("ControlModule"))
        if ok and type(r) == "table" then CM = r end
    end
    local ei = CM and type(CM.data) == "table" and CM.data.engineInterface
    if type(ei) == "table" then
        add("engineInterface: " .. keyDump(ei, 10))
        for k, v in pairs(ei) do
            add("  ei." .. tostring(k) .. " = " .. describe(v))
            local m = probeCS(v)
            if m then
                csObj, csMethod = v, m
                add("  ^^ writeInputToCS ADA di ei." .. tostring(k))
            end
            if type(v) == "table" then
                for k2, v2 in pairs(v) do
                    local m2 = probeCS(v2)
                    if m2 then
                        csObj, csMethod = v2, m2
                        add("  ^^ writeInputToCS ADA di ei." .. tostring(k) .. "." .. tostring(k2)
                            .. " = " .. describe(v2))
                    end
                end
            end
        end
    else
        add("engineInterface: tidak ketemu (" .. typeof(ei) .. ")")
    end
end

-- 2) scan getgc userdata + aktor + tipe vektor
local actor, richVT
if getgc then
    local okG, all = pcall(getgc, true)
    if okG and type(all) == "table" then
        add("getgc: " .. #all .. " objek")
        local hits = 0
        for _, v in ipairs(all) do
            if type(v) == "table" then
                if rawget(v, "userId") == LocalPlayer.UserId
                    and type(rawget(v, "api")) == "table" and type(rawget(v, "x")) == "number" then
                    actor = v
                end
                if rawget(v, "worldMoveVector") ~= nil and rawget(v, "isJumping") ~= nil
                    and rawget(v, "moveVector") ~= nil then
                    richVT = v
                end
            end
            if not csObj and hits < 3 and typeof(v) == "userdata" then
                local m = probeCS(v)
                if m then
                    hits = hits + 1
                    csObj, csMethod = v, m
                    add("CS dari getgc: " .. describe(v))
                end
            end
        end
        if richVT then
            local w = richVT.worldMoveVector
            add("VT terkaya: type=" .. type(w) .. " typeof=" .. typeof(w)
                .. " | isinya: " .. keyDump(richVT, 14))
        end
    end
end

-- TES GERAK LIVE
local function flush()
    for _, s in ipairs(lines) do print(s) end
    pcall(function()
        local f = setclipboard or toclipboard
        if type(f) == "function" then f(table.concat(lines, "\n")) end
    end)
end

if actor then
    add("TES mulai — lepas kontrol...")
    flush()
    -- Fase A: panggil method CS
    if csObj and csMethod then
        local x0 = actor.x
        local okT, errT = pcall(function()
            local t0 = os.clock()
            while os.clock() - t0 < 3 do
                pcall(csMethod, csObj, vector.create(1, 0, 0))
                RunService.Heartbeat:Wait()
            end
            pcall(csMethod, csObj, vector.create(0, 0, 0))
        end)
        add("Fase A (panggil writeInputToCS): ok=" .. tostring(okT)
            .. (okT and "" or (" err=" .. tostring(errT):sub(1, 50)))
            .. " dx=" .. string.format("%.2f", actor.x - x0))
        task.wait(0.5)
        if actor.x - x0 <= 0.3 then
            -- varian dua argumen (vektor + lompat)
            local x1 = actor.x
            pcall(function()
                local t0 = os.clock()
                while os.clock() - t0 < 3 do
                    pcall(csMethod, csObj, vector.create(1, 0, 0), false)
                    RunService.Heartbeat:Wait()
                end
                pcall(csMethod, csObj, vector.create(0, 0, 0), false)
            end)
            add("Fase A2 (writeInputToCS 2-arg): dx=" .. string.format("%.2f", actor.x - x1))
            task.wait(0.5)
        end
    else
        add("Fase A: objek CS tidak ketemu, lewati")
    end
    -- Fase B: tulis VT terkaya pakai vector.create (tipe yang benar)
    if richVT then
        local x0 = actor.x
        local okT = pcall(function()
            local t0 = os.clock()
            while os.clock() - t0 < 3 do
                richVT.worldMoveVector = vector.create(1, 0, 0)
                RunService.Heartbeat:Wait()
            end
            richVT.worldMoveVector = vector.create(0, 0, 0)
        end)
        add("Fase B (tulis VT vector.create): ok=" .. tostring(okT)
            .. " dx=" .. string.format("%.2f", actor.x - x0))
    end
    add("TES selesai. x akhir=" .. string.format("%.2f", actor.x))
else
    add("TES batal: aktor tidak ketemu")
end

flush()
if PlayerGui then
    pcall(function()
        local old = PlayerGui:FindFirstChild("GrowCityProbe")
        if old then old:Destroy() end
        local gui = Instance.new("ScreenGui")
        gui.Name = "GrowCityProbe"
        gui.ResetOnSpawn = false
        local frame = Instance.new("ScrollingFrame")
        frame.Size = UDim2.new(0, 580, 0, 420)
        frame.Position = UDim2.new(0, 10, 0, 40)
        frame.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
        frame.BackgroundTransparency = 0.12
        frame.BorderSizePixel = 0
        frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
        frame.CanvasSize = UDim2.new(0, 0, 0, 0)
        frame.ScrollBarThickness = 6
        frame.Parent = gui
        local layout = Instance.new("UIListLayout")
        layout.SortOrder = Enum.SortOrder.LayoutOrder
        layout.Parent = frame
        for i, s in ipairs(lines) do
            local lb = Instance.new("TextLabel")
            lb.Size = UDim2.new(1, -8, 0, 15)
            lb.BackgroundTransparency = 1
            lb.TextColor3 = Color3.fromRGB(220, 255, 220)
            lb.Font = Enum.Font.Code
            lb.TextSize = 13
            lb.TextXAlignment = Enum.TextXAlignment.Left
            lb.Text = s
            lb.LayoutOrder = i
            lb.Parent = frame
        end
        gui.Parent = PlayerGui
    end)
end

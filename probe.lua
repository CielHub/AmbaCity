-- GrowCity Probe v12 -- mata rantai terakhir input gerak:
-- 1) Bedah ControlModule (Roblox PlayerModule): field data, inputMoveVector,
--    dan fungsi moveFunction (nama + upvalue + konstanta) — GrowCity
--    menanam writeInputToCS di sana
-- 2) Sisa kunci state klien GameClient (yang berbau move/motion/actor/vector)
--    + nilai worldMoveVector bila ada
-- 3) TES GERAK LIVE 2 fase: tulis ControlModule.inputMoveVector, lalu
--    state.worldMoveVector (tipe menyesuaikan), ukur dx tiap fase
-- Berdiri di tempat lapang & aman. Hasil: panel + otomatis tersalin.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
local StarterPlayer = game:GetService("StarterPlayer")

local lines = {}
local function add(s) table.insert(lines, tostring(s)) end
add("== GROWCITY PROBE v12 ==")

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

local function fnName(fn)
    local ok, info = pcall(debug.info, fn, "n")
    return (ok and info ~= "" and info) or "?"
end

local function vecStr(v)
    if v == nil then return "nil" end
    local t = typeof(v)
    if t == "vector" or t == "Vector3" then
        return t .. "(" .. tostring(v.X) .. "," .. tostring(v.Y) .. "," .. tostring(v.Z) .. ")"
    end
    return t
end

-- ControlModule
local CM
do
    local pm = StarterPlayer:FindFirstChild("PlayerModule")
    if pm then
        local cmMod = pm:FindFirstChild("ControlModule")
        if cmMod then
            local ok, r = pcall(require, cmMod)
            if ok and type(r) == "table" then CM = r end
        end
    end
    if not CM then
        local okGLM, mods = pcall(getloadedmodules)
        if okGLM and type(mods) == "table" then
            for _, m in ipairs(mods) do
                if m.Name == "ControlModule" and m:IsDescendantOf(StarterPlayer) then
                    local ok, r = pcall(require, m)
                    if ok and type(r) == "table" then CM = r break end
                end
            end
        end
    end
end

if CM then
    add("ControlModule: " .. keyDump(CM, 24))
    add("CM.inputMoveVector = " .. vecStr(CM.inputMoveVector))
    if type(CM.data) == "table" then
        add("CM.data: " .. keyDump(CM.data, 20))
    end
    if type(CM.moveFunction) == "function" then
        add("CM.moveFunction nama: " .. fnName(CM.moveFunction))
        if getupvalues then
            local okU, ups = pcall(getupvalues, CM.moveFunction)
            if okU and type(ups) == "table" then
                for name, u in pairs(ups) do
                    local tu = type(u)
                    if tu == "table" then
                        local tag = ""
                        if rawget(u, "worldMoveVector") ~= nil then tag = " <CS?>" end
                        add("    up " .. tostring(name) .. "=tbl{" .. keyDump(u, 10) .. "}" .. tag)
                    elseif tu == "function" then
                        add("    up " .. tostring(name) .. "=fn(" .. fnName(u) .. ")")
                    else
                        add("    up " .. tostring(name) .. "=" .. tu)
                    end
                end
            end
        end
        if getconstants then
            local okC, cs = pcall(getconstants, CM.moveFunction)
            if okC and type(cs) == "table" then
                local strs = {}
                for _, c in ipairs(cs) do
                    if type(c) == "string" and #c <= 36 then table.insert(strs, c) end
                end
                if #strs > 0 then add("    konstanta: " .. table.concat(strs, " | ")) end
            end
        end
    else
        add("CM.moveFunction: bukan fungsi (" .. type(CM.moveFunction) .. ")")
    end
else
    add("ControlModule: tidak bisa di-require")
end

-- aktor + state klien
local actor, clientState
if getgc then
    local okG, all = pcall(getgc, true)
    if okG and type(all) == "table" then
        local tryUseFn
        for _, v in ipairs(all) do
            if type(v) == "table" and rawget(v, "userId") == LocalPlayer.UserId
                and type(rawget(v, "api")) == "table" and type(rawget(v, "x")) == "number" then
                actor = v
            end
            if type(v) == "function" and not tryUseFn then
                local skip = false
                if isexecutorclosure then
                    local okE, isE = pcall(isexecutorclosure, v)
                    if okE and isE then skip = true end
                end
                if not skip and fnName(v) == "tryUse" then tryUseFn = v end
            end
        end
        if tryUseFn and getupvalues then
            local okU, ups = pcall(getupvalues, tryUseFn)
            if okU and type(ups) == "table" then
                for _, u in pairs(ups) do
                    if type(u) == "table" and rawget(u, "MobileUI") ~= nil then
                        clientState = u
                    end
                end
            end
        end
    end
end

if clientState then
    local rel = {}
    for k, v in pairs(clientState) do
        local lk = tostring(k):lower()
        if lk:find("move") or lk:find("motion") or lk:find("vector") or lk:find("actor")
            or lk:find("char") or lk:find("jump") or lk:find("input") then
            if type(v) == "table" then
                table.insert(rel, tostring(k) .. "=tbl{" .. keyDump(v, 8) .. "}")
            else
                table.insert(rel, tostring(k) .. "=" .. tostring(v))
            end
        end
    end
    table.sort(rel)
    add("state klien, field relevan: " .. (#rel > 0 and table.concat(rel, " ; ") or "(tidak ada)"))
    add("state.worldMoveVector = " .. vecStr(rawget(clientState, "worldMoveVector")))
else
    add("state klien: tidak ketemu")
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
    add("TES mulai — lepas kontrol +-7 detik...")
    flush()
    -- Fase 1: ControlModule.inputMoveVector
    if CM then
        local x0 = actor.x
        local okT = pcall(function()
            local t0 = os.clock()
            while os.clock() - t0 < 3 do
                CM.inputMoveVector = Vector3.new(1, 0, 0)
                RunService.Heartbeat:Wait()
            end
            CM.inputMoveVector = Vector3.new(0, 0, 0)
        end)
        add("Fase 1 (CM.inputMoveVector): ok=" .. tostring(okT)
            .. " dx=" .. string.format("%.2f", actor.x - x0))
        task.wait(0.6)
    end
    -- Fase 2: state.worldMoveVector
    if clientState and rawget(clientState, "worldMoveVector") ~= nil then
        local x1 = actor.x
        local cur = clientState.worldMoveVector
        local tv = typeof(cur)
        local okT = pcall(function()
            local t0 = os.clock()
            while os.clock() - t0 < 3 do
                if tv == "vector" then
                    clientState.worldMoveVector = vector.create(1, 0, 0)
                elseif tv == "Vector3" then
                    clientState.worldMoveVector = Vector3.new(1, 0, 0)
                elseif type(cur) == "table" then
                    cur.x = 1
                end
                RunService.Heartbeat:Wait()
            end
            if tv == "vector" then
                clientState.worldMoveVector = vector.create(0, 0, 0)
            elseif tv == "Vector3" then
                clientState.worldMoveVector = Vector3.new(0, 0, 0)
            elseif type(cur) == "table" then
                cur.x = 0
            end
        end)
        add("Fase 2 (state.worldMoveVector " .. tv .. "): ok=" .. tostring(okT)
            .. " dx=" .. string.format("%.2f", actor.x - x1))
    else
        add("Fase 2: state.worldMoveVector tidak ada, lewati")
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

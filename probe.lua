-- GrowCity Probe v13 -- buru writeInputToCS & tes gerak terakhir:
-- 1) Fungsi bernama writeInputToCS + fungsi yang menyebutnya sebagai
--    konstanta; bedah upvalue + konstantanya (ke mana dia menulis?)
-- 2) simulateMotion & spaceJumps dari state klien: upvalue + konstanta
-- 3) TES GERAK LIVE: (A) tulis langsung tabel state input yang jadi
--    upvalue writeInputToCS (kalau ketemu), (B) VirtualInputManager
--    tahan tombol D 3 detik. Ukur dx tiap fase, semua dinolkan lagi.
-- Berdiri di tempat lapang & aman. Hasil: panel + otomatis tersalin.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")

local lines = {}
local function add(s) table.insert(lines, tostring(s)) end
add("== GROWCITY PROBE v13 ==")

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

local function dumpFn(label, fn, constCap)
    add("FN " .. label .. ":")
    if getupvalues then
        local okU, ups = pcall(getupvalues, fn)
        if okU and type(ups) == "table" then
            local parts = {}
            for name, u in pairs(ups) do
                local tu = type(u)
                if tu == "table" then
                    local tag = ""
                    if type(rawget(u, "fg")) == "table" then tag = " <WORLD>" end
                    if rawget(u, "userId") == LocalPlayer.UserId then tag = " <AKTOR>" end
                    if rawget(u, "worldMoveVector") ~= nil then tag = " <INPUTSTATE>" end
                    if rawget(u, "pressed") ~= nil then tag = " <MOTION>" end
                    table.insert(parts, tostring(name) .. "=tbl{" .. keyDump(u, 12) .. "}" .. tag)
                elseif tu == "function" then
                    table.insert(parts, tostring(name) .. "=fn(" .. fnName(u) .. ")")
                elseif tu == "Instance" then
                    table.insert(parts, tostring(name) .. "=Inst(" .. u.Name .. ")")
                else
                    table.insert(parts, tostring(name) .. "=" .. tu)
                end
            end
            table.sort(parts)
            for _, p in ipairs(parts) do add("    up " .. p) end
        end
    end
    if getconstants then
        local okC, cs = pcall(getconstants, fn)
        if okC and type(cs) == "table" then
            local strs = {}
            for _, c in ipairs(cs) do
                if type(c) == "string" and #c <= 36 then table.insert(strs, c) end
            end
            if #strs > 0 then
                if #strs > (constCap or 40) then
                    local cut = {}
                    for i = 1, (constCap or 40) do cut[i] = strs[i] end
                    add("    konstanta(" .. #strs .. "): " .. table.concat(cut, " | ") .. " | ...")
                else
                    add("    konstanta: " .. table.concat(strs, " | "))
                end
            end
        end
    end
end

local actor, writeFn, inputState, clientState
if getgc then
    local okG, all = pcall(getgc, true)
    if okG and type(all) == "table" then
        add("getgc: " .. #all .. " objek")
        local refs, tryUseFn = {}, nil
        for _, v in ipairs(all) do
            if type(v) == "table" and rawget(v, "userId") == LocalPlayer.UserId
                and type(rawget(v, "api")) == "table" and type(rawget(v, "x")) == "number" then
                actor = v
            end
            if type(v) == "function" then
                local skip = false
                if isexecutorclosure then
                    local okE, isE = pcall(isexecutorclosure, v)
                    if okE and isE then skip = true end
                end
                if not skip then
                    local nm = fnName(v)
                    if nm == "writeInputToCS" and not writeFn then writeFn = v end
                    if nm == "tryUse" and not tryUseFn then tryUseFn = v end
                    if getconstants and #refs < 6 then
                        local okC, cs = pcall(getconstants, v)
                        if okC and type(cs) == "table" then
                            for _, c in ipairs(cs) do
                                if c == "writeInputToCS" then
                                    table.insert(refs, nm)
                                    break
                                end
                            end
                        end
                    end
                end
            end
        end
        add("fungsi penyebut writeInputToCS: " .. (#refs > 0 and table.concat(refs, ", ") or "(tidak ada)"))
        if writeFn then
            dumpFn("writeInputToCS", writeFn, 40)
            if getupvalues then
                local okU, ups = pcall(getupvalues, writeFn)
                if okU and type(ups) == "table" then
                    for _, u in pairs(ups) do
                        if type(u) == "table" and rawget(u, "worldMoveVector") ~= nil then
                            inputState = u
                            add("inputState ketemu: " .. keyDump(u, 16))
                        end
                    end
                end
            end
        else
            add("writeInputToCS: tidak ketemu by name")
        end
        -- state klien -> simulateMotion & spaceJumps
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
        if clientState then
            if type(clientState.simulateMotion) == "function" then
                dumpFn("state.simulateMotion", clientState.simulateMotion, 40)
            end
            if type(clientState.spaceJumps) == "function" then
                dumpFn("state.spaceJumps", clientState.spaceJumps, 30)
            end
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
    -- Fase A: tulis inputState langsung
    if inputState then
        local x0 = actor.x
        local cur = inputState.worldMoveVector
        local tv = typeof(cur)
        local okT = pcall(function()
            local t0 = os.clock()
            while os.clock() - t0 < 3 do
                if tv == "vector" then
                    inputState.worldMoveVector = vector.create(1, 0, 0)
                elseif tv == "Vector3" then
                    inputState.worldMoveVector = Vector3.new(1, 0, 0)
                elseif type(cur) == "table" then
                    cur.x = 1
                end
                RunService.Heartbeat:Wait()
            end
            if tv == "vector" then
                inputState.worldMoveVector = vector.create(0, 0, 0)
            elseif tv == "Vector3" then
                inputState.worldMoveVector = Vector3.new(0, 0, 0)
            elseif type(cur) == "table" then
                cur.x = 0
            end
        end)
        add("Fase A (inputState " .. tv .. "): ok=" .. tostring(okT)
            .. " dx=" .. string.format("%.2f", actor.x - x0))
        task.wait(0.6)
    else
        add("Fase A: inputState tidak ketemu, lewati")
    end
    -- Fase B: VirtualInputManager tahan D
    local x1 = actor.x
    local okV, errV = pcall(function()
        local VIM = game:GetService("VirtualInputManager")
        VIM:SendKeyEvent(true, Enum.KeyCode.D, false, game)
        task.wait(3)
        VIM:SendKeyEvent(false, Enum.KeyCode.D, false, game)
    end)
    add("Fase B (VirtualInputManager D): ok=" .. tostring(okV)
        .. (okV and "" or (" err=" .. tostring(errV):sub(1, 60)))
        .. " dx=" .. string.format("%.2f", actor.x - x1))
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

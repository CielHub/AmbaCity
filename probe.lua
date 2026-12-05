-- GrowCity Probe v11 -- bedah characterMove + TES GERAK LIVE jilid 2:
-- 1) Upvalue + konstanta characterMove & jump (fungsi gerak GameClient)
-- 2) Temukan controlData ASLI GrowCity dari upvalue characterMove
--    (tabel berisi worldMoveVector + isJumping, BUKAN milik Roblox)
-- 3) Siapa lagi yang memegang controlData itu (para penulis input)
-- 4) motionState milik state klien: upvalue-nya = tabel state gerak live?
-- 5) TES GERAK LIVE: tulis vektor kanan ke controlData GrowCity 3 detik,
--    ukur dx, kembalikan ke nol. Berdiri di tempat lapang & aman!
-- Hasil: panel + otomatis disalin ke clipboard.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")

local lines = {}
local function add(s) table.insert(lines, tostring(s)) end
add("== GROWCITY PROBE v11 ==")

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
    return t .. " " .. tostring(v)
end

local function dumpFn(label, fn)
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
                    if rawget(u, "worldMoveVector") ~= nil then tag = " <CONTROL-GC>" end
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
            if #strs > 0 then add("    konstanta: " .. table.concat(strs, " | ")) end
        end
    end
end

local actor, characterMove, jumpFn, tryUseFn
local gcControl
if getgc then
    local okG, all = pcall(getgc, true)
    if okG and type(all) == "table" then
        add("getgc: " .. #all .. " objek")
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
                    if nm == "characterMove" and not characterMove then characterMove = v end
                    if nm == "jump" and not jumpFn then jumpFn = v end
                    if nm == "tryUse" and not tryUseFn then tryUseFn = v end
                end
            end
        end

        if characterMove then
            dumpFn("characterMove", characterMove)
            -- ambil controlData GrowCity dari upvalue-nya
            if getupvalues then
                local okU, ups = pcall(getupvalues, characterMove)
                if okU and type(ups) == "table" then
                    for _, u in pairs(ups) do
                        if type(u) == "table" and rawget(u, "worldMoveVector") ~= nil
                            and rawget(u, "isJumping") ~= nil then
                            gcControl = u
                        end
                    end
                end
            end
        else
            add("characterMove: TIDAK KETEMU")
        end
        if jumpFn then dumpFn("jump", jumpFn) end

        if gcControl then
            add("controlData GrowCity: " .. keyDump(gcControl, 16)
                .. " | worldMoveVector=" .. vecStr(gcControl.worldMoveVector))
            -- siapa lagi yang memegangnya
            local holders = {}
            for _, v in ipairs(all) do
                if type(v) == "function" and #holders < 6 and getupvalues then
                    local skip = false
                    if isexecutorclosure then
                        local okE, isE = pcall(isexecutorclosure, v)
                        if okE and isE then skip = true end
                    end
                    if not skip then
                        local okU, ups = pcall(getupvalues, v)
                        if okU and type(ups) == "table" then
                            for _, u in pairs(ups) do
                                if u == gcControl then
                                    table.insert(holders, fnName(v))
                                    break
                                end
                            end
                        end
                    end
                end
            end
            add("pemegang controlData GC: " .. table.concat(holders, ", "))
        else
            add("controlData GrowCity: tidak ketemu di upvalue characterMove")
        end

        -- motionState dari state klien
        if tryUseFn and getupvalues then
            local okU, ups = pcall(getupvalues, tryUseFn)
            if okU and type(ups) == "table" then
                for _, u in pairs(ups) do
                    if type(u) == "table" and rawget(u, "MobileUI") ~= nil then
                        local ms = rawget(u, "motionState")
                        if type(ms) == "function" then
                            add("state.motionState adalah fungsi; upvalue-nya:")
                            local okM, mups = pcall(getupvalues, ms)
                            if okM and type(mups) == "table" then
                                for name, mu in pairs(mups) do
                                    if type(mu) == "table" then
                                        add("    up " .. tostring(name) .. "=tbl{" .. keyDump(mu, 20) .. "}")
                                    else
                                        add("    up " .. tostring(name) .. "=" .. type(mu))
                                    end
                                end
                            end
                        elseif type(ms) == "table" then
                            add("state.motionState tabel: " .. keyDump(ms, 24))
                        end
                    end
                end
            end
        end
    end
end

-- TES GERAK LIVE pada controlData GrowCity
local function flush()
    for _, s in ipairs(lines) do print(s) end
    pcall(function()
        local f = setclipboard or toclipboard
        if type(f) == "function" then f(table.concat(lines, "\n")) end
    end)
end

if actor and gcControl then
    add("TES GERAK GC mulai — lepas kontrol 3 detik...")
    flush()
    local x0 = actor.x
    local cur = gcControl.worldMoveVector
    local tv = typeof(cur)
    local okT = pcall(function()
        local t0 = os.clock()
        while os.clock() - t0 < 3 do
            if tv == "vector" then
                gcControl.worldMoveVector = vector.create(1, 0, 0)
            elseif tv == "Vector3" then
                gcControl.worldMoveVector = Vector3.new(1, 0, 0)
            elseif type(cur) == "table" then
                cur.x = 1
            end
            RunService.Heartbeat:Wait()
        end
        if tv == "vector" then
            gcControl.worldMoveVector = vector.create(0, 0, 0)
        elseif tv == "Vector3" then
            gcControl.worldMoveVector = Vector3.new(0, 0, 0)
        elseif type(cur) == "table" then
            cur.x = 0
        end
    end)
    add("TES GC: tipe=" .. tv .. " ok=" .. tostring(okT)
        .. " dx=" .. string.format("%.2f", actor.x - x0))
else
    add("TES GERAK GC batal (aktor/controlData GC tidak lengkap)")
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

-- GrowCity Probe v14 -- berburu objek CS (CharacterState):
-- writeInputToCS kemungkinan METHOD (field fungsi) di sebuah objek, bukan
-- fungsi bernama. Scan: (1) tabel yang punya field writeInputToCS,
-- (2) SEMUA tabel berisi worldMoveVector + isJumping (konteks lengkap),
-- (3) TES GERAK LIVE di kandidat terkuat: tulis worldMoveVector-nya
-- per Heartbeat 3 detik / panggil method-nya, ukur dx, nolkan lagi.
-- Berdiri di tempat lapang & aman. Hasil: panel + otomatis tersalin.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")

local lines = {}
local function add(s) table.insert(lines, tostring(s)) end
add("== GROWCITY PROBE v14 ==")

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

local actor, csObj, csMethod, vecTables = nil, nil, nil, {}
if getgc then
    local okG, all = pcall(getgc, true)
    if okG and type(all) == "table" then
        add("getgc: " .. #all .. " objek")
        for _, v in ipairs(all) do
            if type(v) == "table" then
                if rawget(v, "userId") == LocalPlayer.UserId
                    and type(rawget(v, "api")) == "table" and type(rawget(v, "x")) == "number" then
                    actor = v
                end
                local w = rawget(v, "writeInputToCS")
                if type(w) == "function" and not csObj then
                    csObj, csMethod = v, w
                end
                if rawget(v, "worldMoveVector") ~= nil and rawget(v, "isJumping") ~= nil
                    and #vecTables < 5 then
                    table.insert(vecTables, v)
                end
            end
        end
        if csObj then
            add("OBJEK CS ketemu: " .. keyDump(csObj, 30))
            add("CS.worldMoveVector = " .. vecStr(rawget(csObj, "worldMoveVector")))
            if getupvalues then
                local okU, ups = pcall(getupvalues, csMethod)
                if okU and type(ups) == "table" then
                    for name, u in pairs(ups) do
                        local tu = type(u)
                        if tu == "table" then
                            add("    method up " .. tostring(name) .. "=tbl{" .. keyDump(u, 10) .. "}")
                        elseif tu == "function" then
                            add("    method up " .. tostring(name) .. "=fn(" .. fnName(u) .. ")")
                        else
                            add("    method up " .. tostring(name) .. "=" .. tu)
                        end
                    end
                end
            end
            if getconstants then
                local okC, cs = pcall(getconstants, csMethod)
                if okC and type(cs) == "table" then
                    local strs = {}
                    for _, c in ipairs(cs) do
                        if type(c) == "string" and #c <= 32 then table.insert(strs, c) end
                    end
                    if #strs > 0 then add("    method konstanta: " .. table.concat(strs, " | ")) end
                end
            end
        else
            add("OBJEK CS: tidak ada tabel ber-field writeInputToCS")
        end
        add("tabel worldMoveVector+isJumping: " .. #vecTables)
        for i, t in ipairs(vecTables) do
            add("  VT" .. i .. ": " .. keyDump(t, 14) .. " | wmv=" .. vecStr(t.worldMoveVector))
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

local function writeVec(t, x)
    local cur = t.worldMoveVector
    local tv = typeof(cur)
    if tv == "vector" then
        t.worldMoveVector = vector.create(x, 0, 0)
    elseif tv == "Vector3" then
        t.worldMoveVector = Vector3.new(x, 0, 0)
    elseif type(cur) == "table" then
        cur.x = x
    end
    return tv
end

if actor then
    add("TES mulai — lepas kontrol...")
    flush()
    -- kandidat tulis langsung: CS dulu, lalu tiap vecTable
    local targets = {}
    if csObj and rawget(csObj, "worldMoveVector") ~= nil then
        table.insert(targets, { name = "CS", t = csObj })
    end
    for i, t in ipairs(vecTables) do
        if t ~= csObj then table.insert(targets, { name = "VT" .. i, t = t }) end
    end
    for _, tg in ipairs(targets) do
        local x0 = actor.x
        local tv
        local okT = pcall(function()
            local t0 = os.clock()
            while os.clock() - t0 < 2.5 do
                tv = writeVec(tg.t, 1)
                RunService.Heartbeat:Wait()
            end
            writeVec(tg.t, 0)
        end)
        add("TES tulis " .. tg.name .. " (" .. tostring(tv) .. "): ok=" .. tostring(okT)
            .. " dx=" .. string.format("%.2f", actor.x - x0))
        task.wait(0.5)
        if actor.x - x0 > 0.3 then break end
    end
    -- kandidat terakhir: panggil method CS per Heartbeat
    if csObj and csMethod then
        local x0 = actor.x
        local okT, errT = pcall(function()
            local t0 = os.clock()
            while os.clock() - t0 < 2.5 do
                pcall(csMethod, csObj, vector.create(1, 0, 0), false)
                RunService.Heartbeat:Wait()
            end
            pcall(csMethod, csObj, vector.create(0, 0, 0), false)
        end)
        add("TES panggil method CS: ok=" .. tostring(okT)
            .. (okT and "" or (" err=" .. tostring(errT):sub(1, 50)))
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

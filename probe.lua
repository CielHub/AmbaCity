-- GrowCity Probe v9 -- panen upvalue tryUse + TES GERAK LIVE:
-- 1) Dari upvalue tryUse: cari di tabel mana 'selectedId' tinggal + nilainya,
--    dan konfirmasi fungsi tryBreak/tryPlant/tryPlace bisa dipanen.
-- 2) Tes gerak LIVE +-7 detik: karakter akan MENCOBA jalan ke kanan sendiri
--    lewat 2 jalur bergantian (controlData.worldMoveVector, lalu
--    actor.movingX). Semua dikembalikan ke 0 sesudahnya. Berdiri di tempat
--    yang lapang & aman sebelum jalanin!
-- Hasil: panel + otomatis disalin ke clipboard.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")

local lines = {}
local function add(s) table.insert(lines, tostring(s)) end
add("== GROWCITY PROBE v9 ==")

local function fnName(fn)
    local ok, info = pcall(debug.info, fn, "n")
    return (ok and info ~= "" and info) or "?"
end

local actor, controlData, tryUse
if getgc then
    local okG, all = pcall(getgc, true)
    if okG and type(all) == "table" then
        for _, v in ipairs(all) do
            if type(v) == "table" and rawget(v, "userId") == LocalPlayer.UserId
                and type(rawget(v, "api")) == "table"
                and type(rawget(v, "x")) == "number" then
                actor = v
            end
            if type(v) == "table" and rawget(v, "worldMoveVector") ~= nil
                and rawget(v, "isJumping") ~= nil then
                controlData = v
            end
            if type(v) == "function" and not tryUse then
                local skip = false
                if isexecutorclosure then
                    local okE, isE = pcall(isexecutorclosure, v)
                    if okE and isE then skip = true end
                end
                if not skip and fnName(v) == "tryUse" then tryUse = v end
            end
        end
    end
end
add("aktor: " .. tostring(actor ~= nil) .. " | controlData: " .. tostring(controlData ~= nil)
    .. " | tryUse: " .. tostring(tryUse ~= nil))

-- 1) panen upvalue tryUse
if tryUse and getupvalues then
    local okU, ups = pcall(getupvalues, tryUse)
    if okU and type(ups) == "table" then
        local got = {}
        for name, u in pairs(ups) do
            if type(u) == "function" then
                local nm = fnName(u)
                if nm == "tryBreak" or nm == "tryPlant" or nm == "tryPlace" then
                    got[nm] = true
                end
            elseif type(u) == "table" then
                local sid = rawget(u, "selectedId")
                if sid ~= nil then
                    add("selectedId ADA di upvalue " .. tostring(name) .. " = " .. tostring(sid))
                end
                -- tabel UI backpack/quickbar: tampilkan field s* yang relevan
                if rawget(u, "cells") ~= nil and rawget(u, "columns") ~= nil then
                    local extra = {}
                    for k in pairs(u) do
                        local ks = tostring(k)
                        if ks:lower():find("sel") or ks:lower():find("quick") or ks:lower():find("hot") then
                            table.insert(extra, ks .. "=" .. tostring(rawget(u, k)))
                        end
                    end
                    add("tabel backpack/quickbar: " .. (#extra > 0 and table.concat(extra, ", ") or "(tidak ada field sel/quick/hot)"))
                end
            end
        end
        add("fungsi terpanen dari tryUse: tryBreak=" .. tostring(got.tryBreak == true)
            .. " tryPlant=" .. tostring(got.tryPlant == true)
            .. " tryPlace=" .. tostring(got.tryPlace == true))
    end
end

-- 2) TES GERAK LIVE
local function flush()
    for _, s in ipairs(lines) do print(s) end
    pcall(function()
        local f = setclipboard or toclipboard
        if type(f) == "function" then f(table.concat(lines, "\n")) end
    end)
end

if actor then
    add("TES GERAK mulai — jangan sentuh kontrol +-7 detik...")
    flush()
    local x0 = actor.x
    -- Fase A: controlData.worldMoveVector
    if controlData then
        local okVec = pcall(function()
            local t0 = os.clock()
            while os.clock() - t0 < 3 do
                controlData.worldMoveVector = vector.create(1, 0, 0)
                RunService.Heartbeat:Wait()
            end
            controlData.worldMoveVector = vector.create(0, 0, 0)
        end)
        add("Fase A (controlData): ok=" .. tostring(okVec) .. " dx=" .. string.format("%.2f", actor.x - x0))
    else
        add("Fase A: controlData tidak ada, lewati")
    end
    task.wait(0.6)
    -- Fase B: actor.movingX
    local x1 = actor.x
    local okB = pcall(function()
        local t0 = os.clock()
        while os.clock() - t0 < 3 do
            actor.movingX = 1
            RunService.Heartbeat:Wait()
        end
        actor.movingX = 0
    end)
    add("Fase B (actor.movingX): ok=" .. tostring(okB) .. " dx=" .. string.format("%.2f", actor.x - x1))
    add("TES GERAK selesai. Posisi akhir x=" .. string.format("%.2f", actor.x))
else
    add("TES GERAK batal: aktor tidak ketemu")
end

-- ---------- keluaran ----------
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

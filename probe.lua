-- GROWCITY PROBE v25: tes place block — foreground vs BACKGROUND.
-- Bug: Factory stuck karena block Cave Background (item BACKGROUND, id 14)
-- tidak pernah ter-place. Probe ini ngetes tryPlace buat item foreground
-- (kontrol) dan item background (id 14) + varian argumen layer-nya.
-- Syarat: di world farm, berdiri di lahan kosong, backpack berisi block
-- foreground (mis. Dirt) DAN Cave Background block. Panel + print + clipboard.
local out = {}
local function add(s) out[#out + 1] = tostring(s) end
add("== GROWCITY PROBE v25 ==")

local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local pg = LP and LP:FindFirstChild("PlayerGui")
local label
if pg then
    local gui = Instance.new("ScreenGui")
    gui.Name = "GCProbe"
    gui.ResetOnSpawn = false
    label = Instance.new("TextLabel")
    label.Size = UDim2.new(0, 580, 0, 340)
    label.Position = UDim2.new(0, 8, 0, 40)
    label.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    label.BackgroundTransparency = 0.3
    label.TextColor3 = Color3.fromRGB(140, 255, 160)
    label.Font = Enum.Font.Code
    label.TextSize = 13
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextYAlignment = Enum.TextYAlignment.Top
    label.Parent = gui
    gui.Parent = pg
end
local function show()
    local txt = table.concat(out, "\n")
    if label then label.Text = txt end
    print(txt)
    if setclipboard then pcall(setclipboard, txt) end
end

local ItemDB
pcall(function()
    ItemDB = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ItemDB"))
end)
local function isBg(id)
    local it = ItemDB and ItemDB[id]
    return it and it.background and true or false
end
local function kindOf(id)
    local it = ItemDB and ItemDB[id]
    return it and it.kind or "?"
end

local all = {}
if getgc then
    local ok, res = pcall(getgc, true)
    if ok and type(res) == "table" then all = res end
end

local tryPlace, backpack, world, inv, actor, actorNow
local placeFns = {}
for _, v in ipairs(all) do
    if type(v) == "function" then
        local skip = false
        if isexecutorclosure then
            local okE, isE = pcall(isexecutorclosure, v)
            if okE and isE then skip = true end
        end
        if not skip then
            local okN, nm = pcall(debug.info, v, "n")
            if okN and type(nm) == "string" then
                if nm == "tryUse" then
                    local okU, ups = pcall(getupvalues, v)
                    if okU and type(ups) == "table" then
                        for _, u in pairs(ups) do
                            if type(u) == "function" then
                                local okN2, nm2 = pcall(debug.info, u, "n")
                                if okN2 and nm2 == "tryPlace" then tryPlace = u end
                            elseif type(u) == "table" and type(rawget(u, "onItemSelected")) == "function" then
                                backpack = u
                            end
                        end
                    end
                elseif nm:lower():find("place") then
                    placeFns[#placeFns + 1] = nm
                end
            end
        end
    elseif type(v) == "table" then
        if not world and type(rawget(v, "fg")) == "table" and type(rawget(v, "bg")) == "table"
            and type(rawget(v, "w")) == "number" and type(rawget(v, "h")) == "number" then
            world = v
        end
        if not inv and type(rawget(v, "counts")) == "table" and type(rawget(v, "order")) == "table"
            and type(rawget(v, "capacity")) == "number" then
            inv = v
        end
        if rawget(v, "userId") == LP.UserId and type(rawget(v, "api")) == "table"
            and type(rawget(v, "x")) == "number" and type(rawget(v, "y")) == "number" then
            local nw = rawget(v, "now")
            if type(nw) ~= "number" or nw >= (actorNow or -1) then
                actor, actorNow = v, (type(nw) == "number" and nw or 0)
            end
        end
    end
end
add("tryPlace=" .. tostring(tryPlace ~= nil) .. " backpack=" .. tostring(backpack ~= nil)
    .. " world=" .. tostring(world ~= nil) .. " inv=" .. tostring(inv ~= nil)
    .. " aktor=" .. tostring(actor ~= nil) .. " ItemDB=" .. tostring(ItemDB ~= nil))
if #placeFns > 0 then
    table.sort(placeFns)
    add("fungsi ber-nama *place* lain: " .. table.concat(placeFns, ", "))
end
if tryPlace and getconstants then
    local okC, cs = pcall(getconstants, tryPlace)
    if okC and type(cs) == "table" then
        local ss = {}
        for _, c in pairs(cs) do
            if type(c) == "string" then ss[#ss + 1] = c end
        end
        add("tryPlace konstanta string: " .. table.concat(ss, " | "))
    end
end

-- pilih item uji dari cells backpack
local cells = backpack and rawget(backpack, "cells")
local fgItem, bgItem
if type(cells) == "table" then
    local parts = {}
    for ci, c in pairs(cells) do
        if type(c) == "table" and rawget(c, "id") ~= nil then
            local id = rawget(c, "id")
            parts[#parts + 1] = tostring(ci) .. "=" .. tostring(id) .. "(" .. kindOf(id) .. (isBg(id) and ",bg" or "") .. ")"
            if kindOf(id) ~= "seed" and id ~= 18 then
                if isBg(id) then bgItem = bgItem or id else fgItem = fgItem or id end
            end
        end
    end
    table.sort(parts)
    add("cells: " .. table.concat(parts, " "))
end
add("item uji: foreground=" .. tostring(fgItem) .. " background=" .. tostring(bgItem))

local function tapItem(id)
    if not (backpack and type(cells) == "table") then return end
    if rawget(backpack, "cur") == id or rawget(backpack, "target") == id then return end
    local btn
    for _, c in pairs(cells) do
        if type(c) == "table" and rawget(c, "id") == id then btn = rawget(c, "button") break end
    end
    if not btn then return end
    local fired = false
    if getconnections then
        for _, sig in ipairs({ "Activated", "MouseButton1Click" }) do
            local okS, conns = pcall(getconnections, btn[sig])
            if okS and type(conns) == "table" then
                for _, cn in ipairs(conns) do
                    if cn and cn.Fire then pcall(function() cn:Fire() end) fired = true end
                end
            end
        end
    end
    if not fired then
        pcall(function()
            local vim = game:GetService("VirtualInputManager")
            local pos, size = btn.AbsolutePosition, btn.AbsoluteSize
            vim:SendMouseButtonEvent(pos.X + size.X / 2, pos.Y + size.Y / 2, 0, true, game, 0)
            task.wait(0.08)
            vim:SendMouseButtonEvent(pos.X + size.X / 2, pos.Y + size.Y / 2, 0, false, game, 0)
        end)
    end
    task.wait(0.35)
end

if tryPlace and world and actor and inv and (fgItem or bgItem) then
    local px, py = math.floor(actor.x), math.floor(actor.y)
    local function fgAt(x, y) local r = world.fg[y] return (r and r[x]) or 0 end
    local function bgAt(x, y) local r = world.bg[y] return (r and r[x]) or 0 end
    local tiles = {}
    local offs = { {0, 0}, {-1, 0}, {1, 0}, {-2, 0}, {2, 0}, {-1, 1}, {0, 1}, {1, 1}, {-2, 1}, {2, 1}, {-1, -1}, {0, -1}, {1, -1} }
    for _, d in ipairs(offs) do
        local cx, cy = px + d[1], py + d[2]
        if fgAt(cx, cy) == 0 and bgAt(cx, cy) == 0 and fgAt(cx, cy + 1) ~= 0 then
            tiles[#tiles + 1] = { cx, cy }
        end
    end
    add("aktor " .. px .. "," .. py .. " | tile uji tersedia: " .. #tiles)
    local function countOf(id)
        local c = rawget(inv, "counts")
        return (type(c) == "table" and c[id]) or 0
    end
    local used = 0
    local function testPlace(tag, id, callFn)
        used += 1
        local t = tiles[used]
        if not t then add(tag .. ": tile habis") return false end
        tapItem(id)
        local c0 = countOf(id)
        local okP = pcall(callFn, t[1], t[2])
        task.wait(0.9)
        local fg, bg, c1 = fgAt(t[1], t[2]), bgAt(t[1], t[2]), countOf(id)
        local okPlace = (fg == id or bg == id) or c1 < c0
        add(tag .. " id=" .. id .. " @(" .. t[1] .. "," .. t[2] .. "): pcall=" .. tostring(okP)
            .. " fg=" .. fg .. " bg=" .. bg .. " inv " .. c0 .. "->" .. c1
            .. " => " .. (okPlace and "BERHASIL" or "GAGAL"))
        return okPlace
    end
    if fgItem then
        testPlace("FG kontrol tryPlace(x,y)", fgItem, function(x, y) tryPlace(x, y) end)
    end
    if bgItem then
        local done = testPlace("BG tryPlace(x,y)", bgItem, function(x, y) tryPlace(x, y) end)
        if not done then done = testPlace("BG tryPlace(x,y,true)", bgItem, function(x, y) tryPlace(x, y, true) end) end
        if not done then done = testPlace("BG tryPlace(x,y,2)", bgItem, function(x, y) tryPlace(x, y, 2) end) end
        if not done then testPlace("BG tryPlace(x,y,'bg')", bgItem, function(x, y) tryPlace(x, y, "bg") end) end
    end
else
    add("tes dilewati (komponen kurang / tidak ada block di backpack — isi dulu block foreground + Cave Background, jalanin ulang)")
end

add("== PROBE v25 SELESAI ==")
show()

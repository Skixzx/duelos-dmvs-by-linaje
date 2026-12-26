--[[
    =========================================================
      VENICE SILENT HUB v2  ·  MvS Duelos
    ---------------------------------------------------------
      Y = silent   M = config   H = circulo   RSHIFT = off
      En el panel: ↑↓ elige, ←→ cambia
    =========================================================
]]

do
local function main()
    if not game:IsLoaded() then game.Loaded:Wait() end

    local cloneref        = cloneref        or function(o) return o end
    local hookfunction    = hookfunction    or function(f) return f end
    local newcclosure     = newcclosure     or function(f) return f end
    local hookmetamethod  = hookmetamethod  or function(_, _, f) return f end
    local getnamecallmethod = getnamecallmethod or function() return "" end

    local Players    = cloneref(game:GetService("Players"))
    local Workspace  = cloneref(game:GetService("Workspace"))
    local UIS        = cloneref(game:GetService("UserInputService"))
    local RunService = cloneref(game:GetService("RunService"))
    local LP         = Players.LocalPlayer

    local mouse
    pcall(function() mouse = LP:GetMouse() end)

    --========================== CONFIG =========================
    local Config = {
        Enabled    = false,
        Chance     = 80,
        FOV        = 150,
        MaxAngle   = 45,
        Jitter     = 0.15,
        ShowCircle = true,
        HitPart    = "Head",
        Mode       = "auto",      -- auto | mouse | raycast | remote
        Spy        = true,
        MaxDistance = 300,
        OnlyWithGun = true,
        Keys = {
            Toggle = Enum.KeyCode.Y,
            Menu   = Enum.KeyCode.M,
            Circ   = Enum.KeyCode.H,
            Up     = Enum.KeyCode.ArrowUp,
            Down   = Enum.KeyCode.ArrowDown,
            Left   = Enum.KeyCode.ArrowLeft,
            Right  = Enum.KeyCode.ArrowRight,
            Unload = Enum.KeyCode.RightShift,
        },
    }

    local KNIFE = { "knife", "cuchillo", "blade", "navaja", "machete", "daga", "cutter", "faca" }
    local SHOOT_WORDS = { "fire", "shoot", "disparo", "shot", "hit", "attack", "damage", "bullet" }
    local PARTS = { "Head", "Torso", "Body" }
    local PART_NAME = { Head = "cabeza", Torso = "torso", Body = "cuerpo" }
    local MODES = { "auto", "mouse", "raycast", "remote" }

    local ITEMS = {
        { k = "Enabled",    n = "silent",       t = "bool" },
        { k = "Chance",     n = "probabilidad", t = "num",  min = 0,  max = 100, step = 5,   s = " %" },
        { k = "FOV",        n = "fov",          t = "num",  min = 20, max = 500, step = 10,  s = " px" },
        { k = "MaxAngle",   n = "angulo max",   t = "num",  min = 5,  max = 90,  step = 5,   s = "°" },
        { k = "Jitter",     n = "jitter",       t = "num",  min = 0,  max = 2,   step = 0.05, s = " st" },
        { k = "HitPart",    n = "parte",        t = "list", list = PARTS },
        { k = "Mode",       n = "via",          t = "list", list = MODES },
        { k = "ShowCircle", n = "circulo",      t = "bool" },
        { k = "Spy",        n = "spy log",      t = "bool" },
    }

    local conns, dead = {}, false
    local target, aimPart, aimPoint, active = nil, nil, nil, false
    local lastShot, spyHit, spyRay, spyRem = "-", 0, 0, 0
    local spyT = 0
    local panelOpen, sel = false, 1
    local function track(c) table.insert(conns, c) return c end

    local function spy(kind, txt)
        local now = os.clock()
        if kind == "hit" then spyHit = spyHit + 1
        elseif kind == "ray" then spyRay = spyRay + 1
        elseif kind == "rem" then spyRem = spyRem + 1 end
        if Config.Spy and txt and now - spyT > 0.25 then
            spyT = now
            print("[SPY]", txt)
        end
    end

    --======================== UTILIDADES =======================
    local function armed()
        if not Config.OnlyWithGun then return true end
        local char = LP.Character
        if not char then return false end
        local tool = char:FindFirstChildWhichIsA("Tool")
        if not tool then return false end
        local nm = tool.Name:lower()
        for _, w in ipairs(KNIFE) do
            if nm:find(w, 1, true) then return false end
        end
        return true
    end

    local function pickPart(char)
        if not char then return nil end
        if Config.HitPart == "Head" then
            return char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
        elseif Config.HitPart == "Torso" then
            return char:FindFirstChild("HumanoidRootPart")
                or char:FindFirstChild("UpperTorso")
                or char:FindFirstChild("Torso")
        end
        local list = {}
        for _, d in ipairs(char:GetDescendants()) do
            if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
                table.insert(list, d)
            end
        end
        if #list == 0 then return char:FindFirstChild("HumanoidRootPart") end
        return list[math.random(1, #list)]
    end

    local function camAim()
        local cam = Workspace.CurrentCamera
        if not cam then return nil, nil end
        local origin = cam.CFrame.Position
        if not aimPoint then return origin, nil end
        return origin, (aimPoint - origin).Unit
    end

    local function roll()
        if not Config.Enabled or not target then active = false return end
        if math.random(1, 100) > Config.Chance then
            active = false
            lastShot = "normal (" .. Config.Chance .. "%)"
            return
        end
        local char = target.Character
        local part = pickPart(char)
        if not part then active = false return end

        -- ángulo real de la corrección
        local cam = Workspace.CurrentCamera
        if cam then
            local m = UIS:GetMouseLocation()
            local ray = cam:ViewportPointToRay(m.X, m.Y)
            local ang = math.deg(math.acos(math.clamp(
                ray.Direction.Unit:Dot((part.Position - ray.Origin).Unit), -1, 1)))
            if ang > Config.MaxAngle then
                active = false
                lastShot = string.format("normal (%.0f°)", ang)
                return
            end
        end

        aimPart = part
        aimPoint = part.Position
        if Config.Jitter > 0 then
            local j = Config.Jitter
            aimPoint = aimPoint + Vector3.new(
                (math.random() * 2 - 1) * j,
                (math.random() * 2 - 1) * j,
                (math.random() * 2 - 1) * j)
        end
        active = true
        lastShot = "SILENT " .. (PART_NAME[Config.HitPart] or "?")
    end

    --================== HOOK 1 · MOUSE.HIT =====================
    pcall(function()
        local oldIndex
        oldIndex = hookmetamethod(game, "__index", newcclosure(function(self, key)
            if mouse and self == mouse then
                if key == "Hit" then
                    spy("hit", "el juego leyó Mouse.Hit")
                    if active and aimPoint and (Config.Mode == "auto" or Config.Mode == "mouse") then
                        return CFrame.new(aimPoint)
                    end
                elseif key == "Target" and active and aimPart
                and (Config.Mode == "auto" or Config.Mode == "mouse") then
                    return aimPart
                elseif key == "UnitRay" and active then
                    local o, d = camAim()
                    if o and d and (Config.Mode == "auto" or Config.Mode == "mouse") then
                        return Ray.new(o, d)
                    end
                end
            end
            return oldIndex(self, key)
        end))
    end)

    --================= HOOK 2 · RAYCASTS =======================
    local function spoofRay(origin, direction)
        if not active or not aimPoint or not aimPart then return false end
        if not (Config.Mode == "auto" or Config.Mode == "raycast") then return false end
        local cam = Workspace.CurrentCamera
        if not cam then return false end
        if (origin - cam.CFrame.Position).Magnitude > 4 then return false end
        if direction.Magnitude < 20 then return false end
        return true
    end

    pcall(function()
        local oldRaycast = Workspace.Raycast
        hookfunction(oldRaycast, newcclosure(function(self, origin, direction, params)
            spy("ray", "el juego usó Raycast")
            if spoofRay(origin, direction) then
                return {
                    Instance = aimPart,
                    Position = aimPoint,
                    Normal   = (origin - aimPoint).Unit,
                    Distance = (aimPoint - origin).Magnitude,
                    Material = Enum.Material.Plastic,
                }
            end
            return oldRaycast(self, origin, direction, params)
        end))
    end)

    pcall(function()
        local old = Workspace.FindPartOnRayWithIgnoreList
        hookfunction(old, newcclosure(function(self, ignoreList, ray, ...)
            spy("ray", "el juego usó FindPartOnRayWithIgnoreList")
            if spoofRay(ray.Origin, ray.Direction) then
                return aimPart, aimPoint, (ray.Origin - aimPoint).Unit, Enum.Material.Plastic
            end
            return old(self, ignoreList, ray, ...)
        end))
    end)

    pcall(function()
        local old = Workspace.FindPartOnRay
        hookfunction(old, newcclosure(function(self, ray, ...)
            spy("ray", "el juego usó FindPartOnRay")
            if spoofRay(ray.Origin, ray.Direction) then
                return aimPart, aimPoint, (ray.Origin - aimPoint).Unit, Enum.Material.Plastic
            end
            return old(self, ray, ...)
        end))
    end)

    pcall(function()
        local cam = Workspace.CurrentCamera
        if cam then
            local old = cam.ScreenPointToRay
            hookfunction(old, newcclosure(function(self, x, y, depth)
                spy("ray", "el juego usó ScreenPointToRay")
                if active and aimPoint and (Config.Mode == "auto" or Config.Mode == "raycast") then
                    local o = self.CFrame.Position
                    return Ray.new(o, (aimPoint - o).Unit)
                end
                return old(self, x, y, depth)
            end))
        end
    end)

    --================= HOOK 3 · REMOTE DE DISPARO ==============
    pcall(function()
        local oldNamecall
        oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
            local m = string.lower(getnamecallmethod())
            if (m == "fireserver" or m == "invokeserver") and active and aimPoint
            and (Config.Mode == "auto" or Config.Mode == "remote") then
                local nm = string.lower(self.Name)
                local shoot = false
                for _, w in ipairs(SHOOT_WORDS) do
                    if nm:find(w, 1, true) then shoot = true break end
                end
                if shoot then
                    local cam = Workspace.CurrentCamera
                    if cam then
                        local origin = cam.CFrame.Position
                        local dir = (aimPoint - origin).Unit
                        local args = table.pack(...)

                        local names = {}
                        for i = 1, args.n do names[i] = typeof(args[i]) end
                        spy("rem", self.Name .. " [" .. table.concat(names, ",") .. "]")

                        for i = 1, args.n do
                            local v = args[i]
                            local t = typeof(v)
                            if t == "CFrame" then
                                args[i] = CFrame.new(origin, aimPoint)
                            elseif t == "Vector3" then
                                if v.Magnitude > 1e-3 and v.Unit:Dot(dir) > 0.7 then
                                    args[i] = dir * v.Magnitude
                                elseif v.Magnitude < 3 then
                                    args[i] = dir
                                else
                                    args[i] = aimPoint
                                end
                            elseif t == "Ray" then
                                args[i] = Ray.new(origin, dir)
                            end
                        end
                        return oldNamecall(self, table.unpack(args, 1, args.n))
                    end
                end
            end
            return oldNamecall(self, ...)
        end))
    end)

    --========================= ESCANEO =========================
    local function scan(radius)
        local cam = Workspace.CurrentCamera
        if not cam then return nil end
        local m = UIS:GetMouseLocation()
        local origin = cam.CFrame.Position
        local best, bestDist = nil, math.huge

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LP then
                local char = plr.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 then
                    local part = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head")
                    if part and (origin - part.Position).Magnitude <= Config.MaxDistance then
                        local sp, onScreen = cam:WorldToViewportPoint(part.Position)
                        if onScreen then
                            local d = (Vector2.new(sp.X, sp.Y) - m).Magnitude
                            if d <= radius and d < bestDist then
                                best, bestDist = plr, d
                            end
                        end
                    end
                end
            end
        end
        return best
    end

    --===================== HUD (DRAWING) =======================
    local hp, W, H = Vector2.new(252, 320), 214, 200
    local pp, PW, PH = Vector2.new(474, 320), 236, 244
    local objs = {}
    local function dnew(cls, props)
        if not Drawing then return nil end
        local ok, obj = pcall(function() return Drawing.new(cls) end)
        if not ok or not obj then return nil end
        for k, v in pairs(props or {}) do pcall(function() obj[k] = v end) end
        table.insert(objs, obj)
        return obj
    end

    local bg    = dnew("Square", { Filled = true, Color = Color3.fromRGB(14, 12, 20), Transparency = 0.12 })
    local bar   = dnew("Square", { Filled = true, Color = Color3.fromRGB(34, 29, 46), Transparency = 0.15 })
    local dot   = dnew("Square", { Filled = true, Color = Color3.fromRGB(220, 70, 70) })
    local title = dnew("Text", { Text = "SILENT AIM", Size = 13, Outline = true, Color = Color3.fromRGB(215, 208, 235), Font = 0 })
    local hint1 = dnew("Text", { Text = "Y on/off  M config  H circ", Size = 11, Outline = true, Color = Color3.fromRGB(102, 96, 120), Font = 0 })
    local hint2 = dnew("Text", { Text = "RSHIFT desinstalar", Size = 11, Outline = true, Color = Color3.fromRGB(102, 96, 120), Font = 0 })

    local fields = {}
    for i, name in ipairs({ "estado", "objetivo", "arma", "chance", "fov", "parte", "ultimo", "spy" }) do
        fields[name] = {
            label = dnew("Text", { Text = name, Size = 11, Outline = true, Color = Color3.fromRGB(112, 106, 130), Font = 0 }),
            value = dnew("Text", { Text = "-", Size = 11, Outline = true, Color = Color3.fromRGB(234, 230, 244), Font = 0 }),
            y = 32 + (i - 1) * 17,
        }
    end

    local pbg  = dnew("Square", { Filled = true, Color = Color3.fromRGB(10, 9, 14), Transparency = 0.08 })
    local pbar = dnew("Square", { Filled = true, Color = Color3.fromRGB(44, 36, 60), Transparency = 0.1 })
    local pttl = dnew("Text", { Text = "CONFIG", Size = 13, Outline = true, Color = Color3.fromRGB(220, 210, 245), Font = 0 })
    local pfoot = dnew("Text", { Text = "↑↓ elegir   ←→ cambiar", Size = 11, Outline = true, Color = Color3.fromRGB(102, 96, 120), Font = 0 })

    local itemLabels, itemValues = {}, {}
    for i, it in ipairs(ITEMS) do
        itemLabels[i] = dnew("Text", { Text = it.n, Size = 11, Outline = true, Color = Color3.fromRGB(140, 132, 160), Font = 0 })
        itemValues[i] = dnew("Text", { Text = "-", Size = 11, Outline = true, Color = Color3.fromRGB(240, 236, 250), Font = 0 })
    end

    local circle = dnew("Circle", { Thickness = 1.4, NumSides = 72, Filled = false, Transparency = 0.7 })

    local function setAll(v) for _, o in ipairs(objs) do pcall(function() o.Visible = v end) end end

    local function fmt(it)
        local v = Config[it.k]
        if it.t == "bool" then return v and "ON" or "OFF" end
        if it.t == "list" then
            if it.k == "HitPart" then return PART_NAME[v] or v end
            return v
        end
        return tostring(v) .. (it.s or "")
    end

    local function drawHud()
        if dead then return setAll(false) end
        local on = Config.Enabled
        local col = on and Color3.fromRGB(170, 130, 255) or Color3.fromRGB(220, 70, 70)
        local char = LP.Character
        local tool = char and char:FindFirstChildWhichIsA("Tool")

        pcall(function()
            bg.Position, bg.Size = hp, Vector2.new(W, H)
            bar.Position, bar.Size = hp, Vector2.new(W, 24)
            dot.Position, dot.Size, dot.Color = hp + Vector2.new(W - 18, 8), Vector2.new(8, 8), col
            title.Position = hp + Vector2.new(10, 5)
            hint1.Position = hp + Vector2.new(10, H - 34)
            hint2.Position = hp + Vector2.new(10, H - 19)
            for _, f in pairs(fields) do
                f.label.Position = hp + Vector2.new(12, f.y)
                f.value.Position = hp + Vector2.new(W - 12 - f.value.TextBounds.X, f.y)
            end
            fields["estado"].value.Text   = on and "ACTIVO" or "INACTIVO"
            fields["estado"].value.Color  = col
            fields["objetivo"].value.Text = target and target.DisplayName or "-"
            fields["arma"].value.Text     = tool and tool.Name or "ninguna"
            fields["chance"].value.Text   = Config.Chance .. " %"
            fields["fov"].value.Text      = Config.FOV .. " px"
            fields["parte"].value.Text    = PART_NAME[Config.HitPart] or "-"
            fields["ultimo"].value.Text   = lastShot
            fields["spy"].value.Text      = string.format("%d / %d / %d", spyHit, spyRay, spyRem)

            if panelOpen then
                pbg.Position, pbg.Size = pp, Vector2.new(PW, PH)
                pbar.Position, pbar.Size = pp, Vector2.new(PW, 24)
                pttl.Position = pp + Vector2.new(10, 5)
                pfoot.Position = pp + Vector2.new(10, PH - 18)
                for i, it in ipairs(ITEMS) do
                    local y = 32 + (i - 1) * 20
                    local activeRow = (i == sel)
                    itemLabels[i].Position = pp + Vector2.new(16, y)
                    itemLabels[i].Color = activeRow and Color3.fromRGB(230, 220, 255)
                                                  or Color3.fromRGB(140, 132, 160)
                    itemValues[i].Text = fmt(it)
                    itemValues[i].Position = pp + Vector2.new(PW - 16 - itemValues[i].TextBounds.X, y)
                    itemValues[i].Color = activeRow and Color3.fromRGB(255, 255, 255)
                                                  or Color3.fromRGB(200, 194, 214)
                end
            end
        end)
        setAll(true)
    end

    --========================= TECLAS ==========================
    track(UIS.InputBegan:Connect(function(input, processed)
        if processed or dead then return end
        if UIS:GetFocusedTextBox() then return end
        local k = input.KeyCode

        if k == Config.Keys.Toggle then
            Config.Enabled = not Config.Enabled
            active = false
        elseif k == Config.Keys.Menu then
            panelOpen = not panelOpen
        elseif k == Config.Keys.Circ then
            Config.ShowCircle = not Config.ShowCircle
        elseif k == Config.Keys.Unload then
            dead = true
            active = false
            for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
            setAll(false)
            for _, o in ipairs(objs) do pcall(function() o:Remove() end) end
        elseif panelOpen then
            if k == Config.Keys.Up then
                sel = ((sel - 2) % #ITEMS) + 1
            elseif k == Config.Keys.Down then
                sel = (sel % #ITEMS) + 1
            elseif k == Config.Keys.Left or k == Config.Keys.Right then
                local dir = (k == Config.Keys.Right) and 1 or -1
                local it = ITEMS[sel]
                if it.t == "bool" then
                    Config[it.k] = not Config[it.k]
                elseif it.t == "num" then
                    Config[it.k] = math.clamp(Config[it.k] + it.step * dir, it.min, it.max)
                elseif it.t == "list" then
                    local i = 1
                    for n, v in ipairs(it.list) do if v == Config[it.k] then i = n end end
                    Config[it.k] = it.list[((i - 1 + dir) % #it.list) + 1]
                end
                if it.k == "Enabled" then active = false end
            end
        end
    end))

    track(UIS.InputBegan:Connect(function(input, processed)
        if processed or dead then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 and Config.Enabled then
            roll()
        end
    end))

    local dragging, dragOff
    track(UIS.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
        local m = UIS:GetMouseLocation()
        if m.X >= hp.X and m.X <= hp.X + W and m.Y >= hp.Y and m.Y <= hp.Y + 24 then
            dragging, dragOff = true, m - hp
        elseif panelOpen and m.X >= pp.X and m.X <= pp.X + PW
        and m.Y >= pp.Y and m.Y <= pp.Y + 24 then
            dragging, dragOff = true, m - pp
        end
    end))
    track(UIS.InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local m = UIS:GetMouseLocation() - dragOff
            if dragOff.X < W then hp = m else pp = m end
        end
    end))
    track(UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
    end))

    --========================== BUCLE ==========================
    track(RunService.RenderStepped:Connect(function()
        if dead then return end
        local cam, m = Workspace.CurrentCamera, UIS:GetMouseLocation()

        if circle then
            local show = Config.Enabled and Config.ShowCircle and cam ~= nil
            pcall(function()
                circle.Visible = show
                if show then
                    circle.Position = m
                    circle.Radius   = Config.FOV
                    circle.Color    = target and Color3.fromRGB(190, 140, 255)
                                             or Color3.fromRGB(120, 190, 255)
                end
            end)
        end

        if not Config.Enabled or not armed() then
            target = nil
            active = false
            drawHud()
            return
        end
        if UIS:GetFocusedTextBox() then return end

        target = scan(Config.FOV)

        if active and aimPart and aimPart.Parent then
            aimPoint = aimPart.Position
        elseif active then
            active = false
        end

        drawHud()
    end))

    task.wait(0.5)
    print("[SILENT] Y activa · M config · dispara una vez y mira la fila 'spy'")
end

main()
end

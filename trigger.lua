--[[
    =========================================================
      VENICE TRIGGERBOT v5  ·  MvS Duelos
    ---------------------------------------------------------
      Modo "diagnose" (por defecto): NO bloquea, solo reporta
      Modo "play": bloquea de verdad
    ---------------------------------------------------------
      T = ON/OFF   P = HUD   RSHIFT = desinstalar
    =========================================================
]]

do
local function main()
    if not game:IsLoaded() then game.Loaded:Wait() end

    local cloneref        = cloneref        or function(o) return o end
    local hookfunction    = hookfunction    or function(f) return f end
    local newcclosure     = newcclosure     or function(f) return f end
    local restorefunction = restorefunction or function() end
    local hookmetamethod  = hookmetamethod  or function(_, _, f) return f end
    local getnamecallmethod = getnamecallmethod or function() return "" end
    local checkcaller     = checkcaller     or function() return false end
    local getcallingscript = getcallingscript or function() return nil end

    local Players    = cloneref(game:GetService("Players"))
    local Workspace  = cloneref(game:GetService("Workspace"))
    local UIS        = cloneref(game:GetService("UserInputService"))
    local RunService = cloneref(game:GetService("RunService"))
    local LP         = Players.LocalPlayer

    local VIM
    pcall(function() VIM = cloneref(game:GetService("VirtualInputManager")) end)

    --========================== CONFIG =========================
    local Config = {
        Mode         = "diagnose",   -- "diagnose" | "play"
        Enabled      = false,
        OnlyWithTool = true,         -- solo dispara con arma en mano
        MaxDistance  = 300,
        Delay        = 0.08,
        DelayRandom  = 0.06,
        HoldTime     = 0.02,
        MaxCPS       = 6,            -- el revólver no da para más
        RequireMouse = false,
        FireMode     = "input",
        Bypass = {
            Kick    = true,
            Remotes = true,
            Probes  = true,
            Cloak   = true,
        },
        Keys = {
            Toggle = Enum.KeyCode.T,
            Hud    = Enum.KeyCode.P,
            Unload = Enum.KeyCode.RightShift,
        },
    }

    local KNIFE = { "knife", "cuchillo", "blade", "navaja", "machete", "daga", "cutter", "faca" }
    local AC_WORDS = {
        "anticheat", "anti cheat", "detection", "security", "moderation",
        "clientalert", "antiexploit", "exploitdetect", "punish", "softkick",
        "watchdog", "sentinel", "bac", "checker", "guard",
    }

    local conns, dead, hudOpen = {}, false, false
    local target, lastClick, kicks, blocks, logged = nil, 0, 0, 0, 0
    local function track(c) table.insert(conns, c) return c end

    local rayParams = RaycastParams.new()
    rayParams.FilterType        = Enum.RaycastFilterType.Exclude
    rayParams.IgnoreWater       = true
    rayParams.RespectCanCollide = false

    local function callerIsAC()
        local name = getcallingscript()
        if name then
            local n = tostring(name):lower()
            for _, w in ipairs(AC_WORDS) do
                if n:find(w, 1, true) then return true end
            end
        end
        return false
    end

    --================= 1 · INVENTARIO DEL AC ===================
    local function dumpAC()
        print("=========== [TB] SCRIPTS SOSPECHOSOS ===========")
        local roots = {
            LP:FindFirstChild("PlayerScripts"),
            game:GetService("ReplicatedFirst"),
            game:GetService("StarterPlayer"),
        }
        local n = 0
        for _, root in ipairs(roots) do
            if root then
                for _, d in ipairs(root:GetDescendants()) do
                    if d:IsA("LocalScript") or d:IsA("ModuleScript") or d:IsA("Script") then
                        local nm = d.Name:lower()
                        for _, w in ipairs(AC_WORDS) do
                            if nm:find(w, 1, true) then
                                n = n + 1
                                local dis = "?"
                                pcall(function() dis = tostring(d.Disabled) end)
                                print("  " .. d:GetFullName(), "|", d.ClassName, "| disabled:", dis)
                                break
                            end
                        end
                    end
                end
            end
        end
        print("=========== total: " .. n .. " ===========")
    end

    --================= 2 · CAPTURA DEL KICK ====================
    pcall(function()
        local oldKick = LP.Kick
        hookfunction(oldKick, newcclosure(function(self, ...)
            if self == LP then
                kicks = kicks + 1
                print("")
                print("########## [TB] KICK ##########")
                print("motivo: " .. tostring((...)))
                print(debug.traceback())
                print("###############################")
                if Config.Mode == "play" and Config.Bypass.Kick then return end
            end
            return oldKick(self, ...)
        end))
    end)

    --================= 3 · ESPÍA DE REMOTES ====================
    if Config.Bypass.Remotes then
        local BLOCK_REMOTE = {
            "kick", "ban", "clientalert", "anticheat", "detection", "moderation",
            "security", "reportcheat", "flagplayer", "reportplayer", "cheatreport",
            "antiexploit", "exploitdetect", "unexpectedbehavior", "clientmisc",
            "clientphysics", "punish", "softkick", "watchdog", "sentinel", "screenshot",
        }
        local BLOCK_ARG = {
            "unexpected behavior", "client misc", "client physics", "anticheat",
            "cheat detect", "exploit", "sospechoso",
        }
        local KEEP = { "useitem", "startshooting", "shoot", "fire" }

        local oldNamecall
        oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
            local m = string.lower(getnamecallmethod())
            if not checkcaller() then
                if m == "kick" then
                    blocks = blocks + 1
                    if Config.Mode == "play" and Config.Bypass.Kick then return end
                elseif m == "fireserver" or m == "invokeserver" then
                    local nm = string.lower(self.Name)
                    local keep = false
                    for _, w in ipairs(KEEP) do if nm:find(w, 1, true) then keep = true break end end
                    if not keep then
                        local hit
                        for _, w in ipairs(BLOCK_REMOTE) do if nm:find(w, 1, true) then hit = w break end end
                        if not hit then
                            local a = ...
                            if type(a) == "string" then
                                local al = string.lower(a)
                                for _, w in ipairs(BLOCK_ARG) do if al:find(w, 1, true) then hit = w break end end
                            end
                        end
                        if hit then
                            blocks = blocks + 1
                            if logged < 25 then
                                logged = logged + 1
                                print("[TB][AC] remote:", self:GetFullName(), "| arg:", tostring((...)))
                            end
                            if Config.Mode == "play" then return end
                        end
                    end
                end
            end
            return oldNamecall(self, ...)
        end))
    end

    --================= 4 · SONDAJES ============================
    if Config.Bypass.Probes and Config.Mode == "play" then
        pcall(function()
            local renvSM = getrenv().setmetatable
            local chain
            chain = hookfunction(renvSM, newcclosure(function(t, mt)
                if type(mt) == "table" and rawget(mt, "__mode") ~= nil and callerIsAC() then
                    return chain({ 1, 2, 3 }, {})
                end
                return chain(t, mt)
            end))
            local rawlen = rawlen
            hookfunction(rawlen, newcclosure(function(t)
                if type(t) == "table" and callerIsAC() then return 3 end
                return rawlen(t)
            end))
        end)
    end

    --================= 5 · CLOAKING ============================
    if Config.Bypass.Cloak and Config.Mode == "play" then
        pcall(function()
            local oldIndex
            oldIndex = hookmetamethod(game, "__index", newcclosure(function(self, key)
                if not checkcaller() then
                    if key == "Kick" and self == LP then return function() end end
                    if (key == "Name" or key == "Text") and callerIsAC() then return "" end
                end
                return oldIndex(self, key)
            end))
        end)
    end

    --======================== UTILIDADES =======================
    local function resolveCharacter(inst)
        local cur = inst
        while cur and cur ~= Workspace do
            if cur:IsA("Model") then
                local hum = cur:FindFirstChildOfClass("Humanoid")
                if hum then return cur, hum end
            end
            cur = cur.Parent
        end
    end

    local function armed()
        if not Config.OnlyWithTool then return true end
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

    local function fire()
        local char = LP.Character
        if Config.FireMode == "activate" and char then
            local tool = char:FindFirstChildWhichIsA("Tool")
            if tool then
                if pcall(function() tool:Activate() end) then return end
            end
        end
        local m = UIS:GetMouseLocation()
        local ok = pcall(function()
            if VIM then
                VIM:SendMouseButtonEvent(m.X, m.Y, 0, true, game, 0)
                task.wait(Config.HoldTime)
                VIM:SendMouseButtonEvent(m.X, m.Y, 0, false, game, 0)
            else
                game:GetService("VirtualUser"):ClickButton1(m)
            end
        end)
        if not ok then
            pcall(function() game:GetService("VirtualUser"):ClickButton1(m) end)
        end
    end

    --========================= ESCANEO =========================
    local function scanRay()
        local cam, myChar = Workspace.CurrentCamera, LP.Character
        if not cam or not myChar then return nil end

        local mouse = UIS:GetMouseLocation()
        local ray   = cam:ViewportPointToRay(mouse.X, mouse.Y)
        rayParams.FilterDescendantsInstances = { myChar, cam }

        local res = Workspace:Raycast(ray.Origin, ray.Direction * Config.MaxDistance, rayParams)
        if not res then return nil end

        local char, hum = resolveCharacter(res.Instance)
        if not char or hum.Health <= 0 or char == myChar then return nil end
        local plr = Players:GetPlayerFromCharacter(char)
        return plr
    end

    --===================== HUD (DRAWING) =======================
    local hudPos, W, H = Vector2.new(26, 320), 210, 176
    local objs = {}
    local function dnew(cls, props)
        if not Drawing then return nil end
        local ok, obj = pcall(function() return Drawing.new(cls) end)
        if not ok or not obj then return nil end
        for k, v in pairs(props or {}) do pcall(function() obj[k] = v end) end
        table.insert(objs, obj)
        return obj
    end

    local bg    = dnew("Square", { Filled = true, Color = Color3.fromRGB(12, 14, 18), Transparency = 0.12 })
    local bar   = dnew("Square", { Filled = true, Color = Color3.fromRGB(28, 33, 41), Transparency = 0.15 })
    local dot   = dnew("Square", { Filled = true, Color = Color3.fromRGB(220, 70, 70) })
    local title = dnew("Text", { Text = "TRIGGERBOT MvS", Size = 13, Outline = true, Color = Color3.fromRGB(205, 214, 228), Font = 0 })
    local hint  = dnew("Text", { Text = "T on/off  P hud  RSHIFT unload", Size = 11, Outline = true, Color = Color3.fromRGB(92, 100, 114), Font = 0 })

    local fields = {}
    for _, row in ipairs({ { "modo", 32 }, { "estado", 50 }, { "objetivo", 68 }, { "arma", 86 },
                           { "delay", 104 }, { "kicks", 122 }, { "bloqueos", 140 } }) do
        fields[row[1]] = {
            label = dnew("Text", { Text = row[1], Size = 11, Outline = true, Color = Color3.fromRGB(104, 112, 126), Font = 0 }),
            value = dnew("Text", { Text = "-", Size = 11, Outline = true, Color = Color3.fromRGB(228, 234, 242), Font = 0 }),
            y = row[2],
        }
    end

    local function setAll(v) for _, o in ipairs(objs) do pcall(function() o.Visible = v end) end end

    local function drawHud()
        if not hudOpen or dead then return setAll(false) end
        local on  = Config.Enabled
        local col = on and Color3.fromRGB(80, 220, 130) or Color3.fromRGB(220, 70, 70)
        local char = LP.Character
        local tool = char and char:FindFirstChildWhichIsA("Tool")
        pcall(function()
            bg.Position, bg.Size = hudPos, Vector2.new(W, H)
            bar.Position, bar.Size = hudPos, Vector2.new(W, 24)
            dot.Position, dot.Size, dot.Color = hudPos + Vector2.new(W - 18, 8), Vector2.new(8, 8), col
            title.Position = hudPos + Vector2.new(10, 5)
            hint.Position  = hudPos + Vector2.new(10, H - 18)
            for _, f in pairs(fields) do
                f.label.Position = hudPos + Vector2.new(12, f.y)
                f.value.Position = hudPos + Vector2.new(W - 12 - f.value.TextBounds.X, f.y)
            end
            fields["modo"].value.Text     = Config.Mode
            fields["estado"].value.Text   = on and "ACTIVO" or "INACTIVO"
            fields["estado"].value.Color  = col
            fields["objetivo"].value.Text = target and target.DisplayName or "-"
            fields["arma"].value.Text     = tool and tool.Name or "ninguna"
            fields["delay"].value.Text    = string.format("%.0f ms", (Config.Delay + Config.DelayRandom / 2) * 1000)
            fields["kicks"].value.Text    = tostring(kicks)
            fields["bloqueos"].value.Text = tostring(blocks)
        end)
        setAll(true)
    end

    --========================= TECLAS ==========================
    track(UIS.InputBegan:Connect(function(input, processed)
        if processed or dead then return end
        if input.KeyCode == Config.Keys.Toggle then
            Config.Enabled = not Config.Enabled
            lastClick = 0
        elseif input.KeyCode == Config.Keys.Hud then
            hudOpen = not hudOpen
        elseif input.KeyCode == Config.Keys.Unload then
            dead = true
            for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
            setAll(false)
            for _, o in ipairs(objs) do pcall(function() o:Remove() end) end
            pcall(function() restorefunction(LP.Kick) end)
        end
    end))

    local dragging, dragOff
    track(UIS.InputBegan:Connect(function(input)
        if not hudOpen or input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
        local m = UIS:GetMouseLocation()
        if m.X >= hudPos.X and m.X <= hudPos.X + W and m.Y >= hudPos.Y and m.Y <= hudPos.Y + 24 then
            dragging, dragOff = true, m - hudPos
        end
    end))
    track(UIS.InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            hudPos = UIS:GetMouseLocation() - dragOff
        end
    end))
    track(UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
    end))

    --========================== BUCLE ==========================
    track(RunService.RenderStepped:Connect(function()
        if dead then return end

        if not Config.Enabled then
            target = nil
            drawHud()
            return
        end
        if not armed() then
            target = nil
            drawHud()
            return
        end
        if UIS:GetFocusedTextBox() then return end
        if Config.RequireMouse and not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
            drawHud()
            return
        end

        local gap = math.max(1 / Config.MaxCPS, Config.Delay + math.random() * Config.DelayRandom)
        if os.clock() - lastClick < gap then
            drawHud()
            return
        end

        local found = scanRay()
        target = found
        drawHud()

        if found then
            lastClick = os.clock()
            fire()
        end
    end))

    --========================= ARRANQUE ========================
    task.wait(1)
    dumpAC()
    print("[TB] modo: " .. Config.Mode .. "  |  T activa, P abre HUD")
end

main()
end

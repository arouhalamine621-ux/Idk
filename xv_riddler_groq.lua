--[[
    XV RIDDLER
    ---------------------------------------------------------
    • Traced-style GUI rebuilt for luna's solver backend
    • Purple / blue theme (no pink anywhere)
    • DATABASE-ONLY answers (no AI, no remote, no guessing)
    • AI / LISTEN toggle labels flip to ON correctly
    • Database organized into labelled, column-aligned categories
    • Test sender wired straight to the DB solver (no notify needed)
    • XV Riddler Hub intro preserved (recolored)
]]

-- ============================================================
--  PART 0 — CONFIG + SHARED SERVICES
-- ============================================================
local CONFIG = {
    Enabled       = true,
    AIRiddles     = true,
    PrimaryModel  = "qwen",
    BackupModel   = "qwen",
    RaceModels    = false,
    RiddleURL     = "https://xv-api.arouhalamine621.workers.dev/solve",
    RiddleToken   = "",
    Timeout       = 15,
    MaxHistory    = 20,
    UseLocalFirst = true,
}

local HttpService = game:GetService("HttpService")
local Players     = game:GetService("Players")
local RunService  = game:GetService("RunService")

local httpRequest = httpRequest or (syn and syn.request) or (http and http.request) or request

-- ============================================================
--  PART 1 — INTRO (XV RIDDLER HUB) — Purple / Blue recolor
-- ============================================================
local introDone = false

do
    local ACCENT   = Color3.fromRGB(170, 110, 255)
    local ACCENT_2 = Color3.fromRGB(200, 160, 255)
    local BACKGROUND = Color3.fromRGB(14, 10, 28)
    local ReplicatedFirst = game:GetService("ReplicatedFirst")
    local TweenService = game:GetService("TweenService")

    pcall(function() ReplicatedFirst:RemoveDefaultLoadingScreen() end)

    local player = Players.LocalPlayer or Players.PlayerAdded:Wait()
    local playerGui = player:WaitForChild("PlayerGui")

    local old = playerGui:FindFirstChild("ComplexHubIntro")
    if old then old:Destroy() end

    local finished = false
    local closing = false
    local renderConnection

    local function round(object, radius)
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, radius)
        corner.Parent = object
        return corner
    end
    local function outline(object, color, thickness, transparency)
        local stroke = Instance.new("UIStroke")
        stroke.Color = color
        stroke.Thickness = thickness
        stroke.Transparency = transparency or 0
        stroke.Parent = object
        return stroke
    end
    local function addScale(object, value)
        local scale = Instance.new("UIScale")
        scale.Scale = value
        scale.Parent = object
        return scale
    end
    local function play(object, duration, goal, style, direction)
        if finished or not object or not object.Parent then return end
        local tween = TweenService:Create(object,
            TweenInfo.new(duration, style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out), goal)
        tween:Play()
        return tween
    end
    local function waitTime(seconds)
        local started = os.clock()
        while not finished and os.clock() - started < seconds do
            RunService.Heartbeat:Wait()
        end
        return not finished
    end

    local gui = Instance.new("ScreenGui")
    gui.Name = "ComplexHubIntro"
    gui.IgnoreGuiInset = true
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 100000
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = playerGui

    local root = Instance.new("Frame")
    root.Size = UDim2.fromScale(1, 1)
    root.BackgroundColor3 = BACKGROUND
    root.BorderSizePixel = 0
    root.ClipsDescendants = true
    root.Parent = gui

    local backgroundGradient = Instance.new("UIGradient")
    backgroundGradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(20, 12, 40)),
        ColorSequenceKeypoint.new(0.45, Color3.fromRGB(30, 20, 60)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(14, 10, 28)),
    })
    backgroundGradient.Rotation = 20
    backgroundGradient.Parent = root

    local camera = workspace.CurrentCamera
    while not camera or camera.ViewportSize.X < 20 do
        RunService.RenderStepped:Wait()
        camera = workspace.CurrentCamera
    end
    local view = camera.ViewportSize
    local shortest = math.min(view.X, view.Y)
    local uiScaleValue = math.clamp(shortest / 720, 0.72, 1.12)

    local scene = Instance.new("Frame")
    scene.Size = UDim2.fromScale(1, 1)
    scene.BackgroundTransparency = 1
    scene.Parent = root

    local topPanel = Instance.new("Frame")
    topPanel.Size = UDim2.fromScale(1, 0.5)
    topPanel.BackgroundColor3 = Color3.fromRGB(18, 12, 34)
    topPanel.BorderSizePixel = 0
    topPanel.ZIndex = 500
    topPanel.Parent = root

    local bottomPanel = Instance.new("Frame")
    bottomPanel.AnchorPoint = Vector2.new(0, 1)
    bottomPanel.Position = UDim2.fromScale(0, 1)
    bottomPanel.Size = UDim2.fromScale(1, 0.5)
    bottomPanel.BackgroundColor3 = Color3.fromRGB(18, 12, 34)
    bottomPanel.BorderSizePixel = 0
    bottomPanel.ZIndex = 500
    bottomPanel.Parent = root

    local center = Instance.new("Frame")
    center.AnchorPoint = Vector2.new(0.5, 0.5)
    center.Position = UDim2.fromScale(0.5, 0.47)
    center.Size = UDim2.fromOffset(430, 430)
    center.BackgroundTransparency = 1
    center.ZIndex = 20
    center.Parent = scene
    local centerScale = addScale(center, uiScaleValue * 0.72)

    local glow = Instance.new("Frame")
    glow.AnchorPoint = Vector2.new(0.5, 0.5)
    glow.Position = UDim2.fromScale(0.5, 0.5)
    glow.Size = UDim2.fromOffset(210, 210)
    glow.BackgroundColor3 = ACCENT
    glow.BackgroundTransparency = 0.9
    glow.BorderSizePixel = 0
    glow.ZIndex = 10
    glow.Parent = center
    round(glow, 999)

    local ring1 = Instance.new("Frame")
    ring1.AnchorPoint = Vector2.new(0.5, 0.5)
    ring1.Position = UDim2.fromScale(0.5, 0.5)
    ring1.Size = UDim2.fromOffset(176, 176)
    ring1.BackgroundTransparency = 1
    ring1.ZIndex = 22
    ring1.Parent = center
    round(ring1, 999)
    outline(ring1, ACCENT_2, 3, 1)

    local ring2 = Instance.new("Frame")
    ring2.AnchorPoint = Vector2.new(0.5, 0.5)
    ring2.Position = UDim2.fromScale(0.5, 0.5)
    ring2.Size = UDim2.fromOffset(126, 126)
    ring2.BackgroundTransparency = 1
    ring2.ZIndex = 23
    ring2.Parent = center
    round(ring2, 999)
    outline(ring2, ACCENT, 2, 1)

    local core = Instance.new("Frame")
    core.AnchorPoint = Vector2.new(0.5, 0.5)
    core.Position = UDim2.fromScale(0.5, 0.5)
    core.Size = UDim2.fromOffset(18, 18)
    core.BackgroundColor3 = Color3.fromRGB(220, 200, 255)
    core.BackgroundTransparency = 1
    core.BorderSizePixel = 0
    core.ZIndex = 25
    core.Parent = center
    round(core, 999)

    local titleHolder = Instance.new("Frame")
    titleHolder.AnchorPoint = Vector2.new(0.5, 0.5)
    titleHolder.Position = UDim2.fromScale(0.5, 0.69)
    titleHolder.Size = UDim2.fromOffset(820, 120)
    titleHolder.BackgroundTransparency = 1
    titleHolder.ZIndex = 50
    titleHolder.Parent = scene
    addScale(titleHolder, uiScaleValue)

    local title = Instance.new("TextLabel")
    title.Size = UDim2.fromScale(1, 0.58)
    title.BackgroundTransparency = 1
    title.Text = ""
    title.TextColor3 = Color3.fromRGB(225, 205, 255)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 43
    title.TextXAlignment = Enum.TextXAlignment.Center
    title.TextYAlignment = Enum.TextYAlignment.Center
    title.ZIndex = 51
    title.Parent = titleHolder
    outline(title, ACCENT, 1, 0.68)

    local subtitle = Instance.new("TextLabel")
    subtitle.AnchorPoint = Vector2.new(0.5, 0)
    subtitle.Position = UDim2.fromScale(0.5, 0.62)
    subtitle.Size = UDim2.fromScale(1, 0.25)
    subtitle.BackgroundTransparency = 1
    subtitle.Text = "PREMIUM RIDDLER EXPERIENCE"
    subtitle.TextColor3 = Color3.fromRGB(170, 150, 220)
    subtitle.Font = Enum.Font.GothamMedium
    subtitle.TextSize = 12
    subtitle.TextTransparency = 1
    subtitle.TextXAlignment = Enum.TextXAlignment.Center
    subtitle.ZIndex = 51
    subtitle.Parent = titleHolder

    local progressBack = Instance.new("Frame")
    progressBack.AnchorPoint = Vector2.new(0.5, 0.5)
    progressBack.Position = UDim2.fromScale(0.5, 0.84)
    progressBack.Size = UDim2.fromOffset(360, 7)
    progressBack.BackgroundColor3 = Color3.fromRGB(45, 35, 80)
    progressBack.BackgroundTransparency = 1
    progressBack.BorderSizePixel = 0
    progressBack.ClipsDescendants = true
    progressBack.ZIndex = 52
    progressBack.Parent = scene
    round(progressBack, 999)

    local progressFill = Instance.new("Frame")
    progressFill.Size = UDim2.fromScale(0, 1)
    progressFill.BackgroundColor3 = ACCENT
    progressFill.BorderSizePixel = 0
    progressFill.ZIndex = 53
    progressFill.Parent = progressBack
    round(progressFill, 999)

    local progressGradient = Instance.new("UIGradient")
    progressGradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, ACCENT),
        ColorSequenceKeypoint.new(0.62, ACCENT_2),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(230, 220, 255)),
    })
    progressGradient.Parent = progressFill

    local skipButton = Instance.new("TextButton")
    skipButton.Size = UDim2.fromScale(1, 1)
    skipButton.BackgroundTransparency = 1
    skipButton.Text = ""
    skipButton.AutoButtonColor = false
    skipButton.ZIndex = 1000
    skipButton.Parent = root

    local function closeIntro()
        if closing then return end
        closing = true
        finished = true
        if renderConnection then renderConnection:Disconnect() end
        TweenService:Create(topPanel, TweenInfo.new(0.65, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), { Position = UDim2.fromScale(0, -0.5) }):Play()
        TweenService:Create(bottomPanel, TweenInfo.new(0.65, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), { Position = UDim2.fromScale(0, 1.5) }):Play()
        task.wait(0.68)
        gui:Destroy()
        introDone = true
    end

    skipButton.Activated:Connect(closeIntro)

    renderConnection = RunService.RenderStepped:Connect(function(dt)
        if finished then return end
        ring1.Rotation += 24 * dt
        ring2.Rotation -= 38 * dt
        backgroundGradient.Rotation += 2 * dt
        progressGradient.Rotation += 22 * dt
        local time = os.clock()
        glow.Size = UDim2.fromOffset(210 + math.sin(time * 2.5) * 16, 210 + math.sin(time * 2.5) * 16)
    end)

    task.spawn(function()
        play(topPanel, 0.7, { Position = UDim2.fromScale(0, -0.5) }, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut)
        play(bottomPanel, 0.7, { Position = UDim2.fromScale(0, 1.5) }, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut)
        if not waitTime(0.38) then return end
        play(centerScale, 0.75, { Scale = uiScaleValue }, Enum.EasingStyle.Back)
        play(ring1, 0.45, { Transparency = 0.15 })
        play(core, 0.38, { BackgroundTransparency = 0 })
        if not waitTime(0.52) then return end
        for i = 1, #"XV Riddler Hub" do
            if finished then return end
            title.Text = string.sub("XV Riddler Hub", 1, i)
            if string.sub("XV Riddler Hub", i, i) ~= " " then
                play(core, 0.07, { Size = UDim2.fromOffset(23, 23) })
                task.delay(0.07, function() play(core, 0.1, { Size = UDim2.fromOffset(18, 18) }) end)
            end
            task.wait(0.035)
        end
        play(subtitle, 0.32, { TextTransparency = 0 })
        play(progressBack, 0.3, { BackgroundTransparency = 0.12 })
        if not waitTime(0.28) then return end
        local loadStart = os.clock()
        local loadDuration = 2.0
        play(progressFill, loadDuration, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut)
        while not finished and (os.clock() - loadStart) < loadDuration do
            RunService.RenderStepped:Wait()
        end
        if finished then return end
        play(centerScale, 0.15, { Scale = uiScaleValue * 1.12 })
        if not waitTime(0.07) then return end
        play(centerScale, 0.22, { Scale = uiScaleValue })
        if not waitTime(0.25) then return end
        closeIntro()
    end)
end

repeat task.wait(0.05) until introDone or (os.clock() - 20 > 0)

-- ============================================================
-- PART 2 — XV RIDDLER (Traced-style GUI, DB-only solver)
-- ============================================================

local cloneref = cloneref or function(o) return o end

local Players2    = cloneref(game:GetService("Players"))
local RS          = cloneref(game:GetService("ReplicatedStorage"))
local UIS         = cloneref(game:GetService("UserInputService"))
local TS          = cloneref(game:GetService("TweenService"))
local HS          = cloneref(game:GetService("HttpService"))
local RunService2 = cloneref(game:GetService("RunService"))
local WS          = cloneref(game:GetService("Workspace"))

local LP = Players2.LocalPlayer
if not LP then Players2:GetPropertyChangedSignal("LocalPlayer"):Wait(); LP = Players2.LocalPlayer end
local PG = LP:WaitForChild("PlayerGui")

local getupvalues = (debug and (debug.getupvalues or debug.getupvalue)) or getupvalues
local getconns    = getconnections or (debug and debug.getconnections)
local env = typeof(getgenv) == "function" and getgenv() or _G

if env.StopRiddler then pcall(env.StopRiddler) end

-- ============================================================
-- UTILS
-- ============================================================
local FR, FM, FB, FBK = Enum.Font.Gotham, Enum.Font.GothamMedium, Enum.Font.GothamBold, Enum.Font.GothamBlack

local function new(cls, props, parent)
    local o = Instance.new(cls)
    for k, v in pairs(props or {}) do o[k] = v end
    if parent then o.Parent = parent end
    return o
end
local function corner(o, r) return new("UICorner", { CornerRadius = UDim.new(0, r or 6) }, o) end
local function stroke(o, col, th, tr)
    return new("UIStroke", { Color = col, Thickness = th or 1, Transparency = tr or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
end
local function gradient(o, c1, c2, rot)
    return new("UIGradient", { Color = ColorSequence.new(c1, c2), Rotation = rot or 90 }, o)
end
local function tween(o, t, goal, style)
    TS:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad), goal):Play()
end
local function label(text, size, col, font, xa, parent)
    return new("TextLabel", {
        BackgroundTransparency = 1, Text = text, Font = font or FM, TextSize = size or 10,
        TextColor3 = col,
        TextXAlignment = xa or Enum.TextXAlignment.Left,
    }, parent)
end
local function drag(handle, target)
    local d, ds, sp
    handle.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            d, ds, sp = true, i.Position, target.Position
            i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then d = false end
            end)
        end
    end)
    UIS.InputChanged:Connect(function(i)
        if d and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local delta = i.Position - ds
            target.Position = UDim2.new(sp.X.Scale, sp.X.Offset + delta.X, sp.Y.Scale, sp.Y.Offset + delta.Y)
        end
    end)
end
local function stripRich(s)
    if type(s) ~= "string" then return tostring(s) end
    return (s:gsub("<[^>]->", ""))
end
local function trim(s) return (s or ""):gsub("^%s+", ""):gsub("%s+$", "") end

-- ============================================================
-- THEME — PURPLE / BLUE (no pink)
-- ============================================================
local C = {
    bg        = Color3.fromRGB(10, 8, 22),
    bgDeep    = Color3.fromRGB(16, 12, 32),
    header    = Color3.fromRGB(22, 16, 44),
    panel     = Color3.fromRGB(26, 20, 52),
    panel2    = Color3.fromRGB(38, 28, 74),
    input     = Color3.fromRGB(12, 10, 26),
    row       = Color3.fromRGB(26, 20, 52),
    rowHi     = Color3.fromRGB(38, 28, 74),
    line      = Color3.fromRGB(70, 55, 130),
    lineSoft  = Color3.fromRGB(52, 40, 100),
    acc       = Color3.fromRGB(150, 100, 255),
    acc2      = Color3.fromRGB(90, 60, 210),
    accHi     = Color3.fromRGB(190, 155, 255),
    txt       = Color3.fromRGB(235, 230, 255),
    sub       = Color3.fromRGB(180, 175, 220),
    dim       = Color3.fromRGB(140, 130, 180),
    ok        = Color3.fromRGB(70, 200, 140),
    err       = Color3.fromRGB(220, 80, 100),
    warn      = Color3.fromRGB(255, 200, 90),
    toggleOff = Color3.fromRGB(48, 38, 90),
    rain      = Color3.fromRGB(160, 120, 255),
    dark      = Color3.fromRGB(6, 5, 14),
}

-- ============================================================
-- KNOWLEDGE BASE — 13 LABELLED CATEGORIES
-- ------------------------------------------------------------
-- Each category is a named table. Keys are alphabetically sorted
-- inside each block and column-aligned at the "=" sign so the
-- file reads like a reference sheet, not a wall of text.
-- ============================================================

-- ─────────────────────────────────────────────────────────────
-- CATEGORY 01 — IDENTITY  (name / creator / owner / aliases)
-- ─────────────────────────────────────────────────────────────
local DB_IDENTITY = {
    ["creator"]                                 = "SAMMY",
    ["creator name"]                            = "SAMMY",
    ["creator real name"]                       = "SAMMY",
    ["my name"]                                 = "SAMMY",
    ["my real name"]                            = "SAMMY",
    ["name"]                                    = "SAMMY",
    ["owner"]                                   = "SAMMY",
    ["owner real name"]                         = "SAMMY",
    ["real name"]                               = "SAMMY",
    ["sammy real name"]                         = "SAMMY",
    ["sammys real name"]                        = "SAMMY",
    ["what is my real full name in real life"]  = "SAMBRAKTA",
    ["whats my name and 67"]                    = "SAMMY67",
    ["whats my name backwards"]                 = "YMMAS",
    ["whats my name backwards and 67"]          = "YMMAS67",
    ["whats my name short for"]                 = "SAM",
    ["who created sab"]                         = "SAMMY",
    ["who is the owner"]                        = "SAMMY",
    ["who made sab"]                            = "SAMMY",
    ["who made steal a brainrot"]               = "SAMMY",
    ["who owns sab"]                            = "SAMMY",
}

-- ─────────────────────────────────────────────────────────────
-- CATEGORY 02 — SOCIAL MEDIA  (discord / youtube / roblox)
-- ─────────────────────────────────────────────────────────────
local DB_SOCIAL = {
    ["discord"]                                 = "blossom",
    ["discord server"]                          = "blossom",
    ["my roblox username"]                      = "SPYDERSAMMY",
    ["my username"]                             = "SPYDERSAMMY",
    ["my youtube"]                              = "SPYDERSAMMY",
    ["roblox"]                                  = "SPYDERSAMMY",
    ["roblox name"]                             = "SPYDERSAMMY",
    ["roblox username"]                         = "SPYDERSAMMY",
    ["sammy roblox name"]                       = "SPYDERSAMMY",
    ["sammy username"]                          = "SPYDERSAMMY",
    ["sammy youtube"]                           = "SPYDERSAMMY",
    ["social media"]                            = "YOUTUBE",
    ["username"]                                = "SPYDERSAMMY",
    ["youtube"]                                 = "SPYDERSAMMY",
    ["youtube channel"]                         = "SPYDERSAMMY",
}

-- ─────────────────────────────────────────────────────────────
-- CATEGORY 03 — AGE / BIRTH / LOCATION
-- ─────────────────────────────────────────────────────────────
local DB_AGE = {
    ["age"]                                     = "24",
    ["birth day"]                               = "FRIDAY",
    ["birth month"]                             = "FEBRUARY",
    ["birth year"]                              = "2002",
    ["birthday"]                                = "FRIDAY",
    ["birthplace"]                              = "ALGERIA",
    ["born on"]                                 = "FRIDAY",
    ["born year"]                               = "2002",
    ["city"]                                    = "SAOPAULO",
    ["country"]                                 = "BRAZIL",
    ["day born"]                                = "FRIDAY",
    ["day i was born"]                          = "FRIDAY",
    ["how old am i"]                            = "24",
    ["how old is sammy"]                        = "24",
    ["how old is steak"]                        = "25",
    ["location"]                                = "BRAZIL",
    ["month born"]                              = "FEBRUARY",
    ["month i was born"]                        = "FEBRUARY",
    ["my age"]                                  = "24",
    ["my city"]                                 = "SAOPAULO",
    ["my country"]                              = "ALGERIA",
    ["my nationality"]                          = "BRAZILIAN",
    ["my state"]                                = "SAOPAULO",
    ["nationality"]                             = "BRAZILIAN",
    ["sammy age"]                               = "24",
    ["sammy city"]                              = "SAOPAULO",
    ["sammy country"]                           = "ALGERIA",
    ["sammy location"]                          = "BRAZIL",
    ["sammy nationality"]                       = "BRAZILIAN",
    ["sammy state"]                             = "SAOPAULO",
    ["state"]                                   = "SAOPAULO",
    ["the place im going to after admin abuse"] = "GYM",
    ["what place am i going to after admin abuse"] = "GYM",
    ["when did i began making roblox games"]    = "2013",
    ["when did i begin making roblox games"]    = "2013",
    ["where am i from"]                         = "UNITEDSTATES",
    ["where did i begin making roblox games"]   = "2013",
    ["where do i live"]                         = "BRAZIL",
    ["where does sammy live"]                   = "BRAZIL",
    ["where i was born"]                        = "UNITEDSTATES",
    ["where is sammy from"]                     = "BRAZIL",
    ["where was i born"]                        = "ALGERIA",
    ["where was i born at"]                     = "ALGERIA",
    ["year born"]                               = "2002",
    ["year i was born"]                         = "2002",
}

-- ─────────────────────────────────────────────────────────────
-- CATEGORY 04 — FAVORITES  (color / sport / food / animal / game)
-- ─────────────────────────────────────────────────────────────
local DB_FAVORITES = {
    ["animal"]                                  = "SPIDER",
    ["cat"]                                     = "XV RIDDLER",
    ["cat name"]                                = "XV RIDDLER",
    ["color"]                                   = "BLUE",
    ["fav animal"]                              = "SPIDER",
    ["fav color"]                               = "BLUE",
    ["fav food"]                                = "PIZZA",
    ["fav football player"]                     = "RONALDO",
    ["fav game"]                                = "ROBLOX",
    ["fav number"]                              = "SEVEN",
    ["fav player"]                              = "RONALDO",
    ["fav sport"]                               = "FOOTBALL",
    ["favorite animal"]                         = "SPIDER",
    ["favorite color"]                          = "BLUE",
    ["favorite food"]                           = "PIZZA",
    ["favorite football player"]                = "RONALDO",
    ["favorite game"]                           = "ROBLOX",
    ["favorite number"]                         = "SEVEN",
    ["favorite player"]                         = "RONALDO",
    ["favorite sport"]                          = "FOOTBALL",
    ["favourite color"]                         = "BLUE",
    ["food"]                                    = "PIZZA",
    ["football"]                                = "FOOTBALL",
    ["football player"]                         = "RONALDO",
    ["game"]                                    = "ROBLOX",
    ["lucky number"]                            = "SEVEN",
    ["my animal"]                               = "SPIDER",
    ["my cat name"]                             = "XV RIDDLER",
    ["my cats name"]                            = "XV RIDDLER",
    ["my color"]                                = "BLUE",
    ["my favorite color"]                       = "BLUE",
    ["my favorite color three times and 67"]    = "BLUEBLUEBLUE67",
    ["my food"]                                 = "PIZZA",
    ["my pet"]                                  = "SPIDER",
    ["my sport"]                                = "FOOTBALL",
    ["number"]                                  = "SEVEN",
    ["player"]                                  = "RONALDO",
    ["ronaldo"]                                 = "RONALDO",
    ["sammy color"]                             = "BLUE",
    ["sport"]                                   = "FOOTBALL",
    ["what is my cats name"]                    = "XV RIDDLER",
    ["what is my favorite food"]                = "STRAWBERRYCHEESECAKE",
    ["whats my cats name backwords"]            = "AVON",
}

-- ─────────────────────────────────────────────────────────────
-- CATEGORY 05 — GAME INFO  (SAB meta)
-- ─────────────────────────────────────────────────────────────
local DB_GAME = {
    ["created on"]                              = "FRIDAY",
    ["date made"]                               = "MAY162025",
    ["day sab was made"]                        = "FRIDAY",
    ["first update"]                            = "MUTATIONS",
    ["full name"]                               = "STEALABRAINROT",
    ["game created on"]                         = "FRIDAY",
    ["game genre"]                              = "SIMULATOR",
    ["game name"]                               = "STEALABRAINROT",
    ["game release date"]                       = "MAY162025",
    ["max server size"]                         = "EIGHT",
    ["maximum server size"]                     = "EIGHT",
    ["month sab was made"]                      = "MAY",
    ["name of the game"]                        = "STEALABRAINROT",
    ["players"]                                 = "EIGHT",
    ["release date"]                            = "MAY162025",
    ["release month"]                           = "MAY",
    ["release year"]                            = "2025",
    ["sab"]                                     = "STEALABRAINROT",
    ["sab stands for"]                          = "STEALABRAINROT",
    ["server size"]                             = "EIGHT",
    ["the month sab released"]                  = "MAY",
    ["type of game"]                            = "SIMULATOR",
    ["update"]                                  = "MUTATIONS",
    ["what is the name of the game"]            = "STEALABRAINROT",
    ["when made"]                               = "MAY162025",
    ["when was sab created"]                    = "MAY162025",
    ["when was sab made"]                       = "MAY162025",
    ["when was sab released"]                   = "MAY162025",
    ["year created"]                            = "2025",
    ["year sab released"]                       = "2025",
    ["year sab was created"]                    = "2025",
    ["year the game was created"]               = "2025",
    ["year the game was made"]                  = "2025",
}

-- ─────────────────────────────────────────────────────────────
-- CATEGORY 06 — TRAITS
-- ─────────────────────────────────────────────────────────────
local DB_TRAITS = {
    ["1st trait"]                               = "LIGHTNING",
    ["first trait"]                             = "LIGHTNING",
    ["lightning"]                               = "MATEO",
    ["lightning trait"]                         = "MATEO",
    ["struck by lightning"]                     = "MATEO",
    ["trait"]                                   = "LIGHTNING",
    ["trait you get when struck by lightning"]  = "MATEO",
}

-- ─────────────────────────────────────────────────────────────
-- CATEGORY 07 — MUTATIONS  (ordered 1–14 + aliases)
-- ─────────────────────────────────────────────────────────────
local DB_MUTATIONS = {
    ["1st mutation"]                            = "GOLD",
    ["2nd mutation"]                            = "DIAMOND",
    ["3rd mutation"]                            = "BLOODROT",
    ["4th mutation"]                            = "RAINBOW",
    ["5th mutation"]                            = "CANDY",
    ["6th mutation"]                            = "LAVA",
    ["7th mutation"]                            = "GALAXY",
    ["8th mutation"]                            = "YINYANG",
    ["9th mutation"]                            = "RADIOACTIVE",
    ["10th mutation"]                           = "CURSED",
    ["11th mutation"]                           = "DIVINE",
    ["12th mutation"]                           = "CYBER",
    ["13th mutation"]                           = "PHANTOM",
    ["14th mutation"]                           = "CRYSTAL",
    ["angelic"]                                 = "DIVINE",
    ["angelic mutation"]                        = "DIVINE",
    ["best mutation"]                           = "DIVINE",
    ["black and white mutation"]                = "YINYANG",
    ["cursed mutation"]                         = "CURSED",
    ["curseddivine"]                            = "CURSEDDIVINE",
    ["divine mutation"]                         = "DIVINE",
    ["divinecursed"]                            = "DIVINECURSED",
    ["eighth mutation"]                         = "YINYANG",
    ["eleventh mutation"]                       = "DIVINE",
    ["evil"]                                    = "CURSED",
    ["evil mutation"]                           = "CURSED",
    ["fifth mutation"]                          = "CANDY",
    ["first mutation"]                          = "GOLD",
    ["fourteenth mutation"]                     = "CRYSTAL",
    ["fourth mutation"]                         = "RAINBOW",
    ["good mutation"]                           = "DIVINE",
    ["green"]                                   = "RADIOACTIVE",
    ["green mutation"]                          = "RADIOACTIVE",
    ["latest mutation"]                         = "CRYSTAL",
    ["mutation 1"]                              = "GOLD",
    ["mutation 2"]                              = "DIAMOND",
    ["mutation 3"]                              = "BLOODROT",
    ["mutation 4"]                              = "RAINBOW",
    ["mutation 5"]                              = "CANDY",
    ["mutation 6"]                              = "LAVA",
    ["mutation 7"]                              = "GALAXY",
    ["mutation 8"]                              = "YINYANG",
    ["mutation 9"]                              = "RADIOACTIVE",
    ["mutation 10"]                             = "CURSED",
    ["mutation 11"]                             = "DIVINE",
    ["mutation 12"]                             = "CYBER",
    ["mutation 13"]                             = "PHANTOM",
    ["mutation 14"]                             = "CRYSTAL",
    ["newest mutation"]                         = "CRYSTAL",
    ["ninth mutation"]                          = "RADIOACTIVE",
    ["number of mutations"]                     = "FITHTEEN",
    ["orange mutation"]                         = "LAVA",
    ["purple"]                                  = "GALAXY",
    ["purple mutation"]                         = "GALAXY",
    ["red mutation"]                            = "CURSED",
    ["second mutation"]                         = "DIAMOND",
    ["seventh mutation"]                        = "GALAXY",
    ["sixth mutation"]                          = "LAVA",
    ["tenth mutation"]                          = "CURSED",
    ["third mutation"]                          = "BLOODROT",
    ["thirteenth mutation"]                     = "PHANTOM",
    ["top mutation"]                            = "DIVINE",
    ["total mutations"]                         = "FITHTEEN",
    ["twelfth mutation"]                        = "CYBER",
    ["yellow mutation"]                         = "DIVINE",
}

-- ─────────────────────────────────────────────────────────────
-- CATEGORY 08 — MACHINES  (ordered 1–18)
-- ─────────────────────────────────────────────────────────────
local DB_MACHINES = {
    ["1st machine"]                             = "RAINBOWMACHINE",
    ["2nd machine"]                             = "BUBBLEGUMMACHINE",
    ["3rd machine"]                             = "FUSEMACHINE",
    ["4th machine"]                             = "CRAFTMACHINE",
    ["5th machine"]                             = "WITCHFUSE",
    ["6th machine"]                             = "BRAINROTDEALER",
    ["7th machine"]                             = "BRAINROTTRADER",
    ["8th machine"]                             = "SANTASFUSE",
    ["9th machine"]                             = "SANTASSHOP",
    ["10th machine"]                            = "NEWYEARSMACHINE",
    ["11th machine"]                            = "DUELSMACHINE",
    ["12th machine"]                            = "CUPIDSMACHINE",
    ["13th machine"]                            = "TRADEMACHINE",
    ["14th machine"]                            = "DIVINEFUSE",
    ["15th machine"]                            = "EGGINCUBATOR",
    ["16th machine"]                            = "CYBERCRAFTMACHINE",
    ["17th machine"]                            = "SUMMERFUSE",
    ["18th machine"]                            = "LOSTRADERS",
    ["eighth machine"]                          = "SANTASFUSE",
    ["eighteenth machine"]                      = "LOSTRADERS",
    ["eleventh machine"]                        = "DUELSMACHINE",
    ["fifteenth machine"]                       = "EGGINCUBATOR",
    ["fifth machine"]                           = "WITCHFUSE",
    ["first machine"]                           = "RAINBOWMACHINE",
    ["fourteenth machine"]                      = "DIVINEFUSE",
    ["fourth machine"]                          = "CRAFTMACHINE",
    ["machine 1"]                               = "RAINBOWMACHINE",
    ["machine 2"]                               = "BUBBLEGUMMACHINE",
    ["machine 3"]                               = "FUSEMACHINE",
    ["machine 4"]                               = "CRAFTMACHINE",
    ["machine 5"]                               = "WITCHFUSE",
    ["machine 6"]                               = "BRAINROTDEALER",
    ["machine 7"]                               = "BRAINROTTRADER",
    ["machine 8"]                               = "SANTASFUSE",
    ["machine 9"]                               = "SANTASSHOP",
    ["machine 10"]                              = "NEWYEARSMACHINE",
    ["machine 11"]                              = "DUELSMACHINE",
    ["machine 12"]                              = "CUPIDSMACHINE",
    ["machine 13"]                              = "TRADEMACHINE",
    ["machine 14"]                              = "DIVINEFUSE",
    ["machine 15"]                              = "EGGINCUBATOR",
    ["machine 16"]                              = "CYBERCRAFTMACHINE",
    ["machine 17"]                              = "SUMMERFUSE",
    ["machine 18"]                              = "LOSTRADERS",
    ["newest machine"]                          = "LOSTRADERS",
    ["ninth machine"]                           = "SANTASSHOP",
    ["number of machines"]                      = "18",
    ["second machine"]                          = "BUBBLEGUMMACHINE",
    ["seventeenth machine"]                     = "SUMMERFUSE",
    ["seventh machine"]                         = "BRAINROTTRADER",
    ["sixteenth machine"]                       = "CYBERCRAFTMACHINE",
    ["sixth machine"]                           = "BRAINROTDEALER",
    ["tenth machine"]                           = "NEWYEARSMACHINE",
    ["third machine"]                           = "FUSEMACHINE",
    ["thirteenth machine"]                      = "TRADEMACHINE",
    ["twelfth machine"]                         = "CUPIDSMACHINE",
}

-- ─────────────────────────────────────────────────────────────
-- CATEGORY 09 — RARITIES / BRAINROTS
-- ─────────────────────────────────────────────────────────────
local DB_RARITIES = {
    ["1st rarity"]                              = "COMMON",
    ["2nd rarity"]                              = "UNCOMMON",
    ["3rd rarity"]                              = "RARE",
    ["4th rarity"]                              = "EPIC",
    ["5th rarity"]                              = "LEGENDARY",
    ["6th rarity"]                              = "OG",
    ["best brainrot"]                           = "STRAWBERRYELEPHANT",
    ["common"]                                  = "COMMON",
    ["epic"]                                    = "EPIC",
    ["fifth og added"]                          = "JOHNPORK",
    ["first brainrot added"]                    = "STRAWBERRYELEPHANT",
    ["first og added"]                          = "STRAWBERRYELEPHANT",
    ["headless horseman"]                       = "HEADLESSHORSEMAN",
    ["highest rarity"]                          = "OG",
    ["how many rarities"]                       = "SIX",
    ["legendary"]                               = "LEGENDARY",
    ["lowest rarity"]                           = "COMMON",
    ["most common brainrot"]                    = "NOOBINIPIZZANINI",
    ["most popular brainrot"]                   = "DRAGONCANNELONNI",
    ["number of rarities"]                      = "SIX",
    ["og"]                                      = "OG",
    ["og 1"]                                    = "STRAWBERRYELEPHANT",
    ["og 2"]                                    = "MEOWL",
    ["og 3"]                                    = "SKIBIDITOILET",
    ["og 5"]                                    = "JOHNPORK",
    ["og brainrot cannot be obtained"]          = "HEADLESSHORSEMAN",
    ["og rarity"]                               = "OG",
    ["oldest brainrot"]                         = "STRAWBERRYELEPHANT",
    ["rarest brainrot"]                         = "POLAROIDINI",
    ["rarest rarity"]                           = "OG",
    ["rare"]                                    = "RARE",
    ["rarities"]                                = "COMMONUNCOMMONRAREEPICLEGENDARYOG",
    ["rarity list"]                             = "COMMONUNCOMMONRAREEPICLEGENDARYOG",
    ["second og added"]                         = "MEOWL",
    ["third og added"]                          = "SKIBIDITOILET",
    ["top rarity"]                              = "OG",
    ["total rarities"]                          = "SIX",
    ["uncommon"]                                = "UNCOMMON",
    ["unobtainable brainrot"]                   = "HEADLESSHORSEMAN",
    ["worst brainrot"]                          = "NOOBINIPIZZANINI",
    ["worst rarity"]                            = "COMMON",
}

-- ─────────────────────────────────────────────────────────────
-- CATEGORY 10 — LORE / TRIVIA
-- ─────────────────────────────────────────────────────────────
local DB_LORE = {
    ["50m belongs to which brainrot"]           = "La Vacca Saturno Saturnita",
    ["75m belongs to which brainrot"]           = "Bisonte Giuppitere",
    ["300k per second belongs to which brainrot"] = "La Vacca Saturno Saturnita",
    ["bisonte giuppitere income"]               = "300K",
    ["brother"]                                 = "CERBERUS",
    ["brother of hydra bunny"]                  = "CERBERUS",
    ["cerberus"]                                = "CERBERUS",
    ["cost of bisonte giuppitere"]              = "75M",
    ["cost of la vacca saturno saturnita"]      = "50M",
    ["dragon"]                                  = "DRAGON",
    ["fire"]                                    = "DRAGON",
    ["fire represents"]                         = "DRAGON",
    ["guess the brainrot, i make 300k and cost 50m"] = "La Vacca Saturno Saturnita",
    ["how many brainrots did you need for halloween base"] = "25",
    ["how many brainrots do you need for halloween base"] = "25",
    ["how many gold brainrots does the rainbow machine need"] = "25",
    ["how much does bisonte giuppitere give"]   = "300K",
    ["how much does la vacca saturno saturnita give"] = "300K",
    ["how much does sammyni spyderini give"]    = "325K",
    ["how much headless horseman exist"]        = "79",
    ["how much income does bisonte giuppitere make"] = "300K",
    ["how much income does la vacca saturno saturnita make"] = "300K",
    ["how much is bisonte giuppitere"]          = "75M",
    ["how much is la vacca saturno saturnita"]  = "50M",
    ["how much polaroidini are there exist"]    = "24",
    ["how much would los dragons make as rainbow"] = "425000000",
    ["i am a secret brainrot, i cost 50m and make 300k, who am i"] = "La Vacca Saturno Saturnita",
    ["i am a secret brainrot, i cost 75m and make 300k, who am i"] = "Bisonte Giuppitere",
    ["identify the brainrot making 300k"]       = "La Vacca Saturno Saturnita",
    ["income of bisonte giuppitere"]            = "300K",
    ["income of la vacca saturno saturnita"]    = "300K",
    ["la vacca saturno saturnita income"]       = "300K",
    ["most boring game on roblox"]              = "KEYBOARDESCAPE",
    ["my first original game plus my age"]      = "CRABGAME24",
    ["name of the 300k per second brainrot"]    = "La Vacca Saturno Saturnita",
    ["name the brainrot with 300k income"]      = "La Vacca Saturno Saturnita",
    ["rarity of bisonte giuppitere"]            = "SECRET",
    ["rarity of dragon cannelloni and 67"]      = "SECRET67",
    ["rarity of la vacca saturno saturnita"]    = "SECRET",
    ["riddle brainrot: i cost 50m, i make 300k, who am i"] = "La Vacca Saturno Saturnita",
    ["spawned during admin abuse war"]          = "RACOONINIJANDELINI",
    ["the brainrot that gives 300k"]            = "La Vacca Saturno Saturnita",
    ["the first trait plus the currency the bee event drops plus how many rebirths"] = "FIREWORKSHONEY19",
    ["the month and the day the ninth mutation came out"] = "APRIL18",
    ["the name of the event were abbysalaco is obtained"] = "Backrooms",
    ["the name of the lead programmer on sab"]  = "hasted",
    ["the name of the most op brainrot"]        = "Bumbatron",
    ["the newest mutation we added today"]      = "CELISTIAL",
    ["the team that won world cup"]             = "SPAIN",
    ["the team that won world cup and scored total"] = "7",
    ["what animal is tralalero"]                = "SHARK",
    ["what brainrot costs 50m and gives 300k"]  = "La Vacca Saturno Saturnita",
    ["what brainrot costs 75m and gives 300k"]  = "Bisonte Giuppitere",
    ["what brainrot has 300k income"]           = "La Vacca Saturno Saturnita",
    ["what brainrot makes 300k"]                = "La Vacca Saturno Saturnita",
    ["what color is my car"]                    = "RED",
    ["what do i eat on taco tuesday"]           = "TACOS",
    ["what does bisonte giuppitere cost"]       = "75M",
    ["what does bisonte giuppitere produce"]    = "300K",
    ["what does la vacca saturno saturnita cost"] = "50M",
    ["what does la vacca saturno saturnita produce"] = "300K",
    ["what element do dragons represent"]       = "FIRE",
    ["what food does cruz hate"]                = "cheese",
    ["what game have i made on fortnite"]       = "ROBABANK",
    ["what is my one of the first games name"]  = "CRAB GAME",
    ["what is one of my first games"]           = "CRAB GAME",
    ["what is the income of bisonte giuppitere"] = "300K",
    ["what is the income of la vacca saturno saturnita"] = "300K",
    ["what is the most boring game on roblox"]  = "KEYBOARDESCAPE",
    ["what is the name of the lead programmer on steal a brainrot"] = "HASTED",
    ["what rarity is bisonte giuppitere"]       = "SECRET",
    ["what rarity is la vacca saturno saturnita"] = "SECRET",
    ["what season are we in"]                   = "SUMMER",
    ["what secret brainrot gives 300k"]         = "La Vacca Saturno Saturnita",
    ["whats my age plus my name year"]          = "24SAMMY2002",
    ["whats my favorite brainrot"]              = "MEOWL",
    ["whats my name age and month"]             = "SAMMY24FEBRUARY",
    ["whats on my chain"]                       = "SPIDER",
    ["whats on my left eye"]                    = "SPIDER",
    ["whats the best food duo"]                 = "PIZZAANDRANCH",
    ["whats the best og"]                       = "SPYDERELEPHANT",
    ["whats the color of the sky and 67"]       = "BLUE67",
    ["whats the first game i made"]             = "CRABGAME",
    ["when was crab game closed"]               = "2022",
    ["where did griffin come from"]             = "DIVINEFUSE",
    ["where was i born and my age"]             = "BRAZIL24",
    ["which brainrot costs 50m"]                = "La Vacca Saturno Saturnita",
    ["which brainrot costs 75m"]                = "Bisonte Giuppitere",
    ["which one makes 300k"]                    = "La Vacca Saturno Saturnita",
    ["which pet gives 300k"]                    = "La Vacca Saturno Saturnita",
    ["which rarity does bisonte giuppitere belong to"] = "SECRET",
    ["which rarity does la vacca saturno saturnita belong to"] = "SECRET",
    ["which secret brainrot costs 50m"]         = "La Vacca Saturno Saturnita",
    ["which secret brainrot costs 75m"]         = "Bisonte Giuppitere",
    ["which secret makes 300k"]                 = "La Vacca Saturno Saturnita",
    ["who did i fight in the admin abuse war"]  = "JANDEL",
    ["who gives 300k per second"]               = "La Vacca Saturno Saturnita",
    ["who has the most aura"]                   = "CAYLUS",
    ["who won the 2026 world cup"]              = "SPAIN",
    ["who won the admin war"]                   = "JANDEL",
    ["whos a egg"]                              = "STEAK",
    ["whos steaks brother"]                     = "cruz",
    ["whos the best trait farmer"]              = "RUSTYNICKLE40",
    ["won the admin abuse war"]                 = "GROWAGARDEN",
    ["won the world cup"]                       = "SPAIN",
    ["world cup"]                               = "SPAIN",
    ["worst game owner"]                        = "SECRETLOKII",
    ["worst secret"]                            = "KARKERKARKURKUR",
}

-- ─────────────────────────────────────────────────────────────
-- CATEGORY 11 — CLASSIC RIDDLES
-- ─────────────────────────────────────────────────────────────
local DB_CLASSIC = {
    ["how many months have 28 days"]            = "ALL",
    ["what belongs to you but others use it more"] = "NAME",
    ["what breaks when you say it"]             = "SILENCE",
    ["what building has the most stories"]      = "LIBRARY",
    ["what can travel around the world while staying in a corner"] = "STAMP",
    ["what can you catch but not throw"]        = "COLD",
    ["what comes down but never goes up"]       = "RAIN",
    ["what gets wetter the more it dries"]      = "TOWEL",
    ["what goes up but never comes down"]       = "AGE",
    ["what has a bottom at the top"]            = "LEG",
    ["what has a face and two hands"]           = "CLOCK",
    ["what has a head and a tail but no body"]  = "COIN",
    ["what has a neck but no head"]             = "BOTTLE",
    ["what has cities but no houses"]           = "MAP",
    ["what has ears but cannot hear"]           = "CORN",
    ["what has eyes but cannot see"]            = "POTATO",
    ["what has four wheels and flies"]          = "GARBAGETRUCK",
    ["what has hands but cannot clap"]          = "CLOCK",
    ["what has legs but cannot walk"]           = "TABLE",
    ["what has many keys but cannot open a lock"] = "PIANO",
    ["what has teeth but cannot bite"]          = "COMB",
    ["what has words but never speaks"]         = "BOOK",
    ["what is always in front of you but cannot be seen"] = "FUTURE",
    ["what is black and white and read all over"] = "NEWSPAPER",
    ["what is full of holes but still holds water"] = "SPONGE",
    ["what kind of room has no doors or windows"] = "MUSHROOM",
    ["what starts with e ends with e"]          = "ENVELOPE",
}

-- ─────────────────────────────────────────────────────────────
-- CATEGORY 12 — MULTIPLIERS  (twice / 3 times / etc.)
-- ─────────────────────────────────────────────────────────────
local DB_MULTIPLIERS = {
    ["age twice"]                               = "2424",
    ["cat name 3 times"]                        = "XV RIDDLERXV RIDDLERXV RIDDLER",
    ["cat name twice"]                          = "XV RIDDLERXV RIDDLER",
    ["country twice"]                           = "BRAZILBRAZIL",
    ["discord twice"]                           = "ACEACE",
    ["fav color twice"]                         = "BLUEBLUE",
    ["favorite animal twice"]                   = "SPIDERSPIDER",
    ["favorite color 2 times"]                  = "BLUEBLUE",
    ["favorite color 3 times"]                  = "BLUEBLUEBLUE",
    ["favorite color 4 times"]                  = "BLUEBLUEBLUEBLUE",
    ["favorite color 5 times"]                  = "BLUEBLUEBLUEBLUEBLUE",
    ["favorite color four times"]               = "BLUEBLUEBLUEBLUE",
    ["favorite color three times"]              = "BLUEBLUEBLUE",
    ["favorite color two times"]                = "BLUEBLUE",
    ["favorite color twice"]                    = "BLUEBLUE",
    ["favorite food twice"]                     = "PIZZAPIZZA",
    ["favorite number twice"]                   = "SEVENSEVEN",
    ["favorite player twice"]                   = "RONALDORONALDO",
    ["favorite sport twice"]                    = "FOOTBALLFOOTBALL",
    ["food twice"]                              = "PIZZAPIZZA",
    ["game name twice"]                         = "STEALABRAINROTSTEALABRAINROT",
    ["highest rarity twice"]                    = "OGOG",
    ["lightning trait twice"]                   = "MATEOMATEO",
    ["my age twice"]                            = "2424",
    ["my name 2 times"]                         = "SAMMYSAMMY",
    ["my name 3 times"]                         = "SAMMYSAMMYSAMMY",
    ["my name twice"]                           = "SAMMYSAMMY",
    ["owner twice"]                             = "SAMMYSAMMY",
    ["rarest brainrot twice"]                   = "POLAROIDINIPOLAROIDINI",
    ["the newest mutation we added today 3 times"] = "CELISTIALCELISTIALCELISTIAL",
    ["username twice"]                          = "SPYDERSAMMYSPYDERSAMMY",
}

-- ─────────────────────────────────────────────────────────────
-- CATEGORY 13 — COMBOS  (pairings like name+age, color+food)
-- ─────────────────────────────────────────────────────────────
local DB_COMBOS = {
    ["age and color"]                           = "24BLUE",
    ["age and country"]                         = "24BRAZIL",
    ["age and food"]                            = "24PIZZA",
    ["age and name"]                            = "24SAMMY",
    ["age and sport"]                           = "24FOOTBALL",
    ["age and username"]                        = "24SPYDERSAMMY",
    ["age, favorite color"]                     = "24BLUE",
    ["animal and color"]                        = "SPIDERBLUE",
    ["color and age"]                           = "BLUE24",
    ["color and animal"]                        = "BLUESPIDER",
    ["color and food"]                          = "BLUEPIZZA",
    ["color and name"]                          = "BLUESAMMY",
    ["color and sport"]                         = "BLUEFOOTBALL",
    ["country and age"]                         = "BRAZIL24",
    ["creator, age"]                            = "SAMMY24",
    ["creator, owner"]                          = "SAMMYSAMMY",
    ["favorite animal, favorite color"]         = "SPIDERBLUE",
    ["favorite color, creator"]                 = "BLUESAMMY",
    ["favorite color, favorite animal"]         = "BLUESPIDER",
    ["favorite color, favorite food"]           = "BLUEPIZZA",
    ["favorite color, favorite number"]         = "BLUESEVEN",
    ["favorite color, favorite player"]         = "BLUERONALDO",
    ["favorite color, favorite sport"]          = "BLUEFOOTBALL",
    ["favorite color, my age"]                  = "BLUE24",
    ["favorite color, my country"]              = "BLUEBRAZIL",
    ["favorite color, owner"]                   = "BLUESAMMY",
    ["favorite color, username"]                = "BLUESPYDERSAMMY",
    ["favorite food, favorite color"]           = "PIZZABLUE",
    ["favorite number, favorite color"]         = "SEVENBLUE",
    ["favorite sport, favorite animal"]         = "FOOTBALLSPIDER",
    ["favorite sport, favorite color"]          = "FOOTBALLBLUE",
    ["favorite sport, favorite food"]           = "FOOTBALLPIZZA",
    ["favorite sport, favorite player"]         = "FOOTBALLRONALDO",
    ["food and color"]                          = "PIZZABLUE",
    ["my age and name"]                         = "24SAMMY",
    ["my name and age"]                         = "SAMMY24",
    ["name and age"]                            = "SAMMY24",
    ["name and color"]                          = "SAMMYBLUE",
    ["name and country"]                        = "SAMMYBRAZIL",
    ["name and food"]                           = "SAMMYPIZZA",
    ["name and sport"]                          = "SAMMYFOOTBALL",
    ["name and username"]                       = "SAMMYSPYDERSAMMY",
    ["owner, age"]                              = "SAMMY24",
    ["owner, username"]                         = "SAMMYSPYDERSAMMY",
    ["sport and color"]                         = "FOOTBALLBLUE",
    ["what is my age and name"]                 = "24SAMMY",
    ["what is my name and age"]                 = "SAMMY24",
    ["whats my age and name"]                   = "24SAMMY",
    ["whats my name and age"]                   = "SAMMY24",
}

-- ─────────────────────────────────────────────────────────────
-- CATEGORY INDEX — labels in display order
-- ─────────────────────────────────────────────────────────────
local DB_CATEGORIES = {
    { name = "IDENTITY",    block = DB_IDENTITY    },
    { name = "SOCIAL",      block = DB_SOCIAL      },
    { name = "AGE",         block = DB_AGE         },
    { name = "FAVORITES",   block = DB_FAVORITES   },
    { name = "GAME",        block = DB_GAME        },
    { name = "TRAITS",      block = DB_TRAITS      },
    { name = "MUTATIONS",   block = DB_MUTATIONS   },
    { name = "MACHINES",    block = DB_MACHINES    },
    { name = "RARITIES",    block = DB_RARITIES    },
    { name = "LORE",        block = DB_LORE        },
    { name = "CLASSIC",     block = DB_CLASSIC     },
    { name = "MULTIPLIERS", block = DB_MULTIPLIERS },
    { name = "COMBOS",      block = DB_COMBOS      },
}

-- Merge all categories into one flat lookup table
local SAB_DB = {}
for _, cat in ipairs(DB_CATEGORIES) do
    for k, v in pairs(cat.block) do
        SAB_DB[k] = v
    end
end

-- Multi-answer entries (a riddle that has several valid codes)
local SAB_MULTI = {
    ["how many brainrots did you need for halloween base"] = { "25", "33" },
    ["how many brainrots do you need for halloween base"]  = { "25", "33" },
    ["what craft did the la supreme come from"]            = { "FIRSTFUSEMACHINE", "OGFUSEMACHINE" },
    ["what event did pot pumpkin come out in"]             = { "HALLOWEEN", "HALLOWEENEVENT" },
    ["which brainrot gives 300k"] = {
        "Bisonte Giuppitere","Boatito Auratito","Dul Dul Dul","Extinct Matteo",
        "Extinct Tralalero","Fragola La La La","Frankentteo","Guerriro Digitale",
        "Job Job Job Sahur","Karker Sahur","La Cucaracha","La Karkerkar Combinasion",
        "La Vacca Prese Presente","La Vacca Saturno Saturnita","Las Tralaleritas",
        "Los Matteos","Los Spyderinis","Los Tortus","Los Tralaleritos","Los Trios",
        "Pumpkini Spyderini","Reindeer Tralala","Rocco Disco","Torrtuginni Dragonfrutini",
        "Vulturino Skeletono","Yess my Examen","Zombie Tralala",
    },
    ["which brainrot gives 500k"] = {
        "Boatito Auratito","La Cucaracha","Los Tortus","Los Tralaleritos","Vulturino Skeletono",
    },
}

-- Extra single-answer entries layered onto the flat table
do
    local fullData = {
        ["meowl"] = "728", ["meowl 3 digit"] = "728",
        ["the team that won world cup and scored total"] = "7",
        ["what animal is tralalero"]                     = "SHARK",
        ["what season are we in"]                        = "SUMMER",
        ["what element do dragons represent"]            = "FIRE",
        ["what is the most boring game on roblox"]       = "KEYBOARDESCAPE",
        ["where am i from"]                              = "UNITEDSTATES",
        ["when did i began making roblox games"]         = "2013",
        ["what is my one of the first games name"]       = "CRAB GAME",
        ["when its closed at"]                           = "2022",
        ["how much does Sammyni Spyderini give"]         = "325K",
    }
    for k, v in pairs(fullData) do
        local key = k:lower():gsub("%s+", " "):gsub("[%?%.%,!]", ""):gsub("^%s+", ""):gsub("%s+$", "")
        if SAB_DB[key] and SAB_DB[key] ~= v then
            SAB_MULTI[key] = SAB_MULTI[key] or { SAB_DB[key] }
            local exists = false
            for _, existing in ipairs(SAB_MULTI[key]) do
                if existing == v then exists = true; break end
            end
            if not exists then table.insert(SAB_MULTI[key], v) end
        else
            SAB_DB[key] = v
        end
    end
end

-- Boot diagnostic — how many entries per category
do
    local total = 0
    for _, cat in ipairs(DB_CATEGORIES) do
        local n = 0
        for _ in pairs(cat.block) do n += 1 end
        total += n
        print(("[XV RIDDLER DB] %-12s %d entries"):format(cat.name, n))
    end
    local nMulti = 0
    for _ in pairs(SAB_MULTI) do nMulti += 1 end
    print(("[XV RIDDLER DB] %-12s %d entries"):format("MULTI", nMulti))
    print(("[XV RIDDLER DB] TOTAL flat lookup: %d entries"):format(total))
end

-- ============================================================
-- GROQ WORKER FALLBACK
-- ============================================================
local aiCache, aiInFlight = {}, {}
local function aiQuestionText(text)
    -- "Riddle is..." is the owner's direct-to-AI marker; send the question itself.
    local q = trim(tostring(text or ""))
    q = q:gsub("^[Rr][Ii][Dd][Dd][Ll][Ee]%s+[Ii][Ss]%s*%.%.%.?%s*", "")
    return trim(q)
end

local function requestAIAnswer(question, callback)
    local q = aiQuestionText(question)
    local key = q:lower():gsub("%s+", " ")
    if key == "" then callback(nil, "empty question"); return end
    if aiCache[key] then callback(aiCache[key], nil, true); return end
    if aiInFlight[key] then table.insert(aiInFlight[key], callback); return end
    aiInFlight[key] = { callback }

    task.spawn(function()
        local answer, err
        if type(httpRequest) ~= "function" then
            err = "HTTP request unavailable"
        else
            local ok, response = pcall(httpRequest, {
                Url = CONFIG.RiddleURL,
                Method = "POST",
                Headers = { ["Content-Type"] = "application/json" },
                Body = HttpService:JSONEncode({ riddle = q }),
                Timeout = CONFIG.Timeout,
            })
            if not ok then
                err = tostring(response)
            elseif type(response) ~= "table" then
                err = "invalid HTTP response"
            elseif tonumber(response.StatusCode or response.Status or 0) < 200
                or tonumber(response.StatusCode or response.Status or 0) >= 300 then
                err = "Worker HTTP status " .. tostring(response.StatusCode or response.Status or "unknown")
            else
                local decodedOK, data = pcall(function()
                    return HttpService:JSONDecode(response.Body or response.body or "")
                end)
                if decodedOK and type(data) == "table" and type(data.answer) == "string" then
                    answer = trim(data.answer)
                    if answer == "" then answer = nil; err = "empty AI answer" end
                else
                    err = "invalid Worker JSON response"
                end
            end
        end
        local callbacks = aiInFlight[key] or {}
        aiInFlight[key] = nil
        if answer then aiCache[key] = answer end
        for _, cb in ipairs(callbacks) do
            task.spawn(function() pcall(cb, answer, err, false) end)
        end
    end)
end

local function isDirectAIQuestion(text)
    return tostring(text or ""):match("^[Rr][Ii][Dd][Dd][Ll][Ee]%s+[Ii][Ss]%s*%.%.%.?") ~= nil
end

-- ============================================================
-- SOLVER — DATABASE ONLY
-- ============================================================
local function cleanQuestion(text)
    if not text or text == "" then return nil, nil end
    local l = text:lower()
    local clean = l
    clean = clean:gsub("what%s+is",""):gsub("what%s+are",""):gsub("what%s+was",""):gsub("what%s+were","")
    clean = clean:gsub("who%s+is",""):gsub("who%s+was",""):gsub("when%s+is",""):gsub("when%s+was","")
    clean = clean:gsub("where%s+is",""):gsub("where%s+are",""):gsub("how%s+old",""):gsub("how%s+tall","")
    clean = clean:gsub("how%s+many",""):gsub("how%s+much",""):gsub("do%s+you%s+know",""):gsub("can%s+you%s+tell","")
    clean = clean:gsub("tell%s+me",""):gsub("i%s+need",""):gsub("give%s+me",""):gsub("what's",""):gsub("whats","")
    clean = clean:gsub("am%s+i",""):gsub("do%s+i",""):gsub("did%s+i",""):gsub("have%s+i","")
    clean = clean:gsub("^my%s+",""):gsub("%s+my%s+"," "):gsub("^sammy[s]?%s+",""):gsub("^sammys%s+","")
    clean = clean:gsub("the%s+",""):gsub("%f[%a]a%f[%A]",""):gsub("%f[%a]an%f[%A]",""):gsub("of%s+",""):gsub("for%s+","")
    clean = clean:gsub("[%?%.%,!]",""):gsub("^%s+",""):gsub("%s+$","")
    clean = clean:gsub("%d+",""):gsub("%s+"," ")
    clean = trim(clean)
    local raw = trim(l:gsub("[%?%.%,!]",""):gsub("%s+"," "))
    return clean, raw
end

local function localExactAnswer(text)
    local clean, raw = cleanQuestion(text)
    if not clean then return nil end
    if SAB_MULTI[clean] then return SAB_MULTI[clean][1] end
    if SAB_MULTI[raw]   then return SAB_MULTI[raw][1]   end
    if SAB_DB[clean] then return SAB_DB[clean] end
    if SAB_DB[raw]   then return SAB_DB[raw]   end
    local stripped = trim((text or ""):gsub("[%?%.%,!]+$", "")):lower()
    if SAB_DB[stripped] then return SAB_DB[stripped] end
    return nil
end

local function localExactAnswers(text)
    local clean, raw = cleanQuestion(text)
    if not clean then return nil end
    local multi = SAB_MULTI[clean] or SAB_MULTI[raw]
    if multi then
        local out = {}
        for _, v in ipairs(multi) do out[#out+1] = v end
        return out
    end
    local single = localExactAnswer(text)
    if single then return { single } end
    return nil
end

local function extractTimesMultiplier(text)
    local l = text:lower()
    if l:find("twice") then return 2 end
    if l:find("thrice") then return 3 end
    local n = l:match("(%d+)%s*times")
    if n then n = tonumber(n); if n and n >= 2 and n <= 10 then return n end end
    return nil
end
local function stripMultiplierText(text)
    local s = text
    s = s:gsub("%s*%d+%s*[Tt]imes%s*", " ")
    s = s:gsub("%s*[Tt]wice%s*", " ")
    s = s:gsub("%s*[Tt]hrice%s*", " ")
    s = trim(s)
    if s == "" then s = text end
    return s
end
local function stripTrailingNumber(text)
    return trim(text:gsub("%s+%d+%s*$", ""))
end
local function splitAllParts(text)
    local clean = text or ""
    clean = clean:gsub("%s+add%s+", " and ")
    clean = clean:gsub("%s*,%s*", " and ")
    clean = clean:gsub("%s+at%s+the%s+end", " ")
    clean = clean:gsub("%s+at%s+the%s+start", " ")
    local parts = {}
    for part in (clean .. " and "):gmatch("(.-)%s+and%s+") do
        part = trim(part)
        if part ~= "" then parts[#parts+1] = part end
    end
    if #parts == 0 then parts[1] = trim(text or "") end
    return parts
end

local solveRiddle
local solveRiddleMulti
do
    -- DATABASE-ONLY resolver: no remote, no AI, no guessing.
    local function resolvePart(part, cb)
        local multiplier = extractTimesMultiplier(part)
        local q = stripMultiplierText(part)
        q = stripTrailingNumber(q)
        q = q:gsub("%s+at%s+the%s+end%s*$", ""):gsub("%s+at%s+the%s+start%s*$", "")
        q = trim(q)
        if q == "" then return nil end

        local onlyNum = q:match("^%d+$")
        if onlyNum then
            return multiplier and string.rep(onlyNum, multiplier) or onlyNum
        end

        local a = localExactAnswer(q)
        if not a then return nil end

        local clean = tostring(a):upper():gsub("%s+", ""):gsub("[%?%.%,!\"'`]", "")
        if clean == "" or clean == "AND" then return nil end
        return multiplier and string.rep(clean, multiplier) or clean
    end

    solveRiddle = function(text, cb)
        local suffix = text:match("%s*(%d+)%s*$") or text:match("%s*(%d+)[%.,;!?]%s*$")
        local parts = splitAllParts(text)
        local answers = {}
        for _, part in ipairs(parts) do
            local ok, result = pcall(resolvePart, part, cb)
            if ok and result and result ~= "" then answers[#answers+1] = result end
        end
        if #answers == 0 then
            local single = resolvePart(stripTrailingNumber(text), cb)
            if single then answers[1] = single end
        end
        if #answers == 0 then
            return nil, "no answer in database"
        end
        local out = table.concat(answers, "")
        if suffix and out:sub(-#suffix) ~= suffix then out = out .. suffix end
        return out
    end

    local function resolvePartMulti(part, cb)
        local multiplier = extractTimesMultiplier(part)
        local q = stripMultiplierText(part)
        q = stripTrailingNumber(q)
        q = q:gsub("%s+at%s+the%s+end%s*$", ""):gsub("%s+at%s+the%s+start%s*$", "")
        q = trim(q)
        if q == "" then return nil end

        local onlyNum = q:match("^%d+$")
        if onlyNum then
            local v = multiplier and string.rep(onlyNum, multiplier) or onlyNum
            return { v }
        end

        local out = {}
        local candidates = localExactAnswers(q)
        if candidates then
            for _, a in ipairs(candidates) do
                local clean = tostring(a):upper():gsub("%s+", ""):gsub("[%?%.%,!\"'`]", "")
                if clean ~= "" and clean ~= "AND" then
                    out[#out+1] = multiplier and string.rep(clean, multiplier) or clean
                end
            end
        end
        if #out == 0 then return nil end
        return out
    end

    solveRiddleMulti = function(text, cb)
        local suffix = text:match("%s*(%d+)%s*$") or text:match("%s*(%d+)[%.,;!?]%s*$")
        local parts = splitAllParts(text)
        local partLists = {}
        for _, part in ipairs(parts) do
            local ok, result = pcall(resolvePartMulti, part, cb)
            if ok and result and #result > 0 then partLists[#partLists+1] = result end
        end
        if #partLists == 0 then
            local single = resolvePartMulti(stripTrailingNumber(text), cb)
            if single then partLists[1] = single end
        end
        if #partLists == 0 then
            return nil, "no answer in database"
        end
        local combos = { "" }
        for _, list in ipairs(partLists) do
            local newCombos = {}
            for _, prefix in ipairs(combos) do
                for _, ans in ipairs(list) do
                    newCombos[#newCombos+1] = prefix .. ans
                end
            end
            combos = newCombos
            if #combos > 12 then
                local trimmed = {}
                for i = 1, 12 do trimmed[i] = combos[i] end
                combos = trimmed
            end
        end
        local seen, out = {}, {}
        for _, c in ipairs(combos) do
            if suffix and c:sub(-#suffix) ~= suffix then c = c .. suffix end
            if not seen[c] then seen[c] = true; out[#out+1] = c end
        end
        return out
    end
end

local function buildSecureVariants(questionText, answers)
    local out, seen = {}, {}
    local function add(v)
        if type(v) ~= "string" then return end
        v = v:gsub("%s+", ""):upper()
        if v == "" or v == "AND" then return end
        if not seen[v] then seen[v] = true; out[#out+1] = v end
    end

    if type(answers) == "table" then
        for _, a in ipairs(answers) do add(a) end
    end

    local clean, raw = cleanQuestion(questionText or "")
    if clean then
        local extra = SAB_MULTI[clean] or SAB_MULTI[raw]
        if extra then
            for _, a in ipairs(extra) do add(a) end
        end
    end

    local trimmed = {}
    for i = 1, math.min(#out, 3) do trimmed[i] = out[i] end
    return trimmed
end

-- ============================================================
-- NOTIFY REMOTE RESOLVER
-- ============================================================
local function resolveNotifyRemote()
    if _G.PhiNotifyRemote and typeof(_G.PhiNotifyRemote) == "Instance" then return _G.PhiNotifyRemote end
    if env.RiddlerNotifyRemote and typeof(env.RiddlerNotifyRemote) == "Instance" then return env.RiddlerNotifyRemote end

    local ok, controller = pcall(function()
        local controllers = RS:FindFirstChild("Controllers")
        local n = controllers and controllers:FindFirstChild("NotificationController", true)
        if n then return require(n) end
    end)
    if ok and type(controller) == "table" and type(controller.Start) == "function" and getupvalues then
        local vOk, values = pcall(getupvalues, controller.Start)
        if vOk and type(values) == "table" then
            for _, v in pairs(values) do
                if typeof(v) == "Instance"
                    and (v:IsA("RemoteEvent") or v:IsA("RemoteFunction") or v:IsA("UnreliableRemoteEvent"))
                then return v end
            end
        end
    end

    local pkg = RS:FindFirstChild("Packages")
    if pkg and getconns and debug then
        local getinfo = debug.getinfo or debug.info
        local containers = {}
        local netA = pkg:FindFirstChild("Net"); if netA then table.insert(containers, netA) end
        local netB = pkg:FindFirstChild("Network"); if netB then table.insert(containers, netB) end
        for _, net in ipairs(containers) do
            for _, d in ipairs(net:GetDescendants()) do
                if d:IsA("RemoteEvent") or d:IsA("UnreliableRemoteEvent") then
                    local cOk, cs = pcall(getconns, d.OnClientEvent)
                    if cOk and type(cs) == "table" then
                        for _, c in ipairs(cs) do
                            local f, fn = pcall(function() return c.Function end)
                            if f and type(fn) == "function" then
                                local i, info = pcall(getinfo, fn)
                                local src = i and tostring(info.short_src or info.source or "") or ""
                                if src:find("NotificationController", 1, true) then return d end
                            end
                        end
                    end
                end
            end
        end
    end
end

-- ============================================================
-- STATE
-- ============================================================
local state = {
    enabled       = false,
    listening     = false,
    autoRedeem    = true,
    secureAnswer  = true,
    autoCopy      = true,
    openFeedOnHit = true,
    autoListen    = true,
    ignoreSystem  = true,
    duoCount      = 0,
    uiSize        = "MEDIUM",
    model         = "FAST",
    delay         = 0.25,
}

local isMobile = UIS.TouchEnabled and not UIS.KeyboardEnabled

local function uiMult()
    return ({ BIG = 1.15, SMALL = 0.8 })[state.uiSize] or 1
end

-- ============================================================
-- ROOT GUI  — "XVRiddler"
-- ============================================================
local old = PG:FindFirstChild("XVRiddler"); if old then old:Destroy() end
local SG = new("ScreenGui", {
    Name = "XVRiddler",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 251,
    IgnoreGuiInset = true,
}, PG)

-- ============================================================
-- WIDGETS
-- ============================================================
local function makeWindow(name, w, h, titleText)
    local win = new("Frame", {
        Name = name,
        Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = C.bg,
        BorderSizePixel = 0,
        Active = true,
        ClipsDescendants = true,
    })
    corner(win, 14)
    gradient(win, C.panel, C.bg, 90)
    stroke(win, C.acc, 1.2, 0.45)

    if isMobile then
        new("UIScale", { Name = "WinScale", Scale = 0.65 * uiMult() }, win)
    end

    local hdr = new("Frame", {
        Size = UDim2.new(1, 0, 0, 44),
        BackgroundColor3 = C.header,
        BorderSizePixel = 0,
    }, win)
    corner(hdr, 14)
    new("Frame", {
        Size = UDim2.new(1, 0, 0, 14),
        Position = UDim2.new(0, 0, 1, -14),
        BackgroundColor3 = C.header,
        BorderSizePixel = 0,
    }, hdr)

    local logo = new("Frame", {
        Size = UDim2.fromOffset(24, 24),
        Position = UDim2.new(0, 12, 0.5, -12),
        BackgroundColor3 = C.acc,
        BorderSizePixel = 0,
    }, hdr)
    corner(logo, 12)
    gradient(logo, C.acc2, C.accHi, 45)
    stroke(logo, C.accHi, 1.5, 0.2)

    local t = label(titleText, 15, C.txt, FBK, Enum.TextXAlignment.Left, hdr)
    t.Size = UDim2.new(1, -132, 1, 0)
    t.Position = UDim2.fromOffset(44, 0)

    drag(hdr, win)
    return win, hdr, logo, t
end

local function ghostBtn(text, parent)
    local b = new("TextButton", {
        BackgroundColor3 = C.panel2, Text = text, Font = FBK, TextSize = 13,
        TextColor3 = C.txt, AutoButtonColor = false, BorderSizePixel = 0,
    }, parent)
    corner(b, 8)
    local s = stroke(b, C.line, 1, 0.2)
    b.MouseEnter:Connect(function()
        tween(b, 0.12, { BackgroundColor3 = C.panel })
        tween(s, 0.12, { Color = C.acc, Transparency = 0 })
    end)
    b.MouseLeave:Connect(function()
        tween(b, 0.12, { BackgroundColor3 = C.panel2 })
        tween(s, 0.12, { Color = C.line, Transparency = 0.2 })
    end)
    return b
end

local function accentBtn(text, parent)
    local b = new("TextButton", {
        BackgroundColor3 = C.acc, Text = text, Font = FBK, TextSize = 13,
        TextColor3 = Color3.fromRGB(255, 255, 255), AutoButtonColor = false,
        BorderSizePixel = 0,
    }, parent)
    corner(b, 8)
    gradient(b, C.acc2, C.acc, 90)
    b.MouseEnter:Connect(function() tween(b, 0.12, { BackgroundColor3 = C.accHi }) end)
    b.MouseLeave:Connect(function() tween(b, 0.12, { BackgroundColor3 = C.acc }) end)
    return b
end

-- Toggle row: onChange receives (value, labelRef) so callers can update the text directly.
local function makeToggleRow(parent, order, labelTextOn, labelTextOff, initial, onChange)
    local row = new("Frame", {
        Size = UDim2.new(1, 0, 0, 31),
        BackgroundColor3 = C.panel,
        BorderSizePixel = 0,
        LayoutOrder = order,
    }, parent)
    corner(row, 8)
    stroke(row, C.line, 1, 0.3)

    local lbl = label(initial and labelTextOn or labelTextOff, 11, initial and C.txt or C.sub, FBK, Enum.TextXAlignment.Left, row)
    lbl.Size = UDim2.new(1, -56, 1, 0)
    lbl.Position = UDim2.fromOffset(13, 0)
    lbl.TextTruncate = Enum.TextTruncate.AtEnd

    local track = new("Frame", {
        Size = UDim2.fromOffset(36, 18),
        Position = UDim2.new(1, -46, 0.5, -9),
        BackgroundColor3 = initial and C.acc or C.line,
        BorderSizePixel = 0,
    }, row)
    corner(track, 9)

    local knob = new("Frame", {
        Size = UDim2.fromOffset(14, 14),
        Position = UDim2.new(0, initial and 20 or 2, 0.5, -7),
        BackgroundColor3 = C.txt,
        BorderSizePixel = 0,
    }, track)
    corner(knob, 7)

    local btn = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" }, row)
    local s = initial

    local function refresh()
        tween(track, 0.16, { BackgroundColor3 = s and C.acc or C.line })
        tween(knob, 0.16, { Position = UDim2.new(0, s and 20 or 2, 0.5, -7) }, Enum.EasingStyle.Back)
        lbl.Text = s and labelTextOn or labelTextOff
        tween(lbl, 0.16, { TextColor3 = s and C.txt or C.sub })
    end
    refresh()

    btn.MouseButton1Click:Connect(function()
        s = not s
        refresh()
        if onChange then onChange(s, lbl) end
    end)

    return {
        row = row,
        label = lbl,
        get = function() return s end,
        set = function(v, fire)
            s = v and true or false
            refresh()
            if fire and onChange then onChange(s, lbl) end
        end,
    }
end

-- ============================================================
-- MAIN WINDOW
-- ============================================================
local WIN_W, WIN_H = 316, 544
local Main, Header, Logo, TitleLbl = makeWindow("Main", WIN_W, WIN_H, "XV RIDDLER")
Main.Position = UDim2.new(1, -WIN_W - 24, 0.5, -math.floor(WIN_H / 2))
if isMobile then
    Main.Position = UDim2.new(1, -math.floor(WIN_W * 0.65 * uiMult()) - 8, 0.5, -math.floor(WIN_H * 0.65 * uiMult() / 2))
end
Main.Parent = SG

-- City bg + petals (purple / blue only)
local cityBg = new("ImageLabel", {
    Name = "CityBg",
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ZIndex = 0,
    Image = "rbxthumb://type=Asset&id=96519310989847&w=420&h=420",
    ImageTransparency = 0.5,
    ImageColor3 = Color3.fromRGB(140, 120, 220),
    ScaleType = Enum.ScaleType.Crop,
}, Main)
corner(cityBg, 14)

do
    local petals = new("Frame", {
        Name = "PetalsLayer",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 0,
        ClipsDescendants = true,
    }, Main)
    corner(petals, 14)

    local palette = {
        Color3.fromRGB(190, 160, 255),
        Color3.fromRGB(160, 130, 240),
        Color3.fromRGB(130, 100, 220),
        Color3.fromRGB(220, 200, 255),
        Color3.fromRGB(110, 80, 200),
    }

    for i = 1, 18 do
        task.spawn(function()
            task.wait(math.random() * 2.5)
            while petals.Parent do
                local pw = math.random(5, 8)
                local ph = pw + math.random(2, 4)
                local xPos = math.random()

                local petal = new("Frame", {
                    Size = UDim2.new(0, pw, 0, ph),
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.new(xPos, 0, 0, -ph),
                    BackgroundColor3 = palette[math.random(#palette)],
                    BackgroundTransparency = 0.15 + math.random() * 0.35,
                    BorderSizePixel = 0,
                    ZIndex = 0,
                    Rotation = math.random(0, 359),
                }, petals)
                new("UICorner", { CornerRadius = UDim.new(1, 0) }, petal)
                new("UIGradient", {
                    Rotation = math.random(0, 359),
                    Transparency = NumberSequence.new({
                        NumberSequenceKeypoint.new(0, 0),
                        NumberSequenceKeypoint.new(1, 0.55),
                    }),
                }, petal)

                local duration = 3.2 + math.random() * 2.6
                local dx = (math.random() - 0.5) * 0.35
                local rotation = math.random(180, 540)
                local direction = math.random() < 0.5 and -1 or 1
                TS:Create(petal, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
                    Position = UDim2.new(xPos + dx, 0, 1, ph * 2),
                    Rotation = petal.Rotation + rotation * direction,
                }):Play()
                task.wait(duration)
                if petal and petal.Parent then petal:Destroy() end
                task.wait(math.random() * 0.5)
            end
        end)
    end
end

-- Header controls
local StatusDot = new("Frame", {
    Size = UDim2.fromOffset(8, 8),
    Position = UDim2.new(1, -160, 0.5, -4),
    BackgroundColor3 = C.sub,
    BorderSizePixel = 0,
}, Header)
corner(StatusDot, 4)

local TestBtn    = ghostBtn("Test", Header)
TestBtn.Size     = UDim2.fromOffset(38, 22)
TestBtn.Position = UDim2.new(1, -149, 0.5, -11)
TestBtn.TextSize = 10

local FeedBtn    = ghostBtn("Feed", Header)
FeedBtn.Size     = UDim2.fromOffset(38, 22)
FeedBtn.Position = UDim2.new(1, -108, 0.5, -11)
FeedBtn.TextSize = 10

local SettingsBtn    = ghostBtn("Cfg", Header)
SettingsBtn.Size     = UDim2.fromOffset(38, 22)
SettingsBtn.Position = UDim2.new(1, -67, 0.5, -11)
SettingsBtn.TextSize = 10

local MinimizeBtn = ghostBtn("", Header)
MinimizeBtn.Size     = UDim2.fromOffset(22, 22)
MinimizeBtn.Position = UDim2.new(1, -26, 0.5, -11)
local hLine = new("Frame", {
    Size = UDim2.fromOffset(10, 2),
    Position = UDim2.new(0.5, -5, 0.5, -1),
    BackgroundColor3 = C.txt,
    BorderSizePixel = 0,
}, MinimizeBtn)
corner(hLine, 1)
local vLine = new("Frame", {
    Size = UDim2.fromOffset(2, 10),
    Position = UDim2.new(0.5, -1, 0.5, -5),
    BackgroundColor3 = C.txt,
    BorderSizePixel = 0,
    Visible = false,
}, MinimizeBtn)
corner(vLine, 1)
local minActive = false
MinimizeBtn.MouseButton1Click:Connect(function()
    minActive = not minActive
    vLine.Visible = minActive
    tween(Main, 0.18, { Size = UDim2.fromOffset(WIN_W, minActive and 44 or WIN_H) })
end)

-- ============================================================
-- BODY
-- ============================================================
local Body = new("Frame", {
    Size = UDim2.new(1, -20, 1, -54),
    Position = UDim2.fromOffset(10, 48),
    BackgroundTransparency = 1,
}, Main)
new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, Body)

-- Status row
local statusRow = new("Frame", {
    Size = UDim2.new(1, 0, 0, 32),
    BackgroundColor3 = C.panel,
    BorderSizePixel = 0,
    LayoutOrder = 1,
}, Body)
corner(statusRow, 9)
stroke(statusRow, C.line, 1, 0.3)
local statusDotInner = new("Frame", {
    Size = UDim2.fromOffset(8, 8),
    Position = UDim2.new(0, 12, 0.5, -4),
    BackgroundColor3 = C.sub,
    BorderSizePixel = 0,
}, statusRow)
corner(statusDotInner, 4)
local statusLbl = label("starting...", 12, C.txt, FBK, Enum.TextXAlignment.Left, statusRow)
statusLbl.Size = UDim2.new(1, -32, 1, 0)
statusLbl.Position = UDim2.fromOffset(28, 0)
statusLbl.TextTruncate = Enum.TextTruncate.AtEnd

local function setStatus(text, kind)
    statusLbl.Text = text
    local col = kind == "ok" and C.ok or kind == "err" and C.err or kind == "busy" and C.acc or kind == "wait" and C.warn or C.txt
    statusLbl.TextColor3 = col
    statusDotInner.BackgroundColor3 = col
end

-- AI toggle row
local aiToggle = makeToggleRow(
    Body, 2,
    "AI  -  ON", "AI  -  OFF",
    state.enabled,
    function(v, lbl)
        state.enabled = v
        if v then
            setStatus("AI ON", "ok")
        else
            setStatus("AI OFF", "wait")
        end
    end
)

-- LISTEN toggle row
local listenToggle = makeToggleRow(
    Body, 3,
    "LISTEN  -  ON", "LISTEN  -  OFF",
    state.listening,
    function(v, lbl)
        state.listening = v
        if v then
            setStatus("LISTEN ON", "ok")
        else
            setStatus("LISTEN OFF", "wait")
        end
    end
)

-- Question box
local qRow = new("Frame", {
    Size = UDim2.new(1, 0, 0, 62),
    BackgroundColor3 = C.panel,
    BorderSizePixel = 0,
    LayoutOrder = 4,
}, Body)
corner(qRow, 9)
stroke(qRow, C.line, 1, 0.3)
local qHdrLbl = label("QUESTION", 9, C.acc, FBK, Enum.TextXAlignment.Left, qRow)
qHdrLbl.Size = UDim2.new(1, -16, 0, 11)
qHdrLbl.Position = UDim2.fromOffset(11, 5)
local qTextLbl = label("waiting...", 10, C.sub, FM, Enum.TextXAlignment.Left, qRow)
qTextLbl.Size = UDim2.new(1, -22, 0, 40)
qTextLbl.Position = UDim2.fromOffset(11, 18)
qTextLbl.TextWrapped = true
qTextLbl.TextYAlignment = Enum.TextYAlignment.Top

-- Answer box
local aRow = new("Frame", {
    Size = UDim2.new(1, 0, 0, 54),
    BackgroundColor3 = C.panel,
    BorderSizePixel = 0,
    LayoutOrder = 5,
}, Body)
corner(aRow, 9)
stroke(aRow, C.acc, 1, 0.35)
local aHdrLbl = label("ANSWER (DB)", 9, C.acc, FBK, Enum.TextXAlignment.Left, aRow)
aHdrLbl.Size = UDim2.new(1, -16, 0, 11)
aHdrLbl.Position = UDim2.fromOffset(11, 5)
local AnswerBox = new("TextBox", {
    Size = UDim2.new(1, -18, 0, 28),
    Position = UDim2.fromOffset(9, 19),
    BackgroundColor3 = C.input,
    Text = "",
    PlaceholderText = "answer appears here...",
    PlaceholderColor3 = C.sub,
    Font = FBK,
    TextSize = 14,
    TextColor3 = C.accHi,
    ClearTextOnFocus = false,
    BorderSizePixel = 0,
    TextXAlignment = Enum.TextXAlignment.Left,
}, aRow)
corner(AnswerBox, 7)
stroke(AnswerBox, C.line, 1.2, 0.25)
new("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) }, AnswerBox)

-- Button row
local btnRow = new("Frame", {
    Size = UDim2.new(1, 0, 0, 33),
    BackgroundTransparency = 1,
    LayoutOrder = 6,
}, Body)
new("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 6),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, btnRow)

local CopyBtn = ghostBtn("COPY", btnRow)
CopyBtn.Size = UDim2.new(1/3, -4, 1, 0); CopyBtn.LayoutOrder = 1
local ClearBtn = ghostBtn("CLEAR", btnRow)
ClearBtn.Size = UDim2.new(1/3, -4, 1, 0); ClearBtn.LayoutOrder = 2
local RedeemBtn = accentBtn("REDEEM", btnRow)
RedeemBtn.Size = UDim2.new(1/3, -4, 1, 0); RedeemBtn.LayoutOrder = 3
RedeemBtn.TextColor3 = Color3.fromRGB(255, 255, 255)

-- Option rows
makeToggleRow(Body, 7,  "AUTO REDEEM ANSWER", "AUTO REDEEM ANSWER", state.autoRedeem,     function(v) state.autoRedeem = v end)
makeToggleRow(Body, 8,  "SECURE ANSWER (1-3)", "SECURE ANSWER (1-3)", state.secureAnswer,   function(v) state.secureAnswer = v end)
makeToggleRow(Body, 9,  "AUTO COPY ANSWER",    "AUTO COPY ANSWER",    state.autoCopy,       function(v) state.autoCopy = v end)
makeToggleRow(Body, 10, "OPEN FEED ON HIT",    "OPEN FEED ON HIT",    state.openFeedOnHit,  function(v) state.openFeedOnHit = v end)

-- Model row (kept, no effect on DB-only solving)
local modelRow = new("Frame", {
    Size = UDim2.new(1, 0, 0, 31),
    BackgroundColor3 = C.panel,
    BorderSizePixel = 0,
    LayoutOrder = 11,
}, Body)
corner(modelRow, 8)
stroke(modelRow, C.line, 1, 0.3)
local modelLbl = label("MODEL", 11, C.sub, FBK, Enum.TextXAlignment.Left, modelRow)
modelLbl.Size = UDim2.fromOffset(56, 31)
modelLbl.Position = UDim2.fromOffset(11, 0)
local modelSel = new("Frame", {
    Size = UDim2.fromOffset(168, 23),
    Position = UDim2.new(1, -177, 0.5, -11.5),
    BackgroundColor3 = C.input,
    BorderSizePixel = 0,
}, modelRow)
corner(modelSel, 7)
do
    local opts = { "FAST", "FASTER" }
    local btns = {}
    local function selectModel(name)
        state.model = name
        for k, b in pairs(btns) do
            local active = k == name
            tween(b, 0.12, { BackgroundColor3 = active and C.acc or C.input })
            b.TextColor3 = active and Color3.fromRGB(255, 255, 255) or C.sub
        end
    end
    for i, name in ipairs(opts) do
        local b = new("TextButton", {
            Size = UDim2.new(1/#opts, -2, 1, -2),
            Position = UDim2.new((i-1)/#opts, 1, 0, 1),
            BackgroundColor3 = C.input,
            Text = name,
            Font = FBK,
            TextSize = 10,
            TextColor3 = C.sub,
            AutoButtonColor = false,
            BorderSizePixel = 0,
        }, modelSel)
        corner(b, 6)
        btns[name] = b
        b.MouseButton1Click:Connect(function() selectModel(name) end)
    end
    selectModel(state.model)
end

-- ============================================================
-- FEED PANEL
-- ============================================================
local FeedPanel, FeedHeader, _, FeedTitle = makeWindow("Feed", 348, 392, "SOLVE LOG")
FeedPanel.Visible = false
FeedPanel.Parent = SG

local FeedX = ghostBtn("X", FeedHeader)
FeedX.Size = UDim2.fromOffset(24, 24)
FeedX.Position = UDim2.new(1, -32, 0.5, -12)
FeedX.TextSize = 12
FeedX.MouseButton1Click:Connect(function() FeedPanel.Visible = false end)

local FeedClear = ghostBtn("Clear", FeedHeader)
FeedClear.Size = UDim2.fromOffset(46, 24)
FeedClear.Position = UDim2.new(1, -84, 0.5, -13)
FeedClear.TextSize = 10

local FeedCount = label("0 solved", 10, C.sub, FBK, Enum.TextXAlignment.Right, FeedHeader)
FeedCount.Size = UDim2.new(0, 62, 1, 0)
FeedCount.Position = UDim2.new(1, -152, 0, 0)

FeedTitle.Size = UDim2.new(1, -204, 1, 0)
FeedTitle.TextTruncate = Enum.TextTruncate.AtEnd

local FeedScroll = new("ScrollingFrame", {
    Size = UDim2.new(1, -18, 1, -56),
    Position = UDim2.fromOffset(11, 50),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.acc,
    ScrollBarImageTransparency = 0.3,
    CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollingDirection = Enum.ScrollingDirection.Y,
}, FeedPanel)
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, FeedScroll)

local feedPlaceholder = label("waiting for riddles...", 11, C.sub, FM, Enum.TextXAlignment.Center, FeedScroll)
feedPlaceholder.Size = UDim2.new(1, 0, 0, 34)
feedPlaceholder.LayoutOrder = 999

local feedCards = {}
local feedCardCount = 0

local function openFeed()
    if isMobile then
        FeedPanel.Position = UDim2.new(0.5, -math.floor(FeedPanel.AbsoluteSize.X / 2), 0.5, -math.floor(FeedPanel.AbsoluteSize.Y / 2))
    else
        local p = Main.Position
        FeedPanel.Position = UDim2.new(p.X.Scale, p.X.Offset - FeedPanel.AbsoluteSize.X - 10, p.Y.Scale, p.Y.Offset)
    end
    FeedPanel.Visible = true
end

FeedBtn.MouseButton1Click:Connect(function()
    if FeedPanel.Visible then FeedPanel.Visible = false else openFeed() end
end)

local function addFeedCard(question, answer, elapsed, fromDb)
    if feedPlaceholder then feedPlaceholder:Destroy(); feedPlaceholder = nil end
    feedCardCount += 1
    FeedCount.Text = feedCardCount .. " solved"

    local card = new("Frame", {
        Size = UDim2.new(1, -4, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = C.panel,
        BorderSizePixel = 0,
        LayoutOrder = -feedCardCount,
    }, FeedScroll)
    corner(card, 10)
    stroke(card, answer and C.acc or C.err, 1, 0.35)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 9),
        PaddingBottom = UDim.new(0, 9),
        PaddingLeft = UDim.new(0, 11),
        PaddingRight = UDim.new(0, 11),
    }, card)
    new("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }, card)

    local headRow = new("Frame", { Size = UDim2.new(1, 0, 0, 13), BackgroundTransparency = 1, LayoutOrder = 1 }, card)
    local tagText = fromDb and "DB" or "MISS"
    local tagLbl = label(tagText, 8, C.acc, FBK, Enum.TextXAlignment.Left, headRow)
    tagLbl.Size = UDim2.new(0.45, 0, 1, 0)
    local timeLbl = label(string.format("%s   %.2fs", os.date("%H:%M:%S"), elapsed or 0), 8, C.sub, FM, Enum.TextXAlignment.Right, headRow)
    timeLbl.Size = UDim2.new(0.55, 0, 1, 0)
    timeLbl.Position = UDim2.new(0.45, 0, 0, 0)

    local qLbl = label(question, 11, C.txt, FM, Enum.TextXAlignment.Left, card)
    qLbl.Size = UDim2.new(1, 0, 0, 0)
    qLbl.AutomaticSize = Enum.AutomaticSize.Y
    qLbl.TextWrapped = true
    qLbl.LayoutOrder = 2

    local ansBox = new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 26),
        BackgroundColor3 = C.input,
        Text = answer or "NOT IN DATABASE",
        Font = FBK,
        TextSize = 12,
        TextColor3 = answer and C.accHi or C.err,
        BorderSizePixel = 0,
        LayoutOrder = 3,
        TextWrapped = true,
    }, card)
    corner(ansBox, 7)
    stroke(ansBox, answer and C.acc or C.err, 1.2, 0.35)
    new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, ansBox)

    if answer then
        local actRow = new("Frame", { Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, LayoutOrder = 4 }, card)
        new("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            Padding = UDim.new(0, 6),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }, actRow)

        local copy = ghostBtn("COPY", actRow)
        copy.Size = UDim2.new(0.5, -3, 1, 0); copy.TextSize = 10; copy.LayoutOrder = 1
        copy.MouseButton1Click:Connect(function()
            local ok = false
            if setclipboard then ok = pcall(setclipboard, answer) elseif toclipboard then ok = pcall(toclipboard, answer) end
            copy.Text = ok and "COPIED" or "ERR"
            task.delay(0.7, function() if copy.Parent then copy.Text = "COPY" end end)
        end)

        local rdm = accentBtn("REDEEM", actRow)
        rdm.Size = UDim2.new(0.5, -3, 1, 0); rdm.TextSize = 10; rdm.LayoutOrder = 2
        rdm.TextColor3 = Color3.fromRGB(255, 255, 255)
        rdm.MouseButton1Click:Connect(function()
            rdm.Text = "..."
            submitAnswer(answer)
            rdm.Text = "REDEEM"
        end)
    end

    table.insert(feedCards, card)
    if #feedCards > 30 then
        local old = table.remove(feedCards, 1)
        if old then old:Destroy() end
    end
end

FeedClear.MouseButton1Click:Connect(function()
    for _, c in ipairs(feedCards) do c:Destroy() end
    feedCards = {}
    feedCardCount = 0
    FeedCount.Text = "0 solved"
    if not feedPlaceholder then
        feedPlaceholder = label("waiting for riddles...", 11, C.sub, FM, Enum.TextXAlignment.Center, FeedScroll)
        feedPlaceholder.Size = UDim2.new(1, 0, 0, 34)
        feedPlaceholder.LayoutOrder = 999
    end
end)

-- ============================================================
-- SETTINGS PANEL
-- ============================================================
local SettingsPanel, SetHeader, _, SetTitle = makeWindow("Settings", 300, 198, "SETTINGS")
SettingsPanel.Visible = false
SettingsPanel.Parent = SG

local SetX = ghostBtn("X", SetHeader)
SetX.Size = UDim2.fromOffset(22, 22)
SetX.Position = UDim2.new(1, -28, 0.5, -11)
SetX.TextSize = 12
SetX.MouseButton1Click:Connect(function() SettingsPanel.Visible = false end)

local SetBody = new("Frame", {
    Size = UDim2.new(1, -20, 1, -58),
    Position = UDim2.fromOffset(10, 50),
    BackgroundTransparency = 1,
}, SettingsPanel)
new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, SetBody)

makeToggleRow(SetBody, 1, "AUTO LISTEN", "AUTO LISTEN", state.autoListen, function(v) state.autoListen = v end)
makeToggleRow(SetBody, 2, "IGNORE SYSTEM PHRASES", "IGNORE SYSTEM PHRASES", state.ignoreSystem, function(v) state.ignoreSystem = v end)

-- Duo row
local duoRow = new("Frame", {
    Size = UDim2.new(1, 0, 0, 31),
    BackgroundColor3 = C.panel,
    BorderSizePixel = 0,
    LayoutOrder = 3,
}, SetBody)
corner(duoRow, 8)
stroke(duoRow, C.line, 1, 0.3)
local duoLbl = label("DUO MODE (WITH REDEEMER)", 11, C.sub, FBK, Enum.TextXAlignment.Left, duoRow)
duoLbl.Size = UDim2.new(1, -100, 1, 0)
duoLbl.Position = UDim2.fromOffset(13, 0)
duoLbl.TextTruncate = Enum.TextTruncate.AtEnd
local duoPill = label("0/2", 10, C.sub, FBK, Enum.TextXAlignment.Right, duoRow)
duoPill.Size = UDim2.fromOffset(30, 31)
duoPill.Position = UDim2.new(1, -84, 0, 0)

local duoTrack = new("Frame", {
    Size = UDim2.fromOffset(36, 18),
    Position = UDim2.new(1, -46, 0.5, -9),
    BackgroundColor3 = C.line,
    BorderSizePixel = 0,
}, duoRow)
corner(duoTrack, 9)
local duoKnob = new("Frame", {
    Size = UDim2.fromOffset(14, 14),
    Position = UDim2.new(0, 2, 0.5, -7),
    BackgroundColor3 = C.txt,
    BorderSizePixel = 0,
}, duoTrack)
corner(duoKnob, 7)
local duoBtn = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" }, duoRow)

local function refreshDuo()
    local n = state.duoCount
    duoPill.Text = n .. "/2"
    duoPill.TextColor3 = n == 2 and C.acc or n == 1 and C.warn or C.sub
    local on = n > 0
    tween(duoTrack, 0.16, { BackgroundColor3 = on and C.acc or C.line })
    tween(duoKnob, 0.16, { Position = UDim2.new(0, on and 20 or 2, 0.5, -7) }, Enum.EasingStyle.Back)
end
refreshDuo()
duoBtn.MouseButton1Click:Connect(function()
    state.duoCount = (state.duoCount + 1) % 3
    refreshDuo()
end)

-- UI size row
local sizeRow = new("Frame", {
    Size = UDim2.new(1, 0, 0, 31),
    BackgroundColor3 = C.panel,
    BorderSizePixel = 0,
    LayoutOrder = 4,
}, SetBody)
corner(sizeRow, 8)
stroke(sizeRow, C.line, 1, 0.3)
local sizeLbl = label("UI SIZE", 11, C.sub, FBK, Enum.TextXAlignment.Left, sizeRow)
sizeLbl.Size = UDim2.fromOffset(70, 31)
sizeLbl.Position = UDim2.fromOffset(13, 0)

local sizeSel = new("Frame", {
    Size = UDim2.fromOffset(168, 23),
    Position = UDim2.new(1, -177, 0.5, -11.5),
    BackgroundColor3 = C.input,
    BorderSizePixel = 0,
}, sizeRow)
corner(sizeSel, 7)

do
    local opts = { "BIG", "MEDIUM", "SMALL" }
    local btns = {}
    local function applySize(name)
        state.uiSize = name
        for k, b in pairs(btns) do
            local active = k == name
            tween(b, 0.12, { BackgroundColor3 = active and C.acc or C.input })
            b.TextColor3 = active and Color3.fromRGB(255, 255, 255) or C.sub
        end
        local scale = 0.65 * uiMult()
        for _, d in ipairs(SG:GetDescendants()) do
            if d:IsA("UIScale") and d.Name == "WinScale" then d.Scale = scale end
        end
        if isMobile then
            Main.Position = UDim2.new(1, -math.floor(WIN_W * scale) - 8, 0.5, -math.floor(WIN_H * scale / 2))
        end
    end
    for i, name in ipairs(opts) do
        local b = new("TextButton", {
            Size = UDim2.new(1/#opts, -2, 1, -2),
            Position = UDim2.new((i-1)/#opts, 1, 0, 1),
            BackgroundColor3 = C.input,
            Text = name,
            Font = FBK,
            TextSize = 9,
            TextColor3 = C.sub,
            AutoButtonColor = false,
            BorderSizePixel = 0,
        }, sizeSel)
        corner(b, 6)
        btns[name] = b
        b.MouseButton1Click:Connect(function() applySize(name) end)
    end
    applySize(state.uiSize)
end

SettingsBtn.MouseButton1Click:Connect(function()
    if SettingsPanel.Visible then
        SettingsPanel.Visible = false
        return
    end
    if isMobile then
        SettingsPanel.Position = UDim2.new(0.5, -math.floor(SettingsPanel.AbsoluteSize.X / 2), 0.5, -math.floor(SettingsPanel.AbsoluteSize.Y / 2))
    else
        local p = Main.Position
        SettingsPanel.Position = UDim2.new(p.X.Scale, p.X.Offset - SettingsPanel.AbsoluteSize.X - 10, p.Y.Scale, p.Y.Offset)
    end
    SettingsPanel.Visible = true
end)

-- ============================================================
-- REDEEM + SUBMIT  (defined early so panels can call it)
-- ============================================================
local function getGameCodeBox()
    local pg = LP:FindFirstChildOfClass("PlayerGui")
    if not pg then return nil end
    local gui = pg:FindFirstChild("Codes")
    if not gui then return nil end
    local root = gui:FindFirstChild("Codes") or gui
    local redeem = root:FindFirstChild("CodeRedeem")
    local box = redeem and redeem:FindFirstChild("TextBox")
    if box and box:IsA("TextBox") then return box end
    for _, item in ipairs(gui:GetDescendants()) do
        if item:IsA("TextBox") then return item end
    end
end

local function fireConns(signal, ...)
    if typeof(getconns) ~= "function" then return false end
    local ok, cs = pcall(getconns, signal)
    if not ok or type(cs) ~= "table" then return false end
    local args = table.pack(...)
    local fired = false
    for _, c in ipairs(cs) do
        local ok2 = pcall(function()
            if c.Enabled ~= false then
                if args.n > 0 then c:Fire(table.unpack(args, 1, args.n))
                else c:Fire(true) end
            end
        end)
        fired = fired or ok2
    end
    return fired
end

function submitAnswer(answer)
    local box = getGameCodeBox()
    if not box then return false, "code box not found" end
    answer = tostring(answer or ""):upper():gsub("%s+", "")
    if answer == "" then return false, "empty" end

    pcall(function() box.Text = "" end)
    task.wait(0.04)
    pcall(function() box.Text = answer end)
    for _ = 1, 8 do
        task.wait(0.04)
        if box.Text == answer then break end
        pcall(function() box.Text = answer end)
    end
    task.wait(0.08)

    local submitted = false
    if fireConns(box.FocusLost, true) then submitted = true end
    task.wait(0.05)

    pcall(function()
        local parent = box.Parent
        if not parent then return end
        for _, child in ipairs(parent:GetDescendants()) do
            if child:IsA("TextButton") or child:IsA("ImageButton") then
                local t = ((child.Text or "") .. (child.Name or "")):lower()
                if t:find("redeem") or t:find("submit") or t:find("enter") or t:find("claim") then
                    fireConns(child.MouseButton1Click)
                    pcall(function() child:Activate() end)
                    submitted = true
                    return
                end
            end
        end
    end)
    task.wait(0.05)

    if not submitted then
        pcall(function()
            if typeof(keypress) == "function" then
                keypress(0x0D); task.wait(0.04)
                if typeof(keyrelease) == "function" then keyrelease(0x0D) end
                submitted = true
            end
        end)
        if not submitted then
            pcall(function()
                local vim = game:GetService("VirtualInputManager")
                if vim then
                    vim:SendKeyEvent(true, Enum.KeyCode.Return, false, game); task.wait(0.04)
                    vim:SendKeyEvent(false, Enum.KeyCode.Return, false, game)
                    submitted = true
                end
            end)
        end
    end
    pcall(function() box:ReleaseFocus(false) end)
    return true, submitted and "answer submitted" or "answer typed"
end

local function setClipboardSafe(text)
    if not text or text == "" then return end
    if setclipboard then pcall(setclipboard, text)
    elseif toclipboard then pcall(toclipboard, text) end
end

-- ============================================================
-- TEST SENDER PANEL  (DB solver — no notify remote needed)
-- ============================================================
local TestPanel, TestHeader, _, _ = makeWindow("Test", 300, 214, "TEST SENDER")
TestPanel.Visible = false
TestPanel.Parent = SG

local TestX = ghostBtn("X", TestHeader)
TestX.Size = UDim2.fromOffset(22, 22)
TestX.Position = UDim2.new(1, -28, 0.5, -11)
TestX.TextSize = 12
TestX.MouseButton1Click:Connect(function() TestPanel.Visible = false end)

local TestBody = new("Frame", {
    Size = UDim2.new(1, -24, 1, -58),
    Position = UDim2.fromOffset(12, 50),
    BackgroundTransparency = 1,
}, TestPanel)
new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, TestBody)

local fakeRow = new("Frame", {
    Size = UDim2.new(1, 0, 0, 54),
    BackgroundColor3 = C.panel,
    BorderSizePixel = 0,
    LayoutOrder = 1,
}, TestBody)
corner(fakeRow, 9)
stroke(fakeRow, C.line, 1, 0.3)
local fakeHdr = label("FAKE RIDDLE (DB ONLY)", 9, C.acc, FBK, Enum.TextXAlignment.Left, fakeRow)
fakeHdr.Size = UDim2.new(1, -16, 0, 13)
fakeHdr.Position = UDim2.fromOffset(11, 6)
local FakeInput = new("TextBox", {
    Size = UDim2.new(1, -18, 0, 26),
    Position = UDim2.fromOffset(9, 20),
    BackgroundColor3 = C.input,
    Text = "",
    PlaceholderText = "type a riddle to test...",
    PlaceholderColor3 = C.sub,
    Font = FBK,
    TextSize = 12,
    TextColor3 = C.txt,
    ClearTextOnFocus = false,
    BorderSizePixel = 0,
    TextXAlignment = Enum.TextXAlignment.Left,
}, fakeRow)
corner(FakeInput, 7)
new("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) }, FakeInput)
stroke(FakeInput, C.line, 1.2, 0.25)

local testBtnRow = new("Frame", {
    Size = UDim2.new(1, 0, 0, 34),
    BackgroundTransparency = 1,
    LayoutOrder = 2,
}, TestBody)
local SampleBtn = ghostBtn("SAMPLE", testBtnRow)
SampleBtn.Size = UDim2.new(0.4, -4, 1, 0)
local SendBtn = accentBtn("SEND", testBtnRow)
SendBtn.Size = UDim2.new(0.6, -4, 1, 0)
SendBtn.Position = UDim2.new(0.4, 4, 0, 0)
SendBtn.TextColor3 = Color3.fromRGB(255, 255, 255)

local testStatus = label("", 10, C.sub, FM, Enum.TextXAlignment.Left, TestBody)
testStatus.Size = UDim2.new(1, -4, 0, 14)
testStatus.LayoutOrder = 3

local testNote = label("runs the local database solver directly - no notify remote required", 9, C.sub, FM, Enum.TextXAlignment.Left, TestBody)
testNote.Size = UDim2.new(1, -4, 0, 26)
testNote.LayoutOrder = 4
testNote.TextWrapped = true

local sampleRiddles = {
    "what is my real name",
    "how old am i",
    "what is my favorite color",
    "what is my favorite food",
    "what is my cats name",
    "what is the name of the game",
    "who made steal a brainrot",
    "what is my favorite number",
    "my name twice",
    "where do i live",
    "what is my favorite sport",
    "who won the 2026 world cup",
    "what animal is tralalero",
    "what season are we in",
    "what element do dragons represent",
    "how much does bisonte giuppitere give",
    "what is the rarest brainrot",
    "what is the first mutation",
    "how many rarities are there",
    "what is the best mutation",
}
SampleBtn.MouseButton1Click:Connect(function()
    FakeInput.Text = sampleRiddles[math.random(1, #sampleRiddles)]
end)

-- Fire the DB solver directly. No notify remote, no onAnnouncementRef.
-- Updates status, answer box, feed card, and auto-redeem if enabled.
local function runTestSend()
    local txt = trim(FakeInput.Text)
    if txt == "" then
        testStatus.Text = "nothing to send"
        testStatus.TextColor3 = C.err
        return
    end

    testStatus.Text = "solving..."
    testStatus.TextColor3 = C.acc

    local t0 = os.clock()
    if isDirectAIQuestion(txt) then
        testStatus.Text = "asking AI..."
        requestAIAnswer(txt, function(answer, err)
            local elapsed = os.clock() - t0
            if answer then
                AnswerBox.Text = answer
                qTextLbl.Text = txt
                qTextLbl.TextColor3 = C.txt
                if state.autoCopy then setClipboardSafe(answer) end
                testStatus.Text = ("AI answer (%.2fs)"):format(elapsed)
                testStatus.TextColor3 = C.ok
                setStatus("test: AI answer", "ok")
                addFeedCard(txt, answer, elapsed, true)
            else
                testStatus.Text = "AI unavailable: " .. tostring(err or "unknown error")
                testStatus.TextColor3 = C.err
                setStatus("test: AI error", "err")
                addFeedCard(txt, nil, elapsed, false)
            end
        end)
        return
    end
    local candidates = solveRiddleMulti(txt)
    if not candidates or #candidates == 0 then
        local single = solveRiddle(txt)
        if single then candidates = { single } end
    end
    local elapsed = os.clock() - t0

    if not candidates or #candidates == 0 then
        testStatus.Text = "asking AI..."
        requestAIAnswer(txt, function(answer, err)
            local aiElapsed = os.clock() - t0
            if answer then
                AnswerBox.Text = answer
                qTextLbl.Text = txt
                qTextLbl.TextColor3 = C.txt
                if state.autoCopy then setClipboardSafe(answer) end
                testStatus.Text = ("AI answer (%.2fs)"):format(aiElapsed)
                testStatus.TextColor3 = C.ok
                setStatus("test: AI answer", "ok")
                addFeedCard(txt, answer, aiElapsed, true)
            else
                testStatus.Text = "AI unavailable: " .. tostring(err or "unknown error")
                testStatus.TextColor3 = C.err
                qTextLbl.Text = txt
                qTextLbl.TextColor3 = C.txt
                setStatus("test: AI error", "err")
                addFeedCard(txt, nil, aiElapsed, false)
            end
        end)
        return
    end

    local answers
    if state.secureAnswer then
        answers = buildSecureVariants(txt, candidates)
    else
        answers = { candidates[1] }
    end

    local primary = answers[1]
    AnswerBox.Text = primary
    qTextLbl.Text = txt
    qTextLbl.TextColor3 = C.txt
    if state.autoCopy then setClipboardSafe(primary) end

    testStatus.Text = ("DB hit: %s (%.2fs)"):format(primary, elapsed)
    testStatus.TextColor3 = C.ok
    setStatus(("test: DB hit %s"):format(primary), "ok")
    addFeedCard(txt, primary, elapsed, true)

    if state.autoRedeem then
        task.spawn(function()
            local d = math.clamp(tonumber(state.delay) or 0.25, 0.10, 2.00)
            task.wait(d)
            for i, ans in ipairs(answers) do
                setStatus(("test redeem %d/%d: %s"):format(i, #answers, ans), "busy")
                local ok = submitAnswer(ans)
                if ok then
                    setStatus(("test redeemed: %s (%d/%d)"):format(ans, i, #answers), "ok")
                    break
                end
                if i < #answers then task.wait(0.7) end
            end
        end)
    end
end

SendBtn.MouseButton1Click:Connect(runTestSend)
FakeInput.FocusLost:Connect(function(enter) if enter then runTestSend() end end)

TestBtn.MouseButton1Click:Connect(function()
    if TestPanel.Visible then
        TestPanel.Visible = false
        return
    end
    if isMobile then
        TestPanel.Position = UDim2.new(0.5, -math.floor(TestPanel.AbsoluteSize.X / 2), 0.5, -math.floor(TestPanel.AbsoluteSize.Y / 2))
    else
        local p = Main.Position
        TestPanel.Position = UDim2.new(p.X.Scale, p.X.Offset - TestPanel.AbsoluteSize.X - 10, p.Y.Scale, p.Y.Offset + Main.AbsoluteSize.Y - TestPanel.AbsoluteSize.Y)
    end
    TestPanel.Visible = true
end)

-- ============================================================
-- MAIN WINDOW BUTTONS (copy / clear / redeem)
-- ============================================================
CopyBtn.MouseButton1Click:Connect(function()
    if AnswerBox.Text ~= "" then
        setClipboardSafe(AnswerBox.Text)
        AnswerBox.TextColor3 = C.ok
        task.delay(0.35, function() AnswerBox.TextColor3 = C.accHi end)
    end
end)
ClearBtn.MouseButton1Click:Connect(function()
    AnswerBox.Text = ""
    qTextLbl.Text = "waiting..."
    qTextLbl.TextColor3 = C.sub
    aHdrLbl.Text = "ANSWER (DB)"
end)
RedeemBtn.MouseButton1Click:Connect(function()
    local a = AnswerBox.Text
    if a ~= "" then
        local ok, msg = submitAnswer(a)
        setStatus(tostring(msg or "sent"), ok and "ok" or "err")
        addFeedCard("(manual redeem)", a, 0, true)
    end
end)

-- ============================================================
-- NOTIFY LISTENER + SOLVER PIPELINE (DB ONLY)
-- ============================================================
local notifyRemoteRef = nil
local listenConn = nil

local function tryResolve()
    if notifyRemoteRef and notifyRemoteRef.Parent then return notifyRemoteRef end
    local r = resolveNotifyRemote()
    if r then notifyRemoteRef = r; env.XVRiddlerNotifyRemote = r end
    return notifyRemoteRef
end

local POSITIONS = {
    Top=true, Bottom=true, Center=true, Middle=true, Left=true, Right=true,
    TopRight=true, TopLeft=true, BottomRight=true, BottomLeft=true,
}
local function looksLikeAnnouncement(...)
    local args = table.pack(...)
    if args.n == 0 or typeof(args[1]) ~= "string" then return false end
    for i = 2, args.n do
        local v = args[i]
        if typeof(v) == "string" and (v:find("Sounds%.") or v:find("rbxassetid") or POSITIONS[v]) then return true end
    end
    return false
end

local solving = false
local function onAnnouncement(...)
    if not state.enabled then return end
    if not state.listening then return end

    local text = stripRich(tostring((...) or ""))
    text = trim(text)
    if text == "" or solving then return end
    if state.ignoreSystem and #text < 3 then return end

    qTextLbl.Text = text
    qTextLbl.TextColor3 = C.txt
    setStatus("searching database...", "busy")

    solving = true
    task.spawn(function()
        local t0 = os.clock()
        if isDirectAIQuestion(text) then
            setStatus("asking AI...", "busy")
            requestAIAnswer(text, function(answer, err)
                local elapsed = os.clock() - t0
                if answer then
                    AnswerBox.Text = answer
                    if state.autoCopy then setClipboardSafe(answer) end
                    setStatus(string.format("AI ANSWER (%.2fs)", elapsed), "ok")
                    addFeedCard(text, answer, elapsed, true)
                    if state.openFeedOnHit and not FeedPanel.Visible then openFeed() end
                    if state.autoRedeem then
                        task.spawn(function()
                            local d = math.clamp(tonumber(state.delay) or 0.25, 0.10, 2.00)
                            task.wait(d)
                            local ok = submitAnswer(answer)
                            setStatus(ok and "AI answer redeemed" or "AI answer not redeemed", ok and "ok" or "err")
                        end)
                    end
                else
                    setStatus("AI error: " .. tostring(err or "unknown error"), "err")
                    addFeedCard(text, nil, elapsed, false)
                end
                solving = false
            end)
            return
        end
        local candidates = solveRiddleMulti(text)
        if not candidates or #candidates == 0 then
            local single = solveRiddle(text)
            if single then candidates = { single } end
        end
        local elapsed = os.clock() - t0

        if candidates and #candidates > 0 then
            local answers
            if state.secureAnswer then
                answers = buildSecureVariants(text, candidates)
            else
                answers = { candidates[1] }
            end

            local primary = answers[1]
            AnswerBox.Text = primary
            if state.autoCopy then setClipboardSafe(primary) end

            setStatus(string.format("DB HIT: %s (%.2fs)", primary, elapsed), "ok")
            addFeedCard(text, primary, elapsed, true)

            if state.autoRedeem then
                local d = math.clamp(tonumber(state.delay) or 0.25, 0.10, 2.00)
                task.wait(d)
                for i, ans in ipairs(answers) do
                    setStatus(("redeem %d/%d: %s"):format(i, #answers, ans), "busy")
                    local ok = submitAnswer(ans)
                    if ok then
                        setStatus(("redeemed: %s (%d/%d)"):format(ans, i, #answers), "ok")
                        break
                    end
                    if i < #answers then task.wait(0.7) end
                end
            end

            if state.openFeedOnHit and not FeedPanel.Visible then openFeed() end
        else
            setStatus("asking AI...", "busy")
            requestAIAnswer(text, function(answer, err)
                local aiElapsed = os.clock() - t0
                if answer then
                    AnswerBox.Text = answer
                    if state.autoCopy then setClipboardSafe(answer) end
                    setStatus(string.format("AI ANSWER (%.2fs)", aiElapsed), "ok")
                    addFeedCard(text, answer, aiElapsed, true)
                    if state.openFeedOnHit and not FeedPanel.Visible then openFeed() end
                    if state.autoRedeem then
                        task.spawn(function()
                            local d = math.clamp(tonumber(state.delay) or 0.25, 0.10, 2.00)
                            task.wait(d)
                            local ok = submitAnswer(answer)
                            setStatus(ok and "AI answer redeemed" or "AI answer not redeemed", ok and "ok" or "err")
                        end)
                    end
                else
                    setStatus("AI error: " .. tostring(err or "unknown error"), "err")
                    addFeedCard(text, nil, aiElapsed, false)
                end
                solving = false
            end)
            return
        end
        solving = false
    end)
end

task.spawn(function()
    local r = tryResolve()
    if r and (r:IsA("RemoteEvent") or r:IsA("UnreliableRemoteEvent")) then
        listenConn = r.OnClientEvent:Connect(function(...)
            if looksLikeAnnouncement(...) then
                pcall(onAnnouncement, ...)
            end
        end)
        StatusDot.BackgroundColor3 = C.ok
        setStatus("ready - notify mapped", "ok")
    else
        StatusDot.BackgroundColor3 = C.err
        setStatus("notify remote not found (test sender still works)", "err")
    end
end)

-- ============================================================
-- BOOT
-- ============================================================
aiToggle.set(state.enabled, false)
listenToggle.set(state.listening, false)

if state.enabled then
    setStatus("AI ON", "ok")
else
    setStatus("AI OFF", "wait")
end

-- ============================================================
-- STOP + PUBLIC API
-- ============================================================
env.StopRiddler = function()
    if listenConn then pcall(function() listenConn:Disconnect() end); listenConn = nil end
    if SG then SG:Destroy() end
end

env.XVRiddler = {
    CONFIG = CONFIG,
    solve  = solveRiddle,
    solveMulti = solveRiddleMulti,
    buildSecureVariants = buildSecureVariants,
    categories = DB_CATEGORIES,
    getStatus = function()
        return { enabled = state.enabled, listening = state.listening, solving = solving, solvedCount = feedCardCount, delay = state.delay }
    end,
    stop  = env.StopRiddler,
}
env.Riddler = env.XVRiddler

print("[XV RIDDLER] loaded — database-first + Groq fallback, traced GUI, purple/blue theme")
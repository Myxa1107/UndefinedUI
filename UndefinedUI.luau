--[[
    UndefinedUI v2
    ------------------------------------------------------------------
    Новое в этой версии:
      • Вкладки сверху (горизонтальная панель, авто-скролл при переполнении)
      • Авто-высота окна: подстраивается под контент активной вкладки
      • Лимит высоты = 50% экрана, дальше — скролл внутри вкладки
      • Плавные твеены при смене вкладки / открытии настроек / добавлении элементов
      • Всё лежит в gethui(), окно нельзя вытащить за края экрана
      • Уведомления со звуком и стакингом
      • Синтаксис совместим: Toggle:CreateSettings() работает

    API:
        local UndefinedUI = loadstring(game:HttpGet("URL"))()
        local Window = UndefinedUI:CreateWindow({ Title = "...", Width = 420 })
        local Tab    = Window:CreateTab("Main")

        local t = Tab:AddToggle("Id", { Text = "...", Default = false, Callback = fn })
        Tab:AddButton("Id", { Text = "...", Callback = fn })
        Tab:AddSlider("Id", { Text = "...", Min = 0, Max = 10, Decimals = 1, Callback = fn })
        Tab:AddKeybind("Id", { Text = "...", Default = Enum.KeyCode.F, Mode = "Toggle"|"Hold", Callback = fn })

        -- Вложенные настройки у тогла:
        t:CreateSettings():AddSlider("Lvl", { Text = "Уровень", Min = 1, Max = 100 })
]]

local UndefinedUI = {}
UndefinedUI.__index = UndefinedUI

-- ─── Сервисы ─────────────────────────────────────────────────────────
local Players          = game:GetService("Players")
local TweenService     = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local SoundService     = game:GetService("SoundService")
local RunService       = game:GetService("RunService")
local LP               = Players.LocalPlayer

-- ─── Контейнер (gethui / CoreGui / PlayerGui) ────────────────────────
local function getContainer()
    local ok, hui = pcall(function() return gethui and gethui() end)
    if ok and hui then return hui end
    local ok2, cg = pcall(function() return game:GetService("CoreGui") end)
    if ok2 and cg then return cg end
    return LP:WaitForChild("PlayerGui")
end
local CONTAINER = getContainer()

-- ─── Константы ───────────────────────────────────────────────────────
local TITLE_H  = 34   -- высота заголовка
local TABBAR_H = 38   -- высота панели вкладок
local MAX_H_RATIO = 0.5  -- окно не выше 50% экрана

local EASE_OUT  = TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local EASE_IN   = TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
local EASE_BOTH = TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

local Colors = {
    WindowBg     = Color3.fromRGB(18, 18, 24),
    TitleBar     = Color3.fromRGB(24, 24, 32),
    TabBar       = Color3.fromRGB(16, 16, 22),
    Content      = Color3.fromRGB(22, 22, 30),
    Element      = Color3.fromRGB(26, 26, 34),
    ElementHover = Color3.fromRGB(34, 34, 44),
    Accent       = Color3.fromRGB(255, 255, 255),
    Text         = Color3.fromRGB(225, 225, 240),
    Subtext      = Color3.fromRGB(150, 150, 170),
    Stroke       = Color3.fromRGB(60, 60, 80),
    ToggleOff    = Color3.fromRGB(50, 50, 65),
    ToggleOn     = Color3.fromRGB(255, 255, 255),
    KnobOff      = Color3.fromRGB(160, 160, 175),
    KnobOn       = Color3.fromRGB(210, 210, 218),
    CloseBg      = Color3.fromRGB(60, 30, 35),
    CloseText    = Color3.fromRGB(255, 160, 160),
    MinBg        = Color3.fromRGB(40, 40, 55),
    SettingsBg   = Color3.fromRGB(16, 16, 22),
    BarBg        = Color3.fromRGB(40, 40, 52),
    TabBtnOff    = Color3.fromRGB(24, 24, 32),
}

--------------------------------------------------------------------
-- 🔔 Уведомления (создаются лениво, один раз)
--------------------------------------------------------------------
local Notifications
local function ensureNotifications()
    if Notifications then return Notifications end

    local Gui = Instance.new("ScreenGui")
    Gui.Name = "UndefinedUI_Notifs"
    Gui.ResetOnSpawn = false
    Gui.IgnoreGuiInset = true
    Gui.DisplayOrder = 999
    Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    Gui.Parent = CONTAINER

    local Stack = Instance.new("Frame")
    Stack.AnchorPoint = Vector2.new(0.5, 0)
    Stack.Position = UDim2.new(0.5, 0, 0.68, 0)
    Stack.Size = UDim2.new(0, 380, 0, 0)
    Stack.AutomaticSize = Enum.AutomaticSize.Y
    Stack.BackgroundTransparency = 1
    Stack.Parent = Gui

    local Layout = Instance.new("UIListLayout")
    Layout.Padding = UDim.new(0, 6)
    Layout.SortOrder = Enum.SortOrder.LayoutOrder
    Layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    Layout.Parent = Stack

    local Sound = Instance.new("Sound")
    Sound.SoundId = "rbxassetid://17208361335"
    Sound.Volume = 0.5
    Sound.Parent = SoundService

    local order = 0

    local function playSound()
        if not Sound or not Sound.Parent then return end
        local c = Sound:Clone()
        c.Parent = SoundService
        c:Play()
        c.Ended:Once(function() c:Destroy() end)
    end

    local function Notify(title, text, accent, duration)
        if not Gui or not Gui.Parent then return end
        accent = accent or Colors.Accent
        duration = duration or 4
        playSound()
        order += 1

        local card = Instance.new("Frame")
        card.LayoutOrder = order
        card.Size = UDim2.new(1, 0, 0, 0)
        card.AutomaticSize = Enum.AutomaticSize.Y
        card.BackgroundColor3 = Colors.WindowBg
        card.BackgroundTransparency = 1
        card.BorderSizePixel = 0
        card.ZIndex = 10
        card.ClipsDescendants = true
        card.Parent = Stack
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 11)

        local stroke = Instance.new("UIStroke")
        stroke.Color = accent
        stroke.Thickness = 1.4
        stroke.Transparency = 0.15
        stroke.Parent = card

        local pad = Instance.new("UIPadding")
        pad.PaddingTop = UDim.new(0, 16)
        pad.PaddingBottom = UDim.new(0, 16)
        pad.PaddingLeft = UDim.new(0, 18)
        pad.PaddingRight = UDim.new(0, 18)
        pad.Parent = card

        local textLayout = Instance.new("UIListLayout")
        textLayout.SortOrder = Enum.SortOrder.LayoutOrder
        textLayout.Padding = UDim.new(0, 4)
        textLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
        textLayout.Parent = card

        local titleLbl = Instance.new("TextLabel")
        titleLbl.LayoutOrder = 1
        titleLbl.Size = UDim2.new(1, 0, 0, 0)
        titleLbl.AutomaticSize = Enum.AutomaticSize.Y
        titleLbl.BackgroundTransparency = 1
        titleLbl.Text = title
        titleLbl.TextColor3 = accent
        titleLbl.Font = Enum.Font.GothamBold
        titleLbl.TextSize = 14
        titleLbl.TextXAlignment = Enum.TextXAlignment.Center
        titleLbl.TextTransparency = 1
        titleLbl.Parent = card

        local bodyLbl = Instance.new("TextLabel")
        bodyLbl.LayoutOrder = 2
        bodyLbl.Size = UDim2.new(1, 0, 0, 0)
        bodyLbl.AutomaticSize = Enum.AutomaticSize.Y
        bodyLbl.BackgroundTransparency = 1
        bodyLbl.Text = text
        bodyLbl.TextColor3 = Color3.fromRGB(210, 210, 225)
        bodyLbl.Font = Enum.Font.Gotham
        bodyLbl.TextSize = 12
        bodyLbl.TextWrapped = true
        bodyLbl.TextXAlignment = Enum.TextXAlignment.Center
        bodyLbl.TextYAlignment = Enum.TextYAlignment.Top
        bodyLbl.TextTransparency = 1
        bodyLbl.Parent = card

        local progress = Instance.new("Frame")
        progress.AnchorPoint = Vector2.new(0, 1)
        progress.Position = UDim2.new(0, 0, 1, 0)
        progress.Size = UDim2.new(1, 0, 0, 2)
        progress.BackgroundColor3 = accent
        progress.BorderSizePixel = 0
        progress.Parent = card

        card.Position = UDim2.new(0, 0, 0, 10)
        TweenService:Create(card, EASE_OUT, {
            BackgroundTransparency = 0.05,
            Position = UDim2.new(0, 0, 0, 0),
        }):Play()

        task.delay(0.15, function()
            TweenService:Create(titleLbl, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextTransparency = 0 }):Play()
            TweenService:Create(bodyLbl,  TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextTransparency = 0 }):Play()
        end)

        TweenService:Create(progress, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
            Size = UDim2.new(0, 0, 0, 2),
        }):Play()

        task.delay(duration, function()
            TweenService:Create(card, EASE_IN, {
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 0, 0, -10),
            }):Play()
            TweenService:Create(titleLbl, TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
            TweenService:Create(bodyLbl,  TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
            task.delay(0.4, function() card:Destroy() end)
        end)
    end

    Notifications = {
        Notify = Notify,
        Destroy = function()
            if Gui then Gui:Destroy() end
            if Sound then Sound:Destroy() end
            Notifications = nil
        end,
    }
    return Notifications
end

--------------------------------------------------------------------
-- 🧱 Общие методы для Tab и Settings
--------------------------------------------------------------------
local ElementMethods = {}

function ElementMethods:_nextOrder()
    self._layoutCounter = (self._layoutCounter or 0) + 1
    return self._layoutCounter
end

-- Тоггл ----------------------------------------------------------
function ElementMethods:AddToggle(id, opts)
    opts = opts or {}
    local state = opts.Default or false
    local cb    = opts.Callback

    local holder = Instance.new("Frame")
    holder.Size = UDim2.new(1, 0, 0, 34)
    holder.BackgroundColor3 = Colors.Element
    holder.BorderSizePixel = 0
    holder.LayoutOrder = self:_nextOrder()
    holder.Parent = self.Frame
    Instance.new("UICorner", holder).CornerRadius = UDim.new(0, 6)

    local lbl = Instance.new("TextLabel")
    lbl.Position = UDim2.new(0, 12, 0, 0)
    lbl.Size = UDim2.new(1, -100, 1, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = opts.Text or id
    lbl.TextColor3 = Colors.Text
    lbl.Font = Enum.Font.GothamMedium
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = holder

    local gearBtn = Instance.new("TextButton")
    gearBtn.AnchorPoint = Vector2.new(1, 0.5)
    gearBtn.Position = UDim2.new(1, -72, 0.5, 0)
    gearBtn.Size = UDim2.new(0, 18, 0, 18)
    gearBtn.BackgroundTransparency = 1
    gearBtn.Text = "⚙"
    gearBtn.TextColor3 = Colors.Subtext
    gearBtn.Font = Enum.Font.GothamBold
    gearBtn.TextSize = 13
    gearBtn.AutoButtonColor = false
    gearBtn.Visible = false
    gearBtn.Parent = holder

    local btn = Instance.new("TextButton")
    btn.AnchorPoint = Vector2.new(1, 0.5)
    btn.Position = UDim2.new(1, -12, 0.5, 0)
    btn.Size = UDim2.new(0, 40, 0, 20)
    btn.BackgroundColor3 = state and Colors.ToggleOn or Colors.ToggleOff
    btn.Text = ""
    btn.BorderSizePixel = 0
    btn.AutoButtonColor = false
    btn.Parent = holder
    Instance.new("UICorner", btn).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 16, 0, 16)
    knob.Position = state and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)
    knob.AnchorPoint = Vector2.new(0, 0.5)
    knob.BackgroundColor3 = state and Colors.KnobOn or Colors.KnobOff
    knob.BorderSizePixel = 0
    knob.Parent = btn
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local function render(animate)
        local info = animate and EASE_BOTH or TweenInfo.new(0)
        TweenService:Create(btn, info, {
            BackgroundColor3 = state and Colors.ToggleOn or Colors.ToggleOff,
        }):Play()
        TweenService:Create(knob, info, {
            Position = state and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0),
            BackgroundColor3 = state and Colors.KnobOn or Colors.KnobOff,
        }):Play()
    end

    holder.MouseEnter:Connect(function()
        TweenService:Create(holder, EASE_BOTH, { BackgroundColor3 = Colors.ElementHover }):Play()
    end)
    holder.MouseLeave:Connect(function()
        TweenService:Create(holder, EASE_BOTH, { BackgroundColor3 = Colors.Element }):Play()
    end)

    btn.MouseButton1Click:Connect(function()
        state = not state
        render(true)
        if cb then pcall(cb, state) end
    end)

    local Toggle = { Value = state, Holder = holder }

    function Toggle:Set(v)
        state = v
        self.Value = v
        render(true)
        if cb then pcall(cb, v) end
    end
    function Toggle:Get() return state end

    function Toggle:CreateSettings()
        gearBtn.Visible = true

        local clip = Instance.new("Frame")
        clip.Size = UDim2.new(1, 0, 0, 0)
        clip.BackgroundColor3 = Colors.SettingsBg
        clip.BorderSizePixel = 0
        clip.ClipsDescendants = true
        clip.LayoutOrder = holder.LayoutOrder + 0.5
        clip.Parent = self.Frame
        Instance.new("UICorner", clip).CornerRadius = UDim.new(0, 6)

        local inner = Instance.new("Frame")
        inner.Size = UDim2.new(1, 0, 0, 0)
        inner.AutomaticSize = Enum.AutomaticSize.Y
        inner.BackgroundTransparency = 1
        inner.Parent = clip

        local sLayout = Instance.new("UIListLayout")
        sLayout.Padding = UDim.new(0, 6)
        sLayout.SortOrder = Enum.SortOrder.LayoutOrder
        sLayout.Parent = inner

        local sPad = Instance.new("UIPadding")
        sPad.PaddingTop = UDim.new(0, 8)
        sPad.PaddingBottom = UDim.new(0, 8)
        sPad.PaddingLeft = UDim.new(0, 8)
        sPad.PaddingRight = UDim.new(0, 8)
        sPad.Parent = inner

        local isOpen = false
        local Settings = setmetatable({ Frame = inner, _layoutCounter = 0 }, { __index = ElementMethods })

        gearBtn.MouseButton1Click:Connect(function()
            isOpen = not isOpen
            if isOpen then
                local h = inner.AbsoluteSize.Y
                clip.Size = UDim2.new(1, 0, 0, h)
            else
                clip.Size = UDim2.new(1, 0, 0, 0)
            end
            TweenService:Create(gearBtn, EASE_BOTH, {
                TextColor3 = isOpen and Colors.Accent or Colors.Subtext,
            }):Play()
        end)

        return Settings
    end

    return Toggle
end

-- Кнопка --------------------------------------------------------
function ElementMethods:AddButton(id, opts)
    opts = opts or {}
    local holder = Instance.new("TextButton")
    holder.Size = UDim2.new(1, 0, 0, 32)
    holder.BackgroundColor3 = Colors.Element
    holder.Text = opts.Text or id
    holder.TextColor3 = Colors.Text
    holder.Font = Enum.Font.GothamMedium
    holder.TextSize = 12
    holder.BorderSizePixel = 0
    holder.AutoButtonColor = false
    holder.LayoutOrder = self:_nextOrder()
    holder.Parent = self.Frame
    Instance.new("UICorner", holder).CornerRadius = UDim.new(0, 6)

    holder.MouseEnter:Connect(function()
        TweenService:Create(holder, EASE_BOTH, { BackgroundColor3 = Colors.ElementHover }):Play()
    end)
    holder.MouseLeave:Connect(function()
        TweenService:Create(holder, EASE_BOTH, { BackgroundColor3 = Colors.Element }):Play()
    end)
    holder.MouseButton1Click:Connect(function()
        if opts.Callback then pcall(opts.Callback) end
    end)
    return holder
end

-- Слайдер -------------------------------------------------------
function ElementMethods:AddSlider(id, opts)
    opts = opts or {}
    local min      = opts.Min or 0
    local max      = opts.Max or 100
    local default  = opts.Default or min
    local decimals = opts.Decimals or 0
    local cb       = opts.Callback

    local holder = Instance.new("Frame")
    holder.Size = UDim2.new(1, 0, 0, 52)
    holder.BackgroundColor3 = Colors.Element
    holder.BorderSizePixel = 0
    holder.LayoutOrder = self:_nextOrder()
    holder.Parent = self.Frame
    Instance.new("UICorner", holder).CornerRadius = UDim.new(0, 6)

    local lbl = Instance.new("TextLabel")
    lbl.Position = UDim2.new(0, 12, 0, 0)
    lbl.Size = UDim2.new(1, -70, 0, 28)
    lbl.BackgroundTransparency = 1
    lbl.Text = opts.Text or id
    lbl.TextColor3 = Colors.Text
    lbl.Font = Enum.Font.GothamMedium
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = holder

    local valLbl = Instance.new("TextLabel")
    valLbl.AnchorPoint = Vector2.new(1, 0)
    valLbl.Position = UDim2.new(1, -12, 0, 0)
    valLbl.Size = UDim2.new(0, 60, 0, 28)
    valLbl.BackgroundTransparency = 1
    valLbl.Text = tostring(default)
    valLbl.TextColor3 = Colors.Subtext
    valLbl.Font = Enum.Font.GothamMedium
    valLbl.TextSize = 11
    valLbl.TextXAlignment = Enum.TextXAlignment.Right
    valLbl.Parent = holder

    local barBg = Instance.new("Frame")
    barBg.AnchorPoint = Vector2.new(0, 1)
    barBg.Position = UDim2.new(0, 12, 1, -14)
    barBg.Size = UDim2.new(1, -24, 0, 4)
    barBg.BackgroundColor3 = Colors.BarBg
    barBg.BorderSizePixel = 0
    barBg.Parent = holder
    Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new((default - min) / (max - min), 0, 1, 0)
    fill.BackgroundColor3 = Colors.Accent
    fill.BorderSizePixel = 0
    fill.Parent = barBg
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame")
    knob.AnchorPoint = Vector2.new(0.5, 0.5)
    knob.Position = UDim2.new(1, 0, 0.5, 0)
    knob.Size = UDim2.new(0, 10, 0, 10)
    knob.BackgroundColor3 = Colors.Accent
    knob.BorderSizePixel = 0
    knob.Parent = fill
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local hit = Instance.new("TextButton")
    hit.AnchorPoint = Vector2.new(0, 1)
    hit.Position = UDim2.new(0, 12, 1, -6)
    hit.Size = UDim2.new(1, -24, 0, 24)
    hit.BackgroundTransparency = 1
    hit.Text = ""
    hit.BorderSizePixel = 0
    hit.Parent = holder

    local dragging = false

    local function round(v)
        if decimals == 0 then return math.floor(v + 0.5) end
        local m = 10 ^ decimals
        return math.floor(v * m + 0.5) / m
    end

    local function setValue(v, call)
        v = math.clamp(v, min, max)
        v = round(v)
        fill.Size = UDim2.new((v - min) / (max - min), 0, 1, 0)
        valLbl.Text = tostring(v)
        Slider.Value = v
        if call and cb then pcall(cb, v) end
    end

    local function setFromX(xAbs)
        local rel = (xAbs - barBg.AbsolutePosition.X) / math.max(barBg.AbsoluteSize.X, 1)
        rel = math.clamp(rel, 0, 1)
        setValue(min + (max - min) * rel, true)
    end

    hit.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            setFromX(input.Position.X)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            setFromX(input.Position.X)
        end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    local Slider = { Value = round(default) }
    function Slider:Set(v) setValue(v, true) end
    function Slider:Get() return Slider.Value end
    return Slider
end

-- Кейбинд -------------------------------------------------------
function ElementMethods:AddKeybind(id, opts)
    opts = opts or {}
    local key  = opts.Default or Enum.KeyCode.E
    local mode = opts.Mode or "Toggle"
    local cb   = opts.Callback

    local holder = Instance.new("Frame")
    holder.Size = UDim2.new(1, 0, 0, 34)
    holder.BackgroundColor3 = Colors.Element
    holder.BorderSizePixel = 0
    holder.LayoutOrder = self:_nextOrder()
    holder.Parent = self.Frame
    Instance.new("UICorner", holder).CornerRadius = UDim.new(0, 6)

    local lbl = Instance.new("TextLabel")
    lbl.Position = UDim2.new(0, 12, 0, 0)
    lbl.Size = UDim2.new(1, -100, 1, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = opts.Text or id
    lbl.TextColor3 = Colors.Text
    lbl.Font = Enum.Font.GothamMedium
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = holder

    local keyBtn = Instance.new("TextButton")
    keyBtn.AnchorPoint = Vector2.new(1, 0.5)
    keyBtn.Position = UDim2.new(1, -12, 0.5, 0)
    keyBtn.Size = UDim2.new(0, 78, 0, 22)
    keyBtn.BackgroundColor3 = Colors.BarBg
    keyBtn.Text = key.Name
    keyBtn.TextColor3 = Colors.Text
    keyBtn.Font = Enum.Font.GothamBold
    keyBtn.TextSize = 11
    keyBtn.BorderSizePixel = 0
    keyBtn.AutoButtonColor = false
    keyBtn.Parent = holder
    Instance.new("UICorner", keyBtn).CornerRadius = UDim.new(0, 5)

    local listening  = false
    local toggleState = false
    local held       = false

    keyBtn.MouseButton1Click:Connect(function()
        listening = true
        keyBtn.Text = "press..."
    end)

    UserInputService.InputBegan:Connect(function(input, gpe)
        if gpe then return end
        if listening then
            if input.KeyCode == Enum.KeyCode.Escape then
                listening = false
                keyBtn.Text = key.Name
                return
            end
            key = input.KeyCode
            keyBtn.Text = key.Name
            listening = false
            return
        end
        if input.KeyCode == key and not held then
            held = true
            if mode == "Hold" then
                if cb then pcall(cb, true) end
            else
                toggleState = not toggleState
                if cb then pcall(cb, toggleState) end
            end
        end
    end)

    UserInputService.InputEnded:Connect(function(input)
        if input.KeyCode == key then
            held = false
            if mode == "Hold" and cb then pcall(cb, false) end
        end
    end)

    local Keybind = { Key = key }
    function Keybind:Set(k)
        key = k
        keyBtn.Text = k.Name
        self.Key = k
    end
    function Keybind:Get() return key end
    return Keybind
end

--------------------------------------------------------------------
-- 🪟 Окно
--------------------------------------------------------------------
function UndefinedUI:CreateWindow(options)
    options = options or {}
    local notifs = ensureNotifications()

    -- Ширина
    local WindowWidth = 420
    if options.Width then
        WindowWidth = options.Width
    elseif options.Size and options.Size.X.Offset > 0 then
        WindowWidth = options.Size.X.Offset
    end

    local WindowPos = options.Position or UDim2.new(0.5, 0, 0.5, 0)
    local TitleText = options.Title or "UndefinedUI"
    local ToggleKey = options.ToggleKeybind

    local W = { Tabs = {}, _destroyed = false }
    W.Notify = notifs.Notify

    -- ─── GUI ────────────────────────────────────────────────────
    local GUI = Instance.new("ScreenGui")
    GUI.Name = "UndefinedUI"
    GUI.ResetOnSpawn = false
    GUI.IgnoreGuiInset = true
    GUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    GUI.Parent = CONTAINER
    W.GUI = GUI

    -- ─── Окно ───────────────────────────────────────────────────
    local Window = Instance.new("Frame")
    Window.AnchorPoint = Vector2.new(0.5, 0.5)
    Window.Position = WindowPos
    Window.Size = UDim2.new(0, 0, 0, 0)  -- стартуем с нуля
    Window.BackgroundColor3 = Colors.WindowBg
    Window.BorderSizePixel = 0
    Window.Active = true
    Window.ClipsDescendants = true
    Window.Parent = GUI
    Instance.new("UICorner", Window).CornerRadius = UDim.new(0, 10)
    W.Window = Window

    local Stroke = Instance.new("UIStroke")
    Stroke.Color = Colors.Stroke
    Stroke.Thickness = 1
    Stroke.Transparency = 0.2
    Stroke.Parent = Window

    -- ─── Заголовок ──────────────────────────────────────────────
    local TitleBar = Instance.new("Frame")
    TitleBar.Size = UDim2.new(1, 0, 0, TITLE_H)
    TitleBar.BackgroundColor3 = Colors.TitleBar
    TitleBar.BorderSizePixel = 0
    TitleBar.Parent = Window
    Instance.new("UICorner", TitleBar).CornerRadius = UDim.new(0, 10)

    local TBFix = Instance.new("Frame")
    TBFix.Size = UDim2.new(1, 0, 0, 10)
    TBFix.Position = UDim2.new(0, 0, 1, -10)
    TBFix.BackgroundColor3 = Colors.TitleBar
    TBFix.BorderSizePixel = 0
    TBFix.Parent = TitleBar

    local TitleLbl = Instance.new("TextLabel")
    TitleLbl.Position = UDim2.new(0, 12, 0, 0)
    TitleLbl.Size = UDim2.new(1, -80, 1, 0)
    TitleLbl.BackgroundTransparency = 1
    TitleLbl.Text = TitleText
    TitleLbl.TextColor3 = Colors.Text
    TitleLbl.Font = Enum.Font.GothamBold
    TitleLbl.TextSize = 13
    TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
    TitleLbl.Parent = TitleBar

    local CloseBtn = Instance.new("TextButton")
    CloseBtn.AnchorPoint = Vector2.new(1, 0.5)
    CloseBtn.Position = UDim2.new(1, -8, 0.5, 0)
    CloseBtn.Size = UDim2.new(0, 20, 0, 20)
    CloseBtn.BackgroundColor3 = Colors.CloseBg
    CloseBtn.Text = "×"
    CloseBtn.TextColor3 = Colors.CloseText
    CloseBtn.Font = Enum.Font.GothamBold
    CloseBtn.TextSize = 14
    CloseBtn.BorderSizePixel = 0
    CloseBtn.AutoButtonColor = false
    CloseBtn.Parent = TitleBar
    Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 5)

    local MinBtn = Instance.new("TextButton")
    MinBtn.AnchorPoint = Vector2.new(1, 0.5)
    MinBtn.Position = UDim2.new(1, -32, 0.5, 0)
    MinBtn.Size = UDim2.new(0, 20, 0, 20)
    MinBtn.BackgroundColor3 = Colors.MinBg
    MinBtn.Text = "—"
    MinBtn.TextColor3 = Colors.Text
    MinBtn.Font = Enum.Font.GothamBold
    MinBtn.TextSize = 13
    MinBtn.BorderSizePixel = 0
    MinBtn.AutoButtonColor = false
    MinBtn.Parent = TitleBar
    Instance.new("UICorner", MinBtn).CornerRadius = UDim.new(0, 5)

    -- ─── Панель вкладок (сверху, горизонтальный скролл) ────────
    local TabBar = Instance.new("ScrollingFrame")
    TabBar.Name = "TabBar"
    TabBar.Position = UDim2.new(0, 0, 0, TITLE_H)
    TabBar.Size = UDim2.new(1, 0, 0, TABBAR_H)
    TabBar.BackgroundColor3 = Colors.TabBar
    TabBar.BorderSizePixel = 0
    TabBar.ScrollBarThickness = 0
    TabBar.ScrollingDirection = Enum.ScrollingDirection.X
    TabBar.AutomaticCanvasSize = Enum.AutomaticSize.X
    TabBar.CanvasSize = UDim2.new(0, 0, 0, 0)
    TabBar.Parent = Window

    local TabList = Instance.new("UIListLayout")
    TabList.FillDirection = Enum.FillDirection.Horizontal
    TabList.Padding = UDim.new(0, 4)
    TabList.SortOrder = Enum.SortOrder.LayoutOrder
    TabList.VerticalAlignment = Enum.VerticalAlignment.Center
    TabList.Parent = TabBar

    local TabPad = Instance.new("UIPadding")
    TabPad.PaddingTop = UDim.new(0, 6)
    TabPad.PaddingBottom = UDim.new(0, 6)
    TabPad.PaddingLeft = UDim.new(0, 8)
    TabPad.PaddingRight = UDim.new(0, 8)
    TabPad.Parent = TabBar

    -- Разделитель под таб-баром
    local Divider = Instance.new("Frame")
    Divider.Position = UDim2.new(0, 0, 0, TITLE_H + TABBAR_H)
    Divider.Size = UDim2.new(1, 0, 0, 1)
    Divider.BackgroundColor3 = Colors.Stroke
    Divider.BackgroundTransparency = 0.5
    Divider.BorderSizePixel = 0
    Divider.Parent = Window

    -- ─── Контент ────────────────────────────────────────────────
    local Content = Instance.new("Frame")
    Content.Position = UDim2.new(0, 0, 0, TITLE_H + TABBAR_H)
    Content.Size = UDim2.new(1, 0, 1, -(TITLE_H + TABBAR_H))
    Content.BackgroundColor3 = Colors.Content
    Content.BorderSizePixel = 0
    Content.Parent = Window
    W.Content = Content

    -- ─── Драг окна (с ограничением краёв) ───────────────────────
    local dragging, dragStart, startPos
    TitleBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = Window.Position
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            local vpSize = workspace.CurrentCamera.ViewportSize
            local absSize = Window.AbsoluteSize
            local newX = (startPos.X.Scale * vpSize.X) + startPos.X.Offset + delta.X
            local newY = (startPos.Y.Scale * vpSize.Y) + startPos.Y.Offset + delta.Y
            local minX = absSize.X / 2
            local maxX = math.max(minX, vpSize.X - absSize.X / 2)
            local minY = absSize.Y / 2
            local maxY = math.max(minY, vpSize.Y - absSize.Y / 2)
            newX = math.clamp(newX, minX, maxX)
            newY = math.clamp(newY, minY, maxY)
            Window.Position = UDim2.new(0, newX, 0, newY)
        end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    -- ─── Авто-высота ────────────────────────────────────────────
    local isCollapsed   = false
    local refreshQueued = false
    local currentTween  = nil
    local canvasConn    = nil

    local function refreshSize()
        if isCollapsed or refreshQueued then return end
        refreshQueued = true

        task.defer(function()
            refreshQueued = false
            local tab = W.currentTab
            if not tab or not tab.Frame.Visible then return end

            -- ждём один кадр если canvas ещё не посчитан
            local canvasH = tab.Frame.CanvasSize.Y.Offset
            if canvasH <= 0 then
                RunService.Heartbeat:Wait()
                canvasH = tab.Frame.CanvasSize.Y.Offset
            end

            local contentActual = canvasH > 0 and canvasH or 50
            local vp = workspace.CurrentCamera.ViewportSize
            local maxWinH     = vp.Y * MAX_H_RATIO
            local maxContentH = math.max(maxWinH - TITLE_H - TABBAR_H, 20)
            local contentH    = math.clamp(contentActual, 20, maxContentH)

            local finalW = WindowWidth
            local finalH = TITLE_H + TABBAR_H + contentH
            local targetSize = UDim2.new(0, finalW, 0, finalH)

            -- позиция с учётом клэмпа (сохраняем текущий центр)
            local absPos  = Window.AbsolutePosition
            local absSize = Window.AbsoluteSize
            local curCX   = absPos.X + absSize.X / 2
            local curCY   = absPos.Y + absSize.Y / 2
            local finalCX = math.clamp(curCX, finalW / 2, math.max(finalW / 2, vp.X - finalW / 2))
            local finalCY = math.clamp(curCY, finalH / 2, math.max(finalH / 2, vp.Y - finalH / 2))

            -- не твееним если уже там
            if math.abs(absSize.Y - finalH) < 1.5 and math.abs(absSize.X - finalW) < 1.5 then
                return
            end

            if currentTween then
                pcall(function() currentTween:Cancel() end)
                currentTween = nil
            end

            local needPos = math.abs(curCX - finalCX) > 0.5 or math.abs(curCY - finalCY) > 0.5
            local goal = { Size = targetSize }
            if needPos then
                goal.Position = UDim2.new(0, finalCX, 0, finalCY)
            end

            currentTween = TweenService:Create(Window, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), goal)
            currentTween:Play()
        end)
    end

    -- ─── Смена вкладки ─────────────────────────────────────────
    local function selectTab(tab)
        if W.currentTab == tab then return end
        if W.currentTab then
            W.currentTab.Frame.Visible = false
        end
        if canvasConn then
            canvasConn:Disconnect()
            canvasConn = nil
        end

        W.currentTab = tab
        tab.Frame.Visible = true

        -- слушаем изменения размера canvas у активной вкладки
        canvasConn = tab.Frame:GetPropertyChangedSignal("CanvasSize"):Connect(function()
            refreshSize()
        end)

        for _, t in ipairs(W.Tabs) do
            local active = (t == tab)
            TweenService:Create(t.Button, EASE_BOTH, {
                BackgroundColor3 = active and Colors.Element or Colors.TabBtnOff,
                TextColor3       = active and Colors.Text   or Colors.Subtext,
            }):Play()
        end

        refreshSize()
    end

    -- ─── Свернуть/развернуть ───────────────────────────────────
    MinBtn.MouseButton1Click:Connect(function()
        isCollapsed = not isCollapsed
        if isCollapsed then
            -- сохраняем текущую высоту
            local curH = Window.AbsoluteSize.Y
            W._expandedH = curH
            TweenService:Create(Window, EASE_OUT, {
                Size = UDim2.new(0, WindowWidth, 0, TITLE_H),
            }):Play()
            TabBar.Visible  = false
            Content.Visible = false
            Divider.Visible = false
            MinBtn.Text = "▢"
        else
            TabBar.Visible  = true
            Content.Visible = true
            Divider.Visible = true
            MinBtn.Text = "—"
            refreshSize()
        end
    end)

    -- ─── Закрыть ───────────────────────────────────────────────
    CloseBtn.MouseButton1Click:Connect(function()
        if options.OnClose then pcall(options.OnClose) end
        W:Destroy()
    end)

    -- ─── Хоткей показа/скрытия ─────────────────────────────────
    if ToggleKey then
        UserInputService.InputBegan:Connect(function(input, gpe)
            if gpe then return end
            if input.KeyCode == ToggleKey then
                Window.Visible = not Window.Visible
            end
        end)
    end

    -- ─── Реагируем на изменение размера экрана ─────────────────
    workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
        refreshSize()
    end)

    -- ─── Стартовая анимация: проявляем заголовок ───────────────
    task.spawn(function()
        TweenService:Create(Window, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
            Size = UDim2.new(0, WindowWidth, 0, TITLE_H),
        }):Play()
    end)

    -- ─── Destroy ───────────────────────────────────────────────
    function W:Destroy()
        if self._destroyed then return end
        self._destroyed = true
        if currentTween then pcall(function() currentTween:Cancel() end) end
        if canvasConn then canvasConn:Disconnect() end
        if self.GUI then self.GUI:Destroy() end
    end

    -- ─── CreateTab ─────────────────────────────────────────────
    function W:CreateTab(name)
        local TabFrame = Instance.new("ScrollingFrame")
        TabFrame.Size = UDim2.new(1, 0, 1, 0)
        TabFrame.BackgroundTransparency = 1
        TabFrame.BorderSizePixel = 0
        TabFrame.ScrollBarThickness = 3
        TabFrame.ScrollBarImageColor3 = Colors.Stroke
        TabFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
        TabFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
        TabFrame.ScrollingDirection = Enum.ScrollingDirection.Y
        TabFrame.Visible = false
        TabFrame.Parent = Content

        local layout = Instance.new("UIListLayout")
        layout.Padding = UDim.new(0, 6)
        layout.SortOrder = Enum.SortOrder.LayoutOrder
        layout.Parent = TabFrame

        local pad = Instance.new("UIPadding")
        pad.PaddingTop = UDim.new(0, 10)
        pad.PaddingBottom = UDim.new(0, 10)
        pad.PaddingLeft = UDim.new(0, 10)
        pad.PaddingRight = UDim.new(0, 10)
        pad.Parent = TabFrame

        -- кнопка вкладки
        local TabBtn = Instance.new("TextButton")
        TabBtn.Size = UDim2.new(0, 0, 0, 26)
        TabBtn.AutomaticSize = Enum.AutomaticSize.X
        TabBtn.BackgroundColor3 = Colors.TabBtnOff
        TabBtn.Text = name
        TabBtn.TextColor3 = Colors.Subtext
        TabBtn.Font = Enum.Font.GothamMedium
        TabBtn.TextSize = 12
        TabBtn.TextXAlignment = Enum.TextXAlignment.Center
        TabBtn.BorderSizePixel = 0
        TabBtn.AutoButtonColor = false
        TabBtn.Parent = TabBar
        Instance.new("UICorner", TabBtn).CornerRadius = UDim.new(0, 6)

        local btnPad = Instance.new("UIPadding")
        btnPad.PaddingLeft = UDim.new(0, 12)
        btnPad.PaddingRight = UDim.new(0, 12)
        btnPad.Parent = TabBtn

        local Tab = setmetatable({
            Frame = TabFrame,
            Button = TabBtn,
            _layoutCounter = 0,
        }, { __index = ElementMethods })

        TabBtn.MouseButton1Click:Connect(function() selectTab(Tab) end)

        table.insert(W.Tabs, Tab)
        if #W.Tabs == 1 then selectTab(Tab) end
        return Tab
    end

    return W
end

--------------------------------------------------------------------
-- Глобальная очистка
--------------------------------------------------------------------
function UndefinedUI:DestroyAll()
    if Notifications then Notifications.Destroy() end
end

return UndefinedUI

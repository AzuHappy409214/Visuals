local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- Cấu hình mặc định
local Config = {
    JumpCircle = true,
    Trail = true,
    CustomLighting = false,
    HandShader = true,
    ThemeIndex = 1
}

local Themes = {
    { Name = "Cyan", Color = Color3.fromRGB(0, 220, 255) },
    { Name = "Purple", Color = Color3.fromRGB(170, 85, 255) },
    { Name = "Pink", Color = Color3.fromRGB(255, 70, 160) },
    { Name = "Green", Color = Color3.fromRGB(0, 255, 140) },
    { Name = "Gold", Color = Color3.fromRGB(255, 200, 50) }
}

local function getThemeColor()
    return Themes[Config.ThemeIndex].Color
end

local currentTrail = nil
local defaultClockTime = Lighting.ClockTime

-- Bảng lưu trạng thái gốc để tắt shader không bị mất áo/skin
local originalParts = setmetatable({}, { __mode = "k" })
local originalShirts = setmetatable({}, { __mode = "k" })
local originalDecals = setmetatable({}, { __mode = "k" })
local activeHighlights = {}

-- ================= HAND SHADER (FULL CÁNH TAY) =================

local function applyShaderToObject(obj)
    if obj:IsA("BasePart") then
        if obj.Transparency >= 1 then return end
        if not originalParts[obj] then
            originalParts[obj] = {
                Material = obj.Material,
                Color = obj.Color
            }
        end
        pcall(function()
            obj.Material = Enum.Material.ForceField
            obj.Color = getThemeColor()
        end)

    -- Ẩn áo trên Viewmodel/Tay để shader ăn full cánh tay
    elseif obj:IsA("Shirt") then
        if not originalShirts[obj] then
            originalShirts[obj] = obj.ShirtTemplate
        end
        pcall(function() obj.ShirtTemplate = "" end)

    -- Ẩn các lớp phủ decal/texture đè lên tay
    elseif obj:IsA("Decal") or obj:IsA("Texture") then
        if not originalDecals[obj] then
            originalDecals[obj] = obj.Transparency
        end
        pcall(function() obj.Transparency = 1 end)

    -- Xóa tạm SurfaceAppearance nếu tay dùng mesh PBR
    elseif obj:IsA("SurfaceAppearance") then
        pcall(function() obj:Destroy() end)
    end
end

local function applyHighlight(model)
    if not model or not model:IsA("Model") then return end
    local hl = model:FindFirstChild("VisualHandHL")
    if not hl then
        hl = Instance.new("Highlight")
        hl.Name = "VisualHandHL"
        hl.DepthMode = Enum.HighlightDepthMode.Occluded
        hl.FillTransparency = 0.65
        hl.OutlineTransparency = 0.1
        hl.Parent = model
        table.insert(activeHighlights, hl)
    end
    hl.FillColor = getThemeColor()
    hl.OutlineColor = getThemeColor()
end

local function clearHighlights()
    for _, hl in ipairs(activeHighlights) do
        if hl and hl.Parent then hl:Destroy() end
    end
    activeHighlights = {}
end

local function restoreAllShaderParts()
    clearHighlights()
    for part, data in pairs(originalParts) do
        if part and part.Parent then
            pcall(function()
                part.Material = data.Material
                part.Color = data.Color
            end)
        end
    end
    for shirt, template in pairs(originalShirts) do
        if shirt and shirt.Parent then
            pcall(function() shirt.ShirtTemplate = template end)
        end
    end
    for decal, trans in pairs(originalDecals) do
        if decal and decal.Parent then
            pcall(function() decal.Transparency = trans end)
        end
    end
end

local function scanContainer(container)
    if not container then return end
    for _, obj in ipairs(container:GetDescendants()) do
        applyShaderToObject(obj)
        if obj:IsA("Model") and obj.Parent == container then
            applyHighlight(obj)
        end
    end
end

local function updateHandShader()
    if not Config.HandShader then
        restoreAllShaderParts()
        return
    end

    -- 1. Quét trong Camera
    scanContainer(Camera)

    -- 2. Quét trong workspace.ViewModels (RIVALS)
    local vmFolder = workspace:FindFirstChild("ViewModels")
    if vmFolder then
        local fp = vmFolder:FindFirstChild("FirstPerson") or vmFolder
        scanContainer(fp)
    end

    -- 3. Quét tay nhân vật nếu game dùng tay thật
    if LocalPlayer.Character then
        local shirt = LocalPlayer.Character:FindFirstChildOfClass("Shirt")
        if shirt then applyShaderToObject(shirt) end
        for _, part in ipairs(LocalPlayer.Character:GetChildren()) do
            if part:IsA("BasePart") and (part.Name:find("Arm") or part.Name:find("Hand")) then
                applyShaderToObject(part)
            end
        end
    end
end

local function hookContainer(container)
    if not container then return end
    container.DescendantAdded:Connect(function(obj)
        if not Config.HandShader then return end
        task.defer(function()
            applyShaderToObject(obj)
            if obj:IsA("Model") and obj.Parent == container then
                applyHighlight(obj)
            end
        end)
    end)
end

hookContainer(Camera)
task.spawn(function()
    local vm = workspace:WaitForChild("ViewModels", 10)
    if vm then
        hookContainer(vm)
        updateHandShader()
    end
end)

-- ================= CÁC HIỆU ỨNG KHÁC =================

local function updateLighting()
    local bloom = Lighting:FindFirstChild("VisualBloom")
    if Config.CustomLighting then
        Lighting.ClockTime = 18.5
        if not bloom then
            bloom = Instance.new("BloomEffect")
            bloom.Name = "VisualBloom"
            bloom.Intensity = 0.6
            bloom.Size = 24
            bloom.Threshold = 1.2
            bloom.Parent = Lighting
        end
    else
        Lighting.ClockTime = defaultClockTime
        if bloom then bloom:Destroy() end
    end
end

local function createJumpCircle(position)
    local ring = Instance.new("Part")
    ring.Name = "JumpCircle"
    ring.Anchored = true
    ring.CanCollide = false
    ring.Material = Enum.Material.Neon
    ring.Color = getThemeColor()
    ring.Transparency = 0.2
    ring.Shape = Enum.PartType.Cylinder
    ring.CFrame = CFrame.new(position - Vector3.new(0, 2.8, 0)) * CFrame.Angles(0, 0, math.rad(90))
    ring.Size = Vector3.new(0.1, 1, 1)
    ring.Parent = workspace

    local tween = TweenService:Create(ring, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Size = Vector3.new(0.05, 7, 7),
        Transparency = 1
    })
    tween:Play()
    tween.Completed:Connect(function() ring:Destroy() end)
end

local function updateTrail(character)
    if not character then return end
    local root = character:FindFirstChild("HumanoidRootPart")
    if not root then return end

    if currentTrail then
        currentTrail:Destroy()
        currentTrail = nil
    end

    if not Config.Trail then return end

    local att0 = root:FindFirstChild("V_Att0") or Instance.new("Attachment", root)
    att0.Name = "V_Att0"
    att0.Position = Vector3.new(0, 1.5, 0)

    local att1 = root:FindFirstChild("V_Att1") or Instance.new("Attachment", root)
    att1.Name = "V_Att1"
    att1.Position = Vector3.new(0, -1.5, 0)

    local trail = Instance.new("Trail")
    trail.Name = "VisualTrail"
    trail.Attachment0 = att0
    trail.Attachment1 = att1
    trail.Lifetime = 0.45
    trail.LightEmission = 1
    trail.Color = ColorSequence.new(getThemeColor(), Color3.fromRGB(255, 255, 255))
    trail.Transparency = NumberSequence.new(0.2, 1)
    trail.Parent = root
    currentTrail = trail
end

local function onCharacterAdded(character)
    local humanoid = character:WaitForChild("Humanoid")
    local root = character:WaitForChild("HumanoidRootPart")

    updateTrail(character)
    task.delay(0.5, updateHandShader)

    humanoid.Jumping:Connect(function(isActive)
        if isActive and Config.JumpCircle then
            createJumpCircle(root.Position)
        end
    end)
end

if LocalPlayer.Character then onCharacterAdded(LocalPlayer.Character) end
LocalPlayer.CharacterAdded:Connect(onCharacterAdded)
updateHandShader()

-- ================= GIAO DIỆN MENU =================

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "VisualsClientUI"
ScreenGui.ResetOnSpawn = false

local ok = pcall(function() ScreenGui.Parent = game:GetService("CoreGui") end)
if not ok then ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

local ToggleBtn = Instance.new("TextButton")
ToggleBtn.Name = "ToggleMenu"
ToggleBtn.Size = UDim2.new(0, 48, 0, 48)
ToggleBtn.Position = UDim2.new(0, 20, 0.5, -24)
ToggleBtn.BackgroundColor3 = Color3.fromRGB(25, 25, 35)
ToggleBtn.Text = "V"
ToggleBtn.TextColor3 = getThemeColor()
ToggleBtn.Font = Enum.Font.GothamBold
ToggleBtn.TextSize = 22
ToggleBtn.Active = true
ToggleBtn.Draggable = true
ToggleBtn.Parent = ScreenGui

Instance.new("UICorner", ToggleBtn).CornerRadius = UDim.new(1, 0)
local btnStroke = Instance.new("UIStroke", ToggleBtn)
btnStroke.Color = getThemeColor()
btnStroke.Thickness = 2

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 240, 0, 280)
MainFrame.Position = UDim2.new(0.5, -120, 0.5, -140)
MainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
MainFrame.Visible = true
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Parent = ScreenGui

Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 12)
local frameStroke = Instance.new("UIStroke", MainFrame)
frameStroke.Color = Color3.fromRGB(60, 60, 80)
frameStroke.Thickness = 1.5

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, 0, 0, 40)
Title.BackgroundTransparency = 1
Title.Text = "VISUALS MENU"
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 16
Title.Parent = MainFrame

local Container = Instance.new("Frame")
Container.Size = UDim2.new(1, -20, 1, -50)
Container.Position = UDim2.new(0, 10, 0, 45)
Container.BackgroundTransparency = 1
Container.Parent = MainFrame

local Layout = Instance.new("UIListLayout", Container)
Layout.Padding = UDim.new(0, 8)

local function createToggle(text, defaultState, callback)
    local state = defaultState
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 36)
    btn.BackgroundColor3 = state and Color3.fromRGB(35, 70, 95) or Color3.fromRGB(35, 35, 45)
    btn.Text = text .. ": " .. (state and "ON" or "OFF")
    btn.TextColor3 = Color3.fromRGB(240, 240, 240)
    btn.Font = Enum.Font.GothamSemibold
    btn.TextSize = 14
    btn.Parent = Container
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)

    btn.MouseButton1Click:Connect(function()
        state = not state
        btn.Text = text .. ": " .. (state and "ON" or "OFF")
        btn.BackgroundColor3 = state and Color3.fromRGB(35, 70, 95) or Color3.fromRGB(35, 35, 45)
        callback(state)
    end)
end

createToggle("Hand Shader", Config.HandShader, function(val)
    Config.HandShader = val
    updateHandShader()
end)

createToggle("Jump Circle", Config.JumpCircle, function(val)
    Config.JumpCircle = val
end)

createToggle("Neon Trail", Config.Trail, function(val)
    Config.Trail = val
    updateTrail(LocalPlayer.Character)
end)

createToggle("Sunset & Bloom", Config.CustomLighting, function(val)
    Config.CustomLighting = val
    updateLighting()
end)

local ThemeBtn = Instance.new("TextButton")
ThemeBtn.Size = UDim2.new(1, 0, 0, 36)
ThemeBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
ThemeBtn.Text = "Color: " .. Themes[Config.ThemeIndex].Name
ThemeBtn.TextColor3 = getThemeColor()
ThemeBtn.Font = Enum.Font.GothamBold
ThemeBtn.TextSize = 14
ThemeBtn.Parent = Container
Instance.new("UICorner", ThemeBtn).CornerRadius = UDim.new(0, 8)

ThemeBtn.MouseButton1Click:Connect(function()
    Config.ThemeIndex = (Config.ThemeIndex % #Themes) + 1
    local newColor = getThemeColor()
    ThemeBtn.Text = "Color: " .. Themes[Config.ThemeIndex].Name
    ThemeBtn.TextColor3 = newColor
    ToggleBtn.TextColor3 = newColor
    btnStroke.Color = newColor
    updateTrail(LocalPlayer.Character)
    if Config.HandShader then updateHandShader() end
end)

ToggleBtn.MouseButton1Click:Connect(function()
    MainFrame.Visible = not MainFrame.Visible
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if not gameProcessed and input.KeyCode == Enum.KeyCode.RightShift then
        MainFrame.Visible = not MainFrame.Visible
    end
end)

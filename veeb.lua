-- FE GUI ESP Script for Roblox (Killers vs Survivors)
-- Works with FilteringEnabled (client-side only)
-- Toggle with draggable GUI button
-- Optimized with RunService.Heartbeat
-- Handles respawns, real-time health updates, distance scaling & fading
-- Assumes teams: "Killers" and "Survivors"
-- Health replication assumed (common in games)
-- Use Highlight for boxes (modern Roblox feature)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- Config
local ESP_ENABLED = false
local ESP_ELEMENTS = {}  -- Table to store ESP per character
local UPDATE_INTERVAL = 0  -- 0 for every frame (smooth), or >0 for less frequent
local FADE_START_DISTANCE = 100  -- Start fading at this studs
local FADE_END_DISTANCE = 300    -- Fully faded at this studs
local SCALE_FACTOR = 0.01        -- Base scale multiplier (adjust as needed)

-- GUI Setup
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "ESPGui"
ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
ScreenGui.ResetOnSpawn = false

local Frame = Instance.new("Frame")
Frame.Size = UDim2.new(0, 100, 0, 30)
Frame.Position = UDim2.new(0.5, -50, 0.9, -15)
Frame.BackgroundColor3 = Color3.new(0, 0, 0)
Frame.BackgroundTransparency = 0.5
Frame.Active = true
Frame.Draggable = true
Frame.Parent = ScreenGui

local ToggleButton = Instance.new("TextButton")
ToggleButton.Size = UDim2.new(1, 0, 1, 0)
ToggleButton.Text = "ESP: OFF"
ToggleButton.TextColor3 = Color3.new(1, 1, 1)
ToggleButton.BackgroundTransparency = 1
ToggleButton.Parent = Frame

-- Toggle Function
local function ToggleESP()
    ESP_ENABLED = not ESP_ENABLED
    ToggleButton.Text = "ESP: " .. (ESP_ENABLED and "ON" or "OFF")
    
    if not ESP_ENABLED then
        -- Clean up all ESP
        for _, esp in pairs(ESP_ELEMENTS) do
            if esp.Highlight then esp.Highlight:Destroy() end
            if esp.Billboard then esp.Billboard:Destroy() end
        end
        ESP_ELEMENTS = {}
    else
        -- Initialize for current players
        for _, player in pairs(Players:GetPlayers()) do
            if player \~= LocalPlayer and player.Character then
                CreateESP(player.Character)
            end
            player.CharacterAdded:Connect(CreateESP)
        end
    end
end

ToggleButton.MouseButton1Click:Connect(ToggleESP)

-- Get Color based on Health Percent
local function GetHealthColor(percent)
    if percent > 0.75 then return Color3.fromRGB(0, 255, 0)    -- Green
    elseif percent > 0.5 then return Color3.fromRGB(255, 255, 0) -- Yellow
    elseif percent > 0.25 then return Color3.fromRGB(255, 165, 0) -- Orange
    else return Color3.fromRGB(255, 0, 0) -- Red
    end
end

-- Create ESP for a Character
function CreateESP(character)
    local player = Players:GetPlayerFromCharacter(character)
    if not player or not character:WaitForChild("Humanoid", 5) or not character:WaitForChild("Head", 5) then return end
    
    local team = player.Team and player.Team.Name
    local localTeam = LocalPlayer.Team and LocalPlayer.Team.Name
    
    -- Determine if we should show ESP
    local showESP = false
    local fillColor = Color3.fromRGB(0, 255, 0)  -- Default green for Survivors
    local fillTransparency = 0.7  -- Semi-transparent
    
    if localTeam == "Killers" and team == "Survivors" then
        showESP = true  -- Killers see Survivors (green)
    elseif localTeam == "Survivors" and team == "Killers" then
        showESP = true  -- Survivors see Killers (red)
        fillColor = Color3.fromRGB(255, 0, 0)
    end
    
    if not showESP then return end
    
    -- Clean up if existing
    if ESP_ELEMENTS[character] then
        if ESP_ELEMENTS[character].Highlight then ESP_ELEMENTS[character].Highlight:Destroy() end
        if ESP_ELEMENTS[character].Billboard then ESP_ELEMENTS[character].Billboard:Destroy() end
    end
    
    -- Highlight for Box
    local highlight = Instance.new("Highlight")
    highlight.Name = "ESPHighlight"
    highlight.Adornee = character
    highlight.Parent = character
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.FillColor = fillColor
    highlight.FillTransparency = fillTransparency
    highlight.OutlineColor = fillColor
    highlight.OutlineTransparency = 0.3
    
    -- Billboard for Health (only for Survivors)
    local billboard = nil
    local textLabel = nil
    if team == "Survivors" then
        billboard = Instance.new("BillboardGui")
        billboard.Name = "ESPBillboard"
        billboard.Adornee = character.Head
        billboard.Parent = character.Head
        billboard.Size = UDim2.new(2, 0, 1, 0)
        billboard.StudsOffset = Vector3.new(0, 2, 0)
        billboard.AlwaysOnTop = true
        
        textLabel = Instance.new("TextLabel")
        textLabel.Size = UDim2.new(1, 0, 1, 0)
        textLabel.BackgroundTransparency = 1
        textLabel.TextScaled = true
        textLabel.Font = Enum.Font.SourceSansBold
        textLabel.TextColor3 = Color3.new(1, 1, 1)
        textLabel.Parent = billboard
        
        -- Real-time Health Update
        local humanoid = character.Humanoid
        local function UpdateHealth()
            local percent = humanoid.Health / humanoid.MaxHealth
            textLabel.Text = math.floor(percent * 100) .. "%"
            textLabel.TextColor3 = GetHealthColor(percent)
            highlight.FillColor = GetHealthColor(percent)
            highlight.OutlineColor = GetHealthColor(percent)
        end
        UpdateHealth()
        humanoid.HealthChanged:Connect(UpdateHealth)
    end
    
    ESP_ELEMENTS[character] = {Highlight = highlight, Billboard = billboard}
    
    -- Handle Death/Respawn Cleanup
    character.Humanoid.Died:Connect(function()
        if ESP_ELEMENTS[character] then
            if ESP_ELEMENTS[character].Highlight then ESP_ELEMENTS[character].Highlight:Destroy() end
            if ESP_ELEMENTS[character].Billboard then ESP_ELEMENTS[character].Billboard:Destroy() end
            ESP_ELEMENTS[character] = nil
        end
    end)
end

-- Main Update Loop for Distance Scaling & Fading
RunService.Heartbeat:Connect(function()
    if not ESP_ENABLED then return end
    
    local camPos = Camera.CFrame.Position
    
    for character, esp in pairs(ESP_ELEMENTS) do
        if not character or not character.Parent or not esp.Highlight.Parent then
            -- Cleanup invalid
            if esp.Highlight then esp.Highlight:Destroy() end
            if esp.Billboard then esp.Billboard:Destroy() end
            ESP_ELEMENTS[character] = nil
            continue
        end
        
        local root = character:FindFirstChild("HumanoidRootPart")
        if not root then continue end
        
        local distance = (camPos - root.Position).Magnitude
        
        -- Fade Highlight
        local fadeFactor = math.clamp((distance - FADE_START_DISTANCE) / (FADE_END_DISTANCE - FADE_START_DISTANCE), 0, 1)
        esp.Highlight.Enabled = (fadeFactor < 1)
        esp.Highlight.FillTransparency = 0.7 + (0.3 * fadeFactor)  -- From 0.7 to 1
        esp.Highlight.OutlineTransparency = 0.3 + (0.7 * fadeFactor)
        
        -- Health Text (if exists)
        if esp.Billboard then
            esp.Billboard.Enabled = (fadeFactor < 1)
            local scale = math.clamp(1 / (distance * SCALE_FACTOR), 0.1, 1)  -- Min scale 0.1
            esp.Billboard.Size = UDim2.new(2 * scale, 0, 1 * scale, 0)
            
            -- Smooth Interpolation (optional, uses lerp for fading)
            local targetTrans = fadeFactor  -- 0 visible, 1 invisible
            local currentTrans = esp.Billboard:FindFirstChildOfClass("TextLabel").TextTransparency
            esp.Billboard:FindFirstChildOfClass("TextLabel").TextTransparency = math.lerp(currentTrans or 0, targetTrans, 0.1)  -- Smooth lerp
        end
    end
end)

-- Handle New Players
Players.PlayerAdded:Connect(function(player)
    if ESP_ENABLED then
        player.CharacterAdded:Connect(CreateESP)
        if player.Character then
            CreateESP(player.Character)
        end
    end
end)

-- Initial Setup for Existing Players
for _, player in pairs(Players:GetPlayers()) do
    if player \~= LocalPlayer and ESP_ENABLED then
        if player.Character then
            CreateESP(player.Character)
        end
        player.CharacterAdded:Connect(CreateESP)
    end
end

-- Handle Local Player Team Change (if game allows)
LocalPlayer:GetPropertyChangedSignal("Team"):Connect(function()
    -- Re-toggle to refresh
    if ESP_ENABLED then
        ToggleESP()
        ToggleESP()
    end
end)

print("ESP Script Loaded. Use the GUI to toggle.")

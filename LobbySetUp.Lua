local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local characterCells = script.Parent.MainContainer.CharacterGridFrame:GetChildren()
local previewFrame = script.Parent.MainContainer.SelectedCharacterPreviewFrame
local nameLabel = previewFrame:WaitForChild("SelectedNameLabel")
local selectedViewport = previewFrame:WaitForChild("SelectedViewport")
local selectedWorldModel = selectedViewport:WaitForChild("WorldModel")
local readyButton = script.Parent.MainContainer:WaitForChild("ConfirmButton")

local mouse = player:GetMouse()
local camera = workspace.CurrentCamera
local runService = game:GetService("RunService")

camera.CameraType = Enum.CameraType.Scriptable
camera.CFrame = workspace:WaitForChild("JoinCam").CFrame


local defaultCFrame = camera.CFrame
local sensitivity = 0.002
local maxAngle = 5

local connection -- store the RenderStepped connection

local function update()
	local center = Vector2.new(camera.ViewportSize.X/2, camera.ViewportSize.Y/2)
	local offsetX = math.clamp((mouse.X - center.X) * sensitivity, -maxAngle, maxAngle)
	local offsetY = math.clamp((mouse.Y - center.Y) * sensitivity, -maxAngle, maxAngle)
	local sway = CFrame.Angles(math.rad(-offsetY), math.rad(offsetX), 0)
	camera.CFrame = defaultCFrame * sway
end

connection = runService.RenderStepped:Connect(update)


-- Expose resetCamera so other scripts can call it

-- Create and assign camera once for preview
local previewCam = Instance.new("Camera")
previewCam.Parent = selectedViewport
selectedViewport.CurrentCamera = previewCam

local personPlace = workspace:WaitForChild("PersonPlace")
local currentWorldClone = nil
local selectedFighterName = nil -- track which fighter is chosen

-- Helpers
local function ensureAnimator(humanoid)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	return animator
end

local function getAnimIdsFromModel(model)
	local humanoid = model:FindFirstChildWhichIsA("Humanoid")
	if not humanoid then return nil, nil end
	local introValue = humanoid:FindFirstChild("IntroAnimId")
	local idleValue  = humanoid:FindFirstChild("IdleAnimId")
	local introId = (introValue and introValue.Value ~= "") and ("rbxassetid://" .. introValue.Value) or nil
	local idleId  = (idleValue  and idleValue.Value  ~= "") and ("rbxassetid://" .. idleValue.Value)  or nil
	return introId, idleId
end

local function playIntroThenIdle(humanoid, introId, idleId)
	if not humanoid or not introId or not idleId then return end
	ensureAnimator(humanoid)
	local introAnim = Instance.new("Animation")
	introAnim.AnimationId = introId
	local idleAnim = Instance.new("Animation")
	idleAnim.AnimationId = idleId
	local introTrack = humanoid:LoadAnimation(introAnim)
	local idleTrack  = humanoid:LoadAnimation(idleAnim)
	introTrack:Play()
	introTrack.Stopped:Connect(function()
		idleTrack.Looped = true
		idleTrack:Play()
	end)
end

local function resetCamera()
	-- stop lobby sway
	if connection then
		connection:Disconnect()
		connection = nil
	end

	-- switch back to normal follow camera
	camera.CameraType = Enum.CameraType.Custom

	if player.Character then
		local hum = player.Character:WaitForChild("Humanoid")
		camera.CameraSubject = hum
	end
	Players.LocalPlayer.PlayerGui.CharacterSelectionGui.Enabled = false
end

-- Character cell click logic
for _, cell in ipairs(characterCells) do
	if cell:IsA("TextButton") then
		cell.MouseButton1Click:Connect(function()
			nameLabel.Text = cell.Name
			selectedFighterName = cell.Name -- track fighter name

			-- Clear preview
			for _, obj in ipairs(selectedWorldModel:GetChildren()) do
				obj:Destroy()
			end

			-- Remove old world clone
			if currentWorldClone then
				currentWorldClone:Destroy()
				currentWorldClone = nil
			end

			local viewport = cell:FindFirstChild("ViewportFrame")
			if not viewport then return end
			local sourceWorldModel = viewport:FindFirstChild("WorldModel")
			if not sourceWorldModel then return end

			for _, model in ipairs(sourceWorldModel:GetChildren()) do
				local introId, idleId = getAnimIdsFromModel(model)

				-- Preview clone
				local previewClone = model:Clone()
				previewClone.Parent = selectedWorldModel
				local previewHumanoid = previewClone:FindFirstChildWhichIsA("Humanoid")
				if not previewHumanoid then
					previewHumanoid = Instance.new("Humanoid")
					previewHumanoid.Parent = previewClone
				end
				ensureAnimator(previewHumanoid)

				local primary = previewClone.PrimaryPart or previewClone:FindFirstChildWhichIsA("BasePart")
				if primary then
					local offset = Vector3.new(0, 2, 5)
					previewCam.CFrame = CFrame.new(primary.Position + offset, primary.Position)
				end

				if introId and idleId then
					playIntroThenIdle(previewHumanoid, introId, idleId)
				end

				-- World clone (for lobby display only)
				currentWorldClone = model:Clone()
				currentWorldClone.Parent = workspace
				if currentWorldClone.PrimaryPart then
					currentWorldClone:SetPrimaryPartCFrame(CFrame.new(personPlace.Position))
				end
				local worldHumanoid = currentWorldClone:FindFirstChildWhichIsA("Humanoid")
				if not worldHumanoid then
					worldHumanoid = Instance.new("Humanoid")
					worldHumanoid.Parent = currentWorldClone
				end
				ensureAnimator(worldHumanoid)
				if introId and idleId then
					playIntroThenIdle(worldHumanoid, introId, idleId)
				end
			end
		end)
	end
end




local tps = game:GetService("TeleportService")

readyButton.MouseButton1Click:Connect(function()
	game.Lighting.Blur.Size = 50
	if not selectedFighterName then
		warn("No fighter selected!")
		return
	end

	print("Player " .. player.Name .. " selected fighter: " .. selectedFighterName)

	local fightersFolder = ReplicatedStorage:WaitForChild("Fighters")
	local template = fightersFolder:FindFirstChild(selectedFighterName)
	if not template then
		warn("No fighter template found for", selectedFighterName)
		return
	end

	if player.Character then
		player.Character:Destroy()
	end

	local newChar = template:Clone()
	newChar.Name = player.Name
	newChar.Parent = workspace
	player.Character = newChar

	if newChar.PrimaryPart then
		newChar:SetPrimaryPartCFrame(personPlace.CFrame)
	end

	local introId, idleId = getAnimIdsFromModel(newChar)
	local humanoid = newChar:FindFirstChildWhichIsA("Humanoid")
	if humanoid and introId and idleId then
		playIntroThenIdle(humanoid, introId, idleId)
	end

	local function setupAnimate(hum)
		local animator = ensureAnimator(hum)
		local anims = {
			idle = { "rbxassetid://180435571", "rbxassetid://180435792" },
			walk = { "rbxassetid://180426354" },
			run  = { "rbxassetid://180426354" },
			jump = { "rbxassetid://125750702" },
			fall = { "rbxassetid://180436148" },
		}
		local loaded = {}
		for name, ids in pairs(anims) do
			loaded[name] = {}
			for _, id in ipairs(ids) do
				local anim = Instance.new("Animation")
				anim.AnimationId = id
				table.insert(loaded[name], hum:LoadAnimation(anim))
			end
		end
		local function stopAll()
			for _, group in pairs(loaded) do
				for _, track in ipairs(group) do
					track:Stop()
				end
			end
		end
		local function playIdle()
			for _, track in ipairs(loaded.idle) do
				track.Looped = true
				track:Play()
			end
		end
		hum.Running:Connect(function(speed)
			stopAll()
			if speed > 0 then
				for _, track in ipairs(loaded.walk) do
					track.Looped = true
					track:Play()
				end
			else
				playIdle()
			end
		end)
		hum.Jumping:Connect(function()
			stopAll()
			for _, track in ipairs(loaded.jump) do
				track:Play()
			end
		end)
		hum.FreeFalling:Connect(function()
			stopAll()
			for _, track in ipairs(loaded.fall) do
				track:Play()
			end
		end)
		playIdle()
	end

	if humanoid then
		setupAnimate(humanoid)
	end

	resetCamera()


	tps:SetTeleportGui(ScreenGUI)
	ScreenGUI.Enabled = true
	print("ScreenGUI visible is true")
	-- ✅ Teleport to new server
	local location = 136178974656056
	tps:Teleport(location,player)

end)

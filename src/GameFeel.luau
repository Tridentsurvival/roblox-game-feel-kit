--!nonstrict
--[[
	GameFeel: five small effects that make a game feel good to touch.

	local Feel = require(path.to.GameFeel)
	Feel.button(myButton)                     -- grows on hover, squashes on press, bounces back
	Feel.open(myWindow)   Feel.close(myWindow)
	Feel.coins({ from = sellButton, to = coinIcon, label = coinLabel, before = 120, after = 250 })
	Feel.flash(enemyModel)                    -- white flash when something gets hit
	Feel.kick(1)                              -- camera punch, 0.3 = small, 1 = big

	Run it from a LocalScript. MIT licence.
]]

local Feel = {}

--------------------------------------------------------------------------------
-- The numbers. Nothing here touches Roblox, so it can be tested and previewed.
--------------------------------------------------------------------------------
local Numbers = {}
Feel.Numbers = Numbers

-- A spring that can change its goal at any moment and never explodes on a slow frame.
function Numbers.spring(value: number, speed: number, bounce: number)
	return { value = value, goal = value, velocity = 0, speed = speed, damping = 1 - bounce }
end

function Numbers.step(s, dt: number): number
	local w, z = s.speed, math.min(s.damping, 0.999)
	local wd = w * math.sqrt(1 - z * z)
	local offset, decay = s.value - s.goal, math.exp(-z * w * dt)
	local c, n = math.cos(wd * dt), math.sin(wd * dt)
	local k = (s.velocity + z * w * offset) / wd
	s.value = s.goal + decay * (offset * c + k * n)
	s.velocity = decay * (k * wd * c - offset * wd * n) - z * w * decay * (offset * c + k * n)
	return s.value
end

function Numbers.resting(s): boolean
	return math.abs(s.value - s.goal) < 0.001 and math.abs(s.velocity) < 0.02
end

-- Button sizes
Numbers.button = { hover = 1.06, press = 0.9, speed = 38, bounce = 0.55 }
-- Window: starts at this size, then springs to 1
Numbers.window = { from = 0.72, speed = 24, bounce = 0.42, fade = 0.1, closeTime = 0.12, closeTo = 0.86 }

-- Where coin number i of n is at time t. Returns x, y, size, done.
-- First it pops out of the source, hangs for a moment, then it is pulled to the counter.
Numbers.coin = { out = 0.28, wait = 0.06, fly = 0.42, gap = 0.045, spread = 90 }
function Numbers.coinAt(i: number, n: number, t: number, fromX: number, fromY: number, toX: number, toY: number, spread: number?)
	local c = Numbers.coin
	local born = 0.012 * (i - 1)
	local leave = born + c.out + c.wait + c.gap * (i - 1)
	if t < born then return fromX, fromY, 0, false end
	local angle = (i * 2.39996) + 0.6 -- golden angle: looks random, never clumps
	local reach = (spread or c.spread) * (0.45 + 0.55 * ((i * 0.618) % 1))
	local outX, outY = fromX + math.cos(angle) * reach, fromY + math.sin(angle) * reach * 0.8
	if t < leave then
		local u = math.min((t - born) / c.out, 1)
		local e = 1 - (1 - u) ^ 3
		local drift = math.max(0, t - born - c.out) * 22
		return fromX + (outX - fromX) * e, fromY + (outY - fromY) * e + drift, math.min(1, u * 3), false
	end
	local u = math.min((t - leave) / c.fly, 1)
	local e = u * u * (0.55 + 0.45 * u)
	local startY = outY + (leave - born - c.out) * 22
	-- bend the path a little, always to the outside of the burst
	local bend = math.sin(u * math.pi) * reach * 0.45
	local x = outX + (toX - outX) * e + math.cos(angle) * bend
	local y = startY + (toY - startY) * e + math.sin(angle) * bend * 0.5
	return x, y, 1 - 0.35 * e, u >= 1
end

function Numbers.coinArrives(i: number): number
	local c = Numbers.coin
	return 0.012 * (i - 1) + c.out + c.wait + c.gap * (i - 1) + c.fly
end

-- How see-through the flash is: 0 = solid white, 1 = gone
function Numbers.flashAt(t: number, hold: number, fade: number): number
	if t <= hold then return 0.05 end
	local u = math.min((t - hold) / fade, 1)
	return 0.05 + 0.95 * (1 - (1 - u) ^ 2)
end

-- Camera punch: degrees up, degrees sideways, zoom. Never tilts the camera to the side.
function Numbers.kickAt(t: number, strength: number): (number, number, number)
	local fade = math.exp(-8.5 * t)
	local up = strength * 1.5 * fade * math.cos(t * 62)
	local side = strength * 0.55 * fade * math.sin(t * 47 + 0.4)
	local zoom = -strength * 7 * math.exp(-11 * t) * math.cos(t * 16)
	return up, side, zoom
end
Numbers.kickLength = 0.7

--------------------------------------------------------------------------------
-- The effects
--------------------------------------------------------------------------------
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local function scaleOf(gui)
	local scale = gui:FindFirstChild("FeelScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Name = "FeelScale"
		scale.Parent = gui
	end
	return scale
end

-- Runs the spring only while it moves, so 100 quiet buttons cost nothing.
local function drive(spring, apply)
	local connection
	local function stop()
		if connection then connection:Disconnect() connection = nil end
	end
	return function()
		if connection then return end
		connection = RunService.RenderStepped:Connect(function(dt)
			apply(Numbers.step(spring, dt))
			if Numbers.resting(spring) then
				apply(spring.goal)
				stop()
			end
		end)
	end, stop
end

-- Shrinking a button also shrinks the part you can click. If your players miss clicks at the edge,
-- make the button itself see-through and pass the picture inside it: Feel.button(button, picture)
function Feel.button(button, picture)
	local n = Numbers.button
	local scale = scaleOf(picture or button)
	local spring = Numbers.spring(1, n.speed, n.bounce)
	local wake, stop = drive(spring, function(v) scale.Scale = v end)
	local over, down = false, false
	local function update()
		spring.goal = if down then n.press elseif over then n.hover else 1
		wake()
	end
	local connections = {
		button.MouseEnter:Connect(function() over = true update() end),
		button.MouseLeave:Connect(function() over, down = false, false update() end),
		button.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				down = true
				update()
			end
		end),
		button.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				down = false
				if input.UserInputType == Enum.UserInputType.Touch then over = false end
				update()
			end
		end),
	}
	return function() -- call this to take the effect off
		for _, c in connections do c:Disconnect() end
		stop()
		scale.Scale = 1
	end
end

-- Put a CanvasGroup in for a soft fade as well. A normal Frame only pops.
local moves = {} -- which move a window is busy with
function Feel.open(window)
	local n = Numbers.window
	local scale = scaleOf(window)
	local id = {}
	moves[window] = id
	local spring = Numbers.spring(n.from, n.speed, n.bounce)
	spring.goal = 1
	scale.Scale = n.from
	window.Visible = true
	if window:IsA("CanvasGroup") then
		window.GroupTransparency = 1
		TweenService:Create(window, TweenInfo.new(n.fade), { GroupTransparency = 0 }):Play()
	end
	local connection
	connection = RunService.RenderStepped:Connect(function(dt)
		if moves[window] ~= id then connection:Disconnect() return end
		scale.Scale = Numbers.step(spring, dt)
		if Numbers.resting(spring) then
			scale.Scale = 1
			moves[window] = nil
			connection:Disconnect()
		end
	end)
end

function Feel.close(window)
	local n = Numbers.window
	local scale = scaleOf(window)
	local id = {}
	moves[window] = id
	local info = TweenInfo.new(n.closeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	if window:IsA("CanvasGroup") then TweenService:Create(window, info, { GroupTransparency = 1 }):Play() end
	local tween = TweenService:Create(scale, info, { Scale = n.closeTo })
	tween.Completed:Connect(function()
		if moves[window] ~= id then return end -- it was opened again in the meantime
		window.Visible = false
		scale.Scale = 1
		moves[window] = nil
	end)
	tween:Play()
end

local counting = {} -- the newest Feel.coins of each label. Only that one writes the number
local function short(n) return tostring(math.floor(n + 0.5)) end

-- o.from, o.to: GuiObjects. o.label: TextLabel that counts from o.before to o.after.
-- Optional: o.image (a coin picture), o.count, o.size, o.format, o.onCoin, o.onDone
function Feel.coins(o)
	local count = math.clamp(math.floor(o.count or 10), 1, 30)
	local screen = Instance.new("ScreenGui")
	screen.Name = "FeelCoins"
	screen.DisplayOrder = 1000
	screen.ScreenInsets = Enum.ScreenInsets.None
	screen.ResetOnSpawn = false
	screen.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	local size = o.size or 34
	local coins = {}
	for i = 1, count do
		local coin = Instance.new("ImageLabel")
		coin.AnchorPoint = Vector2.new(0.5, 0.5)
		coin.Size = UDim2.fromOffset(size, size)
		coin.BackgroundTransparency = if o.image then 1 else 0
		coin.Image = o.image or ""
		coin.BackgroundColor3 = Color3.fromRGB(247, 197, 72)
		if not o.image then
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(1, 0)
			corner.Parent = coin
			local edge = Instance.new("UIStroke")
			edge.Color = Color3.fromRGB(193, 124, 36)
			edge.Thickness = math.max(2, size / 11)
			edge.Parent = coin
		end
		coin.Visible = false
		coin.Parent = screen
		coins[i] = coin
	end
	local function middle(gui) -- measured on the same screen as the coins, so the top bar does not matter
		return gui.AbsolutePosition + gui.AbsoluteSize / 2 - screen.AbsolutePosition
	end
	local from = middle(o.from)
	local punch = Numbers.spring(1, 34, 0.6)
	local scale = o.label and scaleOf(o.label)
	local format = o.format or short
	local time, landed, shown = 0, 0, o.before or 0
	local id = {}
	if o.label then counting[o.label] = id end
	local function mine() return o.label and counting[o.label] == id end
	local connection
	connection = RunService.RenderStepped:Connect(function(dt)
		time += dt
		local to = middle(o.to)
		for i, coin in coins do
			if coin then
				local x, y, s, done = Numbers.coinAt(i, count, time, from.X, from.Y, to.X, to.Y, o.spread)
				coin.Visible = s > 0
				coin.Position = UDim2.fromOffset(x, y)
				coin.Size = UDim2.fromOffset(size * s, size * s)
				if done then
					coin:Destroy()
					coins[i] = false
					landed += 1
					punch.velocity = math.min(punch.velocity + 5, 8)
					if o.onCoin then o.onCoin(landed, count) end
				end
			end
		end
		if mine() then
			local goal = (o.before or 0) + ((o.after or 0) - (o.before or 0)) * landed / count
			shown += (goal - shown) * (1 - math.exp(-22 * dt))
			o.label.Text = format(shown)
			scale.Scale = Numbers.step(punch, dt)
		end
		if landed == count and (not mine() or Numbers.resting(punch)) then
			if mine() then
				o.label.Text = format(o.after or 0)
				scale.Scale = 1
				counting[o.label] = nil
			end
			connection:Disconnect()
			screen:Destroy()
			if o.onDone then o.onDone() end
		end
	end)
end

-- Roblox shows a limited number of Highlights at once, so one model only ever has one.
function Feel.flash(model, options)
	local o = options or {}
	local hold, fade = o.hold or 0.06, o.fade or 0.16
	local old = model:FindFirstChild("FeelFlash")
	if old then old:Destroy() end
	local light = Instance.new("Highlight")
	light.Name = "FeelFlash"
	light.FillColor = o.color or Color3.new(1, 1, 1)
	light.OutlineTransparency = 1
	light.DepthMode = Enum.HighlightDepthMode.Occluded
	light.FillTransparency = 0.05
	light.Adornee = model
	light.Parent = model
	local time, connection = 0, nil
	connection = RunService.RenderStepped:Connect(function(dt)
		time += dt
		if not light.Parent or time >= hold + fade then
			connection:Disconnect()
			light:Destroy()
			return
		end
		light.FillTransparency = Numbers.flashAt(time, hold, fade)
	end)
end

local kicks, bound = {}, false
local lastTurn, lastCFrame, lastZoom, lastView = nil, nil, 0, nil

-- Roblox aims the next picture from where the camera looks now. So we take our own shake
-- away first, or every kick would leave the aim a little bit off.
local function undoKick()
	local camera = workspace.CurrentCamera
	if lastTurn and camera.CFrame:FuzzyEq(lastCFrame, 1e-3) then camera.CFrame *= lastTurn:Inverse() end
	-- If your own code changed the zoom in the meantime, that one counts.
	if lastView and math.abs(camera.FieldOfView - lastView) < 1e-3 then camera.FieldOfView -= lastZoom end
	lastTurn, lastView, lastZoom = nil, nil, 0
end

local function applyKicks(dt: number)
	local camera = workspace.CurrentCamera
	local up, side, zoom = 0, 0, 0
	for i = #kicks, 1, -1 do
		local k = kicks[i]
		k.time += dt
		if k.time > Numbers.kickLength then
			table.remove(kicks, i)
		else
			local a, b, c = Numbers.kickAt(k.time, k.strength)
			up += a
			side += b
			zoom += c
		end
	end
	if #kicks == 0 then
		bound = false
		RunService:UnbindFromRenderStep("FeelUndo")
		RunService:UnbindFromRenderStep("FeelKick")
		return
	end
	lastTurn = CFrame.fromEulerAnglesYXZ(math.rad(up), math.rad(side), 0)
	camera.CFrame *= lastTurn
	lastCFrame = camera.CFrame
	local before = camera.FieldOfView
	camera.FieldOfView = before + zoom
	lastView = camera.FieldOfView
	lastZoom = lastView - before
end

function Feel.kick(strength: number?)
	table.insert(kicks, { time = 0, strength = math.clamp(strength or 0.5, 0, 2) })
	if #kicks > 4 then table.remove(kicks, 1) end -- many hits at once must not make people sick
	if bound then return end
	bound = true
	RunService:BindToRenderStep("FeelUndo", Enum.RenderPriority.Camera.Value - 1, undoKick)
	RunService:BindToRenderStep("FeelKick", Enum.RenderPriority.Camera.Value + 1, applyKicks)
end

return Feel

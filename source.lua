-- LUME + FORGE Era 2 (all Era 2 features, Home tab removed). Paste and execute.
local ok, err = xpcall(function()
local genv0 = (getgenv and getgenv()) or _G
if genv0.LUMEHub and genv0.LUMEHub.Unload then pcall(genv0.LUMEHub.Unload) end
local LUME = (function()
--[[
	LUME UI Library v3.0.0   (original code)

	local LUME   = loadstring(game:HttpGet("YOUR_RAW_URL"))()
	local Window = LUME:CreateWindow({ Name = "LUME", Version = "v3.0" })
	local Tab    = Window:CreateTab("Main")

	The library ships with NO built-in features - only the UI. Add your own:

	Tab:CreateSection(name)
	Tab:CreateDivider()
	Tab:CreateLabel(text)                       -> :Set(text)
	Tab:CreateParagraph({Title, Content})       -> :Set(title, content)
	Tab:CreateButton({Name, Callback})
	Tab:CreateToggle({Name, Default, Flag, Callback})                              -> :Set :Get
	Tab:CreateSlider({Name, Min, Max, Default, Increment, Suffix, Flag, Callback}) -> :Set :Get
	Tab:CreateInput({Name, Placeholder, Default, Flag, RemoveTextAfterFocusLost, Callback}) -> :Set :Get
	Tab:CreateDropdown({Name, Options, Default, Multi, Flag, Callback})            -> :Set :Get :Refresh
	Tab:CreateKeybind({Name, Default, Flag, Callback})                             -> :Set :Get
	LUME:Notify({Title, Content, Duration, Type = "info"|"success"|"warning"|"error"})
	Window:Toggle() / Window:Minimize() / Window:Destroy()
	LUME.Flags.<FlagName>

	Floating pill (logo + FPS + ping + players): tap the logo to open/close the
	window, tap "Players" for the server list (name, @username, Teleport, Spectate).

	CreateWindow options
	  Name, Version, ToggleKey,
	  Logo (asset id), LogoColor (tint), LogoBackground (badge fill),
	  LoadingScreen (true/false), LoadingTime (seconds), LoadingSubtitle,
	  Pill (true/false), Blur (true/false), BlurSize, AutoBackground (true/false, default false),
	  Theme = { Background, Light, Accent, OnAccent, Text, Muted, Good, Warn, Bad, ... }

	BACKGROUND / LOGO BLENDING
	  Theme.Background is the ONE colour every surface is derived from (window,
	  pill, panels, loader, logo badge). Set it to your logo's background colour
	  and everything blends. The window header and pill fade from Theme.Light
	  (white, behind the logo) to the Background. Set AutoBackground = true to sample
	  the logo's corner colour instead (needs EditableImage; bright logos are ignored).
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local Stats = game:GetService("Stats")

local LUME = {
	Version = "3.0.0",
	LogoId = 108083772894183,
	Flags = {},
}

--------------------------------------------------------------------- design tokens
local WHITE = Color3.fromRGB(255, 255, 255)
local BLACK = Color3.fromRGB(0, 0, 0)
local NSK = NumberSequenceKeypoint.new

local function mix(a, b, x)
	return a:Lerp(b, x)
end

-- Background is the single colour every surface is derived from.
local DefaultTheme = {
	Background = Color3.fromRGB(8, 8, 10),
	Text = WHITE,
	Muted = Color3.fromRGB(150, 150, 156),
	Accent = Color3.fromRGB(235, 235, 235),
	OnAccent = BLACK,
	Good = Color3.fromRGB(95, 220, 130),
	Warn = Color3.fromRGB(240, 190, 80),
	Bad = Color3.fromRGB(240, 90, 90),
}

local function resolveTheme(user, sampledBackground)
	local t = {}
	for k, v in pairs(DefaultTheme) do
		t[k] = v
	end
	if sampledBackground then
		t.Background = sampledBackground
	end
	for k, v in pairs(user or {}) do
		t[k] = v
	end
	local bg = t.Background
	t.BackgroundTop = t.BackgroundTop or bg
	t.BackgroundBottom = t.BackgroundBottom or mix(bg, WHITE, 0.13)
	t.Primary = t.Primary or mix(bg, WHITE, 0.045)
	t.Row = t.Row or mix(bg, WHITE, 0.06)
	t.Button = t.Button or mix(bg, WHITE, 0.10)
	t.Hover = t.Hover or mix(bg, WHITE, 0.17)
	t.Track = t.Track or mix(bg, WHITE, 0.16)
	t.Notification = t.Notification or mix(bg, WHITE, 0.05)
	t.Light = t.Light or Color3.fromRGB(246, 246, 248)
	return t
end

-- outline gradient follows the theme (Accent -> Background -> Accent)
local function strokeSequence()
	local t = LUME._theme or DefaultTheme
	local a, bg = t.Accent, t.Background
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, a),
		ColorSequenceKeypoint.new(0.33, mix(a, bg, 0.55)),
		ColorSequenceKeypoint.new(0.66, bg),
		ColorSequenceKeypoint.new(1, a),
	})
end

local FONT = Enum.Font.GothamMedium
local FONT_BOLD = Enum.Font.GothamBold
local RADIUS = 4
local Back, Quint, Sine, Cubic = Enum.EasingStyle.Back, Enum.EasingStyle.Quint, Enum.EasingStyle.Sine, Enum.EasingStyle.Cubic

--------------------------------------------------------------------- helpers
local function new(class, props, children)
	local inst = Instance.new(class)
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
		end
	end
	for _, c in ipairs(children or {}) do
		c.Parent = inst
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function tween(obj, time, props, style, dir)
	local tw = TweenService:Create(
		obj,
		TweenInfo.new(time or 0.2, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		props
	)
	tw:Play()
	return tw
end

local function corner(parent, radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius or RADIUS), Parent = parent })
end

local function padding(parent, l, t, r, b)
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, l or 0),
		PaddingTop = UDim.new(0, t or 0),
		PaddingRight = UDim.new(0, r or 0),
		PaddingBottom = UDim.new(0, b or 0),
		Parent = parent,
	})
end

local function gradientStroke(parent, thickness, transparency, registry)
	local s = new("UIStroke", {
		Color = WHITE,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
	local g = new("UIGradient", { Color = strokeSequence(), Parent = s })
	if registry then
		table.insert(registry, g)
	end
	return s, g
end

local function text(props)
	local p = {
		BackgroundTransparency = 1,
		Font = FONT,
		TextSize = 14,
		TextColor3 = WHITE,
		TextXAlignment = Enum.TextXAlignment.Left,
		BorderSizePixel = 0,
	}
	for k, v in pairs(props) do
		p[k] = v
	end
	return new("TextLabel", p)
end

local function safe(cb, ...)
	if type(cb) ~= "function" then
		return
	end
	local ok, err = pcall(cb, ...)
	if not ok then
		warn("[LUME] callback error: " .. tostring(err))
	end
end

local function protectParent(gui)
	local ok = pcall(function()
		if gethui then
			gui.Parent = gethui()
		elseif syn and syn.protect_gui then
			syn.protect_gui(gui)
			gui.Parent = CoreGui
		else
			gui.Parent = CoreGui
		end
	end)
	if not ok or not gui.Parent then
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	end
end

local function isPointer(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

local function isMove(input)
	return input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch
end

local function makeDraggable(handle, target, track)
	local state = { Dragged = false }
	local dragging, startInput, startPos = false, nil, nil
	handle.InputBegan:Connect(function(input)
		if isPointer(input) then
			dragging = true
			state.Dragged = false
			startInput = input.Position
			startPos = target.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)
	local conn = UserInputService.InputChanged:Connect(function(input)
		if dragging and isMove(input) then
			local d = input.Position - startInput
			if d.Magnitude > 5 then
				state.Dragged = true
			end
			if state.Dragged then
				target.Position = UDim2.new(
					startPos.X.Scale, startPos.X.Offset + d.X,
					startPos.Y.Scale, startPos.Y.Offset + d.Y
				)
			end
		end
	end)
	if track then
		track(conn)
	end
	return state
end

local function ripple(frame, trigger)
	frame.ClipsDescendants = true
	trigger.MouseButton1Down:Connect(function()
		local r = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(0, 0),
			BackgroundColor3 = WHITE,
			BackgroundTransparency = 0.8,
			BorderSizePixel = 0,
			Active = false,
			ZIndex = frame.ZIndex + 5,
			Parent = frame,
		})
		corner(r, 999)
		local big = math.max(frame.AbsoluteSize.X, frame.AbsoluteSize.Y) * 1.6
		local tw = tween(r, 0.45, { Size = UDim2.fromOffset(big, big), BackgroundTransparency = 1 })
		tw.Completed:Connect(function()
			r:Destroy()
		end)
	end)
end

-- squish-on-press with a springy release
local function pressable(frame, hit, amount)
	local sc = frame:FindFirstChildOfClass("UIScale") or new("UIScale", { Parent = frame })
	hit.MouseButton1Down:Connect(function()
		tween(sc, 0.1, { Scale = amount or 0.975 })
	end)
	local function release()
		tween(sc, 0.4, { Scale = 1 }, Back)
	end
	hit.MouseButton1Up:Connect(release)
	hit.MouseLeave:Connect(release)
end

--------------------------------------------------------------------- logo
-- Best effort: read the logo's corner colour so the UI background can match it.
-- Needs EditableImage support; returns nil when unavailable. Bright logos are
-- ignored so the UI never turns light.
local function sampleLogoBackground(logoId)
	local ok, color = pcall(function()
		local id = tonumber((tostring(logoId):gsub("%D", "")))
		local img = game:GetService("AssetService"):CreateEditableImageAsync(Content.fromAssetId(id))
		local size = img.Size
		local pts = {
			Vector2.new(2, 2),
			Vector2.new(size.X - 3, 2),
			Vector2.new(2, size.Y - 3),
			Vector2.new(size.X - 3, size.Y - 3),
		}
		local r, g, b, n = 0, 0, 0, 0
		for _, p in ipairs(pts) do
			local px
			local okB, buf = pcall(function()
				return img:ReadPixelsBuffer(p, Vector2.new(1, 1))
			end)
			if okB and buf then
				px = { buffer.readu8(buf, 0) / 255, buffer.readu8(buf, 1) / 255, buffer.readu8(buf, 2) / 255, buffer.readu8(buf, 3) / 255 }
			else
				px = img:ReadPixels(p, Vector2.new(1, 1))
			end
			if px and px[4] and px[4] > 0.5 then
				r += px[1]
				g += px[2]
				b += px[3]
				n += 1
			end
		end
		pcall(function()
			img:Destroy()
		end)
		if n == 0 then
			return nil
		end
		local c = Color3.new(r / n, g / n, b / n)
		if 0.299 * c.R + 0.587 * c.G + 0.114 * c.B > 0.35 then
			return nil
		end
		return c
	end)
	return ok and color or nil
end

-- Round logo badge. Filled with the theme Background (or LogoBackground) so the
-- logo sits flush on the UI. A letter shows until the image loads. The id is
-- resolved several ways, because a Decal-type id will not draw as an image:
-- direct id, the Decal's real texture (via GetObjects), then the thumbnail.
local function makeLogo(parent, size, logoId, tint, fill, registry, withRing)
	local t = LUME._theme or DefaultTheme
	local badge = new("Frame", {
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = fill or t.LogoBackground or WHITE,
		BorderSizePixel = 0,
		Parent = parent,
	})
	corner(badge, 999)
	if withRing then
		gradientStroke(badge, 1.5, 0.1, registry)
	end
	local sc = new("UIScale", { Parent = badge })

	local mono = text({
		Text = "L",
		Font = FONT_BOLD,
		TextSize = math.floor(size * 0.55),
		TextColor3 = Color3.fromRGB(15, 15, 15),
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = badge,
	})
	local img = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Crop,
		ImageTransparency = 1,
		ImageColor3 = tint or WHITE,
		ZIndex = 2,
		Parent = badge,
	})
	corner(img, 999)

	local function show()
		tween(img, 0.4, { ImageTransparency = 0 })
		mono.Visible = false
	end
	-- true once `src` actually loaded into the image label
	local function tryLoad(src)
		if not img.Parent then
			return false
		end
		img.Image = src
		local ok = false
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync({ img }, function(_, status)
				if status == Enum.AssetFetchStatus.Success then
					ok = true
				end
			end)
		end)
		if ok or img.IsLoaded then
			return true
		end
		local t0 = tick()
		while tick() - t0 < 2.5 and img.Parent do
			if img.IsLoaded then
				return true
			end
			task.wait(0.1)
		end
		return false
	end

	local idStr = tostring(logoId):gsub("%D", "")
	task.spawn(function()
		local sources = {}
		if type(logoId) == "string" and logoId:find("^rbx") then
			table.insert(sources, logoId)
		else
			table.insert(sources, "rbxassetid://" .. idStr)
			-- Decal ids: ask the engine for the real texture
			pcall(function()
				local objs = game:GetObjects("rbxassetid://" .. idStr)
				local o = objs and objs[1]
				if o then
					local tex = (o:IsA("Decal") or o:IsA("Texture")) and o.Texture
						or (o:IsA("ImageLabel") or o:IsA("ImageButton")) and o.Image
						or nil
					if tex and tex ~= "" then
						table.insert(sources, tex)
					end
				end
			end)
			table.insert(sources, "rbxthumb://type=Asset&id=" .. idStr .. "&w=420&h=420")
		end
		for _, src in ipairs(sources) do
			if tryLoad(src) then
				show()
				return
			end
		end
	end)
	return badge, sc
end

--------------------------------------------------------------------- notifications
local function esc(s)
	s = tostring(s)
	s = s:gsub("&", "&amp;")
	s = s:gsub("<", "&lt;")
	s = s:gsub(">", "&gt;")
	return s
end

function LUME:Notify(opts)
	opts = type(opts) == "table" and opts or { Content = tostring(opts) }
	local holder, t = self._holder, self._theme
	if not holder or not holder.Parent then
		return
	end
	local duration = opts.Duration or 4
	local kind = string.lower(tostring(opts.Type or "info"))
	local tone = kind == "success" and t.Good or kind == "warning" and t.Warn or kind == "error" and t.Bad or t.Accent
	local toneRgb = string.format("rgb(%d,%d,%d)", math.floor(tone.R * 255 + 0.5), math.floor(tone.G * 255 + 0.5), math.floor(tone.B * 255 + 0.5))

	local wrap = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = holder,
	})
	local card = new("CanvasGroup", {
		Size = UDim2.new(1, 0, 0, 0),
		Position = UDim2.fromOffset(-320, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = t.Notification,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		Parent = wrap,
	})
	corner(card, RADIUS)
	local stroke = new("UIStroke", {
		Color = tone,
		Thickness = 1,
		Transparency = 0.55,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = card,
	})
	padding(card, 12, 9, 12, 0)
	new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder, Parent = card })
	text({
		Text = string.format('<font color="%s">●</font>  %s', toneRgb, esc(opts.Title or "LUME")),
		RichText = true,
		Font = FONT_BOLD,
		TextSize = 14,
		TextColor3 = t.Text,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		LayoutOrder = 1,
		Parent = card,
	})
	if opts.Content then
		text({
			Text = opts.Content,
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextColor3 = t.Muted,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextWrapped = true,
			LayoutOrder = 2,
			Parent = card,
		})
	end
	local barHolder = new("Frame", {
		Size = UDim2.new(1, 24, 0, 11),
		BackgroundTransparency = 1,
		LayoutOrder = 3,
		Parent = card,
	})
	local bar = new("Frame", {
		Size = UDim2.new(1, -24, 0, 2),
		Position = UDim2.fromOffset(0, 7),
		BackgroundColor3 = tone,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Parent = barHolder,
	})
	corner(bar, 1)

	tween(card, 0.5, { Position = UDim2.fromOffset(0, 0), GroupTransparency = 0 }, Back)
	tween(stroke, 0.9, { Transparency = 0.85 })
	tween(bar, duration, { Size = UDim2.new(0, 0, 0, 2) }, Enum.EasingStyle.Linear)
	task.delay(duration, function()
		if card.Parent then
			tween(card, 0.35, { Position = UDim2.fromOffset(-320, 0), GroupTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.wait(0.4)
			wrap:Destroy()
		end
	end)
end

--------------------------------------------------------------------- tab elements
local TabMT = {}
TabMT.__index = TabMT

local function place(tab, inst)
	tab._order += 1
	inst.LayoutOrder = tab._order
end

local function newElement(tab, height)
	local f = new("Frame", {
		Size = UDim2.new(1, 0, 0, height or 40),
		BackgroundColor3 = tab.Theme.Primary,
		BorderSizePixel = 0,
		Parent = tab.Page,
	})
	corner(f, RADIUS)
	new("UIScale", { Name = "Entrance", Parent = f })
	new("UIStroke", {
		Name = "ElementStroke",
		Color = WHITE,
		Transparency = 0.9,
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = f,
	})
	place(tab, f)
	return f
end

local function hoverable(frame, hit, t)
	local stroke = frame:FindFirstChild("ElementStroke")
	hit.MouseEnter:Connect(function()
		tween(frame, 0.2, { BackgroundColor3 = t.Button })
		if stroke then
			tween(stroke, 0.2, { Transparency = 0.55, Color = t.Accent })
		end
	end)
	hit.MouseLeave:Connect(function()
		tween(frame, 0.2, { BackgroundColor3 = t.Primary })
		if stroke then
			tween(stroke, 0.2, { Transparency = 0.9, Color = WHITE })
		end
	end)
end

local function setFlag(o, value)
	if o.Flag then
		LUME.Flags[o.Flag] = value
	end
end

function TabMT:CreateSection(name)
	local lbl = text({
		Text = string.upper(tostring(name)),
		Font = FONT_BOLD,
		TextSize = 11,
		TextColor3 = self.Theme.Muted,
		Size = UDim2.new(1, 0, 0, 20),
		Parent = self.Page,
	})
	padding(lbl, 2, 4, 0, 0)
	place(self, lbl)
end

function TabMT:CreateLabel(content)
	local f = newElement(self, 34)
	local lbl = text({
		Text = tostring(content),
		Font = Enum.Font.Gotham,
		TextColor3 = self.Theme.Text,
		Size = UDim2.new(1, -24, 1, 0),
		Position = UDim2.fromOffset(12, 0),
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = f,
	})
	return {
		Set = function(_, v)
			lbl.Text = tostring(v)
		end,
		Destroy = function()
			f:Destroy()
		end,
	}
end

function TabMT:CreateParagraph(o)
	local t = self.Theme
	local f = newElement(self, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	padding(f, 12, 9, 12, 9)
	new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder, Parent = f })
	local title = text({
		Text = o.Title or "",
		Font = FONT_BOLD,
		TextColor3 = t.Text,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		LayoutOrder = 1,
		Parent = f,
	})
	local body = text({
		Text = o.Content or "",
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = t.Muted,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		LayoutOrder = 2,
		Parent = f,
	})
	return {
		Set = function(_, ttl, c)
			title.Text = ttl or title.Text
			body.Text = c or body.Text
		end,
		Destroy = function()
			f:Destroy()
		end,
	}
end

function TabMT:CreateButton(o)
	local t = self.Theme
	local f = newElement(self, 36)
	text({
		Text = o.Name or "Button",
		Font = FONT_BOLD,
		TextColor3 = t.Text,
		Size = UDim2.new(1, -44, 1, 0),
		Position = UDim2.fromOffset(12, 0),
		Parent = f,
	})
	local chev = text({
		Text = "›",
		Font = FONT_BOLD,
		TextSize = 20,
		TextColor3 = t.Muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.fromOffset(20, 36),
		Position = UDim2.new(1, -30, 0, 0),
		Parent = f,
	})
	local hit = new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 3,
		Parent = f,
	})
	hoverable(f, hit, t)
	ripple(f, hit)
	pressable(f, hit)
	hit.MouseEnter:Connect(function()
		tween(chev, 0.25, { Position = UDim2.new(1, -24, 0, 0), TextColor3 = t.Text })
	end)
	hit.MouseLeave:Connect(function()
		tween(chev, 0.25, { Position = UDim2.new(1, -30, 0, 0), TextColor3 = t.Muted })
	end)
	hit.Activated:Connect(function()
		safe(o.Callback)
	end)
	return {
		Destroy = function()
			f:Destroy()
		end,
	}
end

function TabMT:CreateDivider()
	local f = new("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		Parent = self.Page,
	})
	place(self, f)
	return {
		Destroy = function()
			f:Destroy()
		end,
	}
end

function TabMT:CreateToggle(o)
	local t = self.Theme
	local state = o.Default and true or false
	local f = newElement(self, 40)
	text({
		Text = o.Name or "Toggle",
		Font = FONT_BOLD,
		TextColor3 = t.Text,
		Size = UDim2.new(1, -76, 1, 0),
		Position = UDim2.fromOffset(12, 0),
		Parent = f,
	})
	local track = new("Frame", {
		Size = UDim2.fromOffset(38, 20),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		BackgroundColor3 = t.Track,
		BorderSizePixel = 0,
		Parent = f,
	})
	corner(track, 10)
	local trackStroke = new("UIStroke", {
		Color = WHITE,
		Transparency = 0.85,
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = track,
	})
	local knob = new("Frame", {
		Size = UDim2.fromOffset(14, 14),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		BackgroundColor3 = t.Muted,
		BorderSizePixel = 0,
		Parent = track,
	})
	corner(knob, 7)
	local knobScale = new("UIScale", { Parent = knob })
	local hit = new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 3,
		Parent = f,
	})
	hoverable(f, hit, t)
	pressable(f, hit, 0.985)

	local obj = {}
	local function set(v, silent)
		local changed = state ~= (v and true or false)
		state = v and true or false
		tween(track, 0.3, { BackgroundColor3 = state and t.Accent or t.Track }, Quint)
		tween(trackStroke, 0.3, { Transparency = state and 1 or 0.85 })
		tween(knob, 0.4, {
			Position = state and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
			BackgroundColor3 = state and t.OnAccent or t.Muted,
		}, Back)
		if changed and not silent then
			knobScale.Scale = 0.7
			tween(knobScale, 0.5, { Scale = 1 }, Back)
		end
		setFlag(o, state)
		if not silent then
			safe(o.Callback, state)
		end
	end
	hit.Activated:Connect(function()
		set(not state)
	end)
	set(state, true)
	if o.Default then
		safe(o.Callback, state)
	end

	function obj:Set(v)
		set(v)
	end
	function obj:Get()
		return state
	end
	function obj:Destroy()
		f:Destroy()
	end
	return obj
end

function TabMT:CreateSlider(o)
	local t = self.Theme
	local min, max = o.Min or 0, o.Max or 100
	local inc = o.Increment or 1
	local value = math.clamp(o.Default or min, min, max)
	local f = newElement(self, 52)
	text({
		Text = o.Name or "Slider",
		Font = FONT_BOLD,
		TextColor3 = t.Text,
		Size = UDim2.new(1, -100, 0, 18),
		Position = UDim2.fromOffset(12, 7),
		Parent = f,
	})
	local valueLabel = text({
		Text = "",
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = t.Muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.new(0, 90, 0, 18),
		Position = UDim2.new(1, -102, 0, 7),
		Parent = f,
	})
	local track = new("Frame", {
		Size = UDim2.new(1, -24, 0, 4),
		Position = UDim2.fromOffset(12, 35),
		BackgroundColor3 = t.Track,
		BorderSizePixel = 0,
		Parent = f,
	})
	corner(track, 2)
	local fill = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = t.Accent,
		BorderSizePixel = 0,
		Parent = track,
	})
	corner(fill, 2)
	local ball = new("Frame", {
		Size = UDim2.fromOffset(12, 12),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		BackgroundColor3 = t.Accent,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = track,
	})
	corner(ball, 6)
	local ballGlow = new("UIStroke", {
		Color = t.Accent,
		Thickness = 3,
		Transparency = 0.75,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = ball,
	})
	local ballScale = new("UIScale", { Parent = ball })
	local hit = new("TextButton", {
		Size = UDim2.new(1, -24, 0, 26),
		Position = UDim2.fromOffset(12, 24),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 3,
		Parent = f,
	})
	hoverable(f, hit, t)

	local obj = {}
	local function set(v, silent)
		v = math.clamp(math.floor((v - min) / inc + 0.5) * inc + min, min, max)
		v = tonumber(string.format("%.4f", v))
		value = v
		local alpha = (max == min) and 0 or (v - min) / (max - min)
		tween(fill, 0.1, { Size = UDim2.fromScale(alpha, 1) })
		tween(ball, 0.1, { Position = UDim2.fromScale(alpha, 0.5) })
		valueLabel.Text = tostring(v) .. (o.Suffix or "")
		setFlag(o, v)
		if not silent then
			safe(o.Callback, v)
		end
	end
	local function fromX(x)
		local alpha = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		set(min + (max - min) * alpha)
	end

	local dragging = false
	hit.InputBegan:Connect(function(input)
		if isPointer(input) then
			dragging = true
			self.Page.ScrollingEnabled = false
			tween(ballScale, 0.2, { Scale = 1.4 }, Back)
			tween(ballGlow, 0.2, { Transparency = 0.3 })
			fromX(input.Position.X)
		end
	end)
	self.Window:_track(UserInputService.InputChanged:Connect(function(input)
		if dragging and isMove(input) then
			fromX(input.Position.X)
		end
	end))
	self.Window:_track(UserInputService.InputEnded:Connect(function(input)
		if dragging and isPointer(input) then
			dragging = false
			self.Page.ScrollingEnabled = true
			tween(ballScale, 0.3, { Scale = 1 }, Back)
			tween(ballGlow, 0.3, { Transparency = 0.75 })
		end
	end))

	set(value, true)
	if o.Default then
		safe(o.Callback, value)
	end

	function obj:Set(v)
		set(v)
	end
	function obj:Get()
		return value
	end
	function obj:Destroy()
		f:Destroy()
	end
	return obj
end

function TabMT:CreateInput(o)
	local t = self.Theme
	local f = newElement(self, 40)
	text({
		Text = o.Name or "Input",
		Font = FONT_BOLD,
		TextColor3 = t.Text,
		Size = UDim2.new(0.42, -10, 1, 0),
		Position = UDim2.fromOffset(12, 0),
		Parent = f,
	})
	local box = new("TextBox", {
		Size = UDim2.new(0.58, -24, 0, 26),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		BackgroundColor3 = t.Button,
		BorderSizePixel = 0,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = t.Text,
		PlaceholderText = o.Placeholder or "Type here...",
		PlaceholderColor3 = t.Muted,
		Text = o.Default or "",
		ClearTextOnFocus = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = f,
	})
	corner(box, RADIUS)
	padding(box, 8, 0, 8, 0)
	local bs = new("UIStroke", {
		Color = WHITE,
		Transparency = 0.85,
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = box,
	})

	local obj = {}
	setFlag(o, box.Text)
	box.Focused:Connect(function()
		tween(bs, 0.2, { Transparency = 0.1 })
		tween(box, 0.2, { BackgroundColor3 = t.Primary })
	end)
	box.FocusLost:Connect(function(enter)
		tween(bs, 0.2, { Transparency = 0.85 })
		tween(box, 0.2, { BackgroundColor3 = t.Button })
		local value = box.Text
		setFlag(o, value)
		safe(o.Callback, value, enter)
		if o.RemoveTextAfterFocusLost then
			box.Text = ""
		end
	end)

	function obj:Set(v)
		box.Text = tostring(v)
		setFlag(o, box.Text)
	end
	function obj:Get()
		return box.Text
	end
	function obj:Destroy()
		f:Destroy()
	end
	return obj
end

function TabMT:CreateDropdown(o)
	local t = self.Theme
	local options = o.Options or {}
	local multi = o.Multi and true or false
	local selected = {}
	local current = nil
	local open = false

	local f = newElement(self, 38)
	f.ClipsDescendants = true
	text({
		Text = o.Name or "Dropdown",
		Font = FONT_BOLD,
		TextColor3 = t.Text,
		Size = UDim2.new(0.5, -12, 0, 38),
		Position = UDim2.fromOffset(12, 0),
		Parent = f,
	})
	local valueLabel = text({
		Text = "None",
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = t.Muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(0.5, -38, 0, 38),
		Position = UDim2.new(0.5, 0, 0, 0),
		Parent = f,
	})
	local arrow = text({
		Text = "▾",
		Font = FONT_BOLD,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromOffset(20, 38),
		Position = UDim2.new(1, -28, 0, 0),
		Parent = f,
	})
	local header = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 3,
		Parent = f,
	})
	hoverable(f, header, t)

	local list = new("ScrollingFrame", {
		Position = UDim2.fromOffset(8, 42),
		Size = UDim2.new(1, -16, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = WHITE,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = f,
	})
	new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

	local obj = {}
	local buttons = {}

	local function listHeight()
		return math.min(#options, 5) * 30
	end
	local function resize()
		list.Size = UDim2.new(1, -16, 0, listHeight())
		tween(f, 0.3, { Size = UDim2.new(1, 0, 0, open and (38 + listHeight() + 12) or 38) }, Quint)
		tween(arrow, 0.3, { Rotation = open and 180 or 0 }, Back)
	end
	local function currentValue()
		if multi then
			local out = {}
			for _, name in ipairs(options) do
				if selected[name] then
					table.insert(out, name)
				end
			end
			return out
		end
		return current
	end
	local function refreshVisual()
		local v = currentValue()
		if multi then
			valueLabel.Text = #v > 0 and table.concat(v, ", ") or "None"
		else
			valueLabel.Text = v and tostring(v) or "None"
		end
		for name, b in pairs(buttons) do
			local on = multi and selected[name] or (current == name)
			tween(b, 0.2, {
				BackgroundColor3 = on and t.Accent or t.Button,
				TextColor3 = on and t.OnAccent or t.Text,
			})
		end
		setFlag(o, v)
	end
	local function choose(name)
		if multi then
			selected[name] = not selected[name] or nil
		else
			current = name
			open = false
			resize()
		end
		refreshVisual()
		safe(o.Callback, currentValue())
	end
	local function build()
		for _, b in pairs(buttons) do
			b:Destroy()
		end
		buttons = {}
		for i, name in ipairs(options) do
			local b = new("TextButton", {
				Size = UDim2.new(1, -6, 0, 26),
				BackgroundColor3 = t.Button,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Font = Enum.Font.Gotham,
				TextSize = 12,
				TextColor3 = t.Text,
				Text = tostring(name),
				LayoutOrder = i,
				Parent = list,
			})
			corner(b, RADIUS)
			b.Activated:Connect(function()
				choose(name)
			end)
			buttons[name] = b
		end
		list.Size = UDim2.new(1, -16, 0, listHeight())
		refreshVisual()
	end

	header.Activated:Connect(function()
		open = not open
		resize()
	end)

	build()
	if o.Default ~= nil then
		if multi and type(o.Default) == "table" then
			for _, n in ipairs(o.Default) do
				selected[n] = true
			end
		elseif not multi then
			current = o.Default
		end
		refreshVisual()
		safe(o.Callback, currentValue())
	end

	function obj:Set(v)
		if multi then
			selected = {}
			for _, n in ipairs(type(v) == "table" and v or { v }) do
				selected[n] = true
			end
		else
			current = v
		end
		refreshVisual()
		safe(o.Callback, currentValue())
	end
	function obj:Get()
		return currentValue()
	end
	function obj:Refresh(newOptions)
		options = newOptions or {}
		selected, current = {}, nil
		build()
		if open then
			resize()
		end
	end
	function obj:Destroy()
		f:Destroy()
	end
	return obj
end

function TabMT:CreateKeybind(o)
	local t = self.Theme
	local key = o.Default or Enum.KeyCode.F
	local listening = false
	local f = newElement(self, 40)
	text({
		Text = o.Name or "Keybind",
		Font = FONT_BOLD,
		TextColor3 = t.Text,
		Size = UDim2.new(1, -120, 1, 0),
		Position = UDim2.fromOffset(12, 0),
		Parent = f,
	})
	local btn = new("TextButton", {
		Size = UDim2.fromOffset(84, 26),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		BackgroundColor3 = t.Button,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = FONT_BOLD,
		TextSize = 12,
		TextColor3 = t.Text,
		Text = key.Name,
		Parent = f,
	})
	corner(btn, RADIUS)
	hoverable(f, btn, t)
	setFlag(o, key)

	btn.Activated:Connect(function()
		listening = true
		btn.Text = "..."
		tween(btn, 0.2, { BackgroundColor3 = t.Accent, TextColor3 = t.OnAccent })
	end)
	self.Window:_track(UserInputService.InputBegan:Connect(function(input, processed)
		if listening then
			if input.UserInputType == Enum.UserInputType.Keyboard then
				listening = false
				if input.KeyCode ~= Enum.KeyCode.Escape then
					key = input.KeyCode
					setFlag(o, key)
					safe(o.Changed, key)
				end
				btn.Text = key.Name
				tween(btn, 0.2, { BackgroundColor3 = t.Button, TextColor3 = t.Text })
			end
		elseif not processed and input.KeyCode == key then
			safe(o.Callback, key)
		end
	end))

	local obj = {}
	function obj:Set(k)
		key = k
		btn.Text = k.Name
		setFlag(o, k)
	end
	function obj:Get()
		return key
	end
	function obj:Destroy()
		f:Destroy()
	end
	return obj
end

--------------------------------------------------------------------- floating pill + players panel
local function buildPill(Window, gui, t, logoId, cfg, gradients)
	local lp = Players.LocalPlayer
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(800, 600)

	local pill = new("Frame", {
		Name = "Pill",
		Size = UDim2.fromOffset(244, 38),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -70),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.04,
		BorderSizePixel = 0,
		ZIndex = 20,
		Visible = false,
		Parent = gui,
	})
	corner(pill, 19)
	new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, t.Light),
			ColorSequenceKeypoint.new(0.16, t.Light),
			ColorSequenceKeypoint.new(0.28, t.Background),
			ColorSequenceKeypoint.new(1, mix(t.Background, WHITE, 0.1)),
		}),
		Rotation = 0,
		Parent = pill,
	})
	local pillStroke = gradientStroke(pill, 1.5, 0.05, gradients)
	Window.Pill = pill
	local pillScale = new("UIScale", { Parent = pill })
	pill.MouseEnter:Connect(function()
		tween(pillScale, 0.35, { Scale = 1.05 }, Back)
	end)
	pill.MouseLeave:Connect(function()
		tween(pillScale, 0.35, { Scale = 1 }, Back)
	end)

	-- logo (tap = open/close the window)
	local logoBtn = new("TextButton", {
		Size = UDim2.fromOffset(40, 38),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 21,
		Parent = pill,
	})
	local logo, logoScale = makeLogo(logoBtn, 28, logoId, cfg.LogoColor, cfg.LogoBackground, gradients, true)
	logo.AnchorPoint = Vector2.new(0.5, 0.5)
	logo.Position = UDim2.fromScale(0.5, 0.5)
	logo.ZIndex = 22
	logoBtn.MouseEnter:Connect(function()
		tween(logoScale, 0.3, { Scale = 1.15 }, Back)
	end)
	logoBtn.MouseLeave:Connect(function()
		tween(logoScale, 0.3, { Scale = 1 }, Back)
	end)

	local function divider(x)
		new("Frame", {
			Size = UDim2.fromOffset(1, 20),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, x, 0.5, 0),
			BackgroundColor3 = WHITE,
			BackgroundTransparency = 0.85,
			BorderSizePixel = 0,
			ZIndex = 21,
			Parent = pill,
		})
	end
	local function stat(x, w, caption)
		text({
			Text = caption,
			Font = FONT_BOLD,
			TextSize = 8,
			TextColor3 = t.Muted,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromOffset(w, 10),
			Position = UDim2.fromOffset(x, 6),
			ZIndex = 21,
			Parent = pill,
		})
		return text({
			Text = "--",
			Font = FONT_BOLD,
			TextSize = 12,
			RichText = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromOffset(w, 14),
			Position = UDim2.fromOffset(x, 17),
			ZIndex = 21,
			Parent = pill,
		})
	end
	divider(40)
	local fpsLabel = stat(42, 54, "FPS")
	divider(98)
	local pingLabel = stat(100, 64, "PING")
	divider(166)

	-- players button
	local plrBtn = new("TextButton", {
		Size = UDim2.fromOffset(78, 38),
		Position = UDim2.fromOffset(166, 0),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 21,
		Parent = pill,
	})
	text({
		Text = "PLAYERS",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = t.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromOffset(78, 10),
		Position = UDim2.fromOffset(0, 6),
		ZIndex = 22,
		Parent = plrBtn,
	})
	local plrLabel = text({
		Text = "--",
		Font = FONT_BOLD,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromOffset(78, 14),
		Position = UDim2.fromOffset(0, 17),
		ZIndex = 22,
		Parent = plrBtn,
	})
	local plrArrow = text({
		Text = "▾",
		Font = FONT_BOLD,
		TextSize = 10,
		TextColor3 = t.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromOffset(12, 14),
		Position = UDim2.fromOffset(62, 17),
		ZIndex = 22,
		Parent = plrBtn,
	})
	plrBtn.MouseEnter:Connect(function()
		tween(plrLabel, 0.2, { TextColor3 = t.Accent })
	end)
	plrBtn.MouseLeave:Connect(function()
		tween(plrLabel, 0.2, { TextColor3 = t.Text })
	end)

	-- dragging (pill body, logo and players button all drag the pill)
	local dragBody = makeDraggable(pill, pill, function(c) Window:_track(c) end)
	local dragLogo = makeDraggable(logoBtn, pill, function(c) Window:_track(c) end)
	local dragPlr = makeDraggable(plrBtn, pill, function(c) Window:_track(c) end)

	logoBtn.Activated:Connect(function()
		if not dragLogo.Dragged then
			Window:Toggle()
		end
	end)

	-- live stats
	local frames, acc, fps = 0, 0, 60
	Window:_track(RunService.RenderStepped:Connect(function(dt)
		pillStroke.Transparency = 0.12 + 0.1 * math.sin(tick() * 2.2)
		frames += 1
		acc += dt
		if acc >= 0.5 then
			fps = math.floor(frames / acc + 0.5)
			frames, acc = 0, 0
			local c = fps >= 50 and t.Text or (fps >= 30 and t.Warn or t.Bad)
			fpsLabel.Text = string.format('<font color="rgb(%d,%d,%d)">%d</font>', math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5), fps)
		end
	end))
	local function getPing()
		local ok, v = pcall(function()
			return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
		end)
		return ok and math.floor(v) or 0
	end
	local lastCount
	local function updatePlayers()
		local n = #Players:GetPlayers()
		plrLabel.Text = n .. "/" .. Players.MaxPlayers
		if lastCount and lastCount ~= n then
			plrLabel.TextSize = 17
			tween(plrLabel, 0.45, { TextSize = 12 }, Back)
		end
		lastCount = n
	end

	-- players panel -------------------------------------------------------
	local panelW = math.min(330, vp.X - 16)
	local panel = new("CanvasGroup", {
		Name = "PlayersPanel",
		Size = UDim2.fromOffset(panelW, 120),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 8),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		Visible = false,
		ZIndex = 20,
		Parent = pill,
	})
	corner(panel, 8)
	local panelBg = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.02,
		BorderSizePixel = 0,
		ZIndex = 0,
		Parent = panel,
	})
	corner(panelBg, 8)
	new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, mix(t.Background, WHITE, 0.24)),
			ColorSequenceKeypoint.new(0.45, mix(t.Background, WHITE, 0.07)),
			ColorSequenceKeypoint.new(1, t.Background),
		}),
		Rotation = 90,
		Parent = panelBg,
	})
	gradientStroke(panel, 1.5, 0.05, gradients)
	local panelScale = new("UIScale", { Scale = 0.9, Parent = panel })

	text({
		Text = "PLAYERS",
		Font = FONT_BOLD,
		TextSize = 12,
		TextColor3 = t.Muted,
		Size = UDim2.new(0.5, 0, 0, 16),
		Position = UDim2.fromOffset(12, 10),
		Parent = panel,
	})
	local countLabel = text({
		Text = "",
		Font = FONT_BOLD,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.new(0.5, -24, 0, 16),
		Position = UDim2.new(0.5, 12, 0, 10),
		Parent = panel,
	})
	local search = new("TextBox", {
		Size = UDim2.new(1, -24, 0, 26),
		Position = UDim2.fromOffset(12, 32),
		BackgroundColor3 = t.Button,
		BorderSizePixel = 0,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = t.Text,
		PlaceholderText = "Search players...",
		PlaceholderColor3 = t.Muted,
		Text = "",
		ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = panel,
	})
	corner(search, RADIUS)
	padding(search, 8, 0, 8, 0)
	local searchStroke = new("UIStroke", {
		Color = WHITE,
		Transparency = 0.85,
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = search,
	})
	search.Focused:Connect(function()
		tween(searchStroke, 0.2, { Transparency = 0.1 })
	end)
	search.FocusLost:Connect(function()
		tween(searchStroke, 0.2, { Transparency = 0.85 })
	end)

	local list = new("ScrollingFrame", {
		Position = UDim2.fromOffset(8, 66),
		Size = UDim2.new(1, -16, 0, 200),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = WHITE,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = panel,
	})
	padding(list, 0, 0, 4, 0)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

	local panelOpen = false
	local spectating = nil
	local specButtons = {}
	local userLabels = {}

	local function stopSpectate()
		spectating = nil
		local c = workspace.CurrentCamera
		local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
		if c and hum then
			c.CameraSubject = hum
		end
	end
	local function styleSpectate()
		for p, b in pairs(specButtons) do
			if b.Parent then
				local on = spectating == p
				b.Text = on and "Stop" or "Spectate"
				tween(b, 0.2, {
					BackgroundColor3 = on and t.Accent or t.Button,
					TextColor3 = on and t.OnAccent or t.Text,
				})
			end
		end
	end
	local function teleportTo(p)
		local mine = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
		local theirs = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if mine and theirs then
			mine.CFrame = theirs.CFrame * CFrame.new(0, 0, 3)
			LUME:Notify({ Title = "Teleported", Content = "Moved to " .. p.DisplayName, Duration = 2.5 })
		else
			LUME:Notify({ Title = "Teleport failed", Content = p.DisplayName .. " has no character right now.", Duration = 3 })
		end
	end
	local function spectate(p)
		if spectating == p then
			stopSpectate()
			styleSpectate()
			LUME:Notify({ Title = "Spectate", Content = "Stopped spectating.", Duration = 2 })
			return
		end
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		local c = workspace.CurrentCamera
		if hum and c then
			spectating = p
			c.CameraSubject = hum
			styleSpectate()
			LUME:Notify({ Title = "Spectating", Content = p.DisplayName .. " (@" .. p.Name .. ")", Duration = 2.5 })
		else
			LUME:Notify({ Title = "Spectate failed", Content = p.DisplayName .. " has no character right now.", Duration = 3 })
		end
	end

	local function rebuild()
		for _, c in ipairs(list:GetChildren()) do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		specButtons = {}
		userLabels = {}
		local filter = string.lower(search.Text)
		local all = Players:GetPlayers()
		table.sort(all, function(a, b)
			return string.lower(a.DisplayName) < string.lower(b.DisplayName)
		end)
		local shown = 0
		for _, p in ipairs(all) do
			if filter == "" or string.find(string.lower(p.Name), filter, 1, true)
				or string.find(string.lower(p.DisplayName), filter, 1, true) then
				shown += 1
				local isMe = p == lp
				local row = new("CanvasGroup", {
					Size = UDim2.new(1, 0, 0, 54),
					BackgroundColor3 = t.Row,
					BorderSizePixel = 0,
					GroupTransparency = 1,
					LayoutOrder = shown,
					Parent = list,
				})
				corner(row, 6)
				row.MouseEnter:Connect(function()
					tween(row, 0.15, { BackgroundColor3 = t.Button })
				end)
				row.MouseLeave:Connect(function()
					tween(row, 0.15, { BackgroundColor3 = t.Row })
				end)
				new("UIStroke", {
					Color = WHITE, Transparency = 0.92, Thickness = 1,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = row,
				})
				local av = new("ImageLabel", {
					Size = UDim2.fromOffset(38, 38),
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 8, 0.5, 0),
					BackgroundColor3 = t.Button,
					BorderSizePixel = 0,
					Image = "rbxthumb://type=AvatarHeadShot&id=" .. p.UserId .. "&w=100&h=100",
					Parent = row,
				})
				corner(av, 999)
				text({
					Text = p.DisplayName .. (isMe and "  (you)" or ""),
					Font = FONT_BOLD,
					TextSize = 13,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Size = UDim2.new(1, -150, 0, 16),
					Position = UDim2.fromOffset(54, 9),
					Parent = row,
				})
				userLabels[p] = text({
					Text = "@" .. p.Name,
					Font = Enum.Font.Gotham,
					TextSize = 11,
					TextColor3 = t.Muted,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Size = UDim2.new(1, -150, 0, 14),
					Position = UDim2.fromOffset(54, 27),
					Parent = row,
				})
				local function smallButton(label, y, cb)
					local b = new("TextButton", {
						Size = UDim2.fromOffset(74, 20),
						Position = UDim2.new(1, -82, 0, y),
						BackgroundColor3 = t.Button,
						BorderSizePixel = 0,
						AutoButtonColor = false,
						Font = FONT_BOLD,
						TextSize = 11,
						TextColor3 = isMe and t.Muted or t.Text,
						Text = label,
						Parent = row,
					})
					corner(b, RADIUS)
					if not isMe then
						ripple(b, b)
						b.MouseEnter:Connect(function()
							if b.BackgroundColor3 ~= t.Accent then
								tween(b, 0.15, { BackgroundColor3 = t.Hover or Color3.fromRGB(40, 40, 40) })
							end
						end)
						b.MouseLeave:Connect(function()
							if b.Text ~= "Stop" then
								tween(b, 0.15, { BackgroundColor3 = t.Button })
							end
						end)
						b.Activated:Connect(cb)
					end
					return b
				end
				smallButton("Teleport", 7, function()
					teleportTo(p)
				end)
				specButtons[p] = smallButton("Spectate", 28, function()
					spectate(p)
				end)
				task.delay(shown * 0.04, function()
					if row.Parent then
						tween(row, 0.35, { GroupTransparency = 0 })
					end
				end)
			end
		end
		countLabel.Text = #all .. " online"
		local camY = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.Y or 600
		local room = camY - (pill.AbsolutePosition.Y + pill.AbsoluteSize.Y + 8) - 74 - 10
		local rows = math.clamp(shown, 1, math.clamp(math.floor(room / 60), 1, 4))
		local listH = rows * 60
		list.Size = UDim2.new(1, -16, 0, listH)
		tween(panel, 0.3, { Size = UDim2.fromOffset(panelW, 66 + listH + 8) }, Quint)
		styleSpectate()
	end
	search:GetPropertyChangedSignal("Text"):Connect(function()
		if panelOpen then
			rebuild()
		end
	end)

	local function setPanel(open)
		panelOpen = open
		if open then
			panel.Visible = true
			rebuild()
			tween(panel, 0.3, { GroupTransparency = 0 })
			tween(panelScale, 0.45, { Scale = 1 }, Back)
			tween(plrArrow, 0.3, { Rotation = 180 }, Back)
		else
			tween(panel, 0.2, { GroupTransparency = 1 })
			tween(panelScale, 0.2, { Scale = 0.92 })
			tween(plrArrow, 0.3, { Rotation = 0 }, Back)
			task.delay(0.22, function()
				if not panelOpen then
					panel.Visible = false
				end
			end)
		end
	end
	plrBtn.Activated:Connect(function()
		if not dragPlr.Dragged then
			setPanel(not panelOpen)
		end
	end)

	Window:_track(Players.PlayerAdded:Connect(function()
		updatePlayers()
		if panelOpen then
			rebuild()
		end
	end))
	Window:_track(Players.PlayerRemoving:Connect(function(p)
		if spectating == p then
			stopSpectate()
		end
		task.defer(function()
			updatePlayers()
			if panelOpen then
				rebuild()
			end
		end)
	end))

	task.spawn(function()
		while pill.Parent do
			local ping = getPing()
			local c = ping < 100 and t.Good or (ping < 200 and t.Warn or t.Bad)
			pingLabel.Text = string.format(
				'<font color="rgb(%d,%d,%d)">●</font> %dms', math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5), ping
			)
			updatePlayers()
			local myRoot = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
			for p, lbl in pairs(userLabels) do
				if lbl.Parent then
					local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
					if p ~= lp and myRoot and r then
						lbl.Text = "@" .. p.Name .. "  •  " .. math.floor((myRoot.Position - r.Position).Magnitude) .. " studs"
					else
						lbl.Text = "@" .. p.Name
					end
				end
			end
			-- keep the camera on the spectated player across respawns
			if spectating then
				if not spectating.Parent then
					stopSpectate()
				else
					local hum = spectating.Character and spectating.Character:FindFirstChildOfClass("Humanoid")
					local c2 = workspace.CurrentCamera
					if hum and c2 and c2.CameraSubject ~= hum then
						c2.CameraSubject = hum
					end
				end
			end
			task.wait(1)
		end
	end)
	updatePlayers()

	function Window:ShowPill()
		pill.Visible = true
		pill.Position = UDim2.new(0.5, 0, 0, -70)
		tween(pill, 0.7, { Position = UDim2.new(0.5, 0, 0, 10) }, Back)
	end
	return pill
end

--------------------------------------------------------------------- loading screen
-- The loader is a card exactly the size and position of the window; when it
-- finishes it fades out while the window pops in at the same spot.
local function buildLoader(Window, gui, t, logoId, cfg, onFinish, gradients)
	local dur = cfg.LoadingTime or 4.6
	local name = cfg.Name or "LUME"
	local keyName = (cfg.ToggleKey or Enum.KeyCode.RightShift).Name
	local size = Window._size

	local loader = new("CanvasGroup", {
		Name = "Loader",
		Size = UDim2.fromOffset(size.X, size.Y),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 62),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 100,
		Parent = gui,
	})
	corner(loader, RADIUS)
	local loaderScale = new("UIScale", { Scale = 0.9, Parent = loader })
	tween(loaderScale, 0.6, { Scale = 1 }, Back)
	gradientStroke(loader, 2, 0, gradients)

	-- backdrop lives in its own frame (a UIGradient on the CanvasGroup itself would tint everything)
	local bgFill = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		ZIndex = 100,
		Parent = loader,
	})
	corner(bgFill, RADIUS)
	local bgGrad = new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, mix(t.Background, WHITE, 0.45)),
			ColorSequenceKeypoint.new(0.5, mix(t.Background, WHITE, 0.1)),
			ColorSequenceKeypoint.new(1, t.Background),
		}),
		Rotation = 20,
		Parent = bgFill,
	})
	local sheen = new("Frame", {
		Size = UDim2.fromScale(1, 0.55),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.92,
		BorderSizePixel = 0,
		ZIndex = 100,
		Parent = loader,
	})
	corner(sheen, RADIUS)
	new("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({ NSK(0, 0), NSK(1, 1) }),
		Parent = sheen,
	})

	-- drifting white light beams
	local beams = {}
	for i = 1, 3 do
		local b = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.new(0, 70 + i * 35, 2.4, 0),
			Position = UDim2.fromScale(-0.3, 0.5),
			Rotation = ({ 22, -16, 10 })[i],
			BackgroundColor3 = WHITE,
			BackgroundTransparency = 0.93,
			BorderSizePixel = 0,
			ZIndex = 100,
			Parent = loader,
		})
		new("UIGradient", {
			Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.5, 0), NSK(1, 1) }),
			Parent = b,
		})
		beams[i] = { f = b, speed = 0.05 + i * 0.025, phase = i * 0.37 }
	end

	-- drifting dust
	for _ = 1, 26 do
		local s = math.random(2, 3)
		local d = new("Frame", {
			Size = UDim2.fromOffset(s, s),
			Position = UDim2.fromScale(math.random(), math.random()),
			BackgroundColor3 = WHITE,
			BackgroundTransparency = math.random(80, 94) / 100,
			BorderSizePixel = 0,
			ZIndex = 100,
			Parent = loader,
		})
		corner(d, 99)
		task.spawn(function()
			while d.Parent do
				local tw = tween(d, math.random(50, 110) / 10, {
					Position = UDim2.fromScale(math.random(), math.random()),
					BackgroundTransparency = math.random(78, 96) / 100,
				}, Sine, Enum.EasingDirection.InOut)
				tw.Completed:Wait()
			end
		end)
	end

	-- stage: fixed layout scaled to fit whatever window size we got
	local stage = new("Frame", {
		Size = UDim2.fromOffset(460, 220),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 101,
		Parent = loader,
	})
	new("UIScale", { Scale = math.clamp(math.min(size.X / 500, size.Y / 250), 0.55, 1.25), Parent = stage })

	local center = new("Frame", {
		Size = UDim2.fromOffset(200, 200),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(105, 110),
		BackgroundTransparency = 1,
		ZIndex = 101,
		Parent = stage,
	})
	local centerScale = new("UIScale", { Scale = 0.5, Parent = center })
	tween(centerScale, 0.9, { Scale = 1 }, Back)

	-- progress ring of ticks that light up white as loading advances
	local N, R = 44, 84
	local ticks = {}
	for i = 1, N do
		local a = -math.pi / 2 + (i - 1) / N * math.pi * 2
		local tk = new("Frame", {
			Size = UDim2.fromOffset(3, 9),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, math.cos(a) * R, 0.5, math.sin(a) * R),
			Rotation = math.deg(a) + 90,
			BackgroundColor3 = WHITE,
			BackgroundTransparency = 0.88,
			BorderSizePixel = 0,
			ZIndex = 101,
			Parent = center,
		})
		corner(tk, 2)
		ticks[i] = tk
	end

	-- counter-rotating white/black gradient rings
	local rings = {}
	for _, s in ipairs({ { 118, 2, 240, 0.2 }, { 140, 1.5, -150, 0.4 } }) do
		local r = new("Frame", {
			Size = UDim2.fromOffset(s[1], s[1]),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 101,
			Parent = center,
		})
		corner(r, 999)
		local _, g = gradientStroke(r, s[2], s[4])
		table.insert(rings, { g = g, speed = s[3] })
	end

	local logo, logoScale = makeLogo(center, 64, logoId, cfg.LogoColor, cfg.LogoBackground, nil, false)
	logo.AnchorPoint = Vector2.new(0.5, 0.5)
	logo.Position = UDim2.fromScale(0.5, 0.5)
	logo.ZIndex = 103

	local orbits = {}
	for i = 1, 3 do
		local d = new("Frame", {
			Size = UDim2.fromOffset(6, 6),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = WHITE,
			BorderSizePixel = 0,
			ZIndex = 102,
			Parent = center,
		})
		corner(d, 3)
		orbits[i] = d
	end

	-- sonar pulses
	task.spawn(function()
		while loader.Parent do
			local p = new("Frame", {
				Size = UDim2.fromOffset(70, 70),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				BackgroundTransparency = 1,
				ZIndex = 101,
				Parent = center,
			})
			corner(p, 999)
			local s = new("UIStroke", { Color = WHITE, Thickness = 2, Transparency = 0.5, Parent = p })
			tween(p, 2.0, { Size = UDim2.fromOffset(250, 250) }, Quint)
			local tw = tween(s, 2.0, { Transparency = 1 })
			tw.Completed:Connect(function()
				p:Destroy()
			end)
			task.wait(1.2)
		end
	end)

	-- title: letters rise in one by one, then a white<->grey wave runs through them
	local titleRow = new("Frame", {
		Size = UDim2.fromOffset(220, 44),
		Position = UDim2.fromOffset(228, 44),
		BackgroundTransparency = 1,
		ZIndex = 101,
		Parent = stage,
	})
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
		Padding = UDim.new(0, 4),
		Parent = titleRow,
	})
	local letters = {}
	for i = 1, #name do
		local holder = new("Frame", {
			Size = UDim2.fromOffset(28, 44),
			BackgroundTransparency = 1,
			ZIndex = 101,
			LayoutOrder = i,
			Parent = titleRow,
		})
		local l = text({
			Text = name:sub(i, i),
			Font = FONT_BOLD,
			TextSize = 36,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromOffset(0, 18),
			ZIndex = 102,
			Parent = holder,
		})
		letters[i] = l
		task.delay(0.35 + (i - 1) * 0.14, function()
			if l.Parent then
				tween(l, 0.6, { TextTransparency = 0, Position = UDim2.fromOffset(0, 0) }, Back)
			end
		end)
	end
	text({
		Text = "v" .. LUME.Version,
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextColor3 = t.Muted,
		Size = UDim2.fromOffset(120, 14),
		Position = UDim2.fromOffset(230, 92),
		ZIndex = 101,
		Parent = stage,
	})

	-- status + percent + bar
	local barBox = new("Frame", {
		Size = UDim2.fromOffset(218, 34),
		Position = UDim2.fromOffset(230, 126),
		BackgroundTransparency = 1,
		ZIndex = 101,
		Parent = stage,
	})
	local status = text({
		Text = cfg.LoadingSubtitle or "Initializing",
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = t.Muted,
		Size = UDim2.new(1, -50, 0, 16),
		ZIndex = 101,
		Parent = barBox,
	})
	local percent = text({
		Text = "0%",
		Font = FONT_BOLD,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.fromOffset(50, 16),
		Position = UDim2.new(1, -50, 0, 0),
		ZIndex = 101,
		Parent = barBox,
	})
	local track = new("Frame", {
		Size = UDim2.new(1, 0, 0, 4),
		Position = UDim2.fromOffset(0, 24),
		BackgroundColor3 = t.Track,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 101,
		Parent = barBox,
	})
	corner(track, 2)
	local fill = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		ZIndex = 102,
		Parent = track,
	})
	corner(fill, 2)
	new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(110, 110, 110), WHITE), Parent = fill })
	local glint = new("Frame", {
		Size = UDim2.fromOffset(46, 4),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		ZIndex = 103,
		Parent = track,
	})
	new("UIGradient", {
		Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.5, 0), NSK(1, 1) }),
		Parent = glint,
	})
	text({
		Text = keyName .. " to toggle",
		Font = Enum.Font.Gotham,
		TextSize = 10,
		TextColor3 = t.Muted,
		TextTransparency = 0.4,
		Size = UDim2.fromOffset(200, 14),
		Position = UDim2.fromOffset(230, 172),
		ZIndex = 101,
		Parent = stage,
	})

	-- progress path: stops and bursts so it feels like real work
	local way = { { 0, 0 }, { 0.10, 0.14 }, { 0.28, 0.30 }, { 0.42, 0.58 }, { 0.60, 0.72 }, { 0.82, 0.93 }, { 1, 1 } }
	local function progressAt(p)
		for i = 2, #way do
			local a, b = way[i - 1], way[i]
			if p <= b[1] then
				local x = (p - a[1]) / (b[1] - a[1])
				x = x * x * (3 - 2 * x)
				return a[2] + (b[2] - a[2]) * x
			end
		end
		return 1
	end
	local steps = {
		{ 0, cfg.LoadingSubtitle or "Initializing" },
		{ 0.2, "Loading assets" },
		{ 0.42, "Building interface" },
		{ 0.66, "Syncing players" },
		{ 0.88, "Finalizing" },
	}
	local stepIndex = 0
	local t0 = tick()
	local finished = false
	local conn
	conn = RunService.RenderStepped:Connect(function()
		if not loader.Parent then
			conn:Disconnect()
			return
		end
		local el = tick() - t0
		bgGrad.Rotation = 20 + math.sin(el * 0.6) * 12
		for _, r in ipairs(rings) do
			r.g.Rotation = (el * r.speed) % 360
		end
		for i, d in ipairs(orbits) do
			local a = el * 2.2 + (i - 1) * (math.pi * 2 / 3)
			d.Position = UDim2.new(0.5, math.cos(a) * 70, 0.5, math.sin(a) * 70)
		end
		for _, b in ipairs(beams) do
			b.f.Position = UDim2.fromScale(((el * b.speed + b.phase) % 1.6) - 0.3, 0.5)
		end
		logoScale.Scale = 1 + 0.05 * math.sin(el * 3)
		glint.Position = UDim2.fromOffset(-46 + 264 * ((el * 0.8) % 1), 0)
		for i, l in ipairs(letters) do
			if el > 0.95 + (i - 1) * 0.14 then
				local w = 0.5 + 0.5 * math.sin(el * 3 - i * 0.7)
				l.TextColor3 = mix(Color3.fromRGB(120, 120, 120), WHITE, 0.3 + 0.7 * w)
			end
		end

		local p = math.clamp(el / dur, 0, 1)
		local e = finished and 1 or progressAt(p)
		local lit = e * N
		for i = 1, N do
			local tk = ticks[i]
			local d = lit - i
			if d >= 0 then
				local front = math.clamp(1 - d / 4, 0, 1)
				tk.BackgroundTransparency = 0.25 - 0.25 * front
				tk.Size = UDim2.fromOffset(3, 9 + 7 * front)
			else
				tk.BackgroundTransparency = 0.88 + 0.04 * math.sin(el * 3 + i)
				tk.Size = UDim2.fromOffset(3, 9)
			end
		end
		if finished then
			return
		end
		fill.Size = UDim2.fromScale(e, 1)
		percent.Text = math.floor(e * 100) .. "%"
		for i = #steps, 1, -1 do
			if e >= steps[i][1] then
				if i ~= stepIndex then
					stepIndex = i
					local msg = steps[i][2]
					tween(status, 0.15, { TextTransparency = 1 })
					task.delay(0.15, function()
						status.Text = msg
						tween(status, 0.25, { TextTransparency = 0 })
					end)
				end
				break
			end
		end
		if p >= 1 then
			finished = true
			status.Text = "Ready"
			status.TextTransparency = 0
			percent.Text = "100%"
			fill.Size = UDim2.fromScale(1, 1)
			task.spawn(function()
				task.wait(0.3)
				for k = 1, 2 do
					local burst = new("Frame", {
						Size = UDim2.fromOffset(150, 150),
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						BackgroundTransparency = 1,
						ZIndex = 104,
						Parent = center,
					})
					corner(burst, 999)
					local bs = new("UIStroke", { Color = WHITE, Thickness = 3, Transparency = 0.15, Parent = burst })
					tween(burst, 0.8 + k * 0.25, { Size = UDim2.fromOffset(520, 520) }, Quint)
					tween(bs, 0.8 + k * 0.25, { Transparency = 1 })
				end
				local flash = new("Frame", {
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = WHITE,
					BackgroundTransparency = 0.75,
					BorderSizePixel = 0,
					ZIndex = 120,
					Parent = loader,
				})
				corner(flash, RADIUS)
				tween(flash, 0.6, { BackgroundTransparency = 1 })
				tween(centerScale, 0.8, { Scale = 1.4 }, Quint)
				task.wait(0.25)
				safe(onFinish)
				tween(loader, 0.5, { GroupTransparency = 1 }, Quint)
				tween(loaderScale, 0.5, { Scale = 1.04 }, Quint)
				task.wait(0.6)
				conn:Disconnect()
				loader:Destroy()
			end)
		end
	end)
	Window:_track(conn)
	return loader
end

--------------------------------------------------------------------- window
local WindowMT = {}
WindowMT.__index = WindowMT

function WindowMT:_track(conn)
	table.insert(self.Connections, conn)
	return conn
end

function WindowMT:Notify(o)
	LUME:Notify(o)
end

function WindowMT:Toggle(state)
	if not self._ready then
		return
	end
	if state == nil then
		state = not self._visible
	end
	self._visible = state
	local main = self._main
	if self._blur then
		tween(self._blur, 0.4, { Size = state and self._blurSize or 0 })
	end
	if state then
		main.Visible = true
		self._scale.Scale = 0.9
		tween(self._scale, 0.5, { Scale = 1 }, Back)
		tween(main, 0.3, { GroupTransparency = 0 })
	else
		tween(self._scale, 0.2, { Scale = 0.92 })
		tween(main, 0.2, { GroupTransparency = 1 })
		task.delay(0.22, function()
			if not self._visible and main.Parent then
				main.Visible = false
			end
		end)
	end
end

function WindowMT:Minimize()
	self._minimized = not self._minimized
	tween(self._main, 0.4, {
		Size = UDim2.fromOffset(self._size.X, self._minimized and 44 or self._size.Y),
	}, Quint)
end

function WindowMT:Destroy()
	for _, c in ipairs(self.Connections) do
		pcall(function()
			c:Disconnect()
		end)
	end
	if self._blur then
		self._blur:Destroy()
	end
	self.Gui:Destroy()
end

function TabMT:SelectCategory(cat)
	for _, c in ipairs(self._cats or {}) do
		c._setActive(c == cat)
	end
end

-- a category = one chip on the bar at the top of a tab + its own scrolling page of features
function TabMT:CreateCategory(name)
	assert(self._cats, "CreateCategory needs a tab made with CreateTab(name, icon, true)")
	local t = self.Theme
	local cat = setmetatable({ Window = self.Window, Theme = t, Name = name, _order = 0, _active = false, ParentTab = self }, TabMT)
	local chip = new("TextButton", {
		Name = tostring(name),
		Size = UDim2.fromOffset(0, 26),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = t.Button,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = FONT_BOLD,
		TextSize = 12,
		TextColor3 = t.Muted,
		Text = tostring(name),
		LayoutOrder = #self._cats + 1,
		Parent = self._bar,
	})
	corner(chip, RADIUS)
	padding(chip, 12, 0, 12, 0)
	pressable(chip, chip, 0.94)
	local page = new("ScrollingFrame", {
		Name = tostring(name),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = WHITE,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false,
		Parent = self._area,
	})
	padding(page, 10, 8, 12, 10)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = page })
	cat.Page, cat.Chip = page, chip
	cat._setActive = function(active)
		cat._active = active
		tween(chip, 0.25, {
			BackgroundColor3 = active and t.Accent or t.Button,
			TextColor3 = active and t.OnAccent or t.Muted,
		}, Quint)
		if active and not page.Visible then
			page.Position = UDim2.fromOffset(14, 0)
			page.Visible = true
			tween(page, 0.3, { Position = UDim2.new() }, Quint)
		else
			page.Visible = active
		end
	end
	chip.MouseEnter:Connect(function()
		if not cat._active then
			tween(chip, 0.2, { BackgroundColor3 = t.Hover })
		end
	end)
	chip.MouseLeave:Connect(function()
		if not cat._active then
			tween(chip, 0.2, { BackgroundColor3 = t.Button })
		end
	end)
	chip.Activated:Connect(function()
		self:SelectCategory(cat)
	end)
	table.insert(self._cats, cat)
	if #self._cats == 1 then
		cat._setActive(true)
	end
	return cat
end

-- categorized = true -> the tab gets a chip bar on top (one chip per feature category)
function WindowMT:CreateTab(name, icon, categorized)
	local t = self.Theme
	local tab = setmetatable({ Window = self, Theme = t, Name = name, _order = 0, _active = false }, TabMT)

	local btn = new("TextButton", {
		Name = tostring(name),
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundColor3 = t.Button,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.Gotham,
		TextSize = 14,
		TextColor3 = t.Text,
		Text = tostring(name),
		TextTruncate = Enum.TextTruncate.AtEnd,
		LayoutOrder = #self.Tabs + 1,
		Parent = self._tabList,
	})
	corner(btn, RADIUS)
	ripple(btn, btn)
	pressable(btn, btn, 0.96)
	if icon then
		padding(btn, 30, 0, 0, 0)
		new("ImageLabel", {
			Size = UDim2.fromOffset(16, 16),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, -22, 0.5, 0),
			BackgroundTransparency = 1,
			Image = type(icon) == "number" and ("rbxassetid://" .. icon) or tostring(icon),
			Parent = btn,
		})
	end
	btn.MouseEnter:Connect(function()
		if not tab._active then
			tween(btn, 0.2, { BackgroundColor3 = t.Hover })
		end
	end)
	btn.MouseLeave:Connect(function()
		if not tab._active then
			tween(btn, 0.2, { BackgroundColor3 = t.Button })
		end
	end)

	local group = new("CanvasGroup", {
		Name = tostring(name),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = self._content,
	})
	tab.Group, tab.Button = group, btn
	local page
	if categorized then
		local bar = new("ScrollingFrame", {
			Name = "Categories",
			Size = UDim2.new(1, 0, 0, 36),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 0,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.X,
			ScrollingDirection = Enum.ScrollingDirection.X,
			Parent = group,
		})
		padding(bar, 10, 0, 10, 0)
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Parent = bar,
		})
		new("Frame", {
			Size = UDim2.new(1, 0, 0, 1),
			Position = UDim2.fromOffset(0, 36),
			BackgroundColor3 = Color3.fromRGB(128, 128, 128),
			BackgroundTransparency = 0.8,
			BorderSizePixel = 0,
			Parent = group,
		})
		local area = new("Frame", {
			Name = "Area",
			Size = UDim2.new(1, 0, 1, -37),
			Position = UDim2.fromOffset(0, 37),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Parent = group,
		})
		tab._bar, tab._area, tab._cats = bar, area, {}
	else
		page = new("ScrollingFrame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 3,
			ScrollBarImageColor3 = WHITE,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			Parent = group,
		})
		padding(page, 10, 10, 12, 10)
		new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = page })
		tab.Page = page
	end

	tab._setActive = function(active, animate)
		tab._active = active
		tween(btn, 0.3, {
			BackgroundColor3 = active and t.Accent or t.Button,
			TextColor3 = active and t.OnAccent or t.Text,
		}, Quint)
		if active then
			group.Visible = true
			if animate then
				group.GroupTransparency = 1
				group.Position = UDim2.fromOffset(22, 0)
				tween(group, 0.45, { GroupTransparency = 0, Position = UDim2.new() }, Quint)
				if page then
					local n = 0
					for _, child in ipairs(page:GetChildren()) do
						local sc = child:FindFirstChild("Entrance")
						if sc then
							n += 1
							sc.Scale = 0.92
							task.delay(n * 0.04, function()
								if sc.Parent then
									tween(sc, 0.5, { Scale = 1 }, Back)
								end
							end)
						end
					end
				end
			end
		else
			group.Visible = false
		end
	end
	btn.Activated:Connect(function()
		if tab._active then
			return
		end
		for _, other in ipairs(self.Tabs) do
			other._setActive(other == tab, other == tab)
		end
	end)

	table.insert(self.Tabs, tab)
	if self._empty then
		self._empty:Destroy()
		self._empty = nil
	end
	if #self.Tabs == 1 then
		tab._setActive(true, false)
	end
	return tab
end

function LUME:CreateWindow(cfg)
	cfg = type(cfg) == "table" and cfg or { Name = tostring(cfg or "LUME") }

	local logoId = cfg.Logo or LUME.LogoId

	-- match the UI background to the logo (best effort, capped at 1.5s)
	local sampled
	if cfg.AutoBackground == true and not (cfg.Theme and cfg.Theme.Background) then
		local done = false
		task.spawn(function()
			sampled = sampleLogoBackground(logoId)
			done = true
		end)
		local t0 = tick()
		while not done and tick() - t0 < 1.5 do
			task.wait()
		end
	end
	local t = resolveTheme(cfg.Theme, sampled)
	LUME._theme = t

	local Window = setmetatable({
		Theme = t,
		Tabs = {},
		Connections = {},
		_visible = true,
		_minimized = false,
		_ready = false,
	}, WindowMT)
	local gradients = {}

	local gui = new("ScreenGui", {
		Name = "LUME",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 999,
		IgnoreGuiInset = true,
	})
	protectParent(gui)
	Window.Gui = gui

	if cfg.Blur ~= false then
		local blur = Instance.new("BlurEffect")
		blur.Name = "LUME_Blur"
		blur.Size = 0
		blur.Parent = game:GetService("Lighting")
		Window._blur, Window._blurSize = blur, cfg.BlurSize or 8
	end

	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(800, 600)
	local size = Vector2.new(math.clamp(vp.X - 24, 320, 520), math.clamp(vp.Y - 110, 230, 320))
	Window._size = size
	local sideW = math.floor(size.X * 0.3)

	-- main window --------------------------------------------------------
	local main = new("CanvasGroup", {
		Name = "Menu",
		Size = UDim2.fromOffset(size.X, size.Y),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 62),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		Visible = false,
		ZIndex = 1,
		Parent = gui,
	})
	corner(main, RADIUS)
	local bgFill = new("Frame", {
		Name = "Background",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		ZIndex = 0,
		Parent = main,
	})
	local bgGrad = new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, mix(t.Background, WHITE, 0.26)),
			ColorSequenceKeypoint.new(0.4, mix(t.Background, WHITE, 0.08)),
			ColorSequenceKeypoint.new(1, t.Background),
		}),
		Rotation = 90,
		Parent = bgFill,
	})
	local bgImage = new("ImageLabel", {
		Name = "BGImage",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = "",
		ScaleType = Enum.ScaleType.Crop,
		ImageTransparency = 0.4,
		Visible = false,
		ZIndex = 0,
		Parent = main,
	})
	corner(bgImage, RADIUS)
	Window._bgGrad, Window._bgImage = bgGrad, bgImage
	-- header: white (behind the logo) fading to black, left to right
	local hs1 = math.min(190 / size.X, 0.55)
	local hs2 = math.min(hs1 + 0.3, 0.97)
	local headerSeq = ColorSequence.new({
		ColorSequenceKeypoint.new(0, t.Light),
		ColorSequenceKeypoint.new(hs1, mix(t.Light, t.Background, 0.1)),
		ColorSequenceKeypoint.new(hs2, t.Background),
		ColorSequenceKeypoint.new(1, t.Background),
	})
	for _, h in ipairs({ { 44, 0 }, { 8, 36 } }) do
		local hf = new("Frame", {
			Size = UDim2.new(1, 0, 0, h[1]),
			Position = UDim2.fromOffset(0, h[2]),
			BackgroundColor3 = WHITE,
			BorderSizePixel = 0,
			ZIndex = 0,
			Parent = main,
		})
		if h[2] == 0 then
			corner(hf, RADIUS)
		end
		new("UIGradient", { Color = headerSeq, Parent = hf })
	end
	gradientStroke(main, 2, 0, gradients)
	local scale = new("UIScale", { Parent = main })
	Window._main, Window._scale = main, scale

	-- floating dust behind everything
	local dust = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 0,
		Parent = main,
	})
	for _ = 1, 14 do
		local d = new("Frame", {
			Size = UDim2.fromOffset(math.random(2, 3), math.random(2, 3)),
			Position = UDim2.fromScale(math.random(), math.random()),
			BackgroundColor3 = WHITE,
			BackgroundTransparency = math.random(84, 95) / 100,
			BorderSizePixel = 0,
			ZIndex = 0,
			Parent = dust,
		})
		corner(d, 99)
		task.spawn(function()
			while d.Parent do
				local tw = tween(d, math.random(60, 110) / 10, {
					Position = UDim2.fromScale(math.random(), math.random()),
					BackgroundTransparency = math.random(82, 96) / 100,
				}, Sine, Enum.EasingDirection.InOut)
				tw.Completed:Wait()
			end
		end)
	end

	Window._dust = dust

	-- top bar
	local top = new("Frame", {
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundTransparency = 1,
		Parent = main,
	})
	local topLogo = makeLogo(top, 30, logoId, cfg.LogoColor, cfg.LogoBackground, gradients, true)
	topLogo.AnchorPoint = Vector2.new(0, 0.5)
	topLogo.Position = UDim2.new(0, 10, 0.5, 0)
	local title = text({
		Text = cfg.Name or "LUME",
		Font = FONT_BOLD,
		TextSize = 17,
		Size = UDim2.new(0, 110, 1, 0),
		Position = UDim2.fromOffset(48, 0),
		Parent = top,
	})
	local titleGrad = new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(10, 10, 12)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(95, 95, 100)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 10, 12)),
		}),
		Parent = title,
	})
	if cfg.Version then
		text({
			Text = tostring(cfg.Version),
			TextSize = 11,
			TextColor3 = Color3.fromRGB(70, 70, 76),
			Size = UDim2.new(0, 80, 1, 0),
			Position = UDim2.fromOffset(48 + 14 + (#(cfg.Name or "LUME") * 10), 2),
			Parent = top,
		})
	end
	local function topButton(symbol, xOffset)
		local b = new("TextButton", {
			Size = UDim2.fromOffset(28, 28),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, xOffset, 0.5, 0),
			BackgroundColor3 = t.Button,
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Font = FONT_BOLD,
			TextSize = 18,
			TextColor3 = t.Muted,
			Text = symbol,
			Parent = top,
		})
		corner(b, RADIUS)
		b.MouseEnter:Connect(function()
			tween(b, 0.2, { BackgroundTransparency = 0, TextColor3 = t.Text })
		end)
		b.MouseLeave:Connect(function()
			tween(b, 0.2, { BackgroundTransparency = 1, TextColor3 = t.Muted })
		end)
		pressable(b, b, 0.85)
		return b
	end
	topButton("×", -8).Activated:Connect(function()
		Window:Toggle(false)
	end)
	topButton("–", -40).Activated:Connect(function()
		Window:Minimize()
	end)
	makeDraggable(top, main, function(c)
		Window:_track(c)
	end)
	local topLine = new("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.fromOffset(0, 43),
		BackgroundColor3 = Color3.fromRGB(128, 128, 128),
		BackgroundTransparency = 0.7,
		BorderSizePixel = 0,
		Parent = main,
	})

	-- side + content
	local side = new("Frame", {
		Size = UDim2.new(0, sideW, 1, -44),
		Position = UDim2.fromOffset(0, 44),
		BackgroundColor3 = t.Primary,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Parent = main,
	})
	local tabList = new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = side,
	})
	padding(tabList, 8, 8, 8, 8)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = tabList })
	Window._tabList = tabList

	local content = new("Frame", {
		Size = UDim2.new(1, -sideW, 1, -44),
		Position = UDim2.new(0, sideW, 0, 44),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Parent = main,
	})
	Window._content = content
	Window._empty = text({
		Text = "Nothing here yet.\nAdd tabs with Window:CreateTab().",
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = t.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = content,
	})

	-- shine sweep
	local shine = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 30,
		Active = false,
		Parent = main,
	})
	local sweep = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(-0.3, 0.5),
		Size = UDim2.new(0, 70, 1.6, 0),
		Rotation = 20,
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		Active = false,
		Parent = shine,
	})
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = sweep,
	})
	task.spawn(function()
		while shine.Parent do
			sweep.Position = UDim2.fromScale(-0.3, 0.5)
			local tw = tween(sweep, 1.6, { Position = UDim2.fromScale(1.3, 0.5) }, Sine, Enum.EasingDirection.InOut)
			tw.Completed:Wait()
			task.wait(4)
		end
	end)

	-- outline rotation + title shimmer
	local t0 = tick()
	Window:_track(RunService.RenderStepped:Connect(function()
		local el = tick() - t0
		for i = #gradients, 1, -1 do
			local g = gradients[i]
			if g.Parent then
				g.Rotation = (el * 60) % 360
			else
				table.remove(gradients, i)
			end
		end
		titleGrad.Offset = Vector2.new(math.sin(el * 1.3) * 0.6, 0)
		bgGrad.Rotation = 90 + math.sin(el * 0.5) * 12
	end))

	-- notifications (bottom-left)
	local holder = new("Frame", {
		Size = UDim2.new(0, 270, 1, -20),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -10),
		BackgroundTransparency = 1,
		ZIndex = 50,
		Parent = gui,
	})
	new("UIListLayout", {
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		Parent = holder,
	})
	LUME._holder, LUME._theme = holder, t

	-- toggle key
	local toggleKey = cfg.ToggleKey or Enum.KeyCode.RightShift
	Window:_track(UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == toggleKey then
			Window:Toggle()
		end
	end))

	-- pill
	if cfg.Pill ~= false then
		buildPill(Window, gui, t, logoId, cfg, gradients)
	else
		function Window:ShowPill() end
	end

	-- reveal after loading
	local function reveal()
		Window._ready = true
		main.Visible = true
		if Window._blur then
			tween(Window._blur, 0.7, { Size = Window._blurSize })
		end
		scale.Scale = 0.88
		tween(scale, 0.7, { Scale = 1 }, Back)
		tween(main, 0.5, { GroupTransparency = 0 })
		Window:ShowPill()
	end
	if cfg.LoadingScreen == false then
		reveal()
	else
		buildLoader(Window, gui, t, logoId, cfg, reveal, gradients)
	end

	return Window
end

return LUME
end)()
local function runEra2()
local genv = (getgenv and getgenv()) or _G
if not game:IsLoaded() then game.Loaded:Wait() end

-- ============================ services ============================
local cloneref = cloneref or function(x) return x end
local function svc(n) return cloneref(game:GetService(n)) end

local Players = svc("Players")
local RunService = svc("RunService")
local UIS = svc("UserInputService")
local TweenService = svc("TweenService")
local Lighting = svc("Lighting")
local Stats = svc("Stats")
local TeleportService = svc("TeleportService")
local HttpService = svc("HttpService")
local CoreGui = svc("CoreGui")
local Workspace = svc("Workspace")

local LP = Players.LocalPlayer

local setclip = (type(setclipboard) == "function" and setclipboard) or (type(toclipboard) == "function" and toclipboard) or (type(set_clipboard) == "function" and set_clipboard)
local hasDrawing = pcall(function() return Drawing.new end)


-- ============================ LUME window + theme bridge ============================
local LW = LUME:CreateWindow({ Name = "LUME", Version = "v3.0", ToggleKey = Enum.KeyCode.RightShift })
local LT = LW.Theme
local PAPER = LT.Background
local SIDE = LT.Primary
local INK = LT.Text
local TILE = LT.Row
local HOVER = LT.Hover
local LINE = LT.Track
local MUTED = LT.Muted
local ACCENT = LT.Accent
local ACCENT2 = LT.Accent:Lerp(LT.Background, 0.5)
local GOOD, WARN, BAD = LT.Good, LT.Warn, LT.Bad
local LOGO = "rbxassetid://" .. tostring(LUME.LogoId)

local Forge = {}
local Conns, Cleanups = {}, {}
local function conn(c) Conns[#Conns + 1] = c return c end
local function addCleanup(fn) Cleanups[#Cleanups + 1] = fn end
local function weak() return setmetatable({}, {__mode = "k"}) end

-- ============================ ui helpers ============================
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function corner(o, r) return new("UICorner", {CornerRadius = UDim.new(0, r)}, o) end
local function stroke(o, c, t) return new("UIStroke", {Color = c or LINE, Thickness = t or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, o) end
local function label(parent, props)
	local d = {BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 14, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, Text = ""}
	for k, v in pairs(props) do d[k] = v end
	return new("TextLabel", d, parent)
end
local function tween(o, t, p) TweenService:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quad), p):Play() end

local function getGuiParent()
	if type(gethui) == "function" then
		local ok, h = pcall(gethui)
		if ok and h then return h end
	end
	local ok = pcall(function() local t = Instance.new("Folder") t.Parent = CoreGui t:Destroy() end)
	if ok then return CoreGui end
	return LP:WaitForChild("PlayerGui")
end
local function randName() return HttpService:GenerateGUID(false):gsub("%-", ""):sub(1, 12) end

local guiParent = getGuiParent()
local gui = new("ScreenGui", {Name = randName(), ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = true, DisplayOrder = 999})
pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
gui.Parent = guiParent
local espFolder = new("Folder", {Name = randName()}, guiParent)

-- ============================ toast ============================
local lastToast
local function notify(text)
	if lastToast then lastToast:Destroy() end
	local t = label(gui, {AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), AutomaticSize = Enum.AutomaticSize.XY, BackgroundTransparency = 0,
		BackgroundColor3 = PAPER, Font = Enum.Font.GothamMedium, TextSize = 14, Text = text, ZIndex = 50, TextXAlignment = Enum.TextXAlignment.Center})
	t.Position = UDim2.new(0.5, 0, 1, 20)
	TweenService:Create(t, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position = UDim2.new(0.5, 0, 1, -24)}):Play()
	new("UIPadding", {PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9)}, t)
	corner(t, 8) stroke(t, LINE)
	lastToast = t
	task.delay(2.2, function()
		if t.Parent then
			tween(t, 0.3, {BackgroundTransparency = 1, TextTransparency = 1})
			task.delay(0.35, function() t:Destroy() end)
		end
	end)
end

-- topLimit: how far above the screen the top edge may go (default -2). A number, or a function returning one, in screen pixels. Lets a window be dragged up until only its drag bar is left on screen.
local function clampOnScreen(target, scaleObj, topLimit)
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local vp, pos, size = cam.ViewportSize, target.AbsolutePosition, target.AbsoluteSize
	local s = scaleObj and scaleObj.Scale or 1
	local margin = 40
	local top = type(topLimit) == "function" and topLimit() or topLimit or -2
	local dx, dy = 0, 0
	if pos.X + size.X < margin then dx = margin - (pos.X + size.X) elseif pos.X > vp.X - margin then dx = (vp.X - margin) - pos.X end
	if pos.Y < top then dy = top - pos.Y elseif pos.Y > vp.Y - margin then dy = (vp.Y - margin) - pos.Y end
	if dx ~= 0 or dy ~= 0 then target.Position = target.Position + UDim2.fromOffset(dx / s, dy / s) end
end

local function draggable(handle, target, scaleObj, onClick, topLimit)
	local dragging, dragStart, startPos, moved = false, nil, nil, false
	local function applyDrag(pos)
		local d = pos - dragStart
		if d.Magnitude > 5 then moved = true end
		if moved then
			local s = scaleObj and scaleObj.Scale or 1
			target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X / s, startPos.Y.Scale, startPos.Y.Offset + d.Y / s)
			clampOnScreen(target, scaleObj, topLimit)
		end
	end
	handle.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, moved, dragStart, startPos = true, false, i.Position, target.Position
			local c
			c = i.Changed:Connect(function()
				if i.UserInputState == Enum.UserInputState.End then
					dragging = false
					c:Disconnect()
					if onClick and not moved then onClick() end
				elseif dragging and i.UserInputType == Enum.UserInputType.Touch then
					applyDrag(i.Position) -- the touch object itself keeps updating, so the drag follows the finger even over Roblox's top bar
				end
			end)
		end
	end)
	conn(UIS.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			applyDrag(i.Position)
		end
	end))
end

-- window handles the feature code expects
local win = LW._main
local uiScale = LW._scale
local bgGrad, bgImage, fx = LW._bgGrad, LW._bgImage, LW._dust
local tabs = {}
local function allGuiDescendants()
	local a = gui:GetDescendants()
	for _, d in ipairs(LW.Gui:GetDescendants()) do a[#a + 1] = d end
	return a
end


-- ============================ widgets ============================
local UI = {}
local order = weak()
local function nextOrder(page) order[page] = (order[page] or 0) + 1 return order[page] end
local function row(page, h)
	local f = new("Frame", {BackgroundColor3 = TILE, BackgroundTransparency = 0.12, Size = UDim2.new(1, 0, 0, h or 40), BorderSizePixel = 0, LayoutOrder = nextOrder(page)}, page)
	corner(f, 8) stroke(f)
	return f
end
local function isPress(i) return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch end

function UI.Header(page, text)
	local l = label(page, {Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, Text = string.upper(text), TextSize = 11, TextColor3 = ACCENT2,
		Font = Enum.Font.GothamBold, LayoutOrder = nextOrder(page), BackgroundTransparency = 0.2, BackgroundColor3 = PAPER})
	new("UIPadding", {PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9)}, l)
	corner(l, 6)
	return l
end

function UI.Info(page, text)
	local l = label(page, {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = text, TextSize = 12, TextColor3 = MUTED, LayoutOrder = nextOrder(page),
		TextWrapped = true, BackgroundTransparency = 0.25, BackgroundColor3 = PAPER})
	new("UIPadding", {PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5)}, l)
	corner(l, 6)
	return l
end

function UI.Toggle(page, text, default, cb)
	local r = row(page, 40)
	label(r, {Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -70, 1, 0), Text = text})
	local sw = new("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(40, 22), BackgroundColor3 = LINE}, r)
	corner(sw, 11)
	local swGlow = stroke(sw, ACCENT, 3)
	swGlow.Transparency = 1
	local knob = new("Frame", {Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = INK}, sw)
	corner(knob, 8)
	local state = false
	local function set(v, silent)
		state = v and true or false
		tween(sw, 0.15, {BackgroundColor3 = state and ACCENT or LINE})
		tween(swGlow, 0.2, {Transparency = state and 0.55 or 1})
		tween(knob, 0.15, {Position = state and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3), BackgroundColor3 = state and PAPER or INK})
		if not silent and cb then task.spawn(cb, state) end
	end
	local hit = new("TextButton", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = ""}, r)
	hit.MouseEnter:Connect(function() tween(r, 0.12, {BackgroundColor3 = HOVER}) end)
	hit.MouseLeave:Connect(function() tween(r, 0.12, {BackgroundColor3 = TILE}) end)
	hit.MouseButton1Click:Connect(function() set(not state) end)
	set(default, not default)
	return {Set = set, Get = function() return state end}
end

function UI.Slider(page, text, min, max, default, cb, suffix, step)
	suffix = suffix or ""
	step = step or 1
	local r = row(page, 54)
	label(r, {Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -90, 0, 18), Text = text})
	local val = label(r, {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 6), Size = UDim2.fromOffset(70, 18), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = MUTED})
	local track = new("Frame", {Position = UDim2.new(0, 12, 0, 36), Size = UDim2.new(1, -24, 0, 6), BackgroundColor3 = LINE}, r)
	corner(track, 3)
	local fill = new("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = ACCENT}, track)
new("UIGradient", {Color = ColorSequence.new({ColorSequenceKeypoint.new(0, ACCENT), ColorSequenceKeypoint.new(1, ACCENT2)})}, fill)
	corner(fill, 3)
	local knob = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = INK}, track)
	corner(knob, 7)
	local value = default
	local function show(v)
		value = math.clamp(v, min, max)
		local a = (value - min) / (max - min)
		fill.Size = UDim2.fromScale(a, 1)
		knob.Position = UDim2.fromScale(a, 0.5)
		val.Text = (step < 1 and string.format("%.2f", value) or tostring(value)) .. suffix
	end
	show(default)
	local dragging = false
	local function fromX(x)
		local a = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		show(math.floor((min + (max - min) * a) / step + 0.5) * step)
		if cb then cb(value) end
	end
	local hit = new("TextButton", {BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 28), Text = ""}, r)
	hit.InputBegan:Connect(function(i)
		if isPress(i) then
			dragging = true
			pcall(function() page.ScrollingEnabled = false end)
			fromX(i.Position.X)
		end
	end)
	conn(UIS.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then fromX(i.Position.X) end
	end))
	conn(UIS.InputEnded:Connect(function(i)
		if dragging and isPress(i) then
			dragging = false
			pcall(function() page.ScrollingEnabled = true end)
		end
	end))
	return {Set = function(v, fire) show(v) if fire and cb then cb(value) end end, Get = function() return value end}
end

function UI.Button(page, text, cb)
	local b = new("TextButton", {Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = TILE, BackgroundTransparency = 0.12, Text = text, TextColor3 = INK, Font = Enum.Font.GothamMedium, TextSize = 14,
		AutoButtonColor = false, LayoutOrder = nextOrder(page), ClipsDescendants = true}, page)
	corner(b, 8)
	local bst = stroke(b)
	local bsc = new("UIScale", {}, b)
	b.MouseEnter:Connect(function() tween(b, 0.12, {BackgroundColor3 = HOVER}) tween(bst, 0.15, {Color = ACCENT2}) end)
	b.MouseLeave:Connect(function()
		tween(b, 0.12, {BackgroundColor3 = TILE}) tween(bst, 0.2, {Color = LINE})
		TweenService:Create(bsc, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	end)
	b.MouseButton1Down:Connect(function() tween(bsc, 0.08, {Scale = 0.97}) end)
	b.MouseButton1Up:Connect(function() TweenService:Create(bsc, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play() end)
	b.MouseButton1Click:Connect(function()
		local d = (b.AbsoluteSize.X / math.max(uiScale.Scale, 0.1)) * 1.3
		local rp = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 0), BackgroundColor3 = INK,
			BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 2}, b)
		corner(rp, 999)
		tween(rp, 0.45, {Size = UDim2.fromOffset(d, d), BackgroundTransparency = 1})
		task.delay(0.5, function() rp:Destroy() end)
		if cb then task.spawn(cb, b) end
	end)
	return b
end

function UI.Input(page, placeholder, btnText, cb, default)
	local r = row(page, 42)
	local box = new("TextBox", {Position = UDim2.fromOffset(8, 7), Size = UDim2.new(1, -112, 0, 28), BackgroundColor3 = PAPER, PlaceholderText = placeholder, PlaceholderColor3 = MUTED,
		Text = default or "", TextColor3 = INK, ClearTextOnFocus = false, Font = Enum.Font.Gotham, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left}, r)
	new("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}, box)
	corner(box, 6) stroke(box, LINE)
	local btn = new("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(88, 28), BackgroundColor3 = ACCENT, Text = btnText,
		TextColor3 = PAPER, Font = Enum.Font.GothamBold, TextSize = 13, AutoButtonColor = false}, r)
	corner(btn, 6)
	btn.MouseButton1Click:Connect(function() cb(box.Text, box) end)
	box.FocusLost:Connect(function(enter) if enter then cb(box.Text, box) end end)
	return box
end


-- ============================ category tabs: LEFT sidebar tab + chips on TOP ============================
local function makeCatTab(tabName)
	local ltab = LW:CreateTab(tabName, nil, true)
	tabs[tabName] = ltab.Group
	local T, cats = {}, {}
	function T.select(id)
		local c = cats[id]
		if c then ltab:SelectCategory(c) end
	end
	function T.add(id, pillText, fullName)
		local cat = ltab:CreateCategory(pillText or id)
		cats[id] = cat
		return cat.Page
	end
	return T
end

-- ============================ UNIVERSAL ============================
local uniTab = makeCatTab("Universal")
local Cats, catOrder = {}, {}
local function selectCat(id) uniTab.select(id) end
local function addCategory(id, pillText, fullName)
	local page = uniTab.add(id, pillText, fullName)
	Cats[id] = {page = page}
	catOrder[#catOrder + 1] = id
	return page
end


local pGeneral = addCategory("General", "General", "General / Client / Utility")
local pMove = addCategory("Movement", "Movement", "Movement / Flight / Noclip")
local pWay = addCategory("Waypoints", "Waypoints", "Waypoints")
local pTele = addCategory("Teleport", "Teleport", "Teleportation / Character Positioning")
local pEsp = addCategory("ESP", "ESP", "ESP / Visuals / X-Ray")

-- ============================ character helpers ============================
local function hum() local c = LP.Character return c and c:FindFirstChildOfClass("Humanoid") end
local function root() local c = LP.Character return c and c:FindFirstChild("HumanoidRootPart") end

-- ============================ 1. GENERAL ============================
UI.Header(pGeneral, "Client")

do -- anti afk
	local c
	UI.Toggle(pGeneral, "Anti-AFK", false, function(on)
		if c then c:Disconnect() c = nil end
		if on then
			local VU = svc("VirtualUser")
			c = LP.Idled:Connect(function()
				VU:CaptureController()
				VU:ClickButton2(Vector2.new())
			end)
		end
	end)
	addCleanup(function() if c then c:Disconnect() end end)
end

do -- fullbright
	local c, saved
	local function setFB(on)
		if c then c:Disconnect() c = nil end
		if on then
			saved = saved or {Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime, FogEnd = Lighting.FogEnd, GlobalShadows = Lighting.GlobalShadows,
				Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient}
			c = RunService.RenderStepped:Connect(function()
				Lighting.Brightness = 2
				Lighting.ClockTime = 14
				Lighting.FogEnd = 1e6
				Lighting.GlobalShadows = false
				Lighting.Ambient = Color3.fromRGB(190, 190, 190)
				Lighting.OutdoorAmbient = Color3.fromRGB(190, 190, 190)
			end)
		elseif saved then
			for k, v in pairs(saved) do pcall(function() Lighting[k] = v end) end
			saved = nil
		end
	end
	UI.Toggle(pGeneral, "Fullbright", false, setFB)
	addCleanup(function() setFB(false) end)
end

do -- fov
	local locked, fov = false, 70
	conn(RunService.RenderStepped:Connect(function()
		local cam = Workspace.CurrentCamera
		if locked and cam then cam.FieldOfView = fov end
	end))
	local sl = UI.Slider(pGeneral, "Field of View", 30, 120, 70, function(v) locked, fov = true, v end)
	UI.Button(pGeneral, "Reset FOV", function() locked, fov = false, 70 sl.Set(70) if Workspace.CurrentCamera then Workspace.CurrentCamera.FieldOfView = 70 end end)
	addCleanup(function() locked = false end)
end

if type(setfpscap) == "function" then
	UI.Slider(pGeneral, "FPS Cap", 30, 360, 60, function(v) pcall(setfpscap, v) end)
end

UI.Header(pGeneral, "Server")
UI.Button(pGeneral, "Rejoin Server", function()
	notify("Rejoining...")
	if #Players:GetPlayers() <= 1 then
		TeleportService:Teleport(game.PlaceId, LP)
	else
		TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP)
	end
end)
UI.Button(pGeneral, "Server Hop", function()
	notify("Searching servers...")
	task.spawn(function()
		local ok, res = pcall(function()
			return HttpService:JSONDecode(game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"))
		end)
		if not ok or type(res) ~= "table" or not res.data then notify("Server list unavailable") return end
		local choices = {}
		for _, s in ipairs(res.data) do
			if s.id ~= game.JobId and s.playing and s.maxPlayers and s.playing < s.maxPlayers then choices[#choices + 1] = s.id end
		end
		if #choices == 0 then notify("No other servers found") return end
		TeleportService:TeleportToPlaceInstance(game.PlaceId, choices[math.random(#choices)], LP)
	end)
end)
UI.Button(pGeneral, "Reset Character", function() local h = hum() if h then h.Health = 0 end end)
UI.Button(pGeneral, "Copy Place ID / Job ID", function()
	if setclip then setclip("PlaceId: " .. game.PlaceId .. "\nJobId: " .. game.JobId) notify("Copied") else notify("Clipboard not supported") end
end)
UI.Header(pGeneral, "Script")
UI.Button(pGeneral, "Unload LUME", function() Forge.Unload() end)

-- ============================ 2. MOVEMENT ============================
Forge._kb = {}
UI.Header(pMove, "Speed / Jump")
do
	local wsOn, wsVal, jpOn, jpVal, origWS, origJP = false, 50, false, 100, 16, 50
	conn(RunService.Heartbeat:Connect(function()
		local h = hum()
		if not h then return end
		if wsOn then h.WalkSpeed = wsVal end
		if jpOn then h.UseJumpPower = true h.JumpPower = jpVal end
	end))
	Forge._kb.Walk = UI.Toggle(pMove, "WalkSpeed", false, function(on)
		local h = hum()
		if on then if h then origWS = h.WalkSpeed end else if h then h.WalkSpeed = origWS end end
		wsOn = on
	end)
	Forge._kb.WalkVal = UI.Slider(pMove, "WalkSpeed value", 16, 300, 50, function(v) wsVal = v end)
	Forge._kb.JumpP = UI.Toggle(pMove, "JumpPower", false, function(on)
		local h = hum()
		if on then if h then origJP = h.JumpPower end else if h then h.JumpPower = origJP end end
		jpOn = on
	end)
	Forge._kb.JumpVal = UI.Slider(pMove, "JumpPower value", 50, 400, 100, function(v) jpVal = v end)
	addCleanup(function()
		wsOn, jpOn = false, false
		local h = hum()
		if h then h.WalkSpeed = origWS h.JumpPower = origJP end
	end)
end

do -- infinite jump
	local on = false
	conn(UIS.JumpRequest:Connect(function()
		if on then local h = hum() if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end end
	end))
	Forge._kb.InfJump = UI.Toggle(pMove, "Infinite Jump", false, function(v) on = v end)
end

UI.Header(pMove, "Flight")
local Fly = {on = false, speed = 60}
do
	local c, bv, bg
	local function stop()
		if c then c:Disconnect() c = nil end
		if bv then bv:Destroy() bv = nil end
		if bg then bg:Destroy() bg = nil end
		local h = hum()
		if h then h.PlatformStand = false end
	end
	local function start()
		stop()
		local r, h = root(), hum()
		if not r or not h then return end
		bv = new("BodyVelocity", {MaxForce = Vector3.new(1e9, 1e9, 1e9), Velocity = Vector3.zero}, r)
		bg = new("BodyGyro", {MaxTorque = Vector3.new(1e9, 1e9, 1e9), P = 1e4, D = 500, CFrame = r.CFrame}, r)
		h.PlatformStand = true
		c = RunService.RenderStepped:Connect(function()
			local cam = Workspace.CurrentCamera
			local rr, hh = root(), hum()
			if not (cam and rr and hh and bv and bg) then return end
			local cf = cam.CFrame
			local look = cf.LookVector
			local flatLook = Vector3.new(look.X, 0, look.Z)
			local flatRight = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z)
			flatLook = flatLook.Magnitude > 0 and flatLook.Unit or Vector3.zero
			flatRight = flatRight.Magnitude > 0 and flatRight.Unit or Vector3.zero
			local md = hh.MoveDirection
			local vel = look * md:Dot(flatLook) + cf.RightVector * md:Dot(flatRight)
			if not UIS:GetFocusedTextBox() then
				if UIS:IsKeyDown(Enum.KeyCode.Space) or UIS:IsKeyDown(Enum.KeyCode.E) then vel += Vector3.yAxis end
				if UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.Q) then vel -= Vector3.yAxis end
			end
			bv.Velocity = vel * Fly.speed
			if flatLook.Magnitude > 0 then bg.CFrame = CFrame.lookAt(rr.Position, rr.Position + flatLook) end
		end)
	end
	Fly.set = function(v)
		Fly.on = v
		if v then start() else stop() end
	end
	conn(LP.CharacterAdded:Connect(function()
		if Fly.on then task.wait(0.6) if Fly.on then start() end end
	end))
	addCleanup(stop)
end
local flyToggle = UI.Toggle(pMove, "Fly", false, function(v) Fly.set(v) end)
Forge._kb.Fly = flyToggle
Forge._kb.FlyVal = UI.Slider(pMove, "Fly speed", 10, 300, 60, function(v) Fly.speed = v end)
UI.Info(pMove, "Fly: move with joystick/WASD toward the camera. Space/E = up, Ctrl/Q = down.")

UI.Header(pMove, "Collision")
do
	local nc = {conn = nil, orig = weak()}
	local function set(v)
		if nc.conn then nc.conn:Disconnect() nc.conn = nil end
		if v then
			nc.conn = RunService.Stepped:Connect(function()
				local ch = LP.Character
				if not ch then return end
				for _, p in ipairs(ch:GetDescendants()) do
					if p:IsA("BasePart") then
						if nc.orig[p] == nil then nc.orig[p] = p.CanCollide end
						p.CanCollide = false
					end
				end
			end)
		else
			for p, v0 in pairs(nc.orig) do pcall(function() p.CanCollide = v0 end) end
			nc.orig = weak()
		end
	end
	Forge._kb.Noclip = UI.Toggle(pMove, "Noclip", false, set)
	addCleanup(function() set(false) end)
end

UI.Header(pMove, "Physics")
do
	local orig = Workspace.Gravity
	local gs = UI.Slider(pMove, "Gravity", 0, 400, math.floor(orig + 0.5), function(v) Workspace.Gravity = v end)
	UI.Button(pMove, "Reset Gravity", function() Workspace.Gravity = orig gs.Set(math.floor(orig + 0.5)) end)
	addCleanup(function() Workspace.Gravity = orig end)
end

-- ============================ 4. TELEPORT (helpers first; waypoints use them) ============================
local lastCF
local function teleportTo(cf)
	local r = root()
	if not r then notify("Character not loaded") return false end
	lastCF = r.CFrame
	r.CFrame = cf
	return true
end

local function findPlayer(q)
	q = string.lower(q or "")
	if q == "" then return end
	local partial
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP then
			local n, d = p.Name:lower(), p.DisplayName:lower()
			if n == q or d == q then return p end
			if not partial and (n:sub(1, #q) == q or d:sub(1, #q) == q) then partial = p end
		end
	end
	if partial then return partial end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP and (p.Name:lower():find(q, 1, true) or p.DisplayName:lower():find(q, 1, true)) then return p end
	end
end

-- ============================ 3. WAYPOINTS ============================
local waypoints = {}
local wpFile = "forge_era2_waypoints_" .. game.PlaceId .. ".json"
local function saveWaypoints()
	if type(writefile) ~= "function" then return end
	local out = {}
	for _, w in ipairs(waypoints) do out[#out + 1] = {name = w.name, x = w.pos.X, y = w.pos.Y, z = w.pos.Z} end
	pcall(function() writefile(wpFile, HttpService:JSONEncode(out)) end)
end
local function loadWaypoints()
	if type(isfile) ~= "function" or type(readfile) ~= "function" then return end
	pcall(function()
		if isfile(wpFile) then
			for _, w in ipairs(HttpService:JSONDecode(readfile(wpFile))) do
				waypoints[#waypoints + 1] = {name = w.name, pos = Vector3.new(w.x, w.y, w.z)}
			end
		end
	end)
end
loadWaypoints()

local wpList
local function rebuildWaypoints()
	for _, ch in ipairs(wpList:GetChildren()) do
		if ch:IsA("GuiObject") then ch:Destroy() end
	end
	if #waypoints == 0 then
		label(wpList, {Size = UDim2.new(1, 0, 0, 20), Text = "No waypoints saved yet.", TextColor3 = MUTED, TextSize = 12})
		return
	end
	for i, w in ipairs(waypoints) do
		local r = new("Frame", {Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = TILE, BackgroundTransparency = 0.12, LayoutOrder = i}, wpList)
		corner(r, 8) stroke(r)
		label(r, {Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -140, 0, 18), Text = w.name, Font = Enum.Font.GothamBold, TextTruncate = Enum.TextTruncate.AtEnd})
		label(r, {Position = UDim2.fromOffset(12, 25), Size = UDim2.new(1, -140, 0, 16), TextSize = 11, TextColor3 = MUTED,
			Text = string.format("%d, %d, %d", w.pos.X, w.pos.Y, w.pos.Z)})
		local tp = new("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -62, 0.5, 0), Size = UDim2.fromOffset(46, 28), BackgroundColor3 = INK, Text = "TP",
			TextColor3 = PAPER, Font = Enum.Font.GothamBold, TextSize = 13, AutoButtonColor = false}, r)
		corner(tp, 6)
		local del = new("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(48, 28), BackgroundColor3 = LINE, Text = "Del",
			TextColor3 = INK, Font = Enum.Font.GothamBold, TextSize = 13, AutoButtonColor = false}, r)
		corner(del, 6)
		tp.MouseButton1Click:Connect(function() if teleportTo(CFrame.new(w.pos)) then notify("Teleported to " .. w.name) end end)
		del.MouseButton1Click:Connect(function()
			table.remove(waypoints, i)
			saveWaypoints()
			rebuildWaypoints()
		end)
	end
end

UI.Header(pWay, "Save current position")
UI.Input(pWay, "Waypoint name (optional)", "Save", function(text, box)
	local r = root()
	if not r then notify("Character not loaded") return end
	local name = (text and text:match("%S")) and text or ("Waypoint " .. (#waypoints + 1))
	waypoints[#waypoints + 1] = {name = name, pos = r.Position}
	saveWaypoints()
	rebuildWaypoints()
	box.Text = ""
	notify("Saved: " .. name)
end)
UI.Button(pWay, "Clear All Waypoints", function()
	waypoints = {}
	saveWaypoints()
	rebuildWaypoints()
end)
UI.Header(pWay, "Saved waypoints")
wpList = new("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nextOrder(pWay)}, pWay)
new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, wpList)
rebuildWaypoints()

-- ============================ 4. TELEPORT (ui) ============================
UI.Header(pTele, "Players")
UI.Input(pTele, "Player name / display name", "Teleport", function(text)
	local p = findPlayer(text)
	local r = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	if not r then notify(p and "Player has no character" or "Player not found") return end
	if teleportTo(r.CFrame * CFrame.new(0, 0, 3)) then notify("Teleported to " .. p.DisplayName) end
end)
UI.Button(pTele, "Teleport to Random Player", function()
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then list[#list + 1] = p end
	end
	if #list == 0 then notify("No players available") return end
	local p = list[math.random(#list)]
	if teleportTo(p.Character.HumanoidRootPart.CFrame * CFrame.new(0, 0, 3)) then notify("Teleported to " .. p.DisplayName) end
end)

UI.Header(pTele, "Positioning")
UI.Input(pTele, "x, y, z", "Go", function(text)
	local x, y, z = tostring(text):match("(-?[%d%.]+)%s*,?%s*(-?[%d%.]+)%s*,?%s*(-?[%d%.]+)")
	x, y, z = tonumber(x), tonumber(y), tonumber(z)
	if not (x and y and z) then notify("Use format: x, y, z") return end
	if teleportTo(CFrame.new(x, y, z)) then notify("Teleported") end
end)
UI.Button(pTele, "Teleport to Spawn", function()
	local spawn
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("SpawnLocation") then spawn = d break end
	end
	if not spawn then notify("No spawn found") return end
	teleportTo(spawn.CFrame + Vector3.new(0, 4, 0))
end)
UI.Button(pTele, "Return to Previous Position", function()
	if not lastCF then notify("No previous position") return end
	local r = root()
	if not r then return end
	local cur = r.CFrame
	r.CFrame = lastCF
	lastCF = cur
end)
UI.Button(pTele, "Copy Current Position", function()
	local r = root()
	if not r then notify("Character not loaded") return end
	local p = r.Position
	if setclip then setclip(string.format("%.1f, %.1f, %.1f", p.X, p.Y, p.Z)) notify("Position copied") else notify("Clipboard not supported") end
end)

UI.Header(pTele, "Click Teleport")
do
	local tool, on = nil, false
	local function give()
		if tool then tool:Destroy() end
		tool = new("Tool", {Name = "Click TP", RequiresHandle = false, CanBeDropped = false, ToolTip = "Tap / click to teleport"})
		tool.Activated:Connect(function()
			local m = LP:GetMouse()
			if m and m.Hit then teleportTo(CFrame.new(m.Hit.Position + Vector3.new(0, 3, 0))) end
		end)
		tool.Parent = LP:FindFirstChildOfClass("Backpack")
	end
	UI.Toggle(pTele, "Click TP Tool", false, function(v)
		on = v
		if v then give() elseif tool then tool:Destroy() tool = nil end
	end)
	conn(LP.CharacterAdded:Connect(function()
		if on then task.wait(1) if on then give() end end
	end))
	addCleanup(function() if tool then tool:Destroy() end end)
	UI.Info(pTele, "Equip the 'Click TP' tool, then tap/click where you want to go.")
end

-- ============================ 5. ESP / VISUALS ============================
local ESP = {on = false, chams = true, names = true, dist = true, health = true, tracers = false, team = false, teamColor = false, max = 2000, color = Color3.new(1, 1, 1)}
local espObjs = {}
local function clearESP(plr)
	local o = espObjs[plr]
	if not o then return end
	pcall(function() o.hl:Destroy() end)
	pcall(function() o.bb:Destroy() end)
	if o.line then pcall(function() o.line:Remove() end) end
	espObjs[plr] = nil
end
local function clearAllESP() for plr in pairs(espObjs) do clearESP(plr) end end
local function makeESP(plr, c)
	local hl = new("Highlight", {Adornee = c, FillTransparency = 0.65, OutlineTransparency = 0, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop}, espFolder)
	local head = c:FindFirstChild("Head") or c:FindFirstChild("HumanoidRootPart")
	local bb = new("BillboardGui", {Adornee = head, AlwaysOnTop = true, Size = UDim2.fromOffset(220, 44), StudsOffset = Vector3.new(0, 2.6, 0), ResetOnSpawn = false}, espFolder)
	local tl = label(bb, {Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold, TextSize = 13, TextStrokeTransparency = 0.4, TextXAlignment = Enum.TextXAlignment.Center})
	local line
	if hasDrawing then
		local ok, l = pcall(function() local d = Drawing.new("Line") d.Thickness = 1.5 d.Visible = false return d end)
		if ok then line = l end
	end
	espObjs[plr] = {char = c, hl = hl, bb = bb, tl = tl, line = line}
end

do
	local acc = 0
	conn(RunService.RenderStepped:Connect(function(dt)
		acc += dt
		local textTick = acc >= 0.1
		if textTick then acc = 0 end
		if not ESP.on then return end
		local cam = Workspace.CurrentCamera
		local myRoot = root()
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LP then
				local c = plr.Character
				local pr = c and c:FindFirstChild("HumanoidRootPart")
				local d = (myRoot and pr) and (myRoot.Position - pr.Position).Magnitude or 0
				local skip = (not pr) or d > ESP.max or (ESP.team and plr.Team ~= nil and plr.Team == LP.Team)
				if skip then
					clearESP(plr)
				else
					local o = espObjs[plr]
					if not o or o.char ~= c or not o.hl.Parent then
						clearESP(plr)
						makeESP(plr, c)
						o = espObjs[plr]
					end
					local col = (ESP.teamColor and plr.Team) and plr.TeamColor.Color or ESP.color
					o.hl.Enabled = ESP.chams
					o.hl.FillColor, o.hl.OutlineColor = col, col
					o.bb.Enabled = ESP.names or ESP.dist or ESP.health
					o.tl.TextColor3 = col
					if textTick then
						local lines = {}
						if ESP.names then lines[#lines + 1] = plr.DisplayName end
						local info = {}
						if ESP.dist then info[#info + 1] = math.floor(d) .. " studs" end
						local h = c:FindFirstChildOfClass("Humanoid")
						if ESP.health and h then info[#info + 1] = math.floor(h.Health) .. " HP" end
						if #info > 0 then lines[#lines + 1] = table.concat(info, "  ·  ") end
						o.tl.Text = table.concat(lines, "\n")
					end
					if o.line then
						if ESP.tracers and cam then
							local v, vis = cam:WorldToViewportPoint(pr.Position)
							o.line.Visible = vis
							if vis then
								o.line.From = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y)
								o.line.To = Vector2.new(v.X, v.Y)
								o.line.Color = col
							end
						else
							o.line.Visible = false
						end
					end
				end
			end
		end
	end))
	conn(Players.PlayerRemoving:Connect(clearESP))
	addCleanup(clearAllESP)
end

UI.Header(pEsp, "Player ESP")
Forge._kb.ESP = UI.Toggle(pEsp, "Player ESP", false, function(v) ESP.on = v if not v then clearAllESP() end end)
UI.Toggle(pEsp, "Chams (highlight)", true, function(v) ESP.chams = v end)
UI.Toggle(pEsp, "Name tags", true, function(v) ESP.names = v end)
UI.Toggle(pEsp, "Distance", true, function(v) ESP.dist = v end)
UI.Toggle(pEsp, "Health", true, function(v) ESP.health = v end)
if hasDrawing then UI.Toggle(pEsp, "Tracers", false, function(v) ESP.tracers = v end) end
UI.Toggle(pEsp, "Hide teammates", false, function(v) ESP.team = v end)
UI.Toggle(pEsp, "Use team colors", false, function(v) ESP.teamColor = v end)
UI.Slider(pEsp, "Max distance", 100, 5000, 2000, function(v) ESP.max = v end, " studs")
do
	local presets = {
		{"White", Color3.fromRGB(255, 255, 255)}, {"Red", Color3.fromRGB(255, 70, 70)}, {"Green", Color3.fromRGB(80, 255, 120)},
		{"Blue", Color3.fromRGB(80, 150, 255)}, {"Yellow", Color3.fromRGB(255, 225, 80)}, {"Purple", Color3.fromRGB(190, 110, 255)}, {"Cyan", Color3.fromRGB(80, 230, 255)},
	}
	local idx = 1
	UI.Button(pEsp, "ESP Color: White (tap to change)", function(b)
		idx = idx % #presets + 1
		ESP.color = presets[idx][2]
		b.Text = "ESP Color: " .. presets[idx][1] .. " (tap to change)"
	end)
end

UI.Header(pEsp, "X-Ray")
do
	local xr = {on = false, amount = 0.6, parts = weak(), addConn = nil}
	local function isChar(p)
		local m = p:FindFirstAncestorOfClass("Model")
		return m ~= nil and m:FindFirstChildOfClass("Humanoid") ~= nil
	end
	local function apply(p)
		if p:IsA("BasePart") and not p:IsA("Terrain") and not xr.parts[p] and not isChar(p) then
			xr.parts[p] = true
			p.LocalTransparencyModifier = xr.amount
		end
	end
	local function disable()
		xr.on = false
		if xr.addConn then xr.addConn:Disconnect() xr.addConn = nil end
		for p in pairs(xr.parts) do pcall(function() p.LocalTransparencyModifier = 0 end) end
		xr.parts = weak()
	end
	local function enable()
		xr.on = true
		task.spawn(function()
			local n = 0
			for _, d in ipairs(Workspace:GetDescendants()) do
				if not xr.on then return end
				apply(d)
				n += 1
				if n % 400 == 0 then task.wait() end
			end
		end)
		xr.addConn = Workspace.DescendantAdded:Connect(function(d) task.defer(apply, d) end)
	end
	Forge._kb.XRay = UI.Toggle(pEsp, "X-Ray (see through walls)", false, function(v) if v then enable() else disable() end end)
	UI.Slider(pEsp, "X-Ray transparency", 10, 90, 60, function(v)
		xr.amount = v / 100
		if xr.on then for p in pairs(xr.parts) do pcall(function() p.LocalTransparencyModifier = xr.amount end) end end
	end, "%")
	addCleanup(disable)
end


-- ============================ shared join helper (Friends) ============================
local GuiService = svc("GuiService")
local lastTpFail, lastJoinLink
local TP_REASONS = {
	Unauthorized = "private server / restricted place, or they have joins turned off",
	GameFull = "that server is full",
	GameNotFound = "that server no longer exists",
	GameEnded = "that server just shut down",
	Flooded = "Roblox is rate limiting teleports, try again in a moment",
	IsTeleporting = "a teleport is already in progress",
	Failure = "Roblox couldn't start the teleport",
	PrivateServer = "it's a private server",
	DisabledGameJoin = "the game doesn't allow joining",
}
conn(TeleportService.TeleportInitFailed:Connect(function(plr, result, msg)
	if plr ~= LP then return end
	local key = tostring(result):match("[^%.]+$") or tostring(result)
	lastTpFail = {key = key, text = TP_REASONS[key] or ("Roblox refused the teleport (" .. key .. ")")}
end))

local joining = false
-- Tries, in order: 1) the friend's exact server  2) the game itself  3) copies/opens a join link (only if both fail)
local function joinGame(placeId, jobId, name, rootPlaceId)
	name = name or "friend"
	placeId = tonumber(placeId)
	rootPlaceId = tonumber(rootPlaceId)
	jobId = (jobId ~= nil and tostring(jobId) ~= "") and tostring(jobId) or nil
	if not placeId then notify("Can't join " .. name .. ": no place ID") return end
	if joining then notify("Already joining, please wait...") return end
	joining = true

	local link = "https://www.roblox.com/games/start?placeId=" .. placeId .. (jobId and ("&gameInstanceId=" .. jobId) or "")
	lastJoinLink = link

	-- runs one teleport call; returns true if Roblox accepted it (no TeleportInitFailed within 6s), or false + reason
	local function attempt(fn)
		lastTpFail = nil
		local okC, errC = pcall(fn)
		if not okC then return false, tostring(errC) end
		local t0 = tick()
		while tick() - t0 < 6 do
			if lastTpFail then return false, lastTpFail.text end
			task.wait(0.2)
		end
		return true
	end

	task.spawn(function()
		local reasonExact, reasonPlace

		-- 1) exact server (works across experiences as well as inside the current one)
		if jobId then
			notify("Joining " .. name .. "'s server...")
			local ok, why = attempt(function() TeleportService:TeleportToPlaceInstance(placeId, jobId, LP) end)
			if ok then notify("Teleport requested - loading " .. name .. "'s game...") joining = false return end
			reasonExact = why
			notify("Couldn't join their exact server (" .. tostring(why) .. "). Trying the game itself...")
		else
			notify("Joining " .. name .. "'s game...")
		end

		-- 2) the experience itself (sub-place first, then its root place if we know it)
		local candidates = {placeId}
		if rootPlaceId and rootPlaceId ~= placeId then candidates[#candidates + 1] = rootPlaceId end
		for _, pid in ipairs(candidates) do
			local ok, why = attempt(function() TeleportService:Teleport(pid, LP) end)
			if ok then notify("Teleport requested - loading the game...") joining = false return end
			reasonPlace = why
		end

		-- 3) both methods failed: give the link and explain why
		if setclip then pcall(setclip, link) end
		local opened = pcall(function() GuiService:OpenBrowserWindow(link) end)
		notify("Couldn't teleport to " .. name .. ": " .. tostring(reasonPlace or reasonExact) .. ". " ..
			(setclip and "Join link copied to your clipboard" or "Join link: " .. link) .. (opened and " (and opened)." or "."))
		joining = false
	end)
end

-- ============================ MM2 TAB (ported from ForgeMMV) ============================
local MM2Ext = {}

do
	local MM2Tab = makeCatTab("MM2")
	MM2Ext.add = MM2Tab.add
	local mm2Pages = {
		ESP = MM2Tab.add("ESP", "ESP", "ESP"),
		Aim = MM2Tab.add("Aim", "Aim", "Aim"),
		Combat = MM2Tab.add("Combat", "Combat", "Combat"),
		Move = MM2Tab.add("Move", "Move", "Move"),
		World = MM2Tab.add("World", "World", "World"),
		Extras = MM2Tab.add("Extras", "Extras", "Extras"),
		Tracker = MM2Tab.add("Tracker", "Tracker", "Tracker"),
	}
	for _, pg in pairs(mm2Pages) do pg:SetAttribute("mm2page", true) end
	MM2Tab.select("ESP")

	local ok, err = xpcall(function()

		local outerNotify = notify
		local UserInputService = svc("UserInputService")
		local TextChatService = svc("TextChatService")
		local StarterGui = svc("StarterGui")

		-- separate overlay ScreenGui for the MM2 tab (FOV circle, tracers, AIM button, role HUD)
		local Gui = new("ScreenGui", {Name = randName(), ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 998, ZIndexBehavior = Enum.ZIndexBehavior.Sibling})
		pcall(function() if syn and syn.protect_gui then syn.protect_gui(Gui) end end)
		Gui.Parent = guiParent

		-- "Mini" proxy: Visible = true while the FORGE window is closed (the role HUD shows only then)
		local Mini = Instance.new("Frame")
		Mini.Visible = not win.Visible
		conn(win:GetPropertyChangedSignal("Visible"):Connect(function() Mini.Visible = not win.Visible end))

		local Hop = {busy = false, tried = {}, cmds = {}}
		function Hop.note(page, text) return UI.Info(page, text) end
		local function makePage(name) return mm2Pages[name] end
		local function notify(text, color) outerNotify(tostring(text)) end

		local THEME = {
			Bg      = Color3.fromRGB(8, 8, 10),
			Panel   = Color3.fromRGB(22, 22, 25),
			Off     = Color3.fromRGB(48, 48, 53),
			Accent  = Color3.fromRGB(245, 245, 245),
			Accent2 = Color3.fromRGB(110, 110, 118),
			Text    = Color3.fromRGB(240, 240, 244),
			Sub     = Color3.fromRGB(140, 140, 148),
			White   = Color3.fromRGB(255, 255, 255),
		}

		local PRESETS = {
			["Monochrome"]   = { Color3.fromRGB(245, 245, 245), Color3.fromRGB(110, 110, 118) },
			["Cyber Cyan"]   = { Color3.fromRGB(0, 229, 255),  Color3.fromRGB(150, 90, 255) },
			["Neon Orange"]  = { Color3.fromRGB(255, 128, 0),  Color3.fromRGB(255, 45, 110) },
			["Matrix Green"] = { Color3.fromRGB(0, 255, 95),   Color3.fromRGB(0, 130, 60) },
			["Deep Purple"]  = { Color3.fromRGB(165, 95, 255), Color3.fromRGB(80, 40, 210) },
			["Blood Red"]    = { Color3.fromRGB(255, 40, 55),  Color3.fromRGB(130, 0, 20) },
		}
		local PRESET_ORDER = { "Monochrome", "Cyber Cyan", "Neon Orange", "Matrix Green", "Deep Purple", "Blood Red" }
		local CurrentTheme = "Monochrome"

		local ROLE_COLORS = {
			Murderer = Color3.fromRGB(255, 50, 50),
			Sheriff  = Color3.fromRGB(50, 150, 255),
			Innocent = Color3.fromRGB(50, 255, 100),
		}

		--// Config ----------------------------------------------------------------
		local Config = {
			ESP    = { Murderer = false, Sheriff = false, Gun = false, Tracers = false, Toast = true, Chat = false },
			Aim    = { Enabled = false, Speed = 12, Prediction = false, PredictionTime = 0.1, TouchHold = true },
			Silent = { Enabled = false, FOV = 120, ShowFOV = true },
			Auto   = { Enabled = false, Radius = 60, WallCheck = true },
			Hitbox = { Enabled = false, Size = 8, Target = "Murderer" },
			Reach  = { Enabled = false, Size = 10, Tool = "Knife" },
			Move   = {
				WalkEnabled = false, WalkSpeed = 32, JumpEnabled = false, JumpPower = 80,
				InfJump = false, Noclip = false, AutoGun = false, ReturnAfter = true,
			},
			Kill   = { Enabled = false, Delay = 0.3, Return = true },
			World  = { Fullbright = false, NoFog = false, FPS = false },
			AntiAim = { Enabled = false }, -- rotates your character so aim-predicting players/bots are thrown off
			Cosmetic = { Trail = false, KillFX = false, KillSoundId = "" },
			Spectate = { Enabled = false, Target = "Murderer" },
			Watch   = { Enabled = false, AutoHop = false },
			System  = { AntiAFK = false },
			UI      = { HopButton = true },
			Visual  = {
				Enabled = false, Preset = "Off", Bloom = 1.2, Contrast = 0.2, Saturation = 0.1, Blur = 0,
				Scanlines = false, Aberration = false, Vignette = false,
				Shadows = "Default", Sky = "Off", SkyId = "",
			},
			Trade   = { Mine = "", Theirs = "", Values = "", Margin = 10 },
			Tracker = { HUD = true, Weight = 0.5 },
			Weather = {
				Type = "Off", Intensity = 1, Wind = 0, Audio = true, Volume = 0.5,
				IdRain = "", IdSnow = "", IdBlossoms = "", IdEmbers = "", IdLofi = "",
			},
			Dodge   = { Enabled = false, Range = 16, Distance = 9, Cooldown = 0.7, Jump = true, Thrown = true },
			Extras  = {
				XRay = false, XRayAlpha = 0.7,
				DeathCam = false,
				Profiler = false,
				Lead = false, LeadTime = 0.15,
				KnifePath = false, Chime = true,
				AutoDodge = false, DodgeMode = "Smart", DodgeWindow = 0.4,
				DodgeBullets = false, EvadeAim = false, AimAngle = 8,
				AutoThrow = false, ThrowRange = 60, ThrowCooldown = 1.5, KnifeSpeed = 100,
				ThrowStable = true, PingComp = 1.0,
				RoundTimer = false, TimerServer = true, TimerWarn = 30, TimerAlert = true,
			},
		}

		local Connections = {}
		local function track(conn)
			Connections[#Connections + 1] = conn
			return conn
		end

		-- Dot-path get/set on the Config table, used by the save/load config system below
		local function getPath(tbl, path)
			local cur = tbl
			for key in path:gmatch("[^.]+") do
				if type(cur) ~= "table" then return nil end
				cur = cur[key]
			end
			return cur
		end
		local function setPath(tbl, path, value)
			local keys = {}
			for key in path:gmatch("[^.]+") do keys[#keys + 1] = key end
			local cur = tbl
			for i = 1, #keys - 1 do
				if type(cur[keys[i]]) ~= "table" then return end
				cur = cur[keys[i]]
			end
			cur[keys[#keys]] = value
		end
		-- UI controls register themselves here (path -> setter) so Load Config can refresh the menu
		local ControlRegistry = {}

		local function new(class, props, parent)
			local inst = Instance.new(class)
			for k, v in pairs(props) do inst[k] = v end
			if parent and parent:GetAttribute("mm2page") and props.LayoutOrder == nil then inst.LayoutOrder = nextOrder(parent) end
			if parent then inst.Parent = parent end
			return inst
		end

		local function tween(obj, time, props, style, dir)
			local tw = TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
			tw:Play()
			return tw
		end

		local function corner(parent, radius)
			return new("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
		end

		local function stroke(parent, color, transparency, thickness)
			return new("UIStroke", {
				Color = color, Transparency = transparency, Thickness = thickness or 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}, parent)
		end

		-- Theme registry: any element that uses the accent registers a refresher here
		local ThemeHooks = {}
		local function onTheme(fn)
			ThemeHooks[#ThemeHooks + 1] = fn
			fn()
		end
		local function themed(inst, prop, key)
			onTheme(function() inst[prop] = THEME[key] end)
		end
		local function applyTheme(name)
			local p = PRESETS[name]
			if not p then return end
			CurrentTheme = name
			THEME.Accent, THEME.Accent2 = p[1], p[2]
			for _, fn in ipairs(ThemeHooks) do pcall(fn) end
		end


		-- builders mapped onto the FORGE UI
		local function addSection(page, text) return UI.Header(page, text) end
		local function addInfo(page, text) return UI.Info(page, text) end
		local pendingPath
		local function takePath(path) local pth = path or pendingPath pendingPath = nil return pth end
		local function addToggle(page, text, default, cb, path)
			path = takePath(path)
			local ctl = UI.Toggle(page, text, default, cb)
			if path then ControlRegistry[path] = function(v) ctl.Set(v and true or false) end end
			return ctl
		end
		local function addSlider(page, text, min, max, default, step, cb, path)
			path = takePath(path)
			local ctl = UI.Slider(page, text, min, max, default, cb, nil, step)
			if path then ControlRegistry[path] = function(v) ctl.Set(v) pcall(cb, ctl.Get()) end end
			return ctl
		end
		local function addButton(page, text, cb) return UI.Button(page, text, function() cb() end) end
		local function addCycle(page, text, options, default, cb, path)
			path = takePath(path)
			local idx = table.find(options, default) or 1
			local b
			local function apply(i)
				idx = i
				b.Text = text .. ": " .. options[idx]
				pcall(cb, options[idx])
			end
			b = UI.Button(page, text .. ": " .. options[idx], function() apply(idx % #options + 1) end)
			if path then ControlRegistry[path] = function(v) local i = table.find(options, v) if i then apply(i) end end end
			return b
		end
		local espPage, aimPage, combatPage, movePage, worldPage = mm2Pages.ESP, mm2Pages.Aim, mm2Pages.Combat, mm2Pages.Move, mm2Pages.World

		local ESPFolder    = new("Folder", { Name = "ESP" }, Gui)
		local TracerFolder = new("Frame", { Name = "Tracers", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1 }, Gui)

		-- Silent-aim FOV circle (screen centre)
		local Fov = new("Frame", {
			Name = "FOV", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(240, 240), BackgroundTransparency = 1, Visible = false, ZIndex = 2,
		}, Gui)
		corner(Fov, 9999)
		local FovStroke = stroke(Fov, THEME.Accent, 0.1, 2)
		local function chatSay(text, color)
			pcall(function()
				if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
					local ch = TextChatService.TextChannels:FindFirstChild("RBXGeneral")
					if ch then ch:DisplaySystemMessage(text) end
				else
					StarterGui:SetCore("ChatMakeSystemMessage", { Text = text, Color = color or THEME.White, Font = Enum.Font.GothamBold })
				end
			end)
		end
		local function makeDraggable(handle, target)
			local state = { Moved = false }
			local dragging, dragStart, startPos = false, nil, nil

			track(handle.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					dragging, state.Moved = true, false
					dragStart, startPos = input.Position, target.Position
					local c
					c = input.Changed:Connect(function()
						if input.UserInputState == Enum.UserInputState.End then
							dragging = false
							c:Disconnect()
						end
					end)
				end
			end))

			track(UserInputService.InputChanged:Connect(function(input)
				if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
					local d = input.Position - dragStart
					if d.Magnitude > 8 then state.Moved = true end
					target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
				end
			end))

			return state
		end
		--// Roles ------------------------------------------------------------------
		local RoleCache, RoleNames = {}, {}
		local Murderer = nil -- murderer other than the local player

		local function refreshRoles()
			local m, mAny, s = nil, nil, nil
			for _, plr in ipairs(Players:GetPlayers()) do
				local role = "Innocent"
				local char = plr.Character
				local backpack = plr:FindFirstChildOfClass("Backpack")
				if (char and char:FindFirstChild("Knife")) or (backpack and backpack:FindFirstChild("Knife")) then
					role = "Murderer"
				elseif (char and char:FindFirstChild("Gun")) or (backpack and backpack:FindFirstChild("Gun")) then
					role = "Sheriff"
				end
				RoleCache[plr] = role
				if role == "Murderer" then
					mAny = plr
					if plr ~= LP then m = plr end
				elseif role == "Sheriff" then
					s = plr
				end
			end
			Murderer = m
			RoleNames.Murderer, RoleNames.Sheriff = mAny, s
		end

		local function holdingGun()
			local char = LP.Character
			return char ~= nil and char:FindFirstChild("Gun") ~= nil
		end

		local function aliveRoot(plr)
			local char = plr and plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hum and hrp and hum.Health > 0 then return hrp end
			return nil
		end

		--// ESP: whole-body highlight for the Murderer (red) and Sheriff (blue) -------------
		local ESPStore = {}

		local function removeESP(plr)
			local e = ESPStore[plr]
			if not e then return end
			pcall(function() e.Highlight:Destroy() end)
			pcall(function() e.Tag:Destroy() end)
			pcall(function() e.Tracer:Destroy() end)
			ESPStore[plr] = nil
		end

		local function createESP(plr, char, hrp)
			local hl = new("Highlight", {
				Name = plr.Name .. "_Highlight", Adornee = char, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
				FillTransparency = 0.35, OutlineTransparency = 0, FillColor = THEME.White, OutlineColor = THEME.White,
			}, ESPFolder)

			local tracer = new("Frame", {
				Name = plr.Name .. "_Tracer", AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0,
				BackgroundTransparency = 0.15, Visible = false, Size = UDim2.fromOffset(0, 2),
			}, TracerFolder)
			local tracerGlow = stroke(tracer, THEME.White, 0.75, 3)

			local tag = new("BillboardGui", {
				Name = plr.Name .. "_Tag", Adornee = char:FindFirstChild("Head") or hrp, AlwaysOnTop = true,
				Size = UDim2.fromOffset(180, 24), StudsOffset = Vector3.new(0, 2.2, 0), LightInfluence = 0,
			}, ESPFolder)
			local nameLabel = new("TextLabel", {
				Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 14,
				TextColor3 = THEME.White, TextStrokeTransparency = 0.35, Text = plr.DisplayName,
			}, tag)

			local e = { Highlight = hl, Tag = tag, NameLabel = nameLabel, Tracer = tracer, TracerGlow = tracerGlow, Root = hrp }
			ESPStore[plr] = e
			return e
		end

		local function roleWanted(role)
			return (role == "Murderer" and Config.ESP.Murderer) or (role == "Sheriff" and Config.ESP.Sheriff)
		end

		local function updateESP()
			local myRoot = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= LP then
					local role = RoleCache[plr] or "Innocent"
					local hrp = aliveRoot(plr)

					if not hrp or not roleWanted(role) then
						removeESP(plr)
					else
						local char = plr.Character
						local e = ESPStore[plr]
						if e and (e.Highlight.Adornee ~= char or e.Root ~= hrp) then
							removeESP(plr) -- respawned: rebuild on the new character
							e = nil
						end
						e = e or createESP(plr, char, hrp)

						local color = ROLE_COLORS[role]
						e.Highlight.FillColor = color
						e.Highlight.OutlineColor = color
						e.NameLabel.TextColor3 = color
						if myRoot then
							e.NameLabel.Text = string.format("%s [%dm]", plr.DisplayName, (hrp.Position - myRoot.Position).Magnitude)
						else
							e.NameLabel.Text = plr.DisplayName
						end
					end
				end
			end
		end

		-- Runs every frame so tracer lines stay glued to players
		local function updateTracers()
			local cam = workspace.CurrentCamera
			if not cam then return end
			local vp = cam.ViewportSize
			local origin = Vector2.new(vp.X / 2, vp.Y)

			for plr, e in pairs(ESPStore) do
				local t = e.Tracer
				local hrp = e.Root
				if not (Config.ESP.Tracers and hrp and hrp.Parent) then
					t.Visible = false
				else
					local v, onScreen = cam:WorldToViewportPoint(hrp.Position)
					if onScreen then
						local d = Vector2.new(v.X, v.Y) - origin
						local color = ROLE_COLORS[RoleCache[plr] or "Innocent"]
						t.Visible = true
						t.Size = UDim2.fromOffset(d.Magnitude, 2)
						t.Position = UDim2.fromOffset(origin.X + d.X / 2, origin.Y + d.Y / 2)
						t.Rotation = math.deg(math.atan2(d.Y, d.X))
						t.BackgroundColor3 = color
						e.TracerGlow.Color = color
					else
						t.Visible = false
					end
				end
			end
		end

		--// ESP: dropped gun (yellow) -------------------------------------------------------------
		local GUN_COLOR = Color3.fromRGB(255, 215, 0)
		local GunESP = nil

		-- The dropped gun may sit directly in workspace or inside the map, so search recursively,
		-- cache the result and also catch it the instant it is added.
		local gunDropCache, lastGunScan = nil, 0
		local function isGunDropName(n)
			n = string.lower(n)
			return n == "gundrop" or n == "droppedgun" or n == "gun_drop"
		end

		local function findGunDrop()
			if gunDropCache and gunDropCache.Parent then return gunDropCache end
			gunDropCache = nil
			if os.clock() - lastGunScan < 0.3 then return nil end
			lastGunScan = os.clock()

			local found = workspace:FindFirstChild("GunDrop", true)
			if not found then
				for _, c in ipairs(workspace:GetChildren()) do
					if isGunDropName(c.Name) then
						found = c
						break
					end
				end
			end
			gunDropCache = found
			return found
		end

		track(workspace.DescendantAdded:Connect(function(inst)
			if isGunDropName(inst.Name) then gunDropCache = inst end
		end))

		local function removeGunESP()
			if not GunESP then return end
			pcall(function() GunESP.Highlight:Destroy() end)
			pcall(function() GunESP.Box:Destroy() end)
			pcall(function() GunESP.Tag:Destroy() end)
			GunESP = nil
		end

		local function updateGunESP()
			if not Config.ESP.Gun then
				removeGunESP()
				return
			end

			local drop = findGunDrop()
			local part = drop and (drop:IsA("BasePart") and drop or drop:FindFirstChildWhichIsA("BasePart", true))
			if not drop or not part then
				removeGunESP()
				return
			end

			if GunESP and GunESP.Part ~= part then removeGunESP() end

			if not GunESP then
				local hl = new("Highlight", {
					Name = "GunDrop_Highlight", Adornee = (drop:IsA("Model") or drop:IsA("BasePart")) and drop or part, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
					FillColor = GUN_COLOR, OutlineColor = GUN_COLOR, FillTransparency = 0.25, OutlineTransparency = 0,
				}, ESPFolder)
				local tag = new("BillboardGui", {
					Name = "GunDrop_Tag", Adornee = part, AlwaysOnTop = true, Size = UDim2.fromOffset(140, 22),
					StudsOffset = Vector3.new(0, 2, 0), LightInfluence = 0,
				}, ESPFolder)
				local label = new("TextLabel", {
					Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 14,
					TextColor3 = GUN_COLOR, TextStrokeTransparency = 0.35, Text = "GUN",
				}, tag)
				-- Solid box as a second layer so the gun is visible even if the Highlight can't draw on it
				local box = new("BoxHandleAdornment", {
					Name = "GunDrop_Box", Adornee = part, AlwaysOnTop = true, ZIndex = 3, Color3 = GUN_COLOR,
					Transparency = 0.4, Size = part.Size + Vector3.new(0.6, 0.6, 0.6),
				}, ESPFolder)
				GunESP = { Highlight = hl, Box = box, Tag = tag, Label = label, Part = part }
			end

			local myRoot = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
			if myRoot then
				GunESP.Label.Text = string.format("GUN [%dm]", (part.Position - myRoot.Position).Magnitude)
			end
		end

		--// Hitbox multiplier ----------------------------------------------------------------
		local HB = {}

		local function restoreHitbox(plr)
			local d = HB[plr]
			if d and d.Part and d.Part.Parent then
				pcall(function()
					d.Part.Size = d.Size
					d.Part.Transparency = d.Transparency
					d.Part.CanCollide = d.CanCollide
					d.Part.Massless = d.Massless
				end)
			end
			HB[plr] = nil
		end

		local function updateHitboxes()
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= LP then
					local char = plr.Character
					local hrp = char and char:FindFirstChild("HumanoidRootPart")
					local want = Config.Hitbox.Enabled and hrp
						and (Config.Hitbox.Target == "All Players" or RoleCache[plr] == "Murderer")

					if want then
						local d = HB[plr]
						if not d or d.Part ~= hrp then
							restoreHitbox(plr)
							HB[plr] = {
								Part = hrp, Size = hrp.Size, Transparency = hrp.Transparency,
								CanCollide = hrp.CanCollide, Massless = hrp.Massless,
							}
						end
						local s = Config.Hitbox.Size
						hrp.Size = Vector3.new(s, s, s)
						hrp.Transparency = 0.8
						hrp.CanCollide = false
						hrp.Massless = true
					else
						restoreHitbox(plr)
					end
				end
			end
		end

		--// Reach modifier (Knife / Gun handle) -------------------------------------------------
		local ReachStore = {}

		local function restoreReach(handle)
			local d = ReachStore[handle]
			ReachStore[handle] = nil
			if d then
				pcall(function()
					handle.Size = d.Size
					handle.CanCollide = d.CanCollide
					handle.Massless = d.Massless
				end)
			end
		end

		local function reachWants(name)
			local t = Config.Reach.Tool
			return t == name or (t == "Both" and (name == "Knife" or name == "Gun"))
		end

		local function updateReach()
			local char = LP.Character

			for handle in pairs(ReachStore) do
				local tool = handle.Parent
				if not (Config.Reach.Enabled and tool and tool.Parent == char and reachWants(tool.Name)) then
					restoreReach(handle)
				end
			end

			if Config.Reach.Enabled and char then
				for _, tool in ipairs(char:GetChildren()) do
					if tool:IsA("Tool") and reachWants(tool.Name) then
						local h = tool:FindFirstChild("Handle")
						if h and h:IsA("BasePart") then
							if not ReachStore[h] then
								ReachStore[h] = { Size = h.Size, CanCollide = h.CanCollide, Massless = h.Massless }
							end
							local s = Config.Reach.Size
							h.Size = Vector3.new(s, s, s)
							h.CanCollide = false
							h.Massless = true
						end
					end
				end
			end
		end

		--// Smooth aimlock (camera) ---------------------------------------------------------------
		local AimInputs = { Mouse = false, Key = false, Button = false }
		local ActiveTouches = 0

		local function isAimHeld()
			return AimInputs.Mouse or AimInputs.Key or AimInputs.Button or ActiveTouches > 0
		end

		RunService:BindToRenderStep("ForgeAim", Enum.RenderPriority.Camera.Value + 1, function(dt)
			if not Config.Aim.Enabled or not isAimHeld() or not holdingGun() or not Murderer then return end

			local hrp = aliveRoot(Murderer)
			local cam = workspace.CurrentCamera
			if not hrp or not cam then return end

			local targetPos = hrp.Position
			if Config.Aim.Prediction then
				targetPos += hrp.AssemblyLinearVelocity * Config.Aim.PredictionTime
			end

			local goal = CFrame.lookAt(cam.CFrame.Position, targetPos)
			local alpha = 1 - math.exp(-Config.Aim.Speed * dt)
			cam.CFrame = cam.CFrame:Lerp(goal, alpha)
		end)

		--// Gun firing helper: calls the gun's remote directly (falls back to Tool:Activate) ---------
		local function shootGun(targetPos)
			local char = LP.Character
			local gun = char and char:FindFirstChild("Gun")
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if not gun or not root then return false end

			local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or root
			local origin = hand.Position

			-- Current MM2 gun: Gun.Shoot:FireServer(originCFrame, targetCFrame)
			local shoot = gun:FindFirstChild("Shoot", true)
			if shoot and shoot:IsA("RemoteEvent") then
				return (pcall(function() shoot:FireServer(CFrame.new(origin), CFrame.new(targetPos)) end))
			end

			-- Older MM2 gun: Gun.KnifeLocal.CreateBeam.RemoteFunction:InvokeServer(1, pos, "AH2")
			local rf = gun:FindFirstChild("RemoteFunction", true)
			if rf and rf:IsA("RemoteFunction") then
				task.spawn(function() pcall(function() rf:InvokeServer(1, targetPos, "AH2") end) end)
				return true
			end

			pcall(function() gun:Activate() end)
			return true
		end

		--// Silent aim: redirect the gun's shot to the Murderer while they are inside the FOV circle -----
		-- Two hooks (either one is enough):
		--   * __namecall : rewrites the target argument of the gun's Shoot / RemoteFunction call
		--   * __index    : spoofs Mouse.Hit / Mouse.Target / Mouse.UnitRay for guns that read the mouse
		-- Without any hook support, a tap/click fallback fires the gun remote at the target itself.
		local HookAlive, HookOK = true, false
		local IndexHookOK, RemoteHookOK = false, false
		local SilentPos, SilentPart = nil, nil

		do
			local mouse = LP:GetMouse()

			IndexHookOK = pcall(function()
				assert(hookmetamethod and newcclosure, "hookmetamethod unavailable")
				local old
				old = hookmetamethod(game, "__index", newcclosure(function(self, key)
					if HookAlive and SilentPos and self == mouse and not (checkcaller and checkcaller()) then
						if key == "Hit" then
							return CFrame.new(SilentPos)
						elseif key == "Target" then
							return SilentPart
						elseif key == "UnitRay" then
							local o = workspace.CurrentCamera.CFrame.Position
							return Ray.new(o, (SilentPos - o).Unit)
						end
					end
					return old(self, key)
				end))
			end)

			RemoteHookOK = pcall(function()
				assert(hookmetamethod and newcclosure and getnamecallmethod, "namecall hook unavailable")
				local old
				old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
					if HookAlive and SilentPos and not (checkcaller and checkcaller()) and typeof(self) == "Instance" then
						local method = getnamecallmethod() -- read first, before touching the instance
						if method == "FireServer" and self.Name == "Shoot" then
							local args = table.pack(...)
							if typeof(args[2]) == "CFrame" then
								args[2] = CFrame.new(SilentPos)
								return old(self, table.unpack(args, 1, args.n))
							end
						elseif method == "InvokeServer" and self.Name == "RemoteFunction" then
							local args = table.pack(...)
							if typeof(args[2]) == "Vector3" then
								args[2] = SilentPos
								return old(self, table.unpack(args, 1, args.n))
							end
						end
					end
					return old(self, ...)
				end))
			end)

			HookOK = IndexHookOK or RemoteHookOK
		end

		local function updateSilent()
			SilentPos, SilentPart = nil, nil
			local show = Config.Silent.Enabled and Config.Silent.ShowFOV
			Fov.Visible = show
			if show then
				local d = Config.Silent.FOV * 2
				Fov.Size = UDim2.fromOffset(d, d)
			end

			local cam = workspace.CurrentCamera
			if Config.Silent.Enabled and cam and Murderer and holdingGun() then
				local hrp = aliveRoot(Murderer)
				if hrp then
					local v, onScreen = cam:WorldToViewportPoint(hrp.Position)
					if onScreen then
						local center = cam.ViewportSize / 2
						if (Vector2.new(v.X, v.Y) - center).Magnitude <= Config.Silent.FOV then
							local pos = hrp.Position
							if Config.Aim.Prediction then
								pos += hrp.AssemblyLinearVelocity * Config.Aim.PredictionTime
							end
							SilentPos, SilentPart = pos, hrp
						end
					end
				end
			end
			FovStroke.Color = SilentPos and THEME.White or THEME.Accent
		end

		-- Fallback when the executor has no hook support: fire the gun ourselves on tap / click
		local lastClickShot = 0
		track(UserInputService.InputBegan:Connect(function(input, processed)
			if HookOK or processed or not Config.Silent.Enabled then return end
			local t = input.UserInputType
			if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then return end
			if SilentPos and os.clock() - lastClickShot > 0.3 then
				lastClickShot = os.clock()
				shootGun(SilentPos)
			end
		end))

		--// Auto-shoot: fires the gun remote straight at the Murderer (no camera movement needed) ----------
		local lastShot = 0
		local ShootParams = RaycastParams.new()
		ShootParams.FilterType = Enum.RaycastFilterType.Exclude

		local function autoShoot()
			if not Config.Auto.Enabled or not Murderer then return end
			if os.clock() - lastShot < 0.6 then return end

			local char = LP.Character
			if not char or not char:FindFirstChild("Gun") then return end

			local hrp = aliveRoot(Murderer)
			local cam = workspace.CurrentCamera
			if not hrp or not cam then return end

			local v, onScreen = cam:WorldToViewportPoint(hrp.Position)
			if not onScreen then return end
			if (Vector2.new(v.X, v.Y) - cam.ViewportSize / 2).Magnitude > Config.Auto.Radius then return end

			-- Optional line-of-sight check (ignores both characters)
			if Config.Auto.WallCheck then
				ShootParams.FilterDescendantsInstances = { char, Murderer.Character }
				local origin = cam.CFrame.Position
				if workspace:Raycast(origin, hrp.Position - origin, ShootParams) then return end
			end

			local pos = hrp.Position
			if Config.Aim.Prediction then
				pos += hrp.AssemblyLinearVelocity * Config.Aim.PredictionTime
			end

			lastShot = os.clock()
			shootGun(pos)
		end

		--// Movement ----------------------------------------------------------------------------------------
		local MoveOrig = {}

		local function updateMovement()
			local char = LP.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not hum then return end

			if Config.Move.WalkEnabled then
				if MoveOrig.WalkSpeed == nil then MoveOrig.WalkSpeed = hum.WalkSpeed end
				hum.WalkSpeed = Config.Move.WalkSpeed
			elseif MoveOrig.WalkSpeed then
				hum.WalkSpeed = MoveOrig.WalkSpeed
				MoveOrig.WalkSpeed = nil
			end

			if Config.Move.JumpEnabled then
				if MoveOrig.JumpPower == nil then
					MoveOrig.JumpPower, MoveOrig.UseJumpPower = hum.JumpPower, hum.UseJumpPower
				end
				hum.UseJumpPower = true
				hum.JumpPower = Config.Move.JumpPower
			elseif MoveOrig.JumpPower then
				hum.UseJumpPower = MoveOrig.UseJumpPower
				hum.JumpPower = MoveOrig.JumpPower
				MoveOrig.JumpPower, MoveOrig.UseJumpPower = nil, nil
			end
		end

		track(UserInputService.JumpRequest:Connect(function()
			if not Config.Move.InfJump then return end
			local char = LP.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
		end))

		-- Noclip (remembers original collision so it restores cleanly)
		local NoclipOrig = setmetatable({}, { __mode = "k" })

		local function restoreNoclip()
			for part, cc in pairs(NoclipOrig) do
				pcall(function() part.CanCollide = cc end)
				NoclipOrig[part] = nil
			end
		end

		track(RunService.Stepped:Connect(function()
			if Config.Move.Noclip then
				local char = LP.Character
				if char then
					for _, part in ipairs(char:GetDescendants()) do
						if part:IsA("BasePart") then
							if NoclipOrig[part] == nil then NoclipOrig[part] = part.CanCollide end
							part.CanCollide = false
						end
					end
				end
			elseif next(NoclipOrig) then
				restoreNoclip()
			end
		end))

		-- Anti-aim / anti-look (rotates your character so knife-throw / aimbot prediction is thrown off)
		local AntiAimOrig = nil

		local function updateAntiAim()
			local char = LP.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if not hum or not hrp then return end

			if Config.AntiAim.Enabled then
				if AntiAimOrig == nil then AntiAimOrig = hum.AutoRotate end
				hum.AutoRotate = false
				local yaw = math.sin(os.clock() * 6) * 180 -- fast visual sweep; does not affect your real hitbox or movement
				hrp.CFrame = CFrame.new(hrp.Position) * CFrame.Angles(0, math.rad(yaw), 0)
			elseif AntiAimOrig ~= nil then
				hum.AutoRotate = AntiAimOrig
				AntiAimOrig = nil
			end
		end

		-- Auto grab dropped gun (MM2 drops it as "GunDrop" in workspace)
		local gunBusy = false

		local function autoGun()
			if not Config.Move.AutoGun or gunBusy or RoleCache[LP] == "Murderer" then return end
			local drop = findGunDrop()
			if not drop then return end

			local part = drop:IsA("BasePart") and drop or drop:FindFirstChildWhichIsA("BasePart", true)
			local char = LP.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if not part or not hrp then return end

			gunBusy = true
			task.spawn(function()
				local back = hrp.CFrame

				-- 1) Touch-based pickup when the executor supports it
				if firetouchinterest then
					pcall(function()
						firetouchinterest(hrp, part, 0)
						task.wait()
						firetouchinterest(hrp, part, 1)
					end)
				end
				task.wait(0.15)

				-- 2) Fallback: teleport onto it
				if drop.Parent and hrp.Parent then
					hrp.CFrame = part.CFrame + Vector3.new(0, 2, 0)
					task.wait(0.35)
					if Config.Move.ReturnAfter and hrp.Parent then
						hrp.CFrame = back
					end
				end

				task.wait(1)
				gunBusy = false
			end)
		end

		--// World: fullbright / fog / FPS booster ------------------------------------------------------------
		local LightOrig, AtmoOrig = {}, {}

		local function lightSet(prop, value)
			if LightOrig[prop] == nil then LightOrig[prop] = Lighting[prop] end
			Lighting[prop] = value
		end

		local function lightRestore(props)
			for _, p in ipairs(props) do
				if LightOrig[p] ~= nil then
					Lighting[p] = LightOrig[p]
					LightOrig[p] = nil
				end
			end
		end

		local FB_PROPS  = { "Brightness", "ClockTime", "Ambient", "OutdoorAmbient" }
		local FOG_PROPS = { "FogEnd", "FogStart" }

		local function applyWorld()
			pcall(function()
				if Config.World.Fullbright then
					lightSet("Brightness", 2)
					lightSet("ClockTime", 14)
					lightSet("Ambient", Color3.fromRGB(190, 190, 190))
					lightSet("OutdoorAmbient", Color3.fromRGB(190, 190, 190))
				else
					lightRestore(FB_PROPS)
				end

				if Config.World.NoFog then
					lightSet("FogEnd", 1e6)
					lightSet("FogStart", 0)
					for _, a in ipairs(Lighting:GetChildren()) do
						if a:IsA("Atmosphere") then
							if not AtmoOrig[a] then AtmoOrig[a] = { Density = a.Density, Haze = a.Haze } end
							a.Density, a.Haze = 0, 0
						end
					end
				else
					lightRestore(FOG_PROPS)
					for a, d in pairs(AtmoOrig) do
						pcall(function() a.Density, a.Haze = d.Density, d.Haze end)
						AtmoOrig[a] = nil
					end
				end
			end)
		end

		-- FPS booster: reversible (originals are remembered), applied in chunks to avoid hitches
		local FPSStore = setmetatable({}, { __mode = "k" })
		local fpsConn, fpsOn, fpsQuality = nil, false, nil

		local function fpsApply(inst)
			if FPSStore[inst] then return end
			if inst:IsA("BasePart") then
				FPSStore[inst] = { Material = inst.Material, CastShadow = inst.CastShadow }
				inst.Material = Enum.Material.SmoothPlastic
				inst.CastShadow = false
			elseif inst:IsA("Decal") or inst:IsA("Texture") then
				FPSStore[inst] = { Transparency = inst.Transparency }
				inst.Transparency = 1
			elseif inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Beam") or inst:IsA("Fire")
				or inst:IsA("Smoke") or inst:IsA("Sparkles") or inst:IsA("PostEffect") then
				FPSStore[inst] = { Enabled = inst.Enabled }
				inst.Enabled = false
			end
		end

		local function setFPS(on)
			if on == fpsOn then return end
			fpsOn = on

			if on then
				pcall(function() fpsQuality = settings().Rendering.QualityLevel end)
				pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
				pcall(function() lightSet("GlobalShadows", false) end)
				fpsConn = workspace.DescendantAdded:Connect(function(i) pcall(fpsApply, i) end)

				task.spawn(function()
					local n = 0
					for _, inst in ipairs(workspace:GetDescendants()) do
						if not fpsOn then return end
						pcall(fpsApply, inst)
						n += 1
						if n % 400 == 0 then task.wait() end
					end
					for _, inst in ipairs(Lighting:GetDescendants()) do
						pcall(fpsApply, inst)
					end
				end)
			else
				if fpsConn then fpsConn:Disconnect() fpsConn = nil end
				pcall(function() lightRestore({ "GlobalShadows" }) end)
				if fpsQuality then pcall(function() settings().Rendering.QualityLevel = fpsQuality end) end

				task.spawn(function()
					local n = 0
					for inst, props in pairs(FPSStore) do
						if fpsOn then return end -- re-enabled mid-restore
						pcall(function()
							for k, v in pairs(props) do inst[k] = v end
						end)
						FPSStore[inst] = nil
						n += 1
						if n % 400 == 0 then task.wait() end
					end
				end)
			end
		end

		--// Round announcer --------------------------------------------------------------------------------------
		local lastRoundKey, murdererMissing = nil, 0

		local function announceRoles()
			local m, s = RoleNames.Murderer, RoleNames.Sheriff
			local function nm(p)
				if not p then return "Unknown" end
				return p.DisplayName .. (p == LP and " (you)" or "")
			end

			if Config.ESP.Toast and not (Hop.toastAt and os.clock() - Hop.toastAt < 5) then -- the tracker already toasted the instant roles were handed out
				notify("Murderer: " .. nm(m), ROLE_COLORS.Murderer)
				notify("Sheriff: " .. nm(s), ROLE_COLORS.Sheriff)
			end
			if Config.ESP.Chat then
				chatSay(string.format("[Forge] Murderer: %s | Sheriff: %s", nm(m), nm(s)), ROLE_COLORS.Murderer)
			end
		end

		local function checkRound(step)
			local m = RoleNames.Murderer
			if m then
				murdererMissing = 0
				if m.UserId ~= lastRoundKey then
					lastRoundKey = m.UserId
					task.delay(0.8, function() -- let the sheriff's gun replicate first
						if Gui.Parent then announceRoles() end
					end)
				end
			else
				murdererMissing += step
				if murdererMissing > 6 then lastRoundKey = nil end
			end
		end

		--// Auto kill all (hold the Knife) ---------------------------------------------------------
		-- While you hold the Knife the loop re-scans the server every cycle: if any other player is
		-- still alive it teleports behind the nearest one (any distance) and stabs; when nobody is
		-- left it announces VICTORY, returns you to where you started and idles until the next round.
		local killRunning = false

		local function stabTarget(knife, targetChar)
			pcall(function() knife:Activate() end)
			local handle = knife:FindFirstChild("Handle")
			local troot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
			if firetouchinterest and handle and troot then
				pcall(function()
					firetouchinterest(handle, troot, 0)
					firetouchinterest(handle, troot, 1)
				end)
			end
		end

		local function startKillAll()
			if killRunning then return end
			killRunning = true

			task.spawn(function()
				local home, victory = nil, false

				while Config.Kill.Enabled and Gui.Parent do
					local char = LP.Character
					local myRoot = char and char:FindFirstChild("HumanoidRootPart")
					local knife = char and char:FindFirstChild("Knife") -- must be equipped

					if not (knife and myRoot) then
						victory, home = false, nil -- not holding the knife: idle
						task.wait(0.3)
					else
						home = home or myRoot.CFrame

						-- Who is still alive?
						local targets = {}
						for _, plr in ipairs(Players:GetPlayers()) do
							if plr ~= LP then
								local r = aliveRoot(plr)
								if r then targets[#targets + 1] = { plr = plr, root = r } end
							end
						end
						table.sort(targets, function(a, b)
							return (a.root.Position - myRoot.Position).Magnitude < (b.root.Position - myRoot.Position).Magnitude
						end)

						if #targets == 0 then
							-- Nobody left: victory
							if not victory then
								victory = true
								notify("VICTORY - no players left", Color3.fromRGB(255, 215, 0))
								if Config.Kill.Return and home then myRoot.CFrame = home end
								home = nil
							end
							task.wait(0.5)
						else
							victory = false
							for _, t in ipairs(targets) do
								if not Config.Kill.Enabled or not Gui.Parent then break end
								for _ = 1, 3 do -- up to 3 stabs per target
									local root = aliveRoot(t.plr)
									local c = LP.Character
									myRoot = c and c:FindFirstChild("HumanoidRootPart")
									knife = c and c:FindFirstChild("Knife")
									if not root or not myRoot or not knife then break end -- target dead / we lost the knife
									local behind = (root.CFrame * CFrame.new(0, 0, 2.5)).Position
									myRoot.CFrame = CFrame.lookAt(behind, root.Position)
									stabTarget(knife, t.plr.Character)
									task.wait(Config.Kill.Delay)
								end
							end
						end
					end
					task.wait(0.05)
				end

				-- Stopped by the user: go back to where we started
				local r = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
				if r and home and Config.Kill.Return and Gui.Parent then r.CFrame = home end
				killRunning = false
			end)
		end

		-- ESP
		addSection(espPage, "Body highlight")
		addToggle(espPage, "ESP Murderer (Red)", Config.ESP.Murderer, function(v) Config.ESP.Murderer = v end, "ESP.Murderer")
		addToggle(espPage, "ESP Sheriff (Blue)", Config.ESP.Sheriff, function(v) Config.ESP.Sheriff = v end, "ESP.Sheriff")
		addToggle(espPage, "ESP Dropped Gun (Yellow)", Config.ESP.Gun, function(v) Config.ESP.Gun = v end, "ESP.Gun")
		addToggle(espPage, "Tracer Lines", Config.ESP.Tracers, function(v) Config.ESP.Tracers = v end, "ESP.Tracers")
		addInfo(espPage, "Highlights the whole body and shows the player's name through walls. Tracers only draw to the roles you turn on.")
		addSection(espPage, "Round announcer")
		addToggle(espPage, "On-Screen Notification", Config.ESP.Toast, function(v) Config.ESP.Toast = v end, "ESP.Toast")
		addToggle(espPage, "Local Chat Message", Config.ESP.Chat, function(v) Config.ESP.Chat = v end, "ESP.Chat")

		-- Aim
		local AimBtn
		addSection(aimPage, "Smooth aimlock")
		pendingPath = "Aim.Enabled"
		addToggle(aimPage, "Enable Aimlock", Config.Aim.Enabled, function(v)
			Config.Aim.Enabled = v
			if AimBtn then AimBtn.Visible = v end
		end, "Aim.Enabled")
		pendingPath = "Aim.Speed"
		addSlider(aimPage, "Lock Speed (low = smoother)", 1, 30, Config.Aim.Speed, 1, function(v) Config.Aim.Speed = v end)
		addToggle(aimPage, "Movement Prediction", Config.Aim.Prediction, function(v) Config.Aim.Prediction = v end, "Aim.Prediction")
		addToggle(aimPage, "Touch: Hold Screen To Aim", Config.Aim.TouchHold, function(v) Config.Aim.TouchHold = v end, "Aim.TouchHold")
		addSection(aimPage, "Silent aim")
		addToggle(aimPage, "Enable Silent Aim", Config.Silent.Enabled, function(v) Config.Silent.Enabled = v end, "Silent.Enabled")
		pendingPath = "Silent.FOV"
		addSlider(aimPage, "FOV Radius (px)", 30, 400, Config.Silent.FOV, 5, function(v) Config.Silent.FOV = v end)
		addToggle(aimPage, "Show FOV Circle", Config.Silent.ShowFOV, function(v) Config.Silent.ShowFOV = v end, "Silent.ShowFOV")
		addInfo(aimPage, (RemoteHookOK and IndexHookOK) and "Silent aim: remote + mouse hooks ACTIVE. Shots go to the Murderer while they are inside the circle."
			or HookOK and ("Silent aim: " .. (RemoteHookOK and "remote" or "mouse") .. " hook ACTIVE (other hook unavailable).")
			or "Silent aim: no hook support in this executor, using tap/click fallback (taps fire the gun at the Murderer).")
		addSection(aimPage, "Auto-shoot")
		addToggle(aimPage, "Auto-Shoot Murderer", Config.Auto.Enabled, function(v) Config.Auto.Enabled = v end, "Auto.Enabled")
		pendingPath = "Auto.Radius"
		addSlider(aimPage, "Trigger Radius (px)", 5, 200, Config.Auto.Radius, 1, function(v) Config.Auto.Radius = v end)
		addToggle(aimPage, "Wall Check", Config.Auto.WallCheck, function(v) Config.Auto.WallCheck = v end, "Auto.WallCheck")
		addInfo(aimPage, "Fires when the Murderer is in your crosshair with a clear line of sight (Gun equipped).")

		-- Combat
		addSection(combatPage, "Hitbox multiplier")
		pendingPath = "Hitbox.Enabled"
		addToggle(combatPage, "Enable Hitbox", Config.Hitbox.Enabled, function(v)
			Config.Hitbox.Enabled = v
			if not v then
				for plr in pairs(HB) do restoreHitbox(plr) end
			end
		end)
		pendingPath = "Hitbox.Size"
		addSlider(combatPage, "Hitbox Size", 2, 30, Config.Hitbox.Size, 1, function(v) Config.Hitbox.Size = v end)
		pendingPath = "Hitbox.Target"
		addCycle(combatPage, "Target", { "Murderer", "All Players" }, Config.Hitbox.Target, function(v) Config.Hitbox.Target = v end)
		addSection(combatPage, "Reach modifier")
		addToggle(combatPage, "Enable Reach", Config.Reach.Enabled, function(v) Config.Reach.Enabled = v end, "Reach.Enabled")
		pendingPath = "Reach.Size"
		addSlider(combatPage, "Reach Size", 2, 30, Config.Reach.Size, 1, function(v) Config.Reach.Size = v end)
		pendingPath = "Reach.Tool"
		addCycle(combatPage, "Tool", { "Knife", "Gun", "Both" }, Config.Reach.Tool, function(v) Config.Reach.Tool = v end)
		addInfo(combatPage, "Reach enlarges the tool handle. Whether hits count depends on how the game validates them.")
		addSection(combatPage, "Murderer tools")
		pendingPath = "Kill.Enabled"
		addToggle(combatPage, "Auto Kill All", Config.Kill.Enabled, function(v)
			Config.Kill.Enabled = v
			if v then startKillAll() end
		end)
		pendingPath = "Kill.Delay"
		addSlider(combatPage, "Stab Delay (sec)", 0.1, 1, Config.Kill.Delay, 0.05, function(v) Config.Kill.Delay = v end)
		addToggle(combatPage, "Return To Start When Done", Config.Kill.Return, function(v) Config.Kill.Return = v end, "Kill.Return")
		addInfo(combatPage, "Hold the Knife: teleports behind every living player from any distance and stabs, rechecking until nobody is left, then shows VICTORY.")

		-- Move
		addSection(movePage, "Speed & jump")
		addToggle(movePage, "Custom WalkSpeed", Config.Move.WalkEnabled, function(v) Config.Move.WalkEnabled = v end, "Move.WalkEnabled")
		pendingPath = "Move.WalkSpeed"
		addSlider(movePage, "WalkSpeed", 16, 150, Config.Move.WalkSpeed, 1, function(v) Config.Move.WalkSpeed = v end)
		addToggle(movePage, "Custom JumpPower", Config.Move.JumpEnabled, function(v) Config.Move.JumpEnabled = v end, "Move.JumpEnabled")
		pendingPath = "Move.JumpPower"
		addSlider(movePage, "JumpPower", 50, 250, Config.Move.JumpPower, 1, function(v) Config.Move.JumpPower = v end)
		addSection(movePage, "Mobility")
		addToggle(movePage, "Infinite Jump", Config.Move.InfJump, function(v) Config.Move.InfJump = v end, "Move.InfJump")
		addToggle(movePage, "Noclip", Config.Move.Noclip, function(v) Config.Move.Noclip = v end, "Move.Noclip")
		addSection(movePage, "Gun pickup")
		addToggle(movePage, "Auto-Grab Dropped Gun", Config.Move.AutoGun, function(v) Config.Move.AutoGun = v end, "Move.AutoGun")
		addToggle(movePage, "Return After Pickup", Config.Move.ReturnAfter, function(v) Config.Move.ReturnAfter = v end, "Move.ReturnAfter")

		-- World
		addSection(worldPage, "Lighting")
		addToggle(worldPage, "Fullbright", Config.World.Fullbright, function(v) Config.World.Fullbright = v end, "World.Fullbright")
		addToggle(worldPage, "Remove Fog", Config.World.NoFog, function(v) Config.World.NoFog = v end, "World.NoFog")
		addSection(worldPage, "Performance")
		pendingPath = "World.FPS"
		addToggle(worldPage, "FPS Booster", Config.World.FPS, function(v)
			Config.World.FPS = v
			setFPS(v)
		end)
		addInfo(worldPage, "FPS Booster flattens materials, hides decals/particles and disables shadows. Turning it off restores them.")

		-- Floating AIM button (hold to lock; draggable)
		AimBtn = new("TextButton", {
			Name = "ForgeAimButton", Text = "AIM", Font = Enum.Font.GothamBlack, TextSize = 14, TextColor3 = THEME.Accent,
			AutoButtonColor = false, Size = UDim2.fromOffset(64, 64), AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -24, 1, -140), BackgroundColor3 = THEME.Bg, BackgroundTransparency = 0.2,
			Visible = false, ZIndex = 10,
		}, Gui)
		corner(AimBtn, 32)
		themed(AimBtn, "TextColor3", "Accent")
		local aimStroke = stroke(AimBtn, THEME.Accent, 0.3, 2)
		themed(aimStroke, "Color", "Accent")
		makeDraggable(AimBtn, AimBtn)
		AimBtn.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				AimInputs.Button = true
				tween(AimBtn, 0.1, { BackgroundTransparency = 0.6 })
				tween(aimStroke, 0.1, { Transparency = 0 })
				local c
				c = input.Changed:Connect(function()
					if input.UserInputState == Enum.UserInputState.End then
						AimInputs.Button = false
						tween(AimBtn, 0.15, { BackgroundTransparency = 0.2 })
						tween(aimStroke, 0.15, { Transparency = 0.3 })
						c:Disconnect()
					end
				end)
			end
		end)

		--// EXTRAS: X-Ray, map teleports, death replay, murderer profiler, lead dot, knife predictor, auto-dodge
		-- Kept inside one function so it doesn't use up the script's 200-local limit.
		xpcall(function()
			local X = Config.Extras
			local Workspace = workspace
			local Debris = game:GetService("Debris")

			local cleanups = {}
			local function onCleanup(f) cleanups[#cleanups + 1] = f end
			track({ Disconnect = function() for _, f in ipairs(cleanups) do pcall(f) end end })

			local function myRoot()
				local c = LP.Character
				return c and c:FindFirstChild("HumanoidRootPart")
			end
			local function myHum()
				local c = LP.Character
				return c and c:FindFirstChildOfClass("Humanoid")
			end

			-- Client-side scratch folder for 3D drawings (trajectory arc, replay ghosts)
			local Draw = Instance.new("Folder")
			Draw.Name = "ForgeDraw"
			Draw.Parent = Workspace
			onCleanup(function() Draw:Destroy() end)

			local rayP = RaycastParams.new()
			rayP.FilterType = Enum.RaycastFilterType.Exclude
			local function setFilter(...)
				local t = { Draw }
				local c = LP.Character
				if c then t[#t + 1] = c end
				for _, inst in ipairs({ ... }) do t[#t + 1] = inst end
				rayP.FilterDescendantsInstances = t
			end

			-- Target velocity tracker (from real position history, more reliable than AssemblyLinearVelocity on other players)
			local hist = setmetatable({}, { __mode = "k" })
			track(RunService.Heartbeat:Connect(function()
				if not (X.AutoThrow or X.Lead) then return end
				local now = os.clock()
				for _, plr in ipairs(Players:GetPlayers()) do
					if plr ~= LP then
						local hrp = aliveRoot(plr)
						local h = hist[plr]
						if hrp then
							if not h then h = {} hist[plr] = h end
							h[#h + 1] = { t = now, p = hrp.Position }
							while #h > 0 and now - h[1].t > 0.8 do table.remove(h, 1) end
						elseif h then
							hist[plr] = nil
						end
					end
				end
			end))

			local function sampleAt(h, tt)
				for i = 1, #h do
					if h[i].t >= tt then return h[i] end
				end
				return h[#h]
			end

			-- returns horizontal velocity and whether the target has been moving steadily (not turning / starting / stopping)
			local function getVel(plr)
				local h = hist[plr]
				if not h or #h < 6 then
					local hrp = aliveRoot(plr)
					if hrp then
						local v = hrp.AssemblyLinearVelocity
						return Vector3.new(v.X, 0, v.Z), true
					end
					return Vector3.zero, true
				end
				local a = h[#h]
				local b, c = sampleAt(h, a.t - 0.25), sampleAt(h, a.t - 0.5)
				local dt1, dt0 = a.t - b.t, b.t - c.t
				if dt1 < 0.05 then return Vector3.zero, true end
				local v1 = (a.p - b.p) / dt1
				v1 = Vector3.new(v1.X, 0, v1.Z)
				local stable = true
				if dt0 > 0.05 then
					local v0 = (b.p - c.p) / dt0
					v0 = Vector3.new(v0.X, 0, v0.Z)
					local m1, m0 = v1.Magnitude, v0.Magnitude
					if m1 > 4 and m0 > 4 then
						stable = (v1:Dot(v0) / (m1 * m0)) > 0.8 and math.abs(m1 - m0) < 6
					elseif math.abs(m1 - m0) > 8 then
						stable = false
					end
				end
				return v1, stable
			end

			local function getPing()
				local ok, p = pcall(function() return LP:GetNetworkPing() end)
				if not ok or type(p) ~= "number" then return 0.08 end
				return math.clamp(p, 0, 0.4)
			end

			------------------------------------------------------------------
			-- 1) X-RAY VISION: makes big map parts (walls/floors) see-through, client-side only
			------------------------------------------------------------------
			local xrayOrig = setmetatable({}, { __mode = "k" }) -- part -> original LocalTransparencyModifier
			local xrayToken = 0

			local function xrayEligible(p)
				if not p:IsA("BasePart") or p:IsA("Terrain") then return false end
				if p.Transparency >= 0.95 or p.Size.Magnitude < 7 then return false end
				local m = p:FindFirstAncestorOfClass("Model")
				if m and m:FindFirstChildOfClass("Humanoid") then return false end
				return true
			end
			local function xrayApply(p)
				if xrayOrig[p] == nil then xrayOrig[p] = p.LocalTransparencyModifier end
				p.LocalTransparencyModifier = X.XRayAlpha
			end
			local function xrayScan()
				xrayToken += 1
				local mine = xrayToken
				task.spawn(function()
					local n = 0
					for _, d in ipairs(Workspace:GetDescendants()) do
						if mine ~= xrayToken or not X.XRay then return end
						if xrayEligible(d) then pcall(xrayApply, d) end
						n += 1
						if n % 400 == 0 then task.wait() end
					end
				end)
			end
			local function xrayRestore()
				xrayToken += 1
				for p, v in pairs(xrayOrig) do
					pcall(function() p.LocalTransparencyModifier = v end)
					xrayOrig[p] = nil
				end
			end
			local function xrayRetint()
				for p in pairs(xrayOrig) do
					pcall(function() p.LocalTransparencyModifier = X.XRayAlpha end)
				end
			end
			onCleanup(xrayRestore)

			track(Workspace.DescendantAdded:Connect(function(d)
				if X.XRay and d:IsA("BasePart") then
					task.defer(function()
						if X.XRay and d.Parent and xrayEligible(d) then pcall(xrayApply, d) end
					end)
				end
			end))

			local xrayOn, xrayShownAlpha, xrayAcc = false, nil, 0
			track(RunService.Heartbeat:Connect(function(dt)
				xrayAcc += dt
				if xrayAcc < 0.4 then return end
				xrayAcc = 0
				if X.XRay and not xrayOn then
					xrayOn, xrayShownAlpha = true, X.XRayAlpha
					xrayScan()
				elseif not X.XRay and xrayOn then
					xrayOn = false
					xrayRestore()
				elseif xrayOn and xrayShownAlpha ~= X.XRayAlpha then
					xrayShownAlpha = X.XRayAlpha
					xrayRetint()
				end
			end))

			------------------------------------------------------------------
			-- 2) MAP TELEPORTS (auto-scans the loaded map + per-map saved spots)
			------------------------------------------------------------------
			local prevCF
			local slots, slotSel = {}, 1

			local function findMap()
				local cc = Workspace:FindFirstChild("CoinContainer", true)
				if cc and cc.Parent and cc.Parent ~= Workspace then return cc.Parent end
				for _, m in ipairs(Workspace:GetChildren()) do
					if m:IsA("Model") and not Players:GetPlayerFromCharacter(m)
						and (m:FindFirstChild("Spawns") or m:FindFirstChild("Spawn")) then
						return m
					end
				end
				return nil
			end

			local function teleportTo(pos, label)
				local hrp = myRoot()
				if not hrp then notify("No character to teleport", THEME.Sub) return end
				prevCF = hrp.CFrame
				hrp.CFrame = CFrame.new(pos)
				hrp.AssemblyLinearVelocity = Vector3.zero
				notify("Teleported: " .. label, THEME.Accent)
			end

			local function collectCandidates(map)
				local list = {}
				for _, d in ipairs(map:GetDescendants()) do
					if d:IsA("BasePart") and d.CanCollide and d.Transparency < 0.9 and d.Size.X >= 3 and d.Size.Z >= 3 then
						list[#list + 1] = { pos = Vector3.new(d.Position.X, d.Position.Y + d.Size.Y / 2 + 3.2, d.Position.Z), part = d }
						if #list >= 2500 then break end
					end
				end
				return list
			end

			local function validSpot(c)
				setFilter()
				local down = Workspace:Raycast(c.pos + Vector3.new(0, 1, 0), Vector3.new(0, -6, 0), rayP)
				if not down or down.Normal.Y < 0.7 then return false end
				if Workspace:Raycast(c.pos, Vector3.new(0, 5, 0), rayP) then return false end
				return true
			end

			local DIRS = {}
			for i = 0, 7 do
				local a = math.rad(i * 45)
				DIRS[i + 1] = Vector3.new(math.cos(a), 0, math.sin(a))
			end
			local function enclosure(pos) -- how many of 8 directions are blocked within 10 studs (higher = more hidden nook)
				setFilter()
				local n = 0
				for _, d in ipairs(DIRS) do
					if Workspace:Raycast(pos + Vector3.new(0, 1, 0), d * 10, rayP) then n += 1 end
				end
				return n
			end

			local function runTeleport(kind)
				local map = findMap()
				if not map then notify("No map found (is a round running?)", THEME.Sub) return end
				local hrp = myRoot()
				if not hrp then return end

				if kind == "spawn" then
					local sp = map:FindFirstChild("Spawns") or map:FindFirstChild("Spawn")
					local parts = {}
					if sp then
						for _, c in ipairs(sp:GetDescendants()) do
							if c:IsA("BasePart") then parts[#parts + 1] = c end
						end
					end
					if #parts == 0 then notify("No spawn points found on " .. map.Name, THEME.Sub) return end
					teleportTo(parts[math.random(#parts)].Position + Vector3.new(0, 4, 0), "spawn (" .. map.Name .. ")")
					return
				end

				local list = collectCandidates(map)
				if #list == 0 then notify("Couldn't read this map's geometry", THEME.Sub) return end
				local mr = Murderer and aliveRoot(Murderer)
				local ref = mr and mr.Position or hrp.Position
				for _, c in ipairs(list) do c.d = (c.pos - ref).Magnitude end

				if kind == "high" then
					table.sort(list, function(a, b) return a.pos.Y > b.pos.Y end)
					for i = 1, math.min(#list, 250) do
						if validSpot(list[i]) then teleportTo(list[i].pos, "high ground (" .. map.Name .. ")") return end
					end
				elseif kind == "far" then
					table.sort(list, function(a, b) return a.d > b.d end)
					for i = 1, math.min(#list, 250) do
						if validSpot(list[i]) then
							teleportTo(list[i].pos, (mr and "farthest from Murderer" or "farthest from you") .. " (" .. map.Name .. ")")
							return
						end
					end
				elseif kind == "hide" then
					for i = #list, 2, -1 do
						local j = math.random(i)
						list[i], list[j] = list[j], list[i]
					end
					local best, bestScore
					for i = 1, math.min(#list, 220) do
						local c = list[i]
						if validSpot(c) then
							local score = enclosure(c.pos) * 8 + math.min(c.d, 150) * 0.25
							if not bestScore or score > bestScore then best, bestScore = c, score end
						end
					end
					if best then teleportTo(best.pos, "hideout (" .. map.Name .. ")") return end
				end
				notify("No suitable spot found", THEME.Sub)
			end

			local function slotKey()
				local m = findMap()
				return (m and m.Name or "?") .. ":" .. slotSel
			end

			------------------------------------------------------------------
			-- 3) DEATH / REPLAY CAMERA (records the last 5s of every player, replays top-down)
			------------------------------------------------------------------
			local REC_SECONDS, REC_HZ = 5, 10
			local rec, recAcc = {}, 0
			local replaying, ghosts, replayLabel = false, {}, nil

			track(RunService.Heartbeat:Connect(function(dt)
				if replaying or not X.DeathCam then return end
				recAcc += dt
				if recAcc < 1 / REC_HZ then return end
				recAcc = 0
				local h = myHum()
				if not h or h.Health <= 0 then return end -- keep the footage from before we died
				local frame = { t = os.clock(), d = {}, role = {} }
				for _, plr in ipairs(Players:GetPlayers()) do
					local hrp = aliveRoot(plr)
					if hrp then
						frame.d[plr] = hrp.CFrame
						frame.role[plr] = RoleCache[plr] or "Innocent"
					end
				end
				rec[#rec + 1] = frame
				while #rec > 1 and rec[#rec].t - rec[1].t > REC_SECONDS do table.remove(rec, 1) end
			end))

			local function stopReplay()
				if not replaying then return end
				replaying = false
				pcall(function() RunService:UnbindFromRenderStep("ForgeReplay") end)
				for _, g in pairs(ghosts) do pcall(function() g:Destroy() end) end
				ghosts = {}
				if replayLabel then pcall(function() replayLabel:Destroy() end) replayLabel = nil end
				local c = Workspace.CurrentCamera
				if c then
					c.CameraType = Enum.CameraType.Custom
					local h = myHum()
					if h then c.CameraSubject = h end
				end
			end
			onCleanup(stopReplay)

			local function startReplay()
				if replaying then return end
				if #rec < 8 then notify("Not enough footage recorded yet", THEME.Sub) return end
				local c0 = Workspace.CurrentCamera
				if not c0 then return end
				local frames = rec
				rec = {}
				replaying = true
				c0.CameraType = Enum.CameraType.Scriptable

				for _, f in ipairs(frames) do
					for plr in pairs(f.d) do
						if not ghosts[plr] then
							local role = f.role[plr]
							local col = (plr == LP) and Color3.new(1, 1, 1) or (ROLE_COLORS[role] or ROLE_COLORS.Innocent)
							local g = Instance.new("Part")
							g.Shape = Enum.PartType.Ball
							g.Size = Vector3.new(3, 3, 3)
							g.Anchored, g.CanCollide, g.CanQuery, g.CanTouch, g.CastShadow = true, false, false, false, false
							g.Material = Enum.Material.Neon
							g.Color = col
							g.Transparency = 0.15
							g.Parent = Draw
							local bb = Instance.new("BillboardGui")
							bb.Size = UDim2.fromOffset(120, 20)
							bb.StudsOffset = Vector3.new(0, 3, 0)
							bb.AlwaysOnTop = true
							bb.Adornee = g
							bb.Parent = g
							local tl = Instance.new("TextLabel")
							tl.Size = UDim2.fromScale(1, 1)
							tl.BackgroundTransparency = 1
							tl.Text = (plr == LP) and "YOU" or plr.DisplayName
							tl.TextColor3 = col
							tl.Font = Enum.Font.GothamBold
							tl.TextSize = 13
							tl.TextStrokeTransparency = 0.4
							tl.Parent = bb
							if plr == LP or role == "Murderer" then
								local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
								a0.Position, a1.Position = Vector3.new(0, 1, 0), Vector3.new(0, -1, 0)
								a0.Parent, a1.Parent = g, g
								local tr = Instance.new("Trail")
								tr.Attachment0, tr.Attachment1 = a0, a1
								tr.Lifetime = 1.5
								tr.Color = ColorSequence.new(col)
								tr.Transparency = NumberSequence.new(0.2, 1)
								tr.LightEmission = 1
								tr.Parent = g
							end
							ghosts[plr] = g
						end
					end
				end

				replayLabel = new("TextButton", {
					Text = "REPLAY  -  last 5s  (tap to skip)", Font = Enum.Font.GothamBold, TextSize = 14,
					TextColor3 = THEME.Text, BackgroundColor3 = THEME.Bg, BackgroundTransparency = 0.25,
					AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 70),
					Size = UDim2.fromOffset(280, 30), AutoButtonColor = false, ZIndex = 50,
				}, Gui)
				corner(replayLabel, 8)
				replayLabel.Activated:Connect(stopReplay)

				local t0 = frames[1].t
				local duration = frames[#frames].t - t0
				local elapsed, loops, focus = 0, 2, nil

				RunService:BindToRenderStep("ForgeReplay", Enum.RenderPriority.Camera.Value + 2, function(dt)
					elapsed += dt
					if elapsed > duration + 0.5 then
						loops -= 1
						if loops <= 0 then stopReplay() return end
						elapsed = 0
					end
					local t = math.min(elapsed, duration)
					local i = 1
					while i < #frames - 1 and frames[i + 1].t - t0 < t do i += 1 end
					local f1, f2 = frames[i], frames[i + 1]
					local span = f2.t - f1.t
					local a = span > 0 and math.clamp((t - (f1.t - t0)) / span, 0, 1) or 0

					local myPos, killerPos
					for plr, g in pairs(ghosts) do
						local c1, c2 = f1.d[plr], f2.d[plr]
						local cf = c1 and (c2 and c1:Lerp(c2, a) or c1) or c2
						if cf then
							g.CFrame = cf
							g.Transparency = 0.15
							if plr == LP then myPos = cf.Position end
							if plr ~= LP and f1.role[plr] == "Murderer" then killerPos = cf.Position end
						else
							g.Transparency = 1
						end
					end

					local target, sep = myPos or killerPos, 0
					if myPos and killerPos then
						target = (myPos + killerPos) / 2
						sep = (myPos - killerPos).Magnitude
					end
					if not target then return end
					focus = focus and focus:Lerp(target, 1 - math.exp(-6 * dt)) or target
					local height = 45 + sep * 0.6
					local yaw = elapsed * 0.35
					local off = Vector3.new(math.sin(yaw) * height * 0.3, height, math.cos(yaw) * height * 0.3)
					local cam = Workspace.CurrentCamera
					if cam then
						cam.CameraType = Enum.CameraType.Scriptable
						cam.CFrame = CFrame.lookAt(focus + off, focus)
					end
				end)
			end

			local diedConn
			local function hookChar(ch)
				local hum = ch:WaitForChild("Humanoid", 10)
				if not hum then return end
				if diedConn then diedConn:Disconnect() end
				diedConn = hum.Died:Connect(function()
					if X.DeathCam then task.delay(0.1, startReplay) end
				end)
			end
			if LP.Character then task.spawn(hookChar, LP.Character) end
			track(LP.CharacterAdded:Connect(function(ch)
				stopReplay()
				rec = {}
				hookChar(ch)
			end))
			onCleanup(function() if diedConn then diedConn:Disconnect() end end)

			------------------------------------------------------------------
			-- 4) MURDERER PLAYSTYLE PROFILER
			------------------------------------------------------------------
			local prof = { plr = nil, samples = {}, throws = {}, acc = 0, lastClass = nil, lastAlert = 0 }

			track(RunService.Heartbeat:Connect(function(dt)
				if not X.Profiler then return end
				prof.acc += dt
				if prof.acc < 0.25 then return end
				prof.acc = 0

				local m = Murderer
				if m ~= prof.plr then
					prof.plr, prof.samples, prof.throws, prof.lastClass = m, {}, {}, nil
				end
				if not m then return end
				local hrp = aliveRoot(m)
				if not hrp then return end

				local now = os.clock()
				local v = hrp.AssemblyLinearVelocity
				local nd = math.huge
				for _, p in ipairs(Players:GetPlayers()) do
					if p ~= m then
						local r = aliveRoot(p)
						if r then nd = math.min(nd, (r.Position - hrp.Position).Magnitude) end
					end
				end
				prof.samples[#prof.samples + 1] = { t = now, speed = Vector3.new(v.X, 0, v.Z).Magnitude, near = nd }
				while #prof.samples > 0 and now - prof.samples[1].t > 25 do table.remove(prof.samples, 1) end
				while #prof.throws > 0 and now - prof.throws[1] > 25 do table.remove(prof.throws, 1) end
				if #prof.samples < 40 then return end -- need roughly 10s of data first

				local still, sum, closing, n = 0, 0, 0, #prof.samples
				for i, s in ipairs(prof.samples) do
					sum += s.speed
					if s.speed < 2 then still += 1 end
					if i > 1 and s.near < prof.samples[i - 1].near and s.speed > 8 then closing += 1 end
				end
				local avg, stillR, closeR = sum / n, still / n, closing / n

				local class
				if #prof.throws >= 2 then class = "Knife Thrower"
				elseif stillR > 0.5 then class = "Camper"
				elseif avg > 13 and closeR > 0.35 then class = "Aggressive Rusher"
				else class = "Roamer" end

				if class ~= prof.lastClass and now - prof.lastAlert > 12 then
					prof.lastClass, prof.lastAlert = class, now
					notify(m.DisplayName .. ": " .. class, ROLE_COLORS.Murderer)
					chatSay("[Forge] Murderer profile - " .. m.DisplayName .. " looks like a " .. class, ROLE_COLORS.Murderer)
				end
			end))

			------------------------------------------------------------------
			-- 5) SHERIFF LEAD INDICATOR (dot ahead of the Murderer's velocity)
			------------------------------------------------------------------
			local leadLine = new("Frame", {
				Name = "ForgeLeadLine", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(0, 2),
				BackgroundColor3 = Color3.fromRGB(255, 90, 90), BackgroundTransparency = 0.4, BorderSizePixel = 0,
				Visible = false, ZIndex = 5,
			}, Gui)
			local leadDot = new("Frame", {
				Name = "ForgeLead", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(12, 12),
				BackgroundColor3 = Color3.fromRGB(255, 60, 60), BorderSizePixel = 0, Visible = false, ZIndex = 6,
			}, Gui)
			corner(leadDot, 6)
			stroke(leadDot, Color3.new(1, 1, 1), 0.1, 1.5)

			track(RunService.RenderStepped:Connect(function()
				local show = false
				local m = Murderer
				local cam = Workspace.CurrentCamera
				if X.Lead and m and cam and holdingGun() then
					local hrp = aliveRoot(m)
					if hrp then
						local v = getVel(m)
						local dist = (hrp.Position - cam.CFrame.Position).Magnitude
						local t = X.LeadTime + dist / 300 -- base lead + rough bullet flight time
						local leadPos = hrp.Position + Vector3.new(v.X, 0, v.Z) * t
						local a, onA = cam:WorldToViewportPoint(hrp.Position)
						local b, onB = cam:WorldToViewportPoint(leadPos)
						if onB and b.Z > 0 then
							show = true
							leadDot.Position = UDim2.fromOffset(b.X, b.Y)
							if onA then
								local d = Vector2.new(b.X - a.X, b.Y - a.Y)
								leadLine.Size = UDim2.fromOffset(d.Magnitude, 2)
								leadLine.Position = UDim2.fromOffset(a.X + d.X / 2, a.Y + d.Y / 2)
								leadLine.Rotation = math.deg(math.atan2(d.Y, d.X))
								leadLine.Visible = d.Magnitude > 4
							else
								leadLine.Visible = false
							end
						end
					end
				end
				leadDot.Visible = show
				if not show then leadLine.Visible = false end
			end))

			------------------------------------------------------------------
			-- 6 + 7) KNIFE TRAJECTORY PREDICTOR + AUTO-DODGE
			-- Detection is heuristic: any moving part/model with "knife" in its name that is not held by a player.
			------------------------------------------------------------------
			local knives = {}
			local STEP = 0.04
			local HIT_RADIUS = 3.0
			local OFFS = { 0, 1.6, -1.6 }
			local pool, marker = {}, nil
			local dodgeUntil = 0
			local knifeSpeedEst, knifeGravEst = nil, nil -- learned from your own thrown knives

			local function heldByPlayer(part)
				local tool = part:FindFirstAncestorOfClass("Tool")
				if tool then
					local par = tool.Parent
					if par and (par:IsA("Backpack") or par:FindFirstChildOfClass("Humanoid")) then return true end
				end
				local m = part:FindFirstAncestorOfClass("Model")
				if m and m:FindFirstChildOfClass("Humanoid") then return true end
				if part:FindFirstAncestorOfClass("Backpack") then return true end
				return false
			end

			local function registerKnife(inst, kind)
				if not inst.Parent then return end
				local part = inst:IsA("BasePart") and inst
					or (inst:IsA("Model") and (inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)))
				if not part or knives[part] or heldByPlayer(part) then return end
				local nearest, nd = nil, math.huge
				for _, p in ipairs(Players:GetPlayers()) do
					local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
					if r then
						local d = (r.Position - part.Position).Magnitude
						if d < nd then nd, nearest = d, p end
					end
				end
				knives[part] = {
					inst = inst, part = part, kind = kind or "knife", pos = part.Position, vel = Vector3.zero, accY = 0,
					born = os.clock(), thrower = nearest, mine = (nearest == LP),
					hasPrev = false, confirmed = false, warned = false, slowSince = nil,
				}
			end

			local function projectileKind(name)
				name = string.lower(name)
				if string.find(name, "knife", 1, true) then return "knife" end
				if string.find(name, "bullet", 1, true) then return "bullet" end
				return nil
			end

			track(Workspace.DescendantAdded:Connect(function(d)
				if d:IsA("BasePart") or d:IsA("Model") then
					local kind = projectileKind(d.Name)
					if kind then task.defer(registerKnife, d, kind) end
				end
			end))

			local function ensurePool()
				if #pool > 0 then return end
				for i = 1, 40 do
					local p = Instance.new("Part")
					p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
					p.Material = Enum.Material.Neon
					p.Size = Vector3.new(0.2, 0.2, 1)
					p.Transparency = 1
					p.Parent = Draw
					pool[i] = p
				end
				marker = Instance.new("Part")
				marker.Shape = Enum.PartType.Ball
				marker.Size = Vector3.new(1.6, 1.6, 1.6)
				marker.Anchored, marker.CanCollide, marker.CanQuery, marker.CanTouch, marker.CastShadow = true, false, false, false, false
				marker.Material = Enum.Material.Neon
				marker.Transparency = 1
				marker.Parent = Draw
			end

			local function hidePath()
				for _, p in ipairs(pool) do p.Transparency = 1 end
				if marker then marker.Transparency = 1 end
			end

			local function drawPath(points, hit, danger)
				ensurePool()
				local col = danger and Color3.fromRGB(255, 50, 50) or THEME.Accent
				local n = #points
				for i = 1, #pool do
					local seg = pool[i]
					if i < n then
						local a, b = points[i], points[i + 1]
						local len = (b - a).Magnitude
						if len > 0.01 then
							seg.Size = Vector3.new(0.2, 0.2, len)
							seg.CFrame = CFrame.lookAt(a, b) * CFrame.new(0, 0, -len / 2)
							seg.Color = col
							seg.Transparency = 0.1 + 0.6 * (i / n)
						else
							seg.Transparency = 1
						end
					else
						seg.Transparency = 1
					end
				end
				if hit then
					marker.Position = hit
					marker.Color = col
					marker.Transparency = 0.2
				else
					marker.Transparency = 1
				end
			end

			local function simulate(k)
				local filter = { k.inst }
				if k.thrower and k.thrower.Character then filter[#filter + 1] = k.thrower.Character end
				setFilter(table.unpack(filter))
				local g = (k.accY < -Workspace.Gravity * 0.5) and k.accY or 0 -- only arc if it really is falling
				local pts, p, v, hit = { k.pos }, k.pos, k.vel, nil
				for _ = 1, 39 do
					local np = p + v * STEP + Vector3.new(0, 0.5 * g * STEP * STEP, 0)
					local res = Workspace:Raycast(p, np - p, rayP)
					if res then
						pts[#pts + 1] = res.Position
						hit = res.Position
						break
					end
					pts[#pts + 1] = np
					v = v + Vector3.new(0, g * STEP, 0)
					p = np
				end
				return pts, hit
			end

			local function threatOf(points)
				local hrp = myRoot()
				if not hrp then return math.huge, nil end
				local c = hrp.Position
				local best, bestT = math.huge, nil
				for i = 1, #points - 1 do
					local a, b = points[i], points[i + 1]
					local ab = b - a
					local len2 = ab:Dot(ab)
					for _, off in ipairs(OFFS) do
						local pt = c + Vector3.new(0, off, 0)
						local t = len2 > 0 and math.clamp((pt - a):Dot(ab) / len2, 0, 1) or 0
						local d = (a + ab * t - pt).Magnitude
						if d < best then best, bestT = d, (i - 1 + t) * STEP end
					end
				end
				return best, bestT
			end

			local function chime()
				if not X.Chime then return end
				local s = Instance.new("Sound")
				s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
				s.Volume = 1.2
				s.Parent = Gui
				s:Play()
				Debris:AddItem(s, 2)
			end

			local function dash(move, jump)
				local hum = myHum()
				if not hum or hum.Health <= 0 then return end
				task.spawn(function()
					if jump then pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end) end
					if move then
						local t0 = os.clock()
						while os.clock() - t0 < 0.22 do
							local r = myRoot()
							if not r then break end
							r.AssemblyLinearVelocity = Vector3.new(move.X * 46, r.AssemblyLinearVelocity.Y, move.Z * 46)
							RunService.Heartbeat:Wait()
						end
					end
				end)
			end

			local function pickMove(dir, mode) -- dir = incoming horizontal direction (unit vector)
				local hrp = myRoot()
				if not hrp then return nil, false end
				setFilter()
				local function clear(d) return not Workspace:Raycast(hrp.Position, d * 7, rayP) end
				local right = Vector3.new(-dir.Z, 0, dir.X)
				local move, jump = nil, false
				if mode == "Jump" then
					jump = true
				elseif mode == "Back" then
					move = dir -- away from the shooter
				else -- Smart / Sidestep
					if clear(right) then move = right
					elseif clear(-right) then move = -right
					end
					if mode == "Smart" then jump = true end
				end
				return move, jump
			end

			local function doDodge(k)
				local hrp, hum = myRoot(), myHum()
				if not hrp or not hum or hum.Health <= 0 then return end
				dodgeUntil = os.clock() + 0.9
				local dir = Vector3.new(k.vel.X, 0, k.vel.Z)
				if dir.Magnitude < 0.1 then return end
				local move, jump = pickMove(dir.Unit, X.DodgeMode)
				dash(move, jump)
				notify("Dodged incoming " .. (k.kind == "bullet" and "bullet" or "knife"), Color3.fromRGB(255, 200, 60))
			end

			-- Evade when the Sheriff is holding the gun and facing you with a clear line of sight (jinks left/right)
			local aimedUntil, aimedSide, aimAcc = 0, 1, 0
			track(RunService.Heartbeat:Connect(function(dt)
				if not X.EvadeAim then return end
				aimAcc += dt
				if aimAcc < 0.1 then return end
				aimAcc = 0
				local sh = RoleNames.Sheriff
				if not sh or sh == LP then return end
				local sc = sh.Character
				if not sc or not sc:FindFirstChild("Gun") then return end
				local shr, me, hum = aliveRoot(sh), myRoot(), myHum()
				if not shr or not me or not hum or hum.Health <= 0 then return end
				local to = me.Position - shr.Position
				local dist = to.Magnitude
				if dist > 150 or dist < 3 then return end
				local flat = Vector3.new(to.X, 0, to.Z)
				local look = shr.CFrame.LookVector
				local fl = Vector3.new(look.X, 0, look.Z)
				if flat.Magnitude < 0.1 or fl.Magnitude < 0.1 then return end
				local angle = math.deg(math.acos(math.clamp(flat.Unit:Dot(fl.Unit), -1, 1)))
				if angle > X.AimAngle then return end
				setFilter(sc)
				if Workspace:Raycast(shr.Position, to, rayP) then return end -- wall in the way
				local now = os.clock()
				if now < aimedUntil then return end
				aimedUntil = now + 0.35
				aimedSide = -aimedSide
				local right = Vector3.new(-flat.Unit.Z, 0, flat.Unit.X) * aimedSide
				setFilter()
				local move = right
				if Workspace:Raycast(me.Position, right * 7, rayP) then move = -right end
				dash(move, math.random() < 0.3)
			end))

			-- Auto-throw: leads the target (intercept maths), needs a clear line of sight, then fires the knife's throw remote
			local function intercept(origin, tpos, tvel, speed)
				local rel = tpos - origin
				local a = tvel:Dot(tvel) - speed * speed
				local b = 2 * rel:Dot(tvel)
				local c = rel:Dot(rel)
				local t
				if math.abs(a) < 1e-3 then
					if math.abs(b) > 1e-6 then t = -c / b end
				else
					local disc = b * b - 4 * a * c
					if disc >= 0 then
						local sq = math.sqrt(disc)
						local t1, t2 = (-b - sq) / (2 * a), (-b + sq) / (2 * a)
						if t1 > 0 and t2 > 0 then t = math.min(t1, t2)
						elseif t1 > 0 then t = t1
						elseif t2 > 0 then t = t2 end
					end
				end
				if not t or t <= 0 or t > 3 then t = rel.Magnitude / speed end
				return tpos + tvel * t, t
			end

			local function findThrowRemote(knife)
				for _, d in ipairs(knife:GetDescendants()) do
					if (d:IsA("RemoteEvent") or d:IsA("RemoteFunction")) and string.find(string.lower(d.Name), "throw", 1, true) then
						return d
					end
				end
				return nil
			end

			local function fireThrow(knife, origin, aim)
				local remote = findThrowRemote(knife)
				if not remote then return false end
				return (pcall(function()
					if remote:IsA("RemoteEvent") then
						remote:FireServer(CFrame.new(origin), CFrame.new(aim))
					else
						task.spawn(function() pcall(function() remote:InvokeServer(CFrame.new(origin), CFrame.new(aim)) end) end)
					end
				end))
			end

			local function handPos()
				local c = LP.Character
				local h = c and (c:FindFirstChild("RightHand") or c:FindFirstChild("Right Arm") or c:FindFirstChild("HumanoidRootPart"))
				return h and h.Position
			end

			local nextThrow, throwAcc, lastThrowWarn = 0, 0, 0
			local leadGain, pending = 1, nil

			track(RunService.Heartbeat:Connect(function(dt)
				if not X.AutoThrow then return end
				throwAcc += dt
				if throwAcc < 0.05 then return end
				throwAcc = 0
				local now = os.clock()
				if now < nextThrow then return end
				local char = LP.Character
				local knife = char and char:FindFirstChild("Knife")
				local me, hum = myRoot(), myHum()
				if not knife or not me or not hum or hum.Health <= 0 then return end
				for _, k in pairs(knives) do
					if k.mine and k.confirmed then return end -- my last knife is still in the air
				end

				local origin = handPos()
				if not origin then return end
				local speed = math.clamp(knifeSpeedEst or X.KnifeSpeed, 30, 400)
				local ping = getPing() * X.PingComp

				local best, bestD, bestAim, bestT, bestV
				for _, plr in ipairs(Players:GetPlayers()) do
					if plr ~= LP then
						local hrp = aliveRoot(plr)
						if hrp then
							local d = (hrp.Position - origin).Magnitude
							if d <= X.ThrowRange and (not bestD or d < bestD) then
								local th = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
								local airborne = th and th.FloorMaterial == Enum.Material.Air
								local v, stable = getVel(plr)
								if not airborne and (stable or not X.ThrowStable or d < 25) then
									-- our view of the target is ~ping old, so push it forward before leading the flight time
									local tpos = hrp.Position + v * ping
									local aim, t = intercept(origin, tpos, v * leadGain, speed)
									if knifeGravEst and knifeGravEst < 0 then
										aim = aim + Vector3.new(0, 0.5 * -knifeGravEst * t * t, 0) -- compensate knife drop
									end
									if t <= 1.2 then
										setFilter(plr.Character)
										if not Workspace:Raycast(origin, aim - origin, rayP) then
											best, bestD, bestAim, bestT, bestV = plr, d, aim, t, v
										end
									end
								end
							end
						end
					end
				end
				if not best then return end -- nobody hittable right now: keep the knife

				nextThrow = now + X.ThrowCooldown
				if not findThrowRemote(knife) then
					if now - lastThrowWarn > 10 then
						lastThrowWarn = now
						notify("Couldn't find the knife's throw remote", THEME.Sub)
					end
					return
				end
				if fireThrow(knife, origin, bestAim) then
					pending = { plr = best, t0 = now, flight = bestT, dir = bestV }
					notify("Knife thrown at " .. best.DisplayName, ROLE_COLORS.Murderer)
				end
			end))

			-- Self-correcting lead: after each throw, see whether the knife passed ahead of or behind the target and adjust
			track(RunService.Heartbeat:Connect(function()
				local pt = pending
				if not pt then return end
				local now = os.clock()
				local troot = aliveRoot(pt.plr)
				local kp
				for _, k in pairs(knives) do
					if k.mine and k.confirmed and k.kind == "knife" then kp = k.pos break end
				end
				if kp and troot then
					local err = Vector3.new(kp.X - troot.Position.X, 0, kp.Z - troot.Position.Z)
					local d = err.Magnitude
					if not pt.minD or d < pt.minD then
						pt.minD = d
						pt.minE = pt.dir.Magnitude > 0.1 and err:Dot(pt.dir.Unit) or 0
					end
				end
				if (not kp and now - pt.t0 > 0.15) or now - pt.t0 > pt.flight + 0.6 then
					pending = nil
					if pt.minD and pt.minD < 14 and pt.dir.Magnitude > 4 then
						local D = pt.dir.Magnitude * pt.flight
						local ratio = math.clamp(pt.minE / math.max(D, 1), -0.5, 0.5)
						leadGain = math.clamp(leadGain * (1 - ratio * 0.5), 0.5, 1.6) -- knife ahead of target => lead less
					end
				end
			end))

			------------------------------------------------------------------
			-- 5) SERVER TIME ELAPSED TRACKER (round HUD)
			--    * ROUND  : time since the current round started (first frame a Murderer exists)
			--    * LEFT   : the game's own countdown, read from its Timer label when one can be found
			--    * SERVER : how long this server has been running (workspace.DistributedGameTime)
			--    Colours shift amber / red as the round clock runs low, with an optional toast.
			------------------------------------------------------------------
			local RT = { roundStart = nil, lastM = nil, missing = 0, acc = 0, warned = false, urgent = false, last = nil }

			local function fmtClock(sec)
				sec = math.max(0, math.floor(sec + 0.5))
				local h, m, s = math.floor(sec / 3600), math.floor(sec / 60) % 60, sec % 60
				if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
				return string.format("%d:%02d", m, s)
			end

			-- Best effort: MM2 shows its countdown in a TextLabel named "Timer" under PlayerGui.MainGUI.
			-- Returns remaining seconds or nil. Cached so we don't search the whole GUI every tick.
			local timerLabel, nextTimerScan = nil, 0
			local function readGameTimer()
				if not (timerLabel and timerLabel.Parent) then
					timerLabel = nil
					if os.clock() < nextTimerScan then return nil end
					nextTimerScan = os.clock() + 2
					pcall(function()
						local pg = LP:FindFirstChildOfClass("PlayerGui")
						local main = pg and pg:FindFirstChild("MainGUI")
						local t = main and main:FindFirstChild("Timer", true)
						if t and t:IsA("TextLabel") then timerLabel = t end
					end)
					if not timerLabel then return nil end
				end
				local txt = timerLabel.Text or ""
				local m, s = txt:match("(%d+):(%d+)")
				if m then return tonumber(m) * 60 + tonumber(s) end
				local only = txt:match("^%s*(%d+)%s*$")
				return only and tonumber(only) or nil
			end

			local RTHud = new("Frame", {
				Name = "ForgeRoundTimer", Size = UDim2.fromOffset(150, 74), AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -14, 0, 80), BackgroundColor3 = THEME.Bg, BackgroundTransparency = 0.2,
				Visible = false, ZIndex = 10, BorderSizePixel = 0,
			}, Gui)
			corner(RTHud, 10)
			local rtStroke = stroke(RTHud, THEME.Accent, 0.35, 1.5)
			onTheme(function() rtStroke.Color = THEME.Accent end)
			new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, RTHud)
			new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, RTHud)
			local function rtRow(order)
				return new("TextLabel", {
					LayoutOrder = order, Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, RichText = true,
					Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = THEME.Text, TextXAlignment = Enum.TextXAlignment.Left,
					Text = "", ZIndex = 11,
				}, RTHud)
			end
			local rtRound, rtLeft, rtServer = rtRow(1), rtRow(2), rtRow(3)
			makeDraggable(RTHud, RTHud)

			local function rtLine(label, value, color)
				return string.format('<font color="rgb(140,140,148)">%s</font>  <font color="rgb(%d,%d,%d)">%s</font>',
					label, math.floor(color.R * 255), math.floor(color.G * 255), math.floor(color.B * 255), value)
			end

			local function updateRoundTimer(step)
				if not X.RoundTimer then
					RTHud.Visible = false
					return
				end
				RTHud.Visible = true

				-- Round start / end detection from the role scan
				local m = RoleNames.Murderer
				if m then
					RT.missing = 0
					if m ~= RT.lastM or not RT.roundStart then
						RT.lastM, RT.roundStart = m, os.clock()
						RT.warned, RT.urgent = false, false
					end
				else
					RT.missing += step
					if RT.missing > 3 then RT.roundStart, RT.lastM = nil, nil end
				end

				local now = os.clock()
				local left = readGameTimer()
				local base = THEME.Text

				-- ROUND (elapsed)
				if RT.roundStart then
					rtRound.Text = rtLine("ROUND", fmtClock(now - RT.roundStart), base)
				else
					rtRound.Text = rtLine("ROUND", "waiting", THEME.Sub)
				end

				-- LEFT (game countdown) with warning colours
				if left then
					local col = base
					if left <= 10 then col = Color3.fromRGB(255, 70, 70)
					elseif left <= X.TimerWarn then col = Color3.fromRGB(255, 190, 60) end
					rtLeft.Text = rtLine("LEFT ", fmtClock(left), col)
					rtStroke.Color = (col == base) and THEME.Accent or col

					if X.TimerAlert and RT.roundStart then
						if left <= 10 and not RT.urgent then
							RT.urgent, RT.warned = true, true
							notify("Round ends in " .. math.floor(left) .. "s - expect a rush", Color3.fromRGB(255, 70, 70))
						elseif left <= X.TimerWarn and left > 10 and not RT.warned then
							RT.warned = true
							notify("Round ends in " .. math.floor(left) .. "s", Color3.fromRGB(255, 190, 60))
						end
					end
					if left > X.TimerWarn then RT.warned, RT.urgent = false, false end -- new countdown (next round)
				else
					rtLeft.Text = rtLine("LEFT ", "n/a", THEME.Sub)
					rtStroke.Color = THEME.Accent
				end

				-- SERVER uptime
				rtServer.Visible = X.TimerServer
				RTHud.Size = UDim2.fromOffset(150, X.TimerServer and 74 or 56)
				if X.TimerServer then
					rtServer.Text = rtLine("SERVER", fmtClock(workspace.DistributedGameTime), base)
				end
			end

			track(RunService.Heartbeat:Connect(function(dt)
				RT.acc += dt
				if RT.acc < 0.2 then return end
				local step = RT.acc
				RT.acc = 0
				local ok, err = pcall(updateRoundTimer, step)
				if not ok and err ~= RT.last then
					RT.last = err
					warn("[Forge MM2] round timer error:", err)
				end
			end))

			------------------------------------------------------------------
			-- UI: Extras tab
			------------------------------------------------------------------
			local extraPage = makePage("Extras", 10)

			addSection(extraPage, "Server time elapsed tracker")
			addToggle(extraPage, "Show Round Timer HUD", X.RoundTimer, function(v) X.RoundTimer = v end, "Extras.RoundTimer")
			addToggle(extraPage, "Show Server Uptime", X.TimerServer, function(v) X.TimerServer = v end, "Extras.TimerServer")
			addToggle(extraPage, "Low-Time Alerts", X.TimerAlert, function(v) X.TimerAlert = v end, "Extras.TimerAlert")
			addSlider(extraPage, "Warn When Time Left (sec)", 10, 90, X.TimerWarn, 5, function(v) X.TimerWarn = v end, "Extras.TimerWarn")
			addInfo(extraPage, "Draggable HUD: ROUND = time since the round started, LEFT = the game's own countdown (turns amber then red as it runs out; shows n/a if the game's timer label can't be found), SERVER = how long this server has been up. A toast fires at your warn time and again at 10s, when players tend to rush.")

			addSection(extraPage, "X-Ray vision")
			addToggle(extraPage, "X-Ray Walls", X.XRay, function(v) X.XRay = v end, "Extras.XRay")
			addSlider(extraPage, "Wall Transparency", 0.3, 0.95, X.XRayAlpha, 0.05, function(v) X.XRayAlpha = v end, "Extras.XRayAlpha")
			addInfo(extraPage, "Makes big map parts see-through (client-side only) so players and coins show through walls without ESP outlines. Turning it off restores everything.")

			addSection(extraPage, "Map teleports")
			addButton(extraPage, "TP: Highest Ground", function() runTeleport("high") end)
			addButton(extraPage, "TP: Hideout (enclosed nook, far from Murderer)", function() runTeleport("hide") end)
			addButton(extraPage, "TP: Farthest From Murderer", function() runTeleport("far") end)
			addButton(extraPage, "TP: Random Spawn", function() runTeleport("spawn") end)
			addButton(extraPage, "TP: Back To Previous Spot", function()
				local hrp = myRoot()
				if hrp and prevCF then
					local here = hrp.CFrame
					hrp.CFrame = prevCF
					prevCF = here
				else
					notify("No previous spot", THEME.Sub)
				end
			end)
			addCycle(extraPage, "Saved Spot Slot", { "1", "2", "3" }, "1", function(v) slotSel = tonumber(v) or 1 end)
			addButton(extraPage, "Save My Position As Spot (this map)", function()
				local hrp = myRoot()
				if not hrp then return end
				slots[slotKey()] = hrp.Position
				notify("Saved spot " .. slotSel, THEME.Accent)
			end)
			addButton(extraPage, "TP To Saved Spot (this map)", function()
				local p = slots[slotKey()]
				if p then teleportTo(p, "saved spot " .. slotSel) else notify("Nothing saved in this slot", THEME.Sub) end
			end)
			addInfo(extraPage, "Spots are found by scanning the loaded map, so they work on every map. I don't have verified hand-picked coordinates for each MM2 map, so save your own favourites with the slots above (remembered per map until you rejoin).")

			addSection(extraPage, "Death replay camera")
			pendingPath = "Extras.DeathCam"
			addToggle(extraPage, "Replay Camera On Death", X.DeathCam, function(v)
				X.DeathCam = v
				if not v then rec = {} end
			end, "Extras.DeathCam")
			addButton(extraPage, "Replay Last 5s Now", function() startReplay() end)
			addInfo(extraPage, "Records everyone's movement while enabled. When you die it plays the last 5 seconds from a top-down orbit (white = you, red = Murderer). Tap the banner to skip.")

			addSection(extraPage, "Tactical intel")
			addToggle(extraPage, "Murderer Playstyle Profiler", X.Profiler, function(v) X.Profiler = v end, "Extras.Profiler")
			addInfo(extraPage, "After ~10s of data it labels the Murderer (Camper / Knife Thrower / Aggressive Rusher / Roamer) and posts it to your local chat.")
			addToggle(extraPage, "Sheriff Lead Indicator", X.Lead, function(v) X.Lead = v end, "Extras.Lead")
			addSlider(extraPage, "Lead Time (sec)", 0.05, 0.6, X.LeadTime, 0.05, function(v) X.LeadTime = v end, "Extras.LeadTime")
			addInfo(extraPage, "While holding the Gun, draws a dot where the Murderer will be based on their current velocity. Aim at the dot.")

			addSection(extraPage, "Knife defence")
			addToggle(extraPage, "Knife Trajectory + Warning", X.KnifePath, function(v) X.KnifePath = v end, "Extras.KnifePath")
			addToggle(extraPage, "Warning Chime", X.Chime, function(v) X.Chime = v end, "Extras.Chime")
			addToggle(extraPage, "Auto-Dodge Knives", X.AutoDodge, function(v) X.AutoDodge = v end, "Extras.AutoDodge")
			addCycle(extraPage, "Dodge Style", { "Smart", "Sidestep", "Jump", "Back" }, X.DodgeMode, function(v) X.DodgeMode = v end, "Extras.DodgeMode")
			addSlider(extraPage, "Dodge Window (sec)", 0.15, 0.8, X.DodgeWindow, 0.05, function(v) X.DodgeWindow = v end, "Extras.DodgeWindow")
			addInfo(extraPage, "Spots thrown knives by name + speed, draws their predicted path (red = heading at you) and dodges when the path crosses your body. Detection is heuristic and may need tuning if MM2 changes how knives are thrown.")

			addToggle(extraPage, "Auto-Dodge Bullets", X.DodgeBullets, function(v) X.DodgeBullets = v end, "Extras.DodgeBullets")
			addToggle(extraPage, "Evade When Sheriff Aims At You", X.EvadeAim, function(v) X.EvadeAim = v end, "Extras.EvadeAim")
			addSlider(extraPage, "Aim Detection Angle (deg)", 3, 20, X.AimAngle, 1, function(v) X.AimAngle = v end, "Extras.AimAngle")
			addInfo(extraPage, "Bullets are caught the same way as knives (moving parts named 'bullet'). If the gun is instant-hit there is nothing to see in flight, so 'Evade When Sheriff Aims At You' jinks left/right while the Sheriff faces you with a clear line of sight. Both are heuristics.")

			addSection(extraPage, "Auto knife throw (Murderer)")
			addToggle(extraPage, "Auto-Throw Knife (predicted aim)", X.AutoThrow, function(v) X.AutoThrow = v end, "Extras.AutoThrow")
			addSlider(extraPage, "Throw Range (studs)", 20, 200, X.ThrowRange, 5, function(v) X.ThrowRange = v end, "Extras.ThrowRange")
			addSlider(extraPage, "Throw Cooldown (sec)", 0.5, 5, X.ThrowCooldown, 0.1, function(v) X.ThrowCooldown = v end, "Extras.ThrowCooldown")
			addSlider(extraPage, "Knife Speed Fallback", 40, 250, X.KnifeSpeed, 5, function(v) X.KnifeSpeed = v end, "Extras.KnifeSpeed")
			addToggle(extraPage, "Only Throw At Steady Targets", X.ThrowStable, function(v) X.ThrowStable = v end, "Extras.ThrowStable")
			addSlider(extraPage, "Latency Compensation", 0, 2, X.PingComp, 0.1, function(v) X.PingComp = v end, "Extras.PingComp")
			addInfo(extraPage, "Hold the Knife. Throws only when a target is in range, on the ground, in a clear line of sight and moving steadily (close targets always count). Aim = their real position (latency-corrected) led by the knife's flight time, plus drop compensation. It also learns from each throw whether it passed ahead of or behind the target and corrects its lead automatically. Raise 'Latency Compensation' if it keeps missing behind targets, lower it if it leads too far.")
		end, function(e) warn("[Forge MM2] Extras error: " .. tostring(e)) end)
		do -- Role tracker: pre-round odds + instant live-round confirmation
		local R = {
			round = 0, players = {}, phase = "lobby", roles = {}, inst = {}, conns = {}, cards = {},
			startedAt = 0, counted = false, idleSince = nil, WINDOW = 4,
		}
		local pg = makePage("Tracker", 12)

		function R.hex(c)
			return string.format("#%02x%02x%02x", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
		end

		function R.get(plr)
			local d = R.players[plr.UserId]
			if not d then
				d = { name = plr.DisplayName, seen = 0, m = 0, s = 0, lastM = 0, lastS = 0, streak = 0, sm = 0, ss = 0 }
				R.players[plr.UserId] = d
			end
			d.name = plr.DisplayName
			return d
		end

		--// Phase 1: lobby odds. Each role has its own streak (rounds in a row without that role); the longer the wait, the higher the weight.
		-- Murderer odds = weight / total weight (they add up to 100%), same for Sheriff.
		function R.predict()
			local list, totalM, totalS = {}, 0, 0
			local k = tonumber(Config.Tracker.Weight) or 0.5
			for _, plr in ipairs(Players:GetPlayers()) do
				local d = R.get(plr)
				local e = { plr = plr, d = d, wm = 1 + d.sm * k, ws = 1 + d.ss * k }
				list[#list + 1] = e
				totalM += e.wm
				totalS += e.ws
			end
			for _, e in ipairs(list) do
				e.pm = e.wm / math.max(totalM, 1e-6) * 100
				e.ps = e.ws / math.max(totalS, 1e-6) * 100
			end
			return list
		end

		function R.who(plr)
			if not plr then return "waiting..." end
			return plr.DisplayName .. (plr == LP and " (you)" or "")
		end

		function R.render()
			local title, body
			if R.phase == "live" then
				title = "CONFIRMED ROLES"
				body = string.format('<font color="%s"><b>Murderer</b></font>   %s\n<font color="%s"><b>Sheriff</b></font>   %s',
					R.hex(ROLE_COLORS.Murderer), R.who(R.roles.m), R.hex(ROLE_COLORS.Sheriff), R.who(R.roles.s))
			else
				title = "Next Round Predictions"
				local list = R.predict()
				local function top(key, label, col, streakKey)
					local sorted = table.clone(list)
					table.sort(sorted, function(x, y)
						if x[key] ~= y[key] then return x[key] > y[key] end
						return x.d.name < y.d.name
					end)
					local lines = { string.format('<font color="%s"><b>%s</b></font>', R.hex(col), label) }
					for i = 1, math.min(3, #sorted) do
						local e = sorted[i]
						lines[#lines + 1] = string.format('%d. %s  <b>%.0f%%</b>  <font color="#8c8c94">%d round%s without</font>',
							i, R.who(e.plr), e[key], e.d[streakKey], e.d[streakKey] == 1 and "" or "s")
					end
					return table.concat(lines, "\n")
				end
				if #list == 0 then
					body = "No players yet."
				else
					body = string.format('%s\n\n%s\n<font color="#8c8c94">estimate | %d in lobby | %d round%s tracked</font>',
						top("pm", "Likely Murderer", ROLE_COLORS.Murderer, "sm"), top("ps", "Likely Sheriff", ROLE_COLORS.Sheriff, "ss"),
						#list, R.round, R.round == 1 and "" or "s")
				end
			end
			for _, c in ipairs(R.cards) do
				c.title.Text, c.body.Text = title, body
				c.title.TextColor3 = R.phase == "live" and THEME.Accent or THEME.Text
			end
		end

		--// Phase 2: live round. Roles are known the moment the Knife / Gun lands in a Backpack or Character.
		function R.assign(plr, role, silent)
			R.roles[role] = plr
			if silent then -- script loaded mid-round: show roles but don't touch the streaks
				R.counted = true
				R.render()
				return
			end
			if not R.counted then
				R.counted = true
				R.round += 1
				for _, q in ipairs(Players:GetPlayers()) do
					local d = R.get(q)
					d.seen += 1
					if q ~= plr then d.streak += 1 end -- everyone else played another round as Innocent
					if not (q == plr and role == "m") then d.sm += 1 end -- rounds in a row without Murderer
					if not (q == plr and role == "s") then d.ss += 1 end -- rounds in a row without Sheriff
				end
			end
			local d = R.get(plr)
			d.streak = 0 -- the Murderer / Sheriff goes back to 0
			if role == "m" then d.sm = 0 else d.ss = 0 end
			d[role] += 1
			d[role == "m" and "lastM" or "lastS"] = R.round
			Hop.toastAt = os.clock()
			if Config.ESP.Toast then
				notify((role == "m" and "Murderer: " or "Sheriff: ") .. R.who(plr), role == "m" and ROLE_COLORS.Murderer or ROLE_COLORS.Sheriff)
			end
			R.render()
		end

		function R.begin()
			R.phase, R.startedAt, R.counted, R.idleSince = "live", os.clock(), false, nil
			R.roles, R.inst = {}, {}
		end

		function R.endRound()
			R.phase, R.roles, R.inst, R.counted, R.idleSince = "lobby", {}, {}, false, nil
			R.render()
		end

		function R.onTool(plr, inst, silent)
			if not inst:IsA("Tool") then return end
			local role = (inst.Name == "Knife" and "m") or (inst.Name == "Gun" and "s") or nil
			if not role then return end
			if R.phase == "live" then
				local oldM, oldS = R.inst.m, R.inst.s
				local knifeGone = oldM ~= nil and oldM.Parent == nil
				local newRound = (role == "m" and oldM ~= inst and knifeGone)
					or (role == "s" and oldS ~= inst and knifeGone and (oldS == nil or oldS.Parent == nil))
				if newRound then
					R.endRound() -- last round's tools were destroyed and fresh ones appeared
				else
					-- equips move the same Tool between Backpack and Character; a Gun picked up later is a pickup, not a new role
					if R.roles[role] == nil and os.clock() - R.startedAt <= R.WINDOW then
						R.inst[role] = inst
						R.assign(plr, role, silent)
					end
					return
				end
			end
			R.begin()
			R.inst[role] = inst
			R.assign(plr, role, silent)
		end

		function R.hook(plr, list, container)
			if not container then return end
			list[#list + 1] = container.ChildAdded:Connect(function(ch) R.onTool(plr, ch) end)
		end

		function R.watch(plr)
			if R.conns[plr] then return end
			local list = {}
			R.conns[plr] = list
			R.hook(plr, list, plr:FindFirstChildOfClass("Backpack"))
			R.hook(plr, list, plr.Character)
			list[#list + 1] = plr.ChildAdded:Connect(function(ch) -- the Backpack is recreated on every respawn
				if ch:IsA("Backpack") then R.hook(plr, list, ch) end
			end)
			list[#list + 1] = plr.CharacterAdded:Connect(function(ch) R.hook(plr, list, ch) end)
		end

		function R.unwatch(plr)
			local list = R.conns[plr]
			if list then
				for _, c in ipairs(list) do pcall(function() c:Disconnect() end) end
				R.conns[plr] = nil
			end
		end

		function R.holds(plr, name)
			local bp, ch = plr:FindFirstChildOfClass("Backpack"), plr.Character
			return (bp ~= nil and bp:FindFirstChild(name) ~= nil) or (ch ~= nil and ch:FindFirstChild(name) ~= nil)
		end

		for _, plr in ipairs(Players:GetPlayers()) do R.watch(plr) end
		track(Players.PlayerAdded:Connect(function(plr) R.watch(plr); R.render() end))
		track(Players.PlayerRemoving:Connect(function(plr) R.unwatch(plr); task.defer(R.render) end))
		track({ Disconnect = function() for plr in pairs(R.conns) do R.unwatch(plr) end end })

		-- Script loaded mid-round: pick up whoever already holds a Knife / Gun (no streak changes)
		for _, name in ipairs({ "Knife", "Gun" }) do
			for _, plr in ipairs(Players:GetPlayers()) do
				local bp, ch = plr:FindFirstChildOfClass("Backpack"), plr.Character
				local tool = (bp and bp:FindFirstChild(name)) or (ch and ch:FindFirstChild(name))
				if tool then R.onTool(plr, tool, true) end
			end
		end

		-- Round over once nobody holds a Knife or Gun any more
		task.spawn(function()
			while Gui.Parent do
				task.wait(0.5)
				if R.phase == "live" then
					local any = false
					for _, plr in ipairs(Players:GetPlayers()) do
						if R.holds(plr, "Knife") or R.holds(plr, "Gun") then any = true break end
					end
					if any then
						R.idleSince = nil
					else
						R.idleSince = R.idleSince or os.clock()
						if os.clock() - R.idleSince > 4 and os.clock() - R.startedAt > 5 then R.endRound() end
					end
				end
			end
		end)

		task.spawn(function() -- keeps the lobby list current as players join/leave
			while Gui.Parent do
				task.wait(1)
				R.render()
			end
		end)

		--// UI: one card on the Tracker tab, one floating card (draggable) on screen
		function R.card(parent, width)
			local f = new("Frame", {
				Size = width and UDim2.fromOffset(width, 0) or UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundColor3 = THEME.Panel, BackgroundTransparency = 0.25, BorderSizePixel = 0,
			}, parent)
			corner(f, 8)
			themed(stroke(f, THEME.Accent, 0.6, 1), "Color", "Accent")
			new("UIPadding", { PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9), PaddingLeft = UDim.new(0, 11), PaddingRight = UDim.new(0, 11) }, f)
			new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, f)
			local title = new("TextLabel", {
				Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 13,
				TextColor3 = THEME.Text, TextXAlignment = Enum.TextXAlignment.Left, Text = "", LayoutOrder = 1,
			}, f)
			local body = new("TextLabel", {
				Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Font = Enum.Font.Gotham,
				TextSize = 12, TextColor3 = THEME.Text, TextWrapped = true, RichText = true, TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Top, Text = "", LayoutOrder = 2,
			}, f)
			local c = { frame = f, title = title, body = body }
			R.cards[#R.cards + 1] = c
			return c
		end

		addSection(pg, "Role card")
		R.card(pg)
		local hud = R.card(Gui, 250)
		hud.frame.AnchorPoint, hud.frame.Position, hud.frame.Visible, hud.frame.ZIndex = Vector2.new(1, 0), UDim2.new(1, -14, 0, 64), false, 5
		makeDraggable(hud.frame, hud.frame)
		function R.syncHud() hud.frame.Visible = Config.Tracker.HUD and Mini.Visible end
		track(Mini:GetPropertyChangedSignal("Visible"):Connect(R.syncHud))
		R.syncHud()

		addToggle(pg, "Role Card HUD", Config.Tracker.HUD, function(v) Config.Tracker.HUD = v; R.syncHud() end, "Tracker.HUD")
		addSlider(pg, "Streak Weight", 0, 2, Config.Tracker.Weight, 0.1, function(v) Config.Tracker.Weight = v; R.render() end, "Tracker.Weight")
		addButton(pg, "Clear History", function()
			R.players, R.round = {}, 0
			R.render()
		end)
		Hop.note(pg, "Before a round the card lists who is most likely to be Murderer and who is most likely to be Sheriff, ranked by how many rounds in a row each player has gone without that role, as an estimated % chance (each list adds up to 100%). When the Knife or Gun is handed out it switches to CONFIRMED ROLES and the streaks update. The script can't see how the server really picks roles, so the percentages are a guess, not a guarantee.")
		R.render()
		end -- Role tracker

		local AIM_KEY = Enum.KeyCode.Q
		track(UserInputService.InputBegan:Connect(function(input, processed)
			if processed then return end
			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				AimInputs.Mouse = true
			elseif input.KeyCode == AIM_KEY then
				AimInputs.Key = true
			end
		end))

		track(UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				AimInputs.Mouse = false
			elseif input.KeyCode == AIM_KEY then
				AimInputs.Key = false
			end
		end))

		local heldTouches = {}
		track(UserInputService.TouchStarted:Connect(function(touch, processed)
			if processed or not Config.Aim.TouchHold then return end
			heldTouches[touch] = true
			ActiveTouches += 1
		end))
		track(UserInputService.TouchEnded:Connect(function(touch)
			if heldTouches[touch] then
				heldTouches[touch] = nil
				ActiveTouches = math.max(ActiveTouches - 1, 0)
			end
		end))


		local acc = 0
		track(RunService.Heartbeat:Connect(function(dt)
			acc += dt
			if acc < 0.1 then return end
			local step = acc
			acc = 0
			local ok, err = pcall(function()
				refreshRoles()
				updateESP()
				updateGunESP()
				updateHitboxes()
				updateReach()
				applyWorld()
				autoGun()
				checkRound(step)
			end)
			if not ok then warn("[FORGE MM2] loop error:", err) end
		end))

		local lastErr
		track(RunService.RenderStepped:Connect(function()
			local ok, err = pcall(function()
				updateTracers()
				updateSilent()
				autoShoot()
				updateMovement()
				updateAntiAim()
			end)
			if not ok and err ~= lastErr then
				lastErr = err
				warn("[FORGE MM2] frame error:", err)
			end
		end))

		track(Players.PlayerRemoving:Connect(function(plr)
			removeESP(plr)
			restoreHitbox(plr)
			RoleCache[plr] = nil
			if Murderer == plr then Murderer = nil end
		end))

		-- ---------- Save / Load config ----------
		do
			local cfgPage = MM2Tab.add("Config", "Config", "Config")
			local SUB = "FORGE/MM2"
			local autoFile = SUB .. "/_autoload.txt"
			local fsOk = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"

			local function ensureDir()
				pcall(function()
					if type(isfolder) == "function" and type(makefolder) == "function" then
						if not isfolder("FORGE") then makefolder("FORGE") end
						if not isfolder(SUB) then makefolder(SUB) end
					end
				end)
			end
			local function clean(n)
				n = string.gsub(tostring(n or ""), "[^%w%-_ ]", "")
				n = string.gsub(n, "^%s+", "")
				n = string.gsub(n, "%s+$", "")
				if n == "" then return nil end
				return string.sub(n, 1, 32)
			end
			local function fileOf(n) return SUB .. "/" .. n .. ".json" end

			local function saveConfig(name)
				name = clean(name)
				if not fsOk then notify("Your executor can't save files") return end
				if not name then notify("Type a config name first") return end
				ensureDir()
				local values, count = {}, 0
				for path in pairs(ControlRegistry) do
					local v = getPath(Config, path)
					local tv = type(v)
					if tv == "boolean" or tv == "number" or tv == "string" then values[path] = v count += 1 end
				end
				local okSave, eSave = pcall(function()
					writefile(fileOf(name), HttpService:JSONEncode({ version = 1, placeId = game.PlaceId, values = values }))
				end)
				if okSave then notify("Saved '" .. name .. "' (" .. count .. " settings)") else notify("Save failed") warn("[FORGE MM2] save error:", eSave) end
			end

			local function loadConfig(name, quiet)
				name = clean(name)
				if not fsOk then if not quiet then notify("Your executor can't read files") end return false end
				if not name then if not quiet then notify("Type a config name first") end return false end
				local found = false
				pcall(function() found = isfile(fileOf(name)) end)
				if not found then if not quiet then notify("No config named '" .. name .. "'") end return false end
				local okRead, data = pcall(function() return HttpService:JSONDecode(readfile(fileOf(name))) end)
				if not okRead or type(data) ~= "table" or type(data.values) ~= "table" then
					if not quiet then notify("Config file is damaged") end
					return false
				end
				local applied = 0
				for path, v in pairs(data.values) do
					local setter = ControlRegistry[path]
					if setter and type(v) == type(getPath(Config, path)) then
						if pcall(setter, v) then applied += 1 end
					end
				end
				if not quiet then notify("Loaded '" .. name .. "' (" .. applied .. " settings)") end
				return true
			end

			addSection(cfgPage, "Save / Load")
			if not fsOk then addInfo(cfgPage, "This executor has no file functions (writefile / readfile), so configs can't be saved.") end
			local autoName
			if fsOk then pcall(function() if isfile(autoFile) then autoName = clean(readfile(autoFile)) end end) end
			local nameBox = UI.Input(cfgPage, "Config name", "Save", function(txt) saveConfig(txt) end, autoName or "default")
			addButton(cfgPage, "Load config (name above)", function() loadConfig(nameBox.Text) end)
			addButton(cfgPage, "Delete config (name above)", function()
				local n = clean(nameBox.Text)
				if not (fsOk and n and type(delfile) == "function") then notify("Can't delete that") return end
				local okDel = pcall(function() if isfile(fileOf(n)) then delfile(fileOf(n)) else error("missing") end end)
				notify(okDel and ("Deleted '" .. n .. "'") or ("No config named '" .. n .. "'"))
			end)

			addSection(cfgPage, "Saved configs")
			local listLabel = addInfo(cfgPage, "Tap refresh to list your saved configs.")
			addButton(cfgPage, "Refresh list", function()
				if not (fsOk and type(listfiles) == "function") then listLabel.Text = "Listing isn't supported by this executor." return end
				local names = {}
				pcall(function()
					for _, f in ipairs(listfiles(SUB)) do
						local n = string.match(f, "([^/\\]+)%.json$")
						if n then names[#names + 1] = n end
					end
				end)
				table.sort(names)
				listLabel.Text = #names > 0 and table.concat(names, ", ") or "No saved configs yet."
			end)

			addSection(cfgPage, "Auto-load")
			local ready = false
			addToggle(cfgPage, "Auto-load this config on execute", autoName ~= nil, function(on)
				if not ready or not fsOk then return end
				ensureDir()
				if on then
					local n = clean(nameBox.Text)
					if not n then notify("Type a config name first") return end
					pcall(function() writefile(autoFile, n) end)
					notify("Will auto-load '" .. n .. "'")
				else
					pcall(function() if isfile(autoFile) and type(delfile) == "function" then delfile(autoFile) end end)
				end
			end)
			ready = true
			addInfo(cfgPage, "Saves every setting on the MM2 tabs (ESP, Aim, Combat, Move, World, Extras, Tracker).")

			if autoName then
				task.delay(1.5, function() loadConfig(autoName, true) end)
			end
		end

		local unloaded = false
		local function mm2Unload()
			if unloaded then return end
			unloaded = true
			HookAlive = false
			SilentPos, SilentPart = nil, nil
			for _, c in ipairs(Connections) do pcall(function() c:Disconnect() end) end
			table.clear(Connections)
			pcall(function() RunService:UnbindFromRenderStep("ForgeAim") end)
			Config.Hitbox.Enabled, Config.Reach.Enabled = false, false
			Config.Move.WalkEnabled, Config.Move.JumpEnabled = false, false
			Config.Move.Noclip, Config.Move.InfJump, Config.Move.AutoGun = false, false, false
			Config.World.Fullbright, Config.World.NoFog = false, false
			Config.Kill.Enabled, Config.AntiAim.Enabled = false, false
			pcall(updateMovement)
			pcall(restoreNoclip)
			pcall(updateReach)
			pcall(updateAntiAim)
			for plr in pairs(HB) do restoreHitbox(plr) end
			for plr in pairs(ESPStore) do removeESP(plr) end
			removeGunESP()
			applyWorld()
			setFPS(false)
			pcall(function() Gui:Destroy() end)
		end
		addCleanup(mm2Unload)

	end, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
	if not ok then
		warn("[FORGE] MM2 tab error: " .. tostring(err))
		notify("MM2 tab failed to load (see console)")
	end
end

-- ============================ EXTRAS (ported from the hub): Players / Hitbox + MM2 Tools & Fun ============================
do
	local ok, err = pcall(function()
		-- ---------- helpers ----------
		local function findPlr(q)
			q = string.lower(tostring(q or ""))
			if q == "" then return nil end
			local best
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= LP then
					local n, d = string.lower(p.Name), string.lower(p.DisplayName)
					if n == q or d == q then return p end
					if not best and (string.sub(n, 1, #q) == q or string.sub(d, 1, #q) == q) then best = p end
				end
			end
			if best then return best end
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= LP and (string.find(string.lower(p.Name), q, 1, true) or string.find(string.lower(p.DisplayName), q, 1, true)) then return p end
			end
		end

		local function nearestPlayer()
			local r = root()
			if not r then return nil end
			local best, bd
			for _, p in ipairs(Players:GetPlayers()) do
				local ch = p.Character
				local pr = ch and ch:FindFirstChild("HumanoidRootPart")
				local ph = ch and ch:FindFirstChildOfClass("Humanoid")
				if p ~= LP and pr and ph and ph.Health > 0 then
					local d = (pr.Position - r.Position).Magnitude
					if not bd or d < bd then best, bd = p, d end
				end
			end
			return best
		end


		-- ---------- UNIVERSAL: Players category ----------
		local pPlayers = addCategory("Players", "Players", "Players / Spectate")


		local afCon
		UI.Toggle(pPlayers, "Anti-Fling", false, function(on)
			if afCon then afCon:Disconnect() afCon = nil end
			if on then
				afCon = RunService.Stepped:Connect(function()
					for _, p in ipairs(Players:GetPlayers()) do
						if p ~= LP and p.Character then
							for _, part in ipairs(p.Character:GetChildren()) do
								if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
							end
						end
					end
					local r = root()
					if r and r.AssemblyLinearVelocity.Magnitude > 300 then
						r.AssemblyLinearVelocity = Vector3.zero
						r.AssemblyAngularVelocity = Vector3.zero
					end
				end)
			end
		end)
		addCleanup(function() if afCon then afCon:Disconnect() end end)

		UI.Header(pPlayers, "Spectate")
		UI.Input(pPlayers, "Player to spectate", "Spectate", function(txt)
			local p = findPlr(txt)
			local th = p and p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if not th then notify("Player not found / no character") return end
			if Workspace.CurrentCamera then Workspace.CurrentCamera.CameraSubject = th end
			notify("Spectating " .. p.DisplayName)
		end)
		UI.Button(pPlayers, "Stop spectating", function()
			if Workspace.CurrentCamera and hum() then Workspace.CurrentCamera.CameraSubject = hum() end
		end)
		addCleanup(function() if Workspace.CurrentCamera and hum() then Workspace.CurrentCamera.CameraSubject = hum() end end)

		UI.Header(pPlayers, "Hitbox expander")
		do
			local hbOn, hbSize, hbOrig, hbCon, acc = false, 10, {}, nil, 0
			local function restoreAll()
				for plr, o in pairs(hbOrig) do
					local r = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
					if r then pcall(function() r.Size, r.Transparency, r.CanCollide = o.Size, o.Transparency, o.CanCollide end) end
				end
				table.clear(hbOrig)
			end
			local function apply()
				for _, p in ipairs(Players:GetPlayers()) do
					local r = p ~= LP and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
					if r then
						hbOrig[p] = hbOrig[p] or {Size = r.Size, Transparency = r.Transparency, CanCollide = r.CanCollide}
						r.Size = Vector3.new(hbSize, hbSize, hbSize)
						r.Transparency = 0.75
						r.CanCollide = false
					end
				end
			end
			UI.Slider(pPlayers, "Hitbox size", 2, 50, 10, function(v) hbSize = v end)
			UI.Toggle(pPlayers, "Expand everyone's hitbox", false, function(on)
				hbOn = on
				if hbCon then hbCon:Disconnect() hbCon = nil end
				if on then
					hbCon = RunService.Heartbeat:Connect(function(dt)
						acc += dt
						if acc > 0.25 then acc = 0 pcall(apply) end
					end)
				else
					restoreAll()
				end
			end)
			addCleanup(function() if hbCon then hbCon:Disconnect() end restoreAll() end)
		end

		-- ---------- UNIVERSAL: extras on existing categories ----------
		UI.Header(pMove, "Safety")
		do
			local avCon, lastSafe
			UI.Toggle(pMove, "Anti-Void (teleport back if you fall)", false, function(on)
				if avCon then avCon:Disconnect() avCon = nil end
				if on then
					avCon = RunService.Heartbeat:Connect(function()
						local r = root()
						if not r then return end
						if r.Position.Y > -100 then
							if hum() and hum().FloorMaterial ~= Enum.Material.Air then lastSafe = r.CFrame end
						elseif lastSafe then
							r.CFrame = lastSafe + Vector3.new(0, 4, 0)
							r.AssemblyLinearVelocity = Vector3.zero
						end
					end)
				end
			end)
			addCleanup(function() if avCon then avCon:Disconnect() end end)
		end

		UI.Header(pGeneral, "View")
		do
			local zoomOn = false
			UI.Toggle(pGeneral, "Unlock camera zoom", false, function(on)
				zoomOn = on
				pcall(function()
					LP.CameraMaxZoomDistance = on and 100000 or 128
					LP.CameraMinZoomDistance = on and 0 or 0.5
				end)
			end)
			UI.Slider(pGeneral, "Time of day", 0, 24, math.floor(Lighting.ClockTime), function(v) Lighting.ClockTime = v end)
			UI.Button(pGeneral, "FPS Boost (one-way)", function()
				for _, d in ipairs(Workspace:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Material = Enum.Material.SmoothPlastic
						d.CastShadow = false
					elseif d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") then
						d.Enabled = false
					end
				end
				Lighting.GlobalShadows = false
				for _, e in ipairs(Lighting:GetChildren()) do
					if e:IsA("PostEffect") or e:IsA("BlurEffect") or e:IsA("SunRaysEffect") or e:IsA("BloomEffect") then e.Enabled = false end
				end
				pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
				notify("FPS boost applied")
			end)
		end

	end)
	if not ok then
		warn("[FORGE] extras error: " .. tostring(err))
		notify("Some extra features failed to load (see console)")
	end
end

-- ============================ FLING (ported from Lume Fling UI): select a player, fling them, tune power ============================
do
	local okFl, errFl = pcall(function()
		local fpg = addCategory("Fling", "Fling", "Fling / Player Fling")

		local CONFIG = {
			Power = 3000,          -- linear speed applied to your root while flinging
			Spin = 5000,           -- angular speed applied to your root
			Lift = 250,            -- small upward component
			Lead = 0.12,           -- seconds of target-velocity prediction
			Direction = 1,         -- 1 = away from your start position, -1 = toward
			MaxTime = 5,           -- auto-stop one target after this many seconds
			SwitchTime = 0.6,      -- seconds per target when several are active
			TargetLostGrace = 2,   -- seconds to wait for a target's character
			SuccessSpeed = 400,    -- target speed that counts as "flung"
			OwnershipFailFrames = 20,
		}

		-- state ------------------------------------------------------------
		local Rows = {}            -- [Player] = { frame, stroke, dot }
		local Selected = nil
		local ActiveList = {}      -- ordered array of flung players
		local ActiveData = {}      -- [Player] = { t0, lostSince }
		local originCF = nil
		local hbConn, rsConn = nil, nil
		local rotateIdx, lastSwitch, failCount = 1, 0, 0
		local targetLabel, statusLabel, listEmpty

		local function flingToast(title, content, kind)
			pcall(function()
				LUME:Notify({Title = title, Content = content, Type = kind or "info", Duration = 2.5})
			end)
		end

		local function setStatus(msg)
			if statusLabel and statusLabel.Parent then
				statusLabel.Text = "Status: " .. tostring(msg)
			end
		end

		-- safe character / physics helpers -------------------------------------
		local function getLocal()
			local char = LP and LP.Character
			if not char or not char.Parent then
				return nil, nil, nil, "No character"
			end
			local h = char:FindFirstChildOfClass("Humanoid")
			local hrp = char:FindFirstChild("HumanoidRootPart")
			if not h or not hrp or not hrp:IsA("BasePart") then
				return nil, nil, nil, "Character not ready"
			end
			if h.Health <= 0 then
				return nil, nil, nil, "You are dead"
			end
			if hrp.Anchored then
				return nil, nil, nil, "Root part is anchored"
			end
			return char, h, hrp, nil
		end

		-- ReceiveAge ~ 0 means this client simulates the part
		local function ownsPhysics(part)
			local okA, age = pcall(function() return part.ReceiveAge end)
			if not okA or type(age) ~= "number" then
				return true
			end
			return age <= 0.1
		end

		local function getTargetParts(plr)
			local char = plr and plr.Character
			if not char then
				return nil, nil
			end
			local troot = char:FindFirstChild("HumanoidRootPart")
			local thum = char:FindFirstChildOfClass("Humanoid")
			if troot and troot:IsA("BasePart") and thum then
				return troot, thum
			end
			return nil, nil
		end

		-- row visuals ------------------------------------------------------------
		local function refreshRow(plr)
			local r = Rows[plr]
			if not r or not r.frame.Parent then
				return
			end
			local isSel = Selected == plr
			tween(r.frame, 0.15, {BackgroundColor3 = isSel and HOVER or TILE})
			r.stroke.Color = isSel and ACCENT or LINE
			r.dot.Visible = ActiveData[plr] ~= nil
		end

		local function selectPlayer(plr)
			local prev = Selected
			Selected = plr
			if prev then refreshRow(prev) end
			if plr then refreshRow(plr) end
			if targetLabel then
				targetLabel.Text = plr and ("Target: " .. plr.DisplayName .. "  (@" .. plr.Name .. ")") or "Target: none"
			end
		end

		-- fling engine -------------------------------------------------------------
		local function endSession()
			if hbConn then
				hbConn:Disconnect()
				hbConn = nil
			end
			if rsConn then
				rsConn:Disconnect()
				rsConn = nil
			end
			local _, h, hrp = getLocal()
			if hrp then
				pcall(function()
					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.AssemblyAngularVelocity = Vector3.zero
					if originCF then
						hrp.CFrame = originCF
					end
				end)
			end
			if h then
				pcall(function()
					h:ChangeState(Enum.HumanoidStateType.GettingUp)
				end)
			end
			originCF = nil
			failCount = 0
			rotateIdx = 1
		end

		local function stopFling(plr)
			if not plr or not ActiveData[plr] then
				return
			end
			ActiveData[plr] = nil
			local idx = table.find(ActiveList, plr)
			if idx then
				table.remove(ActiveList, idx)
			end
			refreshRow(plr)
			if #ActiveList == 0 then
				endSession()
			end
		end

		local function stopAll()
			local copy = table.clone(ActiveList)
			for _, plr in ipairs(copy) do
				ActiveData[plr] = nil
				refreshRow(plr)
			end
			table.clear(ActiveList)
			endSession()
		end

		-- runs on Heartbeat (after physics) so this state is what replicates
		local function step()
			local _, _, hrp, err = getLocal()
			if not hrp then
				setStatus((err or "Character missing") .. " - stopped")
				stopAll()
				return
			end

			if not ownsPhysics(hrp) then
				failCount = failCount + 1
				if failCount > CONFIG.OwnershipFailFrames then
					setStatus("No physics ownership - stopped")
					flingToast("Fling stopped", "No physics ownership of your character.", "warning")
					stopAll()
					return
				end
			else
				failCount = 0
			end

			if #ActiveList == 0 then
				return
			end

			local now = os.clock()
			if now - lastSwitch >= CONFIG.SwitchTime then
				rotateIdx = (rotateIdx % #ActiveList) + 1
				lastSwitch = now
			end
			if rotateIdx > #ActiveList then
				rotateIdx = 1
			end

			local target = ActiveList[rotateIdx]
			local data = target and ActiveData[target]
			if not target or not data then
				return
			end

			if now - data.t0 > CONFIG.MaxTime then
				setStatus("Timed out: " .. target.DisplayName)
				stopFling(target)
				return
			end

			local tRoot, tHum = getTargetParts(target)
			if not tRoot or tHum.Health <= 0 then
				data.lostSince = data.lostSince or now
				if now - data.lostSince > CONFIG.TargetLostGrace then
					setStatus("Target unavailable: " .. target.DisplayName)
					stopFling(target)
				end
				return
			end
			data.lostSince = nil

			local tVel = tRoot.AssemblyLinearVelocity
			if tVel.Magnitude > CONFIG.SuccessSpeed then
				setStatus("Flung " .. target.DisplayName)
				flingToast("Flung", target.DisplayName, "success")
				stopFling(target)
				return
			end

			local pos = tRoot.Position + tVel * CONFIG.Lead
			local from = originCF and originCF.Position or hrp.Position
			local flat = tRoot.Position - from
			flat = Vector3.new(flat.X, 0, flat.Z)
			local dir = flat.Magnitude > 0.1 and flat.Unit or tRoot.CFrame.LookVector

			hrp.CFrame = CFrame.new(pos)
			hrp.AssemblyAngularVelocity = Vector3.new(0, CONFIG.Spin, 0)
			hrp.AssemblyLinearVelocity = dir * CONFIG.Power * CONFIG.Direction + Vector3.new(0, CONFIG.Lift, 0)
		end

		local function startFling(plr)
			if not plr or plr == LP or not plr.Parent then
				setStatus("Select a player first")
				return
			end
			if ActiveData[plr] then
				setStatus("Already flinging " .. plr.DisplayName)
				return
			end

			local _, _, hrp, err = getLocal()
			if not hrp then
				setStatus(err or "Character not ready")
				return
			end
			if not getTargetParts(plr) then
				setStatus(plr.DisplayName .. " has no loaded character")
				return
			end

			if #ActiveList == 0 then
				originCF = hrp.CFrame
				failCount = 0
				lastSwitch = os.clock()
				hbConn = RunService.Heartbeat:Connect(function()
					local okS, e = pcall(step)
					if not okS then
						warn("[FORGE] fling step error: " .. tostring(e))
						stopAll()
						setStatus("Error - stopped")
					end
				end)
				-- zero local velocity before the next physics step so you don't fling yourself
				rsConn = RunService.RenderStepped:Connect(function()
					local char = LP.Character
					local rt = char and char:FindFirstChild("HumanoidRootPart")
					if rt and rt:IsA("BasePart") then
						rt.AssemblyLinearVelocity = Vector3.zero
						rt.AssemblyAngularVelocity = Vector3.zero
					end
				end)
			end

			ActiveData[plr] = {t0 = os.clock(), lostSince = nil}
			table.insert(ActiveList, plr)
			refreshRow(plr)
			setStatus("Flinging " .. plr.DisplayName)
		end

		-- UI: target + player list -------------------------------------------------
		UI.Header(fpg, "Target")
		targetLabel = UI.Info(fpg, "Target: none")

		UI.Header(fpg, "Players")
		local listHolder = row(fpg, 236)
		local list = new("ScrollingFrame", {
			Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4), BackgroundTransparency = 1, BorderSizePixel = 0,
			ScrollBarThickness = 2, ScrollBarImageColor3 = MUTED, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		}, listHolder)
		new("UIPadding", {PaddingRight = UDim.new(0, 4)}, list)
		new("UIListLayout", {Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.Name}, list)

		listEmpty = label(listHolder, {
			Size = UDim2.fromScale(1, 1), Text = "No other players in this server", TextSize = 12, TextColor3 = MUTED,
			TextXAlignment = Enum.TextXAlignment.Center, Visible = false,
		})

		local function updateEmpty()
			local n = 0
			for _ in pairs(Rows) do
				n = n + 1
			end
			listEmpty.Visible = n == 0
		end

		local function removeRow(plr)
			local r = Rows[plr]
			if r then
				r.frame:Destroy()
				Rows[plr] = nil
			end
			updateEmpty()
		end

		local function addRow(plr)
			if plr == LP or Rows[plr] then
				return
			end

			local frame = new("Frame", {
				Name = string.lower(plr.DisplayName) .. "_" .. plr.UserId,
				Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = TILE, BackgroundTransparency = 0.12, BorderSizePixel = 0,
			}, list)
			corner(frame, 8)
			local rowStroke = stroke(frame)

			local thumb = new("ImageLabel", {
				Size = UDim2.fromOffset(34, 34), Position = UDim2.new(0, 8, 0.5, -17), BackgroundColor3 = HOVER, BorderSizePixel = 0, Image = "",
			}, frame)
			corner(thumb, 17)

			label(frame, {
				Text = plr.DisplayName, Font = Enum.Font.GothamBold, TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd,
				Size = UDim2.new(1, -84, 0, 18), Position = UDim2.fromOffset(50, 7),
			})
			label(frame, {
				Text = "@" .. plr.Name, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = MUTED, TextTruncate = Enum.TextTruncate.AtEnd,
				Size = UDim2.new(1, -84, 0, 14), Position = UDim2.fromOffset(50, 26),
			})

			local dot = new("Frame", {
				Size = UDim2.fromOffset(8, 8), Position = UDim2.new(1, -18, 0.5, -4), BackgroundColor3 = GOOD, BorderSizePixel = 0, Visible = false,
			}, frame)
			corner(dot, 4)

			local hit = new("TextButton", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 3}, frame)
			hit.Activated:Connect(function()
				selectPlayer(plr)
			end)

			Rows[plr] = {frame = frame, stroke = rowStroke, dot = dot}

			-- avatar thumbnail (async, guarded)
			task.spawn(function()
				local okT, content = pcall(function()
					return (Players:GetUserThumbnailAsync(plr.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48))
				end)
				if okT and content and thumb.Parent then
					thumb.Image = content
				end
			end)

			refreshRow(plr)
			updateEmpty()
		end

		-- UI: actions ----------------------------------------------------------------
		UI.Header(fpg, "Actions")
		UI.Button(fpg, "Fling Selected", function()
			if not Selected then
				setStatus("Select a player first")
				return
			end
			startFling(Selected)
		end)
		UI.Button(fpg, "Stop Fling (Selected)", function()
			if not Selected then
				setStatus("Select a player first")
				return
			end
			if ActiveData[Selected] then
				stopFling(Selected)
				setStatus("Stopped " .. Selected.DisplayName)
			else
				setStatus("Not flinging " .. Selected.DisplayName)
			end
		end)
		UI.Button(fpg, "Stop All Flings", function()
			stopAll()
			setStatus("Stopped all")
		end)
		statusLabel = UI.Info(fpg, "Status: ready")

		-- UI: settings ---------------------------------------------------------------
		UI.Header(fpg, "Fling power")
		UI.Slider(fpg, "Power", 500, 9000, CONFIG.Power, function(v) CONFIG.Power = v end, "", 100)
		UI.Slider(fpg, "Spin", 1000, 9999, CONFIG.Spin, function(v) CONFIG.Spin = v end, "", 100)
		UI.Slider(fpg, "Lift", 0, 1000, CONFIG.Lift, function(v) CONFIG.Lift = v end, "", 10)
		UI.Slider(fpg, "Prediction", 0, 0.4, CONFIG.Lead, function(v) CONFIG.Lead = v end, "s", 0.01)

		UI.Header(fpg, "Behaviour")
		UI.Toggle(fpg, "Direction: Toward (off = Away)", false, function(on)
			CONFIG.Direction = on and -1 or 1
		end)
		UI.Slider(fpg, "Max time per target", 1, 15, CONFIG.MaxTime, function(v) CONFIG.MaxTime = v end, "s", 1)

		-- players + lifecycle ----------------------------------------------------------
		for _, plr in ipairs(Players:GetPlayers()) do
			addRow(plr)
		end
		updateEmpty()

		conn(Players.PlayerAdded:Connect(addRow))
		conn(Players.PlayerRemoving:Connect(function(plr)
			stopFling(plr)
			if Selected == plr then
				selectPlayer(nil)
			end
			removeRow(plr)
		end))

		-- your own respawn resets everything
		conn(LP.CharacterRemoving:Connect(function()
			if #ActiveList > 0 then
				stopAll()
				setStatus("Character reset - stopped")
			end
		end))

		-- always release forces when the script is unloaded
		addCleanup(function() pcall(stopAll) end)
	end)
	if not okFl then
		warn("[FORGE] fling tab error: " .. tostring(errFl))
		notify("Fling tab failed to load (see console)")
	end
end

-- ============================ FRIENDS: search online friends, see their game, click to join ============================
do
	local okF, errF = pcall(function()
		local fpage = addCategory("Friends", "Friends", "Friends / Join")
		UI.Info(fpage, "Shows your friends who are online and the game they're in. Tap a friend to join their server (only works if they allow joins). Updates every 20 seconds while this page is open.")

		local friends = {}
		local refresh
		local searchBox = UI.Input(fpage, "Search friend or game", "Refresh", function() refresh(true) end)

		UI.Button(fpage, "Copy last join link", function()
			if lastJoinLink and setclip then setclip(lastJoinLink) notify("Join link copied")
			elseif not lastJoinLink then notify("Tap a friend first")
			else notify("Clipboard not supported") end
		end)

		local holder = new("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = nextOrder(fpage)}, fpage)
		new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, holder)

		-- a friend is joinable as soon as we know which place they're in (the JobId is a bonus: it lets us hit their exact server)
		local function isJoinable(f) return f.PlaceId ~= nil end

		-- normalises Player:GetFriendsOnline() entries and Presence API entries into one shape
		local function norm(raw)
			local pid = tonumber(raw.PlaceId or raw.placeId)
			if pid == 0 then pid = nil end
			local root = tonumber(raw.RootPlaceId or raw.rootPlaceId)
			if root == 0 then root = nil end
			local gid = raw.GameId or raw.gameId
			gid = (gid ~= nil and tostring(gid) ~= "") and tostring(gid) or nil
			return {
				UserName = raw.UserName or raw.Username,
				DisplayName = raw.DisplayName or raw.displayName or raw.UserName or raw.Username,
				UserId = raw.VisitorId or raw.UserId or raw.userId,
				LastLocation = raw.LastLocation or raw.lastLocation,
				PlaceId = pid or (root and root),
				RootPlaceId = root,
				GameId = gid,
			}
		end

		-- primary: Player:GetFriendsOnline (gives PlaceId + GameId/JobId). fallback: GetFriendsAsync + Presence API
		local function fetchFriends()
			local okR, res = pcall(function() return LP:GetFriendsOnline(200) end)
			if okR and type(res) == "table" then
				local out = {}
				for _, raw in ipairs(res) do out[#out + 1] = norm(raw) end
				return out
			end
			local reqf = (syn and syn.request) or http_request or request or (http and http.request)
			if not reqf then return nil, tostring(res) end
			local okF, ids, byId = pcall(function()
				local ids, byId = {}, {}
				local pages = Players:GetFriendsAsync(LP.UserId)
				while true do
					for _, it in ipairs(pages:GetCurrentPage()) do ids[#ids + 1] = it.Id byId[it.Id] = it end
					if pages.IsFinished then break end
					pages:AdvanceToNextPageAsync()
				end
				return ids, byId
			end)
			if not okF then return nil, tostring(ids) end
			local out = {}
			for i = 1, #ids, 50 do
				local chunk = {}
				for j = i, math.min(i + 49, #ids) do chunk[#chunk + 1] = ids[j] end
				local okP, resp = pcall(function()
					return reqf({Url = "https://presence.roblox.com/v1/presence/users", Method = "POST", Headers = {["Content-Type"] = "application/json"},
						Body = HttpService:JSONEncode({userIds = chunk})})
				end)
				if okP and resp and resp.Body then
					local okD, data = pcall(function() return HttpService:JSONDecode(resp.Body) end)
					if okD and data and data.userPresences then
						for _, p in ipairs(data.userPresences) do
							if p.userPresenceType == 2 or p.userPresenceType == 1 then
								local fr = byId[p.userId] or {}
								out[#out + 1] = norm({UserName = fr.Username, DisplayName = fr.DisplayName, UserId = p.userId, LastLocation = p.lastLocation,
									PlaceId = p.placeId, RootPlaceId = p.rootPlaceId, GameId = p.gameId})
							end
						end
					end
				end
			end
			if #out == 0 then return nil, "presence unavailable" end
			return out
		end

		local function join(f)
			local name = tostring(f.DisplayName or f.UserName or "friend")
			if not isJoinable(f) then notify(name .. " isn't in a joinable game") return end
			joinGame(f.PlaceId, f.GameId, name, f.RootPlaceId)
		end

		local function render()
			for _, c in ipairs(holder:GetChildren()) do
				if c:IsA("GuiObject") then c:Destroy() end
			end
			local q = string.lower(searchBox.Text or "")
			local shown = 0
			for i, f in ipairs(friends) do
				local name = tostring(f.DisplayName or f.UserName or "?")
				local uname = tostring(f.UserName or "")
				local loc = tostring(f.LastLocation or "")
				local inGame = isJoinable(f)
				if q == "" or string.find(string.lower(name), q, 1, true) or string.find(string.lower(uname), q, 1, true) or string.find(string.lower(loc), q, 1, true) then
					shown += 1
					local r = new("TextButton", {Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = TILE, BackgroundTransparency = 0.12, Text = "", AutoButtonColor = false, LayoutOrder = i}, holder)
					corner(r, 8) stroke(r)
					r.MouseEnter:Connect(function() tween(r, 0.12, {BackgroundColor3 = HOVER}) end)
					r.MouseLeave:Connect(function() tween(r, 0.12, {BackgroundColor3 = TILE}) end)
					label(r, {Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -92, 0, 20), Text = name .. (uname ~= "" and ("  @" .. uname) or ""), Font = Enum.Font.GothamBold, TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd})
					label(r, {Position = UDim2.fromOffset(12, 25), Size = UDim2.new(1, -92, 0, 16), Text = inGame and (loc ~= "" and loc or "In a game") or (loc ~= "" and loc or "Online"),
						TextSize = 11, TextColor3 = inGame and GOOD or MUTED, TextTruncate = Enum.TextTruncate.AtEnd})
					local pill = label(r, {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(60, 26), Text = inGame and "Join" or "Online",
						TextSize = 12, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = inGame and 0 or 0.4,
						BackgroundColor3 = inGame and ACCENT or PAPER, TextColor3 = inGame and PAPER or MUTED})
					corner(pill, 7)
					r.MouseButton1Click:Connect(function() join(f) end)
				end
			end
			if shown == 0 then
				label(holder, {Size = UDim2.new(1, 0, 0, 30), Text = (#friends == 0) and "No friends online right now." or "No friends match your search.", TextSize = 12, TextColor3 = MUTED,
					TextXAlignment = Enum.TextXAlignment.Center})
			end
		end

		local busy = false
		refresh = function(manual)
			if busy then return end
			busy = true
			local list, errList = fetchFriends()
			busy = false
			if list then
				friends = list
				table.sort(friends, function(a, b)
					local ja, jb = isJoinable(a), isJoinable(b)
					if ja ~= jb then return ja end
					return string.lower(tostring(a.DisplayName or a.UserName or "")) < string.lower(tostring(b.DisplayName or b.UserName or ""))
				end)
				render()
				if manual then notify("Friends updated (" .. #friends .. " online)") end
			else
				warn("[FORGE] friends error: " .. tostring(errList))
				if manual then notify("Couldn't load friends") end
			end
		end

		searchBox:GetPropertyChangedSignal("Text"):Connect(render)

		local alive, last = true, 0
		addCleanup(function() alive = false end)
		task.spawn(function()
			while alive do
				if tabs["Universal"].Visible and fpage.Visible and tick() - last > 20 then
					last = tick()
					refresh(false)
				end
				task.wait(1)
			end
		end)
	end)
	if not okF then
		warn("[FORGE] friends tab error: " .. tostring(errF))
		notify("Friends tab failed to load (see console)")
	end
end

-- ============================ SCRIPTBLOX: search / trending / run ============================
do
	local okSB, errSB = pcall(function()
		local pSB = addCategory("ScriptBlox", "ScriptBlox", "ScriptBlox / Search / Trending")
		UI.Info(pSB, "Search ScriptBlox or load the trending scripts. Run fetches the script and executes it. Only run scripts you trust: they are third-party code and execute with full access.")

		local API = "https://scriptblox.com/api/script"
		local mode, curQuery, curPage, hasMore, busy, token = "trending", "", 1, false, false, 0
		local cards = {}

		-- ---------- http helper: request / http_request / syn.request / http.request, then game:HttpGet ----------
		local function httpGet(url)
			local env = (type(getgenv) == "function" and getgenv()) or _G
			local req = env.request or env.http_request or (env.syn and env.syn.request) or (env.http and env.http.request) or (env.fluxus and env.fluxus.request)
			local why = "no HTTP support"
			if req then
				local okR, res = pcall(req, {Url = url, Method = "GET", Headers = {["Accept"] = "application/json"}})
				if okR and type(res) == "table" then
					local code = res.StatusCode or res.status_code
					if type(res.Body) == "string" and (code == nil or code == 200) then return res.Body end
					why = "HTTP " .. tostring(code)
				elseif not okR then
					why = tostring(res)
				end
			end
			local okG, b = pcall(function() return game:HttpGet(url) end)
			if okG and type(b) == "string" and #b > 0 then return b end
			return nil, why
		end

		local function decode(body)
			local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
			if ok and type(data) == "table" then return data end
		end

		-- GET /api/script/raw/<_id> (falls back to the slug). The reply is JSON {script = "..."} or the plain code.
		local function fetchRaw(s)
			local tries = {s._id, s.slug}
			local lastErr = "no id"
			for _, key in ipairs(tries) do
				if key and key ~= "" then
					local body, why = httpGet(API .. "/raw/" .. tostring(key))
					if body then
						local data = decode(body)
						if data then
							if type(data.script) == "string" and #data.script > 0 then return data.script end
							lastErr = tostring(data.message or "empty response")
						else
							return body -- not JSON: it's the script itself
						end
					else
						lastErr = why or lastErr
					end
				end
			end
			return nil, lastErr
		end

		-- ---------- running (loadstring inside pcall + task.spawn) ----------
		local function runScript(s)
			task.spawn(function()
				local title = tostring(s.title or "script")
				if type(loadstring) ~= "function" then notify("This executor has no loadstring") return end
				notify("Fetching: " .. title)
				local code, why = fetchRaw(s)
				if not code then notify("Couldn't fetch script (" .. tostring(why) .. ")") return end
				local fn, cerr = loadstring(code)
				if not fn then
					warn("[FORGE] ScriptBlox compile error: " .. tostring(cerr))
					notify("Script failed to compile (see console)")
					return
				end
				notify("Running: " .. title)
				task.spawn(function()
					local okRun, rerr = pcall(fn)
					if not okRun then
						warn("[FORGE] ScriptBlox script error: " .. tostring(rerr))
						notify("Script errored (see console)")
					end
				end)
			end)
		end

		-- ---------- UI ----------
		local status = UI.Info(pSB, "Loading trending...")
		local searchBox = UI.Input(pSB, "Search ScriptBlox (e.g. blox fruits)", "Search", function(txt)
			txt = (txt or ""):gsub("^%s+", ""):gsub("%s+$", "")
			if txt == "" then notify("Type something to search") return end
			mode, curQuery, curPage = "search", txt, 1
			task.spawn(function() Forge._sbLoad(false) end)
		end)
		UI.Button(pSB, "Load trending scripts", function()
			mode, curQuery, curPage = "trending", "", 1
			task.spawn(function() Forge._sbLoad(false) end)
		end)

		local holder = new("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = nextOrder(pSB)}, pSB)
		new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, holder)

		local moreBtn = UI.Button(pSB, "Load more results...", function()
			if busy or not hasMore then return end
			curPage += 1
			Forge._sbLoad(true)
		end)
		moreBtn.Visible = false

		local function chip(parent, text, col, order)
			local c = label(parent, {Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, Text = text, TextSize = 11, Font = Enum.Font.GothamBold, TextColor3 = PAPER,
				BackgroundTransparency = 0, BackgroundColor3 = col, TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = order})
			new("UIPadding", {PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7)}, c)
			corner(c, 9)
			return c
		end

		local function addCard(s)
			local card = new("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = TILE, BackgroundTransparency = 0.12,
				BorderSizePixel = 0, LayoutOrder = #cards + 1}, holder)
			corner(card, 8) stroke(card)
			new("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8)}, card)
			new("UIListLayout", {Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder}, card)

			label(card, {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = tostring(s.title or "Untitled"), TextWrapped = true,
				Font = Enum.Font.GothamBold, TextSize = 14, LayoutOrder = 1})
			local gameName = (type(s.game) == "table" and s.game.name) or nil
			label(card, {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = gameName and ("Game: " .. tostring(gameName)) or "Game: Universal",
				TextWrapped = true, TextSize = 12, TextColor3 = MUTED, LayoutOrder = 2})

			local tags = new("Frame", {Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, LayoutOrder = 3}, card)
			new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder}, tags)
			local n = 0
			local function tag(text, col) n += 1 chip(tags, text, col, n) end
			if s.key then tag("Key", WARN) else tag("Free", GOOD) end
			if s.verified then tag("Verified", GOOD) end
			if s.isPatched then tag("Patched", BAD) end
			if s.isUniversal or not gameName then tag("Universal", ACCENT2) end

			local run = new("TextButton", {Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = ACCENT, Text = "Run", TextColor3 = PAPER, Font = Enum.Font.GothamBold, TextSize = 13,
				AutoButtonColor = false, LayoutOrder = 4}, card)
			corner(run, 6)
			run.MouseEnter:Connect(function() tween(run, 0.1, {BackgroundColor3 = ACCENT2}) end)
			run.MouseLeave:Connect(function() tween(run, 0.1, {BackgroundColor3 = ACCENT}) end)
			run.MouseButton1Click:Connect(function() runScript(s) end)

			cards[#cards + 1] = card
		end

		local function clearCards()
			for _, c in ipairs(cards) do pcall(function() c:Destroy() end) end
			table.clear(cards)
		end

		-- ---------- load (search / trending / next page) ----------
		function Forge._sbLoad(append)
			if busy then return end
			busy = true
			token += 1
			local my = token
			status.Text = (mode == "trending") and "Loading trending..." or ("Searching \"" .. curQuery .. "\"...")
			local url = (mode == "trending") and (API .. "/trending")
				or (API .. "/search?q=" .. HttpService:UrlEncode(curQuery) .. "&page=" .. curPage .. "&max=20")
			local body, why = httpGet(url)
			if my ~= token then busy = false return end
			if not body then
				status.Text = "Request failed (" .. tostring(why) .. "). This needs executor HTTP support."
				if append then curPage -= 1 end
				busy = false
				return
			end
			local data = decode(body)
			local result = data and data.result
			local list = result and result.scripts
			if type(list) ~= "table" then
				status.Text = "ScriptBlox returned an unexpected reply."
				if append then curPage -= 1 end
				busy = false
				return
			end
			if not append then clearCards() end
			for _, s in ipairs(list) do if type(s) == "table" and s._id then addCard(s) end end

			local total = tonumber(result.totalPages)
			hasMore = mode == "search" and ((total and curPage < total) or (not total and result.nextPage ~= nil and #list > 0)) or false
			moreBtn.Visible = hasMore
			if #cards == 0 then
				status.Text = "No scripts found."
			elseif mode == "trending" then
				status.Text = "Trending: " .. #cards .. " scripts"
			else
				status.Text = #cards .. " results for \"" .. curQuery .. "\"" .. (total and (" (page " .. curPage .. "/" .. total .. ")") or "")
			end
			busy = false
		end

		-- first time this page is opened, load trending
		local firstOpen
		firstOpen = pSB:GetPropertyChangedSignal("Visible"):Connect(function()
			if pSB.Visible then
				firstOpen:Disconnect()
				task.spawn(function() Forge._sbLoad(false) end)
			end
		end)
	end)
	if not okSB then
		warn("[FORGE] ScriptBlox error: " .. tostring(errSB))
		notify("ScriptBlox tab failed to load (see console)")
	end
end

-- ============================ BROOKHAVEN TAB (ported from the hub) ============================
do
	local ok, err = pcall(function()
		local ReplicatedStorage = svc("ReplicatedStorage")
		local SoundService = svc("SoundService")
		local Debris = svc("Debris")

		local BHAlive = true
		local startTick = tick()
		local BHConns = setmetatable({}, {__mode = "k"}) -- weak: finished connections are collected, live ones get disconnected on unload
		local BHCreated = {} -- instances made by the shader pack, destroyed on unload
		local RealInstance = Instance
		local function BHHeartbeat(fn)
			local c = RunService.Heartbeat:Connect(fn)
			BHConns[c] = true
			return c
		end

		-- ---------- tab + categories ----------
		local BHTab = makeCatTab("Brookhaven")
		local function cat(id, pill, full)
			local p = BHTab.add(id, pill, full)
			UI.Header(p, full)
			return p
		end
		local pInfo   = cat("Info",     "Info",       "Information")
		local pShade  = cat("Shaders",  "Shaders",    "Shaders")
		local pFx     = cat("Effects",  "Effects",    "Avatar Effects / Fires / Smokes")
		local pAvatar = cat("Avatar",   "Avatar",     "Avatar")
		local pTroll  = cat("Troll",    "Troll",      "Troll Players / Anti Tools / Sign")
		local pProps  = cat("Props",    "Props",      "Props")
		local pName   = cat("NameBio",  "Name & Bio", "Name & Bio")
		local pMusic  = cat("Music",    "Music",      "Music")
		local pHouse  = cat("House",    "House",      "House")
		local pCars   = cat("Vehicles", "Vehicles",   "Vehicles")
		local pTools  = cat("Tools",    "Items",      "Items / Tools")
		local pTP     = cat("Teleports", "Teleports", "Teleports")

		-- ---------- button grid widget (toggleable = radio-style selection) ----------
		local function Grid(page, cols, items, toggleable)
			local holder = new("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = nextOrder(page)}, page)
			new("UIGridLayout", {CellPadding = UDim2.fromOffset(6, 6), CellSize = UDim2.new(1 / cols, -math.ceil(6 * (cols - 1) / cols), 0, 32), SortOrder = Enum.SortOrder.LayoutOrder}, holder)
			local sel
			for i, it in ipairs(items) do
				local b = new("TextButton", {BackgroundColor3 = TILE, BackgroundTransparency = 0.12, Text = it[1], TextColor3 = INK, Font = Enum.Font.GothamMedium, TextSize = 11,
					TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, AutoButtonColor = false, LayoutOrder = i}, holder)
				corner(b, 8) stroke(b)
				new("UIPadding", {PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4)}, b)
				b.MouseEnter:Connect(function() if sel ~= b then tween(b, 0.12, {BackgroundColor3 = HOVER}) end end)
				b.MouseLeave:Connect(function() if sel ~= b then tween(b, 0.12, {BackgroundColor3 = TILE}) end end)
				b.MouseButton1Click:Connect(function()
					if toggleable then
						if sel and sel ~= b then tween(sel, 0.12, {BackgroundColor3 = TILE}) sel.TextColor3 = INK end
						sel = b
						tween(b, 0.12, {BackgroundColor3 = ACCENT})
						b.TextColor3 = PAPER
					end
					if it[2] then task.spawn(it[2]) end
				end)
			end
			return holder
		end

		-- ---------- state ----------
		local State = {
			Target = nil, SelectedEffect = nil, SelectedFire = "Green", FireEnabled = false, FireLoop = nil,
			SelectedFireColor = "White", SelectedSmokeColor = "White", SelectedSkin = nil, SelectedVehicle = nil,
			PlacaText = "", RGBSpeed = 3, CarSpeed = 200, CarTurbo = 11.3,
			LoopTP = false, NameRGB = false, BioRGB = false, NameBioRGB = false, BicycleRGB = false, RadioRGB = false,
			KillAllCars = false, AntiToolsSingle = false, AntiToolsAll = false, GarageLoop = false, ShadersOn = false,
			PropRGBConn = nil, OrbitConn = nil, SpectateConn = nil, HouseRGB = nil, HouseTextRGB = nil, Hack3dHouseText = nil, VehicleRGB = nil,
			CamOrigSubject = nil, CamOrigType = nil,
		}

		-- ---------- helpers ----------
		local function resolveTarget(name)
			name = tostring(name or "")
			if name == "" then return nil end
			local direct = Players:FindFirstChild(name)
			if direct then return direct end
			local q, best = name:lower(), nil
			for _, p in ipairs(Players:GetPlayers()) do
				local n, d = p.Name:lower(), p.DisplayName:lower()
				if n == q or d == q then return p end
				if not best and (n:sub(1, #q) == q or d:sub(1, #q) == q) then best = p end
			end
			return best
		end
		local function setTarget(text)
			local p = resolveTarget(text)
			if p then
				State.Target = p.Name
				notify("Target set to: " .. p.Name)
			else
				State.Target = nil
				notify("No player matches \"" .. tostring(text) .. "\"")
			end
		end

		local function fireRE(remote, ...)
			pcall(function(...)
				local r = ReplicatedStorage:WaitForChild("RE", 5)
				if r and r:FindFirstChild(remote) then r[remote]:FireServer(...) end
			end, ...)
		end
		local function invokeRE(remote, ...)
			pcall(function(...)
				local r = ReplicatedStorage:WaitForChild("RE", 5)
				if r and r:FindFirstChild(remote) then r[remote]:InvokeServer(...) end
			end, ...)
		end
		local function findPath(root, names)
			local cur = root
			for _, n in ipairs(names) do
				cur = cur and cur:FindFirstChild(n)
			end
			return cur
		end
		local function waitPath(root, names, t)
			local cur = root
			for _, n in ipairs(names) do
				cur = cur and cur:WaitForChild(n, t or 5)
			end
			return cur
		end
		local function getRainbowColor(speed)
			return Color3.fromHSV(((tick() * (speed or 1)) % 5) / 5, 1, 1)
		end

		-- ---------- copy avatar ----------
		local function copyAvatar()
			local TPlayer = resolveTarget(State.Target)
			if not TPlayer then notify("No target selected.") return end
			if not TPlayer.Character then notify("Target has no character.") return end
			local LHumanoid = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
			local THumanoid = TPlayer.Character:FindFirstChildOfClass("Humanoid")
			if not (LHumanoid and THumanoid) then return end
			local Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
			if not Remotes then notify("Remotes folder not found.") return end

			local LDesc = LHumanoid:GetAppliedDescription()
			for _, acc in ipairs(LDesc:GetAccessories(true)) do
				if acc.AssetId and tonumber(acc.AssetId) then
					pcall(function() Remotes.Wear:InvokeServer(tonumber(acc.AssetId)) end)
					task.wait(0.2)
				end
			end
			if tonumber(LDesc.Shirt) then pcall(function() Remotes.Wear:InvokeServer(tonumber(LDesc.Shirt)) end) task.wait(0.2) end
			if tonumber(LDesc.Pants) then pcall(function() Remotes.Wear:InvokeServer(tonumber(LDesc.Pants)) end) task.wait(0.2) end
			if tonumber(LDesc.Face)  then pcall(function() Remotes.Wear:InvokeServer(tonumber(LDesc.Face))  end) task.wait(0.2) end

			local PDesc = THumanoid:GetAppliedDescription()
			local body = {PDesc.Torso, PDesc.RightArm, PDesc.LeftArm, PDesc.RightLeg, PDesc.LeftLeg, PDesc.Head}
			pcall(function() Remotes.ChangeCharacterBody:InvokeServer(body) end)
			task.wait(0.5)

			if tonumber(PDesc.Shirt) then pcall(function() Remotes.Wear:InvokeServer(tonumber(PDesc.Shirt)) end) task.wait(0.3) end
			if tonumber(PDesc.Pants) then pcall(function() Remotes.Wear:InvokeServer(tonumber(PDesc.Pants)) end) task.wait(0.3) end
			if tonumber(PDesc.Face)  then pcall(function() Remotes.Wear:InvokeServer(tonumber(PDesc.Face))  end) task.wait(0.3) end
			for _, v in ipairs(PDesc:GetAccessories(true)) do
				if v.AssetId and tonumber(v.AssetId) then
					pcall(function() Remotes.Wear:InvokeServer(tonumber(v.AssetId)) end)
					task.wait(0.3)
				end
			end
			local skin = TPlayer.Character:FindFirstChild("Body Colors")
			if skin then
				pcall(function() Remotes.ChangeBodyColor:FireServer(tostring(skin.HeadColor)) end)
				task.wait(0.3)
			end
			if tonumber(PDesc.IdleAnimation) then
				pcall(function() Remotes.Wear:InvokeServer(tonumber(PDesc.IdleAnimation)) end)
				task.wait(0.3)
			end
			local Bag = TPlayer:FindFirstChild("PlayersBag")
			if Bag then
				if Bag:FindFirstChild("RPName") and Bag.RPName.Value ~= "" then
					pcall(function() Remotes.RPNameText:FireServer("RolePlayName", Bag.RPName.Value) end) task.wait(0.3)
				end
				if Bag:FindFirstChild("RPBio") and Bag.RPBio.Value ~= "" then
					pcall(function() Remotes.RPNameText:FireServer("RolePlayBio", Bag.RPBio.Value) end) task.wait(0.3)
				end
				if Bag:FindFirstChild("RPNameColor") then
					pcall(function() Remotes.RPNameColor:FireServer("PickingRPNameColor", Bag.RPNameColor.Value) end) task.wait(0.3)
				end
				if Bag:FindFirstChild("RPBioColor") then
					pcall(function() Remotes.RPNameColor:FireServer("PickingRPBioColor", Bag.RPBioColor.Value) end) task.wait(0.3)
				end
			end
			notify("Avatar copied from " .. TPlayer.Name .. ".")
		end

		-- ---------- props ----------
		local function GetMyProps()
			local props = {}
			local wsCom = Workspace:FindFirstChild("WorkspaceCom")
			if not wsCom then return props end
			local myName = LP.Name
			for _, folder in ipairs(wsCom:GetChildren()) do
				for _, prop in ipairs(folder:GetChildren()) do
					if prop.Name:find(myName, 1, true) and prop:FindFirstChild("SetCurrentCFrame") then
						table.insert(props, prop)
					end
				end
			end
			return props
		end

		-- ---------- music ----------
		local function playMusic(id)
			id = tostring(id or "")
			fireRE("PlayerToolEvent", "ToolMusicText", id)
			fireRE("1Player1sHous1e", "PickHouseMusicText", id)
			fireRE("1Player1sCa1r", "PickingCarMusicText", id)
			fireRE("1NoMoto1rVehicle1s", "PickingScooterMusicText", id)
		end

		-- ---------- shaders (client-sided; every instance / loop / connection it makes is tracked and removed on unload) ----------
		local function enableShaders()
			local Instance = {new = function(...)
				local o = RealInstance.new(...)
				BHCreated[#BHCreated + 1] = o
				return o
			end}
			local player = LP
			local model = Workspace:FindFirstChild("Model")
	
			if model then
				local function setMat(obj)
					for _, c in pairs(obj:GetChildren()) do
						if c:IsA("BasePart") then c.Material = Enum.Material.Basalt
						elseif c:IsA("Model") or c:IsA("Folder") then setMat(c) end
					end
				end
				if model:FindFirstChild("001_SnowStreet") then setMat(model["001_SnowStreet"]) end
				if model:FindFirstChild("Street") then
					for _, o in pairs(model.Street:GetDescendants()) do
						if o:IsA("BasePart") then o.Material = Enum.Material.Basalt end
					end
				end
				for _, o in pairs(model:GetChildren()) do
					if o:IsA("BasePart") and (o.Name == "Sidewalk" or o.Name == "Wedge") and o.Material == Enum.Material.SmoothPlastic then
						o.Material = Enum.Material.Cobblestone
					end
				end
				model.ChildAdded:Connect(function(obj)
					if obj:IsA("BasePart") and (obj.Name == "Sidewalk" or obj.Name == "Wedge") and obj.Material == Enum.Material.SmoothPlastic then
						obj.Material = Enum.Material.Cobblestone
					end
				end)
			end
	
			local soundPart = Instance.new("Part")
			soundPart.Size = Vector3.new(1, 1, 1)
			soundPart.Transparency = 1
			soundPart.Anchored = true
			soundPart.CanCollide = false
			soundPart.Parent = Workspace
			local character = player.Character or player.CharacterAdded:Wait()
			local hrp = character:WaitForChild("HumanoidRootPart")
	
			local birdSound = Instance.new("Sound")
			birdSound.Name = "BirdsSound"
			birdSound.SoundId = "rbxassetid://1237969272"
			birdSound.Looped = true
			birdSound.Volume = 0.05
			birdSound.Parent = soundPart
	
			local wolfSound = Instance.new("Sound")
			wolfSound.SoundId = "rbxassetid://6654360741"
			wolfSound.Volume = 0.05
			wolfSound.Looped = false
			wolfSound.Parent = Workspace
	
			BHHeartbeat(function()
				if hrp and hrp.Parent then soundPart.Position = hrp.Position + Vector3.new(0, 10, 0) end
			end)
	
			local function isNight()
				local t = Lighting.ClockTime
				return (t >= 18 or t <= 6)
			end
			task.spawn(function()
				while BHAlive do
					if isNight() then
						if birdSound.IsPlaying then birdSound:Stop() end
						if wolfSound.IsPlaying then wolfSound:Stop() end
						wolfSound:Play()
					else
						if wolfSound.IsPlaying then wolfSound:Stop() end
						if not birdSound.IsPlaying then birdSound:Play() end
					end
					task.wait(20)
				end
			end)
	
			local fountainPart = Instance.new("Part")
			fountainPart.Anchored = true
			fountainPart.CanCollide = false
			fountainPart.Transparency = 1
			fountainPart.Size = Vector3.new(1, 1, 1)
			fountainPart.Position = Vector3.new(-27, 19, 15)
			fountainPart.Parent = Workspace
			local attachment = Instance.new("Attachment")
			attachment.Position = Vector3.new(-27, 19, 15)
			attachment.Parent = fountainPart
			local fountainSound = Instance.new("Sound")
			fountainSound.Name = "FountainSound"
			fountainSound.SoundId = "rbxassetid://4766793559"
			fountainSound.Looped = true
			fountainSound.Volume = 0.03
			fountainSound.EmitterSize = 10
			fountainSound.RollOffMode = Enum.RollOffMode.Linear
			fountainSound.MaxDistance = 100
			fountainSound.Parent = attachment
			fountainSound:Play()
	
			local customSound = Instance.new("Sound")
			customSound.Name = "MyCustomSound"
			customSound.SoundId = "rbxassetid://9048659736"
			customSound.Volume = 0.01
			customSound.Looped = true
			customSound.PlayOnRemove = false
			customSound.Parent = Workspace
			customSound:Play()
	
			local active = false
			local stars = {}
			local shootingStarsFolder = Instance.new("Folder", Workspace)
			shootingStarsFolder.Name = "ShootingStars"
			local STAR_COUNT = 300
			local SHOOTING_STAR_CHANCE = 0.3
			local SHOOTING_STAR_MAX = 12
			local shootingStarCooldown = 0.1
	
			local spaceSound = Instance.new("Sound", Workspace)
			spaceSound.SoundId = "rbxassetid://1843520836"
			spaceSound.Volume = 0.3
			spaceSound.Looped = true
			spaceSound.Name = "SpaceAmbience"
	
			local function createStar()
				local star = Instance.new("Part")
				local size = math.random(1, 3) * 0.5
				star.Size = Vector3.new(size, size, size)
				star.Position = Vector3.new(math.random(-1000, 1000), math.random(300, 700), math.random(-1000, 1000))
				star.Anchored = true
				star.CanCollide = false
				star.Material = Enum.Material.Neon
				local colors = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 255, 180), Color3.fromRGB(180, 200, 255) }
				star.Color = colors[math.random(1, #colors)]
				star.Name = "Star"
				star.Parent = Workspace
				local light = Instance.new("PointLight", star)
				light.Brightness = 2 + math.random() * 1.5
				light.Range = 12
				task.spawn(function()
					while star.Parent and active do
						star.Transparency = 0.2 + math.sin(tick() * math.random(2, 5)) * 0.2
						RunService.Heartbeat:Wait()
					end
					if star.Parent then star:Destroy() end
				end)
				table.insert(stars, star)
			end
	
			local function createShootingStar()
				if not active then return end
				local startPos = Vector3.new(math.random(-1000, 1000), math.random(350, 600), math.random(-1000, 1000))
				local dir = Vector3.new(math.random(-1, 1), math.random(-0.1, 0.1), math.random(-1, 1)).Unit
				local speed = math.random(350, 550)
				local isFire = math.random() <= SHOOTING_STAR_CHANCE
				local color = isFire and Color3.fromRGB(255, 50, 50) or Color3.fromRGB(255, 255, 220)
				local trailColor = isFire and ColorSequence.new(Color3.fromRGB(255, 120, 0), Color3.fromRGB(255, 230, 50))
					or ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 255, 180))
				local star = Instance.new("Part")
				star.Size = Vector3.new(0.5, 0.5, 3)
				star.Position = startPos
				star.Anchored = true
				star.CanCollide = false
				star.Material = Enum.Material.Neon
				star.Color = color
				star.Name = "ShootingStar"
				star.Parent = shootingStarsFolder
				local att0 = Instance.new("Attachment", star)
				local att1 = Instance.new("Attachment", star)
				att1.Position = Vector3.new(0, 0, -3)
				local trail = Instance.new("Trail", star)
				trail.Attachment0 = att0
				trail.Attachment1 = att1
				trail.Lifetime = 0.35
				trail.Color = trailColor
				trail.LightEmission = 1
				trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
				local light = Instance.new("PointLight", star)
				light.Brightness = isFire and 12 or 7
				light.Range = 35
				light.Color = color
				if isFire then
					local fire = Instance.new("Fire", star)
					fire.Heat = 15
					fire.Size = 3.5
					fire.Color = Color3.fromRGB(255, 110, 0)
					fire.SecondaryColor = Color3.fromRGB(255, 210, 0)
				end
				local lifetime = math.random(1, 1.5)
				local timePassed = 0
				local conn
				conn = BHHeartbeat(function(dt)
					if not active then conn:Disconnect(); if star.Parent then star:Destroy() end; return end
					timePassed = timePassed + dt
					if timePassed >= lifetime then conn:Disconnect(); if star.Parent then star:Destroy() end; return end
					local curve = math.sin(timePassed * 20) * 0.5
					star.Position = star.Position + (dir + Vector3.new(0, curve, 0)).Unit * speed * dt
				end)
				Debris:AddItem(star, 4)
			end
	
			local function updateSky()
				local hour = Lighting.ClockTime
				local shouldBeActive = hour >= 18 or hour < 6
				if shouldBeActive and not active then
					active = true
					Lighting.FogColor = Color3.fromRGB(10, 10, 30)
					Lighting.FogEnd = 5000
					Lighting.Brightness = 2
					for _, s in ipairs(stars) do if s and s.Parent then s:Destroy() end end
					stars = {}
					for _, p in ipairs(shootingStarsFolder:GetChildren()) do p:Destroy() end
					for _ = 1, STAR_COUNT do createStar() end
					spaceSound:Play()
				elseif not shouldBeActive and active then
					active = false
					for _, s in ipairs(stars) do if s and s.Parent then s:Destroy() end end
					stars = {}
					for _, p in ipairs(shootingStarsFolder:GetChildren()) do p:Destroy() end
					spaceSound:Stop()
					Lighting.FogColor = Color3.fromRGB(192, 192, 192)
					Lighting.FogEnd = 100000
					Lighting.Brightness = 2
				end
			end
	
			task.spawn(function()
				while BHAlive do
					if active then
						for _ = 1, SHOOTING_STAR_MAX do
							createShootingStar()
							task.wait(shootingStarCooldown)
						end
					else task.wait(1) end
				end
			end)
			task.spawn(function() while BHAlive do updateSky(); task.wait(1) end end)
	
			local rainFolder = Instance.new("Folder", Workspace)
			rainFolder.Name = "FakeRain"
			local isRaining = false
	
			local birds = Instance.new("Sound", SoundService)
			birds.SoundId = "rbxassetid://9111139882"
			birds.Volume = 0.2
			birds.Looped = true
			birds:Play()
	
			local rainSound = Instance.new("Sound", SoundService)
			rainSound.SoundId = "rbxassetid://9118823106"
			rainSound.Volume = 0.3
			rainSound.Looped = true
			rainSound:Play()
	
			local thunder = Instance.new("Sound", SoundService)
			thunder.SoundId = "rbxassetid://9120018695"
			thunder.Volume = 0.4
	
			local function updateBirdSound() birds.Volume = isRaining and 0 or 0.2 end
	
			local function spawnRain()
				isRaining = true
				updateBirdSound()
				for _ = 1, 120 do
					local drop = Instance.new("Part")
					drop.Size = Vector3.new(0.1, 2, 0.1)
					drop.Anchored = true
					drop.CanCollide = false
					drop.Material = Enum.Material.Glass
					drop.Transparency = 0.5
					drop.Color = Color3.fromRGB(160, 160, 255)
					drop.Position = Vector3.new(math.random(-150, 150), 100, math.random(-150, 150))
					drop.Parent = rainFolder
					TweenService:Create(drop, TweenInfo.new(1), { Position = drop.Position - Vector3.new(0, 60, 0) }):Play()
					Debris:AddItem(drop, 1.5)
				end
				task.wait(1.5)
				isRaining = false
				updateBirdSound()
			end
	
			local function lightningStrike()
				local flash = Instance.new("Part")
				flash.Size = Vector3.new(1, 1000, 1)
				flash.Anchored = true
				flash.CanCollide = false
				flash.Transparency = 0.4
				flash.Material = Enum.Material.Neon
				flash.Color = Color3.new(1, 1, 1)
				flash.Position = Vector3.new(math.random(-100, 100), 500, math.random(-100, 100))
				flash.Parent = Workspace
				Lighting.Brightness = Lighting.Brightness + 1.5
				thunder:Play()
				task.wait(0.1)
				Lighting.Brightness = Lighting.Brightness - 1.5
				flash:Destroy()
			end
	
			for _, part in pairs(Workspace:GetDescendants()) do
				if part:IsA("BasePart") and part.Material == Enum.Material.SmoothPlastic then
					part.Reflectance = 0.25
				end
			end
	
			task.spawn(function()
				while BHAlive do
					spawnRain()
					if math.random() < 0.2 then lightningStrike() end
					task.wait(1)
				end
			end)
	
			Lighting.Brightness = 2
			Lighting.GlobalShadows = true
			Lighting.OutdoorAmbient = Color3.fromRGB(70, 70, 70)
			Lighting.FogColor = Color3.fromRGB(120, 130, 140)
			Lighting.FogStart = 80
			Lighting.FogEnd = 600
			Lighting.EnvironmentSpecularScale = 1
			Lighting.EnvironmentDiffuseScale = 0.5
	
			local sky = Instance.new("Sky")
			sky.SkyboxBk = "rbxassetid://159454299"
			sky.SkyboxDn = "rbxassetid://159454296"
			sky.SkyboxFt = "rbxassetid://159454293"
			sky.SkyboxLf = "rbxassetid://159454286"
			sky.SkyboxRt = "rbxassetid://159454300"
			sky.SkyboxUp = "rbxassetid://159454304"
			sky.Parent = Lighting
	
			local color = Instance.new("ColorCorrectionEffect", Lighting)
			color.Brightness = 0.03
			color.Contrast = 0.15
			color.Saturation = 0.05
			color.TintColor = Color3.fromRGB(255, 240, 220)
	
			local bloom = Instance.new("BloomEffect", Lighting)
			bloom.Intensity = 0.8
			bloom.Size = 56
			bloom.Threshold = 0.9
	
			local sunRays = Instance.new("SunRaysEffect", Lighting)
			sunRays.Intensity = 0.05
			sunRays.Spread = 0.8
	
			local blur = Instance.new("BlurEffect", Lighting)
			blur.Size = 0
		end

		local TOOLS_LIST = {
			{ "Glider",            "Glider" },
			{ "Cannon",            "Cannon" },
			{ "Golden Basketball", "GoldenBasketball" },
			{ "Water Balloon",     "Water Balloon", "Function" },
			{ "Egg Launcher",      "EggLauncher" },
			{ "Green Crystal",     "UraniumRod" },
			{ "Chainsaw",          "Chainsaw" },
			{ "Ski",               "Skis" },
			{ "Money Gun",         "MoneyGun" },
			{ "Snowboard",         "Snowboard" },
		}

		local TELEPORTS = {
			{ "Hotel",                 CFrame.new(192, 4, 272) },
			{ "Urban Center",          CFrame.new(136, 4, 117) },
			{ "Criminal Area",         CFrame.new(-119, -28, 235) },
			{ "Abandoned House",       CFrame.new(986, 4, 63) },
			{ "Agency Portal",         CFrame.new(672, 4, -296) },
			{ "Hideout",               CFrame.new(505, -75, 143) },
			{ "School",                CFrame.new(-312, 4, 211) },
			{ "Burger Barn",           CFrame.new(161, 8, 52) },
			{ "Starting Point",        CFrame.new(-26, 4, -23) },
			{ "Main Arch",             CFrame.new(-589, 141, -59) },
			{ "Hospital",              CFrame.new(-309, 4, 71) },
			{ "Agency Base",           CFrame.new(179, 4, -464) },
			{ "Hidden Workshop Place", CFrame.new(0, 4, -495) },
			{ "Secret Place",          CFrame.new(-343, 4, -613) },
			{ "Isolated Island",       CFrame.new(-1925, 23, 127) },
			{ "Hotel Square",          CFrame.new(182, 4, 150) },
			{ "Climb Mountain",        CFrame.new(-670, 251, 765) },
			{ "Main Bank",             CFrame.new(2.28, 4.65, 254.58) },
			{ "Clothing Store",        CFrame.new(-46.15, 4.65, 253.20) },
			{ "Veterinary",            CFrame.new(-88.48, 22.05, 262.34) },
			{ "Dental Clinic",         CFrame.new(-53.58, 22.15, 265.61) },
			{ "Coffee",                CFrame.new(-97.12, 4.65, 254.99) },
		}

		local EFFECTS = {
			{ name = "Yellow Hearts",       id = "18635672195", code = "001HeartsYellow" },
			{ name = "Green Hearts",        id = "18635727693", code = "002HeartsGreen" },
			{ name = "Blue Hearts",         id = "18635732186", code = "003HeartsBlue" },
			{ name = "Purple Hearts",       id = "18635723426", code = "004HeartsPurple" },
			{ name = "Pink Hearts",         id = "18635726250", code = "005HeartsPink" },
			{ name = "Red Hearts",          id = "18635729673", code = "006HeartsRed" },
			{ name = "Orange Dots",         id = "18637252424", code = "010DotsOrange" },
			{ name = "Yellow Dots",         id = "18637263004", code = "011DotsYellow" },
			{ name = "Green Dots",          id = "18637265264", code = "013DotsGreen" },
			{ name = "Blue Dots",           id = "18637256859", code = "014DotsBlue" },
			{ name = "Purple Dots",         id = "18637261058", code = "015DotsPurple" },
			{ name = "Pink Dots",           id = "18637259328", code = "016DotsPink" },
			{ name = "Red Dots",            id = "18637267290", code = "017DotsRed" },
			{ name = "White Twinkle",       id = "18637115654", code = "020TwinkleWhite" },
			{ name = "Yellow Twinkle",      id = "18637118923", code = "021TwinkleYellow" },
			{ name = "Green Twinkle",       id = "18637151114", code = "022TwinkleGreen" },
			{ name = "Purple Twinkle",      id = "18637153880", code = "023TwinklePurple" },
			{ name = "Pink Twinkle",        id = "18637157071", code = "024TwinklePink" },
			{ name = "Red Twinkle",         id = "18637155247", code = "025TwinkleRed" },
			{ name = "White Fire",          id = "18637074370", code = "030FireWhite" },
			{ name = "Orange Fire",         id = "18637025451", code = "031FireOrange" },
			{ name = "Green Fire",          id = "18637078598", code = "032FireGreen" },
			{ name = "Blue Fire",           id = "18637076370", code = "033FireBlue" },
			{ name = "Purple Fire",         id = "18637070174", code = "034FirePurple" },
			{ name = "Black Fire",          id = "18637072603", code = "035FireBlack" },
			{ name = "Small Yellow Hearts", id = "18637339451", code = "040SmallHeartsYellow" },
			{ name = "Small Green Hearts",  id = "18637337576", code = "041SmallHeartsGreen" },
			{ name = "Small Blue Hearts",   id = "18637345162", code = "042SmallHeartsBlue" },
			{ name = "Small Purple Hearts", id = "18637335865", code = "043SmallHeartsPurple" },
			{ name = "Small Pink Hearts",   id = "18637343416", code = "044SmallHeartsPink" },
			{ name = "Small Red Hearts",    id = "18637341847", code = "045SmallHeartsRed" },
			{ name = "White Sparks",        id = "18637383085", code = "050SparksWhite" },
			{ name = "Green Sparks",        id = "18637385236", code = "051SparksGreen" },
			{ name = "Blue Sparks",         id = "18637386856", code = "052SparksBlue" },
			{ name = "Purple Sparks",       id = "18637442447", code = "053SparksPurple" },
			{ name = "Pink Sparks",         id = "18637445897", code = "054SparksPink" },
			{ name = "Red Sparks",          id = "18637447550", code = "055SparksRed" },
			{ name = "Green Bubbles",       id = "18637493072", code = "061BubbleGreen" },
			{ name = "Blue Bubbles",        id = "18637499282", code = "062BubbleBlue" },
			{ name = "Purple Bubbles",      id = "18637497343", code = "063BubblePurple" },
			{ name = "Red Bubbles",         id = "18637500927", code = "064BubbleRed" },
			{ name = "White Music",         id = "18637675173", code = "070MusicWhite" },
			{ name = "Green Music",         id = "18637677789", code = "071MusicGreen" },
			{ name = "Blue Music",          id = "18637680960", code = "072MusicBlue" },
			{ name = "Purple Music",        id = "18637679384", code = "073MusicPurple" },
			{ name = "Red Music",           id = "18637672698", code = "074MusicRed" },
			{ name = "White Smoke",         id = "18637791748", code = "080SmokeWhite" },
			{ name = "Yellow Smoke",        id = "18637800482", code = "081SmokeYellow" },
			{ name = "Orange Smoke",        id = "18637793920", code = "082SmokeOrange" },
			{ name = "Green Smoke",         id = "18637789299", code = "083SmokeGreen" },
			{ name = "Blue Smoke",          id = "18637803021", code = "084SmokeBlue" },
			{ name = "Purple Smoke",        id = "18637813360", code = "085SmokePurple" },
			{ name = "Red Smoke",           id = "18637796598", code = "086SmokeRed" },
			{ name = "Black Smoke",         id = "18637798529", code = "087SmokeBlack" },
			{ name = "White Star",          id = "18637942956", code = "090StarWhite" },
			{ name = "Orange Star",         id = "18637946172", code = "091StarOrange" },
			{ name = "Green Star",          id = "18637934500", code = "092StarGreen" },
			{ name = "Blue Star",           id = "18637940338", code = "093StarBlue" },
			{ name = "Purple Star",         id = "18637944796", code = "094StarPurple" },
			{ name = "Pink Star",           id = "18637947820", code = "095StarPink" },
			{ name = "Red Star",            id = "18637949457", code = "096StarRed" },
		}

		local MUSIC = {
			Forro = {
				{ name = "forro mt bom",           id = "106412079335663" },
				{ name = "memories",               id = "111551362636063" },
				{ name = "Passinho do barão",      id = "127786586963377" },
				{ name = "Bloquinho Macumbeira",   id = "138345050819224" },
				{ name = "eu já tava bem",         id = "93590122047380" },
				{ name = "PISEIRO ESTOURADO",      id = "133190351316780" },
				{ name = "forro ja cansou",        id = "74812784884330" },
				{ name = "GRELO E O FE",           id = "72200166265935" },
				{ name = "lembro ate hoje",        id = "71531533552899" },
				{ name = "escolha certa",          id = "107088620814881" },
				{ name = "forro da rezenha",       id = "120973520531216" },
				{ name = "forro dudu",             id = "74404168179733" },
				{ name = "forro sao joao",         id = "106364874935196" },
				{ name = "forro engraçado paia",   id = "76524290482399" },
				{ name = "100% forro vaquejada",   id = "92295159623916" },
				{ name = "PASTOR MIRIM E A LÍNGUA DOS ANJOS", id = "71153532555470" },
				{ name = "PARA NÃO ESQUECER QUEM SOMOS", id = "88937498361674" },
				{ name = "Uno zero",               id = "112959083808887" },
				{ name = "Iate do neymar",         id = "135738534706063" },
				{ name = "Batidao na aldeia",      id = "79953696595578" },
			},
			Random = {
				{ name = "desca dai seu corno",    id = "119738878921996" },
				{ name = "GTA ESTOURADO",          id = "109337680029292" },
				{ name = "ANXIETY (Amapiano Re-fix)", id = "101483901475189" },
				{ name = "My body, my rules",      id = "127587901595282" },
				{ name = "Megalovania but its only the melodies", id = "104500091160463" },
				{ name = "androphono strikes back", id = "78312089943968" },
				{ name = "Bamm Bamm",              id = "128730685516895" },
				{ name = "longe de mais",          id = "124478512057763" },
				{ name = "Garoto de Copacabana",   id = "135648634110254" },
				{ name = "CELL!",                  id = "117634275895085" },
				{ name = "Boa vibe em Ubatuba",    id = "139059061493558" },
				{ name = "SLIP AWAY",              id = "126152928520174" },
				{ name = "Alone in Motion",        id = "122379348696948" },
				{ name = "Fade Away",              id = "81002139735874" },
				{ name = "Wounds & Wishes",        id = "109347979566607" },
				{ name = "Ascensão do Monarca",    id = "101864243033211" },
				{ name = "carro do ovo",           id = "3148329638" },
				{ name = "english bus",            id = "123268013026823" },
				{ name = "MIKU MIKU HATSUNE",      id = "112783541496955" },
				{ name = "Escalando a Seleção Brasileira para a Copa", id = "116546457407236" },
				{ name = "por supuesto deitei no seu sorriso", id = "8057071414" },
				{ name = "baile do cinga do 12",   id = "6514652603" },
				{ name = "let the word burn",      id = "72945904762370" },
			},
			Funk = {
				{ name = "Meu Hd Chei De Cp",      id = "118351471702293" },
				{ name = "157",                    id = "122488203955460" },
				{ name = "157 cafajeste",          id = "100162235063839" },
				{ name = "Terranova",              id = "82746224492420" },
				{ name = "Virtual Love",           id = "95504533309589" },
				{ name = "Insonia - Hungria",      id = "113039342592508" },
				{ name = "Spit In My Face",        id = "106869028772242" },
				{ name = "Fall Into The Sky",      id = "139748606209287" },
				{ name = "Nuts - Lil Peep",        id = "140637230317256" },
				{ name = "WingRiddenAngel - XXXtentacion", id = "78309234849039" },
				{ name = "I Don't wanna do this anymore", id = "119554282991865" },
				{ name = "MOONLIGHT - xxxtentacion", id = "99806916812608" },
				{ name = "Mega dos beats",         id = "112164486056611" },
				{ name = "eu tô apaixonado",       id = "89460438416730" },
				{ name = "quem não bafora nao transa", id = "125154299082694" },
				{ name = "sla",                    id = "134763052215450" },
				{ name = "tls",                    id = "126036553384258" },
				{ name = "hoje eu acordei",        id = "127870629973068" },
				{ name = "aquela sister",          id = "97708834121472" },
				{ name = "set mc mn funk",         id = "78631447496051" },
				{ name = "tô com o piru desgovernado", id = "115837046053738" },
				{ name = "eu tô doida pra te dar", id = "11505819302675" },
				{ name = "eu não sou gay",         id = "82816587043443" },
				{ name = "i like trains",          id = "94410505324605" },
				{ name = "quem gosta de bucetão",  id = "84434631780133" },
				{ name = "vai mamar o bonde",      id = "137888824649807" },
				{ name = "sla",                    id = "92524227941055" },
				{ name = "vem me fudendo",         id = "136574160308808" },
				{ name = "matar os policia e nossa meta", id = "72559750723073" },
				{ name = "AURA!",                  id = "112984167725214" },
				{ name = "Carnavel - mc mamãe",    id = "96934467275534" },
				{ name = "o sossego acabou",       id = "125354466627612" },
				{ name = "Uniao Flasco",           id = "81628621752701" },
				{ name = "ANALONG FUNK",           id = "112214814544629" },
				{ name = "LALALALA",               id = "107314654399868" },
				{ name = "BALINHA",                id = "112406825739796" },
				{ name = "Amor Hospitalar",        id = "96259351729049" },
				{ name = "Assobio Turbulento",     id = "88975584625558" },
				{ name = "Tentar",                 id = "131267110896054" },
				{ name = "FUNK NARUTO",            id = "89473100926016" },
				{ name = "eu gosto de tu fy",      id = "73937969824874" },
				{ name = "MACET 2 FUNK",           id = "97063553131882" },
				{ name = "Não Trate a Natalia mal", id = "76860168288557" },
				{ name = "ou ou ou",               id = "126196231406971" },
				{ name = "meca",                   id = "108226178439659" },
				{ name = "antares",                id = "122938948937941" },
				{ name = "Piranha Piranha",        id = "123238370098753" },
				{ name = "Batida do Tal Do Tbt",   id = "91007045451630" },
				{ name = "comeno uma prkinha",     id = "94214367115154" },
				{ name = "soca na danada",         id = "100337717591420" },
				{ name = "desce talarica",         id = "110363768678499" },
				{ name = "RITMADA DE VILAO",       id = "121405804171398" },
				{ name = "Paredao morcegao",       id = "138120757806690" },
				{ name = "Jogo",                   id = "73198805524530" },
				{ name = "BEM VINDO AO HELIPA",    id = "94672348312515" },
				{ name = "de sainha bem curtinha", id = "140655042547224" },
				{ name = "Ajoelha",                id = "127052251825619" },
				{ name = "Eu não nasci pra trabalhar", id = "95197852052116" },
				{ name = "BITCH!",                 id = "103288558732219" },
				{ name = "arabe funk",             id = "93451391025129" },
				{ name = "PUXANDO CBL",            id = "78631447496051" },
				{ name = "REBOLA",                 id = "121046655523341" },
				{ name = "JOGA NO PAI",            id = "128011871344522" },
				{ name = "RADINHO",                id = "139693447546059" },
				{ name = "ESTOURADAO",             id = "86839065790068" },
				{ name = "TIPO NINO",              id = "140336018782383" },
				{ name = "NINO PT2",               id = "97708834121472" },
				{ name = "EXCITADINHA?",           id = "110176270788146" },
				{ name = "BERIMBAU",               id = "77712236704085" },
				{ name = "NAT FUNK",               id = "107416893652681" },
				{ name = "MTG EXPLODE",            id = "81384105684889" },
				{ name = "envolvidão",             id = "127775034804421" },
				{ name = "RAIL GRIND ESTOURADOOO", id = "135958179501280" },
				{ name = "CLYXAL X NYT",           id = "100258273816054" },
				{ name = "SENTA E RBL",            id = "107513285979080" },
				{ name = "chairy",                 id = "130071638363509" },
				{ name = "Seu Pedreiro",           id = "116272171755349" },
				{ name = "fuga na viatura",        id = "131891110268352" },
				{ name = "funkphonk fumando verde", id = "112143944982807" },
				{ name = "que que sharke",         id = "129546408528391" },
				{ name = "pre treino",             id = "136869502216760" },
				{ name = "CVRL",                   id = "124244582950595" },
				{ name = "batida Brega Violino",   id = "99399643204701" },
				{ name = "Dança do Canguru",       id = "86876136192157" },
				{ name = "MONTAGEM ARABIANA",      id = "78076624091098" },
				{ name = "Manda o papo",           id = "132642647937688" },
				{ name = "Viver bem",              id = "82805460494325" },
				{ name = "Faixa estronda",         id = "121187736532042" },
				{ name = "Ritmo Pixelado",         id = "93928823862203" },
				{ name = "Viagem Sonora",          id = "79349174602261" },
				{ name = "Melodia Virtual",        id = "139147474886402" },
				{ name = "Melodia Serena",         id = "97011217688307" },
				{ name = "SENTA",                  id = "124085422276732" },
				{ name = "crazy-lol",              id = "106958630419629" },
				{ name = "V7",                     id = "80348640826643" },
				{ name = "UIUAH",                  id = "82894376737849" },
				{ name = "meta ritmo",             id = "110091098283354" },
				{ name = "CAPPUCCINO ASSASSINO (SPEDUP)", id = "132733033157915" },
				{ name = "haha",                   id = "122114766584918" },
				{ name = "Olha a Foto, Faz a Pose", id = "6696589252" },
			},
			Phonk = {
				{ name = "wyles",                  id = "85385155970460" },
				{ name = "Vai Que E No Vapor!",    id = "94845998956451" },
				{ name = "phonk kawai",            id = "91502410121438" },
				{ name = "querendo da a bucet@",   id = "72720721570850" },
				{ name = "vem no pocpoc",          id = "102333419023382" },
				{ name = "tatiu wim",              id = "122871512353520" },
				{ name = "novinha sapeca",         id = "111668097052966" },
				{ name = "novinha representa",     id = "93786060174790" },
				{ name = "phonk1",                 id = "77501611905348" },
				{ name = "phonk2",                 id = "126887144190812" },
				{ name = "phonk sarra",            id = "132436320685732" },
				{ name = "phonk3",                 id = "90323407842935" },
				{ name = "novinha dançapanpa",     id = "132245626038510" },
				{ name = "phonk sexoagreçivo",     id = "111995323199676" },
				{ name = "phonk4",                 id = "115016589376700" },
				{ name = "phonk5",                 id = "118740708757685" },
				{ name = "phonk6",                 id = "139435437308948" },
				{ name = "phonk chapaquente",      id = "109189438638906" },
				{ name = "phonk rajada",           id = "105126065014034" },
				{ name = "rede globo",             id = "138487820505005" },
				{ name = "phonk indiano",          id = "87968531262747" },
				{ name = "vapo do vapo",           id = "106317184644394" },
				{ name = "tutatatutata",           id = "112068892721408" },
				{ name = "phonk slower",           id = "122852029094656" },
				{ name = "phonk9",                 id = "91760524161503" },
				{ name = "phonk10",                id = "73140398421340" },
				{ name = "phonk11",                id = "137962454483542" },
				{ name = "phonk12",                id = "84733736048142" },
				{ name = "phonk13",                id = "106322173003761" },
				{ name = "phonk14",                id = "94604796823780" },
				{ name = "phonk15",                id = "118063577904953" },
				{ name = "phonk16",                id = "115567432786512" },
				{ name = "phonk toq",              id = "71304501822029" },
				{ name = "phonk hey",              id = "132218979961283" },
				{ name = "phonk17",                id = "102708912256857" },
				{ name = "phonk18",                id = "140642559093189" },
				{ name = "phonk neve",             id = "13530439660" },
				{ name = "phonk19",                id = "87863924786534" },
				{ name = "phonk20",                id = "133135085604736" },
				{ name = "phonk lento",            id = "97258811783169" },
				{ name = "phonk21",                id = "92308400487695" },
				{ name = "tipo wym",               id = "88064647826500" },
				{ name = "estouradassa1",          id = "92175624643620" },
				{ name = "estouradassa2",          id = "108099943758978" },
				{ name = "trem",                   id = "114608169341947" },
				{ name = "eoropa",                 id = "111346133543699" },
				{ name = "atimosphekika",          id = "77857496821844" },
				{ name = "phonk ALL THE TIME",     id = "123809083385992" },
				{ name = "Automotivo Blondie",     id = "74564219749776" },
				{ name = "MTG TU VAI SENTAR",      id = "115317874112657" },
				{ name = "Catuquanvan",            id = "88038595663211" },
				{ name = "F-D-1 (slowed)",         id = "124958445624871" },
				{ name = "Sucessagem",             id = "88551699463723" },
				{ name = "ILOVE phonksla",         id = "82148953715595" },
				{ name = "SPEED SLIDE",            id = "118959437310311" },
				{ name = "TOMA FUNK PHONK",        id = "126291069838831" },
				{ name = "PASSO BEM SOLTO X NEW JAZZ", id = "122706595087279" },
				{ name = "MONTAGEM BIONICA DIAMANTE", id = "122338822665007" },
				{ name = "BALA SELVAGEM!",         id = "96180057167470" },
				{ name = "COMO TU",                id = "86928685812280" },
				{ name = "MONTAGEM SOLAR TROPICANO (SPEED UP)", id = "116461681407294" },
				{ name = "MONTAGEM SOLAR TROPICANO (SLOWED)", id = "109308273341422" },
				{ name = "YO DE TI",               id = "125181345407169" },
				{ name = "Beauty (Phonk) Super sped up", id = "71123357599630" },
				{ name = "BRAZIL DO FUNK",         id = "133498554139200" },
				{ name = "FUNK DO RAVE 1.0",       id = "137135395010424" },
				{ name = "Portao Funk",            id = "70900514961735" },
				{ name = "FUTABA",                 id = "91834632690710" },
				{ name = "Melódica Explosão De Melodia", id = "98371771055411" },
				{ name = "HIPNOTIZA",              id = "117668905142866" },
				{ name = "CRISTAL NOTURNO",        id = "103695219371872" },
				{ name = "SKY HIGH",               id = "123517126955383" },
				{ name = "GOTH FUNK",              id = "97662362226511" },
				{ name = "SUBURBANA",              id = "139825057894568" },
				{ name = "STORYMODECOOL",          id = "87115976125426" },
				{ name = "KOBALT",                 id = "79381341943021" },
				{ name = "andante bacterial",      id = "105882833374061" },
				{ name = "ANGEL Speed Up",         id = "139593870988593" },
				{ name = "MALDITA",                id = "133814632960968" },
				{ name = "HIPNOTIZA v2",           id = "132015050363205" },
				{ name = "MIDZUKI speed up",       id = "129151948619922" },
				{ name = "CRISTAL",                id = "103445348511856" },
				{ name = "MONTAGEM DANCE RAT",     id = "112903678064836" },
				{ name = "505",                    id = "123731848829725" },
				{ name = "melodia de verão",       id = "118507373399694" },
			},
		}

		State.SelectedEffect = EFFECTS[1]

		local function giveTool(title, toolName, remoteType)
			if remoteType == "Function" then
				invokeRE("1Too1l", "PickingTools", toolName)
			else
				fireRE("1Playe1rTrigge1rEven1t", "AcceptedToolToServer", toolName, LP)
			end
			notify("Equipped: " .. title)
		end

		-- ---------- anti tools loop ----------
		local function startAntiToolsLoop(onlySingle)
			task.spawn(function()
				while BHAlive and ((onlySingle and State.AntiToolsSingle) or (not onlySingle and State.AntiToolsAll)) do
					local targets = onlySingle and {resolveTarget(State.Target)} or Players:GetPlayers()
					for _, t in ipairs(targets) do
						if t and t ~= LP and t.Character then
							local tool = t.Character:FindFirstChildOfClass("Tool")
							if tool then
								pcall(function()
									ReplicatedStorage.RE:FindFirstChild("1Playe1rTrigge1rEven1t"):FireServer("AcceptedToolToServer", tool.Name, t)
									ReplicatedStorage.RE:FindFirstChild("1Clea1rTool1s"):FireServer("ClearAllTools")
								end)
							end
						end
					end
					task.wait(0.01)
				end
			end)
		end

		-- ---------- vehicle helpers ----------
		local function vehiclesFolder() return Workspace:FindFirstChild("Vehicles") end
		-- sits in an empty car, then moves the whole car to `dest` (void if nil); returns true on success
		local function moveCar(car, dest, hrp, hum, originalPos)
			local seat = car:FindFirstChildWhichIsA("VehicleSeat", true)
			if not seat or seat.Occupant then return false end
			hrp.CFrame = seat.CFrame + Vector3.new(0, 5, 0)
			task.wait(0.1)
			seat:Sit(hum)
			task.wait(0.5)
			if hum.SeatPart ~= seat then return false end
			local body = car:FindFirstChild("Body", true) or car:FindFirstChild("Chassis", true)
			if body and body:IsA("BasePart") then car.PrimaryPart = car.PrimaryPart or body end
			if car.PrimaryPart then car:SetPrimaryPartCFrame(dest) end
			task.wait(0.1)
			hum.Sit = false
			task.wait(0.1)
			hrp.CFrame = CFrame.new(originalPos)
			return true
		end
		local function applyToAllCars(valueType, value)
			local n = 0
			local folder = vehiclesFolder()
			if folder then
				for _, v in pairs(folder:GetChildren()) do
					local seat = v:FindFirstChild("Seats") and v.Seats:FindFirstChild("VehicleSeat")
					if seat then
						local target = seat:FindFirstChild(valueType)
						if target and target.Value ~= nil then
							target.Value = value
							n = n + 1
						else
							pcall(function() seat[valueType] = value n = n + 1 end)
						end
					end
				end
			end
			notify(n .. " cars modified.")
		end

		-- ============================ INFO ============================
		UI.Info(pInfo, "These features only work inside Brookhaven RP. Remotes that don't exist in other games just fail silently.")
		UI.Button(pInfo, "Show Script Usage Time", function()
			local elapsed = math.floor(tick() - startTick)
			notify(string.format("Script Usage Time: %02d:%02d:%02d", math.floor(elapsed / 3600), math.floor((elapsed % 3600) / 60), elapsed % 60))
		end)
		UI.Button(pInfo, "Show Server Time", function()
			local secs = math.floor(Workspace.DistributedGameTime)
			notify(string.format("Time on Server: %02d:%02d:%02d", math.floor(secs / 3600), math.floor((secs % 3600) / 60), secs % 60))
		end)
		UI.Button(pInfo, "Rejoin Server", function()
			pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP) end)
			notify("Rejoining...")
		end)

		-- ============================ SHADERS ============================
		UI.Info(pShade, "Type 1 (Client-Sided). Changes lighting, sky, rain, stars and ambience on your screen only. Unload FORGE removes what it added.")
		UI.Button(pShade, "Enable Shaders (Irreversible)", function()
			if State.ShadersOn then notify("Shaders already enabled.") return end
			State.ShadersOn = true
			notify("Enabling shaders...")
			local good, e = pcall(enableShaders)
			if good then notify("Shaders enabled!") else State.ShadersOn = false notify("Shaders failed: " .. tostring(e)) end
		end)

		-- ============================ EFFECTS / FIRES / SMOKES ============================
		UI.Header(pFx, "Gamepass - Avatar Effects")
		do
			local items = {}
			for _, e in ipairs(EFFECTS) do
				items[#items + 1] = {e.name, function()
					State.SelectedEffect = e
					notify("Selected effect: " .. e.name)
				end}
			end
			Grid(pFx, 4, items, true)
		end
		UI.Button(pFx, "Equip Selected Effect", function()
			if not State.SelectedEffect then notify("Select an effect first.") return end
			pcall(function() ReplicatedStorage.Remotes.ApplyEmmiter:InvokeServer(State.SelectedEffect.id, State.SelectedEffect.code) end)
			notify("Equipped: " .. State.SelectedEffect.name)
		end)

		UI.Header(pFx, "Fires")
		Grid(pFx, 4, {
			{"Red",    function() State.SelectedFire = "Red"    notify("Fire: Red") end},
			{"Purple", function() State.SelectedFire = "Purple" notify("Fire: Purple") end},
			{"Blue",   function() State.SelectedFire = "Blue"   notify("Fire: Blue") end},
			{"Green",  function() State.SelectedFire = "Green"  notify("Fire: Green") end},
		}, true)
		UI.Toggle(pFx, "Active Fire", false, function(value)
			State.FireEnabled = value
			local FIRE_TYPES = {
				Red    = {id = "18637500927", emitter = "064BubbleRed"},
				Purple = {id = "18637497343", emitter = "063BubblePurple"},
				Blue   = {id = "18637499282", emitter = "062BubbleBlue"},
				Green  = {id = "18637493072", emitter = "061BubbleGreen"},
			}
			if value then
				local data = FIRE_TYPES[State.SelectedFire]
				if data then
					pcall(function() ReplicatedStorage.Remotes.ApplyEmmiter:InvokeServer(data.id, data.emitter) end)
					task.wait(0.5)
					if State.FireLoop then pcall(task.cancel, State.FireLoop) end
					State.FireLoop = task.spawn(function()
						while BHAlive and State.FireEnabled do
							pcall(function()
								ReplicatedStorage.Remotes.SaveOutfit:InvokeServer(25, "Outfit 25")
								ReplicatedStorage.Remotes.LoadOutfit:InvokeServer(25)
							end)
							task.wait(0.1)
						end
					end)
				end
			else
				if State.FireLoop then pcall(task.cancel, State.FireLoop) State.FireLoop = nil end
			end
		end)

		UI.Header(pFx, "Fires and Smokes")
		Grid(pFx, 3, {
			{"White",  function() State.SelectedFireColor = "White"  notify("Fire color: White") end},
			{"Orange", function() State.SelectedFireColor = "Orange" notify("Fire color: Orange") end},
			{"Green",  function() State.SelectedFireColor = "Green"  notify("Fire color: Green") end},
			{"Blue",   function() State.SelectedFireColor = "Blue"   notify("Fire color: Blue") end},
			{"Purple", function() State.SelectedFireColor = "Purple" notify("Fire color: Purple") end},
			{"Black",  function() State.SelectedFireColor = "Black"  notify("Fire color: Black") end},
		}, true)
		UI.Button(pFx, "Equip Fire Color", function()
			local FIRE_COLORS = {
				White  = {id = "18637074370", code = "030FireWhite"},
				Orange = {id = "18637025451", code = "031FireOrange"},
				Green  = {id = "18637078598", code = "032FireGreen"},
				Blue   = {id = "18637076370", code = "033FireBlue"},
				Purple = {id = "18637070174", code = "034FirePurple"},
				Black  = {id = "18637072603", code = "035FireBlack"},
			}
			local c = FIRE_COLORS[State.SelectedFireColor or "White"]
			if c then
				pcall(function() ReplicatedStorage.Remotes.ApplyEmmiter:InvokeServer(c.id, c.code) end)
				notify("Equipped: " .. State.SelectedFireColor .. " Fire")
			end
		end)
		Grid(pFx, 4, {
			{"White",  function() State.SelectedSmokeColor = "White"  notify("Smoke color: White") end},
			{"Yellow", function() State.SelectedSmokeColor = "Yellow" notify("Smoke color: Yellow") end},
			{"Orange", function() State.SelectedSmokeColor = "Orange" notify("Smoke color: Orange") end},
			{"Green",  function() State.SelectedSmokeColor = "Green"  notify("Smoke color: Green") end},
			{"Blue",   function() State.SelectedSmokeColor = "Blue"   notify("Smoke color: Blue") end},
			{"Purple", function() State.SelectedSmokeColor = "Purple" notify("Smoke color: Purple") end},
			{"Red",    function() State.SelectedSmokeColor = "Red"    notify("Smoke color: Red") end},
			{"Black",  function() State.SelectedSmokeColor = "Black"  notify("Smoke color: Black") end},
		}, true)
		UI.Button(pFx, "Equip Smoke Color", function()
			local SMOKE_COLORS = {
				White  = {id = "18637791748", code = "080SmokeWhite"},
				Yellow = {id = "18637800482", code = "081SmokeYellow"},
				Orange = {id = "18637793920", code = "082SmokeOrange"},
				Green  = {id = "18637789299", code = "083SmokeGreen"},
				Blue   = {id = "18637803021", code = "084SmokeBlue"},
				Purple = {id = "18637813360", code = "085SmokePurple"},
				Red    = {id = "18637796598", code = "086SmokeRed"},
				Black  = {id = "18637798529", code = "087SmokeBlack"},
			}
			local c = SMOKE_COLORS[State.SelectedSmokeColor or "White"]
			if c then
				pcall(function() ReplicatedStorage.Remotes.ApplyEmmiter:InvokeServer(c.id, c.code) end)
				notify("Equipped: " .. State.SelectedSmokeColor .. " Smoke")
			end
		end)

		-- ============================ AVATAR ============================
		UI.Input(pAvatar, "Target player's username", "Select Target", function(text) setTarget(text) end)
		UI.Button(pAvatar, "Copy Avatar From Target", function() pcall(copyAvatar) end)
		UI.Header(pAvatar, "Required Heads")
		Grid(pAvatar, 3, {
			{"Headless Head",     function() State.SelectedSkin = "Headless Head"     notify("Selected: Headless Head") end},
			{"Korblox Blue Eye",  function() State.SelectedSkin = "Korblox Blue Eye"  notify("Selected: Korblox Blue Eye") end},
			{"Blaze Burner Head", function() State.SelectedSkin = "Blaze Burner Head" notify("Selected: Blaze Burner Head") end},
		}, true)
		UI.Button(pAvatar, "Change Skin", function()
			local SKINS = {["Headless Head"] = 134082579, ["Korblox Blue Eye"] = 16580493236, ["Blaze Burner Head"] = 3210773801}
			if not State.SelectedSkin or not SKINS[State.SelectedSkin] then notify("Select a skin first.") return end
			local id = SKINS[State.SelectedSkin]
			pcall(function() ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ChangeCharacterBody"):InvokeServer({0, 0, 0, 0, 0, id}) end)
			notify("Skin changed to " .. State.SelectedSkin)
		end)

		-- ============================ TROLL PLAYERS ============================
		UI.Input(pTroll, "Target player's username", "Select Target", function(text) setTarget(text) end)
		local function restoreCamera()
			local h = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
			if h and Workspace.CurrentCamera then Workspace.CurrentCamera.CameraSubject = h end
		end
		UI.Toggle(pTroll, "Spectate Target", false, function(value)
			if State.SpectateConn then State.SpectateConn:Disconnect() State.SpectateConn = nil end
			if value then
				State.SpectateConn = RunService.Heartbeat:Connect(function()
					local t = resolveTarget(State.Target)
					local h = t and t.Character and t.Character:FindFirstChildOfClass("Humanoid")
					if h and Workspace.CurrentCamera then Workspace.CurrentCamera.CameraSubject = h end
				end)
			else
				restoreCamera()
			end
		end)
		UI.Button(pTroll, "Teleport To Target", function()
			local t = resolveTarget(State.Target)
			if not (t and t.Character) then notify("No valid target.") return end
			local myHRP, tHRP = root(), t.Character:FindFirstChild("HumanoidRootPart")
			if myHRP and tHRP then myHRP.CFrame = tHRP.CFrame * CFrame.new(0, 0, 3) end
		end)
		UI.Toggle(pTroll, "Loop Teleport To Player", false, function(state)
			State.LoopTP = state
			if not state then return end
			task.spawn(function()
				while BHAlive and State.LoopTP and State.Target do
					local t = resolveTarget(State.Target)
					local tHRP = t and t.Character and t.Character:FindFirstChild("HumanoidRootPart")
					local myHRP = root()
					if tHRP and myHRP then myHRP.CFrame = tHRP.CFrame end
					task.wait(0.02)
				end
			end)
		end)
		UI.Header(pTroll, "Anti Tools")
		UI.Toggle(pTroll, "Anti Tools (Single Target)", false, function(state)
			State.AntiToolsSingle = state
			if state then startAntiToolsLoop(true) end
		end)
		UI.Toggle(pTroll, "Anti Tools (ALL Players)", false, function(state)
			State.AntiToolsAll = state
			if state then startAntiToolsLoop(false) end
		end)
		UI.Header(pTroll, "Sign")
		UI.Input(pTroll, "Text to display on sign", "Save Text", function(value)
			State.PlacaText = value
			notify("Sign text set to: " .. value)
		end)
		UI.Button(pTroll, "Apply Sign Text To Everyone", function()
			local txt = State.PlacaText or ""
			for _, v in ipairs(Players:GetPlayers()) do
				if v.Character and v.Character:FindFirstChild("Sign") then
					pcall(function() v.Character:FindFirstChild("Sign").ToolSound:FireServer("Sign", "SignWords", txt) end)
				end
			end
			notify("Applied sign text to all players.")
		end)

		-- ============================ PROPS ============================
		UI.Toggle(pProps, "Prop RGB", false, function(value)
			if State.PropRGBConn then State.PropRGBConn:Disconnect() State.PropRGBConn = nil end
			if not value then return end
			State.PropRGBConn = RunService.Heartbeat:Connect(function()
				local color = Color3.fromHSV((tick() * 0.5) % 1, 1, 1)
				for _, prop in ipairs(GetMyProps()) do
					if prop.Parent and prop:FindFirstChild("ChangePropColor") then
						pcall(function() prop.ChangePropColor:InvokeServer(color) end)
					end
				end
				pcall(function()
					local r = findPath(LP, {"PlayerGui", "NoResetGUIHandler", "PropColorPicker", "SetColor"})
					if r then r:FireServer(color) end
				end)
			end)
		end)
		UI.Toggle(pProps, "Orbit Prop", false, function(value)
			if State.OrbitConn then State.OrbitConn:Disconnect() State.OrbitConn = nil end
			if not value then return end
			local speed, radius, heightOffset, angle = 2, 6, -3, 0
			State.OrbitConn = RunService.Heartbeat:Connect(function(delta)
				local rt = root()
				if not rt then return end
				local props = GetMyProps()
				if #props == 0 then return end
				angle = angle + delta * speed
				local spacing = (math.pi * 2) / #props
				for i, prop in ipairs(props) do
					if prop.Parent then
						local a = angle + i * spacing
						local pos = rt.Position + Vector3.new(math.cos(a) * radius, heightOffset, math.sin(a) * radius)
						local remote = prop:FindFirstChild("SetCurrentCFrame")
						if remote then pcall(function() remote:InvokeServer(CFrame.lookAt(pos, rt.Position)) end) end
					end
				end
			end)
		end)

		-- ============================ NAME & BIO ============================
		local RGB_LIST = {
			Color3.fromRGB(255, 0, 0), Color3.fromRGB(0, 255, 0), Color3.fromRGB(0, 0, 255),
			Color3.fromRGB(255, 255, 0), Color3.fromRGB(255, 0, 255), Color3.fromRGB(0, 255, 255),
			Color3.fromRGB(255, 165, 0), Color3.fromRGB(128, 0, 128), Color3.fromRGB(255, 20, 147),
		}
		UI.Slider(pName, "RGB Speed (1-5)", 1, 5, State.RGBSpeed, function(value)
			State.RGBSpeed = tonumber(value) or 1
		end, "", 1)
		UI.Toggle(pName, "Name + Bio RGB", false, function(state)
			State.NameBioRGB = state
			if not state then return end
			task.spawn(function()
				while BHAlive and State.NameBioRGB do
					local c = getRainbowColor(State.RGBSpeed)
					fireRE("1RPNam1eColo1r", "PickingRPNameColor", c)
					fireRE("1RPNam1eColo1r", "PickingRPBioColor", c)
					task.wait(0.03)
				end
			end)
		end)
		UI.Toggle(pName, "Name RGB", false, function(value)
			State.NameRGB = value
			if not value then return end
			task.spawn(function()
				while BHAlive and State.NameRGB do
					fireRE("1RPNam1eColo1r", "PickingRPNameColor", RGB_LIST[math.random(#RGB_LIST)])
					task.wait(0.1)
				end
			end)
		end)
		UI.Toggle(pName, "Bio RGB", false, function(value)
			State.BioRGB = value
			if not value then return end
			task.spawn(function()
				while BHAlive and State.BioRGB do
					fireRE("1RPNam1eColo1r", "PickingRPBioColor", RGB_LIST[math.random(#RGB_LIST)])
					task.wait(0.1)
				end
			end)
		end)
		UI.Toggle(pName, "Bicycle RGB", false, function(value)
			State.BicycleRGB = value
			if not value then return end
			task.spawn(function()
				while BHAlive and State.BicycleRGB do
					fireRE("1Player1sCa1r", "NoMotorColor", getRainbowColor(State.RGBSpeed))
					task.wait(0.1)
				end
			end)
		end)
		UI.Toggle(pName, "Radio RGB", false, function(state)
			State.RadioRGB = state
			if not state then return end
			task.spawn(function()
				while BHAlive and State.RadioRGB and LP.Character do
					local c = getRainbowColor(State.RGBSpeed)
					pcall(function()
						local r = findPath(LP, {"PlayerGui", "ToolGui", "ToolSettings", "Settings", "PropsColor", "SetColor"})
						if r then r:FireServer(c) end
					end)
					task.wait(0.03)
				end
			end)
		end)

		-- ============================ MUSIC ============================
		UI.Input(pMusic, "Music ID and press Enter", "Play Music ID", function(value)
			if value and value ~= "" then playMusic(value) end
		end)
		UI.Button(pMusic, "Stop All Music", function()
			playMusic("")
			notify("All music stopped.")
		end)
		local function addMusicGrid(title, list)
			local items = {}
			for _, entry in ipairs(list) do
				if entry.name ~= "" and entry.id ~= "" and entry.id ~= "4354908569" then
					items[#items + 1] = {entry.name, function() playMusic(entry.id) end}
				end
			end
			UI.Header(pMusic, title)
			Grid(pMusic, 3, items, false)
		end
		addMusicGrid("Forro", MUSIC.Forro)
		addMusicGrid("Random Music & Memes", MUSIC.Random)
		addMusicGrid("Funk", MUSIC.Funk)
		addMusicGrid("Phonk", MUSIC.Phonk)

		-- ============================ HOUSE ============================
		UI.Toggle(pHouse, "House RGB", false, function(value)
			if State.HouseRGB then State.HouseRGB:Disconnect() State.HouseRGB = nil end
			if not value then return end
			State.HouseRGB = RunService.RenderStepped:Connect(function()
				fireRE("1Player1sHous1e", "ColorPickHouse", Color3.fromHSV(math.random(), 1, 1))
			end)
		end)
		UI.Toggle(pHouse, "House Text RGB", false, function(value)
			if State.HouseTextRGB then State.HouseTextRGB:Disconnect() State.HouseTextRGB = nil end
			if not value then return end
			State.HouseTextRGB = RunService.RenderStepped:Connect(function()
				fireRE("1RPHous1eEven1tColo1r", "PickingBusinessNameColor", Color3.fromHSV(math.random(), 1, 1))
			end)
		end)
		UI.Toggle(pHouse, "Apply Glitched House Text", false, function(value)
			if State.Hack3dHouseText then State.Hack3dHouseText:Disconnect() State.Hack3dHouseText = nil end
			if not value then return end
			local lastUpdate, flag = 0, false
			local texts = {"Hello!", "Home Sweet Home", "Welcome", "Boom!!!", "Hi", "Come in!"}
			State.Hack3dHouseText = RunService.RenderStepped:Connect(function()
				if tick() - lastUpdate < 0.35 then return end
				lastUpdate = tick()
				flag = not flag
				fireRE("1RPHous1eEven1t", "BusinessName", texts[math.random(1, #texts)])
				fireRE("1RPHous1eEven1tColo1r", "PickingBusinessNameColor", flag and Color3.new(0, 0, 0) or Color3.new(0, 1, 0))
			end)
		end)
		UI.Button(pHouse, "Remove Ban From All Houses", function()
			local good, fail = 0, 0
			for i = 1, 37 do
				local b = Workspace:FindFirstChild("BannedBlock" .. i, true)
				if b then
					if pcall(function() b:Destroy() end) then good = good + 1 else fail = fail + 1 end
				end
			end
			for _, h in pairs(Workspace:GetDescendants()) do
				if h.Name:match("BannedBlock") then
					if pcall(function() h:Destroy() end) then good = good + 1 else fail = fail + 1 end
				end
			end
			if good > 0 then notify("Removed bans from " .. good .. " houses!") end
			if fail > 0 then notify("Failed to remove bans from " .. fail .. " houses.") end
			if good == 0 and fail == 0 then notify("No bans found to remove.") end
		end)
		UI.Toggle(pHouse, "Disable Prop Spawn (others)", false, function(value)
			pcall(function()
				local r = waitPath(Workspace, {"001_Lots", LP.Name .. "House", "HousePickedByPlayer", "HouseModel", "Permissions:SetPropPlacementBlockedForOthers"}, 5)
				if r then r:InvokeServer(value) else notify("House permissions not found (do you own a house?)") end
			end)
		end)
		UI.Button(pHouse, "Delete All Props (house)", function()
			pcall(function()
				local r = waitPath(Workspace, {"001_Lots", LP.Name .. "House", "HousePickedByPlayer", "HouseModel", "Permissions:ClearProps"}, 5)
				if r then r:InvokeServer() notify("Props cleared.") else notify("House permissions not found (do you own a house?)") end
			end)
		end)
		UI.Toggle(pHouse, "Loop Garage Door", false, function(value)
			State.GarageLoop = value
			if not value then return end
			task.spawn(function()
				while BHAlive and State.GarageLoop do
					fireRE("1Player1sHous1e", "GarageDoor")
					task.wait(7)
				end
			end)
		end)

		-- ============================ VEHICLES ============================
		UI.Input(pCars, "Car Speed (e.g. 300)", "Set Speed", function(text)
			local n = tonumber(text)
			if n then State.CarSpeed = n notify("Speed set to " .. n) else notify("Invalid number.") end
		end)
		UI.Input(pCars, "Turbo Power (e.g. 15)", "Set Turbo", function(text)
			local n = tonumber(text)
			if n then State.CarTurbo = n notify("Turbo set to " .. n) else notify("Invalid number.") end
		end)
		UI.Button(pCars, "Apply Speed", function() applyToAllCars("MaxSpeed", State.CarSpeed) end)
		UI.Button(pCars, "Apply Turbo", function() applyToAllCars("Turbo", State.CarTurbo) end)

		local killToggle
		killToggle = UI.Toggle(pCars, "Kill All Server Cars", false, function(state)
			State.KillAllCars = state
			if not state then return end
			local char = LP.Character
			local charHRP = char and char:FindFirstChild("HumanoidRootPart")
			local humanoid = char and char:FindFirstChildOfClass("Humanoid")
			local folder = vehiclesFolder()
			if not (charHRP and humanoid) then notify("Character not found!") killToggle.Set(false, true) State.KillAllCars = false return end
			if not folder then notify("Vehicles folder not found!") killToggle.Set(false, true) State.KillAllCars = false return end
			local originalPos = charHRP.Position
			humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
			humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
			humanoid.PlatformStand = false
			for _, car in ipairs(folder:GetChildren()) do
				if not (BHAlive and State.KillAllCars) then break end
				if car.Name:match("Car$") or car:IsA("Model") then
					if moveCar(car, CFrame.new(0, -1000, 0), charHRP, humanoid, originalPos) then task.wait(0.5) end
				end
			end
			humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
			State.KillAllCars = false
			killToggle.Set(false, true)
			notify("Car cleanup finished!")
		end)

		UI.Input(pCars, "Vehicle name (e.g. PlayerNameCar)", "Select Vehicle", function(text)
			State.SelectedVehicle = text
			notify("Selected vehicle: " .. text)
		end)
		local camToggle
		camToggle = UI.Toggle(pCars, "View Selected Vehicle Camera", false, function(state)
			local cam = Workspace.CurrentCamera
			if state then
				local v = State.SelectedVehicle
				local function fail(msg) notify(msg) camToggle.Set(false, true) end
				if not v or v == "" then return fail("No vehicle selected!") end
				local folder = vehiclesFolder()
				if not folder then return fail("Vehicles folder not found!") end
				local vehicle = folder:FindFirstChild(v)
				if not vehicle then return fail("Vehicle not found!") end
				local seat = vehicle:FindFirstChildWhichIsA("VehicleSeat", true)
				if not seat then return fail("Vehicle seat not found!") end
				State.CamOrigSubject, State.CamOrigType = cam.CameraSubject, cam.CameraType
				cam.CameraSubject = seat
				cam.CameraType = Enum.CameraType.Follow
				notify("Camera following " .. v)
			elseif State.CamOrigSubject then
				cam.CameraSubject = State.CamOrigSubject
				cam.CameraType = State.CamOrigType or Enum.CameraType.Custom
				State.CamOrigSubject = nil
				notify("Camera restored.")
			end
		end)
		UI.Button(pCars, "Destroy Selected Vehicle", function()
			local v = State.SelectedVehicle
			if not v then notify("No vehicle selected!") return end
			local folder = vehiclesFolder()
			if not folder then notify("No Vehicles folder.") return end
			local vehicle = folder:FindFirstChild(v)
			if not vehicle then notify("Vehicle not found.") return end
			local seat = vehicle:FindFirstChildWhichIsA("VehicleSeat", true)
			if not seat then notify("No seat in vehicle.") return end
			if seat.Occupant then notify("Driver seat is occupied!") return end
			local hrp, hum = root(), hum()
			if not (hrp and hum) then return end
			if moveCar(vehicle, CFrame.new(0, -1000, 0), hrp, hum, hrp.Position) then notify("Vehicle " .. v .. " sent to the void.") else notify("Failed to sit in vehicle.") end
		end)
		UI.Button(pCars, "Bring Selected Vehicle", function()
			local v = State.SelectedVehicle
			if not v then notify("No vehicle selected!") return end
			local folder = vehiclesFolder()
			if not folder then notify("No Vehicles folder.") return end
			local vehicle = folder:FindFirstChild(v)
			if not vehicle then notify("Vehicle not found.") return end
			local seat = vehicle:FindFirstChildWhichIsA("VehicleSeat", true)
			if not seat then notify("No seat in vehicle.") return end
			if seat.Occupant then notify("Driver seat is occupied!") return end
			local hrp, hm = root(), hum()
			if not (hrp and hm) then return end
			local originalPos = hrp.Position
			if moveCar(vehicle, CFrame.new(originalPos + Vector3.new(5, 0, 5)), hrp, hm, originalPos) then notify("Vehicle " .. v .. " brought to you.") else notify("Failed to sit in vehicle.") end
		end)
		UI.Button(pCars, "Bring All Vehicles", function()
			local hrp, hm = root(), hum()
			if not (hrp and hm) then return end
			local originalPos = hrp.Position
			local folder = vehiclesFolder()
			if not folder then notify("No Vehicles folder.") return end
			for _, car in ipairs(folder:GetChildren()) do
				if car.Name:match("Car$") then
					if moveCar(car, CFrame.new(originalPos + Vector3.new(5, 0, 5)), hrp, hm, originalPos) then notify("Brought " .. car.Name) end
					task.wait(1)
				end
			end
		end)
		local vehRgbToggle
		vehRgbToggle = UI.Toggle(pCars, "Vehicle RGB", false, function(value)
			if State.VehicleRGB then State.VehicleRGB:Disconnect() State.VehicleRGB = nil end
			if not value then return end
			local remote = waitPath(LP, {"PlayerGui", "MainGUIHandler", "VehicleControl", "UIColorPicker", "SetColor"}, 5)
			if not remote then notify("Vehicle color remote not found (spawn a car first).") vehRgbToggle.Set(false, true) return end
			State.VehicleRGB = RunService.RenderStepped:Connect(function()
				pcall(function() remote:FireServer(Color3.fromRGB(math.random(0, 255), math.random(0, 255), math.random(0, 255))) end)
			end)
		end)

		-- ============================ ITEMS / TOOLS ============================
		do
			local items = {}
			for _, t in ipairs(TOOLS_LIST) do
				items[#items + 1] = {t[1], function() giveTool(t[1], t[2], t[3]) end}
			end
			Grid(pTools, 3, items, false)
		end

		-- ============================ TELEPORTS ============================
		do
			local items = {}
			for _, tp in ipairs(TELEPORTS) do
				items[#items + 1] = {tp[1], function()
					local hrp = root()
					if hrp then hrp.CFrame = tp[2] notify("Teleported to " .. tp[1]) end
				end}
			end
			Grid(pTP, 3, items, false)
		end

		-- ---------- cleanup on Forge.Unload() ----------
		addCleanup(function()
			BHAlive = false
			State.LoopTP, State.NameRGB, State.BioRGB, State.NameBioRGB, State.BicycleRGB, State.RadioRGB = false, false, false, false, false, false
			State.KillAllCars, State.AntiToolsSingle, State.AntiToolsAll, State.GarageLoop, State.FireEnabled = false, false, false, false, false
			if State.FireLoop then pcall(task.cancel, State.FireLoop) end
			for _, k in ipairs({"PropRGBConn", "OrbitConn", "SpectateConn", "HouseRGB", "HouseTextRGB", "Hack3dHouseText", "VehicleRGB"}) do
				if State[k] then pcall(function() State[k]:Disconnect() end) end
			end
			for c in pairs(BHConns) do pcall(function() c:Disconnect() end) end
			for _, o in ipairs(BHCreated) do pcall(function() o:Destroy() end) end
			pcall(restoreCamera)
		end)
	end)
	if not ok then warn("[FORGE] Brookhaven tab failed to load: " .. tostring(err)) end
end


-- ============================ RIVALS TAB (ported from the Axonic open source: Silent Aim + ESP) ============================
do
	local ok, err = pcall(function()
		local ReplicatedStorage = svc("ReplicatedStorage")
		local RTab = makeCatTab("Rivals")
		local function cat(id, pill, full)
			local p = RTab.add(id, pill, full)
			UI.Header(p, full)
			return p
		end
		local pAim = cat("Aim", "Silent Aim", "Silent Aim")
		local pEsp = cat("ESP", "ESP", "ESP")

		local RAlive = true
		local State = {
			SilentAim = true, AimPart = "Smart", ShowFOV = true, FOV = 180, WallCheck = true,
			StickyTarget = true, HitChance = 100, MaxHitDistance = 350, ESP = true,
		}
		local lockGrace = 0.18

		-- game modules (filled in by the loader thread below)
		local Gun, FighterController, DuelController, Utility
		local hooked = false
		local OriginalGunStartShooting
		local hookFn

		local status = UI.Info(pAim, "Loading Rivals modules...")

		-- ---------- player / team helpers ----------
		local function getHumanoid(character) return character and character:FindFirstChildOfClass("Humanoid") or nil end
		local function isAlive(player)
			local h = getHumanoid(player and player.Character)
			return h ~= nil and h.Health > 0
		end
		local function getLocalDuel()
			if not DuelController or not DuelController.GetDuel then return nil end
			local good, duel = pcall(DuelController.GetDuel, DuelController, LP)
			return good and duel or nil
		end
		local function isEnemy(player)
			if not player or player == LP then return false end
			local duel = getLocalDuel()
			if not duel or not duel.GetDueler then return false end
			local okMine, myDueler = pcall(duel.GetDueler, duel, LP)
			local okTheirs, theirDueler = pcall(duel.GetDueler, duel, player)
			if not okMine or not okTheirs or not myDueler or not theirDueler then return false end
			local myTeam, theirTeam
			if myDueler.Get then pcall(function() myTeam = myDueler:Get("TeamID") end) end
			if theirDueler.Get then pcall(function() theirTeam = theirDueler:Get("TeamID") end) end
			if myTeam ~= nil and theirTeam ~= nil then return myTeam ~= theirTeam end
			return true
		end

		-- ---------- visibility ----------
		local RayParams = RaycastParams.new()
		RayParams.FilterType = Enum.RaycastFilterType.Exclude
		RayParams.IgnoreWater = true
		local function updateRayFilter()
			RayParams.FilterDescendantsInstances = LP.Character and {LP.Character} or {}
		end
		updateRayFilter()
		conn(LP.CharacterAdded:Connect(function() task.defer(updateRayFilter) end))
		local function visibleFrom(origin, character, part)
			if not State.WallCheck then return true end
			if not (origin and character and part) then return false end
			local result = Workspace:Raycast(origin, part.Position - origin, RayParams)
			return not result or result.Instance:IsDescendantOf(character)
		end

		-- ---------- target selection ----------
		local SmartParts = {"Head", "UpperTorso", "LowerTorso", "HumanoidRootPart", "LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg"}
		local CurrentTargetPlayer, CurrentTargetPart
		local CurrentTargetLostAt = 0

		local function targetParts(character)
			if State.AimPart ~= "Smart" then
				local part = character and character:FindFirstChild(State.AimPart)
				if part and part:IsA("BasePart") then return {part} end
				return {}
			end
			local parts = {}
			for _, name in ipairs(SmartParts) do
				local part = character and character:FindFirstChild(name)
				if part and part:IsA("BasePart") then parts[#parts + 1] = part end
			end
			return parts
		end
		local function getPartMetrics(part)
			local cam = Workspace.CurrentCamera
			if not cam or not part then return nil end
			local screen, onScreen = cam:WorldToViewportPoint(part.Position)
			if not onScreen or screen.Z <= 0 then return nil end
			local vp = cam.ViewportSize
			local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
			return (Vector2.new(screen.X, screen.Y) - center).Magnitude, (part.Position - cam.CFrame.Position).Magnitude
		end
		local function bestPartForPlayer(player)
			local character = player.Character
			local cam = Workspace.CurrentCamera
			if not character or not cam then return nil end
			local origin = cam.CFrame.Position
			local bestPart, bestPartScore, bestScreen, bestWorld = nil, math.huge, nil, nil
			for _, part in ipairs(targetParts(character)) do
				local screenDistance, worldDistance = getPartMetrics(part)
				if screenDistance and worldDistance <= State.MaxHitDistance and screenDistance <= State.FOV and visibleFrom(origin, character, part) then
					local penalty = 0
					if State.AimPart == "Smart" then
						if part.Name == "Head" then penalty = 0
						elseif part.Name == "UpperTorso" then penalty = 1.5
						elseif part.Name == "LowerTorso" or part.Name == "HumanoidRootPart" then penalty = 3
						else penalty = 6 end
					end
					local score = screenDistance + penalty
					if score < bestPartScore then
						bestPartScore, bestPart, bestScreen, bestWorld = score, part, screenDistance, worldDistance
					end
				end
			end
			return bestPart, bestScreen, bestWorld
		end
		local function findBestTarget()
			local bestPlayer, bestPart, bestScore = nil, nil, math.huge
			for _, player in ipairs(Players:GetPlayers()) do
				if isEnemy(player) and isAlive(player) then
					local part, screenDistance, worldDistance = bestPartForPlayer(player)
					if part then
						local score = screenDistance + worldDistance * 0.035
						if score < bestScore then bestScore, bestPlayer, bestPart = score, player, part end
					end
				end
			end
			return bestPlayer, bestPart
		end
		local function lockedTargetStillValid()
			local player, part = CurrentTargetPlayer, CurrentTargetPart
			if not State.StickyTarget or not player or not part then return false end
			if not player.Parent or not part.Parent or not isEnemy(player) or not isAlive(player) then return false end
			local screenDistance, worldDistance = getPartMetrics(part)
			if not screenDistance then return false end
			if worldDistance > State.MaxHitDistance or screenDistance > State.FOV * 1.20 then return false end
			local cam = Workspace.CurrentCamera
			if State.WallCheck and (not cam or not visibleFrom(cam.CFrame.Position, player.Character, part)) then return false end
			return true
		end
		local function acquireTarget(forceFresh)
			local now = os.clock()
			if lockedTargetStillValid() then
				CurrentTargetLostAt = 0
				return CurrentTargetPlayer, CurrentTargetPart
			end
			if (not forceFresh) and CurrentTargetPlayer and State.StickyTarget and lockGrace > 0 then
				if CurrentTargetLostAt == 0 then
					CurrentTargetLostAt = now
					return nil, nil
				end
				if now - CurrentTargetLostAt < lockGrace then return nil, nil end
			end
			local player, part = findBestTarget()
			CurrentTargetPlayer, CurrentTargetPart, CurrentTargetLostAt = player, part, 0
			return player, part
		end

		-- ---------- FOV circle ----------
		local FOVCircle
		pcall(function()
			if hasDrawing then
				FOVCircle = Drawing.new("Circle")
				FOVCircle.Filled = false
				FOVCircle.Thickness = 1
				FOVCircle.NumSides = 80
				FOVCircle.Color = Color3.new(1, 1, 1)
				FOVCircle.Transparency = 0.85
			end
		end)

		-- ---------- ESP ----------
		local ESPFolder = new("Folder", {Name = randName()}, Workspace)
		local ESPObjects = {}
		local function removeESP(player)
			local entry = ESPObjects[player]
			if not entry then return end
			if entry.Highlight then entry.Highlight:Destroy() end
			if entry.Gui then entry.Gui:Destroy() end
			ESPObjects[player] = nil
		end
		local function enemyWeaponName(player)
			if not FighterController or not FighterController.GetFighter then return end
			local good, fighter = pcall(FighterController.GetFighter, FighterController, player)
			if good and fighter and fighter.EquippedItem then return fighter.EquippedItem.Name end
		end
		local function updateESP()
			for _, player in ipairs(Players:GetPlayers()) do
				if player ~= LP then
					local character = player.Character
					local head = character and character:FindFirstChild("Head")
					if not State.ESP or not isEnemy(player) or not isAlive(player) or not head then
						removeESP(player)
					else
						local entry = ESPObjects[player]
						if entry and entry.Character ~= character then removeESP(player) entry = nil end
						if not entry then
							local highlight = new("Highlight", {Name = randName(), DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, FillTransparency = 0.72, OutlineTransparency = 0, Adornee = character}, ESPFolder)
							local gui = new("BillboardGui", {Name = randName(), Size = UDim2.fromOffset(240, 52), StudsOffset = Vector3.new(0, 2.8, 0), AlwaysOnTop = true, Adornee = head}, ESPFolder)
							local text = new("TextLabel", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, TextSize = 14, Font = Enum.Font.GothamSemibold,
								TextStrokeTransparency = 0.45, TextColor3 = Color3.new(1, 1, 1), TextWrapped = true}, gui)
							entry = {Character = character, Highlight = highlight, Gui = gui, Label = text}
							ESPObjects[player] = entry
						end
						local lines = {player.DisplayName}
						local rootPart = character:FindFirstChild("HumanoidRootPart")
						local myRoot = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
						if rootPart and myRoot then
							lines[1] = lines[1] .. "  |  " .. math.floor((rootPart.Position - myRoot.Position).Magnitude + 0.5) .. "m"
						end
						local humanoid = getHumanoid(character)
						local details = {}
						if humanoid then details[#details + 1] = "HP " .. math.floor(humanoid.Health + 0.5) end
						local weapon = enemyWeaponName(player)
						if weapon then details[#details + 1] = weapon end
						if #details > 0 then lines[#lines + 1] = table.concat(details, "  |  ") end
						entry.Label.Text = table.concat(lines, "\n")
					end
				end
			end
			for player in pairs(ESPObjects) do
				if not player.Parent then removeESP(player) end
			end
		end
		conn(Players.PlayerRemoving:Connect(removeESP))

		-- ---------- UI: silent aim ----------
		UI.Toggle(pAim, "Silent Aim", State.SilentAim, function(v) State.SilentAim = v end)
		do
			local parts = {"Smart", "Head", "UpperTorso", "LowerTorso", "HumanoidRootPart"}
			local idx = 1
			local b
			b = UI.Button(pAim, "Aim Part: " .. State.AimPart, function()
				idx = idx % #parts + 1
				State.AimPart = parts[idx]
				b.Text = "Aim Part: " .. State.AimPart
				CurrentTargetPlayer, CurrentTargetPart = nil, nil
			end)
		end
		UI.Toggle(pAim, "Wall Check", State.WallCheck, function(v) State.WallCheck = v end)
		UI.Toggle(pAim, "Sticky Target", State.StickyTarget, function(v) State.StickyTarget = v end)
		UI.Slider(pAim, "Hit Chance", 1, 100, State.HitChance, function(v) State.HitChance = v end, "%", 1)
		UI.Slider(pAim, "Max Hit Distance", 50, 1000, State.MaxHitDistance, function(v) State.MaxHitDistance = v end, " studs", 10)
		UI.Header(pAim, "FOV")
		UI.Toggle(pAim, "Show FOV Circle", State.ShowFOV, function(v) State.ShowFOV = v end)
		UI.Slider(pAim, "FOV Radius", 20, 600, State.FOV, function(v) State.FOV = v end, " px", 5)
		if not hasDrawing then UI.Info(pAim, "This executor has no Drawing library, so the FOV circle can't be shown (aiming still works).") end

		-- ---------- UI: ESP ----------
		UI.Toggle(pEsp, "Enemy ESP (highlight + name / distance / HP / weapon)", State.ESP, function(v)
			State.ESP = v
			if not v then for p in pairs(ESPObjects) do removeESP(p) end end
		end)

		-- ---------- loader: find the Rivals modules and hook Gun.StartShooting ----------
		task.spawn(function()
			local function req(inst)
				if not inst then return nil end
				local good, r = pcall(require, inst)
				if good then return r end
			end
			local scripts = LP:WaitForChild("PlayerScripts", 10)
			local mods = scripts and scripts:WaitForChild("Modules", 8)
			local itemTypes = mods and mods:WaitForChild("ItemTypes", 5)
			Gun = req(itemTypes and itemTypes:WaitForChild("Gun", 5))
			local controllers = scripts and scripts:WaitForChild("Controllers", 8)
			FighterController = req(controllers and controllers:WaitForChild("FighterController", 5))
			DuelController = req(controllers and controllers:FindFirstChild("DuelController"))
			local rsMods = ReplicatedStorage:WaitForChild("Modules", 8)
			Utility = req(rsMods and rsMods:WaitForChild("Utility", 5))
			if not RAlive then return end
			if not (Gun and FighterController and Utility) then
				status.Text = "Rivals modules not found. These features only work inside Rivals."
				return
			end

			OriginalGunStartShooting = Gun.StartShooting
			local ShotOffset = Utility:EncodeCFrame(CFrame.new(0.43, 0.25, 0.42))
			local K0, K1, K2, K3 = utf8.char(0), utf8.char(1), utf8.char(2), utf8.char(3)
			local function buildShotPayload(origin, target, part)
				local aimCFrame = Utility:EncodeCFrame(CFrame.new(origin, target))
				return {[K0] = aimCFrame, [K1] = aimCFrame, [K2] = part, [K3] = ShotOffset}
			end
			local function writeShotPayload(cameraData, payload)
				if type(cameraData) ~= "table" then return payload end
				cameraData[K0], cameraData[K1], cameraData[K2], cameraData[K3] = payload[K0], payload[K1], payload[K2], payload[K3]
				return cameraData
			end
			hookFn = function(self, ...)
				local results = table.pack(OriginalGunStartShooting(self, ...))
				if not self or not self.ClientFighter or not self.ClientFighter.IsLocalPlayer then return table.unpack(results, 1, results.n) end
				if results[1] ~= true or results[2] ~= "StartShooting" then return table.unpack(results, 1, results.n) end
				if not State.SilentAim or math.random(1, 100) > State.HitChance then return table.unpack(results, 1, results.n) end
				local targetPlayer, part = acquireTarget(true)
				if not targetPlayer or not part or not part.Parent then return table.unpack(results, 1, results.n) end
				local rootPart = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
				if not rootPart then return table.unpack(results, 1, results.n) end
				results[3] = writeShotPayload(results[3], buildShotPayload(rootPart.Position, part.Position, part))
				return table.unpack(results, 1, results.n)
			end
			Gun.StartShooting = hookFn
			hooked = true
			status.Text = "Rivals modules loaded. Silent aim is hooked."
		end)

		-- ---------- main loop ----------
		local tickAcc, espAcc = 0, 0
		conn(RunService.RenderStepped:Connect(function(dt)
			if FOVCircle then
				local cam = Workspace.CurrentCamera
				local vp = cam and cam.ViewportSize or Vector2.zero
				FOVCircle.Position = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
				FOVCircle.Radius = State.FOV
				FOVCircle.Visible = (hooked and State.SilentAim and State.ShowFOV) == true
			end
			if not hooked then return end
			tickAcc += dt
			if tickAcc >= 0.016 then
				tickAcc = 0
				if State.SilentAim then acquireTarget() end
			end
			espAcc += dt
			if espAcc >= 0.15 then
				espAcc = 0
				pcall(updateESP)
			end
		end))

		-- ---------- cleanup on Forge.Unload() ----------
		addCleanup(function()
			RAlive = false
			State.SilentAim = false
			if Gun and hookFn and Gun.StartShooting == hookFn then Gun.StartShooting = OriginalGunStartShooting end
			if FOVCircle then pcall(function() FOVCircle:Remove() end) end
			for p in pairs(ESPObjects) do removeESP(p) end
			pcall(function() ESPFolder:Destroy() end)
		end)
	end)
	if not ok then warn("[FORGE] Rivals tab failed to load: " .. tostring(err)) end
end


-- ============================ STEAL AN EGG TAB (ported from Forge - Steal An Egg) ============================
task.spawn(function()
local ok, err = pcall(function()
local SAECfg = {}
local SAEUILocked = false
local SAEAlive = true
local ForgeGui = gui

local Services = {
    Players = game:GetService("Players"),
    Workspace = game:GetService("Workspace"),
    RunService = game:GetService("RunService"),
    ReplicatedStorage = game:GetService("ReplicatedStorage"),
    TweenService = game:GetService("TweenService"),
    TeleportService = game:GetService("TeleportService"),
    SoundService = game:GetService("SoundService"),
    CollectionService = game:GetService("CollectionService"),
    HttpService = game:GetService("HttpService"),
    UserInputService = game:GetService("UserInputService")
}

local LocalPlayer = Services.Players.LocalPlayer or Services.Players.PlayerAdded:Wait()
local PlayerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui")

-- ==============================================================================
-- [ UNIVERSAL EXECUTOR COMPATIBILITY & POLYFILL LAYER ]
-- Multi-executor support for Mobile (Delta) & PC (Wave, Synapse Z, Solara, Celery, MacSploit, etc.)
-- ==============================================================================

local UniversalCompat = {}

function UniversalCompat.FireProximityPrompt(prompt)
    if not prompt or not prompt.Parent then return false end

    -- Method A: Native exploit C-closure fireproximityprompt (zero synthetic input, zero property tampering)
    if typeof(fireproximityprompt) == "function" then
        local ok = pcall(fireproximityprompt, prompt, 0)
        if not ok then ok = pcall(fireproximityprompt, prompt, 1) end
        if not ok then ok = pcall(fireproximityprompt, prompt) end
        if ok then return true end
    end

    -- Method B: Engine input hold simulation matching prompt duration (no VIM, no property alteration)
    local triggered = false
    pcall(function()
        prompt:InputHoldBegin()
        local duration = tonumber(prompt.HoldDuration) or 0
        if duration > 0 then
            task.wait(duration + 0.05)
        else
            task.wait(0.04)
        end
        prompt:InputHoldEnd()
        triggered = true
    end)

    return triggered
end

function UniversalCompat.FireTouch(part1, part2)
    if not part1 or not part2 or not part1.Parent or not part2.Parent then return false end

    -- Method A: Exploit firetouchinterest C-closure
    if typeof(firetouchinterest) == "function" then
        pcall(firetouchinterest, part1, part2, 0)
        task.wait(0.01)
        pcall(firetouchinterest, part1, part2, 1)
    end

    -- Method B: Ensure physical touch properties are enabled
    pcall(function()
        if part1:IsA("BasePart") then part1.CanTouch = true end
        if part2:IsA("BasePart") then part2.CanTouch = true end
    end)

    return true
end

function UniversalCompat.ClickButton(btn)
    if not btn or not btn:IsA("GuiButton") then return false end

    -- Method A: firesignal
    if typeof(firesignal) == "function" then
        local ok1 = pcall(firesignal, btn.Activated)
        local ok2 = pcall(firesignal, btn.MouseButton1Click)
        if ok1 or ok2 then return true end
    end

    -- Method B: getconnections
    if typeof(getconnections) == "function" then
        local triggered = false
        local ok1, conns1 = pcall(getconnections, btn.Activated)
        if ok1 and type(conns1) == "table" then
            for _, c in ipairs(conns1) do
                pcall(function()
                    if c.Fire then c:Fire() elseif c.Function then c.Function() end
                end)
                triggered = true
            end
        end
        local ok2, conns2 = pcall(getconnections, btn.MouseButton1Click)
        if ok2 and type(conns2) == "table" then
            for _, c in ipairs(conns2) do
                pcall(function()
                    if c.Fire then c:Fire() elseif c.Function then c.Function() end
                end)
                triggered = true
            end
        end
        if triggered then return true end
    end

    return false
end

local saveFile = "Forge_Era2_StealAnEgg.json"

local currentSettings = {
    AutoFarm = false,
    FastSteal = false,
    AutoTreadmill = false,
    AutoUpgradeTreadmill = false,
    AutoUpgradeBase = false,
    AutoClaimMastery = false,
    AutoCatchButterfly = false,
    AutoWispQuest = false,
    AutoTradeUp = false,
    AutoCraftEssence = false,
    ButterflySpeed = 320,
    TargetAreas = { ["All"] = true },
    MinRarity = "All",
    AutoUFO = false,
    UFORocks = false,
    UFORare = true,
    UFOTrade = false,
    UFOTp = false,
    BloomCatchMode = "Stand",
    BloomCatchPriority = "Rarest",
    BloomSmartTrade = true,
    TaskPriorities = {
        "Auto Steal",
        "UFO Event",
        "Enchanted / Bloom Event",
        "Auto Treadmill"
    }
}

local function saveStuff()
    if writefile then
        pcall(function()
            writefile(saveFile, Services.HttpService:JSONEncode(currentSettings))
        end)
    end
end

local function loadStuff()
    if isfile and readfile and isfile(saveFile) then
        pcall(function()
            local decoded = Services.HttpService:JSONDecode(readfile(saveFile))
            if decoded and type(decoded) == "table" then
                for k, v in pairs(decoded) do
                    if k == "TargetAreas" and type(v) == "table" then
                        currentSettings.TargetAreas = v

                    elseif k == "TaskPriorities" and type(v) == "table" then
                        currentSettings.TaskPriorities = v
                    elseif type(v) == "table" and type(currentSettings[k]) == "table" then
                        for k2, v2 in pairs(v) do currentSettings[k][k2] = v2 end
                    else
                        currentSettings[k] = v
                    end
                end
            end
        end)
    end

    if type(currentSettings.TargetAreas) ~= "table" or next(currentSettings.TargetAreas) == nil then
        currentSettings.TargetAreas = { ["All"] = true }
    end
        if type(currentSettings.MinRarity) ~= "string" or string.find(currentSettings.MinRarity, "table:") then
        currentSettings.MinRarity = "All"
    end

    end

loadStuff()

SAECfg.targetAreas = currentSettings.TargetAreas
SAECfg.minRarity = currentSettings.MinRarity
SAECfg.autoFarm = currentSettings.AutoFarm
SAECfg.fastSteal = currentSettings.FastSteal
SAECfg.autoTreadmill = currentSettings.AutoTreadmill
SAECfg.autoUpgradeTreadmill = currentSettings.AutoUpgradeTreadmill
SAECfg.autoUpgradeBase = currentSettings.AutoUpgradeBase
SAECfg.autoClaimMastery = currentSettings.AutoClaimMastery
SAECfg.autoCatchButterfly = currentSettings.AutoCatchButterfly
SAECfg.autoWispQuest = currentSettings.AutoWispQuest
SAECfg.autoTradeUp = currentSettings.AutoTradeUp
SAECfg.autoCraftEssence = currentSettings.AutoCraftEssence
SAECfg.butterflySpeed = currentSettings.ButterflySpeed
SAECfg.autoUFO = currentSettings.AutoUFO == true
SAECfg.ufoRocks = currentSettings.UFORocks == true
SAECfg.ufoRare = currentSettings.UFORare ~= false
SAECfg.ufoTrade = currentSettings.UFOTrade == true
SAECfg.ufoTp = currentSettings.UFOTp == true
SAECfg.bloomCatchMode = currentSettings.BloomCatchMode or "Stand"
SAECfg.bloomCatchPriority = currentSettings.BloomCatchPriority or "Rarest"
SAECfg.bloomSmartTrade = currentSettings.BloomSmartTrade ~= false
local UFOManager, PriorityManager, getBestEgg, DynamicRarityResolver, activeTheme, Window

local State = {
    currentStealSession = 0,
    isStealingActive = false,
    activeFlightConnection = nil,
    activeCollisionsDisabled = {},
    targetedSpecificUid = nil,
    blacklistedEggs = {},
    lastServerRollbackTime = 0,
    myPlot = nil,
    myTreadmill = nil,
    treadmillFailCount = 0,
    lastResetTime = 0,
    baseUpgradeCooldown = 0,
    treadmillUpgradeCooldown = 0,
    activeStealButtons = {},
    themeSubscribers = {},
    
    isOpn = true,
    curCat = 1,
    cachedFieldEggs = {},
    cachedStealPanelItems = {},
    activeOpenedDropdown = nil,
    spSortChoice = "Value (Money/s)",
    spSortIndex = 1,
}

local CONFIG = {
    HopDistance = 230,
    HopGap = 0.06,
    HopGapMin = 0.05,
    HopGapMax = 0.20,
    FlightAltitude = 71.5,
    HopAltitude = 71.8,
    GroundAltitude = 70.8,
    AirGrabOffset = 1.2,
    CheckpointInterval = 1600,
    BoundaryCheckpointX = 600.2,
    SeparationLineX = 552.2,
    FastStealLineDropOffset = 45,
    -- FastStealHopSpeed removed: no air hopping
    -- FastStealGroundSpeed removed: strictly uses natural hum.WalkSpeed
    FastStealDirectSnapRadius = 45,
    BaseDropPosition = Vector3.new(528.7, 70.8, -364.1)
}

-- ==============================================================================
-- [ HELPER FUNCTIONS & NETWORK DISPATCHERS ]
-- ==============================================================================
local function formatMoneyPerSec(val)
    local n = tonumber(val) or 0
    if n >= 1e12 then return string.format("$%.2fT/s", n / 1e12) end
    if n >= 1e9 then return string.format("$%.2fB/s", n / 1e9) end
    if n >= 1e6 then return string.format("$%.2fM/s", n / 1e6) end
    if n >= 1e3 then return string.format("$%.2fK/s", n / 1e3) end
    return string.format("$%.1f/s", n)
end

local function cleanName(name)
    return tostring(name or ""):lower():gsub("[Ee]gg", ""):gsub("[^%w]", "")
end

local function isBlacklisted(uid)
    if not uid then return false end
    local exp = State.blacklistedEggs[uid]
    if exp and exp > os.clock() then return true end
    if exp then State.blacklistedEggs[uid] = nil end
    return false
end

local function blacklistEgg(uid, duration)
    if uid then State.blacklistedEggs[uid] = os.clock() + (duration or 15) end
end

local function isNightPhase()
    local client = Services.ReplicatedStorage:FindFirstChild("Client")
    local cycleModule = client and client:FindFirstChild("AreaEggCycle")
    if cycleModule and cycleModule:IsA("ModuleScript") then
        local ok, mod = pcall(require, cycleModule)
        if ok and type(mod) == "table" and type(mod.IsNightPhase) == "function" then
            local nightOk, res = pcall(mod.IsNightPhase, workspace:GetServerTimeNow())
            return nightOk and res == true
        end
    end
    return false
end

local function isWallSealed()
    local client = Services.ReplicatedStorage:FindFirstChild("Client")
    local wallModule = client and client:FindFirstChild("AreaEggResetWall")
    if wallModule and wallModule:IsA("ModuleScript") then
        local ok, mod = pcall(require, wallModule)
        if ok and type(mod) == "table" and type(mod.IsSealed) == "function" then
            local sealedOk, res = pcall(mod.IsSealed)
            return sealedOk and res == true
        end
    end

    local world = Services.Workspace:FindFirstChild("World") or Services.Workspace:FindFirstChild("__OBJECTS")
    local areas = world and world:FindFirstChild("Areas")
    local wallCol = areas and areas:FindFirstChild("WallStartCollision")
    return (wallCol and wallCol:IsA("BasePart") and wallCol.CanCollide == true) or false
end

local function isMapClosed()
    return isNightPhase() or isWallSealed()
end

local function isNormalStealPanelTarget()
    return State.targetedSpecificUid ~= nil
end

local function isStealEnabled()
    if isMapClosed() then return false end
    return SAECfg.autoFarm == true or isNormalStealPanelTarget()
end

local function isFastStealArea(areaId)
    if not areaId then return false end
    local clean = cleanName(areaId)
    return clean:find("titan", 1, true) ~= nil 
        or clean:find("light", 1, true) ~= nil 
        or clean:find("enchanted", 1, true) ~= nil
end

local function matchesTargetArea(areaId)
    local targetAreas = SAECfg.targetAreas or { ["All"] = true }
    if targetAreas["All"] == true or next(targetAreas) == nil then return true end
    if not areaId then return false end
    local cleanArea = tostring(areaId):lower():gsub("[^%w]", "")
    for selArea, selVal in pairs(targetAreas) do
        if selVal == true and selArea ~= "All" then
            local cleanSel = tostring(selArea):lower():gsub("[^%w]", "")
            if cleanArea == cleanSel or cleanArea:find(cleanSel, 1, true) or cleanSel:find(cleanArea, 1, true) then
                return true
            end
        end
    end
    return false
end

local function getRemote(pathName)
    local packages = Services.ReplicatedStorage:FindFirstChild("Packages")
    local networking = packages and packages:FindFirstChild("Networking")
    local remote = networking and networking:FindFirstChild(pathName)
    if not remote then
        for _, desc in ipairs(Services.ReplicatedStorage:GetDescendants()) do
            if (desc:IsA("RemoteFunction") or desc:IsA("RemoteEvent")) and desc.Name == pathName then
                return desc
            end
        end
    end
    return remote
end

local Remotes = {
    AskFieldEggDrop = getRemote("RF/EggWorld/AskFieldEggDrop"),
    AskFieldEggCarry = getRemote("RF/EggWorld/AskFieldEggCarry"),
    AskDoff = getRemote("RF/Treadmill/AskDoff"),
    AskWearStill = getRemote("RF/Treadmill/AskWearStill"),
    AskSnapshot = getRemote("RF/EggWorld/AskFieldEggSnapshot"),
    TierRaise = getRemote("RF/Treadmill/AskTierRaise"),
    BaseTierRaise = getRemote("RE/Homestead/AskBaseTierRaise"),
    AskRigWipe = getRemote("RE/RigSync/AskRigWipe"),
    ClaimNet = getRemote("RF/Butterflies/AskClaimNet"),
    TradeUp = getRemote("RF/Butterflies/AskTradeUp"),
    CraftEssence = getRemote("RF/Butterflies/AskCraftEssence"),
    WispRequest = getRemote("RF/WispCompanion/Request")
}

local function invokeRemote(pathName, ...)
    local remote = getRemote(pathName)
    if remote and remote:IsA("RemoteFunction") then
        local ok, r1, r2, r3 = pcall(function(...) return remote:InvokeServer(...) end, ...)
        if ok then return true, r1, r2, r3 end
        return false, r1
    end
    return false, "RemoteFunction not found: " .. tostring(pathName)
end

local function fireRemote(pathName, ...)
    local remote = getRemote(pathName)
    if remote and remote:IsA("RemoteEvent") then
        pcall(function(...) remote:FireServer(...) end, ...)
        return true
    end
    return false
end

local GameModules = {}
local _moduleCache = {}
local modulePaths = {
    EggState = { "Client", "EggState" },
    Assets = { "Data", "Assets" },
    Mutations = { "Shared", "Modules", "Mutations" },
    EggRecords = { "Shared", "Util", "EggRecords" },
    AreaEggCycle = { "Shared", "Util", "AreaEggCycle" },
    PlotState = { "Client", "PlotState" },
    UFOSightingsPipePuzzle = { "Shared", "Modules", "UFOSightingsPipePuzzle" },
    Wisp = { "Data", "WispQuests" },
    Areas = { "Data", "Areas" }
}

function GameModules:Get(name)
    if _moduleCache[name] then return _moduleCache[name] end
    local path = modulePaths[name]
    if not path then return nil end

    local current = Services.ReplicatedStorage
    for _, part in ipairs(path) do
        current = current and current:FindFirstChild(part)
        if not current then break end
    end

    if current and current:IsA("ModuleScript") then
        local getid = getthreadidentity or get_thread_identity
        local setid = setthreadidentity or set_thread_identity
        local oldId = getid and getid()
        if setid then pcall(setid, 8) end
        local ok, mod = pcall(require, current)
        if setid and oldId then pcall(setid, oldId) end
        if ok and type(mod) == "table" then
            _moduleCache[name] = mod
            return mod
        end
    end
    return nil
end

local function getEggState()
    return GameModules:Get("EggState")
end

local EggState = getEggState()

local function getFieldEggRecords()
    -- Path 1: Client EggState.ReadFieldEggs() with elevated identity 8
    local es = GameModules:Get("EggState") or EggState or getEggState()
    if es and typeof(es.ReadFieldEggs) == "function" then
        local getid = getthreadidentity or get_thread_identity
        local setid = setthreadidentity or set_thread_identity
        local oldId = getid and getid()
        if setid then pcall(setid, 8) end
        local ok, data = pcall(es.ReadFieldEggs)
        if setid and oldId then pcall(setid, oldId) end
        if ok and type(data) == "table" and type(data.Records) == "table" and next(data.Records) ~= nil then
            State.cachedFieldEggs = data.Records
            return data.Records
        end
    end

    -- Path 2: Network Snapshot Fallback (RF/EggWorld/AskFieldEggSnapshot)
    local snapshotRemote = getRemote("RF/EggWorld/AskFieldEggSnapshot") or (Remotes and Remotes.AskSnapshot)
    if snapshotRemote and snapshotRemote:IsA("RemoteFunction") then
        local ok, data = pcall(function() return snapshotRemote:InvokeServer() end)
        if ok and type(data) == "table" and type(data.Records) == "table" and next(data.Records) ~= nil then
            State.cachedFieldEggs = data.Records
            return data.Records
        end
    end

    -- Path 3: Fallback to persistent cached eggs if live fetch temporarily yielded nil
    if State.cachedFieldEggs and type(State.cachedFieldEggs) == "table" and next(State.cachedFieldEggs) ~= nil then
        return State.cachedFieldEggs
    end

    return {}
end

pcall(function()
    local packages = Services.ReplicatedStorage:FindFirstChild("Packages")
    local networking = packages and packages:FindFirstChild("Networking")
    local refreshRemote = networking and networking:FindFirstChild("RE/RigSync/Refresh")
    if refreshRemote and refreshRemote:IsA("RemoteEvent") then
        refreshRemote.OnClientEvent:Connect(function(packet)
            if type(packet) == "table" and packet.Action == "Relocate" then
                State.lastServerRollbackTime = os.clock()
            end
        end)
    end
end)

-- ==============================================================================
-- [ CHARACTER RIG, GODMODE, & RECOVERY PIPELINE ]
-- ==============================================================================
local function getAliveRig()
    local char = LocalPlayer.Character
    if not char then return nil, nil, nil end
    local root = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if root and hum and hum.Health > 0 then
        return char, root, hum
    end
    return nil, nil, nil
end

local function applyGodMode(character)
    if not character then return end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not humanoid then return end

    -- Respect server ragdoll duration (BAC-10518 protection): never destroy constraints while server ragdoll timer is active
    local ragdollEndTime = tonumber(LocalPlayer:GetAttribute("RagdollEndTime")) or 0
    if ragdollEndTime > workspace:GetServerTimeNow() then
        return
    end

    local blockedStates = {
        Enum.HumanoidStateType.FallingDown,
        Enum.HumanoidStateType.Ragdoll,
        Enum.HumanoidStateType.Physics
    }
    for _, state in ipairs(blockedStates) do
        pcall(function() humanoid:SetStateEnabled(state, false) end)
    end
    pcall(function() humanoid.BreakJointsOnDeath = false end)

    -- BAC-7516 protection: Never touch constraints or Motor6Ds inside a Tool (preserves egg/weapon welds)
    for _, desc in ipairs(character:GetDescendants()) do
        if not desc:FindFirstAncestorWhichIsA("Tool") then
            if desc:IsA("BallSocketConstraint") or desc:IsA("HingeConstraint") or 
              (desc:IsA("NoCollisionConstraint") and string.find(desc.Name, "Ragdoll", 1, true)) then
                pcall(function() desc:Destroy() end)
            elseif desc:IsA("Motor6D") and not desc.Enabled then
                desc.Enabled = true
            end
        end
    end
end

local function setCollisions(enabled)
    local char = LocalPlayer.Character
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            part.CanCollide = enabled
        end
    end
end

local function cleanupFlightState()
    if State.activeFlightConnection then
        pcall(function() State.activeFlightConnection:Disconnect() end)
        State.activeFlightConnection = nil
    end

    local _, root, hum = getAliveRig()
    if hum then
        pcall(function()
            hum.PlatformStand = false
            hum.Sit = false
            hum:ChangeState(Enum.HumanoidStateType.Running)
        end)
    end
    if root then
        pcall(function()
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end)
    end

    for part, _ in pairs(State.activeCollisionsDisabled) do
        if part and part.Parent then
            pcall(function() part.CanCollide = true end)
        end
    end
    table.clear(State.activeCollisionsDisabled)
    setCollisions(true)
end

-- ==============================================================================
-- [ AUDIO & HUD SUPPRESSION MANAGERS ]
-- ==============================================================================
local ChaseAudioManager = {
    ActiveSiren = nil,
    SavedTimePos = 0,
    HeartbeatConn = nil,
    NewSoundConn = nil
}

function ChaseAudioManager:LockAudio()
    self:UnlockAudio()
    task.spawn(function()
        for _ = 1, 15 do
            if not SAEUILocked then break end
            local runGui = PlayerGui:FindFirstChild("RunBackEffects")
            if runGui then
                for _, s in ipairs(runGui:GetDescendants()) do
                    if s:IsA("Sound") and s.IsPlaying then
                        self.ActiveSiren = s
                        break
                    end
                end
            end
            if self.ActiveSiren then break end
            task.wait(0.1)
        end

        if self.ActiveSiren then
            local siren = self.ActiveSiren
            local sId = siren.SoundId
            local sName = siren.Name

            if self.HeartbeatConn then self.HeartbeatConn:Disconnect() end
            self.HeartbeatConn = Services.RunService.Heartbeat:Connect(function()
                if not SAEUILocked then return end
                if siren and siren.Parent then
                    if siren.IsPlaying and siren.TimePosition > 0.15 then
                        self.SavedTimePos = siren.TimePosition
                    elseif not siren.IsPlaying and self.SavedTimePos > 0.1 then
                        siren.TimePosition = self.SavedTimePos
                        siren.Playing = true
                    elseif siren.IsPlaying and siren.TimePosition < 0.2 and self.SavedTimePos > 0.5 then
                        siren.TimePosition = self.SavedTimePos
                    end
                end
            end)

            if self.NewSoundConn then self.NewSoundConn:Disconnect() end
            self.NewSoundConn = Services.SoundService.DescendantAdded:Connect(function(newSnd)
                if SAEUILocked and newSnd:IsA("Sound") and newSnd ~= siren then
                    if newSnd.SoundId == sId or newSnd.Name == sName then
                        newSnd.Volume = 0
                        task.defer(function() pcall(function() newSnd:Stop() end) end)
                    end
                end
            end)
        end
    end)
end

function ChaseAudioManager:UnlockAudio()
    if self.HeartbeatConn then self.HeartbeatConn:Disconnect(); self.HeartbeatConn = nil end
    if self.NewSoundConn then self.NewSoundConn:Disconnect(); self.NewSoundConn = nil end
    if self.ActiveSiren and self.ActiveSiren.Parent then
        pcall(function() self.ActiveSiren:Stop() end)
    end
    self.ActiveSiren = nil
    self.SavedTimePos = 0
end

local StealUIManager = {
    Connections = {},
    NormalGameplayGuis = {}
}

function StealUIManager:SnapshotNormalHUD()
    table.clear(self.NormalGameplayGuis)
    for _, gui in ipairs(PlayerGui:GetChildren()) do
        if gui:IsA("ScreenGui") and gui.Enabled == true then
            if gui ~= ForgeGui and gui.Name ~= "RunBackEffects" and gui.Name ~= "DropHeldEgg" then
                self.NormalGameplayGuis[gui] = true
            end
        end
    end
end

function StealUIManager:Lock()
    if SAEUILocked then return end
    SAEUILocked = true

    for _, c in ipairs(self.Connections) do pcall(function() c:Disconnect() end) end
    table.clear(self.Connections)

    for gui, _ in pairs(self.NormalGameplayGuis) do
        if gui and gui.Parent then
            gui.Enabled = false
            local c = gui:GetPropertyChangedSignal("Enabled"):Connect(function()
                if SAEUILocked and gui.Enabled then
                    gui.Enabled = false
                end
            end)
            table.insert(self.Connections, c)
        end
    end
    ChaseAudioManager:LockAudio()
end

function StealUIManager:Unlock()
    SAEUILocked = false

    for _, c in ipairs(self.Connections) do pcall(function() c:Disconnect() end) end
    table.clear(self.Connections)

    for gui, _ in pairs(self.NormalGameplayGuis) do
        if gui and gui.Parent then
            gui.Enabled = true
        end
    end
    table.clear(self.NormalGameplayGuis)
    ChaseAudioManager:UnlockAudio()
end

-- ==============================================================================
-- [ ANTI-CHEAT & UGI SHIELD CONTROLLER ]
-- ==============================================================================
local ShieldManager = {
    OriginalHumanoid = nil,
    CloneHumanoid = nil,
    Links = {},
    DisabledUGI = {}
}

function ShieldManager:RebindControls(humanoid)
    pcall(function()
        local playerScripts = LocalPlayer:FindFirstChild("PlayerScripts")
        local playerModule = playerScripts and playerScripts:FindFirstChild("PlayerModule")
        if playerModule then
            local controls = require(playerModule):GetControls()
            if type(controls) == "table" then
                controls.humanoid = humanoid
            end
        end
    end)
end

function ShieldManager:CleanupLinks()
    for _, conn in ipairs(self.Links) do pcall(function() conn:Disconnect() end) end
    table.clear(self.Links)
end

function ShieldManager:ApplyHumanoidSwap(character)
    if not character then return end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health <= 0 then return end
    if self.CloneHumanoid and self.CloneHumanoid.Parent == character then return end

    self:CleanupLinks()
    local clone = humanoid:Clone()
    humanoid.Parent = nil
    clone.Parent = character
    Services.Workspace.CurrentCamera.CameraSubject = clone
    self:RebindControls(clone)

    self.OriginalHumanoid = humanoid
    self.CloneHumanoid = clone

    table.insert(self.Links, clone:GetPropertyChangedSignal("Health"):Connect(function()
        if clone and clone.Parent and clone.Health < clone.MaxHealth then
            clone.Health = clone.MaxHealth
        end
    end))

    table.insert(self.Links, humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
        if clone and clone.Parent then
            clone.WalkSpeed = humanoid.WalkSpeed
        end
    end))

    table.insert(self.Links, clone.Died:Connect(function()
        self:UndoSwap()
    end))
end

function ShieldManager:UndoSwap()
    self:CleanupLinks()
    local char = LocalPlayer.Character
    local orig = self.OriginalHumanoid
    local clone = self.CloneHumanoid
    self.OriginalHumanoid = nil
    self.CloneHumanoid = nil

    if orig and clone and char and orig.Parent == nil and clone.Parent == char then
        orig.Parent = char
        Services.Workspace.CurrentCamera.CameraSubject = orig
        self:RebindControls(orig)
        pcall(function() clone:Destroy() end)
    end
end

local function isMonitorAction(fn)
    if not debug or not debug.getconstants then return false end
    local ok, consts = pcall(debug.getconstants, fn)
    if not ok or type(consts) ~= "table" then return false end
    for _, val in pairs(consts) do
        if val == "Relocate" or val == "SetWalkSpeed" or val == "BeginRagdoll" or val == "BeginImpulse" then
            return true
        end
    end
    return false
end

function ShieldManager:MuteUGI()
    if type(getconnections) ~= "function" then return end
    for _, event in ipairs({ Services.RunService.Heartbeat, Services.RunService.PreSimulation, Services.RunService.PostSimulation }) do
        for _, conn in ipairs(getconnections(event)) do
            local fn = conn.Function
            if typeof(fn) == "function" then
                local ok, src = pcall(debug.info, fn, "s")
                if ok and src and string.find(tostring(src), "UGI", 1, true) then
                    if not isMonitorAction(fn) and conn.Enabled then
                        if pcall(function() conn:Disable() end) then
                            table.insert(self.DisabledUGI, conn)
                        end
                    end
                end
            end
        end
    end
end

function ShieldManager:UnmuteUGI()
    for _, conn in ipairs(self.DisabledUGI) do
        pcall(function() conn:Enable() end)
    end
    table.clear(self.DisabledUGI)
end

-- Cleanly resets character on server if flagged or blocked from treadmill
local function resetFlaggedCharacter()
    if os.clock() - State.lastResetTime < 15 then return end
    State.lastResetTime = os.clock()
    State.treadmillFailCount = 0

    pcall(function() ShieldManager:UndoSwap() end)
    if Remotes.AskDoff then
        pcall(function() Remotes.AskDoff:InvokeServer() end)
    end

    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if char and hum then
        pcall(function()
            hum:UnequipTools()
            hum:SetStateEnabled(Enum.HumanoidStateType.Dead, true)
            hum.BreakJointsOnDeath = true
            hum.RequiresNeck = true
            hum.Health = 0
            hum:ChangeState(Enum.HumanoidStateType.Dead)
            char:BreakJoints()
        end)
        if Remotes.AskRigWipe then
            pcall(function() Remotes.AskRigWipe:FireServer(char) end)
        end
    end
end

local function abortStealRoutine()
    State.currentStealSession = State.currentStealSession + 1
    State.isStealingActive = false
    if State.targetedSpecificUid then
        if State.activeStealButtons[State.targetedSpecificUid] then
            State.activeStealButtons[State.targetedSpecificUid].BackgroundColor3 = activeTheme and activeTheme.Accent or Color3.fromRGB(92, 170, 255)
            State.activeStealButtons[State.targetedSpecificUid].Text = "Steal"
        end
        State.targetedSpecificUid = nil
    end

    if PriorityManager then
        PriorityManager:Release("Steal")
        PriorityManager:Release("Auto Steal")
    end

    ShieldManager:UnmuteUGI()
    ShieldManager:UndoSwap()
    StealUIManager:Unlock()
    cleanupFlightState()
    setCollisions(true)

    local _, root, hum = getAliveRig()
    if root then
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end
    if hum then
        hum.PlatformStand = false
        hum.Sit = false
    end
end

local function isAtBasePlot()
    local _, root = getAliveRig()
    if not root then return false end
    return (root.Position - CONFIG.BaseDropPosition).Magnitude <= 45
end

local saeCharConn = LocalPlayer.CharacterAdded:Connect(function(newChar)
    task.wait(0.3)
    abortStealRoutine()
    applyGodMode(newChar)
end)

if LocalPlayer.Character then
    applyGodMode(LocalPlayer.Character)
end

-- ==============================================================================
-- [ PET & RARITY MASTER REGISTRY ]
-- ==============================================================================
local MasterRegistry = {
    RarityRanks = {},
    PetDatabase = {},
    IsReady = false
}

function MasterRegistry:Build()
    local dataFolder = Services.ReplicatedStorage:FindFirstChild("Data")
    if not dataFolder then return false end

    self.RarityRanks = {
        Common = 1, Uncommon = 2, SuperRare = 2, Rare = 3, Epic = 4,
        Legendary = 5, Mythic = 6, Rainbow = 6, Cosmic = 7, Secret = 8,
        Limited = 9, Eternal = 9, Divine = 10, Transcendent = 10
    }

    local assetsModule = dataFolder:FindFirstChild("Assets")
    if assetsModule and assetsModule:IsA("ModuleScript") then
        local s, assets = pcall(require, assetsModule)
        if s and type(assets) == "table" and type(assets.Directory) == "table" then
            for pName, pData in pairs(assets.Directory) do
                if type(pData) == "table" and pData.Rarity and type(pData.Rarity) == "table" then
                    local rId = pData.Rarity._id or pData.Rarity.DisplayName
                    local rRank = tonumber(pData.Rarity.RarityNumber or pData.Rarity.Rank) or (rId and self.RarityRanks[rId]) or 1
                    self.PetDatabase[tostring(pName)] = {
                        Rarity = tostring(rId or "Unknown"),
                        Rank = rRank,
                        Icon = pData.Icon or "",
                        EarningRate = tonumber(pData.EarningRate) or 0
                    }
                end
            end
        end
    end

    self.IsReady = true
    return true
end

function MasterRegistry:Lookup(rawName)
    if not rawName then return "Common", 1 end
    rawName = tostring(rawName)
    local direct = self.PetDatabase[rawName]
    if direct then return direct.Rarity, direct.Rank end
    if self.RarityRanks[rawName] then return rawName, self.RarityRanks[rawName] end

    local clean = rawName:gsub("[Ee]gg", ""):gsub("[Pp]ure", ""):gsub("[Gg]olden", ""):gsub("[Ss]hiny", ""):gsub("^%s+", ""):gsub("%s+$", "")
    local cleaned = self.PetDatabase[clean]
    if cleaned then return cleaned.Rarity, cleaned.Rank end

    for petName, data in pairs(self.PetDatabase) do
        if string.find(rawName, petName, 1, true) then
            return data.Rarity, data.Rank
        end
    end
    return "Common", 1
end

MasterRegistry:Build()

local NameResolver = { Aliases = {} }
function NameResolver:Register(name1, name2)
    if not name1 then return end
    local c1 = cleanName(name1)
    self.Aliases[c1] = c1
    if name2 then
        local c2 = cleanName(name2)
        self.Aliases[c2] = c1
    end
end

function NameResolver:Build()
    local dataFolder = Services.ReplicatedStorage:FindFirstChild("Data")
    local assetsModule = dataFolder and dataFolder:FindFirstChild("Assets")
    if assetsModule and assetsModule:IsA("ModuleScript") then
        local s, assets = pcall(require, assetsModule)
        if s and type(assets) == "table" and type(assets.Directory) == "table" then
            for id, data in pairs(assets.Directory) do
                self:Register(id, type(data) == "table" and data.DisplayName or nil)
            end
        end
    end
    self:Register("Kaiju Spider", "Spideron")
    self:Register("Blade Head", "Bladehide")
    self:Register("Snowy Owl", "Snowy Owl")
    self:Register("Salamander", "Salamander")
    self:Register("Cosmic Fox", "Cosmic Fox")
    self:Register("Spirit Hare", "Spirit Hare")
    self:Register("Demon Hound", "Demon Hound")
    self:Register("Spirit Panda", "Spirit Panda")
end

function NameResolver:Matches(name1, name2)
    if not name1 or not name2 then return false end
    local c1, c2 = cleanName(name1), cleanName(name2)
    if c1 == c2 then return true end
    if self.Aliases[c1] and self.Aliases[c2] and self.Aliases[c1] == self.Aliases[c2] then return true end
    if self.Aliases[c1] and self.Aliases[c1] == c2 then return true end
    if self.Aliases[c2] and self.Aliases[c2] == c1 then return true end
    if c1:find(c2, 1, true) or c2:find(c1, 1, true) then return true end
    return false
end

NameResolver:Build()

local EggDetector = { IsHolding = false }
function EggDetector:CheckHolding()
    if EggState and typeof(EggState) == "table" then
        if EggState.Carrying == true or (EggState.CarryUid ~= nil and EggState.CarryUid ~= "") then
            return true
        end
    end
    local dropGui = PlayerGui:FindFirstChild("DropHeldEgg")
    local runGui = PlayerGui:FindFirstChild("RunBackEffects")
    if (dropGui and dropGui:IsA("ScreenGui") and dropGui.Enabled) or 
       (runGui and runGui:IsA("ScreenGui") and runGui.Enabled) then
        return true
    end

    return false
end

local function isHoldingEgg()
    return EggDetector:CheckHolding()
end

local function hopOffTreadmill()
    pcall(function()
        if Remotes.AskDoff then Remotes.AskDoff:InvokeServer() end
    end)
    local _, root, hum = getAliveRig()
    if root then
        root.Anchored = false
        root.CFrame = root.CFrame + root.CFrame.LookVector * 6
    end
    if hum then
        hum.PlatformStand = false
        hum.Sit = false
        pcall(function()
            hum.Jump = true
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end)
    end
end

local function dropHeldEggDirect()
    if EggState and typeof(EggState.DropFieldEgg) == "function" then
        pcall(function() EggState.DropFieldEgg("PlayerRequest") end)
    end
    if Remotes.AskFieldEggDrop then
        pcall(function() Remotes.AskFieldEggDrop:InvokeServer({ Reason = "PlayerRequest" }) end)
    end
end

local function getPlayerMoney()
    local leaderstats = LocalPlayer:FindFirstChild("leaderstats")
    if leaderstats then
        for _, child in ipairs(leaderstats:GetChildren()) do
            local lName = string.lower(child.Name)
            if lName:find("money") or lName:find("cash") or lName:find("coin") or lName:find("currency") or lName:find("gold") then
                if child:IsA("ValueBase") then return tonumber(child.Value) or 0 end
            end
        end
    end
    return 0
end

local function getSaveData()
    local saveMod = Services.ReplicatedStorage:FindFirstChild("Shared") and Services.ReplicatedStorage.Shared:FindFirstChild("Save")
    if saveMod and saveMod:IsA("ModuleScript") then
        local s, mod = pcall(require, saveMod)
        if s and type(mod) == "table" then
            local getter = type(mod.Get) == "function" and mod.Get or (type(mod.Peek) == "function" and mod.Peek)
            if getter then
                local ok, res = pcall(getter)
                if ok and type(res) == "table" then return res end
            end
        end
    end
    return nil
end

local function getPhysicalEggPosition(uid, fallbackPos)
    local eggModel = Services.Workspace:FindFirstChild(uid)
    if eggModel then
        local ok, pivot = pcall(function() return eggModel:GetPivot().Position end)
        if ok and pivot then return pivot end
    end
    local slots = Services.Workspace:FindFirstChild("AreaEggSlotsClient")
    local slotModel = slots and slots:FindFirstChild(uid)
    if slotModel then
        local ok, pivot = pcall(function() return slotModel:GetPivot().Position end)
        if ok and pivot then return pivot end
    end
    return fallbackPos
end

local function isEggStillValid(uid)
    if not uid then return false end
    if isBlacklisted(uid) then return false end
    if not EggState or type(EggState.ReadFieldEggs) ~= "function" then return true end

    local data = nil
    pcall(function() data = EggState.ReadFieldEggs() end)
    if not data or not data.Records then return true end

    for rUid, record in pairs(data.Records) do
        if type(record) == "table" then
            if rUid == uid or record.Uid == uid then
                if record.State == "Claimed" or record.State == "Carried" then return false end
                return true
            end
        end
    end
    return false
end

local function getMinRequiredScore()
    local sel = SAECfg.minRarity or "All"
    if sel == "All" then return 1 end
    local num = tonumber(string.match(tostring(sel), "^(%d+)"))
    return num or (MasterRegistry.RarityRanks[sel] or 1)
end

-- [ ENCHANTED / BLOOM EVENT MANAGER (hot.lua anti-cheat safe implementation) ]
-- ==============================================================================
local BloomManager = {
    IsBusy = false,
    LastTradeCraft = 0,
    LastWispAction = 0,
    LastWispFailure = 0,
    TrackedButterflies = {},
    NetReach = 14,
    CenterPosition = Vector3.new(6700, 74, -364),
    TradeTiers = { "Green", "Blue", "Purple" },
    CostMap = { Green = 10, Blue = 10, Purple = 50 },
    EssenceCost = { Green = 240, Blue = 115, Purple = 40, Golden = 1 }
}

-- Initialize event-driven butterfly tracking from remotes
pcall(function()
    local flagsMod = Services.ReplicatedStorage:FindFirstChild("Shared") and Services.ReplicatedStorage.Shared:FindFirstChild("Flags") and Services.ReplicatedStorage.Shared.Flags:FindFirstChild("ButterflyFlags")
    if flagsMod then
        local ok, flags = pcall(require, flagsMod)
        if ok and flags and flags.NetReach and flags.NetReach.Get then
            BloomManager.NetReach = tonumber(flags.NetReach:Get()) or 14
        end
        if ok and flags then
            if flags.GreenToBlueCost and flags.GreenToBlueCost.Get then BloomManager.CostMap.Green = tonumber(flags.GreenToBlueCost:Get()) or 10 end
            if flags.BlueToPurpleCost and flags.BlueToPurpleCost.Get then BloomManager.CostMap.Blue = tonumber(flags.BlueToPurpleCost:Get()) or 10 end
            if flags.PurpleToGoldenCost and flags.PurpleToGoldenCost.Get then BloomManager.CostMap.Purple = tonumber(flags.PurpleToGoldenCost:Get()) or 50 end
            if flags.EssenceGreen and flags.EssenceGreen.Get then BloomManager.EssenceCost.Green = tonumber(flags.EssenceGreen:Get()) or 240 end
            if flags.EssenceBlue and flags.EssenceBlue.Get then BloomManager.EssenceCost.Blue = tonumber(flags.EssenceBlue:Get()) or 115 end
            if flags.EssencePurple and flags.EssencePurple.Get then BloomManager.EssenceCost.Purple = tonumber(flags.EssencePurple:Get()) or 40 end
            if flags.EssenceGolden and flags.EssenceGolden.Get then BloomManager.EssenceCost.Golden = tonumber(flags.EssenceGolden:Get()) or 1 end
        end
    end
end)

pcall(function()
    local reSpawned = getRemote("RE/Butterflies/Spawned")
    if reSpawned and reSpawned:IsA("RemoteEvent") then
        reSpawned.OnClientEvent:Connect(function(arg1, arg2)
            local bf = (type(arg1) == "table" and arg1) or (type(arg2) == "table" and arg2)
            if bf and bf.Id then
                BloomManager.TrackedButterflies[bf.Id] = bf
            end
        end)
    end
    local reRemoved = getRemote("RE/Butterflies/Removed")
    if reRemoved and reRemoved:IsA("RemoteEvent") then
        reRemoved.OnClientEvent:Connect(function(id)
            if id then BloomManager.TrackedButterflies[id] = nil end
        end)
    end
    local reEscaped = getRemote("RE/Butterflies/Escaped")
    if reEscaped and reEscaped:IsA("RemoteEvent") then
        reEscaped.OnClientEvent:Connect(function(id)
            if id then BloomManager.TrackedButterflies[id] = nil end
        end)
    end
end)

function BloomManager:IsEventActive()
    local endsAt = tonumber(workspace:GetAttribute("ButterflyBloomEndsAt"))
    local isEvent = (workspace:GetAttribute("Event_ButterflyBloom") == true)
    if isEvent then
        if endsAt then return workspace:GetServerTimeNow() < endsAt end
        return true
    end
    return false
end

function BloomManager:GetButterflyNet()
    local char = LocalPlayer.Character
    if not char then return nil end
    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    for _, item in ipairs(char:GetChildren()) do
        if item:IsA("Tool") and (item:GetAttribute("ButterflyNet") == true or tostring(item:GetAttribute("ItemType")) == "ButterflyNet" or item.Name == "Butterfly Net") then
            return item
        end
    end
    if backpack then
        for _, item in ipairs(backpack:GetChildren()) do
            if item:IsA("Tool") and (item:GetAttribute("ButterflyNet") == true or tostring(item:GetAttribute("ItemType")) == "ButterflyNet" or item.Name == "Butterfly Net") then
                return item
            end
        end
    end
    return nil
end

function BloomManager:EnsureNetEquipped()
    local tool = self:GetButterflyNet()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if tool and char and hum then
        if tool.Parent ~= char then
            pcall(function() hum:EquipTool(tool) end)
        end
        return tool
    end
    if Remotes.ClaimNet then
        pcall(function() Remotes.ClaimNet:InvokeServer() end)
        task.wait(0.2)
        local claimed = self:GetButterflyNet()
        if claimed and char and hum and claimed.Parent ~= char then
            pcall(function() hum:EquipTool(claimed) end)
        end
        return claimed
    end
    return nil
end

function BloomManager:GetGroundPosition(targetPos)
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    local filter = {}
    local char = LocalPlayer.Character
    if char then table.insert(filter, char) end
    local swarm = Services.Workspace:FindFirstChild("ButterflyBloomSwarm")
    if swarm then table.insert(filter, swarm) end
    rayParams.FilterDescendantsInstances = filter

    local hit = Services.Workspace:Raycast(targetPos + Vector3.new(0, 25, 0), Vector3.new(0, -120, 0), rayParams)
    local _, _, hum = getAliveRig()
    local hipHeight = (hum and hum.HipHeight) or 2
    if hit then
        return Vector3.new(targetPos.X, hit.Position.Y + hipHeight + 1, targetPos.Z)
    end
    return targetPos
end

function BloomManager:GetLiveButterflies()
    local list = {}
    local swarm = Services.Workspace:FindFirstChild("ButterflyBloomSwarm")
    if swarm then
        for _, b in ipairs(swarm:GetChildren()) do
            if b:IsA("Model") or b:IsA("BasePart") then
                table.insert(list, b)
            end
        end
    end
    if #list == 0 then
        for id, data in pairs(self.TrackedButterflies) do
            if data and data.Position then
                table.insert(list, data)
            end
        end
    end
    return list
end

function BloomManager:HasWork()
    if isMapClosed() then return false end
    if SAECfg.autoCatchButterfly and self:IsEventActive() then
        return true
    end
    if SAECfg.autoWispQuest and self:HasWispWork() then
        return true
    end
    if (SAECfg.autoTradeUp or SAECfg.autoCraftEssence) and self:HasMachineWork() then
        return true
    end
    return false
end

local function getWispTargetPosition(kind)
    local world = Services.Workspace:FindFirstChild("World") or Services.Workspace:FindFirstChild("__OBJECTS") or Services.Workspace
    local build = world:FindFirstChild("Build") or Services.Workspace:FindFirstChild("Build")

    if kind == "WispSpawn" then
        local p = build and build:FindFirstChild("EnchantedForestZone") and build.EnchantedForestZone:FindFirstChild("WispSpawn")
        if not p then p = Services.Workspace:FindFirstChild("WispSpawn", true) end
        if p then
            return (p:IsA("BasePart") and p.Position) or (p:IsA("Model") and p:GetPivot().Position) or (p:IsA("Attachment") and p.WorldPosition)
        end
    elseif kind == "WispAnchor" then
        local p = build and build:FindFirstChild("EnchantedForestZone")
        local anchor = p and p:FindFirstChild("Zone13Props") and p.Zone13Props:FindFirstChild("EnchantedTree") and p.Zone13Props.EnchantedTree:FindFirstChild("WispAnchor")
        if not anchor and p then anchor = p:FindFirstChild("WispAnchor") end
        if not anchor then anchor = Services.Workspace:FindFirstChild("WispAnchor", true) end
        if anchor then
            return (anchor:IsA("BasePart") and anchor.Position) or (anchor:IsA("Model") and anchor:GetPivot().Position) or (anchor:IsA("Attachment") and anchor.WorldPosition)
        end
    end
    return nil
end

function BloomManager:StepTowards(targetPos, maxDuration)
    local _, root, hum = getAliveRig()
    if not root or not hum then return false end

    pcall(function() LocalPlayer:RequestStreamAroundAsync(targetPos) end)
    local deadline = os.clock() + (maxDuration or 10.0)

    while os.clock() < deadline do
        local _, curRoot, curHum = getAliveRig()
        if not curRoot or not curHum then return false end

        local horizDiff = Vector3.new(targetPos.X - curRoot.Position.X, 0, targetPos.Z - curRoot.Position.Z)
        local dist = horizDiff.Magnitude
        if dist <= 6 then
            return true
        end

        if dist > 35 then
            -- Smooth horizontal waypoint stepping (matching hot.lua stepTo)
            local speed = tonumber(SAECfg.butterflySpeed) or 320
            local stepSize = math.clamp(speed * 0.1, 15, 45)
            local stepTarget = curRoot.Position + horizDiff.Unit * math.min(dist, stepSize)

            -- Raycast to align with ground altitude
            local ground = self:GetGroundPosition(stepTarget)
            curRoot.CFrame = CFrame.new(Vector3.new(stepTarget.X, ground.Y, stepTarget.Z))
            -- Preserve gravity / zero horizontal velocity
            curRoot.AssemblyLinearVelocity = Vector3.new(0, math.clamp(curRoot.AssemblyLinearVelocity.Y, -50, 50), 0)
            task.wait(0.08)
        else
            -- Close proximity: walk with Humanoid:MoveTo for natural arrival
            curHum:MoveTo(targetPos)
            task.wait(0.15)
        end
    end

    local _, endRoot = getAliveRig()
    return endRoot and (targetPos - endRoot.Position).Magnitude <= 10
end

function BloomManager:HandleFusery(quest)
    local save = getSaveData()
    if not save then return end

    local finishRevealRemote = getRemote("RF/Fusery/FinishReveal")
    if save.FusionLocked then
        if type(save.FusionEggReward) == "table" and finishRevealRemote then
            pcall(function() finishRevealRemote:InvokeServer() end)
        end
        return
    end

    local areaId = type(quest.Match) == "table" and quest.Match.AreaId
    local areaConfigs = Services.ReplicatedStorage:FindFirstChild("Data") and Services.ReplicatedStorage.Data:FindFirstChild("Areas") and Services.ReplicatedStorage.Data.Areas:FindFirstChild("Configs")
    local dropCategories = {}
    if areaConfigs and areaId then
        local cfgMod = areaConfigs:FindFirstChild(tostring(areaId))
        if cfgMod and cfgMod:IsA("ModuleScript") then
            local ok, cfg = pcall(require, cfgMod)
            if ok and cfg and type(cfg.DropTable) == "table" then
                for _, row in ipairs(cfg.DropTable) do
                    local cat = row[1] or row.Category
                    if cat then dropCategories[tostring(cat)] = true end
                end
            end
        end
    end

    local readyPets = {}
    if type(save.Inventory) == "table" then
        for petUid, petData in pairs(save.Inventory) do
            if type(petData) == "table" and not petData.IsFavorite and not petData.InFuse then
                local cat = tostring(petData.AssetCategory)
                if dropCategories[cat] or not areaId then
                    table.insert(readyPets, petUid)
                    if #readyPets >= 3 then break end
                end
            end
        end
    end

    if #readyPets >= 3 then
        local ejectRemote = getRemote("RF/Fusery/EjectPet")
        local briefingRemote = getRemote("RF/Fusery/ConfirmBriefing")
        local loadRemote = getRemote("RF/Fusery/LoadPet")
        local fuseRemote = getRemote("RF/Fusery/BeginFuse")

        local fusionSlots = (type(save.FusionSlots) == "table" and save.FusionSlots) or {}
        local readyMap = { [readyPets[1]] = true, [readyPets[2]] = true, [readyPets[3]] = true }
        local loadedMap = {}

        for _, slotPet in ipairs(fusionSlots) do
            if readyMap[slotPet] then
                loadedMap[slotPet] = true
            elseif ejectRemote then
                pcall(function() ejectRemote:InvokeServer(slotPet) end)
                task.wait(0.2)
            end
        end

        if save.FusionInfoAcknowledged == false and briefingRemote then
            pcall(function() briefingRemote:InvokeServer() end)
            task.wait(0.2)
        end

        for _, pUid in ipairs(readyPets) do
            if not loadedMap[pUid] and loadRemote then
                pcall(function() loadRemote:InvokeServer(pUid) end)
                task.wait(0.2)
            end
        end

        if fuseRemote then
            pcall(function() fuseRemote:InvokeServer() end)
            task.wait(0.3)
        end
    end
end

function BloomManager:HasWispWork()
    if isMapClosed() then return false end
    if os.clock() - self.LastWispAction < 2.0 then return false end
    if os.clock() - self.LastWispFailure < 15.0 then return false end

    local save = getSaveData()
    local wispComp = save and save.WispCompanion
    if type(wispComp) ~= "table" then return false end
    if wispComp.Unlocked == true then return false end

    local wispData = GameModules:Get("Wisp")
    local reqSpeed = (wispData and tonumber(wispData.RequiredSpeedPower)) or 50000000000
    local stageCount = (wispData and tonumber(wispData.StageCount)) or 4

    if not wispComp.Accepted then
        if (tonumber(save.SpeedPower) or 0) < reqSpeed then return false end
        local build = Services.Workspace:FindFirstChild("Build")
        if not (build and build:GetAttribute("EnchantedForestZoneRevealed") == true) then return false end
        return true
    end

    local stage = tonumber(wispComp.Stage) or 1
    if stage >= stageCount then
        return true
    end

    local quest = wispData and wispData.List and wispData.List[stage]
    if quest then
        local isClaimed = type(wispComp.Claimed) == "table" and wispComp.Claimed[quest.Id]
        local progress = type(wispComp.Progress) == "table" and tonumber(wispComp.Progress[quest.Id]) or 0
        local target = tonumber(quest.Target) or 1
        if not isClaimed and progress >= target then
            return true
        end

        if quest.Event == "PetFused" then
            if save.FusionLocked then return true end
            local count = 0
            if type(save.Inventory) == "table" then
                for _, pet in pairs(save.Inventory) do
                    if type(pet) == "table" and not pet.IsFavorite and not pet.InFuse then
                        count = count + 1
                    end
                end
            end
            if count >= 3 then return true end
        end
    end

    return false
end

function BloomManager:ProcessWisp()
    local save = getSaveData()
    local wispComp = save and save.WispCompanion
    if type(wispComp) ~= "table" or wispComp.Unlocked == true then return end

    local remote = getRemote("RF/WispCompanion/Request")
    if not remote then return end

    local wispData = GameModules:Get("Wisp")
    local reqSpeed = (wispData and tonumber(wispData.RequiredSpeedPower)) or 50000000000
    local stageCount = (wispData and tonumber(wispData.StageCount)) or 4

    -- 1. Unaccepted Quest -> Meet Wisp at WispSpawn
    if not wispComp.Accepted then
        if (tonumber(save.SpeedPower) or 0) < reqSpeed then
            self.LastWispFailure = os.clock()
            return
        end
        local build = Services.Workspace:FindFirstChild("Build")
        if not (build and build:GetAttribute("EnchantedForestZoneRevealed") == true) then
            self.LastWispFailure = os.clock()
            return
        end

        local spawnPos = getWispTargetPosition("WispSpawn")
        if not spawnPos then
            self.LastWispFailure = os.clock()
            return
        end

        if self:StepTowards(spawnPos, 12.0) then
            task.wait(0.5)
            local ok = pcall(function() remote:InvokeServer("Accept") end)
            if ok then
                self.LastWispAction = os.clock()
            else
                self.LastWispFailure = os.clock()
            end
        else
            self.LastWispFailure = os.clock()
        end
        return
    end

    local stage = tonumber(wispComp.Stage) or 1
    local quest = wispData and wispData.List and wispData.List[stage]

    -- 2. Stage Objective Completed -> Claim Reward
    if quest then
        local isClaimed = type(wispComp.Claimed) == "table" and wispComp.Claimed[quest.Id]
        local progress = type(wispComp.Progress) == "table" and tonumber(wispComp.Progress[quest.Id]) or 0
        local target = tonumber(quest.Target) or 1

        if not isClaimed and progress >= target then
            local ok = pcall(function() remote:InvokeServer("Claim", quest.Id) end)
            if ok then
                self.LastWispAction = os.clock()
            else
                self.LastWispFailure = os.clock()
            end
            return
        end
    end

    -- 3. All Stages Complete -> Return Wisp to Outdoor WispAnchor
    if stage >= stageCount then
        if not wispComp.Returning then
            pcall(function() remote:InvokeServer("BeginReturn") end)
            task.wait(0.3)
        end

        local anchorPos = getWispTargetPosition("WispAnchor")
        if not anchorPos then
            self.LastWispFailure = os.clock()
            return
        end

        if self:StepTowards(anchorPos, 12.0) then
            task.wait(0.5)
            local ok = pcall(function() remote:InvokeServer("Return") end)
            if ok then
                self.LastWispAction = os.clock()
            else
                self.LastWispFailure = os.clock()
            end
        else
            self.LastWispFailure = os.clock()
        end
        return
    end

    -- 4. In-Progress Pet Fusing
    if quest and quest.Event == "PetFused" then
        self:HandleFusery(quest)
        self.LastWispAction = os.clock()
    end
end

function BloomManager:HasMachineWork()
    local save = getSaveData()
    local counts = (save and type(save.Butterflies) == "table" and save.Butterflies.Counts) or {}
    if SAECfg.autoCraftEssence then
        local canCraft = true
        for k, req in pairs(self.EssenceCost) do
            if (counts[k] or 0) < req then canCraft = false break end
        end
        if canCraft then return true end
    end
    if SAECfg.autoTradeUp then
        for _, tier in ipairs(self.TradeTiers) do
            if (counts[tier] or 0) >= (self.CostMap[tier] or 10) then
                return true
            end
        end
    end
    return false
end

function BloomManager:EnterEnchantedTree()
    if LocalPlayer:GetAttribute("InEnchantedTree") == true then return true end
    local world = Services.Workspace:FindFirstChild("World") or Services.Workspace
    local enterTrigger = world:FindFirstChild("EnchantedTreeEntrance", true) or world:FindFirstChild("EnterTrigger", true)
    local prompt = enterTrigger and enterTrigger:FindFirstChildWhichIsA("ProximityPrompt", true)
    if prompt and prompt.Parent then
        local tPos = prompt.Parent:IsA("BasePart") and prompt.Parent.Position or prompt.Parent:GetPivot().Position
        local _, root, hum = getAliveRig()
        if root then
            root.CFrame = CFrame.new(tPos + Vector3.new(0, 2, -4))
            root.AssemblyLinearVelocity = Vector3.zero
            task.wait(0.2)
            UniversalCompat.FireProximityPrompt(prompt)
            local timeout = os.clock() + 4.0
            while os.clock() < timeout do
                if LocalPlayer:GetAttribute("InEnchantedTree") == true then return true end
                task.wait(0.1)
            end
        end
    end
    return LocalPlayer:GetAttribute("InEnchantedTree") == true
end

function BloomManager:LeaveEnchantedTree()
    if LocalPlayer:GetAttribute("InEnchantedTree") ~= true then return true end
    local interior = Services.Workspace:FindFirstChild("EnchantedTreeInterior", true)
    local exitPart = interior and interior:FindFirstChild("ExitTrigger", true)
    if exitPart and exitPart:IsA("BasePart") then
        local _, root = getAliveRig()
        if root then
            root.CFrame = exitPart.CFrame
            root.AssemblyLinearVelocity = Vector3.zero
            UniversalCompat.FireTouch(root, exitPart)
            local prompt = exitPart:FindFirstChildWhichIsA("ProximityPrompt")
            if prompt then UniversalCompat.FireProximityPrompt(prompt) end
            local timeout = os.clock() + 3.0
            while os.clock() < timeout do
                if LocalPlayer:GetAttribute("InEnchantedTree") ~= true then return true end
                task.wait(0.1)
            end
        end
    end
    return true
end

function BloomManager:Process()
    if State.isStealingActive or isHoldingEgg() then return end
    self.IsBusy = true

    -- 1. Catch Butterflies
    if SAECfg.autoCatchButterfly and self:IsEventActive() then
        self:EnsureNetEquipped()
        local _, root, hum = getAliveRig()
        if root and hum then
            local mode = SAECfg.bloomCatchMode or "Stand"
            local butterflies = self:GetLiveButterflies()

            if mode == "Stand" then
                -- Safely stand at Bloom center, swing at butterflies in NetReach (14 studs)
                local distToCenter = (root.Position - self.CenterPosition).Magnitude
                if distToCenter > 12 then
                    local groundCenter = self:GetGroundPosition(self.CenterPosition)
                    root.CFrame = CFrame.new(groundCenter)
                    root.AssemblyLinearVelocity = Vector3.zero
                    task.wait(0.2)
                end

                for _, b in ipairs(butterflies) do
                    local bPos = (typeof(b.Position) == "Vector3" and b.Position) or (b:IsA("BasePart") and b.Position) or (b:IsA("Model") and b:GetPivot().Position)
                    if bPos and (bPos - root.Position).Magnitude <= (self.NetReach + 4) then
                        local tool = self:EnsureNetEquipped()
                        if tool then pcall(function() tool:Activate() end) end
                        task.wait(0.1)
                    end
                end
            else
                -- Chase mode: smooth ground navigation to nearest or rarest butterfly
                local bestB = nil
                local bestDist = math.huge
                for _, b in ipairs(butterflies) do
                    local bPos = (typeof(b.Position) == "Vector3" and b.Position) or (b:IsA("BasePart") and b.Position) or (b:IsA("Model") and b:GetPivot().Position)
                    if bPos then
                        local d = (bPos - root.Position).Magnitude
                        if d < bestDist and d <= 250 then
                            bestDist = d
                            bestB = b
                        end
                    end
                end

                if bestB then
                    local bPos = (typeof(bestB.Position) == "Vector3" and bestB.Position) or (bestB:IsA("BasePart") and bestB.Position) or (bestB:GetPivot().Position)
                    local groundPos = self:GetGroundPosition(bPos)
                    local speed = tonumber(SAECfg.butterflySpeed) or 320
                    local dir = (groundPos - root.Position)
                    if dir.Magnitude > 6 then
                        root.CFrame = CFrame.new(root.Position + dir.Unit * math.min(dir.Magnitude, speed * 0.05))
                    end
                    local tool = self:EnsureNetEquipped()
                    if tool and (bPos - root.Position).Magnitude <= self.NetReach then
                        pcall(function() tool:Activate() end)
                    end
                end
            end
        end
    end

    -- 2. Wisp Quests & Progression (hot.lua event-gated architecture)
    if SAECfg.autoWispQuest and self:HasWispWork() then
        self:ProcessWisp()
    end

    -- 3. In-Tree Machine Trade Up & Essence Crafting
    if (SAECfg.autoTradeUp or SAECfg.autoCraftEssence) and self:HasMachineWork() then
        if os.clock() - self.LastTradeCraft >= 2.0 then
            self.LastTradeCraft = os.clock()
            if self:EnterEnchantedTree() then
                local tradeRemote = getRemote("RF/Butterflies/AskTradeUp")
                local craftRemote = getRemote("RF/Butterflies/AskCraftEssence")

                if SAECfg.autoTradeUp and tradeRemote then
                    local save = getSaveData()
                    local counts = (save and type(save.Butterflies) == "table" and save.Butterflies.Counts) or {}
                    for _, tier in ipairs(self.TradeTiers) do
                        local req = self.CostMap[tier] or 10
                        if (counts[tier] or 0) >= req then
                            pcall(function() tradeRemote:InvokeServer("ButterflyMachine", tier) end)
                            task.wait(0.2)
                        end
                    end
                end

                if SAECfg.autoCraftEssence and craftRemote then
                    pcall(function() craftRemote:InvokeServer("MutationShrine") end)
                    task.wait(0.2)
                end

                self:LeaveEnchantedTree()
            end
        end
    end

    self.IsBusy = false
end

-- ==============================================================================
-- [ UFO EVENT MANAGER (hot.lua reference implementation) ]
-- ==============================================================================
UFOManager = {
    IsBusy = false,
    State = {
        st = {},
        sus = {},
        eggs = 0,
        no = 0,
        left = nil
    },
    Codes = { "4827", "0327" },
    PipeValueMap = { Straight = 5, Elbow = 3, Cross = 15 },
    PipeDirs = {
        { 1, -1, 0, 4 },
        { 2, 0, 1, 8 },
        { 4, 1, 0, 1 },
        { 8, 0, -1, 2 }
    }
}

pcall(function()
    local reState = getRemote("RE/UFOSightings/State")
    if reState and reState:IsA("RemoteEvent") then
        reState.OnClientEvent:Connect(function(st)
            if type(st) == "table" then
                UFOManager.State.st = st
                UFOManager.State.sus = {}
                for _, uid in ipairs(st.Suspicious or {}) do
                    UFOManager.State.sus[uid] = true
                end
            end
        end)
    end
end)

function UFOManager:FetchState()
    local fetchRemote = getRemote("RF/UFOSightings/Fetch")
    if fetchRemote and fetchRemote:IsA("RemoteFunction") then
        local ok, st = pcall(function() return fetchRemote:InvokeServer() end)
        if ok and type(st) == "table" then
            self.State.st = st
            self.State.sus = {}
            for _, uid in ipairs(st.Suspicious or {}) do
                self.State.sus[uid] = true
            end
            return st
        end
    end
    return nil
end

function UFOManager:GetUfoPosition()
    local ufo = self.State.st and self.State.st.Ufo
    if not ufo then return nil end
    if typeof(ufo) == "Instance" then
        if ufo:IsA("Model") then
            return ufo:GetPivot().Position
        elseif ufo:IsA("BasePart") then
            return ufo.Position
        end
    elseif typeof(ufo) == "Vector3" then
        return ufo
    end
    return nil
end

task.spawn(function()
    task.wait(1.0)
    pcall(function() UFOManager:FetchState() end)
end)

function UFOManager:RotateMask(mask, steps)
    for i = 1, steps do
        mask = bit32.band(bit32.bor(bit32.lshift(mask, 1), bit32.rshift(mask, 3)), 15)
    end
    return mask
end

function UFOManager:SolvePipePuzzle(seed)
    local puzzleMod = Services.ReplicatedStorage:FindFirstChild("Shared") and Services.ReplicatedStorage.Shared:FindFirstChild("Modules") and Services.ReplicatedStorage.Shared.Modules:FindFirstChild("UFOSightingsPipePuzzle")
    if not puzzleMod then return nil end
    local ok, puzzleLib = pcall(require, puzzleMod)
    if not ok or not puzzleLib or typeof(puzzleLib.Generate) ~= "function" then return nil end

    local grid = puzzleLib.Generate(seed)
    local visited = {}
    local rotations = {}

    for r = 1, 5 do
        for c = 1, 5 do
            rotations[((r - 1) * 5) + c] = grid[r][c].Rotation
        end
    end

    local function dfs(r, c, enterBit)
        local idx = ((r - 1) * 5) + c
        visited[idx] = true

        for rot = 0, 3 do
            local basePiece = grid[r][c].Piece
            local pieceMask = self.PipeValueMap[basePiece] or 5
            local rotated = self:RotateMask(pieceMask, rot)

            if bit32.band(rotated, enterBit) ~= 0 then
                rotations[idx] = rot
                if r == 4 and c == 5 and bit32.band(rotated, 2) ~= 0 then
                    return true
                end

                for _, dirData in ipairs(self.PipeDirs) do
                    local outBit, dr, dc, oppBit = dirData[1], dirData[2], dirData[3], dirData[4]
                    if outBit ~= enterBit and bit32.band(rotated, outBit) ~= 0 then
                        local nr, nc = r + dr, c + dc
                        if nr >= 1 and nr <= 5 and nc >= 1 and nc <= 5 then
                            local nIdx = ((nr - 1) * 5) + nc
                            if not visited[nIdx] then
                                if dfs(nr, nc, oppBit) then return true end
                            end
                        end
                    end
                end
            end
        end

        visited[idx] = nil
        return false
    end

    if dfs(2, 1, 8) then
        return rotations
    end
    return nil
end

function UFOManager:IsInRareUFO()
    local interior = self.State.st and self.State.st.Interior
    if interior and (tonumber(interior.EndsAt) or 0) > 0 then return true end
    local rareModel = Services.Workspace:FindFirstChild("RareUFOInterior")
    return rareModel ~= nil
end

function UFOManager:HasWork()
    local anyUfo = SAECfg.autoUFO or SAECfg.ufoRocks or SAECfg.ufoTrade or SAECfg.ufoRare
    if not anyUfo then return nil end
    local st = self.State.st or {}

    -- Strict hot.lua event gate (lines 20295-20330): if UFO event is not available or locked, do NOTHING
    if not st.Available then return nil end
    if st.SpeedLocked or st.Tutorial then return nil end
    if State.isStealingActive or isHoldingEgg() then return nil end

    if self:IsInRareUFO() then return "inside" end
    if os.clock() < (self.State.no or 0) then return nil end
    if isMapClosed() then return nil end

    if SAECfg.autoUFO then
        if not st.Unlocked then return "repair" end
        if st.Reward then return "reward" end
    end
    if SAECfg.ufoRocks and st.Rocks and st.Rocks.List and #st.Rocks.List > 0 then return "rocks" end
    if SAECfg.ufoTrade and (st.SpaceRocks or 0) >= (st.RockCost or math.huge) then return "trade" end
    if SAECfg.ufoRare and st.Event and st.Event.Variant == "Rare" and st.Decoded and st.Event.Id ~= self.State.left then
        return "board"
    end
    if SAECfg.autoUFO then
        if st.Event and st.Required and not st.Decoded and not st.Complete then return "decode" end
        if st.Event and st.Decoded and not st.Complete and st.Event.Variant ~= "Rare" then return "hold" end
    end
    return nil
end

function UFOManager:IsUfoEgg(eggRecord, uid)
    if not SAECfg.autoUFO then return false end
    local st = self.State.st
    if not (st and st.Available and st.Event and st.Decoded and not st.Complete and st.Event.Variant ~= "Rare") then
        return false
    end
    if uid and self.State.sus[uid] then return true end
    if next(self.State.sus) == nil and eggRecord then
        local area = eggRecord.AreaId or (eggRecord.Record and eggRecord.Record.AreaId)
        if tostring(area) == tostring(st.Biome) then return true end
    end
    return false
end

function UFOManager:Process()
    local work = self:HasWork()
    if not work then return end
    local _, root, hum = getAliveRig()
    if not root or not hum then return end
    self.IsBusy = true

    -- 1. REPAIR (NPC talk + 5x5 Pipe Puzzle with direct return unpacking)
    if work == "repair" then
        local camp = Services.Workspace:FindFirstChild("UFOSightingsCamp")
        local repairSuccess = false
        if camp then
            if not self.State.st.MetChaser then
                local chaser = camp:FindFirstChild("AlienChaser")
                local cRoot = chaser and chaser:FindFirstChild("HumanoidRootPart")
                if cRoot then
                    root.CFrame = CFrame.new(cRoot.Position + Vector3.new(0, 2, -4))
                    root.AssemblyLinearVelocity = Vector3.zero
                    task.wait(0.3)
                    invokeRemote("RF/UFOSightings/Talk")
                    self:FetchState()
                end
            end

            local repairPoint = camp:FindFirstChild("Root") and camp.Root:FindFirstChild("RepairPoint")
            local rPos = repairPoint and (repairPoint:IsA("Attachment") and repairPoint.WorldPosition or repairPoint.Position)
            if rPos then
                root.CFrame = CFrame.new(rPos + Vector3.new(0, 2, 0))
                root.AssemblyLinearVelocity = Vector3.zero
                task.wait(0.2)
                local ok, success, puzzleData = invokeRemote("RF/UFOSightings/Repair", "Begin")

                if ok and success and type(puzzleData) == "table" and puzzleData.Seed then
                    local solvedRotations = self:SolvePipePuzzle(puzzleData.Seed)
                    if solvedRotations then
                        task.wait(3.4)
                        invokeRemote("RF/UFOSightings/Repair", "Finish", { Id = puzzleData.Id, Rotations = solvedRotations })
                        self:FetchState()
                        repairSuccess = true
                    end
                end
            end
        end
        -- Back off 60s if repair was not ready or failed (matching hot.lua line 21045)
        if not repairSuccess then
            self.State.no = os.clock() + 60
        end

    -- 2. DECODE (Equip signal decoder, locate UFO with preserved gravity & runway alignment)
    elseif work == "decode" then
        local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
        local function getDecoder()
            for _, t in ipairs(root.Parent:GetChildren()) do
                if t:IsA("Tool") and t:GetAttribute("UFOSignalDecoder") == true then return t end
            end
            if backpack then
                for _, t in ipairs(backpack:GetChildren()) do
                    if t:IsA("Tool") and t:GetAttribute("UFOSignalDecoder") == true then return t end
                end
            end
            return nil
        end

        local decoder = getDecoder()
        if decoder and hum then
            pcall(function() hum:EquipTool(decoder) end)
            local timeout = os.clock() + 60.0
            local bestSignal = 0
            local bestX = root.Position.X
            local dir = 1
            local nextEquipCheck = os.clock() + 0.5

            while os.clock() < timeout do
                if not self.State.st.Event or self.State.st.Decoded then break end

                -- Re-equip check every 0.5s (matching hot.lua line 20706-20714)
                if os.clock() >= nextEquipCheck then
                    nextEquipCheck = os.clock() + 0.5
                    local curDecoder = getDecoder()
                    if curDecoder and curDecoder.Parent ~= root.Parent then
                        pcall(function() hum:EquipTool(curDecoder) end)
                    end
                end

                local signal = tonumber(self.State.st.Signal) or 0
                local curX = root.Position.X
                if signal > bestSignal then
                    bestSignal = signal
                    bestX = curX
                end

                if curX > 6950 and dir > 0 then
                    dir = -1
                elseif curX < 650 and dir < 0 then
                    dir = 1
                end

                local speed = (signal < 2 and 180) or 80
                local targetVelX = dir * speed

                -- Peak-overshoot tracking and direction reversal matching hot.lua lines 20726-20736
                if bestSignal >= 4 then
                    targetVelX = math.clamp((bestX - curX) * 5, -60, 60)
                else
                    if signal < bestSignal then
                        if math.abs(bestX - curX) < 20 then
                            bestSignal = signal
                            dir = -dir
                        else
                            targetVelX = math.sign(bestX - curX) * math.min(speed, 120)
                        end
                    end
                end

                -- Preserves AssemblyLinearVelocity.Y so Roblox gravity acts naturally (NO FLOATING!)
                -- Actively steers character along runway at Z = -365 (matching hot.lua line 20735)
                root.AssemblyLinearVelocity = Vector3.new(
                    targetVelX,
                    root.AssemblyLinearVelocity.Y,
                    math.clamp((-365 - root.Position.Z) * 5, -50, 50)
                )
                task.wait(0.05)
            end
            root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
            pcall(function() hum:UnequipTools() end)
            self:FetchState()
        end

    -- 3. BOARD RARE UFO MOTHERSHIP
    elseif work == "board" then
        local uPos = self:GetUfoPosition()
        if uPos then
            local targetPos = uPos - Vector3.new(0, 85, 0)
            -- Smooth approach over up to 2 seconds to avoid raw CFrame rubberbanding
            local approachTimeout = os.clock() + 2.0
            while os.clock() < approachTimeout and not self:IsInRareUFO() do
                local diff = targetPos - root.Position
                if diff.Magnitude <= 8 then break end
                root.CFrame = CFrame.new(root.Position + diff.Unit * math.min(diff.Magnitude, 30))
                root.AssemblyLinearVelocity = Vector3.zero
                task.wait(0.08)
            end
            root.CFrame = CFrame.new(targetPos)
            root.AssemblyLinearVelocity = Vector3.zero

            local timeout = os.clock() + 8.0
            while os.clock() < timeout and not self:IsInRareUFO() do
                task.wait(0.1)
            end
        end

    -- 4. INSIDE RARE UFO (Smash capsules, crack keypad 4827/0327, claim staff, exit)
    elseif work == "inside" then
        local rareInterior = Services.Workspace:FindFirstChild("RareUFOInterior")
        local capsules = rareInterior and rareInterior:FindFirstChild("Interactables") and rareInterior.Interactables:FindFirstChild("Capsules")

        -- Smash capsules with equipped melee bat weapon
        local function getWeapon()
            for _, t in ipairs(root.Parent:GetChildren()) do
                if t:IsA("Tool") and t.Name ~= "UFOSignalDecoder" and t.Name ~= "Butterfly Net" then return t end
            end
            local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
            if bp then
                for _, t in ipairs(bp:GetChildren()) do
                    if t:IsA("Tool") and t.Name ~= "UFOSignalDecoder" and t.Name ~= "Butterfly Net" then return t end
                end
            end
            return nil
        end

        local weapon = getWeapon()
        if weapon and hum and weapon.Parent ~= root.Parent then
            pcall(function() hum:EquipTool(weapon) end)
        end

        if capsules then
            for _, cap in ipairs(capsules:GetChildren()) do
                if cap:IsA("Model") and not (self.State.st.Interior and self.State.st.Interior.Broken and table.find(self.State.st.Interior.Broken, cap.Name)) then
                    -- Collect rocks inside interior (matching hot.lua line 20839)
                    local intRocks = self.State.st.Rocks
                    if intRocks and intRocks.List then
                        for _, r in ipairs(intRocks.List) do
                            pcall(function() fireRemote("RE/UFOSightings/CollectRock", intRocks.Id, r.Index) end)
                        end
                    end

                    local capPos = cap:GetPivot().Position
                    root.CFrame = CFrame.new(capPos + Vector3.new(0, 1, 3))
                    root.AssemblyLinearVelocity = Vector3.zero
                    if weapon then
                        if weapon.Parent ~= root.Parent then pcall(function() hum:EquipTool(weapon) end) end
                        pcall(function() weapon:Activate() end)
                    end
                    task.wait(0.4)
                end
            end
        end

        -- Keypad & Vault Code
        local vault = rareInterior and rareInterior:FindFirstChild("Interactables") and rareInterior.Interactables:FindFirstChild("Vault")
        if vault and self.State.st.Interior and not self.State.st.Interior.VaultOpen then
            local keypad = vault:FindFirstChild("Keypad", true)
            if keypad then
                root.CFrame = CFrame.new(keypad.Position + Vector3.new(0, 0, 3))
                root.AssemblyLinearVelocity = Vector3.zero
                task.wait(0.3)
                for _, codeStr in ipairs(self.Codes) do
                    local ok, success = invokeRemote("RF/UFOSightings/VaultCode", codeStr)
                    if ok and success == true then break end
                    task.wait(0.3)
                end
                task.wait(1.5)
                self:FetchState()
            end
        end

        -- Claim Alien Staff
        local alienStaff = vault and vault:FindFirstChild("AlienStaff")
        local staffRoot = alienStaff and alienStaff:FindFirstChild("Root")
        if staffRoot and self.State.st.Interior and self.State.st.Interior.VaultOpen and not self.State.st.Interior.VaultClaimed then
            root.CFrame = CFrame.new(staffRoot.Position + Vector3.new(0, 1, 0))
            root.AssemblyLinearVelocity = Vector3.zero
            task.wait(0.3)
            invokeRemote("RF/UFOSightings/VaultClaim")
            task.wait(0.5)
            self:FetchState()
        end

        -- Exit Rare UFO
        local leavePart = rareInterior and rareInterior:FindFirstChild("LeavePart")
        if leavePart then
            root.CFrame = CFrame.new(leavePart.Position)
            root.AssemblyLinearVelocity = Vector3.zero
            local prompt = leavePart:FindFirstChild("LeaveUFO") or leavePart:FindFirstChildWhichIsA("ProximityPrompt", true)
            if prompt then
                pcall(function()
                    prompt.HoldDuration = 0
                    UniversalCompat.FireProximityPrompt(prompt)
                end)
            end
            local exitWait = os.clock() + 5.0
            while os.clock() < exitWait and self:IsInRareUFO() do
                task.wait(0.2)
            end
        end
        self.State.left = self.State.st.Event and self.State.st.Event.Id
        self:FetchState()

    -- 5. ROCKS (Collect space rocks with distance check)
    elseif work == "rocks" then
        local rocks = self.State.st.Rocks
        if rocks and rocks.List and #rocks.List > 0 then
            for _, rock in ipairs(rocks.List) do
                if rock and rock.Position then
                    local dist = (root.Position - rock.Position).Magnitude
                    if dist > 20 then
                        root.CFrame = CFrame.new(rock.Position + Vector3.new(0, 2, 0))
                        root.AssemblyLinearVelocity = Vector3.zero
                        task.wait(0.08)
                    end
                    pcall(function() fireRemote("RE/UFOSightings/CollectRock", rocks.Id, rock.Index) end)
                    task.wait(0.12)
                end
            end
            task.wait(0.3)
            self:FetchState()
        end

    -- 6. TRADE (Trade space rocks at Alien Camp - PRESERVED 100%)
    elseif work == "trade" then
        local camp = Services.Workspace:FindFirstChild("UFOSightingsCamp")
        local chaser = camp and camp:FindFirstChild("AlienChaser")
        local tradePoint = chaser and chaser:FindFirstChild("HumanoidRootPart") and chaser.HumanoidRootPart:FindFirstChild("TradePoint")
        local tPos = tradePoint and (tradePoint:IsA("Attachment") and tradePoint.WorldPosition or tradePoint.Position)
        local tradeSuccess = false
        if tPos then
            root.CFrame = CFrame.new(tPos + Vector3.new(0, 2, 0))
            root.AssemblyLinearVelocity = Vector3.zero
            task.wait(0.2)
            while (self.State.st.SpaceRocks or 0) >= (self.State.st.RockCost or math.huge) do
                local ok, traded = pcall(function() return invokeRemote("RF/UFOSightings/Trade", self.State.st.RockCost) end)
                if not ok or not traded then break end
                tradeSuccess = true
                self:FetchState()
                task.wait(0.3)
            end
        end
        -- Back off 60s if trade was not ready or failed (matching hot.lua line 21045)
        if not tradeSuccess then
            self.State.no = os.clock() + 60
        end

    -- 7. REWARD (Collect decoded/event reward)
    elseif work == "reward" then
        local reward = self.State.st.Reward
        if reward and reward.Position and reward.Id then
            local dist = (root.Position - reward.Position).Magnitude
            if dist > 20 then
                root.CFrame = CFrame.new(reward.Position + Vector3.new(0, 2, 0))
                root.AssemblyLinearVelocity = Vector3.zero
                task.wait(0.15)
            end
            invokeRemote("RF/UFOSightings/Collect", reward.Id)
            self:FetchState()
        end

    -- 8. HOLD (Wait for tractor beam egg delivery without hogging character)
    elseif work == "hold" then
        root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
        local holdTimeout = os.clock() + 5.0
        while os.clock() < holdTimeout do
            local st = self.State.st
            if not (st and st.Available and st.Event and st.Decoded and not st.Complete and st.Event.Variant ~= "Rare") then
                break
            end
            task.wait(0.2)
        end
        self:FetchState()
    end

    self.IsBusy = false
end

-- [ TASK PRIORITY ARBITRATOR ]
-- ==============================================================================
PriorityManager = {
    ActiveTask = nil,
    ActiveTaskExpiresAt = 0,
    List = {
        "Auto Steal",
        "UFO Event",
        "Enchanted / Bloom Event",
        "Auto Treadmill"
    },
    TaskAliases = {
        ["Steal"] = "Auto Steal",
        ["Auto Steal"] = "Auto Steal",
        ["UFO"] = "UFO Event",
        ["Auto UFO"] = "UFO Event",
        ["UFO Event"] = "UFO Event",
        ["Bloom"] = "Enchanted / Bloom Event",
        ["Bloom Event"] = "Enchanted / Bloom Event",
        ["Enchanted"] = "Enchanted / Bloom Event",
        ["Enchanted / Bloom Event"] = "Enchanted / Bloom Event",
        ["Treadmill"] = "Auto Treadmill",
        ["Auto Treadmill"] = "Auto Treadmill"
    }
}

function PriorityManager:Initialize(savedPriorities)
    local canonicalList = {
        "Auto Steal",
        "UFO Event",
        "Enchanted / Bloom Event",
        "Auto Treadmill"
    }

    local valid = {}
    for _, name in ipairs(canonicalList) do valid[name] = true end

    if type(savedPriorities) == "table" and #savedPriorities > 0 then
        local newList = {}
        for _, rawName in ipairs(savedPriorities) do
            local name = self.TaskAliases[rawName] or rawName
            if valid[name] then
                table.insert(newList, name)
                valid[name] = nil
            end
        end
        for canonIndex, name in ipairs(canonicalList) do
            if valid[name] then
                table.insert(newList, math.min(canonIndex, #newList + 1), name)
            end
        end
        self.List = newList
    else
        self.List = canonicalList
    end
end

function PriorityManager:GetRank(taskName)
    local resolved = self.TaskAliases[taskName] or taskName
    for index, name in ipairs(self.List) do
        if name == resolved then
            return index
        end
    end
    return 999
end

function PriorityManager:IsLocked()
    if self.ActiveTask ~= nil then
        if os.clock() < self.ActiveTaskExpiresAt then
            return true
        else
            self.ActiveTask = nil
            self.ActiveTaskExpiresAt = 0
            return false
        end
    end
    return false
end

function PriorityManager:Acquire(taskName, maxDuration)
    local resolved = self.TaskAliases[taskName] or taskName
    maxDuration = maxDuration or 15.0

    if not self:IsLocked() then
        if resolved ~= "Auto Treadmill" and resolved ~= "Treadmill" then
            hopOffTreadmill()
        end
        self.ActiveTask = resolved
        self.ActiveTaskExpiresAt = os.clock() + maxDuration
        self:InvalidateCache()
        return true
    elseif self.ActiveTask == resolved then
        self.ActiveTaskExpiresAt = math.max(self.ActiveTaskExpiresAt, os.clock() + maxDuration)
        return true
    end
    return false
end

function PriorityManager:Claim(taskName)
    return self:Acquire(taskName, 15.0)
end

function PriorityManager:Release(taskName)
    local resolved = self.TaskAliases[taskName] or taskName
    if self.ActiveTask == resolved or self.ActiveTask == taskName then
        self.ActiveTask = nil
        self.ActiveTaskExpiresAt = 0
        self:InvalidateCache()
    end
end

function PriorityManager:GetTaskDimension(taskName)
    return "Normal"
end

function PriorityManager:IsTaskEnabled(taskName)
    local resolved = self.TaskAliases[taskName] or taskName
    if resolved == "Auto Steal" then
        return isStealEnabled() and not isMapClosed()
    elseif resolved == "UFO Event" then
        return (SAECfg.autoUFO == true or SAECfg.ufoRocks == true or SAECfg.ufoTrade == true or SAECfg.ufoRare == true)
    elseif resolved == "Enchanted / Bloom Event" then
        return (SAECfg.autoCatchButterfly == true or SAECfg.autoWispQuest == true or SAECfg.autoTradeUp == true or SAECfg.autoCraftEssence == true) and not isMapClosed()
    elseif resolved == "Auto Treadmill" then
        return SAECfg.autoTreadmill == true
    end
    return false
end

function PriorityManager:HasWork(taskName)
    local resolved = self.TaskAliases[taskName] or taskName

    if resolved == "Auto Steal" then
        if isMapClosed() or not isStealEnabled() then return false end
        if isNormalStealPanelTarget() then return true end
        if State.isStealingActive or isHoldingEgg() then return true end
        local best = getBestEgg and getBestEgg()
        return best ~= nil

    elseif resolved == "UFO Event" then
        return UFOManager ~= nil and UFOManager:HasWork() ~= nil

    elseif resolved == "Enchanted / Bloom Event" then
        if isMapClosed() then return false end
        return BloomManager ~= nil and BloomManager:HasWork()

    elseif resolved == "Auto Treadmill" then
        return SAECfg.autoTreadmill == true
    end

    return false
end

PriorityManager._lastTopTask = nil
PriorityManager._lastTopTaskTime = 0

function PriorityManager:InvalidateCache()
    self._lastTopTask = nil
    self._lastTopTaskTime = 0
end

function PriorityManager:GetTopWantedTask()
    -- ActiveTask mutex lock ownership
    if self:IsLocked() and self.ActiveTask then
        return self.ActiveTask
    end

    local now = os.clock()
    if self._lastTopTaskTime > 0 and (now - self._lastTopTaskTime) < 0.15 then
        return self._lastTopTask
    end

    local topTask = nil

    if isNormalStealPanelTarget() then
        topTask = "Auto Steal"
    elseif isHoldingEgg() or State.isStealingActive then
        topTask = "Auto Steal"
    else
        for _, taskName in ipairs(self.List) do
            if self:IsTaskEnabled(taskName) and self:HasWork(taskName) then
                topTask = taskName
                break
            end
        end
    end

    self._lastTopTask = topTask
    self._lastTopTaskTime = now
    return topTask
end

function PriorityManager:CanRun(taskName)
    local inRace = LocalPlayer:GetAttribute("RaceId") ~= nil
    if inRace and taskName ~= "Race" then
        return false
    end

    local resolved = self.TaskAliases[taskName] or taskName

    -- If another task holds the character lock, no other task can run
    if self:IsLocked() and self.ActiveTask ~= resolved then
        return false
    end

    local topTask = self:GetTopWantedTask()
    if not topTask then
        return false
    end

    return (resolved == topTask)
end

function PriorityManager:MoveUp(index, saveCallback)
    if index > 1 then
        local item = table.remove(self.List, index)
        table.insert(self.List, index - 1, item)
        if saveCallback then saveCallback(self.List) end
        return true
    end
    return false
end

function PriorityManager:MoveDown(index, saveCallback)
    if index < #self.List then
        local item = table.remove(self.List, index)
        table.insert(self.List, index + 1, item)
        if saveCallback then saveCallback(self.List) end
        return true
    end
    return false
end

PriorityManager:Initialize(currentSettings.TaskPriorities)

-- ==============================================================================
-- [ CENTRALIZED HEARTBEAT WORKER SCHEDULER (NON-OVERLAPPING) ]
-- ==============================================================================
local WorkerScheduler = {
    Tasks = {},
    Connection = nil,
    IsActive = true
}

function WorkerScheduler:Register(name, interval, runFn)
    local item = { Name = name, Gap = 0, Interval = interval or 0.35, Hold = 0, Running = false, Run = runFn }
    table.insert(self.Tasks, item)
    return item
end

function WorkerScheduler:Start()
    if self.IsRunningLoop then return end
    self.IsRunningLoop = true
    task.spawn(function()
        local lastPrune = 0
        while self.IsActive do
            local dt = task.wait(0.05)
            local now = os.clock()

            -- Periodic Blacklist Memory Pruning (every 30s)
            if now - lastPrune >= 30.0 then
                lastPrune = now
                if State and State.blacklistedEggs then
                    for uid, exp in pairs(State.blacklistedEggs) do
                        if now > exp then
                            State.blacklistedEggs[uid] = nil
                        end
                    end
                end
            end

            for _, t in ipairs(self.Tasks) do
                t.Gap = t.Gap + dt
                if t.Hold > 0 then
                    t.Hold = t.Hold - dt
                elseif not t.Running and t.Gap >= t.Interval then
                    t.Gap = 0
                    t.Running = true
                    task.spawn(function()
                        local ok, err = pcall(t.Run)
                        t.Running = false
                        if not ok and err then
                            t.Hold = 3
                        end
                    end)
                end
            end
        end
        self.IsRunningLoop = false
    end)
end

-- ==============================================================================
-- [ AUTOMATED UPGRADE CONTROLLERS ]
-- ==============================================================================
local function tryUpgradeTreadmill()
    if not Remotes.TierRaise or os.clock() < State.treadmillUpgradeCooldown then return end
    State.treadmillUpgradeCooldown = os.clock() + 5

    local save = getSaveData()
    local myMoney = math.max(getPlayerMoney(), tonumber(save and save.Money) or 0)

    local dataFolder = Services.ReplicatedStorage:FindFirstChild("Data")
    local treadmillsModule = dataFolder and dataFolder:FindFirstChild("Treadmills")
    if not treadmillsModule then return end

    local ok, tData = pcall(require, treadmillsModule)
    if not ok or type(tData) ~= "table" then return end

    local currentLevel = tonumber(save and save.TreadmillUpgradeLevel) or 0
    if type(tData.GetByUpgradeLevel) == "function" then
        local okNext, nextTier = pcall(tData.GetByUpgradeLevel, currentLevel + 1)
        if okNext and type(nextTier) == "table" then
            local nextId = nextTier._id
            local price = tonumber(nextTier.Price) or math.huge
            if type(nextId) == "string" and myMoney >= price then
                pcall(function() Remotes.TierRaise:InvokeServer(nextId) end)
                return
            end
        end
    end

    if type(tData.Directory) == "table" then
        local sorted = {}
        for name, cfg in pairs(tData.Directory) do
            table.insert(sorted, { Name = tostring(name), Price = tonumber(cfg.Price) or 0, Level = tonumber(cfg.UpgradeLevel) or tonumber(cfg.Level) or 0 })
        end
        table.sort(sorted, function(a, b) return a.Price < b.Price end)
        for _, item in ipairs(sorted) do
            if item.Level > currentLevel and myMoney >= item.Price then
                pcall(function() Remotes.TierRaise:InvokeServer(item.Name) end)
                break
            end
        end
    end
end

local function tryUpgradeBase()
    if not Remotes.BaseTierRaise or os.clock() < State.baseUpgradeCooldown then return end
    State.baseUpgradeCooldown = os.clock() + 5

    local dataFolder = Services.ReplicatedStorage:FindFirstChild("Data")
    local basesModule = dataFolder and dataFolder:FindFirstChild("Bases")
    if not basesModule then return end

    local ok, bData = pcall(require, basesModule)
    if not ok or type(bData) ~= "table" or type(bData.BASES) ~= "table" then return end

    local save = getSaveData()
    local currentLevel = tonumber(save and save.BaseUpgradeLevel) or 0
    local maxLevel = type(bData.GetMaxBaseLevel) == "function" and tonumber(bData.GetMaxBaseLevel()) or #bData.BASES

    if currentLevel >= maxLevel then return end

    local nextTier = bData.BASES[currentLevel + 1]
    local cost = nextTier and (tonumber(nextTier.Cost) or tonumber(nextTier.Price)) or nil
    local myMoney = math.max(getPlayerMoney(), tonumber(save and save.Money) or 0)

    if cost and myMoney >= cost then
        pcall(function() Remotes.BaseTierRaise:FireServer() end)
    end
end

-- ==============================================================================
-- [ FAST STEAL PIPELINE (TITAN / LIGHT DARK / ENCHANTED) ]
-- ==============================================================================
-- ==============================================================================
-- [ DYNAMIC SPEED IDENTIFIER ]
-- ==============================================================================
local function getPlayerCurrentSpeed()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")

    -- 1. Check live Humanoid WalkSpeed (handling ShieldManager clone if active)
    if hum and typeof(hum.WalkSpeed) == "number" and hum.WalkSpeed > 0 then
        if ShieldManager and ShieldManager.OriginalHumanoid and ShieldManager.OriginalHumanoid.Parent == nil then
            if ShieldManager.OriginalHumanoid.WalkSpeed > hum.WalkSpeed then
                return ShieldManager.OriginalHumanoid.WalkSpeed
            end
        end
        return hum.WalkSpeed
    end

    -- 2. Check Character & Player Attributes
    if char then
        for _, attrName in ipairs({"WalkSpeed", "Speed", "CurrentSpeed", "MovementSpeed"}) do
            local val = char:GetAttribute(attrName)
            if typeof(val) == "number" and val > 0 then return val end
        end
    end
    for _, attrName in ipairs({"WalkSpeed", "Speed", "CurrentSpeed", "MovementSpeed"}) do
        local val = LocalPlayer:GetAttribute(attrName)
        if typeof(val) == "number" and val > 0 then return val end
    end

    -- 3. Check leaderstats
    local lstats = LocalPlayer:FindFirstChild("leaderstats")
    if lstats then
        for _, child in ipairs(lstats:GetChildren()) do
            local lName = child.Name:lower()
            if (lName == "speed" or lName == "walkspeed") and typeof(child.Value) == "number" and child.Value > 0 then
                return child.Value
            end
        end
    end

    -- 4. Check Save module peek
    local saveMod = Services.ReplicatedStorage:FindFirstChild("Shared") and Services.ReplicatedStorage.Shared:FindFirstChild("Save")
    if saveMod and saveMod:IsA("ModuleScript") then
        local ok, mod = pcall(require, saveMod)
        if ok and type(mod) == "table" then
            local getter = type(mod.Get) == "function" and mod.Get or (type(mod.Peek) == "function" and mod.Peek)
            if getter then
                local resOk, res = pcall(getter)
                if resOk and type(res) == "table" then
                    for k, v in pairs(res) do
                        local lk = tostring(k):lower()
                        if (lk == "speed" or lk == "walkspeed") and typeof(v) == "number" and v > 0 then
                            return v
                        end
                    end
                end
            end
        end
    end

    return 16
end

local function getStandingPosition(basePos)
    local _, root, hum = getAliveRig()
    local hipHeight = hum and hum.HipHeight or 2
    local rootSizeY = root and (root.Size.Y / 2) or 1
    return Vector3.new(basePos.X, basePos.Y + hipHeight + rootSizeY, basePos.Z)
end

local function runAlongGroundSegment(targetPos, stopDist, sessionId, targetUid)
    local char, root, hum = getAliveRig()
    if not root or not hum then return false end
    stopDist = stopDist or 3.5

    local liveSpeed = getPlayerCurrentSpeed()
    setCollisions(false)
    if hum then hum.PlatformStand = false end

    local delta = Vector3.new(targetPos.X - root.Position.X, 0, targetPos.Z - root.Position.Z)
    local timeout = os.clock() + math.max(8, (delta.Magnitude / math.max(liveSpeed, 16)) + 5)
    local arrived = false
    local lastLiveCheck = 0

    local conn
    conn = Services.RunService.Heartbeat:Connect(function()
        if sessionId ~= State.currentStealSession or not isStealEnabled() or isMapClosed() then
            if conn then conn:Disconnect() conn = nil end
            return
        end

        local _, cRoot = getAliveRig()
        if not cRoot or os.clock() > timeout then
            if conn then conn:Disconnect() conn = nil end
            return
        end

        if targetUid and (os.clock() - lastLiveCheck >= 0.25) then
            lastLiveCheck = os.clock()
            if not isEggStillValid(targetUid) then
                blacklistEgg(targetUid, 15)
                if conn then conn:Disconnect() conn = nil end
                return
            end
        end

        local currentPos = cRoot.Position
        local flatDiff = Vector3.new(targetPos.X - currentPos.X, 0, targetPos.Z - currentPos.Z)
        if flatDiff.Magnitude <= stopDist then
            arrived = true
            cRoot.AssemblyLinearVelocity = Vector3.zero
            cRoot.AssemblyAngularVelocity = Vector3.zero
            if conn then conn:Disconnect() conn = nil end
            return
        end

        local curSpeed = getPlayerCurrentSpeed()
        local dir = flatDiff.Unit
        -- Pure physics velocity using player's own speed, keeping character naturally grounded
        cRoot.AssemblyLinearVelocity = Vector3.new(dir.X * curSpeed, cRoot.AssemblyLinearVelocity.Y, dir.Z * curSpeed)
        cRoot.CFrame = CFrame.new(currentPos.X, currentPos.Y, currentPos.Z) * CFrame.lookAt(Vector3.zero, dir)
    end)

    while conn and conn.Connected do
        Services.RunService.Heartbeat:Wait()
    end

    local _, fRoot = getAliveRig()
    if fRoot then
        fRoot.AssemblyLinearVelocity = Vector3.zero
        fRoot.AssemblyAngularVelocity = Vector3.zero
    end

    return arrived and (sessionId == State.currentStealSession) and isStealEnabled()
end

local function runAlongGroundToEgg(targetPos, speed, sessionId, targetUid)
    local char, root, hum = getAliveRig()
    if not root or not hum then return false end

    local currentPosInit = root.Position
    local groundY = CONFIG.GroundAltitude + 1.0

    -- Safe Zone T-Shape Routing:
    -- If inside safe zone (X < BoundaryCheckpointX), route via delivery center & corridor mouth
    -- to prevent clipping through corner walls and getting killed!
    if currentPosInit.X < CONFIG.BoundaryCheckpointX then
        local centerDeliveryPos = Vector3.new(CONFIG.BaseDropPosition.X, groundY, CONFIG.BaseDropPosition.Z)
        local mouthPos = Vector3.new(CONFIG.BoundaryCheckpointX, groundY, CONFIG.BaseDropPosition.Z)

        local lateralDist = math.abs(currentPosInit.Z - CONFIG.BaseDropPosition.Z)
        if lateralDist > 12 or currentPosInit.X < CONFIG.BaseDropPosition.X then
            local ok = runAlongGroundSegment(centerDeliveryPos, 4.0, sessionId, targetUid)
            if not ok or sessionId ~= State.currentStealSession or not isStealEnabled() then
                return false
            end
        end

        local ok2 = runAlongGroundSegment(mouthPos, 4.0, sessionId, targetUid)
        if not ok2 or sessionId ~= State.currentStealSession or not isStealEnabled() then
            return false
        end
    end

    -- From corridor mouth, travel directly down the corridor to the target egg
    local targetStandPos = getStandingPosition(targetPos)
    local reached = runAlongGroundSegment(targetStandPos, 3.5, sessionId, targetUid)
    if not reached or sessionId ~= State.currentStealSession or not isStealEnabled() then
        return false
    end

    -- Only align facing when successfully arrived and steal is still actively enabled!
    local _, fRoot = getAliveRig()
    if fRoot then
        fRoot.CFrame = CFrame.lookAt(targetStandPos, targetPos)
        fRoot.AssemblyLinearVelocity = Vector3.zero
        fRoot.AssemblyAngularVelocity = Vector3.zero
    end
    task.wait(0.04)
    return true
end

local function executeFastStealOutbound(targetPos, sessionId, targetUid)
    local world = Services.Workspace:FindFirstChild("World") or Services.Workspace:FindFirstChild("__OBJECTS")
    local build = world and world:FindFirstChild("Build")
    local portals = build and build:FindFirstChild("FuseBiomeLanePortals")
    local entrance = portals and portals:FindFirstChildWhichIsA("BasePart")
    local zone = build and build:FindFirstChild("FuseBiomeZone")
    local exitPart = zone and zone:FindFirstChild("ExitPart", true)

    if not entrance or not exitPart then
        return runAlongGroundToEgg(targetPos, nil, sessionId, targetUid)
    end

    local _, root = getAliveRig()
    if not root then return false end

    root.CFrame = CFrame.new(CONFIG.BaseDropPosition)
    root.AssemblyLinearVelocity = Vector3.zero
    task.wait(0.12)

    local inSky = false
    local entranceTimeout = os.clock() + 4.0

    while os.clock() < entranceTimeout do
        if sessionId ~= State.currentStealSession or not isStealEnabled() then return false end
        local _, cRoot = getAliveRig()
        if not cRoot then return false end

        cRoot.CFrame = CFrame.new(entrance.Position)
        cRoot.AssemblyLinearVelocity = Vector3.new(0, -0.5, 0)
        UniversalCompat.FireTouch(cRoot, entrance)

        if cRoot.Position.Y > 10000 then
            inSky = true
            break
        end
        Services.RunService.Heartbeat:Wait()
    end

    if not inSky then
        return runAlongGroundToEgg(targetPos, nil, sessionId, targetUid)
    end

    local exitedSky = false
    local exitDeadline = os.clock() + 5.0

    while os.clock() < exitDeadline do
        if sessionId ~= State.currentStealSession or not isStealEnabled() then return false end
        local _, cRoot = getAliveRig()
        if not cRoot then return false end

        cRoot.CFrame = CFrame.new(exitPart.Position)
        cRoot.AssemblyLinearVelocity = Vector3.new(0, -0.5, 0)
        UniversalCompat.FireTouch(cRoot, exitPart)

        if cRoot.Position.Y < 10000 then
            exitedSky = true
            break
        end
        Services.RunService.Heartbeat:Wait()
    end

    if not exitedSky then return false end
    task.wait(0.12)

    local _, cRoot = getAliveRig()
    if not cRoot then return false end

    local remainingDist = (Vector3.new(targetPos.X, 0, targetPos.Z) - Vector3.new(cRoot.Position.X, 0, cRoot.Position.Z)).Magnitude
    if remainingDist <= CONFIG.FastStealDirectSnapRadius then
        setCollisions(false)
        local standPos = getStandingPosition(targetPos)
        cRoot.CFrame = CFrame.lookAt(standPos, targetPos)
        cRoot.AssemblyLinearVelocity = Vector3.zero
        task.wait(0.05)
        return true
    else
        return runAlongGroundToEgg(targetPos, nil, sessionId, targetUid)
    end
end

local function findMyPlot()
    if State.myPlot and State.myPlot.Parent and State.myTreadmill and State.myTreadmill.Parent then
        return State.myPlot
    end

    local myName = LocalPlayer.Name:lower()
    local myDisplayName = LocalPlayer.DisplayName:lower()
    local myUserId = LocalPlayer.UserId

    local plotsFolder = Services.Workspace:FindFirstChild("Plots")
    local candidates = plotsFolder and plotsFolder:GetChildren() or Services.Workspace:GetChildren()

    for _, plot in ipairs(candidates) do
        local ownerAttr = plot:GetAttribute("Owner") or plot:GetAttribute("OwnerUserId") or plot:GetAttribute("Player")
        if ownerAttr and (tostring(ownerAttr):lower() == myName or tonumber(ownerAttr) == myUserId) then
            State.myPlot = plot
            break
        end

        local sign = plot:FindFirstChild("PlotSign") or plot:FindFirstChild("Sign")
        if sign then
            for _, desc in ipairs(sign:GetDescendants()) do
                if desc:IsA("TextLabel") or desc:IsA("TextButton") then
                    local txt = desc.Text:lower()
                    if txt:find(myName, 1, true) or txt:find(myDisplayName, 1, true) then
                        State.myPlot = plot
                        break
                    end
                end
            end
        end
        if State.myPlot then break end
    end

    if State.myPlot then
        for _, desc in ipairs(State.myPlot:GetDescendants()) do
            if desc.Name:lower():find("treadmill") then
                if desc:IsA("BasePart") then
                    State.myTreadmill = desc
                    break
                elseif desc:IsA("Model") then
                    State.myTreadmill = desc.PrimaryPart or desc:FindFirstChildWhichIsA("BasePart")
                    if State.myTreadmill then break end
                end
            end
        end
        if not State.myTreadmill then
            for _, child in ipairs(State.myPlot:GetChildren()) do
                if child.Name:lower():find("treadmill") then
                    State.myTreadmill = child:IsA("BasePart") and child or (child:IsA("Model") and (child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart")))
                    if State.myTreadmill then break end
                end
            end
        end
    end

    if not State.myTreadmill then
        for _, obj in ipairs(Services.Workspace:GetDescendants()) do
            if obj.Name == "TreadmillBottom" and obj:IsA("BasePart") then
                State.myTreadmill = obj
                break
            end
        end
    end
    return State.myPlot
end

local function instantGrabAtPosition(uid, targetPos, sessionId, isNest)
    if sessionId ~= State.currentStealSession or not isStealEnabled() then return false end
    local _, root = getAliveRig()
    if root and targetPos then
        local offsetY = isNest and CONFIG.AirGrabOffset or 1.0
        local safeY = (targetPos.Y or CONFIG.GroundAltitude) + offsetY
        root.CFrame = CFrame.new(Vector3.new(targetPos.X, safeY, targetPos.Z))
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end

    local targetPrompt = nil
    local eggModel = uid and (Services.Workspace:FindFirstChild(uid) or (Services.Workspace:FindFirstChild("AreaEggSlotsClient") and Services.Workspace.AreaEggSlotsClient:FindFirstChild(uid)))
    if eggModel then
        targetPrompt = eggModel:FindFirstChildWhichIsA("ProximityPrompt", true)
    end
    if not targetPrompt and targetPos then
        local parts = Services.Workspace:GetPartBoundsInRadius(targetPos, 12)
        for _, part in ipairs(parts) do
            local p = part:FindFirstChildWhichIsA("ProximityPrompt", true)
            if p and p.Enabled then
                targetPrompt = p
                break
            end
        end
    end

    local grabTimeout = os.clock() + 3.0
    local nextRemoteDispatch = 0

    while os.clock() < grabTimeout do
        if sessionId ~= State.currentStealSession or not isStealEnabled() then break end
        local _, cRoot = getAliveRig()
        if not cRoot then break end

        if uid and not isHoldingEgg() and not isEggStillValid(uid) then
            blacklistEgg(uid, 15)
            return false
        end

        if os.clock() >= nextRemoteDispatch then
            nextRemoteDispatch = os.clock() + 0.3
            if Remotes.AskFieldEggCarry and uid then
                task.spawn(function() pcall(function() Remotes.AskFieldEggCarry:InvokeServer({ Uid = uid }) end) end)
            end
            if EggState and typeof(EggState.CarryFieldEgg) == "function" and uid then
                pcall(function() EggState.CarryFieldEgg(uid) end)
            end
        end

        if targetPrompt and targetPrompt.Enabled then
            UniversalCompat.FireProximityPrompt(targetPrompt)
        end

        for _ = 1, 3 do
            Services.RunService.Heartbeat:Wait()
            if isHoldingEgg() then return true end
        end
    end
    return isHoldingEgg()
end

local function performGroundCheckpoint(targetEgg, currentX, laneZ, sessionId)
    if sessionId ~= State.currentStealSession or not isStealEnabled() then return false end
    local _, root, humanoid = getAliveRig()
    if not root then return false end
    if humanoid then humanoid.PlatformStand = false end

    local uid = (targetEgg and targetEgg.Uid) or (EggState and EggState.CarryUid)
    local checkY = CONFIG.GroundAltitude + 1.0

    pcall(function()
        root.CFrame = CFrame.new(currentX, checkY, laneZ) * CFrame.Angles(0, math.rad(90), 0)
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end)
    task.wait(0.06)

    dropHeldEggDirect()
    local dropWait = os.clock() + 0.6
    while os.clock() < dropWait and isHoldingEgg() do
        if sessionId ~= State.currentStealSession or not isStealEnabled() then return false end
        dropHeldEggDirect()
        task.wait(0.08)
    end
    task.wait(0.04)

    -- Regrab: try client EggState.CarryFieldEgg first, then physical grab
    if uid and EggState and typeof(EggState.CarryFieldEgg) == "function" then
        pcall(function() EggState.CarryFieldEgg(uid) end)
        task.wait(0.12)
    end

    if not isHoldingEgg() then
        local eggFloorPos = getPhysicalEggPosition(uid, Vector3.new(currentX, checkY, laneZ))
        local grabSuccess = false
        local retryTimeout = os.clock() + 3.0

        while os.clock() < retryTimeout do
            if sessionId ~= State.currentStealSession or not isStealEnabled() then return false end
            grabSuccess = instantGrabAtPosition(uid, eggFloorPos, sessionId, false)
            if grabSuccess and isHoldingEgg() then break end
            Services.RunService.Heartbeat:Wait()
        end
    end
    task.wait(0.04)
    return isHoldingEgg()
end

local function executeCheckpointedHopsHome(targetEgg, sessionId)
    local _, root, humanoid = getAliveRig()
    if not root then return false end

    local boundaryX = CONFIG.BoundaryCheckpointX
    local playerSpeed = getPlayerCurrentSpeed()
    local baseStep = CONFIG.HopDistance
    local stepSize = (playerSpeed < 100) and math.max(34, playerSpeed * 0.45) or math.min(baseStep, math.max(60, playerSpeed * 0.75))
    local interval = CONFIG.CheckpointInterval
    local safeTarget = CONFIG.BaseDropPosition

    local laneZ = math.clamp(root.Position.Z, -425, -300)
    local currentX = root.Position.X
    local lastCheckpointX = currentX

    StealUIManager:Lock()
    ShieldManager:MuteUGI()
    if humanoid then humanoid.PlatformStand = false end

    local groundY = CONFIG.GroundAltitude + 1.0

    -- Phase 1: Hop along lane towards boundary with periodic checkpoints
    while currentX - stepSize > boundaryX do
        if sessionId ~= State.currentStealSession or not isStealEnabled() or not isHoldingEgg() then
            ShieldManager:UnmuteUGI()
            StealUIManager:Unlock()
            cleanupFlightState()
            return false
        end

        local _, cRoot = getAliveRig()
        if not cRoot then 
            ShieldManager:UnmuteUGI()
            StealUIManager:Unlock()
            cleanupFlightState() 
            return false 
        end

        local nextX = currentX - stepSize
        local preHopTime = os.clock()

        pcall(function()
            cRoot.CFrame = CFrame.new(nextX, groundY, laneZ) * CFrame.Angles(0, math.rad(90), 0)
            cRoot.AssemblyLinearVelocity = Vector3.zero
        end)
        task.wait(CONFIG.HopGap)

        local _, postRoot = getAliveRig()
        local pulled = (State.lastServerRollbackTime > preHopTime) or (postRoot ~= nil and (postRoot.Position.X - nextX > 15))

        if pulled then
            CONFIG.HopGap = math.min(CONFIG.HopGapMax, CONFIG.HopGap + 0.02)
            stepSize = math.max(34, stepSize * 0.75)
            task.wait(0.1)
        else
            currentX = nextX
            CONFIG.HopGap = math.max(CONFIG.HopGapMin, CONFIG.HopGap - 0.005)
        end

        -- Intermediate ground checkpoint at configured interval
        if math.abs(lastCheckpointX - currentX) >= interval then
            lastCheckpointX = currentX
            local ok = performGroundCheckpoint(targetEgg, currentX, laneZ, sessionId)
            if not ok and not isHoldingEgg() then
                ShieldManager:UnmuteUGI()
                StealUIManager:Unlock()
                cleanupFlightState()
                return false
            end
        end
    end

    -- Phase 2: Mandatory Boundary Checkpoint right at boundaryX before crossing into base
    if isHoldingEgg() then
        currentX = boundaryX
        pcall(function()
            local _, bRoot = getAliveRig()
            if bRoot then
                bRoot.CFrame = CFrame.new(boundaryX, groundY, laneZ) * CFrame.Angles(0, math.rad(90), 0)
                bRoot.AssemblyLinearVelocity = Vector3.zero
            end
        end)
        task.wait(0.08)
        local boundaryOk = performGroundCheckpoint(targetEgg, boundaryX, laneZ, sessionId)
        if not boundaryOk and not isHoldingEgg() then
            ShieldManager:UnmuteUGI()
            StealUIManager:Unlock()
            cleanupFlightState()
            return false
        end
    end

    -- Phase 3: Safe Zone Corridor Micro-Hops into Base (progressive hops, NEVER jump 450 studs in one step!)
    local corridorStep = 45
    while currentX - corridorStep > safeTarget.X do
        if sessionId ~= State.currentStealSession or not isStealEnabled() or not isHoldingEgg() then
            break
        end

        local nextX = currentX - corridorStep
        local _, cRoot = getAliveRig()
        if cRoot then
            pcall(function()
                cRoot.CFrame = CFrame.new(nextX, groundY, safeTarget.Z) * CFrame.Angles(0, math.rad(90), 0)
                cRoot.AssemblyLinearVelocity = Vector3.zero
            end)
        end
        task.wait(CONFIG.HopGap)
        currentX = nextX
    end

    -- Phase 4: Delivery Location Drop & Settle Sequence
    local _, fRoot, fHum = getAliveRig()
    if fRoot then
        pcall(function()
            fRoot.CFrame = CFrame.new(safeTarget.X, CONFIG.GroundAltitude + 1.2, safeTarget.Z)
            fRoot.AssemblyLinearVelocity = Vector3.zero
        end)
    end
    task.wait(0.15)
    if fHum then fHum.PlatformStand = false end

    dropHeldEggDirect()
    task.wait(0.25)

    local dropVerifyTimeout = os.clock() + 2.0
    while os.clock() < dropVerifyTimeout and isHoldingEgg() do
        dropHeldEggDirect()
        task.wait(0.2)
    end

    StealUIManager:Unlock()
    ShieldManager:UnmuteUGI()
    cleanupFlightState()
    return not isHoldingEgg()
end

local function executeFastStealDelivery(targetEgg, sessionId)
    local _, root, hum = getAliveRig()
    if not root or not hum then return false end

    local uid = targetEgg.Uid
    local laneZ = math.clamp(root.Position.Z, -425, -300)
    local dropTargetPos = Vector3.new(CONFIG.SeparationLineX + CONFIG.FastStealLineDropOffset, CONFIG.GroundAltitude + 1.0, laneZ)
    local playerSpeed = getPlayerCurrentSpeed()

    setCollisions(false)
    ShieldManager:MuteUGI()

    local startTime = os.clock()
    local travelTimeout = math.max(12, ((root.Position.X - dropTargetPos.X) / playerSpeed) + 6)

    -- Phase 1: High speed glide along ground towards separation line
    while root.Position.X > dropTargetPos.X + 2.0 and (os.clock() - startTime) < travelTimeout do
        Services.RunService.Heartbeat:Wait()
        if sessionId ~= State.currentStealSession or not isStealEnabled() or not isHoldingEgg() then
            setCollisions(true)
            ShieldManager:UnmuteUGI()
            return false
        end

        local _, cRoot = getAliveRig()
        if not cRoot then break end
        cRoot.AssemblyLinearVelocity = Vector3.new(-playerSpeed, cRoot.AssemblyLinearVelocity.Y, 0)
        cRoot.CFrame = CFrame.new(cRoot.Position.X, CONFIG.GroundAltitude + 1.0, laneZ) * CFrame.Angles(0, math.rad(90), 0)
    end

    local _, cRoot = getAliveRig()
    if cRoot then
        cRoot.CFrame = CFrame.new(dropTargetPos) * CFrame.Angles(0, math.rad(90), 0)
        cRoot.AssemblyLinearVelocity = Vector3.zero
    end
    task.wait(0.1)

    -- Phase 2: Separation line drop and regrab checkpoint
    local checkpointOk = performGroundCheckpoint(targetEgg, dropTargetPos.X, laneZ, sessionId)
    if not checkpointOk and not isHoldingEgg() then
        setCollisions(true)
        ShieldManager:UnmuteUGI()
        return false
    end

    -- Phase 3: Fast micro-hops from separation line to base drop position
    local currentX = dropTargetPos.X
    local safeTarget = CONFIG.BaseDropPosition
    local corridorStep = 55

    while currentX - corridorStep > safeTarget.X do
        if sessionId ~= State.currentStealSession or not isStealEnabled() or not isHoldingEgg() then break end
        local nextX = currentX - corridorStep
        local _, hRoot = getAliveRig()
        if hRoot then
            pcall(function()
                hRoot.CFrame = CFrame.new(nextX, CONFIG.GroundAltitude + 1.0, safeTarget.Z) * CFrame.Angles(0, math.rad(90), 0)
                hRoot.AssemblyLinearVelocity = Vector3.zero
            end)
        end
        task.wait(CONFIG.HopGap)
        currentX = nextX
    end

    -- Phase 4: Final delivery drop at hopper
    local _, fRoot, fHum = getAliveRig()
    if fRoot then
        fRoot.CFrame = CFrame.new(safeTarget.X, CONFIG.GroundAltitude + 1.2, safeTarget.Z)
        fRoot.AssemblyLinearVelocity = Vector3.zero
    end
    task.wait(0.15)
    if fHum then fHum.PlatformStand = false end

    dropHeldEggDirect()
    task.wait(0.25)

    local dropVerifyTimeout = os.clock() + 2.0
    while os.clock() < dropVerifyTimeout and isHoldingEgg() do
        dropHeldEggDirect()
        task.wait(0.2)
    end

    setCollisions(true)
    ShieldManager:UnmuteUGI()
    return not isHoldingEgg()
end

local function executeGroundDeliveryHome(targetEgg, sessionId)
    return executeCheckpointedHopsHome(targetEgg, sessionId)
end

local function travelPlaneSegment(targetPos, stopDist, speed, timeout, sessionId, targetUid)
    local char, root = getAliveRig()
    if not root then return false end

    stopDist = stopDist or 4
    local startTime = os.clock()
    local reached = false
    local lastLiveCheck = 0

    State.activeFlightConnection = Services.RunService.Heartbeat:Connect(function()
        if sessionId ~= State.currentStealSession or not isStealEnabled() or isMapClosed() then
            if State.activeFlightConnection then State.activeFlightConnection:Disconnect() State.activeFlightConnection = nil end
            return
        end

        local _, cRoot = getAliveRig()
        if not cRoot then
            if State.activeFlightConnection then State.activeFlightConnection:Disconnect() State.activeFlightConnection = nil end
            return
        end

        if targetUid and (os.clock() - lastLiveCheck >= 0.25) then
            lastLiveCheck = os.clock()
            if not isEggStillValid(targetUid) then
                blacklistEgg(targetUid, 15)
                if State.activeFlightConnection then State.activeFlightConnection:Disconnect() State.activeFlightConnection = nil end
                return
            end
        end

        local currentPos = cRoot.Position
        local delta = Vector3.new(targetPos.X - currentPos.X, 0, targetPos.Z - currentPos.Z)
        local dist = delta.Magnitude

        if dist <= stopDist then
            reached = true
            cRoot.AssemblyLinearVelocity = Vector3.zero
            if State.activeFlightConnection then State.activeFlightConnection:Disconnect() State.activeFlightConnection = nil end
            return
        end

        if (os.clock() - startTime) > timeout then
            cRoot.AssemblyLinearVelocity = Vector3.zero
            if State.activeFlightConnection then State.activeFlightConnection:Disconnect() State.activeFlightConnection = nil end
            return
        end

        local moveDir = delta.Unit
        cRoot.AssemblyLinearVelocity = Vector3.new(moveDir.X * speed, 0, moveDir.Z * speed)
        cRoot.CFrame = CFrame.new(currentPos.X, CONFIG.FlightAltitude, currentPos.Z) * CFrame.lookAt(Vector3.zero, moveDir)
    end)

    while State.activeFlightConnection and State.activeFlightConnection.Connected do
        Services.RunService.Heartbeat:Wait()
    end

    return reached and (sessionId == State.currentStealSession) and isStealEnabled() and not isMapClosed()
end

local function flyOutboundElevated(targetPosition, stopDistance, sessionId, targetUid)
    local char, root, humanoid = getAliveRig()
    if not root or not humanoid then return false end

    StealUIManager:SnapshotNormalHUD()
    stopDistance = stopDistance or 4

    local playerSpeed = humanoid.WalkSpeed
    if not playerSpeed or playerSpeed <= 0 then playerSpeed = 16 end

    table.clear(State.activeCollisionsDisabled)
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") and part.CanCollide then
            State.activeCollisionsDisabled[part] = true
            part.CanCollide = false
        end
    end

    humanoid.PlatformStand = true

    local function snapAltitude(targetY)
        local _, cRoot = getAliveRig()
        if cRoot then
            pcall(function()
                cRoot.CFrame = CFrame.new(cRoot.Position.X, targetY, cRoot.Position.Z) * cRoot.CFrame.Rotation
                cRoot.AssemblyLinearVelocity = Vector3.zero
            end)
            task.wait(0.03)
        end
    end
    snapAltitude(CONFIG.FlightAltitude)

    local currentPosInit = root.Position
    if currentPosInit.X < CONFIG.BoundaryCheckpointX then
        local centerDeliveryPos = Vector3.new(CONFIG.BaseDropPosition.X, CONFIG.FlightAltitude, CONFIG.BaseDropPosition.Z)
        local mouthPos = Vector3.new(CONFIG.BoundaryCheckpointX, CONFIG.FlightAltitude, CONFIG.BaseDropPosition.Z)

        local lateralDist = math.abs(currentPosInit.Z - CONFIG.BaseDropPosition.Z)
        if lateralDist > 12 or currentPosInit.X < CONFIG.BaseDropPosition.X then
            local ok = travelPlaneSegment(centerDeliveryPos, 4, playerSpeed, 20, sessionId, targetUid)
            if not ok then cleanupFlightState() return false end
        end

        local ok2 = travelPlaneSegment(mouthPos, 4, playerSpeed, 20, sessionId, targetUid)
        if not ok2 then cleanupFlightState() return false end
    end

    local finalDelta = Vector3.new(targetPosition.X - root.Position.X, 0, targetPosition.Z - root.Position.Z)
    local dynamicTimeout = math.max(30, (finalDelta.Magnitude / playerSpeed) + 20)

    local reached = travelPlaneSegment(targetPosition, stopDistance, playerSpeed, dynamicTimeout, sessionId, targetUid)
    if reached and sessionId == State.currentStealSession and isStealEnabled() and not isMapClosed() then
        snapAltitude((targetPosition.Y or CONFIG.GroundAltitude) + CONFIG.AirGrabOffset)
    end

    cleanupFlightState()
    return reached and (sessionId == State.currentStealSession) and isStealEnabled() and not isMapClosed()
end

getBestEgg = function()
    if isMapClosed() then return nil end
    local records = getFieldEggRecords()
    if not records or next(records) == nil then return nil end

    -- Steal Panel target (never cleared while actively stealing or holding an egg)
    if isNormalStealPanelTarget() then
        for uid, record in pairs(records) do
            if type(record) == "table" then
                if uid == State.targetedSpecificUid or record.Uid == State.targetedSpecificUid then
                    record.Uid = record.Uid or uid
                    if State.isStealingActive or isHoldingEgg() or (record.State ~= "Claimed" and record.State ~= "Carried") then
                        return record
                    end
                end
            end
        end

        local directFloorPos = getPhysicalEggPosition(State.targetedSpecificUid, nil)
        if directFloorPos and (State.isStealingActive or isHoldingEgg() or isEggStillValid(State.targetedSpecificUid)) then
            return {
                Uid = State.targetedSpecificUid,
                BottomCFrame = CFrame.new(directFloorPos),
                AssetCategory = "TargetedEgg"
            }
        end

        if not State.isStealingActive and not isHoldingEgg() then
            if State.activeStealButtons[State.targetedSpecificUid] then
                State.activeStealButtons[State.targetedSpecificUid].Text = "Steal"
            end
            State.targetedSpecificUid = nil
        end
    end

    if SAECfg.autoFarm ~= true then return nil end

    local minScore = getMinRequiredScore()
    local bestEgg, highestScore = nil, -math.huge

    for keyUid, record in pairs(records) do
        if type(record) == "table" then
            local uid = (type(record.Uid) == "string" and record.Uid) or (type(keyUid) == "string" and keyUid) or nil
            record.Uid = uid
            if uid and not isBlacklisted(uid) and (record.State == "Slot" or record.State == "Dropped" or record.State == nil) then
                local posX = nil
                local cf = record.BottomCFrame or record.BoundsCFrame or record.CFrame
                if typeof(cf) == "CFrame" then posX = cf.Position.X
                elseif typeof(cf) == "Vector3" then posX = cf.X
                elseif typeof(record.Position) == "Vector3" then posX = record.Position.X end

                if not posX or posX >= 560 then
                    local rawName = record.AssetCategory or record.Category or record.Name or "Unknown"
                    if matchesTargetArea(tostring(record.AreaId or "")) then
                        local _, rank = MasterRegistry:Lookup(rawName)
                        if rank >= minScore then
                            local scale = tonumber(record.AssetScale) or 1
                            local mutationBonus = (record.Mutations and #record.Mutations > 0) and 2.5 or 1
                            local score = (rank * 1000) + ((scale ^ 1.85) * mutationBonus)
                            if score > highestScore then
                                highestScore = score
                                bestEgg = record
                            end
                        end
                    end
                end
            end
        end
    end
    return bestEgg
end

-- ==============================================================================
-- [ WORKER SCHEDULER TASK REGISTRATIONS ]
-- ==============================================================================

WorkerScheduler:Register("AutoUpgrades", 6.0, function()
    if SAECfg.autoUpgradeTreadmill then tryUpgradeTreadmill() end
    if SAECfg.autoUpgradeBase then tryUpgradeBase() end
end)

WorkerScheduler:Register("UFOEvent", 0.25, function()
    if State.isStealingActive or isHoldingEgg() then return end
    if not PriorityManager:CanRun("UFO") then return end

    UFOManager.tick = (UFOManager.tick or 0) + 1
    if (UFOManager.tick % 40) == 1 then
        pcall(function() UFOManager:FetchState() end)
    end

    if PriorityManager:Acquire("UFO", 25.0) then
        pcall(function() UFOManager:Process() end)
        PriorityManager:Release("UFO")
    end
end)

WorkerScheduler:Register("EventsCombat", 0.35, function()
    if State.isStealingActive or isHoldingEgg() then return end
    if not PriorityManager:CanRun("Bloom") then return end

    if PriorityManager:Acquire("Bloom", 15.0) then
        pcall(function() BloomManager:Process() end)
        PriorityManager:Release("Bloom")
    end
end)

WorkerScheduler:Register("StealAndTreadmill", 0.25, function()
    local char = LocalPlayer.Character
    if not char then return end

    -- 1. Auto Steal & Steal Panel Execution
    if isStealEnabled() and not State.isStealingActive and not isMapClosed() and PriorityManager:CanRun("Steal") then
        local currentTargetEgg = getBestEgg()
        if currentTargetEgg then
            local targetUid = currentTargetEgg.Uid
            if not isEggStillValid(targetUid) then
                blacklistEgg(targetUid, 15)
                if State.targetedSpecificUid == targetUid then
                    if State.activeStealButtons[targetUid] then
                        State.activeStealButtons[targetUid].BackgroundColor3 = activeTheme and activeTheme.Accent or Color3.fromRGB(92, 170, 255)
                        State.activeStealButtons[targetUid].Text = "Steal"
                    end
                    State.targetedSpecificUid = nil
                end
                return
            end

            PriorityManager:Claim("Steal")
            State.isStealingActive = true
            State.treadmillFailCount = 0
            State.currentStealSession = State.currentStealSession + 1
            local session = State.currentStealSession

            hopOffTreadmill()
            ShieldManager:ApplyHumanoidSwap(char)
            task.wait(0.08)

            local targetCFrame = currentTargetEgg.BottomCFrame or currentTargetEgg.BoundsCFrame or currentTargetEgg.CFrame
            local eggTargetPos = nil
            if typeof(targetCFrame) == "CFrame" then eggTargetPos = targetCFrame.Position
            elseif typeof(targetCFrame) == "Vector3" then eggTargetPos = targetCFrame
            elseif typeof(currentTargetEgg.Position) == "Vector3" then eggTargetPos = currentTargetEgg.Position end

            if not eggTargetPos and targetUid then
                eggTargetPos = getPhysicalEggPosition(targetUid, nil)
            end

            local stealSuccess = false
            if eggTargetPos then
                local areaId = currentTargetEgg.AreaId
                local isUfoEgg = UFOManager and UFOManager.IsUfoEgg and UFOManager:IsUfoEgg(currentTargetEgg, targetUid)
                local canUfoTp = (SAECfg.ufoTp == true) and isUfoEgg and root and ((root.Position - eggTargetPos).Magnitude >= 1000)
                local canUseFastSteal = ((SAECfg.fastSteal == true and isFastStealArea(areaId)) or canUfoTp)

                local function tryDeliverToUfo()
                    if not isUfoEgg then return false end
                    local ufoPos = UFOManager:GetUfoPosition()
                    if not ufoPos then return false end
                    local d0 = UFOManager.State.st and UFOManager.State.st.Delivered or 0
                    local _, cRoot = getAliveRig()
                    if not cRoot then return false end

                    -- Glide directly under UFO beam without teleporting back home
                    local beamTarget = Vector3.new(ufoPos.X, math.max(ufoPos.Y - 60, cRoot.Position.Y), ufoPos.Z)
                    local arriveTimeout = os.clock() + 4.0
                    while os.clock() < arriveTimeout and isHoldingEgg() and (UFOManager.State.st.Delivered or 0) <= d0 do
                        local _, curR = getAliveRig()
                        if not curR then break end
                        local diff = beamTarget - curR.Position
                        if diff.Magnitude <= 15 then break end
                        curR.CFrame = CFrame.new(curR.Position + diff.Unit * math.min(diff.Magnitude, 35))
                        curR.AssemblyLinearVelocity = Vector3.zero
                        task.wait(0.08)
                    end

                    -- Wait for UFO tractor beam suck-up
                    local waitTimeout = os.clock() + 5.0
                    while os.clock() < waitTimeout and isHoldingEgg() and (UFOManager.State.st.Delivered or 0) <= d0 do
                        task.wait(0.1)
                    end

                    return (UFOManager.State.st.Delivered or 0) > d0
                end

                if canUseFastSteal then
                    local arrived = executeFastStealOutbound(eggTargetPos, session, targetUid)
                    if not arrived and session == State.currentStealSession and isStealEnabled() and isEggStillValid(targetUid) then
                        arrived = runAlongGroundToEgg(eggTargetPos, nil, session, targetUid)
                    end

                    if arrived and session == State.currentStealSession and isStealEnabled() then
                        task.wait(0.04)
                        local grabbed = instantGrabAtPosition(targetUid, eggTargetPos, session, false)

                        if (grabbed or isHoldingEgg()) and session == State.currentStealSession and isStealEnabled() then
                            stealSuccess = tryDeliverToUfo()

                            if not stealSuccess and (grabbed or isHoldingEgg()) and session == State.currentStealSession and isStealEnabled() then
                                stealSuccess = executeFastStealDelivery(currentTargetEgg, session)
                                if not stealSuccess and isHoldingEgg() and session == State.currentStealSession and isStealEnabled() then
                                    stealSuccess = executeCheckpointedHopsHome(currentTargetEgg, session)
                                end
                            end
                        end
                    end
                else
                    local arrived = runAlongGroundToEgg(eggTargetPos, nil, session, targetUid)
                    if arrived and session == State.currentStealSession and isStealEnabled() then
                        task.wait(0.04)
                        local grabbed = instantGrabAtPosition(targetUid, eggTargetPos, session, false)
                        if (grabbed or isHoldingEgg()) and session == State.currentStealSession and isStealEnabled() then
                            stealSuccess = tryDeliverToUfo()

                            if not stealSuccess and (grabbed or isHoldingEgg()) and session == State.currentStealSession and isStealEnabled() then
                                stealSuccess = executeCheckpointedHopsHome(currentTargetEgg, session)
                            end
                        end
                    end
                end
            end

            if session == State.currentStealSession then
                State.isStealingActive = false
                ShieldManager:UndoSwap()
                cleanupFlightState()
                PriorityManager:Release("Steal")

                if State.targetedSpecificUid == targetUid and (stealSuccess or not isEggStillValid(targetUid)) then
                    if State.activeStealButtons[targetUid] then
                        State.activeStealButtons[targetUid].BackgroundColor3 = activeTheme and activeTheme.Accent or Color3.fromRGB(92, 170, 255)
                        State.activeStealButtons[targetUid].Text = "Steal"
                    end
                    State.targetedSpecificUid = nil
                end
            else
                State.isStealingActive = false
                ShieldManager:UndoSwap()
                cleanupFlightState()
                if PriorityManager then
                    PriorityManager:Release("Steal")
                    PriorityManager:Release("Auto Steal")
                end
            end
        end
    end

    -- 2. Treadmill Idle Execution (Normal Dimension on Plot Treadmill)
    local isStealBusy = State.isStealingActive or isHoldingEgg()
    local canTreadmill = SAECfg.autoTreadmill and not isStealBusy and PriorityManager:CanRun("Treadmill")

    if canTreadmill and getAliveRig() then
        ShieldManager:UndoSwap()
        findMyPlot()
        local _, cRoot, cHum = getAliveRig()
        if cRoot and cHum then
            if State.myTreadmill then
                local tPos = State.myTreadmill.Position + Vector3.new(0, 3, 0)
                local dist = (cRoot.Position - tPos).Magnitude
                if dist > 4 then
                    cHum.PlatformStand = false
                    cHum.Sit = false
                    local speed = cHum.WalkSpeed
                    if not speed or speed <= 0 then speed = 16 end
                    local travelDuration = math.clamp(dist / math.max(speed, 16), 0.3, 3)
                    local tw = Services.TweenService:Create(cRoot, TweenInfo.new(travelDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                        CFrame = CFrame.new(tPos) * cRoot.CFrame.Rotation
                    })
                    tw:Play()
                    tw.Completed:Wait()
                end

                local _, postRoot, postHum = getAliveRig()
                if postRoot and not postRoot.Anchored then
                    if postHum then
                        postHum.PlatformStand = false
                        postHum.Sit = false
                    end
                    if Remotes.AskWearStill and not isStealBusy and PriorityManager:CanRun("Treadmill") then
                        pcall(function() Remotes.AskWearStill:InvokeServer() end)
                    end
                    task.wait(0.35)
                    local _, verifyRoot = getAliveRig()
                    if verifyRoot and not verifyRoot.Anchored then
                        State.treadmillFailCount = State.treadmillFailCount + 1
                        if State.treadmillFailCount >= 8 then
                            resetFlaggedCharacter()
                        elseif State.treadmillFailCount == 4 and Remotes.AskDoff then
                            pcall(function() Remotes.AskDoff:InvokeServer() end)
                        end
                    else
                        State.treadmillFailCount = 0
                    end
                else
                    State.treadmillFailCount = 0
                end
            else
                State.treadmillFailCount = 0
            end
        end
    else
        -- Clean dismount when treadmill is no longer active but character is still anchored
        if not canTreadmill and SAECfg.autoTreadmill then
            local _, curRoot = getAliveRig()
            if curRoot and curRoot.Anchored then
                hopOffTreadmill()
            end
        end
    end
end)

WorkerScheduler:Start()



local function getStealPanelEggItems()
    local records = getFieldEggRecords()
    if not records or type(records) ~= "table" or next(records) == nil then
        return State.cachedStealPanelItems or {}
    end

    if State.targetedSpecificUid and not isHoldingEgg() and not State.isStealingActive then
        local found = false
        for uid, record in pairs(records) do
            if type(record) == "table" then
                if uid == State.targetedSpecificUid or record.Uid == State.targetedSpecificUid then
                    found = true
                    break
                end
            end
        end
        if not found then
            State.targetedSpecificUid = nil
        end
    end

    -- Lazy load game Assets and Mutations modules via GameModules
    local assetsMod = GameModules:Get("Assets")
    local assetsDir = assetsMod and assetsMod.Directory
    local mutationsMod = GameModules:Get("Mutations")

    local eggItems = {}

    for keyUid, record in pairs(records) do
        if type(record) == "table" then
            local uid = (type(record.Uid) == "string" and record.Uid) or (type(keyUid) == "string" and keyUid) or nil
            record.Uid = uid

            if type(uid) == "string" and string.sub(uid, 1, 12) ~= "FirstAreaEgg" and not isBlacklisted(uid) then
                local state = record.State
                -- Support Slot, Dropped, Carried, Placed and nil states (matching hot.lua line 7755)
                if state == "Slot" or state == "Dropped" or state == "Carried" or state == "Placed" or state == nil then
                    local cat = tostring(record.AssetCategory or record.Category or record.Name or "Unknown")
                    local assetData = (assetsDir and assetsDir[cat]) or MasterRegistry.PetDatabase[cat] or {}

                    local displayName = tostring(assetData.DisplayName or cat)
                    local rarityData = (type(assetData.Rarity) == "table" and assetData.Rarity) or {}
                    local rarityName = tostring(rarityData.DisplayName or rarityData._id or assetData.Rarity or "Common")
                    local rarityRank = tonumber(rarityData.RarityNumber or rarityData.Rank or assetData.Rank) or (MasterRegistry.RarityRanks and MasterRegistry.RarityRanks[rarityName]) or 1

                    local scale = tonumber(record.AssetScale) or 1
                    local scaleFactor = (scale > 5) and (((scale / 5) ^ 1.2) * 19.637875755794113) or (scale ^ 1.85)

                    local mutationMultiplier = 1
                    if mutationsMod and typeof(mutationsMod.EarningsFor) == "function" and type(record.Mutations) == "table" then
                        local ok, mul = pcall(mutationsMod.EarningsFor, record.Mutations)
                        if ok and type(mul) == "number" and mul > 0 then
                            mutationMultiplier = mul
                        end
                    elseif record.Mutations and #record.Mutations > 0 then
                        mutationMultiplier = 2.5
                    end

                    local baseRate = tonumber(assetData.EarningRate) or 0
                    local valuePerSec = baseRate * scaleFactor * mutationMultiplier

                    local iconId = tostring(assetData.Icon or assetData.Thumbnail or "")
                    if iconId ~= "" and tonumber(iconId) then iconId = "rbxassetid://" .. iconId end

                    table.insert(eggItems, {
                        Uid = uid,
                        Name = displayName,
                        Area = tostring(record.AreaId or "Unknown"),
                        Scale = scale,
                        Rarity = rarityName,
                        Rank = rarityRank,
                        Value = valuePerSec,
                        Icon = iconId,
                        Record = record
                    })
                end
            end
        end
    end

    if #eggItems > 0 then
        State.cachedStealPanelItems = eggItems
    end

    return (#eggItems > 0 and eggItems) or State.cachedStealPanelItems or {}
end


-- ==============================================================================
-- [ GUI: one category per feature group ]
-- ==============================================================================
activeTheme = { Accent = ACCENT }

local SAETab = makeCatTab("Steal An Egg")
local function cat(id, pill, full)
	local p = SAETab.add(id, pill, full)
	UI.Header(p, full)
	return p
end
local pSteal = cat("AutoSteal", "Auto Steal",   "Automation Steal")
local pTread = cat("Treadmill", "Treadmill",    "Automation Treadmill")
local pUFO   = cat("UFO",       "UFO Event",    "UFO Event")
local pBloom = cat("Bloom",     "Bloom Event",  "Enchanted / Bloom Event")
local pUpg   = cat("Upgrades",  "Upgrades",     "Automation Upgrades")
local pPrio  = cat("Priority",  "Priority",     "Task Priority")
local pPanel = cat("Panel",     "Steal Panel",  "Steal Panel")

-- tappable chip grid (used for single and multi select)
local function Chips(page, cols, items, isOn, onClick)
	local holder = new("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = nextOrder(page)}, page)
	new("UIGridLayout", {CellPadding = UDim2.fromOffset(6, 6), CellSize = UDim2.new(1 / cols, -math.ceil(6 * (cols - 1) / cols), 0, 32), SortOrder = Enum.SortOrder.LayoutOrder}, holder)
	local btns = {}
	local function refresh()
		for item, b in pairs(btns) do
			local on = isOn(item)
			tween(b, 0.12, {BackgroundColor3 = on and ACCENT or TILE})
			b.TextColor3 = on and PAPER or INK
		end
	end
	for i, item in ipairs(items) do
		local b = new("TextButton", {BackgroundColor3 = TILE, BackgroundTransparency = 0.12, Text = item, TextColor3 = INK, Font = Enum.Font.GothamMedium, TextSize = 11,
			TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, AutoButtonColor = false, LayoutOrder = i}, holder)
		corner(b, 8) stroke(b)
		new("UIPadding", {PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4)}, b)
		btns[item] = b
		b.MouseButton1Click:Connect(function() onClick(item) refresh() end)
	end
	refresh()
	return {Refresh = refresh}
end

-- config-backed toggle
local function cfgToggle(page, text, settingKey, cfgKey, extra, invertDefault)
	local default = currentSettings[settingKey]
	if invertDefault then default = default ~= false end
	return UI.Toggle(page, text, default == true, function(state)
		SAECfg[cfgKey] = state
		currentSettings[settingKey] = state
		saveStuff()
		if extra then extra(state) end
	end)
end

local function fetchUfo(state)
	if state and UFOManager and UFOManager.FetchState then pcall(function() UFOManager:FetchState() end) end
end

-- ---------- Auto Steal ----------
UI.Info(pSteal, "These features only work inside Steal An Egg.")
cfgToggle(pSteal, "Auto Steal  ·  steal eggs from areas", "AutoFarm", "autoFarm", function(state)
	table.clear(State.blacklistedEggs)
	if not state then abortStealRoutine() end
end)
cfgToggle(pSteal, "Fast Steal  ·  Titan Temple and above", "FastSteal", "fastSteal", function(state)
	if state then
		notify("Fast Steal is unreliable. Don't use it while lagging or AFK farming.")
	elseif State.isStealingActive and not isHoldingEgg() then
		abortStealRoutine()
	end
end)

local areaList = {
	"All", "Forest", "Lake", "Desert", "Jungle", "Snow",
	"Volcano", "Abyss Ocean", "Prehistoric", "Cosmic",
	"Cherry Blossom", "Titan Temple", "Light Dark", "Enchanted Forest"
}
UI.Info(pSteal, "Target Areas  ·  tap one or more (All = every area)")
Chips(pSteal, 3, areaList, function(a) return currentSettings.TargetAreas[a] == true end, function(a)
	local t = currentSettings.TargetAreas
	if a == "All" then
		t = { ["All"] = true }
	else
		t["All"] = nil
		t[a] = (not t[a]) or nil
		if next(t) == nil then t = { ["All"] = true } end
	end
	currentSettings.TargetAreas = t
	SAECfg.targetAreas = t
	saveStuff()
	table.clear(State.blacklistedEggs)
end)

local rarityList = {
	"All", "1 - Common", "2 - Uncommon", "3 - Rare", "4 - Epic",
	"5 - Legendary", "6 - Mythic", "7 - Cosmic", "8 - Secret",
	"9 - Eternal", "10 - Divine"
}
UI.Info(pSteal, "Min Rarity  ·  only steal eggs at or above this rarity")
Chips(pSteal, 3, rarityList, function(r) return currentSettings.MinRarity == r end, function(r)
	currentSettings.MinRarity = r
	SAECfg.minRarity = r
	saveStuff()
	table.clear(State.blacklistedEggs)
end)

-- ---------- Treadmill ----------
cfgToggle(pTread, "Auto Treadmill  ·  gain speed while idle", "AutoTreadmill", "autoTreadmill")

-- ---------- UFO Event ----------
cfgToggle(pUFO, "Auto UFO  ·  decode, tractor beam, rewards", "AutoUFO", "autoUFO", fetchUfo)
cfgToggle(pUFO, "Collect UFO Debris  ·  space rocks", "UFORocks", "ufoRocks", fetchUfo)
cfgToggle(pUFO, "Farm Rare UFO  ·  mothership, vault, staff", "UFORare", "ufoRare", fetchUfo, true)
cfgToggle(pUFO, "Auto Trade Debris  ·  at the Alien Camp", "UFOTrade", "ufoTrade", fetchUfo)
cfgToggle(pUFO, "Teleport If Far From Egg  ·  UFO eggs", "UFOTp", "ufoTp")

-- ---------- Enchanted / Bloom Event ----------
cfgToggle(pBloom, "Auto Butterfly Bloom  ·  catch butterflies", "AutoCatchButterfly", "autoCatchButterfly")
UI.Info(pBloom, "Catch Mode  ·  stand in the center or chase on the ground")
Chips(pBloom, 2, {"Stand", "Chase"}, function(m) return (currentSettings.BloomCatchMode or "Stand") == m end, function(m)
	currentSettings.BloomCatchMode = m
	SAECfg.bloomCatchMode = m
	saveStuff()
end)
UI.Info(pBloom, "Catch Priority  ·  order used in Chase mode")
Chips(pBloom, 2, {"Rarest", "Nearest"}, function(m) return (currentSettings.BloomCatchPriority or "Rarest") == m end, function(m)
	currentSettings.BloomCatchPriority = m
	SAECfg.bloomCatchPriority = m
	saveStuff()
end)
UI.Slider(pBloom, "Catch Speed (Chase mode)", 100, 600, math.clamp(tonumber(currentSettings.ButterflySpeed) or 320, 100, 600), function(v)
	SAECfg.butterflySpeed = v
	currentSettings.ButterflySpeed = v
	saveStuff()
end, "", 10)
cfgToggle(pBloom, "Auto Trade Up  ·  butterfly machine in the tree", "AutoTradeUp", "autoTradeUp")
cfgToggle(pBloom, "Smart Trade For Essence  ·  exact counts only", "BloomSmartTrade", "bloomSmartTrade", nil, true)
cfgToggle(pBloom, "Auto Craft Essence  ·  mutation shrine", "AutoCraftEssence", "autoCraftEssence")
cfgToggle(pBloom, "Auto Wisp Quest  ·  accept, progress, claim", "AutoWispQuest", "autoWispQuest")

-- ---------- Upgrades ----------
cfgToggle(pUpg, "Auto Upgrade Treadmill  ·  buy next tier", "AutoUpgradeTreadmill", "autoUpgradeTreadmill")
cfgToggle(pUpg, "Auto Upgrade Base  ·  homestead expansion", "AutoUpgradeBase", "autoUpgradeBase")

-- ---------- Task Priority ----------
UI.Info(pPrio, "Tasks higher in the list run first when several have work to do.")
local prioHolder = new("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = nextOrder(pPrio)}, pPrio)
new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, prioHolder)
local renderPriority
local function savePrio(list) currentSettings.TaskPriorities = list saveStuff() end
renderPriority = function()
	for _, c in ipairs(prioHolder:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	for i, name in ipairs(PriorityManager.List) do
		local r = new("Frame", {BackgroundColor3 = TILE, BackgroundTransparency = 0.12, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = i}, prioHolder)
		corner(r, 8) stroke(r)
		label(r, {Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -130, 1, 0), Text = i .. ".  " .. name})
		local function mk(txt, xoff, fn)
			local b = new("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, xoff, 0.5, 0), Size = UDim2.fromOffset(48, 26), BackgroundColor3 = ACCENT,
				Text = txt, TextColor3 = PAPER, Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = false}, r)
			corner(b, 6)
			b.MouseButton1Click:Connect(fn)
		end
		mk("Down", -8, function() if PriorityManager:MoveDown(i, savePrio) then renderPriority() end end)
		mk("Up", -62, function() if PriorityManager:MoveUp(i, savePrio) then renderPriority() end end)
	end
end
renderPriority()

-- ---------- Steal Panel ----------
local spSort = "Value (Money/s)"
local panelStatus = UI.Info(pPanel, "Scanning eggs...")
Chips(pPanel, 3, {"Value (Money/s)", "Rarity", "Size"}, function(s) return spSort == s end, function(s)
	spSort = s
	State.spSortChoice = s
	State.forcePanelRender = true
end)
local panelHolder = new("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = nextOrder(pPanel)}, pPanel)
new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, panelHolder)

local function syncStealButtons()
	for uid, b in pairs(State.activeStealButtons) do
		if b and b.Parent then
			local active = State.targetedSpecificUid == uid
			b.Text = active and "Stop Steal" or "Steal"
			b.BackgroundColor3 = active and BAD or ACCENT
			b.TextColor3 = active and INK or PAPER
		end
	end
end

local lastPanelSig = ""
local function renderStealPanel(force)
	local items = getStealPanelEggItems()
	table.sort(items, function(a, b)
		if spSort == "Rarity" then
			if a.Rank ~= b.Rank then return a.Rank > b.Rank end
		elseif spSort == "Size" then
			if a.Scale ~= b.Scale then return a.Scale > b.Scale end
		end
		if a.Value ~= b.Value then return a.Value > b.Value end
		return tostring(a.Uid) < tostring(b.Uid)
	end)
	local shown = math.min(#items, 40)
	local parts = { spSort }
	for i = 1, shown do parts[#parts + 1] = tostring(items[i].Uid) end
	local sig = table.concat(parts, "|")
	panelStatus.Text = (#items == 0) and "No eggs found yet. They appear when you are inside Steal An Egg."
		or ("Showing " .. shown .. " of " .. #items .. " eggs  ·  tap Steal to go get one")
	if sig == lastPanelSig and not force then syncStealButtons() return end
	lastPanelSig = sig

	for _, c in ipairs(panelHolder:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	table.clear(State.activeStealButtons)
	for i = 1, shown do
		local it = items[i]
		local r = new("Frame", {BackgroundColor3 = TILE, BackgroundTransparency = 0.12, Size = UDim2.new(1, 0, 0, 48), LayoutOrder = i}, panelHolder)
		corner(r, 8) stroke(r)
		label(r, {Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -120, 0, 18), Text = it.Name .. "  ·  " .. it.Rarity, Font = Enum.Font.GothamBold, TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd})
		label(r, {Position = UDim2.fromOffset(12, 26), Size = UDim2.new(1, -120, 0, 16), Text = formatMoneyPerSec(it.Value) .. "  ·  " .. it.Area .. "  ·  x" .. string.format("%.2f", it.Scale),
			TextSize = 11, TextColor3 = MUTED, TextTruncate = Enum.TextTruncate.AtEnd})
		local btn = new("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(88, 28), BackgroundColor3 = ACCENT,
			Text = "Steal", TextColor3 = PAPER, Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = false}, r)
		corner(btn, 6)
		State.activeStealButtons[it.Uid] = btn
		btn.MouseButton1Click:Connect(function()
			if State.targetedSpecificUid == it.Uid then
				State.targetedSpecificUid = nil
				abortStealRoutine()
			else
				if State.isStealingActive then abortStealRoutine() end
				State.targetedSpecificUid = it.Uid
				State.blacklistedEggs[it.Uid] = nil
			end
			syncStealButtons()
		end)
	end
	syncStealButtons()
end

UI.Button(pPanel, "Refresh egg list", function() pcall(renderStealPanel, true) end)

task.spawn(function()
	while SAEAlive do
		task.wait(1.5)
		if not SAEAlive then break end
		local page = tabs["Steal An Egg"]
		if page and page.Visible and win.Visible and pPanel.Visible and not State.isStealingActive then
			pcall(renderStealPanel, State.forcePanelRender)
			State.forcePanelRender = false
		elseif page and page.Visible and win.Visible and pPanel.Visible then
			pcall(syncStealButtons)
		end
	end
end)

-- ---------- cleanup on Forge.Unload() ----------
addCleanup(function()
	SAEAlive = false
	WorkerScheduler.IsActive = false
	pcall(abortStealRoutine)
	pcall(cleanupFlightState)
	pcall(function() ShieldManager:UnmuteUGI() ShieldManager:UndoSwap() end)
	pcall(function() StealUIManager:Unlock() end)
	pcall(function() saeCharConn:Disconnect() end)
	table.clear(SAECfg)
end)

end)
if not ok then warn("[FORGE] Steal An Egg tab failed to load: " .. tostring(err)) end
end)

-- ============================ ANIMATIONS + EMOTES (ported from Forge - Anemo) ============================
do
	local ok, err = pcall(function()
		local ContentProvider = svc("ContentProvider")
		local AvatarEditorService = svc("AvatarEditorService")
		local LocalPlayer = LP

		-- shared state (same names as the original script so the ported logic works unchanged)
		local currentEmoteTrack = nil
		local animCache = {}      -- [assetId] = Animation instance (preloaded)
		local packBusy = false
		local originalIds = {}    -- [Animation instance] = original AnimationId
		local selectedPack = nil  -- last animation pack table, re-applied on respawn

	local function getHumanoid()
		local char = LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then return hum end
		return nil
	end

	local function stopAnimation()
		if currentEmoteTrack then
			local old = currentEmoteTrack
			currentEmoteTrack = nil
			pcall(function() old:Stop(0); old:Destroy() end)
			return true
		end
		return false
	end

	-- Cached Animation instances so a click never has to build/load anything first
	local function getEmoteAnimation(assetId)
		local anim = animCache[assetId]
		if not anim then
			anim = Instance.new("Animation")
			anim.AnimationId = "rbxassetid://" .. assetId
			animCache[assetId] = anim
		end
		return anim
	end

	-- Preload a batch of emote animations in the background (called when results appear)
	local function preloadEmotes(ids)
		local list = {}
		for _, id in ipairs(ids) do table.insert(list, getEmoteAnimation(id)) end
		task.spawn(function()
			pcall(function() ContentProvider:PreloadAsync(list) end)
		end)
	end

	-- Fallback: Roblox's own emote loader (still plays on our own Animator)
	local function playEmoteFallback(hum, assetId, label)
		-- remember what is already playing so we can tell if the emote started even when the loader reports failure
		local animator = hum:FindFirstChildOfClass("Animator")
		local before = {}
		if animator then
			local okB, list = pcall(function() return animator:GetPlayingAnimationTracks() end)
			if okB then for _, t in ipairs(list) do before[t] = true end end
		end
		local ok, played, track2 = pcall(function()
			return hum:PlayEmoteAndGetAnimTrackById(assetId)
		end)
		if ok and played and track2 then
			currentEmoteTrack = track2
			notify("Playing: " .. label)
			track2.Stopped:Connect(function()
				if currentEmoteTrack == track2 then currentEmoteTrack = nil end
			end)
			return
		end
		-- the loader said no, but the emote may still be playing: look for a new action-priority track
		task.spawn(function()
			local found
			for _ = 1, 6 do
				task.wait(0.1)
				if animator and animator.Parent then
					local okP, list = pcall(function() return animator:GetPlayingAnimationTracks() end)
					if okP then
						for _, t in ipairs(list) do
							if not before[t] and t.Priority.Value >= Enum.AnimationPriority.Action.Value then found = t break end
						end
					end
				end
				if found then break end
			end
			if found then
				currentEmoteTrack = found
				notify("Playing: " .. label)
				found.Stopped:Connect(function()
					if currentEmoteTrack == found then currentEmoteTrack = nil end
				end)
			else
				notify(label .. " could not be played (R15 only, may need ownership).")
			end
		end)
	end

	-- Roblox-made default emotes (from Roblox's own Animate script, always available)
	local needsFallback = {} -- [assetId] = true once we know the direct load never works for it (catalog emotes), so we skip straight to the fast path
	local ROBLOX_EMOTES = {
		{ id = 507770239, label = "Roblox: Wave"    },
		{ id = 507770453, label = "Roblox: Point"   },
		{ id = 507771019, label = "Roblox: Dance"   },
		{ id = 507776043, label = "Roblox: Dance 2" },
		{ id = 507777268, label = "Roblox: Dance 3" },
		{ id = 507770818, label = "Roblox: Laugh"   },
		{ id = 507770677, label = "Roblox: Cheer"   },
	}

	-- Plays a catalog emote on the local Animator. Switching is instant: the previous
	-- track is stopped with 0 fade and destroyed, the new one plays at Action4 with 0 fade-in.
	local function playCatalogEmote(assetId, label)
		if currentEmoteTrack then
			pcall(function() currentEmoteTrack:Stop(0); currentEmoteTrack:Destroy() end)
			currentEmoteTrack = nil
		end

		local hum = getHumanoid()
		if not hum then notify("No living character found."); return end
		local animator = hum:FindFirstChildOfClass("Animator")
		if not animator then notify("No Animator found on your character."); return end

		-- catalog emotes can't be loaded directly: go straight to Roblox's own emote loader (no waiting)
		if needsFallback[assetId] then
			playEmoteFallback(hum, assetId, label)
			return
		end

		local ok, newTrack = pcall(function()
			return animator:LoadAnimation(getEmoteAnimation(assetId))
		end)
		if not ok or not newTrack then
			playEmoteFallback(hum, assetId, label)
			return
		end

		newTrack.Priority = Enum.AnimationPriority.Action4
		currentEmoteTrack = newTrack
		newTrack:Play(0)
		notify("Playing: " .. label)

		newTrack.Stopped:Connect(function()
			if currentEmoteTrack == newTrack then currentEmoteTrack = nil end
			pcall(function() newTrack:Destroy() end)
		end)

		-- Watchdog: if the asset isn't directly playable (Length stays 0), switch to the fallback loader after a split second
		-- (this used to wait 3 seconds). The id is remembered so the next play skips this step entirely.
		task.delay(0.3, function()
			if currentEmoteTrack == newTrack and newTrack.Length == 0 then
				needsFallback[assetId] = true
				pcall(function() newTrack:Stop(0); newTrack:Destroy() end)
				currentEmoteTrack = nil
				if hum.Parent then playEmoteFallback(hum, assetId, label) end
			end
		end)
	end
	----------------------------------------------------------------------------
	-- Official Roblox R15 animation packs (built in, no web lookups)
	-- Source: Roblox Creator Docs, "Use animations" > Catalog animations.
	-- idle = { Animation1, Animation2 } for the Animate script.
	----------------------------------------------------------------------------
	local PACKS = {
		Astronaut  = { idle = { 891621366, 891633237 }, walk = 891636393, run = 891636393, jump = 891627522, fall = 891617961, climb = 891609353, swim = 891639666, swimidle = 891663592 },
		Bubbly     = { idle = { 910004836, 910009958 }, walk = 910034870, run = 910025107, jump = 910016857, fall = 910001910, climb = 909997997, swim = 910028158, swimidle = 910030921 },
		Cartoony   = { idle = { 742637544, 742638445 }, walk = 742640026, run = 742638842, jump = 742637942, fall = 742637151, climb = 742636889, swim = 742639220, swimidle = 742639812 },
		Elder      = { idle = { 845397899, 845400520 }, walk = 845403856, run = 845386501, jump = 845398858, fall = 845396048, climb = 845392038, swim = 845401742, swimidle = 845403127 },
		Knight     = { idle = { 657595757, 657568135 }, walk = 657552124, run = 657564596, jump = 658409194, fall = 657600338, climb = 658360781, swim = 657560551, swimidle = 657557095 },
		Levitation = { idle = { 616006778, 616008087 }, walk = 616013216, run = 616010382, jump = 616008936, fall = 616005863, climb = 616003713, swim = 616011509, swimidle = 616012453 },
		Mage       = { idle = { 707742142, 707855907 }, walk = 707897309, run = 707861613, jump = 707853694, fall = 707829716, climb = 707826056, swim = 707876443, swimidle = 707894699 },
		Ninja      = { idle = { 656117400, 656118341 }, walk = 656121766, run = 656118852, jump = 656117878, fall = 656115606, climb = 656114359, swim = 656119721, swimidle = 656121397 },
		Oldschool  = { idle = { 5319828216, 5319831086 }, walk = 5319847204, run = 5319844329, jump = 5319841935, fall = 5319839762, climb = 5319816685 }, -- no swim IDs verified: swim keeps your default
		Pirate     = { idle = { 750781874, 750782770 }, walk = 750785693, run = 750783738, jump = 750782230, fall = 750780242, climb = 750779899, swim = 750784579, swimidle = 750785176 },
		Robot      = { idle = { 616088211, 616089559 }, walk = 616095330, run = 616091570, jump = 616090535, fall = 616087089, climb = 616086039, swim = 616092998, swimidle = 616094091 },
		Rthro      = { idle = { 2510197257, 2510196951 }, walk = 2510202577, run = 2510198475, jump = 2510197830, fall = 2510195892, climb = 2510192778, swim = 2510199791, swimidle = 2510201162 },
		Stylish    = { idle = { 616136790, 616138447 }, walk = 616146177, run = 616140816, jump = 616139451, fall = 616134815, climb = 616133594, swim = 616143378, swimidle = 616144772 },
		Superhero  = { idle = { 616111295, 616113536 }, walk = 616122287, run = 616117076, jump = 616115533, fall = 616108001, climb = 616104706, swim = 616119360, swimidle = 616120861 },
		Toy        = { idle = { 782841498, 782845736 }, walk = 782843345, run = 782842708, jump = 782847020, fall = 782846423, climb = 782843869, swim = 782844582, swimidle = 782845186 },
		Vampire    = { idle = { 1083445855, 1083450166 }, walk = 1083473930, run = 1083462077, jump = 1083455352, fall = 1083443587, climb = 1083439238, swim = 1083464683, swimidle = 1083467779 },
		Werewolf   = { idle = { 1083195517, 1083214717 }, walk = 1083178339, run = 1083216690, jump = 1083218792, fall = 1083189019, climb = 1083182000, swim = 1083222527, swimidle = 1083225406 },
		Zombie     = { idle = { 616158929, 616160636 }, walk = 616168032, run = 616163682, jump = 616161997, fall = 616157476, climb = 616156119, swim = 616165109, swimidle = 616166655 },
	}

	-- "Default" is special: it restores whatever your character's Animate script had originally
	local PACK_NAMES = {}
	for name in pairs(PACKS) do table.insert(PACK_NAMES, name) end
	table.sort(PACK_NAMES)
	table.insert(PACK_NAMES, 1, "Default")

	----------------------------------------------------------------------------
	-- Apply packs through the character's Animate script
	----------------------------------------------------------------------------
	local function getAnimate()
		local char = LocalPlayer.Character
		return char and char:FindFirstChild("Animate")
	end

	-- Stop every playing track, then toggle Animate off/on so it re-reads the new IDs
	local function restartAnimate(animate)
		pcall(function()
			local hum = getHumanoid()
			local animator = hum and hum:FindFirstChildOfClass("Animator")
			if animator then
				for _, t in ipairs(animator:GetPlayingAnimationTracks()) do t:Stop(0) end
			end
			currentEmoteTrack = nil
			animate.Disabled = true
			task.wait(0.1)
			animate.Disabled = false
		end)
	end

	-- Which Animate-script animations each slot controls
	local SLOT_ORDER = { "idle", "walk", "run", "jump", "fall", "climb", "swim", "swimidle" }
	local SLOT_LABELS = {
		idle = "Idle", walk = "Walk", run = "Run", jump = "Jump",
		fall = "Fall", climb = "Climb", swim = "Swim", swimidle = "Swim idle",
	}
	local SLOT_TARGETS = {
		idle     = { { "idle", "Animation1" }, { "idle", "Animation2" } },
		walk     = { { "walk", "WalkAnim" } },
		run      = { { "run", "RunAnim" } },
		jump     = { { "jump", "JumpAnim" } },
		fall     = { { "fall", "FallAnim" } },
		climb    = { { "climb", "ClimbAnim" } },
		swim     = { { "swim", "Swim" } },
		swimidle = { { "swimidle", "SwimIdle" }, { "swim", "SwimIdle" } }, -- 2nd only exists in some versions
	}
	local slotOverrides = {}  -- [slot] = id (number) or { id1, id2 } for idle; layered on top of the pack

	local function setAnimId(animate, folderName, animName, id)
		if typeof(id) ~= "number" then return 0 end
		local folder = animate:FindFirstChild(folderName)
		local anim = folder and folder:FindFirstChild(animName)
		if anim and anim:IsA("Animation") then
			if originalIds[anim] == nil then originalIds[anim] = anim.AnimationId end
			anim.AnimationId = "rbxassetid://" .. id
			return 1
		end
		return 0
	end

	-- value: a number, or a table { a, b } (idle has two animations)
	local function writeSlot(animate, slot, value)
		local targets = SLOT_TARGETS[slot]
		if not targets or value == nil then return 0 end
		local count = 0
		for i, target in ipairs(targets) do
			local id = value
			if typeof(value) == "table" then id = value[i] or value[1] end
			count += setAnimId(animate, target[1], target[2], id)
		end
		return count
	end

	local function restoreOriginals()
		local restored = 0
		for anim, original in pairs(originalIds) do
			if anim.Parent then
				anim.AnimationId = original
				restored += 1
			end
		end
		return restored
	end

	-- Rebuilds the animations from scratch: originals -> selected pack -> per-slot overrides
	local function applyAll()
		local animate = getAnimate()
		if not animate then return 0 end

		restoreOriginals()

		local count = 0
		if selectedPack then
			for _, slot in ipairs(SLOT_ORDER) do
				count += writeSlot(animate, slot, selectedPack[slot])
			end
		end
		for slot, value in pairs(slotOverrides) do
			count += writeSlot(animate, slot, value)
		end

		restartAnimate(animate)
		return count
	end

	local function resetLocalAnimations()
		local animate = getAnimate()
		local restored = restoreOriginals()
		originalIds = {}
		selectedPack = nil
		slotOverrides = {}
		if animate and restored > 0 then restartAnimate(animate) end
		return restored
	end

	local activePackName = "Default"
	local refreshPackMarks = function() end
	local refreshSlotMarks = function() end

	local function selectPackInner(name)
		if name == "Default" then
			local restored = resetLocalAnimations()
			activePackName = "Default"
			notify(restored > 0 and "Animations reset to default." or "Animations are already default.")
			return
		end

		local pack = PACKS[name]
		local hum = getHumanoid()
		if not pack then return end
		if not hum then notify("No living character found."); return end
		if hum.RigType ~= Enum.HumanoidRigType.R15 then
			notify("Your character is R6. These R15 packs can't apply to it.")
			return
		end

		local animate = getAnimate()
		if not animate then
			notify("No Animate script on your character (this game uses custom animations).")
			return
		end

		selectedPack = pack
		slotOverrides = {}
		local n = applyAll()
		if n > 0 then
			activePackName = name
			notify("Applied " .. name .. " animations.")
		else
			notify("This game's Animate script has an unexpected layout.")
		end
	end

	local function selectPack(name)
		if packBusy then return end
		packBusy = true
		local ok, err = pcall(selectPackInner, name)
		if not ok then
			warn("[Forge - Anemo] Applying pack failed: " .. tostring(err))
			notify("Could not apply that pack.")
		end
		refreshPackMarks()
		refreshSlotMarks()
		packBusy = false
	end

	----------------------------------------------------------------------------
	-- Per-slot custom animations (idle / walk / run / jump / ... from any ID or pack)
	----------------------------------------------------------------------------
	local function parseAnimId(text)
		local digits = tostring(text):match("(%d+)")
		if digits and #digits >= 5 then return tonumber(digits) end
		return nil
	end

	-- false only when Roblox explicitly reports the asset can't be fetched
	local function animationLoads(id)
		local anim = Instance.new("Animation")
		anim.AnimationId = "rbxassetid://" .. id
		local ok = true
		pcall(function()
			ContentProvider:PreloadAsync({ anim }, function(_, status)
				if status == Enum.AssetFetchStatus.Failure or status == Enum.AssetFetchStatus.TimedOut then
					ok = false
				end
			end)
		end)
		anim:Destroy()
		return ok
	end

	local function setSlot(slot, value, message)
		if packBusy then return end
		packBusy = true
		local ok, err = pcall(function()
			if not getHumanoid() then notify("No living character found."); return end
			if not getAnimate() then notify("No Animate script on your character."); return end
			local previous = slotOverrides[slot]
			slotOverrides[slot] = value
			if applyAll() > 0 then
				notify(message)
			else
				slotOverrides[slot] = previous
				notify("Couldn't find the " .. SLOT_LABELS[slot] .. " slot in your Animate script.")
			end
		end)
		if not ok then
			warn("[Forge - Anemo] Setting slot failed: " .. tostring(err))
			notify("Could not apply that animation.")
		end
		refreshSlotMarks()
		packBusy = false
	end

	local function clearSlot(slot)
		if packBusy then return end
		packBusy = true
		pcall(function()
			if slot == nil then slotOverrides = {} else slotOverrides[slot] = nil end
			if getAnimate() then applyAll() end
			notify(slot and (SLOT_LABELS[slot] .. " slot reset.") or "All custom slots reset.")
		end)
		refreshSlotMarks()
		packBusy = false
	end
		-- ---------- respawn handling ----------
		local runningConn
		local function onCharacterAdded(char)
			currentEmoteTrack = nil
			originalIds = {} -- new character = new Animate script instances
			if runningConn then runningConn:Disconnect() runningConn = nil end
			local h = char:WaitForChild("Humanoid", 10)
			if not h then return end
			-- cancel the current emote as soon as you start moving
			runningConn = h.Running:Connect(function(speed)
				if speed > 0.5 and currentEmoteTrack then stopAnimation() end
			end)
			-- re-apply the chosen pack once the Animate script has loaded
			if selectedPack or next(slotOverrides) then
				local animate = char:WaitForChild("Animate", 10)
				if animate then
					animate:WaitForChild("idle", 5)
					task.wait(0.5)
					if LocalPlayer.Character == char and (selectedPack or next(slotOverrides)) then applyAll() end
				end
			end
		end
		conn(LP.CharacterAdded:Connect(onCharacterAdded))
		if LP.Character then task.spawn(onCharacterAdded, LP.Character) end
		addCleanup(function()
			stopAnimation()
			if runningConn then runningConn:Disconnect() end
			task.spawn(function() pcall(resetLocalAnimations) end)
		end)

		-- ============ ANIMATIONS category ============
		local pAnim = addCategory("Animations", "Animations", "Animations / Packs / Custom slots")
		UI.Info(pAnim, "Packs are R15 only. They are written into your Animate script and re-applied after every respawn. Everyone in the server sees them.")
		local packStatus = UI.Info(pAnim, "Active pack: Default")
		refreshPackMarks = function() packStatus.Text = "Active pack: " .. activePackName end

		UI.Header(pAnim, "Full packs")
		for _, name in ipairs(PACK_NAMES) do
			UI.Button(pAnim, name == "Default" and "Default (reset animations)" or name, function() task.spawn(selectPack, name) end)
		end

		UI.Header(pAnim, "Per-slot custom")
		local chosen = "idle"
		local slotInfo = UI.Info(pAnim, "")
		local slotBtn
		refreshSlotMarks = function()
			slotInfo.Text = "Selected slot: " .. SLOT_LABELS[chosen] .. (slotOverrides[chosen] and "  (custom set)" or "  (default / pack)")
			if slotBtn then slotBtn.Text = "Slot: " .. SLOT_LABELS[chosen] .. "  (tap to change)" end
		end
		slotBtn = UI.Button(pAnim, "Slot: Idle  (tap to change)", function()
			local idx = table.find(SLOT_ORDER, chosen) or 1
			chosen = SLOT_ORDER[idx % #SLOT_ORDER + 1]
			refreshSlotMarks()
		end)
		UI.Input(pAnim, "Animation ID (numbers)", "Apply", function(txt)
			task.spawn(function()
				local id = parseAnimId(txt)
				if not id then notify("Enter a valid animation ID (numbers only).") return end
				notify("Checking animation...")
				if not animationLoads(id) then notify("That animation can't be loaded (wrong ID or not public).") return end
				setSlot(chosen, id, SLOT_LABELS[chosen] .. " animation set to " .. id .. ".")
			end)
		end)
		UI.Button(pAnim, "Reset this slot", function() task.spawn(clearSlot, chosen) end)
		UI.Button(pAnim, "Reset all slots", function() task.spawn(clearSlot, nil) end)
		UI.Header(pAnim, "Use one pack's animation for the selected slot")
		for _, name in ipairs(PACK_NAMES) do
			if name ~= "Default" then
				UI.Button(pAnim, name, function()
					local value = PACKS[name][chosen]
					if value == nil then notify(name .. " has no " .. string.lower(SLOT_LABELS[chosen]) .. " animation.") return end
					task.spawn(setSlot, chosen, value, SLOT_LABELS[chosen] .. " set to " .. name .. ".")
				end)
			end
		end
		refreshSlotMarks()


	end)
	if not ok then
		warn("[FORGE] animations/emotes error: " .. tostring(err))
		notify("Animations failed to load (see console)")
	end
end

-- ============================ THEME TAB: presets + background image changer ============================
do
	local ok, err = pcall(function()
		local pTheme = addCategory("Theme", "Theme", "Theme / Presets / Background")
		local BLACK = Color3.new(0, 0, 0)

		-- ---------- preset builder ----------
		local function C(r, g, b) return Color3.fromRGB(r, g, b) end
		local function mk(accent, accent2, tint, bgA, bgB, bgC)
			local function t(a) return BLACK:Lerp(tint, a) end
			return {
				PAPER = t(0.10), SIDE = t(0.16), TILE = t(0.24), HOVER = t(0.40), LINE = t(0.62),
				MUTED = C(196, 196, 206):Lerp(tint, 0.25), ACCENT = accent, ACCENT2 = accent2, bg = {bgA, bgB, bgC},
			}
		end
		local PRESETS, ORDER = {}, {}
		local function add(name, th) PRESETS[name] = th ORDER[#ORDER + 1] = name end

		add("Mono (default)", {
			PAPER = C(8, 8, 10), SIDE = C(14, 14, 16), TILE = C(22, 22, 26), HOVER = C(42, 42, 48), LINE = C(84, 84, 92), MUTED = C(160, 160, 168),
			ACCENT = C(240, 240, 244), ACCENT2 = C(125, 125, 133), bg = {C(6, 6, 8), C(105, 105, 112), C(245, 245, 247)},
		})
		add("Pure Black", mk(C(255, 255, 255), C(150, 150, 150), C(70, 70, 70), C(0, 0, 0), C(26, 26, 26), C(0, 0, 0)))
		add("Silver", mk(C(230, 230, 235), C(150, 150, 160), C(100, 104, 116), C(14, 15, 18), C(92, 96, 108), C(30, 32, 38)))
		add("Steel", mk(C(203, 213, 225), C(100, 116, 139), C(90, 105, 125), C(10, 12, 16), C(72, 84, 102), C(24, 28, 36)))
		add("Midnight Violet", mk(C(167, 139, 250), C(99, 102, 241), C(90, 70, 190), C(8, 6, 20), C(40, 24, 90), C(12, 18, 48)))
		add("Lavender", mk(C(196, 181, 253), C(139, 92, 246), C(130, 100, 200), C(12, 8, 22), C(60, 44, 110), C(22, 16, 44)))
		add("Amethyst", mk(C(216, 180, 254), C(147, 51, 234), C(120, 50, 190), C(10, 4, 20), C(70, 24, 120), C(24, 8, 44)))
		add("Galaxy", mk(C(129, 140, 248), C(236, 72, 153), C(80, 70, 180), C(4, 2, 16), C(40, 16, 96), C(70, 12, 60)))
		add("Synthwave", mk(C(255, 113, 206), C(1, 205, 254), C(120, 50, 200), C(14, 4, 32), C(70, 20, 110), C(20, 10, 60)))
		add("Neon Pink", mk(C(255, 45, 170), C(0, 229, 255), C(180, 30, 130), C(16, 2, 14), C(90, 10, 70), C(8, 20, 40)))
		add("Cyber Cyan", mk(C(34, 211, 238), C(217, 70, 239), C(30, 150, 190), C(4, 6, 18), C(10, 60, 90), C(40, 10, 70)))
		add("Ocean", mk(C(56, 189, 248), C(14, 116, 220), C(30, 110, 190), C(4, 10, 24), C(8, 52, 98), C(6, 24, 52)))
		add("Arctic", mk(C(186, 230, 253), C(125, 211, 252), C(110, 170, 210), C(6, 12, 20), C(30, 70, 110), C(10, 24, 40)))
		add("Aqua", mk(C(103, 232, 249), C(8, 145, 178), C(20, 140, 170), C(2, 12, 16), C(8, 70, 90), C(4, 28, 38)))
		add("Mint", mk(C(110, 231, 183), C(20, 184, 166), C(40, 160, 140), C(4, 14, 14), C(14, 84, 80), C(6, 30, 34)))
		add("Emerald", mk(C(52, 211, 153), C(5, 150, 105), C(20, 150, 100), C(3, 14, 10), C(6, 70, 48), C(4, 26, 22)))
		add("Forest", mk(C(134, 239, 172), C(22, 101, 52), C(40, 110, 60), C(3, 10, 5), C(24, 70, 38), C(8, 28, 16)))
		add("Matrix", mk(C(0, 255, 102), C(0, 143, 57), C(0, 120, 50), C(0, 6, 2), C(0, 50, 20), C(0, 14, 6)))
		add("Toxic Lime", mk(C(163, 230, 53), C(77, 124, 15), C(110, 170, 30), C(6, 12, 2), C(40, 70, 6), C(14, 24, 4)))
		add("Gold", mk(C(250, 204, 21), C(202, 138, 4), C(170, 130, 20), C(14, 10, 2), C(84, 60, 6), C(28, 20, 4)))
		add("Sunrise", mk(C(253, 224, 71), C(251, 146, 60), C(210, 150, 40), C(18, 10, 2), C(110, 70, 10), C(54, 22, 6)))
		add("Sunset", mk(C(251, 146, 60), C(244, 63, 94), C(200, 90, 50), C(22, 8, 6), C(120, 40, 24), C(60, 12, 40)))
		add("Lava", mk(C(255, 120, 30), C(220, 38, 38), C(200, 70, 20), C(12, 2, 0), C(110, 30, 6), C(40, 6, 2)))
		add("Crimson", mk(C(248, 81, 73), C(185, 28, 28), C(190, 40, 40), C(16, 4, 4), C(88, 14, 14), C(30, 6, 10)))
		add("Blood Moon", mk(C(239, 68, 68), C(127, 29, 29), C(150, 30, 30), C(8, 0, 0), C(70, 6, 6), C(20, 0, 4)))
		add("Ruby", mk(C(244, 63, 94), C(159, 18, 57), C(170, 30, 70), C(14, 2, 6), C(84, 10, 36), C(28, 4, 14)))
		add("Rose Pink", mk(C(244, 114, 182), C(190, 24, 93), C(190, 60, 130), C(20, 6, 14), C(104, 20, 66), C(34, 8, 30)))
		add("Sakura", mk(C(255, 183, 197), C(244, 114, 182), C(200, 120, 150), C(24, 10, 16), C(110, 50, 76), C(46, 20, 34)))
		add("Coffee", mk(C(214, 170, 130), C(146, 98, 62), C(130, 90, 60), C(14, 9, 6), C(84, 56, 38), C(30, 20, 14)))
		add("Nord", mk(C(136, 192, 208), C(94, 129, 172), C(76, 86, 106), C(30, 34, 44), C(59, 66, 82), C(36, 41, 51)))
		add("Dracula", mk(C(189, 147, 249), C(255, 121, 198), C(98, 114, 164), C(22, 22, 32), C(68, 71, 90), C(40, 42, 54)))

		-- ---------- saved settings ----------
		local fsOk = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
		local SAVE = "FORGE/theme.json"
		local state = {preset = "Mono (default)", custom = "", bg = "", opacity = 60, bgOn = true, effects = true}
		local function persist()
			if not fsOk then return end
			pcall(function()
				if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder("FORGE") then makefolder("FORGE") end
				writefile(SAVE, HttpService:JSONEncode(state))
			end)
		end

		-- ---------- apply a theme to every part of the GUI ----------
		local function keyOf(c) return math.floor(c.R * 255 + 0.5) * 65536 + math.floor(c.G * 255 + 0.5) * 256 + math.floor(c.B * 255 + 0.5) end
		local statusLabel
		local function applyTheme(th, name)
			local old = {PAPER, SIDE, TILE, HOVER, LINE, MUTED, ACCENT, ACCENT2}
			PAPER, SIDE, TILE, HOVER, LINE, MUTED, ACCENT, ACCENT2 = th.PAPER, th.SIDE, th.TILE, th.HOVER, th.LINE, th.MUTED, th.ACCENT, th.ACCENT2
			local new = {PAPER, SIDE, TILE, HOVER, LINE, MUTED, ACCENT, ACCENT2}
			do
				local oldBtn, oldNote = LT.Button, LT.Notification
				LT.Background, LT.Primary, LT.Row, LT.Hover, LT.Track, LT.Muted, LT.Accent = PAPER, SIDE, TILE, HOVER, LINE, MUTED, ACCENT
				LT.Button, LT.Notification = TILE:Lerp(HOVER, 0.5), SIDE
				old[#old + 1], new[#new + 1] = oldBtn, LT.Button
				old[#old + 1], new[#new + 1] = oldNote, LT.Notification
			end
			local map = {}
			for i = 1, #old do map[keyOf(old[i])] = new[i] end
			local function m(c) return map[keyOf(c)] end
			task.spawn(function()
				local n = 0
				for _, d in ipairs(allGuiDescendants()) do
					n += 1
					if n % 300 == 0 then RunService.Heartbeat:Wait() end
					pcall(function()
						if d:IsA("GuiObject") then
							local c = m(d.BackgroundColor3)
							if c then d.BackgroundColor3 = c end
							if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
								local c2 = m(d.TextColor3)
								if c2 then d.TextColor3 = c2 end
							end
							if d:IsA("ScrollingFrame") then
								local c3 = m(d.ScrollBarImageColor3)
								if c3 then d.ScrollBarImageColor3 = c3 end
							end
						elseif d:IsA("UIStroke") then
							local c = m(d.Color)
							if c then d.Color = c end
						elseif d:IsA("UIGradient") then
							local kps, changed, nk = d.Color.Keypoints, false, {}
							for i, k in ipairs(kps) do
								local c = m(k.Value)
								nk[i] = ColorSequenceKeypoint.new(k.Time, c or k.Value)
								if c then changed = true end
							end
							if changed then d.Color = ColorSequence.new(nk) end
						end
					end)
				end
				bgGrad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, th.bg[2]), ColorSequenceKeypoint.new(0.4, th.bg[2]:Lerp(th.PAPER, 0.6)), ColorSequenceKeypoint.new(1, th.PAPER),
				})
			end)
			if name and statusLabel then statusLabel.Text = "Current theme: " .. name end
		end

		local function applyPreset(name)
			local th = PRESETS[name]
			if not th then return end
			state.preset, state.custom = name, ""
			applyTheme(th, name)
			persist()
			notify("Theme: " .. name)
		end

		-- ---------- UI: presets ----------
		UI.Header(pTheme, "Presets")
		statusLabel = UI.Info(pTheme, "Current theme: Mono (default)")
		local idx = 1
		UI.Button(pTheme, "Next preset", function()
			idx = idx % #ORDER + 1
			applyPreset(ORDER[idx])
		end)
		UI.Button(pTheme, "Random preset", function()
			idx = math.random(1, #ORDER)
			applyPreset(ORDER[idx])
		end)
		UI.Input(pTheme, "Custom accent color (#RRGGBB)", "Apply", function(txt)
			local hex = string.match(tostring(txt or ""), "#?(%x%x%x%x%x%x)")
			if not hex then notify("Use a hex color like #ff4d6d") return end
			local accent = C(tonumber(string.sub(hex, 1, 2), 16), tonumber(string.sub(hex, 3, 4), 16), tonumber(string.sub(hex, 5, 6), 16))
			local th = mk(accent, accent:Lerp(BLACK, 0.4), accent:Lerp(BLACK, 0.35), BLACK:Lerp(accent, 0.06), BLACK:Lerp(accent, 0.3), BLACK:Lerp(accent, 0.12))
			state.custom = "#" .. hex
			applyTheme(th, "Custom #" .. hex)
			persist()
		end)
		UI.Header(pTheme, "All presets (" .. #ORDER .. ")")
		for i, name in ipairs(ORDER) do
			UI.Button(pTheme, name, function() idx = i applyPreset(name) end)
		end

		-- ---------- UI: background changer ----------
		UI.Header(pTheme, "Background image")
		UI.Info(pTheme, "Paste an image link (PNG / JPG) or a Roblox asset id (rbxassetid://123 or just the number). Links need an executor that supports file saving.")

		local fileCounter = 0
		local function showImage(img)
			bgImage.Image = img
			bgImage.Visible = state.bgOn and img ~= ""
		end
		local function httpGet(url)
			local env = (type(getgenv) == "function" and getgenv()) or _G
			local req = env.request or env.http_request or (env.syn and env.syn.request) or (env.http and env.http.request) or (env.fluxus and env.fluxus.request)
			if req then
				local okR, res = pcall(req, {Url = url, Method = "GET"})
				if okR and res and res.Body and (res.StatusCode == nil or res.StatusCode == 200) then return res.Body end
			end
			local okG, body = pcall(function() return game:HttpGet(url) end)
			if okG and type(body) == "string" then return body end
		end
		local function setBackground(src, quiet)
			src = string.gsub(tostring(src or ""), "^%s+", "")
			src = string.gsub(src, "%s+$", "")
			state.bg = src
			if src == "" then showImage("") persist() return end
			local id = string.match(src, "^rbxassetid://(%d+)$") or string.match(src, "^(%d+)$") or string.match(src, "[?&]id=(%d+)")
			if id then
				showImage("rbxassetid://" .. id)
				persist()
				if not quiet then notify("Background set (asset " .. id .. ")") end
			elseif string.match(src, "^rbxasset://") or string.match(src, "^rbxthumb://") then
				showImage(src)
				persist()
			elseif string.match(src, "^https?://") then
				local getAsset = (type(getcustomasset) == "function" and getcustomasset) or (type(getsynasset) == "function" and getsynasset)
				if not (getAsset and fsOk) then notify("This executor can't load image links. Use an rbxassetid instead.") return end
				if not quiet then notify("Downloading image...") end
				task.spawn(function()
					local body = httpGet(src)
					if not body or #body < 100 then notify("Couldn't download that link") return end
					local ext
					if string.sub(body, 1, 4) == "\137PNG" then ext = ".png" elseif string.sub(body, 1, 2) == "\255\216" then ext = ".jpg" end
					if not ext then notify("Only PNG or JPG images work") return end
					fileCounter += 1
					local path = "FORGE/bg_" .. os.time() .. "_" .. fileCounter .. ext
					local okW = pcall(function()
						if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder("FORGE") then makefolder("FORGE") end
						writefile(path, body)
					end)
					if not okW then notify("Couldn't save the image file") return end
					local okA, asset = pcall(getAsset, path)
					if not okA or not asset then notify("Couldn't load the saved image") return end
					showImage(asset)
					persist()
					if not quiet then notify("Background set") end
				end)
			else
				notify("Enter a link starting with https:// or an asset id")
			end
		end

		UI.Input(pTheme, "Image link or rbxassetid", "Apply", function(txt) setBackground(txt) end)
		UI.Slider(pTheme, "Image opacity", 5, 100, state.opacity, function(v)
			state.opacity = v
			bgImage.ImageTransparency = 1 - v / 100
			persist()
		end, "%", 1)
		UI.Toggle(pTheme, "Show background image", true, function(on)
			state.bgOn = on
			bgImage.Visible = on and bgImage.Image ~= ""
			persist()
		end)
		UI.Button(pTheme, "Clear background image", function() setBackground("") notify("Background cleared") end)
		UI.Toggle(pTheme, "Animated background effects", true, function(on)
			state.effects = on
			fx.Visible = on
			persist()
		end)

		-- ---------- restore the last used theme / background ----------
		if fsOk then
			pcall(function()
				if isfile(SAVE) then
					local data = HttpService:JSONDecode(readfile(SAVE))
					if type(data) == "table" then
						if type(data.opacity) == "number" then state.opacity = data.opacity bgImage.ImageTransparency = 1 - data.opacity / 100 end
						if data.bgOn == false then state.bgOn = false end
						if data.effects == false then state.effects = false fx.Visible = false end
						if type(data.custom) == "string" and data.custom ~= "" then
							local hex = string.match(data.custom, "#?(%x%x%x%x%x%x)")
							if hex then
								local accent = C(tonumber(string.sub(hex, 1, 2), 16), tonumber(string.sub(hex, 3, 4), 16), tonumber(string.sub(hex, 5, 6), 16))
								state.custom = "#" .. hex
								applyTheme(mk(accent, accent:Lerp(BLACK, 0.4), accent:Lerp(BLACK, 0.35), BLACK:Lerp(accent, 0.06), BLACK:Lerp(accent, 0.3), BLACK:Lerp(accent, 0.12)), "Custom #" .. hex)
							end
						elseif type(data.preset) == "string" and PRESETS[data.preset] then
							state.preset = data.preset
							applyTheme(PRESETS[data.preset], data.preset)
						end
						if type(data.bg) == "string" and data.bg ~= "" then task.delay(0.5, function() setBackground(data.bg, true) end) end
					end
				end
			end)
		end
	end)
	if not ok then
		warn("[FORGE] theme tab error: " .. tostring(err))
		notify("Theme tab failed to load (see console)")
	end
end

-- ============================ PRESETS TAB: Roblox lighting / weather presets ============================
do
	local ok, err = pcall(function()
		local pPre = addCategory("Presets", "Presets", "Presets / Lighting / Weather")
		local function C(r, g, b) return Color3.fromRGB(r, g, b) end

		-- ---------- preset data ----------
		local PRES, GROUPS = {}, {}
		local function group(title, list) GROUPS[#GROUPS + 1] = {title = title, list = list} end
		local function def(name, p) PRES[name] = p end

		def("Sunrise", {Clock = 6.2, Bri = 2.2, Amb = C(120, 80, 70), Out = C(200, 130, 90), Fog = C(255, 170, 110), FogEnd = 1500, Shift = C(255, 170, 100),
			At = {D = 0.3, O = 0.25, Col = C(255, 190, 140), Dec = C(255, 130, 90), G = 0.6, H = 1.5},
			CC = {B = 0.02, Ct = 0.1, S = 0.15, T = C(255, 225, 200)}, Bloom = {I = 0.5, S = 30, T = 0.85}, Rays = {I = 0.25, S = 0.8}})
		def("Day", {Clock = 14, Bri = 3, Amb = C(140, 140, 140), Out = C(160, 170, 190), Fog = C(192, 215, 255), FogEnd = 100000,
			At = {D = 0.25, O = 0, Col = C(199, 210, 230), Dec = C(106, 112, 125), G = 0, H = 1},
			CC = {B = 0, Ct = 0.05, S = 0.1, T = C(255, 255, 255)}, Bloom = {I = 0.2, S = 24, T = 1}, Rays = {I = 0.1, S = 0.6}})
		def("Golden Hour", {Clock = 17.4, Bri = 2.4, Amb = C(130, 90, 60), Out = C(210, 150, 90), Fog = C(255, 190, 120), FogEnd = 2200, Shift = C(255, 190, 110),
			At = {D = 0.3, O = 0.3, Col = C(255, 200, 150), Dec = C(255, 150, 80), G = 0.7, H = 1.8},
			CC = {B = 0.03, Ct = 0.12, S = 0.2, T = C(255, 230, 195)}, Bloom = {I = 0.6, S = 32, T = 0.8}, Rays = {I = 0.3, S = 0.9}})
		def("Sunset", {Clock = 18.2, Bri = 2, Amb = C(110, 60, 80), Out = C(200, 100, 90), Fog = C(255, 120, 80), FogEnd = 1500, Shift = C(255, 120, 80),
			At = {D = 0.35, O = 0.3, Col = C(255, 150, 100), Dec = C(140, 60, 90), G = 0.8, H = 2},
			CC = {B = 0, Ct = 0.1, S = 0.2, T = C(255, 200, 180)}, Bloom = {I = 0.6, S = 30, T = 0.8}, Rays = {I = 0.3, S = 0.9}})
		def("Night", {Clock = 0, Bri = 0.6, Amb = C(20, 25, 50), Out = C(30, 40, 80), Fog = C(10, 14, 30), FogEnd = 800, Shift = C(60, 70, 140),
			At = {D = 0.35, O = 0, Col = C(30, 40, 90), Dec = C(10, 12, 30), G = 0, H = 2},
			CC = {B = -0.05, Ct = 0.1, S = -0.05, T = C(200, 215, 255)}, Bloom = {I = 0.3, S = 24, T = 0.9}})
		group("Time of day", {"Sunrise", "Day", "Golden Hour", "Sunset", "Night"})

		def("Ocean", {Clock = 12, Bri = 1.6, Amb = C(0, 70, 100), Out = C(20, 110, 150), Fog = C(0, 100, 140), FogEnd = 160,
			At = {D = 0.45, O = 0, Col = C(40, 150, 200), Dec = C(0, 60, 100), G = 0, H = 3},
			CC = {B = -0.02, Ct = 0.05, S = 0.2, T = C(180, 235, 255)}, Bloom = {I = 0.3, S = 24, T = 0.9}, Weather = "bubbles"})
		def("Snow", {Clock = 12.5, Bri = 2, Amb = C(150, 160, 175), Out = C(200, 210, 225), Fog = C(225, 232, 240), FogEnd = 350,
			At = {D = 0.4, O = 0, Col = C(235, 240, 248), Dec = C(200, 210, 225), G = 0, H = 2.5},
			CC = {B = 0.05, Ct = 0, S = -0.15, T = C(235, 242, 255)}, Weather = "snow"})
		def("Foggy", {Clock = 10, Bri = 1.2, Amb = C(120, 125, 130), Out = C(170, 175, 180), Fog = C(190, 195, 200), FogEnd = 180,
			At = {D = 0.6, O = 0, Col = C(190, 195, 200), Dec = C(150, 155, 160), G = 0, H = 3},
			CC = {B = 0, Ct = -0.05, S = -0.2, T = C(240, 244, 248)}})
		def("Desert", {Clock = 13, Bri = 3.2, Amb = C(170, 130, 90), Out = C(220, 180, 130), Fog = C(240, 205, 160), FogEnd = 2500,
			At = {D = 0.25, O = 0, Col = C(240, 200, 150), Dec = C(200, 150, 100), G = 0, H = 1.5},
			CC = {B = 0, Ct = 0.1, S = 0.15, T = C(255, 235, 200)}, Rays = {I = 0.2, S = 0.7}})
		def("Autumn", {Clock = 16.5, Bri = 2.2, Amb = C(130, 80, 40), Out = C(200, 130, 70), Fog = C(240, 170, 100), FogEnd = 1800,
			At = {D = 0.3, O = 0.2, Col = C(240, 180, 120), Dec = C(180, 100, 50), G = 0.3, H = 1.6},
			CC = {B = 0, Ct = 0.08, S = 0.25, T = C(255, 215, 180)}})
		group("Weather & places", {"Ocean", "Snow", "Foggy", "Desert", "Autumn"})

		def("Horror", {Clock = 0, Bri = 0.3, Amb = C(35, 5, 5), Out = C(25, 0, 0), Fog = C(20, 0, 0), FogEnd = 120,
			At = {D = 0.55, O = 0, Col = C(40, 0, 0), Dec = C(0, 0, 0), G = 0, H = 4},
			CC = {B = -0.1, Ct = 0.35, S = -0.5, T = C(255, 170, 170)}, Bloom = {I = 0.2, S = 20, T = 1}, Weather = "dust", Flicker = true})
		def("Blood Moon", {Clock = 1, Bri = 0.7, Amb = C(70, 10, 10), Out = C(110, 20, 20), Fog = C(60, 0, 0), FogEnd = 600,
			At = {D = 0.4, O = 0, Col = C(140, 20, 20), Dec = C(60, 0, 0), G = 0, H = 2.5},
			CC = {B = 0, Ct = 0.15, S = 0.1, T = C(255, 180, 180)}, Bloom = {I = 0.5, S = 26, T = 0.9}})
		def("Toxic", {Clock = 22, Bri = 0.8, Amb = C(20, 60, 10), Out = C(40, 90, 20), Fog = C(50, 110, 20), FogEnd = 300,
			At = {D = 0.5, O = 0, Col = C(80, 160, 30), Dec = C(30, 70, 10), G = 0, H = 3},
			CC = {B = 0, Ct = 0.2, S = 0.3, T = C(200, 255, 180)}, Bloom = {I = 0.4, S = 24, T = 0.9}, Weather = "dust"})
		def("Neon", {Clock = 0, Bri = 1, Amb = C(60, 0, 90), Out = C(0, 60, 100), Fog = C(30, 0, 60), FogEnd = 700,
			At = {D = 0.3, O = 0, Col = C(120, 0, 200), Dec = C(30, 0, 80), G = 0, H = 2},
			CC = {B = 0, Ct = 0.2, S = 0.5, T = C(230, 200, 255)}, Bloom = {I = 1.2, S = 40, T = 0.7}})
		group("Spooky & neon", {"Horror", "Blood Moon", "Toxic", "Neon"})

		-- ---------- weather particles ----------
		local TEX = "rbxasset://textures/particles/sparkles_main.dds"
		local KINDS = {
			snow = {off = Vector3.new(0, 32, 0), dir = Enum.NormalId.Bottom, rate = 260, speed = NumberRange.new(3, 6), life = NumberRange.new(6, 8), size = 0.35,
				color = C(255, 255, 255), accel = Vector3.new(0, -3, 0), trans = 0.1, spread = Vector2.new(12, 12)},
			bubbles = {off = Vector3.new(0, -14, 0), dir = Enum.NormalId.Top, rate = 50, speed = NumberRange.new(2, 5), life = NumberRange.new(5, 7), size = 0.3,
				color = C(180, 230, 255), accel = Vector3.new(0, 1, 0), trans = 0.35, spread = Vector2.new(15, 15)},
			dust = {off = Vector3.new(0, 6, 0), dir = Enum.NormalId.Bottom, rate = 25, speed = NumberRange.new(0.3, 1), life = NumberRange.new(8, 10), size = 0.12,
				color = C(200, 180, 170), accel = Vector3.new(0, 0, 0), trans = 0.55, spread = Vector2.new(180, 180)},
		}
		local weatherScale, curKind, fxPart, emitter, followCon = 1, nil, nil, nil, nil
		local function setWeather(kind)
			if kind == curKind then
				if emitter then emitter.Rate = KINDS[kind].rate * weatherScale end
				return
			end
			curKind = kind
			if followCon then followCon:Disconnect() followCon = nil end
			if emitter then emitter:Destroy() emitter = nil end
			if fxPart then fxPart:Destroy() fxPart = nil end
			if not kind then return end
			local k = KINDS[kind]
			fxPart = Instance.new("Part")
			fxPart.Name = "FORGE_Weather"
			fxPart.Anchored, fxPart.CanCollide, fxPart.CanQuery, fxPart.CanTouch = true, false, false, false
			fxPart.Transparency = 1
			fxPart.Size = Vector3.new(80, 1, 80)
			fxPart.Parent = Workspace.CurrentCamera or Workspace
			emitter = Instance.new("ParticleEmitter")
			emitter.Texture = TEX
			emitter.Color = ColorSequence.new(k.color)
			emitter.Size = NumberSequence.new(k.size)
			emitter.Lifetime = k.life
			emitter.Speed = k.speed
			emitter.Acceleration = k.accel
			emitter.EmissionDirection = k.dir
			emitter.SpreadAngle = k.spread
			emitter.Rotation = NumberRange.new(0, 360)
			emitter.RotSpeed = NumberRange.new(-40, 40)
			emitter.LightEmission = 0.3
			emitter.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, k.trans), NumberSequenceKeypoint.new(0.85, k.trans), NumberSequenceKeypoint.new(1, 1)})
			emitter.Rate = k.rate * weatherScale
			emitter.Parent = fxPart
			followCon = RunService.Heartbeat:Connect(function()
				local cam = Workspace.CurrentCamera
				if cam and fxPart then
					if fxPart.Parent ~= cam then fxPart.Parent = cam end
					fxPart.CFrame = CFrame.new(cam.CFrame.Position + k.off)
				end
			end)
		end

		-- ---------- lighting ----------
		local LKEYS = {"Ambient", "OutdoorAmbient", "Brightness", "ClockTime", "ColorShift_Top", "ColorShift_Bottom", "ExposureCompensation", "FogColor", "FogEnd", "FogStart"}
		local orig, current = nil, nil
		local function snapshot()
			if orig then return end
			orig = {L = {}}
			for _, k in ipairs(LKEYS) do orig.L[k] = Lighting[k] end
			local a = Lighting:FindFirstChildOfClass("Atmosphere")
			if a and a.Name ~= "FORGE_Atmos" then
				orig.A = {inst = a, Density = a.Density, Offset = a.Offset, Color = a.Color, Decay = a.Decay, Glare = a.Glare, Haze = a.Haze}
			end
		end
		local function getFx(class, name)
			local o = Lighting:FindFirstChild("FORGE_" .. name)
			if o and o.ClassName == class then return o end
			o = Instance.new(class)
			o.Name = "FORGE_" .. name
			o.Parent = Lighting
			return o
		end
		local function tw(inst, props, t)
			if t <= 0 then
				for k, v in pairs(props) do pcall(function() inst[k] = v end) end
			else
				TweenService:Create(inst, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), props):Play()
			end
		end

		local statusLabel
		local function applyPreset(name, instant)
			local P = PRES[name]
			if not P then return end
			snapshot()
			local t = instant and 0 or 1.6
			local black = Color3.new(0, 0, 0)
			tw(Lighting, {Ambient = P.Amb, OutdoorAmbient = P.Out, Brightness = P.Bri, ClockTime = P.Clock, FogColor = P.Fog, FogStart = 0, FogEnd = P.FogEnd,
				ColorShift_Top = P.Shift or black, ColorShift_Bottom = black, ExposureCompensation = P.Exp or 0}, t)
			local at = P.At
			if at then
				local atm = (orig.A and orig.A.inst.Parent and orig.A.inst) or getFx("Atmosphere", "Atmos")
				tw(atm, {Density = at.D, Offset = at.O, Color = at.Col, Decay = at.Dec, Glare = at.G, Haze = at.H}, t)
			end
			local cc = P.CC or {B = 0, Ct = 0, S = 0, T = C(255, 255, 255)}
			tw(getFx("ColorCorrectionEffect", "CC"), {Brightness = cc.B, Contrast = cc.Ct, Saturation = cc.S, TintColor = cc.T}, t)
			local bl = P.Bloom or {I = 0, S = 24, T = 2}
			tw(getFx("BloomEffect", "Bloom"), {Intensity = bl.I, Size = bl.S, Threshold = bl.T}, t)
			local rs = P.Rays or {I = 0, S = 0.5}
			tw(getFx("SunRaysEffect", "Rays"), {Intensity = rs.I, Spread = rs.S}, t)
			setWeather(P.Weather)
			current = name
			if statusLabel then statusLabel.Text = "Active preset: " .. name end
		end

		local function resetLighting()
			if not orig then notify("Nothing to reset yet") return end
			current = nil
			tw(Lighting, orig.L, 1.2)
			if orig.A and orig.A.inst.Parent then
				local a = orig.A
				tw(a.inst, {Density = a.Density, Offset = a.Offset, Color = a.Color, Decay = a.Decay, Glare = a.Glare, Haze = a.Haze}, 1.2)
			end
			for _, n in ipairs({"Atmos", "CC", "Bloom", "Rays"}) do
				local o = Lighting:FindFirstChild("FORGE_" .. n)
				if o then
					task.delay(1.3, function() if o.Parent then o:Destroy() end end)
				end
			end
			setWeather(nil)
			if statusLabel then statusLabel.Text = "Active preset: none (game default)" end
			notify("Lighting reset to the game's default")
		end

		-- ---------- UI ----------
		UI.Header(pPre, "Roblox presets")
		statusLabel = UI.Info(pPre, "Active preset: none (game default)")
		for _, g in ipairs(GROUPS) do
			UI.Header(pPre, g.title)
			for _, name in ipairs(g.list) do
				UI.Button(pPre, name, function() applyPreset(name, false) notify("Preset: " .. name) end)
			end
		end

		UI.Header(pPre, "Options")
		local keep = false
		UI.Toggle(pPre, "Keep preset active (re-apply if the game changes lighting)", false, function(on) keep = on end)
		UI.Slider(pPre, "Weather density", 0, 300, 100, function(v)
			weatherScale = v / 100
			if emitter and curKind then emitter.Rate = KINDS[curKind].rate * weatherScale end
		end, "%", 5)
		UI.Button(pPre, "Reset to game default", resetLighting)

		-- horror flicker + keep-alive loops
		local alive = true
		task.spawn(function()
			while alive do
				task.wait(1)
				if keep and current then pcall(applyPreset, current, true) end
			end
		end)
		task.spawn(function()
			while alive do
				task.wait(0.4 + math.random() * 2.2)
				local P = current and PRES[current]
				if P and P.Flicker then
					local b = Lighting.Brightness
					Lighting.Brightness = b * 0.1
					task.wait(0.04 + math.random() * 0.08)
					Lighting.Brightness = P.Bri
				end
			end
		end)
		addCleanup(function()
			alive = false
			if orig then
				pcall(function() for k, v in pairs(orig.L) do Lighting[k] = v end end)
				if orig.A and orig.A.inst.Parent then
					local a = orig.A
					pcall(function() a.inst.Density, a.inst.Offset, a.inst.Color, a.inst.Decay, a.inst.Glare, a.inst.Haze = a.Density, a.Offset, a.Color, a.Decay, a.Glare, a.Haze end)
				end
			end
			for _, n in ipairs({"Atmos", "CC", "Bloom", "Rays"}) do
				local o = Lighting:FindFirstChild("FORGE_" .. n)
				if o then o:Destroy() end
			end
			setWeather(nil)
		end)
	end)
	if not ok then
		warn("[FORGE] presets tab error: " .. tostring(err))
		notify("Presets tab failed to load (see console)")
	end
end


-- ============================ public api ============================
local function pageOf(cat) return Cats[cat] and Cats[cat].page end
Forge.Toggle = function(cat, ...) return UI.Toggle(pageOf(cat), ...) end
Forge.Slider = function(cat, ...) return UI.Slider(pageOf(cat), ...) end
Forge.Button = function(cat, ...) return UI.Button(pageOf(cat), ...) end
Forge.Input = function(cat, ...) return UI.Input(pageOf(cat), ...) end
Forge.Header = function(cat, ...) return UI.Header(pageOf(cat), ...) end
Forge.Info = function(cat, ...) return UI.Info(pageOf(cat), ...) end
Forge.Notify = notify
Forge.AddCleanup = addCleanup
Forge.TeleportTo = teleportTo
Forge.Version = "LUME"

function Forge.Unload()
	for i = #Cleanups, 1, -1 do pcall(Cleanups[i]) end
	for _, c in ipairs(Conns) do pcall(function() c:Disconnect() end) end
	pcall(function() LW:Destroy() end)
	pcall(function() gui:Destroy() end)
	pcall(function() espFolder:Destroy() end)
	genv.LUMEHub = nil
end

genv.LUMEHub = Forge
notify("LUME loaded")

end
local okE, errE = pcall(runEra2)
if not okE then
	warn("[LUME] feature load error:\n" .. tostring(errE))
	pcall(function() LUME:Notify({Title = "LUME", Content = "A feature failed to load (see console): " .. tostring(errE):sub(1, 120), Type = "error", Duration = 8}) end)
end

end, debug.traceback)

if not ok then
	warn("[LUME] failed to load:\n" .. tostring(err))
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {
			Title = "LUME error", Text = tostring(err):sub(1, 180), Duration = 12,
		})
	end)
end

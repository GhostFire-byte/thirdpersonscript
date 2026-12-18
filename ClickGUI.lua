--[[
	ClickGUI — minimal, modern, smooth UI library for Roblox
	--------------------------------------------------------
	Usage:

		local ClickGUI = loadstring(game:HttpGet("..."))() -- or require(script.ClickGUI)

		local Window = ClickGUI:CreateWindow("My Menu")

		local Tab = Window:AddTab("Main")

		Tab:AddButton("Click me", function()
			print("clicked")
		end)

		Tab:AddToggle("Enable Thing", false, function(state)
			print("toggle:", state)
		end)

		Tab:AddSlider("Speed", 0, 100, 16, function(value)
			print("slider:", value)
		end)

		Tab:AddDropdown("Mode", {"Alpha", "Beta", "Gamma"}, "Alpha", function(choice)
			print("dropdown:", choice)
		end)

		Tab:AddKeybind("Toggle UI", Enum.KeyCode.RightShift, function()
			Window:Toggle()
		end)

	Press RightShift (default) to show/hide. Drag the top bar to move the window.
]]

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-------------------------------------------------
-- Theme
-------------------------------------------------
local Theme = {
	Background = Color3.fromRGB(22, 22, 26),
	Panel      = Color3.fromRGB(28, 28, 33),
	Element    = Color3.fromRGB(36, 36, 42),
	ElementHover = Color3.fromRGB(44, 44, 52),
	Accent     = Color3.fromRGB(120, 130, 255),
	Text       = Color3.fromRGB(235, 235, 240),
	SubText    = Color3.fromRGB(150, 150, 160),
	Stroke     = Color3.fromRGB(45, 45, 52),
}

local FONT = Enum.Font.Gotham
local FONT_BOLD = Enum.Font.GothamSemibold

local TWEEN_FAST = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_SMOOTH = TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

-------------------------------------------------
-- Helpers
-------------------------------------------------
local function new(class, props)
	local inst = Instance.new(class)
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	if props and props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

local function corner(parent, radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius or 8), Parent = parent })
end

local function stroke(parent, color, thickness)
	return new("UIStroke", {
		Color = color or Theme.Stroke,
		Thickness = thickness or 1,
		Parent = parent,
	})
end

local function tween(obj, info, props)
	local t = TweenService:Create(obj, info, props)
	t:Play()
	return t
end

local function makeDraggable(dragHandle, target)
	local dragging, dragStart, startPos

	dragHandle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = target.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			target.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end
	end)
end

-------------------------------------------------
-- Library
-------------------------------------------------
local ClickGUI = {}
ClickGUI.__index = ClickGUI

function ClickGUI:CreateWindow(title, options)
	options = options or {}
	local size = options.Size or UDim2.fromOffset(520, 340)
	local toggleKey = options.ToggleKey or Enum.KeyCode.RightShift

	-- Remove any previous instance to allow re-execution
	local existing = PlayerGui:FindFirstChild("ClickGUI")
	if existing then existing:Destroy() end

	local ScreenGui = new("ScreenGui", {
		Name = "ClickGUI",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = PlayerGui,
	})

	local Main = new("Frame", {
		Name = "Main",
		Size = size,
		Position = UDim2.new(0.5, -size.X.Offset / 2, 0.5, -size.Y.Offset / 2),
		BackgroundColor3 = Theme.Background,
		Parent = ScreenGui,
	})
	corner(Main, 10)
	stroke(Main, Theme.Stroke, 1)

	-- Soft drop shadow via ImageLabel (optional, purely decorative)
	local Shadow = new("ImageLabel", {
		Name = "Shadow",
		BackgroundTransparency = 1,
		Image = "rbxassetid://1316045217",
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 0.55,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(10, 10, 118, 118),
		Size = UDim2.new(1, 60, 1, 60),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = -1,
		Parent = Main,
	})

	-- Top bar
	local TopBar = new("Frame", {
		Name = "TopBar",
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundColor3 = Theme.Panel,
		Parent = Main,
	})
	corner(TopBar, 10)
	-- mask bottom corners of topbar
	new("Frame", {
		Size = UDim2.new(1, 0, 0, 10),
		Position = UDim2.new(0, 0, 1, -10),
		BackgroundColor3 = Theme.Panel,
		BorderSizePixel = 0,
		Parent = TopBar,
	})

	local Title = new("TextLabel", {
		Text = title or "ClickGUI",
		Font = FONT_BOLD,
		TextSize = 15,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 16, 0, 0),
		Size = UDim2.new(1, -32, 1, 0),
		Parent = TopBar,
	})

	local Dot = new("Frame", {
		Size = UDim2.fromOffset(8, 8),
		Position = UDim2.new(1, -20, 0.5, -4),
		BackgroundColor3 = Theme.Accent,
		Parent = TopBar,
	})
	corner(Dot, 4)

	makeDraggable(TopBar, Main)

	-- Tab bar (left column)
	local TabBar = new("Frame", {
		Name = "TabBar",
		Size = UDim2.new(0, 130, 1, -40),
		Position = UDim2.new(0, 0, 0, 40),
		BackgroundColor3 = Theme.Panel,
		Parent = Main,
	})
	new("Frame", { -- separator line
		Size = UDim2.new(0, 1, 1, 0),
		Position = UDim2.new(1, -1, 0, 0),
		BackgroundColor3 = Theme.Stroke,
		BorderSizePixel = 0,
		Parent = TabBar,
	})

	local TabList = new("UIListLayout", {
		Padding = UDim.new(0, 4),
		Parent = new("Frame", {
			Name = "TabListHolder",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, -16, 1, -16),
			Position = UDim2.new(0, 8, 0, 8),
			Parent = TabBar,
		}),
	})
	local TabListHolder = TabBar.TabListHolder

	-- Content area
	local Content = new("Frame", {
		Name = "Content",
		Size = UDim2.new(1, -130, 1, -40),
		Position = UDim2.new(0, 130, 0, 40),
		BackgroundTransparency = 1,
		Parent = Main,
	})

	local Window = setmetatable({
		ScreenGui = ScreenGui,
		Main = Main,
		TabListHolder = TabListHolder,
		Content = Content,
		Tabs = {},
		_visible = true,
	}, { __index = ClickGUI })

	-- Toggle visibility with key
	UserInputService.InputBegan:Connect(function(input, gpe)
		if gpe then return end
		if input.KeyCode == toggleKey then
			Window:Toggle()
		end
	end)

	return Window
end

function ClickGUI:Toggle()
	self._visible = not self._visible
	if self._visible then
		self.Main.Visible = true
		self.Main.Size = UDim2.new(self.Main.Size.X.Scale, self.Main.Size.X.Offset, 0, 0)
		tween(self.Main, TWEEN_SMOOTH, { Size = self._fullSize or self.Main.Size })
	else
		self._fullSize = self.Main.Size
		local t = tween(self.Main, TWEEN_FAST, { Size = UDim2.new(self.Main.Size.X.Scale, self.Main.Size.X.Offset, 0, 0) })
		t.Completed:Connect(function()
			if not self._visible then
				self.Main.Visible = false
			end
		end)
	end
end

-------------------------------------------------
-- Tabs
-------------------------------------------------
function ClickGUI:AddTab(name)
	local Button = new("TextButton", {
		Text = name,
		Font = FONT,
		TextSize = 14,
		TextColor3 = Theme.SubText,
		BackgroundColor3 = Theme.Element,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 32),
		AutoButtonColor = false,
		Parent = self.TabListHolder,
	})
	corner(Button, 6)

	local Page = new("ScrollingFrame", {
		Name = name .. "Page",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -16, 1, -16),
		Position = UDim2.new(0, 8, 0, 8),
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = Theme.Accent,
		Visible = false,
		Parent = self.Content,
	})
	local Layout = new("UIListLayout", {
		Padding = UDim.new(0, 8),
		Parent = Page,
	})

	local Tab = {
		Button = Button,
		Page = Page,
		Window = self,
	}

	local function selectTab()
		for _, t in pairs(self.Tabs) do
			t.Page.Visible = false
			tween(t.Button, TWEEN_FAST, { BackgroundTransparency = 1, TextColor3 = Theme.SubText })
		end
		Page.Visible = true
		tween(Button, TWEEN_FAST, { BackgroundTransparency = 0, TextColor3 = Theme.Text })
	end

	Button.MouseButton1Click:Connect(selectTab)
	Button.MouseEnter:Connect(function()
		if not Page.Visible then
			tween(Button, TWEEN_FAST, { TextColor3 = Theme.Text })
		end
	end)
	Button.MouseLeave:Connect(function()
		if not Page.Visible then
			tween(Button, TWEEN_FAST, { TextColor3 = Theme.SubText })
		end
	end)

	table.insert(self.Tabs, Tab)
	if #self.Tabs == 1 then
		selectTab()
	end

	-------------------------------------------------
	-- Tab element constructors
	-------------------------------------------------
	function Tab:AddButton(text, callback)
		local Btn = new("TextButton", {
			Text = text,
			Font = FONT,
			TextSize = 14,
			TextColor3 = Theme.Text,
			BackgroundColor3 = Theme.Element,
			AutoButtonColor = false,
			Size = UDim2.new(1, 0, 0, 36),
			Parent = Page,
		})
		corner(Btn, 8)
		stroke(Btn, Theme.Stroke, 1)

		Btn.MouseEnter:Connect(function()
			tween(Btn, TWEEN_FAST, { BackgroundColor3 = Theme.ElementHover })
		end)
		Btn.MouseLeave:Connect(function()
			tween(Btn, TWEEN_FAST, { BackgroundColor3 = Theme.Element })
		end)
		Btn.MouseButton1Click:Connect(function()
			tween(Btn, TweenInfo.new(0.08), { BackgroundColor3 = Theme.Accent })
			task.delay(0.1, function()
				tween(Btn, TWEEN_FAST, { BackgroundColor3 = Theme.Element })
			end)
			if callback then
				local ok, err = pcall(callback)
				if not ok then warn("[ClickGUI] Button callback error:", err) end
			end
		end)

		return Btn
	end

	function Tab:AddToggle(text, default, callback)
		local state = default or false

		local Holder = new("Frame", {
			BackgroundColor3 = Theme.Element,
			Size = UDim2.new(1, 0, 0, 36),
			Parent = Page,
		})
		corner(Holder, 8)
		stroke(Holder, Theme.Stroke, 1)

		new("TextLabel", {
			Text = text,
			Font = FONT,
			TextSize = 14,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 12, 0, 0),
			Size = UDim2.new(1, -60, 1, 0),
			Parent = Holder,
		})

		local Switch = new("Frame", {
			Size = UDim2.fromOffset(38, 20),
			Position = UDim2.new(1, -50, 0.5, -10),
			BackgroundColor3 = state and Theme.Accent or Theme.Stroke,
			Parent = Holder,
		})
		corner(Switch, 10)

		local Knob = new("Frame", {
			Size = UDim2.fromOffset(16, 16),
			Position = state and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8),
			BackgroundColor3 = Color3.new(1, 1, 1),
			Parent = Switch,
		})
		corner(Knob, 8)

		local Click = new("TextButton", {
			Text = "",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, 0),
			Parent = Holder,
		})

		local function setState(v, fire)
			state = v
			tween(Switch, TWEEN_FAST, { BackgroundColor3 = state and Theme.Accent or Theme.Stroke })
			tween(Knob, TWEEN_FAST, { Position = state and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8) })
			if fire and callback then
				local ok, err = pcall(callback, state)
				if not ok then warn("[ClickGUI] Toggle callback error:", err) end
			end
		end

		Click.MouseButton1Click:Connect(function()
			setState(not state, true)
		end)

		if default then
			setState(true, false)
		end

		return { Set = function(_, v) setState(v, true) end, Get = function() return state end }
	end

	function Tab:AddSlider(text, min, max, default, callback)
		min, max = min or 0, max or 100
		default = math.clamp(default or min, min, max)

		local Holder = new("Frame", {
			BackgroundColor3 = Theme.Element,
			Size = UDim2.new(1, 0, 0, 46),
			Parent = Page,
		})
		corner(Holder, 8)
		stroke(Holder, Theme.Stroke, 1)

		local Label = new("TextLabel", {
			Text = text,
			Font = FONT,
			TextSize = 14,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 12, 0, 6),
			Size = UDim2.new(1, -80, 0, 18),
			Parent = Holder,
		})

		local ValueLabel = new("TextLabel", {
			Text = tostring(default),
			Font = FONT_BOLD,
			TextSize = 14,
			TextColor3 = Theme.Accent,
			TextXAlignment = Enum.TextXAlignment.Right,
			BackgroundTransparency = 1,
			Position = UDim2.new(1, -60, 0, 6),
			Size = UDim2.new(0, 48, 0, 18),
			Parent = Holder,
		})

		local Track = new("Frame", {
			BackgroundColor3 = Theme.Stroke,
			Position = UDim2.new(0, 12, 0, 30),
			Size = UDim2.new(1, -24, 0, 6),
			Parent = Holder,
		})
		corner(Track, 3)

		local Fill = new("Frame", {
			BackgroundColor3 = Theme.Accent,
			Size = UDim2.new((default - min) / (max - min), 0, 1, 0),
			Parent = Track,
		})
		corner(Fill, 3)

		local dragging = false
		local function updateFromX(xPos)
			local rel = math.clamp((xPos - Track.AbsolutePosition.X) / Track.AbsoluteSize.X, 0, 1)
			local value = math.floor(min + (max - min) * rel + 0.5)
			Fill.Size = UDim2.new(rel, 0, 1, 0)
			ValueLabel.Text = tostring(value)
			if callback then
				local ok, err = pcall(callback, value)
				if not ok then warn("[ClickGUI] Slider callback error:", err) end
			end
		end

		Track.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				updateFromX(input.Position.X)
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				updateFromX(input.Position.X)
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end)

		return Holder
	end

	function Tab:AddDropdown(text, options, default, callback)
		options = options or {}
		local selected = default or options[1]
		local open = false

		local Holder = new("Frame", {
			BackgroundColor3 = Theme.Element,
			ClipsDescendants = true,
			Size = UDim2.new(1, 0, 0, 36),
			Parent = Page,
		})
		corner(Holder, 8)
		stroke(Holder, Theme.Stroke, 1)

		new("TextLabel", {
			Text = text,
			Font = FONT,
			TextSize = 14,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 12, 0, 0),
			Size = UDim2.new(1, -90, 0, 36),
			Parent = Holder,
		})

		local SelectedLabel = new("TextLabel", {
			Text = selected,
			Font = FONT_BOLD,
			TextSize = 14,
			TextColor3 = Theme.Accent,
			TextXAlignment = Enum.TextXAlignment.Right,
			BackgroundTransparency = 1,
			Position = UDim2.new(1, -90, 0, 0),
			Size = UDim2.new(0, 60, 0, 36),
			Parent = Holder,
		})

		local Click = new("TextButton", {
			Text = "",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 36),
			Parent = Holder,
		})

		local OptionsHolder = new("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 8, 0, 40),
			Size = UDim2.new(1, -16, 0, #options * 30),
			Parent = Holder,
		})
		local OptLayout = new("UIListLayout", { Padding = UDim.new(0, 4), Parent = OptionsHolder })

		for _, opt in ipairs(options) do
			local OptBtn = new("TextButton", {
				Text = opt,
				Font = FONT,
				TextSize = 13,
				TextColor3 = opt == selected and Theme.Accent or Theme.SubText,
				BackgroundColor3 = Theme.ElementHover,
				AutoButtonColor = false,
				Size = UDim2.new(1, 0, 0, 26),
				Parent = OptionsHolder,
			})
			corner(OptBtn, 6)
			OptBtn.MouseButton1Click:Connect(function()
				selected = opt
				SelectedLabel.Text = opt
				for _, child in ipairs(OptionsHolder:GetChildren()) do
					if child:IsA("TextButton") then
						child.TextColor3 = (child.Text == selected) and Theme.Accent or Theme.SubText
					end
				end
				if callback then
					local ok, err = pcall(callback, selected)
					if not ok then warn("[ClickGUI] Dropdown callback error:", err) end
				end
				open = false
				tween(Holder, TWEEN_SMOOTH, { Size = UDim2.new(1, 0, 0, 36) })
			end)
		end

		Click.MouseButton1Click:Connect(function()
			open = not open
			local target = open and (40 + #options * 30 + 8) or 36
			tween(Holder, TWEEN_SMOOTH, { Size = UDim2.new(1, 0, 0, target) })
		end)

		return Holder
	end

	function Tab:AddKeybind(text, defaultKey, callback)
		local key = defaultKey
		local listening = false

		local Holder = new("Frame", {
			BackgroundColor3 = Theme.Element,
			Size = UDim2.new(1, 0, 0, 36),
			Parent = Page,
		})
		corner(Holder, 8)
		stroke(Holder, Theme.Stroke, 1)

		new("TextLabel", {
			Text = text,
			Font = FONT,
			TextSize = 14,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 12, 0, 0),
			Size = UDim2.new(1, -100, 1, 0),
			Parent = Holder,
		})

		local KeyBtn = new("TextButton", {
			Text = key and key.Name or "None",
			Font = FONT_BOLD,
			TextSize = 13,
			TextColor3 = Theme.Accent,
			BackgroundColor3 = Theme.ElementHover,
			AutoButtonColor = false,
			Position = UDim2.new(1, -86, 0.5, -12),
			Size = UDim2.new(0, 74, 0, 24),
			Parent = Holder,
		})
		corner(KeyBtn, 6)

		KeyBtn.MouseButton1Click:Connect(function()
			listening = true
			KeyBtn.Text = "..."
		end)

		UserInputService.InputBegan:Connect(function(input, gpe)
			if listening and input.UserInputType == Enum.UserInputType.Keyboard then
				key = input.KeyCode
				KeyBtn.Text = key.Name
				listening = false
			elseif not gpe and input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == key then
				if callback then
					local ok, err = pcall(callback)
					if not ok then warn("[ClickGUI] Keybind callback error:", err) end
				end
			end
		end)

		return Holder
	end

	return Tab
end

return ClickGUI

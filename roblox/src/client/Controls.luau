--!strict
-- Controles do jogador: teclado (WASD/setas, chute, F), mouse e toque.
-- Só envia as teclas ao servidor; quem move o jogador é a simulação no servidor.
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local State = require(script.Parent:WaitForChild("State"))

local Controls = {}

local active = false
local keys = { up = false, down = false, left = false, right = false }
local kickKey = false
local kickMouse = false
local passPending = false
local touchMove = Vector2.zero -- direção do joystick de toque (-1..1)
local touchKick = false

local lastSent = ""
local resendTimer = 0

local function kickKeyCode(): Enum.KeyCode
	local name = State.profile and State.profile.kickKey or "Space"
	local ok, code = pcall(function()
		return (Enum.KeyCode :: any)[name]
	end)
	return if ok and code then code else Enum.KeyCode.Space
end

local function axes(): (number, number)
	local x = (if keys.right then 1 else 0) - (if keys.left then 1 else 0)
	local y = (if keys.down then 1 else 0) - (if keys.up then 1 else 0)
	if x == 0 and y == 0 and touchMove.Magnitude > 0.35 then
		-- joystick: arredonda para as 8 direções do teclado (o servidor só aceita -1, 0, 1)
		local a = math.atan2(touchMove.Y, touchMove.X)
		local octant = math.round(a / (math.pi / 4))
		x = math.round(math.cos(octant * math.pi / 4))
		y = math.round(math.sin(octant * math.pi / 4))
	end
	return x, y
end

local function send(force: boolean)
	if not active then
		return
	end
	local x, y = axes()
	local kick = kickKey or kickMouse or touchKick
	local pass = passPending
	local sig = string.format("%d,%d,%s,%s", x, y, tostring(kick), tostring(pass))
	if force or sig ~= lastSent or pass then
		lastSent = sig
		passPending = false
		Remotes.event("SimInput"):FireServer(x, y, kick, pass)
	end
end

local MOVE = {
	[Enum.KeyCode.W] = "up",
	[Enum.KeyCode.Up] = "up",
	[Enum.KeyCode.S] = "down",
	[Enum.KeyCode.Down] = "down",
	[Enum.KeyCode.A] = "left",
	[Enum.KeyCode.Left] = "left",
	[Enum.KeyCode.D] = "right",
	[Enum.KeyCode.Right] = "right",
}

local function onInput(input: InputObject, processed: boolean, down: boolean)
	if not active then
		return
	end
	if input.UserInputType == Enum.UserInputType.Keyboard then
		if processed and down then
			return -- digitando numa caixa de texto
		end
		local dir = MOVE[input.KeyCode]
		if dir then
			(keys :: any)[dir] = down
		elseif input.KeyCode == kickKeyCode() then
			kickKey = down
		elseif input.KeyCode == Enum.KeyCode.F and down then
			passPending = true
		end
		send(false)
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		if down and processed then
			return -- clique em botão da interface não chuta
		end
		kickMouse = down
		send(false)
	end
end

function Controls.setActive(on: boolean)
	active = on
	keys.up, keys.down, keys.left, keys.right = false, false, false, false
	kickKey, kickMouse, passPending, touchKick = false, false, false, false
	touchMove = Vector2.zero
	lastSent = ""
	if on then
		send(true)
	end
end

-- usados pelos controles de toque e pelo botão "Passe (F)" da HUD
function Controls.setTouchMove(v: Vector2)
	touchMove = v
	send(false)
end

function Controls.setTouchKick(on: boolean)
	touchKick = on
	send(false)
end

function Controls.pass()
	passPending = true
	send(false)
end

function Controls.init()
	UserInputService.InputBegan:Connect(function(input, processed)
		onInput(input, processed, true)
	end)
	UserInputService.InputEnded:Connect(function(input, processed)
		onInput(input, processed, false)
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		if active then
			Controls.setActive(true)
		end
	end)
	-- reenvio periódico: garante que o servidor tenha o estado atual mesmo se algo se perder
	RunService.Heartbeat:Connect(function(dt)
		resendTimer += dt
		if resendTimer >= 0.25 then
			resendTimer = 0
			send(true)
		end
	end)
end

return Controls

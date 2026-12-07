--!strict
-- Cores e fontes do style.css original
local Theme = {}

function Theme.hex(s: string): Color3
	return Color3.fromHex(s)
end

Theme.Font = "rbxasset://fonts/families/BuilderSans.json"
Theme.Mono = "rbxasset://fonts/families/RobotoMono.json"

local WEIGHTS = {
	[400] = Enum.FontWeight.Regular,
	[500] = Enum.FontWeight.Medium,
	[600] = Enum.FontWeight.SemiBold,
	[700] = Enum.FontWeight.Bold,
	[800] = Enum.FontWeight.ExtraBold,
	[900] = Enum.FontWeight.Heavy,
}

function Theme.font(weight: number?, mono: boolean?, italic: boolean?): Font
	local w = WEIGHTS[weight or 400] or Enum.FontWeight.Regular
	return Font.new(if mono then Theme.Mono else Theme.Font, w, if italic then Enum.FontStyle.Italic else Enum.FontStyle.Normal)
end

-- :root
Theme.C = {
	bgDeep = Theme.hex("#090d16"),
	stage = Theme.hex("#040914"),
	cyan = Theme.hex("#38bdf8"),
	cyanSoft = Theme.hex("#7dd3fc"),
	cyanPale = Theme.hex("#bae6fd"),
	ice = Theme.hex("#e0f2fe"),
	blue = Theme.hex("#2563eb"),
	blueDeep = Theme.hex("#1d4ed8"),
	gold = Theme.hex("#fbbf24"),
	goldPale = Theme.hex("#fde68a"),
	goldLight = Theme.hex("#fef08a"),
	amber = Theme.hex("#f59e0b"),
	emerald = Theme.hex("#10b981"),
	rose = Theme.hex("#f43f5e"),
	white = Theme.hex("#ffffff"),
	text = Theme.hex("#f8fafc"),
	text2 = Theme.hex("#e2e8f0"),
	text3 = Theme.hex("#cbd5e1"),
	muted = Theme.hex("#94a3b8"),
	slate = Theme.hex("#94a3b8"),
	slate900 = Theme.hex("#0f172a"),
	green = Theme.hex("#4ade80"),
}

-- Paletas dos selos de modo (.mode-icon-*)
Theme.ModeTone = {
	emerald = { fg = "#6ee7b7", bg = "#10b981", border = "#34d399" },
	amber = { fg = "#fcd34d", bg = "#f59e0b", border = "#fbbf24" },
	cyan = { fg = "#7dd3fc", bg = "#38bdf8", border = "#7dd3fc" },
	violet = { fg = "#c084fc", bg = "#9333ea", border = "#c084fc" },
	rose = { fg = "#fb7185", bg = "#e11d48", border = "#fb7185" },
	gold = { fg = "#fde047", bg = "#eab308", border = "#fde047" },
}

return Theme

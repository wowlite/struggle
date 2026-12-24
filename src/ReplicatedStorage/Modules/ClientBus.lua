--[[
	ClientBus.lua  (ReplicatedStorage.Modules.ClientBus)
	In-client event hub so LocalScripts can talk without remotes.
	Modules are cached per client, so every LocalScript shares the same bus.

	Events used:
	  CoinCollected(combo, worldPos)     WireAttached(anchorPos)   WireReleased()
	  Jumped()  Landed(impactSpeed)      Stumbled()                BoostRing()
	  SpeedChanged(speed, ratio)         FellOff()                 CameraShake(amount)
	  SpectateTarget(player?)            OpenPanel(name)            RaceInfo(info)
]]

local ClientBus = {}
local events: { [string]: BindableEvent } = {}

local function get(name: string): BindableEvent
	local e = events[name]
	if not e then
		e = Instance.new("BindableEvent")
		e.Name = name
		events[name] = e
	end
	return e
end

function ClientBus.Fire(name: string, ...: any)
	get(name):Fire(...)
end

function ClientBus.On(name: string, fn: (...any) -> ()): RBXScriptConnection
	return get(name).Event:Connect(fn)
end

-- Shared mutable client state (read by several scripts).
ClientBus.State = {
	Speed = 0,
	SpeedRatio = 0,
	Swinging = false,
	SwingCharge = 0, -- 0..1 tension built while holding wire
	InSweetSpot = false, -- true when releasing triggers PERFECT SLINGSHOT
	SwingChain = 0, -- consecutive airborne wire swings without touching ground
	Combo = 0,
	RaceCoins = 0,
	Phase = "Ready",
	Theme = "OrientalNight",
	TrackStartX = 0,
	TrackFinishX = 7200,
	SpectateTarget = nil :: Player?,
	TargetAnchor = nil :: BasePart?,
	ActiveAnchorPos = nil :: Vector3?,
	ActivePanel = nil :: string?,
	IsRolling = false,
	PanelClosedAt = 0,
	ShowGhost = true,
}

return ClientBus

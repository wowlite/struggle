--!strict
--[[
	GhostService.lua  (ServerScriptService.Services.GhostService)
	서버 측 1등 고스트(기록 재생) 판정·검증·저장·브로드캐스트 서비스.
	  - 사망/완주 시 서버 최고 기록 또는 개인 최고 기록 갱신 여부를 서버 권위로 판정
	  - 승인 티켓(pendingApprovals) 검증 후 경로 프레임 정제·저장
	  - 새 1등 고스트 갱신 시 접속 중인 전체 플레이어에게 브로드캐스트
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local DataService = require(script.Parent:WaitForChild("DataService"))

local GhostService = {}

local SAMPLE_INTERVAL = 0.1
local MAX_FRAMES = 3000 -- 최대 5분 분량 (0.1s * 3000)
local MIN_RECORD_METERS = 5
local TICKET_TTL = 15

export type GhostFrame = { number } -- { x, y, z, rx, ry, rz, state(1=달리기,2=점프,3=와이어) }

export type GhostRecord = {
	UserId: number,
	Name: string,
	Finished: boolean,
	FinishTime: number,
	Meters: number,
	SampleInterval: number,
	Frames: { GhostFrame },
}

type PendingTicket = {
	RunId: number,
	Meters: number,
	Finished: boolean,
	FinishTime: number,
	ExpiresAt: number,
}

local started = false
local serverBestGhost: GhostRecord? = nil
local personalBestGhosts: { [Player]: GhostRecord } = {}
local pendingApprovals: { [Player]: PendingTicket } = {}

local function round2(n: number): number
	return math.floor(n * 100 + 0.5) / 100
end

local function round3(n: number): number
	return math.floor(n * 1000 + 0.5) / 1000
end

local function isFinite(v: any): boolean
	return type(v) == "number" and v == v and math.abs(v) < 1e6
end

local function isBetterRecord(
	candFinished: boolean,
	candFinishTime: number,
	candMeters: number,
	cur: GhostRecord?
): boolean
	if not cur then
		return true
	end
	if candFinished ~= cur.Finished then
		return candFinished
	end
	if candFinished then
		if candFinishTime <= 0 then
			return false
		end
		if cur.FinishTime <= 0 then
			return true
		end
		return candFinishTime < cur.FinishTime
	end
	return candMeters > cur.Meters
end

local function sanitizeFrames(raw: any): { GhostFrame }?
	if type(raw) ~= "table" then
		return nil
	end
	local count = #raw
	if count < 2 or count > MAX_FRAMES then
		return nil
	end

	local frames: { GhostFrame } = {}
	for i = 1, count do
		local f = raw[i]
		if type(f) ~= "table" then
			return nil
		end
		local x, y, z, rx, ry, rz, st = f[1], f[2], f[3], f[4], f[5], f[6], f[7]
		if not (isFinite(x) and isFinite(y) and isFinite(z) and isFinite(rx) and isFinite(ry) and isFinite(rz) and isFinite(st)) then
			return nil
		end
		local stateInt = math.clamp(math.floor((st :: number) + 0.5), 1, 3)
		frames[i] = {
			round2(x :: number),
			round2(y :: number),
			round2(z :: number),
			round3(rx :: number),
			round3(ry :: number),
			round3(rz :: number),
			stateInt,
		}
	end
	return frames
end

function GhostService.EvaluateRun(
	player: Player,
	runId: number,
	meters: number,
	finished: boolean,
	finishTimeSec: number?
): (boolean, boolean, boolean)
	if not finished and meters < MIN_RECORD_METERS then
		return false, false, false
	end

	local finishTime = (finished and type(finishTimeSec) == "number" and finishTimeSec > 0) and finishTimeSec or 0
	local isServerBest = isBetterRecord(finished, finishTime, meters, serverBestGhost)
	local isPersonalBest = isBetterRecord(finished, finishTime, meters, personalBestGhosts[player])

	if isServerBest or isPersonalBest then
		pendingApprovals[player] = {
			RunId = runId,
			Meters = meters,
			Finished = finished,
			FinishTime = finishTime,
			ExpiresAt = os.clock() + TICKET_TTL,
		}
		return true, isServerBest, isPersonalBest
	end
	return false, false, false
end

function GhostService.GetServerBest(): GhostRecord?
	return serverBestGhost
end

function GhostService.Start()
	if started then
		return
	end
	started = true

	local ghostRemote = Remotes:WaitForChild("GhostEvent") :: RemoteEvent

	ghostRemote.OnServerEvent:Connect(function(player: Player, action: any, arg1: any, arg2: any)
		if type(action) ~= "string" then
			return
		end

		if action == "Request" then
			if serverBestGhost then
				ghostRemote:FireClient(player, "BestGhost", serverBestGhost)
			end
		elseif action == "SetEnabled" then
			if type(arg1) == "boolean" then
				DataService.SetShowGhost(player, arg1)
			end
		elseif action == "Upload" then
			local ticket = pendingApprovals[player]
			if not ticket then
				return
			end
			if os.clock() > ticket.ExpiresAt or arg1 ~= ticket.RunId then
				return
			end
			pendingApprovals[player] = nil

			local frames = sanitizeFrames(arg2)
			if not frames then
				return
			end

			local record: GhostRecord = {
				UserId = player.UserId,
				Name = player.DisplayName,
				Finished = ticket.Finished,
				FinishTime = ticket.FinishTime,
				Meters = ticket.Meters,
				SampleInterval = SAMPLE_INTERVAL,
				Frames = frames,
			}

			if isBetterRecord(record.Finished, record.FinishTime, record.Meters, personalBestGhosts[player]) then
				personalBestGhosts[player] = record
			end

			if isBetterRecord(record.Finished, record.FinishTime, record.Meters, serverBestGhost) then
				serverBestGhost = record
				ghostRemote:FireAllClients("BestGhost", serverBestGhost)
			end
		end
	end)

	Players.PlayerAdded:Connect(function(player)
		task.defer(function()
			if player.Parent and serverBestGhost then
				ghostRemote:FireClient(player, "BestGhost", serverBestGhost)
			end
		end)
	end)

	Players.PlayerRemoving:Connect(function(player)
		personalBestGhosts[player] = nil
		pendingApprovals[player] = nil
	end)
end

return GhostService

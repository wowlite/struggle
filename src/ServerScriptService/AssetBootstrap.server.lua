--!strict
--[[
	AssetBootstrap.server.lua  (ServerScriptService.AssetBootstrap)
	서버 시작 시 ReplicatedStorage/Assets 하위 폴더 구조를 보장하고,
	AssetConfig에 등록된 2순위 Asset ID 모델을 백그라운드로 미리 캐시합니다.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local AssetLoader = require(Modules:WaitForChild("AssetLoader"))

AssetLoader.EnsureFolders()
task.spawn(AssetLoader.PreloadAll)

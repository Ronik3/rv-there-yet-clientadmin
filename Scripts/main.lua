local PREFIX = "[ClientAdmin] "
local function Log(msg)
    print(PREFIX .. tostring(msg) .. "\n")
end

local ShowToast = nil

local function Notify(msg, on)
    if on == nil then
        Log(msg)
    else
        Log(msg .. (on and " [ON]" or " [OFF]"))
        if ShowToast then ShowToast(msg, on) end
    end
end

local pinned = {}
local function Pin(fn)
    pinned[fn] = true
    return fn
end

local function LoopAsync(intervalMs, callback)
    callback = Pin(callback)
    local handle
    local lastErrorLog = 0
    local function tick()
        local ok, stop = pcall(callback)
        if not ok then
            local now = os.clock()
            if now - lastErrorLog > 2.0 then
                lastErrorLog = now
                Log("Loop error: " .. tostring(stop))
            end
            return
        end
        if stop == true and handle then
            CancelDelayedAction(handle)
        end
    end
    handle = LoopInGameThreadWithDelay(intervalMs, Pin(tick))
    return handle
end

local function Valid(obj)
    return obj ~= nil and type(obj.IsValid) == "function" and obj:IsValid()
end

local function UKey(obj)
    local ok, value = pcall(function() return obj:GetAddress() end)
    if ok and value ~= nil then return tostring(value) end
    ok, value = pcall(function() return obj:GetFullName() end)
    if ok and value ~= nil then return tostring(value) end
    return tostring(obj)
end

local cachedPC = nil

local function HasPawn(pc)
    local ok, yes = pcall(function()
        return pc:IsValid() and pc.Pawn ~= nil and pc.Pawn:IsValid()
    end)
    return ok and yes
end

local function LocalController()
    if cachedPC and HasPawn(cachedPC) then return cachedPC end
    cachedPC = nil

    local fallback = nil
    local ok, controllers = pcall(FindAllOf, "PlayerController")
    if ok and controllers then
        for _, pc in ipairs(controllers) do
            if Valid(pc) then
                local isLocal = false
                pcall(function() isLocal = pc:IsLocalController() == true end)
                if isLocal then
                    if HasPawn(pc) then
                        cachedPC = pc
                        return pc
                    end
                    fallback = pc
                end
            end
        end
    end
    return fallback
end

local function GetPlayer()
    local pc = LocalController()
    local pawn = nil
    if pc then
        pcall(function() pawn = pc.Pawn end)
        if not Valid(pawn) then
            pcall(function() pawn = pc.AcknowledgedPawn end)
        end
    end
    if not Valid(pawn) then pawn = nil end
    return pc, pawn
end

local function GetMovement(pawn)
    local mc = nil
    if Valid(pawn) then
        pcall(function() mc = pawn.CharacterMovement end)
    end
    if not Valid(mc) then return nil end
    return mc
end

local function ForwardFromRot(rot)
    local yaw = math.rad((rot and rot.Yaw) or 0)
    local pitch = math.rad((rot and rot.Pitch) or 0)
    local cp = math.cos(pitch)
    return { X = cp * math.cos(yaw), Y = cp * math.sin(yaw), Z = math.sin(pitch) }
end

local function GetAim(pc)
    if not Valid(pc) then return nil, nil end
    local cam = nil
    pcall(function() cam = pc.PlayerCameraManager end)
    if not Valid(cam) then return nil, nil end

    local loc, rot = nil, nil
    pcall(function()
        loc = cam:GetCameraLocation()
        rot = cam:GetCameraRotation()
    end)
    if not loc or not rot then return nil, nil end
    return loc, ForwardFromRot(rot)
end

local function AimPoint(pc, pawn, distance)
    local loc, fwd = GetAim(pc)
    if not loc then
        if Valid(pawn) then
            pcall(function() loc = pawn:K2_GetActorLocation() end)
        end
        fwd = { X = 1, Y = 0, Z = 0 }
    end
    if not loc then return nil end
    return {
        X = loc.X + fwd.X * distance,
        Y = loc.Y + fwd.Y * distance,
        Z = loc.Z + fwd.Z * distance,
    }
end

local function Teleport(pawn, dest)
    if not (Valid(pawn) and dest) then return false end
    local ok = pcall(function()
        return pawn:K2_SetActorLocation(dest, false, {}, true)
    end)
    local mc = GetMovement(pawn)
    if mc then
        pcall(function() mc:StopMovementImmediately() end)
        pcall(function() mc.Velocity = { X = 0, Y = 0, Z = 0 } end)
    end
    return ok
end

local function GetGameState()
    local pc = LocalController()
    if not Valid(pc) then return nil end
    local world = nil
    pcall(function() world = pc:GetWorld() end)
    if not Valid(world) then return nil end
    local gs = nil
    pcall(function() gs = world.GameState end)
    if Valid(gs) then return gs end
    return nil
end

local function CollectPlayerPawns(includeLocal)
    local out, seen = {}, {}
    local _, localPawn = GetPlayer()

    local function add(pawn)
        if Valid(pawn) and (includeLocal or pawn ~= localPawn) then
            local key = UKey(pawn)
            if not seen[key] then
                seen[key] = true
                out[#out + 1] = pawn
            end
        end
    end

    local gs = GetGameState()
    if gs then
        local ok, states = pcall(function() return gs.PlayerArray end)
        if ok and type(states) == "table" then
            for _, ps in ipairs(states) do
                if Valid(ps) then
                    local pawn = nil
                    pcall(function() pawn = ps.PawnPrivate end)
                    if not Valid(pawn) then
                        pcall(function() pawn = ps:GetPawn() end)
                    end
                    add(pawn)
                end
            end
        end
    end

    local ok, pawns = pcall(FindAllOf, "Pawn")
    if ok and pawns then
        for _, pawn in ipairs(pawns) do
            if Valid(pawn) then
                local ps = nil
                local pok = pcall(function() ps = pawn.PlayerState end)
                if pok and Valid(ps) then add(pawn) end
            end
        end
    end

    return out
end

local function ClassName(actor)
    local name = nil
    local ok = pcall(function() name = actor:GetClass():GetFName():ToString() end)
    if ok then return name end
    return nil
end

local function FindVehicle()
    local veh = nil
    local ok = pcall(function() veh = FindFirstOf("BP_Vehicle_Winnebago_01_C") end)
    if ok and Valid(veh) then return veh end
    ok = pcall(function() veh = FindFirstOf("AVS_Vehicle_C") end)
    if ok and Valid(veh) then return veh end

    local aok, actors = pcall(FindAllOf, "Actor")
    if aok and actors then
        for _, actor in ipairs(actors) do
            if Valid(actor) then
                local cname = ClassName(actor)
                if cname then
                    local l = cname:lower()
                    if (l:find("winnebago", 1, true) or l:find("vehicle", 1, true) or l:find("bus", 1, true))
                        and not l:find("wheel", 1, true) then
                        return actor
                    end
                end
            end
        end
    end
    return nil
end

local BLOCKED_ITEM_WORDS = {
    "eagle", "goat", "snake", "bear", "alligator", "crocodile",
    "mine", "plank", "weld", "boatclamp", "attachpoint",
}

local function IsInteractableClass(cname)
    return cname ~= nil and cname:lower():find("interactable", 1, true) ~= nil
end

local function IsBlockedItemClass(cname)
    if not cname then return true end
    local l = cname:lower()
    for _, word in ipairs(BLOCKED_ITEM_WORDS) do
        if l:find(word, 1, true) then return true end
    end
    return false
end

local function GetRoot(actor)
    local root = nil
    pcall(function() root = actor.RootComponent end)
    if Valid(root) then return root end
    return nil
end

local function IsFreePhysicsItem(actor)
    if not Valid(actor) then return false end
    local root = GetRoot(actor)
    if not root then return false end

    local simulated = false
    pcall(function() simulated = root:IsSimulatingPhysics() == true end)
    if not simulated then return false end

    local attached = false
    pcall(function()
        local a = actor:GetAttachParentActor()
        if Valid(a) then attached = true end
        local o = actor:GetOwner()
        if Valid(o) then attached = true end
    end)
    return not attached
end

local function ScanPhysicsItems(center, radius)
    local out = {}
    if not center then return out end
    local r2 = radius * radius

    local ok, actors = pcall(FindAllOf, "Actor")
    if not ok or not actors then return out end

    for _, actor in ipairs(actors) do
        if Valid(actor) then
            local cname = ClassName(actor)
            if IsInteractableClass(cname) and not IsBlockedItemClass(cname) and IsFreePhysicsItem(actor) then
                local loc = nil
                pcall(function() loc = actor:K2_GetActorLocation() end)
                if loc then
                    local dx, dy, dz = loc.X - center.X, loc.Y - center.Y, loc.Z - center.Z
                    local d2 = dx * dx + dy * dy + dz * dz
                    if d2 <= r2 then
                        out[#out + 1] = {
                            actor = actor,
                            loc = loc,
                            dist = math.sqrt(d2),
                            key = UKey(actor),
                        }
                    end
                end
            end
        end
    end

    table.sort(out, function(a, b) return a.dist < b.dist end)
    return out
end

local function SetItemVelocity(root, vel)
    if not Valid(root) then return end
    local ok = pcall(function()
        root:SetPhysicsLinearVelocity(vel, false, NAME_None)
    end)
    if not ok then
        pcall(function() root:AddImpulse(vel, NAME_None, true) end)
    end
end

local ignoreUntil = {}
local function IsIgnored(key, now)
    local t = ignoreUntil[key]
    if not t then return false end
    if t <= now then
        ignoreUntil[key] = nil
        return false
    end
    return true
end

local flyActive = false
local flySaved = nil
local flyPC = nil
local flyManual = false
local flyLastTick = 0
local FLY_SPEED = 2600.0

local keyCache = {}
local function IsKeyDown(pc, name)
    if not Valid(pc) then return false end
    local fkey = keyCache[name]
    if fkey == nil then
        local fname = nil
        local ok = pcall(function() fname = FName(name, EFindName.FNAME_Add) end)
        if ok and fname ~= nil then
            fkey = { KeyName = fname }
            keyCache[name] = fkey
        else
            keyCache[name] = false
            fkey = false
        end
    end
    if not fkey then return false end

    local ok, result = pcall(function()
        return pc:IsInputKeyDown(fkey) == true
    end)
    if ok then return result end
    ok, result = pcall(function()
        return pc:IsInputKeyDown(fkey.KeyName) == true
    end)
    return ok and result == true
end

local function RestoreFlyPawn(saved)
    if not (saved and Valid(saved.pawn)) then return end
    local mc = GetMovement(saved.pawn)
    if mc then
        pcall(function() mc.MovementMode = 1 end)
        pcall(function() mc.DefaultLandMovementMode = 1 end)
        pcall(function() mc.GravityScale = saved.gravity or 1.0 end)
        pcall(function() mc:StopMovementImmediately() end)
    end
    pcall(function()
        saved.pawn:SetActorEnableCollision(saved.collision ~= false)
    end)
end

local function ApplyFly(pawn)
    local mc = GetMovement(pawn)
    if not mc then return false end

    pcall(function() mc.DefaultLandMovementMode = 5 end)
    pcall(function() mc.MovementMode = 5 end)
    pcall(function() mc.GravityScale = 0.0 end)
    pcall(function() mc.MaxFlySpeed = FLY_SPEED end)
    pcall(function() mc.BrakingDecelerationFlying = 2000.0 end)
    pcall(function() mc:StopMovementImmediately() end)
    pcall(function() mc.Velocity = { X = 0, Y = 0, Z = 0 } end)
    pcall(function() pawn:SetActorEnableCollision(false) end)
    return true
end

local function SaveFlyPawn(pawn)
    local gravity, collision = 1.0, true
    local mc = GetMovement(pawn)
    if mc then
        pcall(function()
            local g = mc.GravityScale
            if g ~= nil then gravity = g end
        end)
    end
    pcall(function()
        collision = pawn:GetActorEnableCollision() == true
    end)
    flySaved = { pawn = pawn, gravity = gravity, collision = collision }
end

local function ToggleFly()
    local pc, pawn = GetPlayer()
    if not Valid(pawn) then
        Notify("Fly: no pawn")
        return
    end

    if flyActive then
        local wasManual = flyManual
        flyActive = false
        flyManual = false
        local saved = flySaved
        flySaved = nil
        RestoreFlyPawn(saved)
        if wasManual then
            local owner = flyPC or pc
            if Valid(owner) then
                pcall(function() owner:SetIgnoreMoveInput(false) end)
            end
        end
        flyPC = nil
        Notify("Fly/Noclip", false)
        return
    end

    flyActive = true
    flyPC = pc
    SaveFlyPawn(pawn)
    if not ApplyFly(pawn) then
        flyActive = false
        flySaved = nil
        flyPC = nil
        Notify("Fly: no CharacterMovement")
        return
    end

    local ok = false
    if pc then
        ok = pcall(function() pc:SetIgnoreMoveInput(true) end)
    end
    flyManual = ok
    flyLastTick = os.clock()
    Notify("Fly/Noclip", true)
end

local function FlyTick()
    if not flyActive then return false end
    local pc, pawn = GetPlayer()
    if not (Valid(pc) and Valid(pawn)) then return false end

    if not Valid(flySaved and flySaved.pawn) then
        SaveFlyPawn(pawn)
        ApplyFly(pawn)
        flyLastTick = os.clock()
    elseif flySaved.pawn ~= pawn then
        RestoreFlyPawn(flySaved)
        SaveFlyPawn(pawn)
        ApplyFly(pawn)
        flyLastTick = os.clock()
    end

    if flyPC ~= pc then
        if flyManual and Valid(flyPC) then
            pcall(function() flyPC:SetIgnoreMoveInput(false) end)
        end
        if flyManual then
            pcall(function() pc:SetIgnoreMoveInput(true) end)
        end
        flyPC = pc
    end

    if not flyManual then return false end

    local mc = GetMovement(pawn)
    if not mc then return false end
    pcall(function() mc:StopMovementImmediately() end)
    pcall(function() mc.Velocity = { X = 0, Y = 0, Z = 0 } end)

    local now = os.clock()
    local dt = now - flyLastTick
    flyLastTick = now
    if dt <= 0 or dt > 0.2 then dt = 0.016 end

    local fwd    = (IsKeyDown(pc, "W") and 1 or 0) - (IsKeyDown(pc, "S") and 1 or 0)
    local strafe = (IsKeyDown(pc, "D") and 1 or 0) - (IsKeyDown(pc, "A") and 1 or 0)
    local up     = (IsKeyDown(pc, "SpaceBar") and 1 or 0) - (IsKeyDown(pc, "LeftControl") and 1 or 0)
    if fwd == 0 and strafe == 0 and up == 0 then return false end

    local rot = nil
    pcall(function() rot = pc:GetControlRotation() end)
    local dir = ForwardFromRot(rot)
    local yaw = math.rad((rot and rot.Yaw) or 0)
    local rx, ry = -math.sin(yaw), math.cos(yaw)

    local dx = dir.X * fwd + rx * strafe
    local dy = dir.Y * fwd + ry * strafe
    local dz = dir.Z * fwd + up
    local len = math.sqrt(dx * dx + dy * dy + dz * dz)
    if len < 0.0001 then return false end

    local speed = FLY_SPEED
    if IsKeyDown(pc, "LeftShift") then speed = speed * 2.0 end
    local step = speed * dt / len

    local loc = nil
    pcall(function() loc = pawn:K2_GetActorLocation() end)
    if not loc then return false end

    local dest = {
        X = loc.X + dx * step,
        Y = loc.Y + dy * step,
        Z = loc.Z + dz * step,
    }
    pcall(function() pawn:K2_SetActorLocation(dest, false, {}, true) end)
    return false
end

local speedActive = false
local speedSaved = nil
local SPEED_WALK = 2500.0
local SPEED_CUSTOM = 2500.0
local SPEED_JUMP = 1000.0

local function ApplySpeed(pawn, maxWalk, maxCustom, jump)
    local mc = GetMovement(pawn)
    if not mc then return false end
    pcall(function() mc.MaxWalkSpeed = maxWalk end)
    pcall(function() mc.MaxCustomMovementSpeed = maxCustom end)
    pcall(function() mc.JumpZVelocity = jump end)
    return true
end

local function SaveSpeedValues(pawn, mc)
    local maxWalk, maxCustom, jump = 600.0, 600.0, 420.0
    pcall(function()
        local v = mc.MaxWalkSpeed
        if v ~= nil then maxWalk = v end
    end)
    pcall(function()
        local v = mc.MaxCustomMovementSpeed
        if v ~= nil then maxCustom = v end
    end)
    pcall(function()
        local v = mc.JumpZVelocity
        if v ~= nil then jump = v end
    end)
    speedSaved = {
        pawn = pawn,
        maxWalk = maxWalk,
        maxCustom = maxCustom,
        jump = jump,
    }
end

local function SpeedTick()
    if not speedActive then return false end
    local _, pawn = GetPlayer()
    if not Valid(pawn) then return false end
    local mc = GetMovement(pawn)
    if not mc then return false end

    if not Valid(speedSaved and speedSaved.pawn) then
        SaveSpeedValues(pawn, mc)
    elseif speedSaved.pawn ~= pawn then
        if Valid(speedSaved.pawn) then
            ApplySpeed(speedSaved.pawn, speedSaved.maxWalk, speedSaved.maxCustom, speedSaved.jump)
        end
        SaveSpeedValues(pawn, mc)
    end

    ApplySpeed(pawn, SPEED_WALK, SPEED_CUSTOM, SPEED_JUMP)
    return false
end

local function ToggleSpeed()
    local _, pawn = GetPlayer()
    if not Valid(pawn) then
        Notify("Speed: no pawn")
        return
    end

    if speedActive then
        local saved = speedSaved or {}
        local target = saved.pawn
        if not Valid(target) then target = pawn end
        ApplySpeed(target, saved.maxWalk or 600.0, saved.maxCustom or 600.0, saved.jump or 420.0)
        speedActive = false
        speedSaved = nil
        Notify("Speed boost", false)
        return
    end

    local mc = GetMovement(pawn)
    if not mc then
        Notify("Speed: no CharacterMovement")
        return
    end

    SaveSpeedValues(pawn, mc)
    ApplySpeed(pawn, SPEED_WALK, SPEED_CUSTOM, SPEED_JUMP)
    speedActive = true
    Notify("Speed boost", true)
end

local airJumpActive = false

local function ToggleAirJump()
    airJumpActive = not airJumpActive
    Notify("Air jump", airJumpActive)
end

local function AirJump()
    if not airJumpActive then return end
    if flyActive then return end
    local _, pawn = GetPlayer()
    if not Valid(pawn) then return end
    local mc = GetMovement(pawn)
    if not mc then return end

    local mode = nil
    pcall(function() mode = mc.MovementMode end)
    if mode == 3 then
        pcall(function()
            pawn:LaunchCharacter({ X = 0, Y = 0, Z = 800.0 }, false, true)
        end)
    end
end

local function TraceCrosshair(pc, pawn)
    local start, fwd = GetAim(pc)
    if not start or not fwd then return nil end

    local finish = {
        X = start.X + fwd.X * 15000.0,
        Y = start.Y + fwd.Y * 15000.0,
        Z = start.Z + fwd.Z * 15000.0,
    }

    local lib = nil
    pcall(function()
        lib = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
    end)
    if not Valid(lib) then return nil end

    local hit = {}
    local ok, wasHit = pcall(function()
        local none = { R = 0, G = 0, B = 0, A = 0 }
        return lib:LineTraceSingle(pawn, start, finish, 0, false, { pawn }, 0, hit, true, none, none, 0)
    end)
    if ok and wasHit then return hit end
    return nil
end

local function TPCrosshair()
    local pc, pawn = GetPlayer()
    if not (Valid(pc) and Valid(pawn)) then return end
    local hit = TraceCrosshair(pc, pawn)
    if not hit then
        Notify("TP crosshair: no hit")
        return
    end
    local loc = hit.Location or hit.ImpactPoint
    if not loc then
        Notify("TP crosshair: no hit location")
        return
    end
    Teleport(pawn, { X = loc.X, Y = loc.Y, Z = loc.Z + 100.0 })
    Notify("TP to crosshair")
end

local function TPRV()
    local _, pawn = GetPlayer()
    if not Valid(pawn) then return end
    local veh = FindVehicle()
    if not Valid(veh) then
        Notify("RV: not found")
        return
    end
    local base = nil
    pcall(function() base = veh:K2_GetActorLocation() end)
    if not base then
        Notify("RV: no location")
        return
    end
    Teleport(pawn, { X = base.X, Y = base.Y, Z = base.Z + 150.0 })
    Notify("TP to RV")
end

local spectateTarget = nil

local function PawnLabel(pawn)
    local name = nil
    pcall(function() name = pawn:GetName() end)
    return name or "player"
end

local function SetViewTarget(pc, actor)
    if not (Valid(pc) and Valid(actor)) then return false end
    local ok = pcall(function()
        pc:SetViewTargetWithBlend(actor, 0.2, 0, 0.0, false)
    end)
    if not ok then
        ok = pcall(function()
            pc:SetViewTarget(actor, { BlendTime = 0.0, BlendFunction = 0, BlendExp = 0.0, bLockOutgoing = false })
        end)
    end
    return ok
end

local function SpectateNext()
    local pc, pawn = GetPlayer()
    if not Valid(pc) then return end

    local players = CollectPlayerPawns(false)
    if #players == 0 then
        if Valid(pawn) then SetViewTarget(pc, pawn) end
        spectateTarget = nil
        Notify("Spectate: no other players")
        return
    end

    local current = nil
    pcall(function() current = pc:GetViewTarget() end)
    local index = 0
    if Valid(current) and current ~= pawn then
        for i, p in ipairs(players) do
            if p == current then index = i break end
        end
    end

    index = index + 1
    if index > #players then
        spectateTarget = nil
        if Valid(pawn) then SetViewTarget(pc, pawn) end
        Notify("Spectate: self")
        return
    end

    local target = players[index]
    spectateTarget = target
    if SetViewTarget(pc, target) then
        Notify("Spectate: " .. PawnLabel(target))
    else
        Notify("Spectate: failed")
    end
end

local function SpectateSelf()
    local pc, pawn = GetPlayer()
    if not (Valid(pc) and Valid(pawn)) then return end
    SetViewTarget(pc, pawn)
    spectateTarget = nil
    Notify("Spectate: self")
end

local function TeleportToSelectedPlayer()
    local _, pawn = GetPlayer()
    if not Valid(pawn) then return end

    local target = spectateTarget
    if not Valid(target) then
        local players = CollectPlayerPawns(false)
        if #players == 0 then
            Notify("TP player: no other players")
            return
        end
        target = players[1]
        spectateTarget = target
    end

    local loc = nil
    pcall(function() loc = target:K2_GetActorLocation() end)
    if not loc then
        Notify("TP player: no location")
        return
    end
    Teleport(pawn, { X = loc.X, Y = loc.Y, Z = loc.Z + 100.0 })
    Notify("TP to player: " .. PawnLabel(target))
end

local magnetActive = false
local magnetItems = {}
local magnetNextScan = 0
local MAGNET_RADIUS = 3000.0
local MAGNET_KEEP = 24

local function StopMagnet()
    if not magnetActive then return end
    magnetActive = false
    magnetItems = {}
    Notify("Item magnet", false)
end

local function MagnetTick()
    if not magnetActive then return false end
    local pc, pawn = GetPlayer()
    if not (Valid(pc) and Valid(pawn)) then return false end

    local now = os.clock()
    local pawnLoc = nil
    pcall(function() pawnLoc = pawn:K2_GetActorLocation() end)
    if not pawnLoc then return false end

    if now >= magnetNextScan then
        magnetNextScan = now + 0.6
        local scanned = ScanPhysicsItems(pawnLoc, MAGNET_RADIUS)
        magnetItems = {}
        for i = 1, math.min(#scanned, MAGNET_KEEP) do
            magnetItems[i] = scanned[i]
        end
    end

    local target = AimPoint(pc, pawn, 300.0)
    if not target then return false end

    for _, entry in ipairs(magnetItems) do
        local actor = entry.actor
        if Valid(actor) and not IsIgnored(entry.key, now) and IsFreePhysicsItem(actor) then
            local root = GetRoot(actor)
            local loc = nil
            pcall(function() loc = actor:K2_GetActorLocation() end)
            if root and loc then
                local dx, dy, dz = target.X - loc.X, target.Y - loc.Y, target.Z - loc.Z
                local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
                local vel = nil
                if dist <= 60.0 then
                    vel = { X = 0, Y = 0, Z = 0 }
                else
                    local speed = math.min(2500.0, dist * 8.0)
                    local inv = speed / dist
                    vel = { X = dx * inv, Y = dy * inv, Z = dz * inv }
                end
                SetItemVelocity(root, vel)
            end
        end
    end
    return false
end

local orbitActive = false
local orbitItems = {}
local orbitNextScan = 0
local ORBIT_MAX = 8
local ORBIT_RADIUS = 230.0
local ORBIT_SPEED = 2.4

local function StopOrbit()
    if not orbitActive then return end
    orbitActive = false
    orbitItems = {}
    Notify("Orbit shield", false)
end

local function OrbitTick()
    if not orbitActive then return false end
    local pc, pawn = GetPlayer()
    if not Valid(pawn) then return false end

    local base = nil
    pcall(function() base = pawn:K2_GetActorLocation() end)
    if not base then return false end
    local center = { X = base.X, Y = base.Y, Z = base.Z + 120.0 }
    local now = os.clock()

    if now >= orbitNextScan then
        orbitNextScan = now + 0.7
        local have = {}
        for _, e in ipairs(orbitItems) do have[e.key] = true end
        if #orbitItems < ORBIT_MAX then
            local scanned = ScanPhysicsItems(center, 3500.0)
            for _, e in ipairs(scanned) do
                if #orbitItems >= ORBIT_MAX then break end
                if not have[e.key] and not IsIgnored(e.key, now) then
                    orbitItems[#orbitItems + 1] = e
                    have[e.key] = true
                end
            end
        end
    end

    for i = #orbitItems, 1, -1 do
        local e = orbitItems[i]
        if not Valid(e.actor) or IsIgnored(e.key, now) or not IsFreePhysicsItem(e.actor) then
            table.remove(orbitItems, i)
        end
    end

    local n = #orbitItems
    if n == 0 then return false end

    for i, e in ipairs(orbitItems) do
        local root = GetRoot(e.actor)
        local loc = nil
        pcall(function() loc = e.actor:K2_GetActorLocation() end)
        if root and loc then
            local radius = ORBIT_RADIUS + (i - 1) * 20.0 + math.sin(now * 1.7 + i) * 20.0
            local angle = now * ORBIT_SPEED + (i - 1) * (2.0 * math.pi / n)
            local dest = {
                X = center.X + math.cos(angle) * radius,
                Y = center.Y + math.sin(angle) * radius,
                Z = center.Z + 50.0 + math.sin(now * 2.6 + i) * 35.0,
            }
            local dx, dy, dz = dest.X - loc.X, dest.Y - loc.Y, dest.Z - loc.Z
            local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
            if dist > 1500.0 then
                pcall(function() e.actor:K2_SetActorLocation(dest, false, {}, true) end)
            else
                local speed = math.min(3200.0, dist * 10.0)
                local inv = dist > 0.01 and (speed / dist) or 0
                SetItemVelocity(root, { X = dx * inv, Y = dy * inv, Z = dz * inv })
            end
        end
    end
    return false
end

local function ToggleMagnet()
    local _, pawn = GetPlayer()
    if not Valid(pawn) then return end
    if magnetActive then
        StopMagnet()
        return
    end
    if orbitActive then StopOrbit() end
    magnetActive = true
    magnetItems = {}
    magnetNextScan = 0
    Notify("Item magnet", true)
end

local function ToggleOrbit()
    local _, pawn = GetPlayer()
    if not Valid(pawn) then return end
    if orbitActive then
        StopOrbit()
        return
    end
    if magnetActive then StopMagnet() end
    orbitActive = true
    orbitItems = {}
    orbitNextScan = 0
    Notify("Orbit shield", true)
end

local function FindYeetCandidate(camLoc, fwd, list)
    local best, bestScore = nil, nil
    local now = os.clock()
    for _, entry in ipairs(list) do
        if Valid(entry.actor) and not IsIgnored(entry.key, now) then
            local loc = nil
            pcall(function() loc = entry.actor:K2_GetActorLocation() end)
            if loc then
                local dx, dy, dz = loc.X - camLoc.X, loc.Y - camLoc.Y, loc.Z - camLoc.Z
                local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
                if dist > 1.0 then
                    local facing = (dx * fwd.X + dy * fwd.Y + dz * fwd.Z) / dist
                    if facing > 0.15 then
                        local score = facing - dist * 0.0002
                        if not best or score > bestScore then
                            best, bestScore = entry, score
                        end
                    end
                end
            end
        end
    end
    return best
end

local function Yeet()
    local pc, pawn = GetPlayer()
    if not (Valid(pc) and Valid(pawn)) then return end
    local camLoc, fwd = GetAim(pc)
    if not camLoc or not fwd then
        Notify("Yeet: no camera")
        return
    end

    local best = nil
    if orbitActive and #orbitItems > 0 then
        best = FindYeetCandidate(camLoc, fwd, orbitItems)
    end
    if not best then
        local pawnLoc = nil
        pcall(function() pawnLoc = pawn:K2_GetActorLocation() end)
        if pawnLoc then
            best = FindYeetCandidate(camLoc, fwd, ScanPhysicsItems(pawnLoc, 1600.0))
        end
    end
    if not best then
        Notify("Yeet: no target")
        return
    end

    local root = GetRoot(best.actor)
    if not root then
        Notify("Yeet: no physics component")
        return
    end

    local impulse = {
        X = fwd.X * 60000.0,
        Y = fwd.Y * 60000.0,
        Z = fwd.Z * 60000.0,
    }
    local ok = pcall(function() root:AddImpulse(impulse, NAME_None, true) end)
    if not ok then
        pcall(function()
            root:SetPhysicsLinearVelocity(
                { X = fwd.X * 6000.0, Y = fwd.Y * 6000.0, Z = fwd.Z * 6000.0 },
                false,
                NAME_None
            )
        end)
    end

    ignoreUntil[best.key] = os.clock() + 1.2
    if orbitActive then
        for i = #orbitItems, 1, -1 do
            if orbitItems[i].actor == best.actor then
                table.remove(orbitItems, i)
            end
        end
    end
    Notify("Yeet: " .. tostring(ClassName(best.actor) or "prop"))
end

local espActive = false
local espDirty = false
local espLastScan = 0
local espComponents = {}
local primitiveClass = nil
local primitiveClassChecked = false

local function GetPrimitiveClass()
    if primitiveClass and Valid(primitiveClass) then return primitiveClass end
    if primitiveClassChecked then return nil end
    primitiveClassChecked = true

    local ok, cls = pcall(StaticFindObject, "/Script/Engine.PrimitiveComponent")
    if ok and Valid(cls) then
        primitiveClass = cls
        return cls
    end

    local sample = nil
    pcall(function() sample = FindFirstOf("PrimitiveComponent") end)
    if Valid(sample) then
        pcall(function() cls = sample:GetClass() end)
        if Valid(cls) then
            primitiveClass = cls
            return cls
        end
    end
    return nil
end

local function PrimitiveComponents(actor)
    local out = {}
    local cls = GetPrimitiveClass()
    if cls then
        local ok, comps = pcall(function()
            return actor:K2_GetComponentsByClass(cls)
        end)
        if ok and type(comps) == "table" then
            for _, comp in ipairs(comps) do
                if Valid(comp) then out[#out + 1] = comp end
            end
        end
    end

    if #out == 0 then
        local root = GetRoot(actor)
        if root then out[#out + 1] = root end
        local mesh = nil
        pcall(function() mesh = actor.Mesh end)
        if Valid(mesh) and mesh ~= root then out[#out + 1] = mesh end
    end
    return out
end

local function ApplyHighlight(comp, on)
    if not Valid(comp) then return end
    local ok = pcall(function() comp:SetRenderCustomDepth(on) end)
    if not ok then
        pcall(function() comp.bRenderCustomDepth = on end)
    end
    pcall(function() comp.CustomDepthStencilValue = on and 1 or 0 end)
end

local function EspRefresh()
    local live = {}

    local function addActor(actor)
        if not Valid(actor) then return end
        for _, comp in ipairs(PrimitiveComponents(actor)) do
            local key = UKey(comp)
            live[key] = true
            espComponents[key] = comp
            ApplyHighlight(comp, true)
        end
    end

    for _, pawn in ipairs(CollectPlayerPawns(true)) do
        addActor(pawn)
    end

    local veh = FindVehicle()
    if veh then addActor(veh) end

    local ok, actors = pcall(FindAllOf, "Actor")
    if ok and actors then
        for _, actor in ipairs(actors) do
            if Valid(actor) then
                local cname = ClassName(actor)
                if IsInteractableClass(cname) and not IsBlockedItemClass(cname) then
                    addActor(actor)
                end
            end
        end
    end

    for key, comp in pairs(espComponents) do
        if not live[key] or not Valid(comp) then
            if Valid(comp) then ApplyHighlight(comp, false) end
            espComponents[key] = nil
        end
    end
end

local function ToggleESP()
    if espActive then
        espActive = false
        espDirty = false
        for key, comp in pairs(espComponents) do
            if Valid(comp) then ApplyHighlight(comp, false) end
            espComponents[key] = nil
        end
        Notify("ESP", false)
        return
    end
    espActive = true
    espDirty = true
    espLastScan = 0
    Notify("ESP", true)
end

local function EspTick()
    if not espActive then return false end
    local now = os.clock()
    if espDirty or now - espLastScan >= 0.5 then
        espLastScan = now
        espDirty = false
        EspRefresh()
    end
    return false
end

local UI_TEXT   = { R = 0.92, G = 0.92, B = 0.88, A = 1.0 }
local UI_DIM    = { R = 0.60, G = 0.60, B = 0.58, A = 1.0 }
local UI_ACCENT = { R = 1.00, G = 0.62, B = 0.18, A = 1.0 }
local UI_BG     = { R = 0.03, G = 0.03, B = 0.04, A = 0.82 }
local UI_ON     = { R = 0.35, G = 0.90, B = 0.45, A = 1.0 }
local UI_OFF    = { R = 0.95, G = 0.35, B = 0.30, A = 1.0 }
local UI_RULE   = { R = 1.00, G = 0.62, B = 0.18, A = 0.25 }

local COLLAPSED = 1
local HIT_TEST_INVISIBLE = 3

local uiCount = 0
local function NewWidget(className, outer)
    uiCount = uiCount + 1
    return StaticConstructObject(
        StaticFindObject("/Script/UMG." .. className),
        outer,
        FName("ClientAdmin_" .. className .. uiCount)
    )
end

local function UiText(tree, str, color, size, bold)
    local tb = NewWidget("TextBlock", tree)
    tb:SetText(FText(str))
    tb:SetColorAndOpacity({ SpecifiedColor = color, ColorUseRule = 0 })
    pcall(function()
        tb.Font.Size = size
        tb.Font.TypefaceFontName = FName(bold and "Bold" or "Regular")
    end)
    return tb
end

local BIND_ROWS = {
    { key = "F1",    label = "Fly / Noclip" },
    { key = "F2",    label = "Speed boost" },
    { key = "Space", label = "Air jump (only when enabled)" },
    { key = "Home",  label = "Air jump toggle" },
    { key = "F3",    label = "TP to crosshair" },
    { key = "F4",    label = "TP to RV" },
    { key = "F5",    label = "Spectate next player" },
    { key = "F6",    label = "TP to selected player" },
    { key = "F7",    label = "View self" },
    { key = "F8",    label = "Item magnet" },
    { key = "F10",   label = "Orbit shield" },
    { key = "Insert", label = "ESP / X-Ray" },
    { key = "F12",   label = "Gravity gun / Yeet" },
    { key = "LAlt",  label = "Show this list (50 s)" },
}

local bindWidget = nil
local bindHideId = 0

local function BuildBindPanel()
    local widgetObj = NewWidget("UserWidget", FindFirstOf("GameInstance"))
    local tree = NewWidget("WidgetTree", widgetObj)
    widgetObj.WidgetTree = tree

    local canvas = NewWidget("CanvasPanel", tree)
    tree.RootWidget = canvas

    local panel = NewWidget("Border", tree)
    panel:SetBrushColor(UI_BG)
    panel:SetPadding({ Left = 14, Top = 10, Right = 16, Bottom = 10 })
    local slot = canvas:AddChildToCanvas(panel)
    slot:SetAnchors({ Minimum = { X = 1, Y = 0.5 }, Maximum = { X = 1, Y = 0.5 } })
    slot:SetAlignment({ X = 1, Y = 0.5 })
    slot:SetAutoSize(true)
    slot:SetPosition({ X = -24, Y = 0 })

    local list = NewWidget("VerticalBox", tree)
    panel:SetContent(list)

    list:AddChildToVerticalBox(UiText(tree, "CLIENT ADMIN", UI_ACCENT, 12, true))
        :SetPadding({ Left = 0, Top = 0, Right = 0, Bottom = 6 })

    for _, row in ipairs(BIND_ROWS) do
        local line = NewWidget("HorizontalBox", tree)
        line:AddChildToHorizontalBox(UiText(tree, row.key, UI_ACCENT, 11, true))
        line:AddChildToHorizontalBox(UiText(tree, "  " .. row.label, UI_TEXT, 11, false))
        list:AddChildToVerticalBox(line):SetPadding({ Left = 0, Top = 1, Right = 0, Bottom = 1 })
    end

    local rule = NewWidget("Border", tree)
    rule:SetBrushColor(UI_RULE)
    local ruleBox = NewWidget("SizeBox", tree)
    ruleBox:SetHeightOverride(1)
    ruleBox:SetContent(rule)
    list:AddChildToVerticalBox(ruleBox):SetPadding({ Left = 0, Top = 8, Right = 0, Bottom = 6 })

    list:AddChildToVerticalBox(UiText(tree, "Fly: WASD, Space up, Ctrl down, Shift x2", UI_DIM, 9, false))

    widgetObj:AddToViewport(100)
    widgetObj:SetVisibility(COLLAPSED)
    return widgetObj
end

local function ShowBindList()
    ExecuteInGameThread(function()
        local ok, err = pcall(function()
            if not (bindWidget and bindWidget:IsValid()) then
                bindWidget = BuildBindPanel()
            end
            bindWidget:SetVisibility(HIT_TEST_INVISIBLE)
            Log("bind list shown (50 s)")

            bindHideId = bindHideId + 1
            local id = bindHideId
            ExecuteInGameThreadWithDelay(50000, function()
                if id == bindHideId and bindWidget and bindWidget:IsValid() then
                    bindWidget:SetVisibility(COLLAPSED)
                end
            end)
        end)
        if not ok then Log("UI error (binds): " .. tostring(err)) end
    end)
end

local toastWidget = nil
local toastId = 0

local TOGGLE_LABELS = {
    ["Fly/Noclip"] = "Noclip",
    ["Speed boost"] = "Speed",
    ["Air jump"] = "AirJump",
    ["Item magnet"] = "Magnet",
    ["Orbit shield"] = "Orbit",
    ["ESP"] = "ESP",
}

local function BuildStateToast()
    local widgetObj = NewWidget("UserWidget", FindFirstOf("GameInstance"))
    local tree = NewWidget("WidgetTree", widgetObj)
    widgetObj.WidgetTree = tree

    local canvas = NewWidget("CanvasPanel", tree)
    tree.RootWidget = canvas

    local panel = NewWidget("Border", tree)
    panel:SetBrushColor(UI_BG)
    panel:SetPadding({ Left = 12, Top = 6, Right = 14, Bottom = 6 })
    local slot = canvas:AddChildToCanvas(panel)
    slot:SetAnchors({ Minimum = { X = 0.5, Y = 0.88 }, Maximum = { X = 0.5, Y = 0.88 } })
    slot:SetAlignment({ X = 0.5, Y = 0.5 })
    slot:SetAutoSize(true)

    local line = NewWidget("HorizontalBox", tree)
    panel:SetContent(line)
    local label = UiText(tree, "", UI_TEXT, 12, true)
    local state = UiText(tree, "", UI_ON, 12, true)
    line:AddChildToHorizontalBox(label)
    line:AddChildToHorizontalBox(state)

    widgetObj:AddToViewport(101)
    widgetObj:SetVisibility(COLLAPSED)
    return { widget = widgetObj, label = label, state = state }
end

ShowToast = function(msg, on)
    ExecuteInGameThread(function()
        local ok, err = pcall(function()
            if not (toastWidget and toastWidget.widget:IsValid()) then
                toastWidget = BuildStateToast()
            end
            local label = TOGGLE_LABELS[msg] or msg
            toastWidget.label:SetText(FText(label))
            toastWidget.state:SetText(FText(on and "  ✓ ON" or "  × OFF"))
            toastWidget.state:SetColorAndOpacity({ SpecifiedColor = on and UI_ON or UI_OFF, ColorUseRule = 0 })
            toastWidget.widget:SetVisibility(HIT_TEST_INVISIBLE)

            toastId = toastId + 1
            local id = toastId
            ExecuteInGameThreadWithDelay(2500, function()
                if id == toastId and toastWidget and toastWidget.widget:IsValid() then
                    toastWidget.widget:SetVisibility(COLLAPSED)
                end
            end)
        end)
        if not ok then Log("UI error (toast): " .. tostring(err)) end
    end)
end

local function Bind(keyName, fn)
    local key = Key[keyName]
    if not key then
        Log("Unknown key: " .. tostring(keyName))
        return
    end
    RegisterKeyBind(key, function()
        ExecuteInGameThread(function()
            local ok, err = pcall(fn)
            if not ok then Log("Action error: " .. tostring(err)) end
        end)
    end)
end

Bind("F1",  ToggleFly)
Bind("F2",  ToggleSpeed)
Bind("SPACE", AirJump)
Bind("HOME", ToggleAirJump)
Bind("F3",  TPCrosshair)
Bind("F4",  TPRV)
Bind("F5",  SpectateNext)
Bind("F6",  TeleportToSelectedPlayer)
Bind("F7",  SpectateSelf)
Bind("F8",  ToggleMagnet)
Bind("F10", ToggleOrbit)
Bind("INS", ToggleESP)
Bind("F12", Yeet)

RegisterKeyBind(0x12, { ModifierKey.ALT }, function()
    ExecuteInGameThread(function()
        local ok, err = pcall(ShowBindList)
        if not ok then Log("Action error: " .. tostring(err)) end
    end)
end)

LoopAsync(16, FlyTick)
LoopAsync(30, SpeedTick)
LoopAsync(30, MagnetTick)
LoopAsync(16, OrbitTick)
LoopAsync(200, EspTick)

Log("loaded | F1 Fly | F2 Speed | Home AirJumpToggle | Space AirJump | F3 Crosshair | F4 RV | " ..
    "F5 Spectate | F6 TPPlayer | F7 Self | F8 Magnet | F10 Orbit | INS ESP | F12 Yeet | LAlt Binds")

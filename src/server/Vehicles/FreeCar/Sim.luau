-- ModuleScript → ServerScriptService.Server.Vehicles.FreeCar.Sim
-- One car's motion as plain math over an injected `world` (no Instances), so the Lune harness
-- can drive it over mock terrain. FreeCar owns one state per car and steps it every Heartbeat.
--
--   local s = Sim.new(spec, Vehicles, cf, { maxSpeed = 62, offroad = { Mud = 0.3 } })
--   Sim.step(s, { throttle = 1, steer = 0, handbrake = false, engine = true }, world, dt)
--   root pose = Sim.pose(s)   ·   events this step: s.crash, s.scrape, s.land, s.splash, s.deep
--   s.sinking = true → Sim.step runs the sink (float, go under, settle: s.sunk)
--
-- The model, in short: four (or more) wheel probes straight down give the ground under each
-- wheel; a plane through them sets the body's height, pitch and roll. Gravity takes over when the
-- ground falls away faster than it (crests, ramps: air), and a touchdown faster than
-- LandSoft/LandHard is reported. On the ground: engine / brakes / handbrake / rolling drag along
-- the nose, a bicycle-model yaw from the steering (the lock fades with speed), sideways grip
-- that kills a slide (less on loose ground, much less on the handbrake: drifts), and the hill's
-- pull (traction fades between ClimbAngle and SlideAngle: too steep and it slides back). The
-- move is swept as a box against parts (from StepHeight up) and terrain (from WallHeight up):
-- a hit stops it at the surface and bounces it off (a crash) or slides it along (a scrape).
-- Turning is checked with short rays from the body's corners, so it never swings into a trunk.

local Sim = {}

export type World = {
	-- straight down from `origin`: the ground's Y, normal and material name (parts and terrain,
	-- never water). `step`: a wheel's asking, and that's as high as it can climb (FreeCar: a
	-- ledge taller than that which a night says gives is no ground, and what's under it is)
	-- (its fourth: true, a ledge taller than `step` that the wheel's let up all the same)
	ground: (origin: Vector3, length: number, step: number?) -> (number?, Vector3?, string?, boolean?),
	-- a box swept by `disp`: distance to the first solid thing (parts, or terrain only)
	sweep: (cf: CFrame, size: Vector3, disp: Vector3, terrain: boolean) -> (number?, Vector3?),
	-- does a ray hit anything solid? (parts; terrain too when `terrain`)
	ray: (from: Vector3, dir: Vector3, terrain: boolean) -> boolean,
	-- the water surface's Y over (x, z) near height y, if there's water there
	water: (x: number, z: number, y: number) -> number?,
	-- is there room to stand at `pos` (a character-sized box, clear of parts and terrain)?
	room: ((pos: Vector3) -> boolean)?,
}

export type Spec = {
	wheels: { Vector3 }, -- wheel contact points in root space (y = 0)
	radius: number,
	base: number, -- wheelbase
	rearZ: number, -- rear axle (root space z, positive)
	track: number,
	box: { min: Vector3, max: Vector3 }, -- the body (root space)
	clearance: number, -- floor height over the ground
	partsBox: { center: Vector3, size: Vector3 },
	terrainBox: { center: Vector3, size: Vector3 },
	perimeter: { Vector3 },
	perimeterTerrain: { boolean },
}

local function clamp(x: number, lo: number, hi: number): number
	return if x < lo then lo elseif x > hi then hi else x
end

local function approach(x: number, target: number, delta: number): number
	if x < target then
		return math.min(target, x + delta)
	end
	return math.max(target, x - delta)
end

local function poseOf(pos: Vector3, yaw: number, pitch: number, roll: number): CFrame
	return CFrame.new(pos) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll)
end
Sim.poseOf = poseOf

function Sim.yawOf(cf: CFrame): number
	local look = cf.LookVector
	return math.atan2(-look.X, -look.Z)
end

-- The body and wheels (root space) → everything the step needs, worked out once per car.
function Sim.spec(wheels: { Vector3 }, boxMin: Vector3, boxMax: Vector3, radius: number, T: any): Spec
	local fz, fn, rz, rn, lx, ln, rx, rxn = 0, 0, 0, 0, 0, 0, 0, 0
	for _, w in wheels do
		if w.Z < 0 then
			fz += w.Z
			fn += 1
		else
			rz += w.Z
			rn += 1
		end
		if w.X < 0 then
			lx += w.X
			ln += 1
		else
			rx += w.X
			rxn += 1
		end
	end
	local frontZ = if fn > 0 then fz / fn else boxMin.Z * 0.6
	local rearZ = if rn > 0 then rz / rn else boxMax.Z * 0.6
	local track = (if rxn > 0 then rx / rxn else boxMax.X * 0.8) - (if ln > 0 then lx / ln else boxMin.X * 0.8)
	local inset = 0.15
	local x0, x1 = boxMin.X + inset, boxMax.X - inset
	local z0, z1 = boxMin.Z + inset, boxMax.Z - inset
	local top = boxMax.Y - 0.1
	local function box(bottom: number): { center: Vector3, size: Vector3 }
		local b = math.min(bottom, top - 0.5)
		return {
			center = Vector3.new((x0 + x1) / 2, (b + top) / 2, (z0 + z1) / 2),
			size = Vector3.new(x1 - x0, top - b, z1 - z0),
		}
	end
	-- Rotation probes: the corners and the middle of each side, low (parts) and high (terrain).
	local perimeter, perimeterTerrain = {}, {}
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	for _, h in { math.min(T.StepHeight + 0.4, top - 0.2), math.min(T.WallHeight + 0.6, top - 0.1) } do
		for _, p in { { x0, z0 }, { x1, z0 }, { x0, z1 }, { x1, z1 }, { cx, z0 }, { cx, z1 }, { x0, cz }, { x1, cz } } do
			table.insert(perimeter, Vector3.new(p[1], h, p[2]))
			table.insert(perimeterTerrain, h >= T.WallHeight)
		end
	end
	return {
		wheels = wheels,
		radius = radius,
		base = math.max(1, rearZ - frontZ),
		rearZ = rearZ,
		track = math.max(1, track),
		box = { min = boxMin, max = boxMax },
		clearance = math.max(0.3, boxMin.Y),
		partsBox = box(T.StepHeight),
		terrainBox = box(T.WallHeight),
		perimeter = perimeter,
		perimeterTerrain = perimeterTerrain,
	}
end

function Sim.new(spec: Spec, data: any, cf: CFrame, overrides: { [string]: any }?): { [string]: any }
	local n = #spec.wheels
	local o = overrides or {}
	local s = {
		spec = spec,
		T = data.Car,
		W = data.Water,
		surfaces = data.Surfaces,
		maxSpeed = o.maxSpeed or data.Car.MaxSpeed,
		offroad = o.offroad or {},
		-- (Shared.Vehicles' OFFROAD_AS_ROAD, FreeCar.spawn: every ground's top speed is the road's.)
		flat = o.flat == true,
		pos = cf.Position,
		yaw = Sim.yawOf(cf),
		pitch = 0,
		roll = 0,
		vel = Vector3.zero,
		vy = 0,
		groundVy = 0,
		lastTargetY = cf.Position.Y,
		air = false,
		airTime = 0,
		fresh = true,
		steer = 0,
		steerAngle = 0,
		yawRate = 0,
		vF = 0,
		lastVF = 0,
		wheelH = table.create(n, 0),
		wheelHit = table.create(n, false),
		wheelMat = table.create(n, "Default"),
		stepHit = table.create(n, false),
		hits = 0,
		prevHits = 0,
		surface = "Default",
		speedMult = 1,
		grip = 8,
		drag = 0,
		rough = 0.3,
		slope = 0,
		normal = Vector3.yAxis,
		waterY = nil :: number?,
		depth = 0,
		shallow = false,
		deep = false,
		sinking = false,
		sinkT = 0,
		sunk = false,
		bob = { h = 0, hv = 0, p = 0, pv = 0, r = 0, rv = 0 },
		braking = false,
		reversing = false,
		sliding = 0,
		-- events (the owner reads them after each step; step clears them first)
		crash = 0,
		crashN = nil :: Vector3?,
		scrape = 0,
		land = 0,
		splash = 0,
		blocked = false,
		lost = false,
		safe = Sim.poseOf(cf.Position, Sim.yawOf(cf), 0, 0),
	}
	return s
end

-- Put it somewhere new (FreeCar snaps `cf` onto the ground first). It settles on the next step.
function Sim.teleport(s: { [string]: any }, cf: CFrame)
	s.pos = cf.Position
	s.yaw = Sim.yawOf(cf)
	s.pitch, s.roll = 0, 0
	s.vel = Vector3.zero
	s.vy, s.groundVy = 0, 0
	s.lastTargetY = cf.Position.Y
	s.prevHits = 0
	s.air, s.airTime = false, 0
	s.fresh = true
	s.steer, s.steerAngle, s.yawRate, s.vF, s.lastVF = 0, 0, 0, 0, 0
	s.sinking, s.sinkT, s.sunk, s.deep, s.lost = false, 0, false, false, false
	local b = s.bob
	b.h, b.hv, b.p, b.pv, b.r, b.rv = 0, 0, 0, 0, 0, 0
end

-- The root's CFrame this frame: the ground pose plus the springy body.
function Sim.pose(s: { [string]: any }): CFrame
	local b = s.bob
	return poseOf(s.pos + Vector3.new(0, b.h, 0), s.yaw, s.pitch + b.p, s.roll + b.r)
end

function Sim.speed(s: { [string]: any }): number
	return s.vel.Magnitude
end

-- Ground -----------------------------------------------------------------------------------------

local function surfaceOf(s: { [string]: any }, mat: string?): any
	local surf = s.surfaces[mat or "Default"] or s.surfaces.Default
	return surf
end

-- Probe under every wheel; returns the body's target height, pitch and roll (and sets the
-- surface the car's on, the slope, which wheels found ground).
local function probe(s: { [string]: any }, world: World, up: number, down: number): (number, number, number)
	local spec, T = s.spec, s.T
	local pose = poseOf(s.pos, s.yaw, s.pitch, s.roll)
	local hits = 0
	local speedSum, gripSum, dragSum, roughSum = 0, 0, 0, 0
	local wheels = spec.wheels
	for i, off in wheels do
		local wp = pose:PointToWorldSpace(off)
		local step = if s.fresh then nil else wp.Y + T.MaxStep
		local y, _, mat, climb = world.ground(Vector3.new(wp.X, wp.Y + up, wp.Z), up + down, step)
		s.stepHit[i] = false
		if y then
			if y > wp.Y + T.MaxStep and not s.fresh and not climb then
				-- A ledge too tall to roll up: this wheel keeps its height (FreeCar's step blocks
				-- the car if it's driving into it).
				s.stepHit[i] = true
				y = wp.Y
			end
			hits += 1
			s.wheelHit[i] = true
			s.wheelH[i] = y
			local m = mat or "Default"
			s.wheelMat[i] = m
			local surf = surfaceOf(s, m)
			speedSum += if s.flat and m ~= "Water" then 1 else (s.offroad[m] or surf.speed)
			gripSum += surf.grip
			dragSum += surf.drag
			roughSum += surf.rough
		else
			s.wheelHit[i] = false
			s.wheelH[i] = wp.Y - down
		end
	end
	s.hits = hits
	if hits > 0 then
		s.speedMult = speedSum / hits
		s.grip = gripSum / hits
		s.drag = dragSum / hits
		s.rough = roughSum / hits
		-- The surface most wheels are on (the tyre sound, the HUD).
		local best, bestN = s.surface, 0
		for i = 1, #wheels do
			if s.wheelHit[i] then
				local m, c = s.wheelMat[i], 0
				for j = 1, #wheels do
					if s.wheelHit[j] and s.wheelMat[j] == m then
						c += 1
					end
				end
				if c > bestN then
					best, bestN = m, c
				end
			end
		end
		s.surface = best
	end
	-- The plane through the wheels.
	local fSum, fN, rSum, rN, lSum, lN, gSum, gN = 0, 0, 0, 0, 0, 0, 0, 0
	for i, off in wheels do
		local h = s.wheelH[i]
		if off.Z < 0 then
			fSum += h
			fN += 1
		else
			rSum += h
			rN += 1
		end
		if off.X < 0 then
			lSum += h
			lN += 1
		else
			gSum += h
			gN += 1
		end
	end
	local front = if fN > 0 then fSum / fN else rSum / math.max(rN, 1)
	local rear = if rN > 0 then rSum / rN else front
	local left = if lN > 0 then lSum / lN else gSum / math.max(gN, 1)
	local right = if gN > 0 then gSum / gN else left
	local tPitch = clamp(math.atan2(front - rear, spec.base), -0.9, 0.9)
	local tRoll = clamp(math.atan2(right - left, spec.track), -0.9, 0.9)
	local targetY = rear + (front - rear) * (spec.rearZ / spec.base)
	local n = (CFrame.Angles(0, s.yaw, 0) * CFrame.Angles(tPitch, 0, 0) * CFrame.Angles(0, 0, tRoll)).UpVector
	s.normal = n
	s.slope = math.acos(clamp(n.Y, -1, 1))
	return targetY, tPitch, tRoll
end

-- Springs and collisions ---------------------------------------------------------------------

local function spring(
	b: { [string]: number },
	x: string,
	v: string,
	target: number,
	k: number,
	zeta: number,
	dt: number
)
	local c = 2 * zeta * math.sqrt(k)
	b[v] += (k * (target - b[x]) - c * b[v]) * dt
	b[x] += b[v] * dt
end

-- Hit something with outward normal `n`: a crash (stop, bounce back a little) or a scrape
-- (slide along it).
function Sim.collide(s: { [string]: any }, n: Vector3)
	local T = s.T
	local nf = Vector3.new(n.X, 0, n.Z)
	if nf.Magnitude < 1e-3 then
		return
	end
	nf = nf.Unit
	local vn = s.vel:Dot(nf)
	s.blocked = true
	if vn >= 0 then
		return
	end
	local impact = -vn
	local vt = s.vel - nf * vn
	local fwd = Vector3.new(-math.sin(s.yaw), 0, -math.cos(s.yaw))
	if impact > T.CrashSpeed then
		s.vel = vt * 0.35 + nf * (impact * T.Bounce)
		if impact > s.crash then
			s.crash = impact
			s.crashN = nf
		end
		-- The body pitches into it (nose down into a tree, tail down backing into one).
		local b = s.bob
		b.pv += impact * T.Bob.CrashKick * nf:Dot(fwd) * 6
		b.hv -= impact * T.Bob.CrashKick
	else
		s.vel = vt * (1 - math.min(0.6, impact * 0.04))
		s.scrape = math.max(s.scrape, impact)
	end
end

-- The box sweeps: parts from StepHeight up, terrain from WallHeight up. Up-facing hits are ground
-- to drive onto (a ramp's top, a gentle bank), not walls.
local function sweep(s: { [string]: any }, world: World, pose: CFrame, disp: Vector3): (number?, Vector3?)
	local spec = s.spec
	local best, bestN = nil, nil
	local pb, tb = spec.partsBox, spec.terrainBox
	local d1, n1 = world.sweep(pose * CFrame.new(pb.center), pb.size, disp, false)
	if d1 and n1 and n1.Y < 0.72 then
		best, bestN = d1, n1
	end
	local d2, n2 = world.sweep(pose * CFrame.new(tb.center), tb.size, disp, true)
	if d2 and n2 and n2.Y < 0.8 and (not best or d2 < best) then
		best, bestN = d2, n2
	end
	return best, bestN
end

-- Move by `disp` (horizontal) without going into anything: up to two slides along walls.
local function translate(s: { [string]: any }, world: World, disp: Vector3, respond: boolean): Vector3
	local T = s.T
	local pose = poseOf(s.pos, s.yaw, s.pitch, s.roll)
	local moved = Vector3.zero
	local rem = disp
	for _ = 1, 2 do
		local len = rem.Magnitude
		if len < 1e-5 then
			break
		end
		local dist, n = sweep(s, world, pose + moved, rem)
		if not dist or not n then
			moved += rem
			break
		end
		local dir = rem / len
		local go = math.clamp(dist - T.Skin, 0, len)
		moved += dir * go
		if respond then
			Sim.collide(s, n)
		else
			s.vel = Vector3.zero
		end
		local left = rem - dir * go
		local nf = Vector3.new(n.X, 0, n.Z)
		if nf.Magnitude < 1e-3 then
			break
		end
		nf = nf.Unit
		rem = left - nf * left:Dot(nf)
	end
	return Vector3.new(moved.X, 0, moved.Z)
end

-- Would turning to `yaw` swing a corner of the body into something?
local function rotationBlocked(s: { [string]: any }, world: World, yaw: number): boolean
	local spec, T = s.spec, s.T
	local a = poseOf(s.pos, s.yaw, s.pitch, s.roll)
	local b = poseOf(s.pos, yaw, s.pitch, s.roll)
	for i, p in spec.perimeter do
		local pa = a:PointToWorldSpace(p)
		local d = b:PointToWorldSpace(p) - pa
		local m = d.Magnitude
		if m > 1e-4 and world.ray(pa, d * ((m + T.Skin) / m), spec.perimeterTerrain[i]) then
			return true
		end
	end
	return false
end

local function springs(s: { [string]: any }, dt: number, aLong: number, aLat: number)
	local B = s.T.Bob
	local b = s.bob
	local pT = if s.air then 0 else clamp(aLong * B.PitchPerAccel, -B.MaxPitch, B.MaxPitch)
	local rT = if s.air then 0 else clamp(aLat * B.RollPerAccel, -B.MaxRoll, B.MaxRoll)
	spring(b, "p", "pv", pT, B.TiltK, B.TiltZeta, dt)
	spring(b, "r", "rv", rT, B.TiltK, B.TiltZeta, dt)
	spring(b, "h", "hv", 0, B.HeaveK, B.HeaveZeta, dt)
	b.h = clamp(b.h, -0.6, 0.4)
	b.p = clamp(b.p, -0.16, 0.16)
	b.r = clamp(b.r, -0.13, 0.13)
end

-- Sinking: it floats a moment (bobbing, nose going down), then goes under and settles on the bottom.
local function stepSink(s: { [string]: any }, world: World, dt: number)
	local W = s.W
	s.sinkT += dt
	local surface = s.waterY or (s.pos.Y + W.FloatDepth)
	local bed = world.ground(s.pos + Vector3.new(0, 3, 0), 120)
	local bedY = bed or (s.pos.Y - 80)
	s.vel *= math.exp(-2.4 * dt)
	local y = s.pos.Y
	if s.sinkT < W.FloatTime then
		local target = math.max(surface - W.FloatDepth + math.sin(s.sinkT * 5) * 0.12, bedY)
		s.vy += ((target - y) * 40 - s.vy * 9) * dt
	else
		s.vy = approach(s.vy, -W.SinkSpeed, 5 * dt)
	end
	y += s.vy * dt
	if y <= bedY then
		y = bedY
		s.vy = 0
		if s.sinkT >= W.FloatTime then
			s.sunk = true
		end
	end
	local tp = if s.sinkT < W.FloatTime then -0.1 else -0.22
	s.pitch += (tp - s.pitch) * math.min(1, dt * 1.5)
	s.roll += (0.07 * math.sin(s.sinkT * 0.9) - s.roll) * math.min(1, dt)
	local moved = translate(s, world, s.vel * dt, false)
	s.pos = Vector3.new(s.pos.X + moved.X, y, s.pos.Z + moved.Z)
	s.air = false
	s.steerAngle *= 0.9
	springs(s, dt, 0, 0)
end

-- The step ---------------------------------------------------------------------------------------

function Sim.step(s: { [string]: any }, input: { [string]: any }, world: World, dt: number)
	local T, W, spec = s.T, s.W, s.spec
	s.crash, s.crashN, s.scrape, s.land, s.splash, s.blocked = 0, nil, 0, 0, 0, false
	if s.sinking then
		stepSink(s, world, dt)
		return
	end

	-- Inputs: the wheel turns toward the stick at SteerRate, back faster.
	local steerIn = clamp(tonumber(input.steer) or 0, -1, 1)
	local returning = math.abs(steerIn) < math.abs(s.steer) or steerIn * s.steer < 0
	s.steer = approach(s.steer, steerIn, (if returning then T.SteerReturn else T.SteerRate) * dt)
	local throttle = clamp(tonumber(input.throttle) or 0, -1, 1)
	local engine = input.engine == true
	local handbrake = input.handbrake == true

	-- Ground and water. (Just placed: probe far up and down, twice, so it lands on the slope
	-- it was put on instead of inside it.)
	local targetY, tPitch, tRoll
	if s.fresh then
		for _ = 1, 2 do
			targetY, tPitch, tRoll = probe(s, world, 40, 60)
			if s.hits > 0 then
				s.pos = Vector3.new(s.pos.X, targetY, s.pos.Z)
				s.pitch, s.roll = tPitch, tRoll
			end
		end
		s.fresh = false
		s.lastTargetY = targetY
		s.prevHits = s.hits
	else
		targetY, tPitch, tRoll = probe(s, world, T.SuspUp, T.SuspDown)
	end
	local wy = world.water(s.pos.X, s.pos.Z, s.pos.Y)
	s.waterY = wy
	local depth = if wy then wy - s.pos.Y else 0
	local wasShallow = s.shallow
	s.depth = depth
	s.shallow = depth > W.Shallow
	if depth > spec.clearance + W.SinkDepth then
		s.deep = true
	end
	if s.shallow and not wasShallow then
		s.splash = s.vel.Magnitude + math.max(0, -s.vy)
	end

	-- Up and down: on the ground it follows the plane; gravity takes over when the ground falls
	-- away faster (crests, ramp lips), and a hard touchdown is reported.
	local wasAir = s.air
	local vyFree = math.max(s.vy - T.AirGravity * dt, -T.MaxFall)
	local yFree = s.pos.Y + vyFree * dt
	-- How fast the ground itself rises or falls under it (only meaningful when it was on the
	-- ground last step too: in the air the target is the wheels hanging at full droop).
	local groundVy = if wasAir or s.prevHits == 0 then 0 else clamp((targetY - s.lastTargetY) / dt, -80, 80)
	s.lastTargetY = targetY
	s.prevHits = s.hits
	if s.hits > 0 and yFree <= targetY then
		local impact = groundVy - vyFree
		if impact > T.LandSoft then
			s.land = impact
			s.bob.hv -= impact * T.Bob.LandKick
		end
		-- (Smoothed: a ramp throws it at the ramp's rate, a single curb only gives a small hop.)
		local prev = s.groundVy
		s.groundVy += (groundVy - s.groundVy) * math.min(1, dt * 15)
		s.bob.hv -= clamp(s.groundVy - prev, -8, 8) * 0.012
		s.vy = clamp(s.groundVy, -60, T.LaunchMax)
		s.pos = Vector3.new(s.pos.X, targetY, s.pos.Z)
		s.air = false
		s.airTime = 0
	else
		s.pos = Vector3.new(s.pos.X, yFree, s.pos.Z)
		s.vy = vyFree
		s.groundVy = 0
		local gap = if s.hits > 0 then yFree - targetY else math.huge
		s.air = gap > T.AirGap
		if s.air then
			s.airTime += dt
		end
	end
	-- Fell out of the world (through a seam, off the map): FreeCar puts it back at s.safe.
	if s.air and s.vy < -60 and s.hits == 0 and not world.ground(s.pos + Vector3.new(0, 2, 0), 400) then
		s.lost = true
	end
	if not s.air and s.hits == #spec.wheels and s.slope < math.rad(24) and not s.shallow and s.vel.Magnitude < 40 then
		s.safe = Sim.poseOf(s.pos, s.yaw, 0, 0)
	end
	if not s.air then
		local k = math.min(1, dt * T.PitchRate * (if wasAir then 2.5 else 1))
		s.pitch += (tPitch - s.pitch) * k
		s.roll += (tRoll - s.roll) * k
	else
		local k = math.min(1, dt * 0.7)
		s.pitch += (-0.08 - s.pitch) * k
		s.roll -= s.roll * k
	end

	-- Along the ground.
	local fwd = Vector3.new(-math.sin(s.yaw), 0, -math.cos(s.yaw))
	local right = Vector3.new(math.cos(s.yaw), 0, -math.sin(s.yaw))
	local vF = s.vel:Dot(fwd)
	local vR = s.vel:Dot(right)
	local yawRate = 0
	local braking, reversing = false, false
	if not s.air then
		local traction = 1 - clamp((s.slope - T.ClimbAngle) / (T.SlideAngle - T.ClimbAngle), 0, 1)
		local grip = s.grip * traction
		local cap = s.maxSpeed * s.speedMult
		local drag = s.drag
		if s.shallow then
			cap *= W.ShallowMult
			drag += W.ShallowDrag
		end
		local accel = 0
		if throttle > 0.05 then
			if vF < -0.5 then
				braking = true
				accel = T.Brake * throttle
			elseif engine then
				accel = T.Accel * throttle * math.max(0, 1 - (math.max(vF, 0) / cap) ^ (T.AccelFade or 2))
			end
		elseif throttle < -0.05 then
			if vF > 0.5 then
				braking = true
				accel = T.Brake * throttle
			elseif engine then
				reversing = true
				local rcap = T.ReverseSpeed * math.min(1, s.speedMult * 1.3)
				accel = T.ReverseAccel * throttle * math.max(0, 1 - (math.max(-vF, 0) / rcap) ^ 2)
			end
		end
		accel *= traction
		vF += accel * dt
		local driving = accel ~= 0 and not braking
		-- (s.flat: under power no ground holds it back, as asphalt doesn't, so it gets to its top
		-- speed as fast as on the road. Lifting off, the ground's drag is the ground's still.)
		local resist = if driving then (if s.flat then 0 else drag * 0.15) else drag
		if not driving then
			resist += T.Coast
			-- (Not a runaway, its driver gone out of the door at speed: nobody lifted off. It keeps
			-- what it had but for the road: the lead's "it keeps its momentum until it slows down
			-- or crashes".)
			if engine and math.abs(throttle) < 0.05 and not input.runaway then
				resist += T.EngineBrake
			end
		end
		if handbrake then
			resist += T.Handbrake * traction
			braking = true
		end
		vF = approach(vF, 0, resist * dt)
		if vF > cap then
			vF -= (vF - cap) * math.min(1, T.OverCapDrag * dt)
		end
		-- Steering: a bicycle model; the lock fades with speed, loose ground turns wider.
		local lock = T.SteerLock / (1 + (math.abs(vF) / T.SteerFalloff) ^ (T.SteerFade or 2))
		s.steerAngle = s.steer * lock
		yawRate = -(vF / spec.base) * math.tan(s.steerAngle)
		yawRate *= 0.55 + 0.45 * math.min(1, grip / 8)
		if handbrake and math.abs(vF) > 5 then
			yawRate *= T.DriftYaw
		end
		-- Grip kills the sideways slide (barely, on the handbrake: the tail comes round).
		vR *= math.exp(-grip * (if handbrake then T.DriftGrip else 1) * dt)
		s.vel = fwd * vF + right * vR
		-- The hill pulls it down.
		local n = s.normal
		s.vel += Vector3.new(n.X, 0, n.Z) * (T.SlopeGravity * dt)
		-- Stopped on a gentle slope with nothing pressed (or the brakes on): it stays put.
		local still = math.abs(throttle) < 0.05 or braking or not engine
		if s.vel.Magnitude < 0.35 and still and s.slope < T.HoldAngle then
			s.vel = Vector3.zero
		end
	else
		s.vel *= 1 - math.min(1, 0.04 * dt)
		yawRate = s.yawRate * math.exp(-1.5 * dt)
		s.steerAngle = s.steer * T.SteerLock
	end
	s.braking, s.reversing = braking, reversing

	-- Turn, unless a corner would swing into something.
	local newYaw = s.yaw + yawRate * dt
	if math.abs(yawRate * dt) > 1e-5 and rotationBlocked(s, world, newYaw) then
		newYaw = s.yaw
		yawRate = 0
		s.scrape = math.max(s.scrape, 2)
		s.blocked = true
	end
	s.yaw = newYaw
	s.yawRate = yawRate

	-- A ledge too tall under a leading wheel stops it like a wall.
	local vFnow = s.vel:Dot(fwd)
	for i, off in spec.wheels do
		if s.stepHit[i] and ((off.Z < 0 and vFnow > 0.1) or (off.Z > 0 and vFnow < -0.1)) then
			Sim.collide(s, if off.Z < 0 then -fwd else fwd)
			break
		end
	end

	-- Move, never into anything.
	local moved = translate(s, world, s.vel * dt, true)
	s.pos += moved

	-- The springy body: squat and dive, lean out of corners.
	local fwd2 = Vector3.new(-math.sin(s.yaw), 0, -math.cos(s.yaw))
	local vFnew = s.vel:Dot(fwd2)
	local aLong = clamp((vFnew - s.lastVF) / dt, -80, 80)
	s.lastVF = vFnew
	s.vF = vFnew
	s.sliding = math.abs(s.vel:Dot(Vector3.new(math.cos(s.yaw), 0, -math.sin(s.yaw))))
	springs(s, dt, aLong, -vFnew * s.yawRate)
end

-- Getting out ------------------------------------------------------------------------------------

-- Somewhere to stand beside the car for whoever sits at `seat` (root space): their own side first,
-- then the other side, the back, the front, then further out. Reachable from the seat without
-- passing through anything, on solid ground (not the lake), with room to stand. nil = nowhere
-- (FreeCar puts them on the roof).
function Sim.exitSpot(s: { [string]: any }, seat: Vector3, world: World): CFrame?
	local spec = s.spec
	local hx = math.max(-spec.box.min.X, spec.box.max.X)
	local side = if seat.X < 0 then -1 else 1
	local flat = poseOf(s.pos, s.yaw, 0, 0)
	local cabin = poseOf(s.pos, s.yaw, s.pitch, s.roll):PointToWorldSpace(Vector3.new(seat.X, 3.2, seat.Z))
	local near, far = hx + 2.2, hx + 5
	local spots = {
		{ side * near, seat.Z },
		{ side * near, seat.Z - 3.5 },
		{ side * near, seat.Z + 3.5 },
		{ -side * near, seat.Z },
		{ -side * near, seat.Z - 3.5 },
		{ -side * near, seat.Z + 3.5 },
		{ 0, spec.box.max.Z + 3 },
		{ 0, spec.box.min.Z - 3 },
		{ side * far, seat.Z },
		{ -side * far, seat.Z },
	}
	local fwd = flat.LookVector
	for _, c in spots do
		local p = flat:PointToWorldSpace(Vector3.new(c[1], 0, c[2]))
		local chest = p + Vector3.new(0, 3, 0)
		if world.ray(cabin, chest - cabin, true) then
			continue -- a tree, a wall, a bank in the way
		end
		local gy = world.ground(p + Vector3.new(0, 6, 0), 14)
		if not gy or math.abs(gy - s.pos.Y) > 6 then
			continue
		end
		local wy = world.water(p.X, p.Z, gy)
		if wy and wy > gy + 1.2 then
			continue -- (into the lake)
		end
		local stand = Vector3.new(p.X, gy + 3.1, p.Z)
		if world.room and not world.room(stand) then
			continue
		end
		return CFrame.lookAt(stand, stand + fwd)
	end
	return nil
end

-- Car against car: do two bodies (flat boxes) overlap? Returns the push-out normal for `a`
-- (pointing from b to a) and the depth.
function Sim.overlap(a: { [string]: any }, b: { [string]: any }): (boolean, Vector3?, number)
	if math.abs(a.pos.Y - b.pos.Y) > 5 then
		return false, nil, 0
	end
	local function frame(s: { [string]: any }): (Vector3, Vector3, Vector3, number, number)
		local box = s.spec.box
		local f = Vector3.new(-math.sin(s.yaw), 0, -math.cos(s.yaw))
		local r = Vector3.new(math.cos(s.yaw), 0, -math.sin(s.yaw))
		local cx, cz = (box.min.X + box.max.X) / 2, (box.min.Z + box.max.Z) / 2
		local c = Vector3.new(s.pos.X, 0, s.pos.Z) + r * cx - f * cz
		return c, f, r, (box.max.X - box.min.X) / 2, (box.max.Z - box.min.Z) / 2
	end
	local ca, fa, ra, hxa, hza = frame(a)
	local cb, fb, rb, hxb, hzb = frame(b)
	local d = ca - cb
	local best, bestAxis = math.huge, nil
	for _, u in { fa, ra, fb, rb } do
		local pa = math.abs(hxa * ra:Dot(u)) + math.abs(hza * fa:Dot(u))
		local pb = math.abs(hxb * rb:Dot(u)) + math.abs(hzb * fb:Dot(u))
		local sep = math.abs(d:Dot(u))
		local o = pa + pb - sep
		if o <= 0 then
			return false, nil, 0
		end
		if o < best then
			best = o
			bestAxis = if d:Dot(u) >= 0 then u else -u
		end
	end
	return true, bestAxis, best
end

return Sim

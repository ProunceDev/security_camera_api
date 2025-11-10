security_camera_api_helpers = {}
local modname = core.get_current_modname()
security_camera_api_helpers.spawn_camera = function(pos, param2)
	local wall_dirs = {
		[0] = {x = 0, y = 1, z = 0},   -- ceiling
		[1] = {x = 0, y = -1, z = 0},  -- floor
		[2] = {x = 1, y = 0, z = 0},   -- +X
		[3] = {x = -1, y = 0, z = 0},  -- -X
		[4] = {x = 0, y = 0, z = 1},   -- +Z
		[5] = {x = 0, y = 0, z = -1},  -- -Z
	}

	local dir = wall_dirs[param2] or {x = 0, y = 0, z = 0}
	local cam_pos = vector.add(pos, vector.multiply(dir, 0.2))
    cam_pos = vector.add(cam_pos, {x=0, y=-0.2, z=0})
	local obj = core.add_entity(cam_pos, modname .. ":camera_01")

	if obj then
        local luaent = obj:get_luaentity()
        luaent.parent_pos = pos
        luaent.parent_rotation = param2
	end
end

security_camera_api_helpers.draw_particle_line = function(start_pos, end_pos, texture, particle_count, particle_size, particle_lifetime)
	local direction = vector.subtract(end_pos, start_pos)
	local distance = vector.length(direction)
	local step = vector.divide(direction, particle_count)

	for i = 0, particle_count do
		local pos = vector.add(start_pos, vector.multiply(step, i))
		core.add_particle({
			pos = pos,
			velocity = {x=0, y=0, z=0},
			acceleration = {x=0, y=0, z=0},
			expirationtime = particle_lifetime,
			size = particle_size,
			texture = texture,
		})
	end
end

security_camera_api_helpers.is_player_in_fov = function(camera_pos, camera_dir, fov_angle, target_pos)
	-- Draw lines at the limits of the FOV for debugging
	--[[local left_dir  = vector.rotate(camera_dir, {x = 0, y =  fov_angle / 2, z = 0})
	local right_dir = vector.rotate(camera_dir, {x = 0, y = -fov_angle / 2, z = 0})

	security_camera_api_helpers.draw_particle_line(
		camera_pos,
		vector.add(camera_pos, vector.multiply(left_dir, 5)),
		"default_dirt.png",
		200, 0.2, 0.1
	)

	security_camera_api_helpers.draw_particle_line(
		camera_pos,
		vector.add(camera_pos, vector.multiply(right_dir, 5)),
		"default_dirt.png",
		200, 0.2, 0.1
	)]]--


	-- use raycasts to determine if target is in FOV and not obstructed
	local to_target = vector.subtract(target_pos, camera_pos)
	local to_target_norm = vector.normalize(to_target)
	local angle_to_target = math.acos(vector.dot(camera_dir, to_target_norm))
	if angle_to_target > (fov_angle / 2) then
		return false
	end
	--[[security_camera_api_helpers.draw_particle_line(
		camera_pos,
		vector.add(camera_pos, vector.multiply(to_target_norm, 5)),
		"default_wood.png",
		200, 0.2, 0.1
	)]]--
	local raycast = core.raycast(camera_pos, target_pos, true, false)
	for pointed_thing in raycast do
		if pointed_thing.type == "object" then
			local obj = pointed_thing.ref
			if obj:is_player() then
				return true
			end
		elseif pointed_thing.type == "node" then
			return false
		end
	end
end

security_camera_api_helpers.rotate_towards = function(current_rotation, target_rotation, max_delta)
	local function approach_angle(current, target, delta)
		local diff = target - current
		diff = (diff + math.pi) % (2 * math.pi) - math.pi  -- Wrap to [-pi, pi]

		if math.abs(diff) <= delta then
			return target
		else
			return current + math.sign(diff) * delta
		end
	end

	return {
		x = approach_angle(current_rotation.x, target_rotation.x, max_delta),
		y = approach_angle(current_rotation.y, target_rotation.y, max_delta),
		z = approach_angle(current_rotation.z, target_rotation.z, max_delta),
	}
end
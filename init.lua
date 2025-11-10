local modname = core.get_current_modname()

-- Run helpers.lua
dofile(core.get_modpath(modname) .. "/helpers.lua")

security_camera_api = {
	registered_on_camera_trigger = {},
}

security_camera_api.register_on_camera_trigger = function(func)
	table.insert(security_camera_api.registered_on_camera_trigger, func)
end

security_camera_api.trigger_camera = function(pos, player)
	core.chat_send_all("Camera at " .. core.pos_to_string(pos) .. " triggered by player " .. player:get_player_name())
	for _, func in ipairs(security_camera_api.registered_on_camera_trigger) do
		func(pos, player)
	end
end

core.register_node(modname .. ":camera_base_01", {
	description = "Security Camera Base",
	drawtype = "mesh",
	mesh = "camerabase01.obj",
	tiles = {"camera_base.png"},
	paramtype = "light",
	paramtype2 = "wallmounted",
	walkable = false,
	sunlight_propagates = false,
	groups = {cracky = 3, oddly_breakable_by_hand = 3, attached_node = 1},

	selection_box = {
		type = "wallmounted",
		wall_side = {-0.5, -0.20, -0.2, -0.4, 0.25, 0.2},
	},

	on_construct = function(pos)
		local node = core.get_node(pos)
		core.after(0, security_camera_api_helpers.spawn_camera, pos, node.param2)
	end,
})

core.register_entity(modname .. ":camera_01", {
	initial_properties = {
		physical = false,
		visual = "mesh",
		mesh = "securitycamera01.obj",
		textures = {"camera_idle.png"},
		collisionbox = {0, 0, 0, 0, 0, 0},
		visual_size = {x = 10, y = 10},
		pointable = false,
		static_save = true,
	},

	parent_pos = nil,
	parent_rotation = nil,
	timer = 0,
	angle_offset = 0,
	vision_cone = nil,
	status = "idle",
	suspicion_level = 0,
	rotation = {x = 0, y = 0, z = 0},
	target_player = nil,

	on_activate = function(self, staticdata, dtime_s)
		self.timer = 0
		self.angle_offset = math.random() * math.pi * 2

		if staticdata and staticdata ~= "" then
			local data = core.deserialize(staticdata)
			if data then
				self.parent_pos = data.parent_pos
				self.parent_rotation = data.parent_rotation
				self.angle_offset = data.angle_offset or self.angle_offset
				self.status = data.status or "idle"
				self.suspicion_level = data.suspicion_level or 0
				self.rotation = data.rotation or {x = 0, y = 0, z = 0}
				self.target_player = data.target_player
			end
		end

		if not self.vision_cone then
			local cone = core.add_entity(self.object:get_pos(), modname .. ":vision_cone")
			if cone then
				self.vision_cone = cone
				cone:set_attach(self.object, "", {x = 0.15, y = 0.22, z = 0}, {x = 0, y = 0, z = 90})
			end
		end
	end,

	get_staticdata = function(self)
		return core.serialize({
			parent_pos = self.parent_pos,
			parent_rotation = self.parent_rotation,
			angle_offset = self.angle_offset,
			status = self.status,
			suspicion_level = self.suspicion_level,
			rotation = self.rotation,
			target_player = self.target_player,
		})
	end,

	on_step = function(self, dtime)
		self.timer = self.timer + dtime
		self.suspicion_level = math.max(0, self.suspicion_level - (100 * dtime))
		if self.suspicion_level == 0 and self.status == "angry" then
			self.status = "idle"
			self.target_player = nil
		end

		if not self.parent_pos then return end

		local node = core.get_node(self.parent_pos)
		if node.name ~= "security_camera_api:camera_base_01" then
			if self.vision_cone then
				self.vision_cone:remove()
				self.vision_cone = nil
			end
			self.object:remove()
			return
		end

		local base_yaw = 0
		if self.parent_rotation == 2 then
			base_yaw = math.rad(180)
		elseif self.parent_rotation == 3 then
			base_yaw = 0
		elseif self.parent_rotation == 4 then
			base_yaw = math.rad(270)
		elseif self.parent_rotation == 5 then
			base_yaw = math.rad(90)
		end

		local sway_speed = 0.6
		local maximum_sway_speed = 2.0
		local target_rotation = {x = 0, y = 0, z = 0}
		if self.status == "idle" then
			local sway_amplitude = math.rad(30)
			local sway_angle = math.sin(self.timer * sway_speed + self.angle_offset) * sway_amplitude

			pitch = 0
			yaw = base_yaw + sway_angle
			roll = math.rad(15)

			target_rotation = {x = pitch, y = yaw, z = roll}

			-- set to idle textures

			self.object:set_properties({
				textures = {"camera_idle.png"},
			})
			if self.vision_cone then
				self.vision_cone:set_properties({
					textures = {"vision_cone_idle.png"},
				})
			end
		elseif self.status == "angry" and self.target_player then
			local player = core.get_player_by_name(self.target_player)
			local player_distance = vector.distance(self.object:get_pos(), player:get_pos())
			local cone_pos = self.vision_cone:get_pos()
			local camera_dir = vector.rotate_around_axis({x = 0, y = 0, z = -1}, {x = 0, y = 1, z = 0}, self.rotation.y + math.rad(90))
			local player_pos = player:get_pos()
			player_pos.y = player_pos.y + 1  -- eye level

			local in_fov = security_camera_api_helpers.is_player_in_fov(
				cone_pos,
				camera_dir,
				math.rad(45),
				player_pos
			)
			if (player and player_distance <= 5 and in_fov) or self.suspicion_level > 0 then
				local player_pos = player:get_pos()
				player_pos.y = player_pos.y + 1  -- eye level

				local camera_pos = self.object:get_pos()
				local dir_to_player = vector.subtract(player_pos, camera_pos)
				dir_to_player = vector.normalize(dir_to_player)

				local yaw = (math.atan2(dir_to_player.x, -dir_to_player.z)) - math.rad(90)
				local pitch = 0
				local roll = math.asin(dir_to_player.y)

				target_rotation = {x = pitch, y = yaw, z = -roll}
				-- set to angry textures

				self.object:set_properties({
					textures = {"camera_angry.png"},
				})
				if self.vision_cone then
					self.vision_cone:set_properties({
						textures = {"vision_cone_angry.png"},
					})
				end
			end
		end
		
		self.rotation = security_camera_api_helpers.rotate_towards(self.rotation, target_rotation, maximum_sway_speed * dtime)

		self.object:set_rotation(self.rotation)

		-- scan for player

		if self.vision_cone then
			local cone_pos = self.vision_cone:get_pos()
			local camera_dir = vector.rotate_around_axis({x = 0, y = 0, z = -1}, {x = 0, y = 1, z = 0}, self.rotation.y + math.rad(90))

			local players = core.get_connected_players()
			for _, player in ipairs(players) do
				local player_pos = player:get_pos()
				local player_distance = vector.distance(cone_pos, player_pos)
				if player_distance <= 5 then
					
					player_pos.y = player_pos.y + 1  -- eye level

					local in_fov = security_camera_api_helpers.is_player_in_fov(
						cone_pos,
						camera_dir,
						math.rad(45),
						player_pos
					)

					if in_fov then
						-- trigger camera
						security_camera_api.trigger_camera(self.parent_pos, player)
						self.target_player = player:get_player_name()
						self.status = "angry"
						self.suspicion_level = 100
					end
				end
			end
		end
	end,

	on_deactivate = function(self)
		if self.vision_cone then
			self.vision_cone:remove()
			self.vision_cone = nil
		end
	end,
})

core.register_entity(modname .. ":vision_cone", {
	initial_properties = {
		physical = false,
		visual = "mesh",
		mesh = "vision_cone.obj",
		textures = {"vision_cone_idle.png"},
		collisionbox = {0, 0, 0, 0, 0, 0},
		visual_size = {x = 4, y = 4, z = 4},
		pointable = false,
		static_save = false,
		use_texture_alpha = true,
	},
})


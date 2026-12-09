extends Reference
# Procedural materials. Every texture here is generated from noise at load
# time, so the game ships no third-party image assets.
class_name MaterialLibrary

var mats = {}

func _init(seed_value: int = 7):
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	mats["floor"] = _blotch_mat(0.95, 3.4, Color(0.52, 0.52, 0.54), Color(0.30, 0.30, 0.32), rng, 0.05, 26.0, 6.0)
	mats["wall"] = _blotch_mat(0.9, 1.1, Color(0.40, 0.39, 0.36), Color(0.21, 0.20, 0.18), rng, 0.0, 34.0, 26.0, 0.07, 256)
	# Two tonal variants, so neighbouring panels are not the same shade.
	mats["wall_b"] = _blotch_mat(0.9, 1.1, Color(0.34, 0.33, 0.30), Color(0.17, 0.17, 0.15), rng, 0.0, 34.0, 26.0, 0.07, 256)
	mats["wall_c"] = _blotch_mat(0.9, 1.1, Color(0.45, 0.44, 0.40), Color(0.25, 0.24, 0.22), rng, 0.0, 34.0, 26.0, 0.07, 256)
	mats["ceiling"] = _blotch_mat(1.0, 2.2, Color(0.40, 0.40, 0.42), Color(0.22, 0.22, 0.24), rng, 0.0, 30.0, 7.0)
	mats["rust"] = _noise_mat(0.85, 3.0, Color(0.55, 0.33, 0.20), Color(0.28, 0.16, 0.10), rng, 0.1)
	mats["metal"] = _noise_mat(0.35, 4.0, Color(0.62, 0.64, 0.66), Color(0.38, 0.39, 0.42), rng, 0.15)
	mats["trim"] = _noise_mat(0.8, 3.2, Color(0.19, 0.20, 0.21), Color(0.10, 0.10, 0.11), rng, 0.0)
	mats["prop_paint"] = _noise_mat(0.55, 3.0, Color(0.42, 0.44, 0.46), Color(0.24, 0.25, 0.27), rng, 0.25)
	mats["prop_plastic"] = _noise_mat(0.45, 2.6, Color(0.50, 0.48, 0.42), Color(0.30, 0.29, 0.25), rng, 0.05)
	mats["prop_card"] = _noise_mat(0.9, 3.4, Color(0.38, 0.30, 0.21), Color(0.20, 0.15, 0.10), rng, 0.0)
	mats["prop_steel"] = _noise_mat(0.35, 4.0, Color(0.34, 0.33, 0.31), Color(0.18, 0.17, 0.16), rng, 0.45)
	mats["door"] = _noise_mat(0.4, 2.0, Color(0.30, 0.32, 0.34), Color(0.16, 0.17, 0.19), rng, 0.1)
	mats["ground"] = _noise_mat(1.0, 6.0, Color(0.34, 0.32, 0.30), Color(0.16, 0.15, 0.14), rng, 0.0)
	mats["rock"] = _noise_mat(1.0, 3.0, Color(0.40, 0.38, 0.36), Color(0.20, 0.19, 0.18), rng, 0.0)
	mats["ship_hull"] = _noise_mat(0.3, 2.0, Color(0.36, 0.39, 0.42), Color(0.25, 0.27, 0.29), rng, 0.05)
	mats["ship_floor"] = _noise_mat(0.5, 1.8, Color(0.40, 0.41, 0.43), Color(0.22, 0.23, 0.24), rng, 0.04)
	# Scrap has to read as an object under the flashlight: bright enough albedo,
	# low metallic (GLES2 has no environment probe, so high metallic just goes
	# black), a tight specular lobe so the beam catches an edge, and a touch of
	# self-emission so it never collapses into a silhouette.
	# Industrial, low saturation: steel grey, rust brown, dull copper, dirty
	# off-white. The boss, the band and the roughness have to carry the read, so
	# nothing here is bright and nothing glows.
	# Bodies are dull and dark so ambient light barely lifts them; the beam has
	# to find the bare metal parts, which are the only smooth surfaces here.
	mats["scrap_a"] = _flat(Color(0.23, 0.17, 0.13), 0.82, 0.00, 0.22)
	mats["scrap_b"] = _flat(Color(0.20, 0.22, 0.24), 0.72, 0.04, 0.30)
	mats["scrap_c"] = _flat(Color(0.25, 0.16, 0.14), 0.80, 0.00, 0.24)
	mats["scrap_d"] = _flat(Color(0.24, 0.24, 0.21), 0.84, 0.00, 0.20)
	mats["scrap_e"] = _flat(Color(0.27, 0.28, 0.30), 0.70, 0.06, 0.34)
	mats["scrap_metal"] = _flat(Color(0.34, 0.35, 0.37), 0.14, 0.10, 1.00)
	# Dark body, but shiny enough that the beam catches an edge and a limb. A
	# fully rough black body reads as a cutout: the silhouette changes shape and
	# nothing tells the eye it is a solid thing.
	mats["monster_skin"] = _flat(Color(0.09, 0.08, 0.08), 0.46, 0.0, 0.9)
	mats["monster_eye"] = _emissive(Color(0.9, 0.55, 0.15), 3.0)
	mats["monster_plate"] = _flat(Color(0.12, 0.115, 0.11), 0.88, 0.12)
	mats["monster_claw"] = _flat(Color(0.16, 0.15, 0.13), 0.6, 0.2)
	mats["light_panel"] = _emissive(Color(0.62, 0.66, 0.58), 0.7)
	mats["screen"] = _emissive(Color(0.25, 0.55, 0.6), 1.1)
	for k in ["ship_hull", "ship_floor", "ground", "rock"]:
		var sc: SpatialMaterial = mats[k]
		sc.params_cull_mode = SpatialMaterial.CULL_DISABLED
	for k in ["ground", "rock"]:
		var mm: SpatialMaterial = mats[k]
		mm.emission_energy = 0.12
	for k in ["scrap_a", "scrap_b", "scrap_c", "scrap_d", "scrap_e"]:
		var sm: SpatialMaterial = mats[k]
		sm.emission_enabled = true
		sm.emission = sm.albedo_color
		sm.emission_energy = 0.0

func _flat(color: Color, roughness: float, metallic: float, specular: float = 0.4) -> SpatialMaterial:
	var m = SpatialMaterial.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	m.metallic_specular = specular
	m.params_cull_mode = SpatialMaterial.CULL_DISABLED
	return m

func _emissive(color: Color, energy: float) -> SpatialMaterial:
	var m = SpatialMaterial.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy = energy
	m.flags_unshaded = true
	return m

func _noise_mat(roughness: float, uv_scale: float, bright: Color, dark: Color, rng: RandomNumberGenerator, metallic: float = 0.0) -> SpatialMaterial:
	var noise = OpenSimplexNoise.new()
	noise.seed = int(rng.randi_range(1, 100000))
	# Coarse: two octaves at a long period read as grime and wear at arm's
	# length instead of dissolving into static.
	noise.octaves = 3
	noise.period = 11.0
	noise.persistence = 0.5
	var tex = NoiseTexture.new()
	tex.width = 128
	tex.height = 128
	tex.seamless = true
	tex.noise = noise
	tex.bump_strength = 0.0
	var m = SpatialMaterial.new()
	m.albedo_texture = tex
	m.albedo_color = bright.linear_interpolate(dark, 0.12)
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.roughness = roughness
	m.metallic = metallic
	m.metallic_specular = 0.35
	# Faint self-lit base so no surface reads as pure black on a GT 210, where
	# omni falloff is steep and ambient contributes very little.
	m.emission_enabled = true
	m.emission = bright
	m.emission_energy = 0.05
	return m

# Walls: one slow noise for big blotches plus a gentle second pass, with the
# contrast compressed into 0.62-1.0 of the base tone. Full-range noise at wall
# uv scale reads as speckled static up close, which looks noisy, not dirty.
func _blotch_mat(roughness: float, uv_scale: float, bright: Color, dark: Color, rng: RandomNumberGenerator, metallic: float = 0.0, period: float = 34.0, grain_period: float = 8.0, grain_w: float = 0.06, res: int = 128) -> SpatialMaterial:
	var blotch = OpenSimplexNoise.new()
	blotch.seed = int(rng.randi_range(1, 100000))
	blotch.octaves = 2
	blotch.period = period
	blotch.persistence = 0.35
	var grain = OpenSimplexNoise.new()
	grain.seed = int(rng.randi_range(1, 100000))
	grain.octaves = 1
	grain.period = grain_period
	grain.persistence = 0.2
	var mid: Color = bright.linear_interpolate(dark, 0.45)
	var img = Image.new()
	img.create(res, res, false, Image.FORMAT_RGB8)
	img.lock()
	for y in range(res):
		for x in range(res):
			var b: float = (blotch.get_noise_2d(float(x) * 2.0, float(y) * 2.0) + 1.0) * 0.5
			var g: float = (grain.get_noise_2d(float(x) * 2.0, float(y) * 2.0) + 1.0) * 0.5
			var k: float = 0.80 + 0.14 * b + grain_w * g
			img.set_pixel(x, y, mid * k)
	img.unlock()
	var tex = ImageTexture.new()
	tex.create_from_image(img, 0)
	var m = SpatialMaterial.new()
	m.albedo_texture = tex
	m.albedo_color = Color(1, 1, 1)
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.roughness = roughness
	m.metallic = metallic
	m.metallic_specular = 0.35
	return m

extends Reference
# Procedural materials. Every texture here is generated from noise at load
# time, so the game ships no third-party image assets.
class_name MaterialLibrary

var mats = {}

func _init(seed_value: int = 7):
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	mats["floor"] = _noise_mat(0.95, 3.4, Color(0.30, 0.30, 0.31), Color(0.16, 0.16, 0.17), rng, 0.05)
	mats["wall"] = _noise_mat(0.9, 2.6, Color(0.34, 0.33, 0.30), Color(0.18, 0.18, 0.17), rng, 0.0)
	mats["ceiling"] = _noise_mat(1.0, 2.2, Color(0.22, 0.22, 0.23), Color(0.10, 0.10, 0.11), rng, 0.0)
	mats["rust"] = _noise_mat(0.85, 3.0, Color(0.33, 0.19, 0.12), Color(0.14, 0.08, 0.05), rng, 0.1)
	mats["metal"] = _noise_mat(0.35, 4.0, Color(0.36, 0.37, 0.39), Color(0.19, 0.20, 0.22), rng, 0.75)
	mats["door"] = _noise_mat(0.4, 2.0, Color(0.28, 0.30, 0.32), Color(0.14, 0.15, 0.16), rng, 0.6)
	mats["ground"] = _noise_mat(1.0, 6.0, Color(0.17, 0.16, 0.15), Color(0.07, 0.07, 0.07), rng, 0.0)
	mats["rock"] = _noise_mat(1.0, 3.0, Color(0.20, 0.19, 0.18), Color(0.08, 0.08, 0.08), rng, 0.0)
	mats["ship_hull"] = _noise_mat(0.3, 2.5, Color(0.30, 0.33, 0.36), Color(0.16, 0.18, 0.20), rng, 0.7)
	mats["ship_floor"] = _noise_mat(0.5, 2.0, Color(0.26, 0.27, 0.29), Color(0.12, 0.13, 0.14), rng, 0.4)
	mats["scrap_a"] = _flat(Color(0.42, 0.33, 0.18), 0.6, 0.5)
	mats["scrap_b"] = _flat(Color(0.25, 0.35, 0.40), 0.5, 0.6)
	mats["scrap_c"] = _flat(Color(0.40, 0.18, 0.16), 0.65, 0.35)
	mats["scrap_d"] = _flat(Color(0.30, 0.42, 0.28), 0.7, 0.25)
	mats["scrap_e"] = _flat(Color(0.45, 0.45, 0.48), 0.3, 0.8)
	mats["monster_skin"] = _flat(Color(0.09, 0.08, 0.08), 0.95, 0.0)
	mats["monster_eye"] = _emissive(Color(0.9, 0.55, 0.15), 3.0)
	mats["light_panel"] = _emissive(Color(0.85, 0.88, 0.82), 1.6)
	mats["screen"] = _emissive(Color(0.25, 0.55, 0.6), 1.1)

func _flat(color: Color, roughness: float, metallic: float) -> SpatialMaterial:
	var m = SpatialMaterial.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	m.metallic_specular = 0.4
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
	noise.octaves = 4
	noise.period = 12.0
	noise.persistence = 0.6
	var tex = NoiseTexture.new()
	tex.width = 128
	tex.height = 128
	tex.seamless = true
	tex.noise = noise
	var m = SpatialMaterial.new()
	m.albedo_texture = tex
	m.albedo_color = bright.linear_interpolate(dark, 0.35)
	m.albedo_color = bright.linear_interpolate(dark, 0.35)
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.roughness = roughness
	m.metallic = metallic
	m.metallic_specular = 0.35
	return m

extends RefCounted
## PROFILS GRAPHIQUES : Faible / Moyen / Élevé / Ultra, un jeu de valeurs par rendu.
## OG (2D) et NEXT (3D) ont chacun leur profil : la 2D tourne en Ultra sur des machines où la 3D doit
## rester en Moyen. Chaque ligne change quelque chose de visible ET de mesurable (tools/bench_gfx.gd).

const LOW := 0
const MID := 1
const HIGH := 2
const ULTRA := 3

## OG : particules, torche, ombres portées, bloom/étalonnage/brume, lueurs des projectiles.
const OG := [
	{"particle_level": 0, "dynamic_lights": false, "torch_shadows": 0, "shaders_enabled": false, "shot_lights": 0},
	{"particle_level": 1, "dynamic_lights": true, "torch_shadows": 0, "shaders_enabled": false, "shot_lights": 0},
	{"particle_level": 2, "dynamic_lights": true, "torch_shadows": 1, "shaders_enabled": true, "shot_lights": 4},
	{"particle_level": 3, "dynamic_lights": true, "torch_shadows": 2, "shaders_enabled": true, "shot_lights": 10},
]
const PARTICLES := [0.3, 0.6, 1.0, 1.7]

## NEXT : échelle de rendu 3D, anticrénelage, détail des modèles, ombres, halo, occlusion, brume
## volumétrique, lumières d'appoint, densité du décor, distance d'affichage, finesse des matières.
const NEXT := [
	{"scale": 0.7, "msaa": Viewport.MSAA_DISABLED, "lod": 5.0, "sun_shadow": 0, "shadow_dist": 0.0, "shadow_soft": 0, "fire_shadows": 0, "atlas": 0,
		"glow": false, "ssao": false, "ssil": false, "volumetric": false, "fires": 2, "lantern": false, "shot_lights": 0,
		"decor": 20, "small_range": 13.0, "far": 45.0, "critters": 0, "tex": 64, "particles": 0.3},
	{"scale": 0.85, "msaa": Viewport.MSAA_2X, "lod": 2.5, "sun_shadow": 2048, "shadow_dist": 26.0, "shadow_soft": 1, "fire_shadows": 0, "atlas": 0,
		"glow": true, "ssao": false, "ssil": false, "volumetric": false, "fires": 4, "lantern": true, "shot_lights": 3,
		"decor": 36, "small_range": 20.0, "far": 80.0, "critters": 4, "tex": 96, "particles": 0.6},
	{"scale": 1.0, "msaa": Viewport.MSAA_4X, "lod": 1.0, "sun_shadow": 4096, "shadow_dist": 38.0, "shadow_soft": 3, "fire_shadows": 0, "atlas": 2048,
		"glow": true, "ssao": true, "ssil": false, "volumetric": false, "fires": 4, "lantern": true, "shot_lights": 6,
		"decor": 52, "small_range": 28.0, "far": 120.0, "critters": 6, "tex": 160, "particles": 1.0},
	{"scale": 1.25, "msaa": Viewport.MSAA_4X, "lod": 0.8, "sun_shadow": 8192, "shadow_dist": 45.0, "shadow_soft": 4, "fire_shadows": 4, "atlas": 4096,
		"glow": true, "ssao": true, "ssil": true, "volumetric": true, "fires": 4, "lantern": true, "shot_lights": 10,
		"decor": 80, "small_range": 60.0, "far": 160.0, "critters": 9, "tex": 256, "particles": 1.7},
]

static func next(q: int) -> Dictionary:
	return NEXT[clampi(q, 0, 3)]

## Profils conseillés pour CETTE machine : {og, next, why}. Matériel seulement : la mesure en jeu
## (GameData._watch_perf) corrige ensuite si la réalité est moins bonne.
static func recommend(mobile: bool) -> Dictionary:
	var ram := float(OS.get_memory_info().get("physical", 0)) / 1073741824.0
	if mobile:
		# Jamais Élevé ni Ultra d'office sur un téléphone (chauffe, batterie, mémoire partagée).
		var fit := ram >= 5.5 and OS.get_processor_count() >= 8
		return {"og": MID, "next": MID if fit else LOW, "next_ok": ram <= 0.0 or ram >= 3.5}
	return from_gpu(RenderingServer.get_video_adapter_type(), RenderingServer.get_video_adapter_name())

static func from_gpu(type: int, gpu: String) -> Dictionary:
	match type:
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
			var top := is_top_gpu(gpu)
			return {"og": ULTRA if top else HIGH, "next": ULTRA if top else HIGH, "next_ok": true}
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
			return {"og": HIGH, "next": MID, "next_ok": true}
		RenderingDevice.DEVICE_TYPE_CPU:
			return {"og": LOW, "next": LOW, "next_ok": false}      # aucun GPU : rendu logiciel
	return {"og": HIGH, "next": MID, "next_ok": true}

## Cartes pour lesquelles l'Ultra est raisonnable (gammes 70 et plus récentes que 2018).
static func is_top_gpu(gpu: String) -> bool:
	var r := RegEx.new()
	r.compile("(?i)(RTX\\s*[2-9]0[789]0|RX\\s*(6[89]|7[789]|90[67])\\d*\\d|Arc.*B[57]\\d0)")
	return r.search(gpu) != null

## Vrai avec le moteur de rendu complet (occlusion, rebond et brume volumétrique n'existent pas ailleurs).
static func full_renderer() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"

extends RefCounted
## Barang sungguhan di kampung dan di pinggir lapangan: sepeda, skuter, sandal, ember, rantang, sayur, dan lain-lain.
## Modelnya dari NVIDIA SimReady (CC BY 4.0), diringankan tools/aset_simready.py ke assets/barang.
##
## Barang yang sama dalam satu petak digambar sekaligus, dan yang kecil hanya digambar dari dekat.

const DIR := "res://assets/barang/"
const PETAK := 16.0
const NAMA := {
	"skuter": "vehicle_scooter_white_a01", "sepeda_hijau": "vehicle_bicycle_green_a01", "sepeda_ungu": "vehicle_bicycle_pink_a01",
	"sepeda_rongsok": "vehicle_bicycle_damagedBrown_a01", "roda_tiga": "vehicle_tricycle_red_a01", "gerobak_dorong": "construction_wheelbarrow_metal_a01",
	"bangku": "furniture_bench_woodenSmall_a01", "bangku_merah": "furniture_stool_woodenOld_b01", "bangku_coklat": "furniture_stool_woodenOld_b03",
	"bangku_kuning": "furniture_stool_wooden_old_a01", "kursi": "furniture_chair_wooden_old_a01", "meja_kecil": "furniture_sideTable_woodenVintage_a01",
	"meja": "furniture_coffeeTable_a01", "anglo": "appliance_charcoalStove_taiwanese_a01", "kipas": "appliance_fan_vintage_a01",
	"kompor": "appliance_gasStove_table_a01", "genset": "appliance_powerGenerator_taiwanese_a01", "radio": "appliance_radio_old_a01",
	"rice_cooker": "appliance_riceCooker_traditional_b01", "timbangan": "appliance_scale_vintage_a01", "lemari_tv": "appliance_tvCabinet_vintage_a01",
	"sapu": "cleaning_broom_b01", "sapu_kayu": "cleaning_broom_c01", "ember_seng": "cleaning_bucket_iron_a01", "ember_cat": "cleaning_bucket_painted_a01",
	"tong_biru": "cleaning_bucket_utilityBlueAged_a01", "ember_hijau": "cleaning_bucket_utilityMintAged_a01", "ember_putih": "cleaning_bucket_utilityWhiteAged_a01",
	"handuk": "cleaning_towel_hanged_f01", "tong_sampah": "cleaning_trashCan_rainCover_a01", "kerucut": "construction_trafficCone_doubleBand_b01",
	"tas_belanja": "misc_bag_shoppingPlastic_a01", "keranjang": "misc_basket_plastic_a01", "kardus": "box_cardboard_a01", "kardus_buah": "box_cardboard_b01",
	"peti_jeruk": "box_cardboard_open_a01", "peti_jeruk2": "box_cardboard_open_a01", "bambu": "misc_pole_bamboo_a01",
	"selop_biru_ki": "misc_slipper_blueLeft_a01", "selop_biru_ka": "misc_slipper_blueRight_a01", "selop_merah": "misc_slipper_red_a01", "selop_kuning": "misc_slipper_yellow_a01",
	"jepit_hitam": "misc_slipper_leatherBlack_a01", "jepit_coklat": "misc_slipper_leatherBrown_a01", "krat_merah": "storage_crate_plasticRed_a01", "krat_biru": "storage_crate_plasticBlue_a01",
	"pintu_tua": "env_door_woodenOld_b01", "tas": "personal_duffelBag_a01", "bakul": "storage_basket_willow_c02", "besek_bundar": "storage_basket_willow_c03",
	"peti_kayu": "storage_crate_wooden_a01", "peti_papan": "storage_crate_wooden_b01", "rak": "storage_shelf_basic_a01",
	"tampah": "cookware_colander_bamboo_a01", "panci_rantang": "cookware_foodCarrier_metal_a01", "ceret": "cookware_kettle_metal_b01", "kendi": "cookware_pot_clay_a01",
	"panci": "cookware_pot_enamelOld_a01", "rantang": "cookware_steamCooker_taiwanese_a01", "kukusan": "cookware_steamerPot_bambooBig_a01", "wajan": "cookware_wokPan_aged_a01",
	"gitar": "decor_guitar_a01", "pohon_pot": "decor_plant_big_potted_c01", "anggrek": "decor_plant_pottedOrchid_a01", "pot_pachira": "decor_plant_pottedPachiraAquatica_a01",
	"pot_daun": "decor_plant_potted_g01", "guci": "decor_pot_ceramicLarge_a01", "jam": "decor_wallClock_a01",
	"galon": "drum_plastic_blue_a01", "drum": "drum_steel_a01", "jerigen": "tools_jerryCan_c01",
	"pisang": "food_produce_banana_bunch_a01", "jagung": "food_produce_corn_a01", "timun": "food_produce_cucumber_a01", "terong": "food_produce_eggplant_a01",
	"tomat": "food_produce_tomato_a01", "mangga": "food_produce_mango_a01", "wortel": "food_produce_carrot_f01", "ubi": "food_produce_sweetPotato_a01", "pare": "food_produce_bitterMelon_a01",
	"cabai": "grocery_chiliPepper_bowl_a01", "ikan": "grocery_fish_inBowlLarge_a01", "kresek": "grocery_pepper_greenInBag_a01",
	"tong_air": "warehouse_barrel_plastic_a01", "krat_botol": "warehouse_bottleCrate_a01", "peti_sekat": "warehouse_crate_divided_a01",
	"tong_roda": "wasteManagement_trashBin_wheeled_a01", "tong_hijau": "waste_recycling_container_a01", "sampah": "trash_a01",
	"botol": "food_beverage_bottledWater_b01", "apar": "tools_fireExtinguisher_powder_a01", "awas_licin": "sign_warning_a04", "meja_baja": "table_metal_stainless_a03",
}
## Yang harus diputar dulu supaya bagian depannya menghadap +z, atau dibaringkan.
const HADAP := {"radio": -PI * 0.5, "kipas": -PI * 0.5, "jam": -PI * 0.5, "gitar": -PI * 0.5, "kursi": -PI * 0.5, "pintu_tua": -PI * 0.5}
## Yang gambarnya bermerek dibuat polos, dan tabung pemadam dicat merah.
const POLOS := {"botol": Color("cfe6ee")}
const WARNA := {"apar": Color(0.95, 0.10, 0.08)}

static var _mesh := {}

var akar: Node3D
var _isi := {}

static func mesh(n: String) -> Mesh:
	if _mesh.has(n):
		return _mesh[n]
	var f: String = DIR + NAMA.get(n, n) + ".gltf"
	var m: Mesh = null
	if ResourceLoader.exists(f):
		var s: Node = (load(f) as PackedScene).instantiate()
		var mi: Array = [s] if s is MeshInstance3D else s.find_children("*", "MeshInstance3D", true, false)
		m = mi[0].mesh
		s.free()
		for i in m.get_surface_count():
			var b := m.surface_get_material(i) as BaseMaterial3D
			if b == null:
				continue
			if POLOS.has(n):
				b.albedo_texture = null
				b.albedo_color = POLOS[n]
			elif WARNA.has(n):
				b.albedo_color = WARNA[n]
			if Settings.quality == 0:      # HP ringan cukup peta warnanya
				b.normal_enabled = false
				b.normal_texture = null
				b.ao_enabled = false
				b.ao_texture = null
				b.roughness_texture = null
				b.metallic_texture = null
				b.roughness = 0.75
				b.metallic = 0.0
	_mesh[n] = m
	return m

## Dipanggil sesudah keluar dari kampung supaya memorinya kembali.
static func lupakan() -> void:
	_mesh.clear()

static func arah(n: String) -> Basis:
	var h = HADAP.get(n)
	return Basis.IDENTITY if h == null else (Basis(Vector3.UP, h) if h is float else Basis.from_euler(h))

func taruh(n: String, t: Transform3D) -> void:
	var k := [n, floori(t.origin.x / PETAK), floori(t.origin.z / PETAK)]
	if not _isi.has(k):
		_isi[k] = []
	_isi[k].append(t * Transform3D(arah(n), Vector3.ZERO))

## Menaruh di titik setempat bangunan: di depan rumah z ke luar, x ke samping.
func di(tf: Transform3D, n: String, p: Vector3, putar := 0.0, skala := 1.0) -> void:
	taruh(n, tf * Transform3D(Basis(Vector3.UP, putar).scaled(Vector3.ONE * skala), p))

func jadi() -> void:
	for k in _isi:
		var m := mesh(k[0])
		if m == null:
			continue
		var u := m.get_aabb().size
		var besar := maxf(u.x, maxf(u.y, u.z))
		var isi: Array = _isi[k]
		var mi: GeometryInstance3D
		if isi.size() == 1:
			mi = MeshInstance3D.new()
			mi.mesh = m
			mi.transform = isi[0]
		else:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = m
			mm.instance_count = isi.size()
			var tengah := Vector3.ZERO
			for t in isi:
				tengah += t.origin / isi.size()
			for i in isi.size():
				mm.set_instance_transform(i, Transform3D(isi[i].basis, isi[i].origin - tengah))
			mi = MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.position = tengah
		mi.visibility_range_end = clampf(9.0 + besar * 26.0, 13.0, 55.0) * (0.75 if Settings.quality == 0 else 1.0) + (5.0 if isi.size() > 1 else 0.0)
		mi.visibility_range_end_margin = 2.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if besar > 0.45 and Settings.quality > 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		akar.add_child(mi)
	_isi.clear()

# ------------------------------------------------------------------ susunan yang dipakai berulang
func sandal(tf: Transform3D, p: Vector3, benih: int) -> void:
	var w := benih % 5
	var ki: String = ["selop_biru_ki", "jepit_coklat", "selop_merah", "jepit_hitam", "selop_kuning"][w]
	var ka: String = "selop_biru_ka" if w == 0 else ki
	var a := 0.16 * float(benih * 7 % 5 - 2)
	di(tf, ki, p + Vector3(-0.07, 0, 0), a + 0.1)
	var t := tf * Transform3D(Basis(Vector3.UP, a - 0.16), p + Vector3(0.07, 0, 0.03 * (benih % 2)))
	if ka == ki:      # pasangannya dicerminkan
		t.basis = t.basis * Basis.from_scale(Vector3(-1, 1, 1))
	taruh(ka, t)

## Teras rumah: sandal di depan pintu dan satu susunan barang yang berbeda-beda. f = jarak muka rumah dari titik tengahnya.
func teras(tf: Transform3D, w: float, f: float, benih: int) -> void:
	var y := 0.05
	var pintu := -w * 0.12
	for i in 1 + benih % 3:
		sandal(tf, Vector3(pintu + 0.5 + i * 0.29, y, f + 0.40 + 0.06 * (i % 2)), benih + i)
	if benih % 3 == 0:
		di(tf, "ember_hijau" if benih % 2 == 0 else "ember_putih", Vector3(w * 0.40, y, f + 0.78), benih)
	match benih % 11:
		0:
			di(tf, "skuter", Vector3(1.75, y, f + 0.85), 0.12)
		1, 6:
			di(tf, "sepeda_hijau" if benih % 2 == 0 else "sepeda_ungu", Vector3(1.8, y, f + 0.72), 0.06)
		2:
			di(tf, "kursi", Vector3(1.0, y, f + 0.55), 0.25)
			di(tf, "meja_kecil", Vector3(1.62, y, f + 0.55))
			di(tf, "radio", Vector3(1.62, y + 0.45, f + 0.5), -0.2)
			di(tf, "kursi", Vector3(2.25, y, f + 0.55), -0.3)
		3:
			di(tf, "pot_daun", Vector3(1.0, y, f + 0.6), 0.4)
			di(tf, "pot_pachira", Vector3(1.6, y, f + 0.5), 1.2)
			di(tf, "bangku_coklat", Vector3(2.2, y, f + 0.62))
			di(tf, "anggrek", Vector3(2.2, y + 0.44, f + 0.62), 2.0)
		4:
			di(tf, "guci", Vector3(1.0, y, f + 0.5))
			di(tf, "kendi", Vector3(1.6, y, f + 0.5))
			di(tf, "tampah", Vector3(2.3, y, f + 0.72), 0.3)
			di(tf, "ember_seng", Vector3(2.75, y, f + 0.5))
		5:
			di(tf, "roda_tiga", Vector3(1.4, y, f + 0.95), 0.8)
			di(tf, "keranjang", Vector3(2.2, y, f + 0.6), 0.3)
		7:
			di(tf, "bangku", Vector3(1.0, y, f + 0.7), 0.1)
			di(tf, "gitar", Vector3(1.75, y, f + 0.42))
			di(tf, "bangku_kuning", Vector3(2.4, y, f + 0.65))
		8:
			di(tf, "peti_kayu", Vector3(1.1, y, f + 0.5), 0.1)
			di(tf, "peti_papan", Vector3(1.1, y + 0.28, f + 0.5), -0.12)
			di(tf, "tong_air", Vector3(1.9, y, f + 0.5))
			di(tf, "jerigen", Vector3(2.45, y, f + 0.5), 0.5)
		9:
			di(tf, "pohon_pot", Vector3(1.3, y, f + 0.6))
			di(tf, "bangku_merah", Vector3(2.1, y, f + 0.6))
			di(tf, "ceret", Vector3(2.1, y + 0.44, f + 0.6), 0.8)
		10:
			di(tf, "meja_kecil", Vector3(1.5, y, f + 0.6))
			di(tf, "rantang", Vector3(1.4, y + 0.45, f + 0.6))
			di(tf, "bangku_merah", Vector3(0.95, y, f + 0.7))
			di(tf, "bangku_coklat", Vector3(2.1, y, f + 0.7))

## Tiap tempat di denah punya barangnya sendiri; titik setempatnya sama dengan bangunannya di desa.gd.
func tempat(kunci: String, tf: Transform3D) -> void:
	match kunci:
		"warung":      # meja makan di bawah terpal, dapur di sampingnya
			for it in [["cabai", Vector3(2.0, 0.77, 0.75), 0.0], ["panci", Vector3(2.55, 0.77, 0.95), 0.4], ["rantang", Vector3(3.15, 0.77, 0.8), 0.0], ["kendi", Vector3(3.45, 0.77, 1.05), 0.5],
					["bangku_merah", Vector3(1.75, 0.04, 2.3), 0.2], ["bangku_coklat", Vector3(3.3, 0.04, 2.4), 1.0], ["anglo", Vector3(2.0, 0.04, -0.75), 0.0], ["wajan", Vector3(2.0, 0.36, -0.75), 0.5],
					["ceret", Vector3(2.55, 0.04, -0.85), 0.8], ["guci", Vector3(3.55, 0.04, -0.85), 0.0], ["krat_botol", Vector3(-3.55, 0.04, 1.1), 0.1], ["krat_botol", Vector3(-3.55, 0.36, 1.1), -0.08],
					["krat_merah", Vector3(-3.6, 0.04, 1.75), 0.0], ["peti_jeruk", Vector3(-2.7, 0.04, 2.75), 0.15], ["galon", Vector3(-3.6, 0.04, 0.3), 0.0], ["tong_sampah", Vector3(3.9, 0.0, 3.5), 0.0],
					["sapu_kayu", Vector3(3.9, 0.04, -0.4), 0.0]]:
				di(tf, it[0], it[1], it[2])
		"pos":
			for it in [["gitar", Vector3(-1.2, 0.0, 2.15), 0.3], ["bangku", Vector3(0.6, 0.0, 2.5), 0.1], ["bangku_kuning", Vector3(-0.4, 0.0, 2.7), 0.0], ["radio", Vector3(0.6, 0.28, 2.5), 0.2],
					["ceret", Vector3(-0.4, 0.44, 2.7), 0.5], ["kerucut", Vector3(2.5, 0.0, 2.6), 0.0], ["kerucut", Vector3(2.9, 0.0, 2.2), 0.4], ["tong_roda", Vector3(-2.6, 0.0, 1.6), 0.0]]:
				di(tf, it[0], it[1], it[2])
		"bengkel":
			for i in 3:
				di(tf, ["sepeda_ungu", "sepeda_hijau", "sepeda_ungu"][i], Vector3(-2.2 + i * 1.15, 0.05, 3.25), 1.45 + 0.06 * i)
			for it in [["sepeda_rongsok", Vector3(-1.4, 0.07, -1.4), 0.4], ["roda_tiga", Vector3(1.7, 0.05, 3.2), -0.5], ["genset", Vector3(2.6, 0.07, 0.6), 0.2], ["jerigen", Vector3(3.0, 0.07, -0.4), 0.4],
					["jerigen", Vector3(2.7, 0.07, -0.65), 1.2], ["drum", Vector3(-3.0, 0.07, -0.6), 0.0], ["radio", Vector3(2.7, 0.90, -1.75), 0.1], ["ember_putih", Vector3(0.3, 0.07, 1.4), 0.0],
					["bangku", Vector3(0.9, 0.07, 1.2), 0.5], ["kipas", Vector3(1.1, 0.90, -1.75), 0.2], ["krat_biru", Vector3(-2.7, 0.07, 0.4), 0.1]]:
				di(tf, it[0], it[1], it[2])
		"toko":
			for it in [["tas", Vector3(-2.5, 1.01, 1.5), 0.2], ["tas", Vector3(-1.5, 1.01, 1.45), -0.15], ["kardus", Vector3(2.7, 0.07, -1.7), 0.1], ["kardus", Vector3(2.1, 0.07, -1.75), -0.2],
					["kardus_buah", Vector3(2.5, 0.40, -1.7), 0.3], ["botol", Vector3(-0.4, 1.01, 1.6), 0.0], ["botol", Vector3(-0.28, 1.01, 1.55), 1.0], ["botol", Vector3(-0.16, 1.01, 1.62), 2.0],
					["kipas", Vector3(0.2, 1.01, 1.4), 0.4], ["kursi", Vector3(0.9, 0.07, 0.6), 2.6], ["pot_daun", Vector3(3.3, 0.05, 3.3), 0.0], ["jam", Vector3(0.0, 2.25, -2.47), 0.0]]:
				di(tf, it[0], it[1], it[2])
		"dealer":
			for it in [["pot_pachira", Vector3(-6.2, 0.05, 3.7), 0.0], ["pot_pachira", Vector3(6.2, 0.05, 3.7), 1.0], ["kursi", Vector3(4.6, 0.07, -1.9), 0.0], ["kursi", Vector3(4.3, 0.07, 0.3), 2.9],
					["kursi", Vector3(5.3, 0.07, 0.3), 3.3], ["kipas", Vector3(-6.1, 0.05, -2.3), 0.7], ["pohon_pot", Vector3(2.0, 0.05, -2.6), 0.0], ["tong_sampah", Vector3(6.3, 0.05, 1.6), 0.0]]:
				di(tf, it[0], it[1], it[2])
		"pasar":
			_pasar(tf)
		"sekolah":
			for it in [["tong_hijau", Vector3(-11.2, 0.1, 5.6), 0.0], ["tong_roda", Vector3(-10.4, 0.1, 5.6), 0.0], ["pot_daun", Vector3(-3.6, 0.1, 4.0), 0.0], ["pot_pachira", Vector3(4.4, 0.1, 4.0), 0.0],
					["pohon_pot", Vector3(11.0, 0.1, 4.0), 0.0], ["bangku", Vector3(-7.2, 0.1, 3.8), 0.0], ["bangku", Vector3(0.8, 0.1, 3.8), 0.0], ["bangku", Vector3(8.8, 0.1, 3.8), 0.0],
					["sapu", Vector3(3.2, 0.1, 3.6), 0.0], ["ember_hijau", Vector3(2.8, 0.1, 3.7), 0.0], ["guci", Vector3(-11.4, 0.1, 3.9), 0.0], ["jam", Vector3(4.0, 2.7, 3.34), 0.0],
					["sepeda_hijau", Vector3(-11.0, 0.03, 8.4), 1.5], ["sepeda_ungu", Vector3(-10.3, 0.03, 8.4), 1.6], ["sepeda_hijau", Vector3(-9.6, 0.03, 8.4), 1.45]]:
				di(tf, it[0], it[1], it[2])
			for i in 6:
				di(tf, "kerucut", Vector3(-6.0 + i * 1.5, 0.03, 9.0), 0.3 * i)
		"balai":
			for it in [["meja", Vector3(0.0, 0.5, -1.9), 0.0], ["kursi", Vector3(-1.0, 0.5, -2.2), 0.2], ["kursi", Vector3(1.0, 0.5, -2.2), -0.2], ["ceret", Vector3(0.2, 0.92, -1.9), 0.4],
					["pohon_pot", Vector3(-2.6, 0.5, -2.4), 0.0], ["anggrek", Vector3(2.6, 0.5, -2.4), 0.0], ["kipas", Vector3(3.5, 0.1, -1.0), -0.6], ["krat_botol", Vector3(4.9, 0.1, 1.6), 0.0],
					["kukusan", Vector3(-4.6, 0.1, 0.2), 0.0], ["bakul", Vector3(-4.9, 0.1, 0.9), 0.4], ["tong_hijau", Vector3(6.4, 0.0, 3.6), 0.0]]:
				di(tf, it[0], it[1], it[2])
		"musholla":
			for i in 7:
				sandal(tf, Vector3(-1.5 + i * 0.46, 0.14 if i % 2 == 0 else 0.0, 3.9 if i % 2 == 0 else 4.45), i + 2)
			for it in [["guci", Vector3(3.6, 0.14, 2.5), 0.0], ["ember_hijau", Vector3(3.1, 0.14, 2.6), 0.0], ["sapu", Vector3(-3.6, 0.14, 2.3), 0.0], ["pot_daun", Vector3(-3.3, 0.14, 3.6), 0.0], ["pot_pachira", Vector3(3.3, 0.14, 3.6), 0.0]]:
				di(tf, it[0], it[1], it[2])
		"halte":
			for it in [["kardus", Vector3(1.1, 0.0, 0.35), 0.2], ["tas_belanja", Vector3(0.6, 0.0, 0.3), 0.5], ["kresek", Vector3(-0.9, 0.50, -0.35), 0.0], ["tong_sampah", Vector3(2.2, 0.0, -0.3), 0.0]]:
				di(tf, it[0], it[1], it[2])
		"kebun":      # titiknya di dunia, bukan di bangunan
			var o := Transform3D.IDENTITY
			for it in [["gerobak_dorong", Vector3(-46.2, 0.0, -8.6), 0.6], ["ember_seng", Vector3(-45.2, 0.0, -10.7), 0.0], ["ember_cat", Vector3(-41.0, 0.0, -10.9), 0.0], ["sapu_kayu", Vector3(-41.2, 0.0, -6.2), 0.0],
					["bakul", Vector3(-43.0, 0.0, -10.8), 0.3], ["tampah", Vector3(-42.2, 0.0, -10.6), 0.0], ["jerigen", Vector3(-37.8, 0.0, -6.6), 0.0], ["tong_air", Vector3(-37.7, 0.0, -5.9), 0.0],
					["sepeda_rongsok", Vector3(-51.4, 0.0, -11.4), 0.7], ["peti_papan", Vector3(-41.4, 0.0, -5.2), 0.2], ["bambu", Vector3(-50.6, 0.0, -9.6), 1.2], ["bambu", Vector3(-50.6, 0.0, -9.4), 1.26]]:
				di(o, it[0], it[1], it[2])

## Lapak pasar: sayur dan buah di tampah, timbangan, peti, dan keranjang di bawahnya.
func _pasar(tf: Transform3D) -> void:
	var isi := ["tomat", "timun", "pisang", "terong", "mangga", "wortel", "jagung", "pare", "ubi"]
	for i in 8:
		var x := -10.4 + i * 2.97
		var z := 1.9 if i % 2 == 0 else -1.6
		for k in 4:
			var c := Vector3(x - 0.78 + k * 0.52, 0.80 - 0.0, z + 0.05)
			di(tf, "tampah", c, 0.7 * k, 0.5 / 0.45)
			var apa: String = isi[(i * 2 + k) % isi.size()]
			var u := mesh(apa)
			if u == null:
				continue
			var s := u.get_aabb().size
			var kecil := maxf(s.x, s.z) < 0.11
			var n := 7 if kecil else (1 if s.x * s.z > 0.03 else 4)
			for m in n:
				var a := TAU * m / 6.0
				var o := Vector3(cos(a) * 0.1, 0.03, sin(a) * 0.1) if kecil and m < 6 else (Vector3(0, 0.03 + s.y * 0.7, 0) if kecil else Vector3(0, 0.03 + s.y * 0.35 * (m / 2), -0.07 + 0.07 * m if m < 3 else 0.0))
				di(tf, apa, c + o, float(m * 5 + k) * (0.9 if kecil else 0.12))
		match i % 4:
			0:
				di(tf, "timbangan", Vector3(x + 0.95, 0.78, z - 0.35), 0.0)
				di(tf, "peti_jeruk", Vector3(x - 0.5, 0.04, z + 0.95), 0.1)
				di(tf, "peti_jeruk2", Vector3(x + 0.2, 0.04, z + 0.98), -0.1)
			1:
				di(tf, "ikan", Vector3(x + 0.95, 0.78, z - 0.3), 0.6)
				di(tf, "bakul", Vector3(x - 0.7, 0.04, z + 0.9), 0.2)
				di(tf, "besek_bundar", Vector3(x + 0.1, 0.04, z + 0.95), 0.0)
			2:
				di(tf, "cabai", Vector3(x + 0.95, 0.78, z - 0.3), 0.0)
				di(tf, "krat_merah", Vector3(x - 0.4, 0.04, z + 0.95), 0.0)
				di(tf, "krat_biru", Vector3(x + 0.35, 0.04, z + 0.97), 0.05)
			3:
				di(tf, "kresek", Vector3(x + 0.95, 0.78, z - 0.3), 0.0)
				di(tf, "peti_kayu", Vector3(x - 0.5, 0.04, z + 0.95), 0.0)
				di(tf, "ember_hijau", Vector3(x + 0.3, 0.04, z + 0.95), 0.0)
	di(tf, "gerobak_dorong", Vector3(12.6, 0.0, 5.4), 0.8)
	di(tf, "tong_roda", Vector3(-12.6, 0.0, 4.6), 0.0)
	di(tf, "sampah", Vector3(-12.0, 0.0, 4.7), 0.0)
	di(tf, "skuter", Vector3(-7.4, 0.02, 6.2), 0.2)

## Rumahmu di ujung gang; titik setempatnya sama dengan _rumahmu di kampung.gd.
func rumahmu(tf: Transform3D) -> void:
	for it in [["pohon_pot", Vector3(-1.9, 0.06, 3.6), 0.0], ["bangku", Vector3(1.0, 0.06, 3.55), 0.0], ["gitar", Vector3(1.7, 0.06, 3.35), 0.0], ["roda_tiga", Vector3(2.7, 0.0, 5.0), 0.7],
			["ember_putih", Vector3(3.9, 0.06, 3.6), 0.0], ["pot_daun", Vector3(-3.7, 0.06, 3.6), 0.0], ["keranjang", Vector3(3.3, 0.06, 3.55), 0.2]]:
		di(tf, it[0], it[1], it[2])
	for i in 3:
		sandal(tf, Vector3(-0.5 + i * 0.3, 0.06, 3.5 + 0.05 * (i % 2)), i * 2)

## Tong sampah, kerucut, dan barang rongsok di pinggir jalan kampung.
func jalan(titik: Array) -> void:
	for i in titik.size():
		var o := Transform3D(Basis.IDENTITY, titik[i])
		match i % 4:
			0:
				di(o, "tong_hijau", Vector3.ZERO, 0.2)
				di(o, "sampah", Vector3(0.7, 0, 0.05), 0.0)
			1:
				di(o, "tong_sampah", Vector3.ZERO)
			2:
				di(o, "tong_biru", Vector3.ZERO)
				di(o, "sapu_kayu", Vector3(0.4, 0, 0.1), 0.6)
			3:
				di(o, "tong_roda", Vector3.ZERO, -0.1)
				di(o, "kardus", Vector3(0.65, 0, 0.0), 0.3)

## Pinggir lapangan saat laga: minum, tas, dan handuk di dekat bangku cadangan, kerucut latihan, tabung pemadam.
func bangku_cadangan(tf: Transform3D, benih: int) -> void:
	for i in 4:
		di(tf, "botol", Vector3(-0.9 + i * 0.13, 0.0, 0.1 * (i % 2)), i * 1.3)
	di(tf, "tas", Vector3(0.1, 0.0, 0.0), 0.2 + 0.2 * (benih % 2))
	di(tf, "tas", Vector3(1.0, 0.0, 0.12), -0.3)
	di(tf, "krat_botol", Vector3(-1.5, 0.0, 0.0), 0.1)

## GOR dan arena: perlengkapan kedua tim di kaki papan iklan, di luar garis. Hanya gambar, bola tidak memantul di sini.
func pinggir_gedung(hx: float, hz: float) -> void:
	for s in [-1.0, 1.0]:
		bangku_cadangan(Transform3D(Basis.IDENTITY, Vector3(s * 7.0, 0, -hz - 1.75)), int(s) + 1)
		di(Transform3D.IDENTITY, "handuk", Vector3(s * 7.0 + 1.5, 0.98, -hz - 2.2), 0.0)
		di(Transform3D.IDENTITY, "apar", Vector3(s * (hx + 2.7), 0, -hz - 0.9), 0.0)
		di(Transform3D.IDENTITY, "awas_licin", Vector3(s * (hx + 2.5), 0, -hz + 0.6), s * -1.1)
		for i in 3:
			di(Transform3D.IDENTITY, "kerucut", Vector3(s * (11.5 + 0.42 * i), 0, -hz - 1.75), i * 0.7)

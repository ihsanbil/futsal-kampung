extends Node
## Tinggi lantai kampung inti (gang, trotoar, teras, tanah kebun) dibaca dari bentuk yang benar-benar digambar, tiap 25 cm, lalu disimpan sebagai
## assets/kampung/tinggi.res. medan.gd memakainya supaya telapak, bola, dan roda berdiri di atas lantai, bukan tenggelam di dalamnya.
## Jalankan lagi sesudah mengubah lantai di desa.gd atau kampung.gd: godot --headless --path . res://tools/bake_tanah.tscn
const Jelajah = preload("res://scripts/jelajah.gd")
const Medan = preload("res://scripts/medan.gd")
const PALING := 0.13      # yang lebih tinggi dari ini tembok, bangku, atau undakan

func _ready() -> void:
	Data.jelajah = {"nama": 27, "bab": 1}
	Settings.grafis = 1
	Jelajah.Rumah.atur_daerah("")
	var j = Jelajah.new()
	add_child(j)
	for i in 30:
		await get_tree().process_frame
	var h := hitung(j.get_node("Kampung"))
	var r := Resource.new()
	r.set_meta("tinggi", h.compress(FileAccess.COMPRESSION_ZSTD))
	print("simpan: ", error_string(ResourceSaver.save(r, Medan.BERKAS, ResourceSaver.FLAG_COMPRESS)))
	var isi := {}
	for v in h:
		isi[v] = isi.get(v, 0) + 1
	print("UJI milimeter -> petak ", isi)
	get_tree().quit()

## Satu bita tiap petak: tinggi dalam milimeter.
static func hitung(akar: Node) -> PackedByteArray:
	var n: Vector2i = Medan.PETAK
	var o := PackedByteArray()
	o.resize(n.x * n.y)
	for m: MeshInstance3D in akar.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		for s in m.mesh.get_surface_count():
			var a: Array = m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var tf := m.global_transform
			var banyak := ix.size() if ix.size() > 0 else v.size()
			for t in range(0, banyak, 3):
				var p := tf * (v[ix[t]] if ix.size() > 0 else v[t])
				if p.y < 0.004 or p.y > PALING:
					continue
				var q := tf * (v[ix[t + 1]] if ix.size() > 0 else v[t + 1])
				var r := tf * (v[ix[t + 2]] if ix.size() > 0 else v[t + 2])
				if absf(q.y - p.y) > 0.004 or absf(r.y - p.y) > 0.004:
					continue
				var bawah := Vector2(minf(p.x, minf(q.x, r.x)), minf(p.z, minf(q.z, r.z)))
				var atas := Vector2(maxf(p.x, maxf(q.x, r.x)), maxf(p.z, maxf(q.z, r.z)))
				if atas.x - bawah.x < 0.24 or atas.y - bawah.y < 0.24:      # kanstin, garis cat, serpihan
					continue
				var i0 := ((bawah - Medan.POJOK) / Medan.SEL).floor()
				var i1 := ((atas - Medan.POJOK) / Medan.SEL).ceil()
				for y in range(maxi(0, int(i0.y)), mini(n.y, int(i1.y) + 1)):
					for x in range(maxi(0, int(i0.x)), mini(n.x, int(i1.x) + 1)):
						var c := Medan.POJOK + (Vector2(x, y) + Vector2(0.5, 0.5)) * Medan.SEL
						if Geometry2D.point_is_inside_triangle(c, Vector2(p.x, p.z), Vector2(q.x, q.z), Vector2(r.x, r.z)):
							o[y * n.x + x] = maxi(o[y * n.x + x], roundi(p.y * 1000.0))
	return o

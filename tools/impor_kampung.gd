@tool
extends "res://tools/impor_barang.gd"
## Dijalankan Godot tiap kali model di assets/kampung diimpor: versi jauhnya seperti barang lain, bahannya dikosongkan karena
## semuanya memakai bahan bersama dari scripts/kampung3d.gd menurut nama permukaannya (warga, pohon, daun, kaca).

func _post_import(scene: Node) -> Object:
	super(scene)
	for mi: MeshInstance3D in ([scene] if scene is MeshInstance3D else []) + scene.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var b: Material = mi.mesh.surface_get_material(i)
			if b != null:
				mi.mesh.surface_set_name(i, b.resource_name)
			mi.mesh.surface_set_material(i, null)
	return scene

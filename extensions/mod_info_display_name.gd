extends "res://ui/menus/pages/mods/mod_info_container.gd"

# Panel de información del menú de mods: muestra "Be My Saviour" en lugar del "name" del
# manifest, que es parte del id y no admite espacios (ver scripts/mod_display_name.gd).

const BoModDisplayName = preload("res://mods-unpacked/six666-BrotatoOnline/scripts/mod_display_name.gd")


func set_data(mod: ModData) -> void:
	.set_data(mod)
	if mod != null and mod.manifest != null:
		_mod_name.text = BoModDisplayName.for_mod(mod.manifest.get_mod_id(), _mod_name.text)

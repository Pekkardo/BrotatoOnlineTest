extends "res://ui/menus/pages/mods/mod_container.gd"

# Lista del menú de mods: muestra "Be My Saviour" en lugar del "name" del manifest, que
# es parte del id y no admite espacios (ver scripts/mod_display_name.gd).

const BoModDisplayName = preload("res://mods-unpacked/six666-BrotatoOnline/scripts/mod_display_name.gd")


func set_data(p_mod: ModData) -> void:
	.set_data(p_mod)
	if p_mod != null and p_mod.manifest != null:
		_mod_name.text = BoModDisplayName.for_mod(p_mod.manifest.get_mod_id(), _mod_name.text)

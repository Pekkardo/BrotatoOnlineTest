extends Reference

# Nombre que muestra el menú de mods del juego. El juego usa el "name" del manifest, que
# es parte del id del mod (DonarMod-BrotatoOnline al empaquetar) y el ModLoader no le
# admite espacios; para este mod se muestra su nombre real.

const OWN_MOD_ID = "six666-BrotatoOnline"
const DISPLAY_NAME = "Be My Saviour"


static func for_mod(mod_id: String, manifest_name: String) -> String:
	return DISPLAY_NAME if mod_id == OWN_MOD_ID else manifest_name

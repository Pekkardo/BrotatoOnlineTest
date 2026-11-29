extends Reference

# Evita que esta versión y el Brotato Online oficial corran a la vez: los dos extienden
# los mismos scripts del juego y la partida online se rompe.

# Armado en dos partes para que el empaquetado (que reemplaza el id original por el
# propio) no lo toque.
const OFFICIAL_MOD_ID = "six666" + "-BrotatoOnline"


static func should_disable(own_mod_id: String, active_mod_ids: Array) -> bool:
	return own_mod_id != OFFICIAL_MOD_ID and active_mod_ids.has(OFFICIAL_MOD_ID)

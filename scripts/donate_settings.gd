extends Reference

# Ajustes de Donar: en qué pantallas puede donar este jugador (tienda, cajas, mejoras
# de nivel). Son de cada jugador y solo apagan sus propias donaciones; el host no los
# revisa al aplicar la de otro. Puro, sin clases del juego (tests/test_donate_settings.gd).
#
# La sección del menú "Ajustes de mods" de We Share Everything sale de section(); el
# contrato está en scripts/mod_settings_rules.gd de ese mod. Los textos llegan ya
# traducidos.

const CONTEXT_SHOP = "shop"
const CONTEXT_CRATE = "crate"
const CONTEXT_UPGRADE = "upgrade"
const CONTEXTS = [CONTEXT_SHOP, CONTEXT_CRATE, CONTEXT_UPGRADE]

const SECTION_ID = "be_my_saviour"
# Después de la banca de We Share Everything (10).
const SECTION_ORDER = 20


static func defaults() -> Dictionary:
	var result = {}
	for context in CONTEXTS:
		result[context] = true
	return result


static func parse(raw) -> Dictionary:
	var result = defaults()
	if typeof(raw) != TYPE_DICTIONARY:
		return result
	for context in CONTEXTS:
		if raw.has(context):
			result[context] = bool(raw[context])
	return result


# Un contexto que no está en la lista no bloquea nada.
static func is_enabled(settings: Dictionary, context: String) -> bool:
	if not CONTEXTS.has(context):
		return true
	return bool(settings.get(context, true))


static func set_value(settings: Dictionary, context: String, value) -> Dictionary:
	var result = parse(settings)
	if CONTEXTS.has(context):
		result[context] = bool(value)
	return result


# texts: {"title", "description", "shop", "crate", "upgrade", "note"}
static func section(settings: Dictionary, texts: Dictionary) -> Dictionary:
	var current = parse(settings)
	var options = []
	for context in CONTEXTS:
		options.append({"key": context, "type": "bool", "label": str(texts.get(context, context)), "value": current[context]})
	return {
		"id": SECTION_ID,
		"title": str(texts.get("title", "Be My Saviour")),
		"order": SECTION_ORDER,
		"description": str(texts.get("description", "")),
		"options": options,
		"notes": [str(texts.get("note", ""))]
	}

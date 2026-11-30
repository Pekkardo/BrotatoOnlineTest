extends Reference

# Tests de scripts/shop_donate_rules.gd. Los corre tests/run_tests.gd.

var Rules = null
var failures = []


func setup(rules_script) -> void:
	Rules = rules_script


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _eq(actual, expected, message: String) -> void:
	_check(actual == expected, "%s: esperado %s, obtenido %s" % [message, str(expected), str(actual)])


func _receiver(overrides: Dictionary = {}) -> Dictionary:
	var base = {
		"min_tier": 0,
		"max_tier": 3,
		"no_melee": false,
		"no_ranged": false,
		"no_duplicates": false,
		"lock_current": false,
		"slot_available": true,
		"has_combine_candidate": false,
		"has_weapon_family": false
	}
	for key in overrides.keys():
		base[key] = overrides[key]
	return base


func _weapon(overrides: Dictionary = {}) -> Dictionary:
	var base = {"tier": 1, "is_melee": true, "is_ranged": false, "upgrades_into_tier": 2}
	for key in overrides.keys():
		base[key] = overrides[key]
	return base


func test_receptor_valido() -> void:
	_check(Rules.is_valid_receiver(0, 1, 2), "P1 dona a P2 en partida de 2")
	_check(not Rules.is_valid_receiver(0, 0, 2), "no se puede donar a uno mismo")
	_check(not Rules.is_valid_receiver(0, 2, 2), "receptor fuera de rango")
	_check(not Rules.is_valid_receiver(0, -1, 2), "receptor negativo")
	_check(not Rules.is_valid_receiver(0, 1, 1), "partida de un solo jugador")
	_check(not Rules.is_valid_receiver(3, 1, 2), "donante fuera de rango")


func test_siguiente_receptor_saltea_al_donante() -> void:
	_eq(Rules.next_receiver(0, -1, 2), 1, "primer destino con 2 jugadores")
	_eq(Rules.next_receiver(0, 1, 2), 1, "con 2 jugadores siempre es el otro")
	_eq(Rules.next_receiver(1, -1, 4), 0, "primer destino de P2")
	_eq(Rules.next_receiver(1, 0, 4), 2, "saltea al donante")
	_eq(Rules.next_receiver(1, 3, 4), 0, "vuelve al principio")
	_eq(Rules.next_receiver(2, 7, 4), 0, "actual inválido arranca de cero")
	_eq(Rules.next_receiver(0, -1, 1), -1, "sin destino posible")


func test_resolver_receptor_respeta_eleccion_valida() -> void:
	_eq(Rules.resolve_receiver(0, 2, 3), 2, "mantiene el elegido")
	_eq(Rules.resolve_receiver(0, 0, 3), 1, "elegido inválido cae al primero")
	_eq(Rules.resolve_receiver(0, 3, 3), 1, "elegido que ya no está en la partida")


func test_oferta() -> void:
	_eq(Rules.offer_block_reason({"active": true, "price": 30, "is_meca": false}, 30), Rules.ALLOWED, "alcanza justo")
	_eq(Rules.offer_block_reason({"active": true, "price": 31, "is_meca": false}, 30), Rules.REASON_NOT_ENOUGH_CURRENCY, "falta oro")
	_eq(Rules.offer_block_reason({"active": false, "price": 1, "is_meca": false}, 99), Rules.REASON_INACTIVE_ITEM, "ítem ya comprado")
	_eq(Rules.offer_block_reason({"active": true, "price": 1, "is_meca": true}, 99), Rules.REASON_UNSUPPORTED_ITEM, "armas meca fuera de v1")
	_eq(Rules.offer_block_reason({}, 99), Rules.REASON_INACTIVE_ITEM, "oferta vacía")


func test_limite_de_items() -> void:
	_eq(Rules.item_block_reason(1), Rules.ALLOWED, "queda lugar")
	_eq(Rules.item_block_reason(0), Rules.REASON_ITEM_LIMIT, "llegó al máximo")


func test_arma_con_lugar() -> void:
	_eq(Rules.weapon_block_reason(_weapon(), _receiver()), Rules.ALLOWED, "arma normal con lugar")


func test_arma_sin_lugar() -> void:
	_eq(Rules.weapon_block_reason(_weapon(), _receiver({"slot_available": false})), Rules.REASON_NO_WEAPON_SLOT, "sin lugar ni combinación")


func test_arma_sin_lugar_pero_combinable() -> void:
	var receiver = _receiver({"slot_available": false, "has_combine_candidate": true})
	_eq(Rules.weapon_block_reason(_weapon(), receiver), Rules.ALLOWED, "combina con la que ya tiene")
	_eq(Rules.weapon_block_reason(_weapon({"upgrades_into_tier": -1}), receiver), Rules.REASON_NO_WEAPON_SLOT, "tier máximo no combina")
	_eq(Rules.weapon_block_reason(_weapon({"upgrades_into_tier": 3}), _receiver({"slot_available": false, "has_combine_candidate": true, "max_tier": 2})), Rules.REASON_NO_WEAPON_SLOT, "la mejora supera el tier máximo")


func test_arma_restricciones_de_personaje() -> void:
	_eq(Rules.weapon_block_reason(_weapon({"tier": 3}), _receiver({"max_tier": 2})), Rules.REASON_WEAPON_TIER, "tier mayor al permitido")
	_eq(Rules.weapon_block_reason(_weapon({"tier": 0}), _receiver({"min_tier": 1})), Rules.REASON_WEAPON_TIER, "tier menor al permitido")
	_eq(Rules.weapon_block_reason(_weapon(), _receiver({"no_melee": true})), Rules.REASON_NO_MELEE, "personaje sin melee")
	_eq(Rules.weapon_block_reason(_weapon({"is_melee": false, "is_ranged": true}), _receiver({"no_ranged": true})), Rules.REASON_NO_RANGED, "personaje sin rango")
	_eq(Rules.weapon_block_reason(_weapon(), _receiver({"no_duplicates": true, "has_weapon_family": true})), Rules.REASON_NO_DUPLICATES, "sin duplicados")


func test_armas_bloqueadas() -> void:
	_eq(Rules.weapon_block_reason(_weapon(), _receiver({"lock_current": true, "slot_available": false, "has_combine_candidate": true})), Rules.REASON_WEAPONS_LOCKED, "armas bloqueadas y sin lugar")
	_eq(Rules.weapon_block_reason(_weapon(), _receiver({"lock_current": true})), Rules.ALLOWED, "armas bloqueadas pero con lugar libre")


func test_combinar_gana_a_sin_duplicados() -> void:
	# En el juego, si el arma combina y no hay lugar, se permite aunque el personaje no acepte duplicados.
	var receiver = _receiver({"slot_available": false, "has_combine_candidate": true, "no_duplicates": true, "has_weapon_family": true})
	_eq(Rules.weapon_block_reason(_weapon(), receiver), Rules.ALLOWED, "combinación permitida")


func test_caja() -> void:
	_eq(Rules.crate_block_reason({"showing_item": true, "needs_effect_choice": false}), Rules.ALLOWED, "caja con ítem")
	_eq(Rules.crate_block_reason({"showing_item": false, "needs_effect_choice": false}), Rules.REASON_INACTIVE_ITEM, "sin ítem a la vista")
	_eq(Rules.crate_block_reason({"showing_item": true, "needs_effect_choice": true}), Rules.REASON_UNSUPPORTED_ITEM, "meca con elección de efecto")
	_eq(Rules.crate_block_reason({}), Rules.REASON_INACTIVE_ITEM, "datos vacíos")


func test_texto_con_tecla() -> void:
	_eq(Rules.split_key_text("Mantené {key} para donar a Ana"), ["Mantené", "para donar a Ana"], "tecla en el medio")
	_eq(Rules.split_key_text("{key} to donate"), ["", "to donate"], "tecla al principio")
	_eq(Rules.split_key_text("No podés donar"), ["No podés donar", ""], "sin tecla")


func test_aviso_largo() -> void:
	_eq(Rules.is_long_hint("Mantené", "para donar a Ana"), false, "corto")
	_eq(Rules.is_long_hint("Mantené", "para donar a Maximiliano Gonzá"), true, "30 letras o más")


func test_barra_de_mantener() -> void:
	_eq(Rules.hold_progress(0, 700), 0.0, "recién apretada")
	_eq(Rules.hold_progress(350, 700), 0.5, "a la mitad")
	_eq(Rules.hold_progress(900, 700), 1.0, "pasado el tiempo")
	_eq(Rules.hold_progress(-10, 700), 0.0, "reloj hacia atrás")
	_eq(Rules.hold_progress(10, 0), 1.0, "sin tiempo de espera")


func test_estado_del_receptor() -> void:
	_eq(Rules.receiver_sync_mode({"type": "item", "my_id": "item_x"}), Rules.RECEIVER_SYNC_REPLAY, "ítem: se repite la compra")
	_eq(Rules.receiver_sync_mode({"type": "weapon", "my_id": "weapon_x_1"}), Rules.RECEIVER_SYNC_REPLAY, "arma: se repite la compra")
	_eq(Rules.receiver_sync_mode({}), Rules.RECEIVER_SYNC_FULL, "sin ítem: inventario completo")
	_eq(Rules.receiver_sync_mode({"type": "item", "my_id": ""}), Rules.RECEIVER_SYNC_FULL, "ítem sin id: inventario completo")
	_eq(Rules.receiver_sync_mode({"type": "upgrade", "my_id": "upgrade_x"}), Rules.RECEIVER_SYNC_FULL, "mejora: no sale de la tienda")
	_eq(Rules.receiver_sync_mode({"my_id": "item_x"}), Rules.RECEIVER_SYNC_FULL, "sin tipo: inventario completo")


func _upgrade_page(overrides: Dictionary = {}) -> Dictionary:
	var base = {"showing_upgrades": true, "button_pressed": false, "focused_index": 1}
	for key in overrides.keys():
		base[key] = overrides[key]
	return base


func test_mejora_de_nivel() -> void:
	_eq(Rules.upgrade_block_reason(_upgrade_page()), Rules.ALLOWED, "mejora enfocada")
	_eq(Rules.upgrade_block_reason(_upgrade_page({"focused_index": 0})), Rules.ALLOWED, "primera mejora")
	_eq(Rules.upgrade_block_reason(_upgrade_page({"showing_upgrades": false})), Rules.REASON_INACTIVE_ITEM, "el panel muestra una caja")
	_eq(Rules.upgrade_block_reason(_upgrade_page({"button_pressed": true})), Rules.REASON_INACTIVE_ITEM, "ya eligió y espera")
	_eq(Rules.upgrade_block_reason(_upgrade_page({"focused_index": -1})), Rules.REASON_INACTIVE_ITEM, "foco en Rerollear")
	_eq(Rules.upgrade_block_reason({}), Rules.REASON_INACTIVE_ITEM, "sin datos")


func test_indice_de_mejora_enfocada() -> void:
	_eq(Rules.upgrade_index_from_target("upgrade_0"), 0, "primera")
	_eq(Rules.upgrade_index_from_target("upgrade_3"), 3, "cuarta")
	_eq(Rules.upgrade_index_from_target("reroll"), -1, "botón de rerollear")
	_eq(Rules.upgrade_index_from_target(""), -1, "sin foco")
	_eq(Rules.upgrade_index_from_target("upgrade_"), -1, "sin número")
	_eq(Rules.upgrade_index_from_target("upgrade_x"), -1, "número inválido")

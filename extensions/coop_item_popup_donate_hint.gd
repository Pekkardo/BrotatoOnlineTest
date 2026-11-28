extends "res://ui/menus/shop/coop_item_popup.gd"

# Muestra en el popup del ítem de la tienda coop el atajo de "Donar", a quién se le da
# o por qué no se puede. La lógica está en scripts/shop_donate_actions.gd.

const BO_DONATE_NODE_PATH = "/root/ModLoader/six666-BrotatoOnline/BrotatoOnlineShopDonate"


func show_shop_hints(p_shop_item: ShopItem) -> void:
	.show_shop_hints(p_shop_item)
	var donate = get_node_or_null(BO_DONATE_NODE_PATH)
	if donate != null:
		donate.refresh_hint(self, p_shop_item)


func hide_hints() -> void:
	.hide_hints()
	var donate = get_node_or_null(BO_DONATE_NODE_PATH)
	if donate != null:
		donate.hide_hint(self)

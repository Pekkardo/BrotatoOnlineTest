# Desarrollo de Be My Saviour

Notas para retomar el trabajo sobre esta versión del mod online: qué agrega, cómo está
armada, cómo se prueba y qué límites conocemos. Para publicar o actualizar el ítem del
Workshop, ver [PUBLICAR.md](PUBLICAR.md).

## Estado

- Fork de Brotato Online (upstream `xx666zz/BrotatoOnline`) con la opción **Donar**:
  pasarle a otro jugador un ítem de la tienda, de la caja de fin de oleada o una mejora
  de subida de nivel.
- Publicado en el Steam Workshop como ítem `3847588431`, visibilidad "Solo amigos".
  Última versión subida: `1.2.1`.
- Rama de trabajo `donar-tienda`, creada desde `upstream/main`.
- Protocolo de red propio `6.3.0-donar.4` (`scripts/protocol.gd`): solo se juntan
  jugadores con la misma versión del fork. Hay que subirlo cada vez que cambian los
  mensajes de red.
- Juego probado: Brotato 1.2.0.4 con ModLoader 6.3.0.

## Id y nombre

El repo conserva el id original `six666-BrotatoOnline` para que traer cambios del
original siga siendo simple. `tools/build_workshop_zip.py` lo reemplaza por
`DonarMod-BrotatoOnline` en todos los archivos de texto al armar el zip, así que los
`res://mods-unpacked/six666-BrotatoOnline/...` del código son correctos.

El id no cambia aunque cambie el nombre: el ModLoader no admite espacios y otro id sería
otro mod para el juego. El menú Mods muestra "Be My Saviour" con
`scripts/mod_display_name.gd` y las extensiones `extensions/mod_list_display_name.gd` y
`extensions/mod_info_display_name.gd`.

`scripts/fork_guard.gd` evita arrancar si el Brotato Online oficial también está activo.

## Cómo funciona Donar

Controles: mantener **G** (teclado) o **Select/Back** (mando) 700 ms sobre un ítem de
la tienda propia, con una caja abierta o sobre una mejora de nivel. Con 3 o 4 jugadores, un toque corto cambia el
destinatario. Las teclas son acciones del InputMap, una por dispositivo
(`bo_donate_<dispositivo>`), que arma `scripts/donate_input.gd`.

### Tienda — `scripts/shop_donate_actions.gd`

- El donante arma la acción `shop_donate` con `receiver_index` y la manda por el
  circuito de acciones de tienda de `menu_sync_manager.gd`.
- El host valida con las reglas puras, cobra al donante, le da el ítem al receptor con la
  lógica del juego y responde con dos estados: el delta del donante (`shop_donate`) y el
  del receptor (`shop_donate_receive`). Si la validación falla, manda un estado completo
  del donante para corregirlo.
- El estado del receptor lleva solo el ítem donado (`donated_item`), no su inventario.
  Cada cliente repite la compra con `BaseShop.buy_item` / `buy_weapon`, igual que el mod
  hace con las compras normales desde que dejó de mandar deltas de inventario (ítems como
  el Espejo los desincronizaban). Como el host marca al receptor como modificado, la
  sincronización periódica de la tienda corrige cualquier diferencia. El inventario
  completo solo va si el ítem no se puede repetir (`Rules.receiver_sync_mode`).
- Los personajes que pagan con vida máxima siguen mandando el inventario completo del
  donante, porque el cobro les cambia los stats.
- Sin sesión online se aplica directo (coop local).

### Cajas — `scripts/crate_donate_actions.gd`

- Acción `item_box_donate` por `run_page_action_sync`. El receptor lo recibe como si lo
  hubiera tomado de su caja; el donante pasa a la siguiente y no cobra el reciclaje.
- En un cliente se bloquea el panel hasta que responde el host, igual que Tomar y
  Reciclar.
- Los clientes reciben el avance del donante por el estado de progresión. Del receptor
  llega solo el ítem, por `item_box_item_added`: el mismo mensaje de cuando alguien toma
  un ítem de su propia caja, con la marca `bo_donated`. Cada cliente repite la toma y, por
  la marca, refresca el panel del receptor (`after_item_added`). El inventario completo
  (`item_box_inventory_state`) solo va si el ítem no se puede repetir.

### Mejoras de nivel — `scripts/upgrade_donate_actions.gd`

- Acción `upgrade_donate` por `run_page_action_sync`, con el índice y el hash de la
  mejora enfocada (`upgrade_index`, `upgrade_id_hash`), como `upgrade_select`.
- El host le suma la mejora al receptor con `RunData.add_upgrade` (lo mismo que
  `Main.on_upgrade_selected`) y avanza al donante por el mismo recorrido que Elegir pero
  sin emitir `upgrade_selected`, que es la señal que le daría la mejora a él.
- Igual que con las mejoras normales, no hay réplica en los clientes: ven el avance del
  donante por el estado de progresión y los stats de los dos jugadores les llegan con la
  sincronización de la tienda (el host los marca como modificados). En la oleada manda
  el host.
- El panel de progresión es el mismo para mejoras y cajas: `shop_donate_actions.gd`
  manda la tecla al módulo de lo que se ve y refresca los dos avisos (cada uno se oculta
  solo). El aviso de mejoras va debajo de Rerollear, dentro de `UpgradesContainer`.

### Ajustes — `scripts/donate_settings.gd`

- Cada jugador elige dónde puede donar: tienda, cajas y mejoras de nivel (todo prendido
  por defecto). Se guarda en `user://be_my_saviour.cfg` y solo apaga las donaciones
  propias: el host no lo revisa al aplicar la de otro jugador.
- Se cambia desde el menú "Ajustes de mods" de We Share Everything: el nodo
  `BrotatoOnlineShopDonate` está en el grupo `mod_settings_provider` y cumple el contrato
  de `mod_settings_rules.gd` de ese mod (`get_settings_section`, `set_setting`). Sin WSE
  no hay menú y vale lo guardado.
- Con una pantalla apagada no se lee la tecla ni se muestra el aviso ahí.

### Reglas puras — `scripts/shop_donate_rules.gd`

Motivos de bloqueo (tienda, cajas y mejoras), índice de la mejora enfocada, destinatario siguiente, texto del aviso con el
marcador `{key}`, cuándo un aviso es largo y el avance de la barra de mantener. Es el
único lugar con lógica sin dependencias del juego y está cubierto por tests.

### Aviso — `scripts/donate_hint.gd`

- Usa la misma escena de aviso que el juego (`res://ui/menus/shop/coop_shop_hint.tscn`):
  fuente, ícono de la tecla y barra que se llena mientras se mantiene. Con 30 caracteres
  o más pasa a la fuente chica con 350 px de ancho, como los avisos del juego.
- Tiene tres filas: mantener para donar, motivo del bloqueo (en rojo) y, con más de dos
  jugadores, tocar para cambiar de destinatario.
- El juego no trae íconos para G ni Select. `scripts/key_icon_blank.gd` toma el ícono de
  la tecla de desmantelar (`ui_coop_ban`) del mismo tipo de control y borra el símbolo: la
  cara de la tecla es la región uniforme más grande del centro. Encima,
  `scripts/donate_key_glyph.gd` dibuja G, Vista (Xbox), Crear (PlayStation) o − (Switch).
- En la tienda va en el popup del ítem (`extensions/coop_item_popup_donate_hint.gd`); en
  las cajas, debajo de los botones.

## Pruebas

Tests GDScript, sin cargar el juego:

```powershell
python -I tests/run_tests.py
```

`tests/run_tests.ps1` hace lo mismo si la política de ejecución deja correrlo. Usa
`$env:GODOT3` si está definido; si no, el `Brotato.exe` de Steam con un `.pck` vacío.
Los tests solo cargan scripts puros: no pueden usar autoloads del juego ni `preload` de
`res://mods-unpacked`. Cada suite nueva se agrega a `SUITES` en `tests/run_tests.gd`.

Tests del empaquetado:

```powershell
python -I -m unittest discover -s tools -p "test_*.py"
```

### Prueba de carga en el juego

En Steam el ModLoader solo carga ítems suscritos, así que para probar un zip local se
reemplaza un rato el del ítem:

1. Cerrar Brotato.
2. Copiar aparte el zip publicado:
   `C:\Program Files (x86)\Steam\steamapps\workshop\content\1942280\3847588431\DonarMod-BrotatoOnline.zip`
   y anotar su sha256.
3. Copiar encima el de `dist/`.
4. Desde la carpeta del juego, en Git Bash:

   ```bash
   SteamAppId=1942280 SteamGameId=1942280 ./Brotato.exe > carga.log 2>&1
   ```

5. Cuando el log deja de crecer, cerrar el juego (`taskkill //IM Brotato.exe`) y
   **esperar a que el proceso termine** antes de leer el log: los errores de salida se
   escriben al final.
6. Comparar `grep -E "^(ERROR|WARNING)" carga.log | sort -u` con la línea base de abajo.
   No tiene que aparecer ninguna línea nueva.
7. Restaurar el zip publicado y verificar el sha256.

Línea base con el mod cargado (son del juego, aparecen también con el mod oficial):

```text
ERROR: Cannot load source code from file 'res://tests/partial_doubles/pd_player.gd'.
ERROR: Condition "_first != nullptr" is true.
ERROR: Condition "err" is true. Returned: err
ERROR: Failed loading resource: res://tests/partial_doubles/pd_player.gd. Make sure resources have been imported by opening the project in the editor at least once.
ERROR: Resources still in use at exit (run with --verbose for details).
ERROR: Signal "idle_frame" from "[SceneTree:N]" is already connected to given method "run_callbacks" in "[Steam:N]".
ERROR: There are still MemoryPool allocs in use at exit!
WARNING: ObjectDB instances leaked at exit (run with --verbose for details).
```

El log del juego incluye el Steam ID de la cuenta: no pegarlo en issues ni PRs.

## Trampas conocidas

- `Brotato.exe -s script.gd` con el pack real del juego rompe los autoloads del ModLoader
  (referencias cíclicas al parsear). Para ver UI del juego con el mod, montar el zip con
  `ProjectSettings.load_resource_pack` desde un script que no nombre autoloads.
- El juego reconstruye el InputMap (`InputMap.load_from_globals()`) al abrir Opciones o
  cambiar "movimiento con mando", y eso borra las acciones que agrega el mod. Por eso
  `donate_input.gd` las revisa en cada cuadro. Si se crean una sola vez, Donar deja de
  responder y el log se llena de `The InputMap action "bo_donate_6" doesn't exist`.
- El código decompilado del juego no se commitea ni se publica.

## Límites conocidos

- Los ítems que mutan al equiparse tiran al azar en cada máquina: si el receptor queda
  distinto en un cliente, se corrige al entrar a la tienda (en la tienda, en la
  sincronización periódica). Pasa lo mismo con las compras y tomas del mod original.
- El repo no tiene CI: los tests se corren a mano antes de cada commit.
- `main` del fork está atrás de upstream; el PR de `donar-tienda` conviene abrirlo
  después de sincronizarlo para que no arrastre commits del original.

# Publicar Be My Saviour en el Steam Workshop

Be My Saviour (antes DonarMod) es esta versión del mod online con la opción de donar
ítems. Se publica como un ítem propio del Workshop con el id interno
`DonarMod-BrotatoOnline`. El código del repo conserva el id original
(`six666-BrotatoOnline`) para que traer cambios del mod original siga siendo simple; el
renombre se hace solo al armar el zip.

El id interno no cambia con el nombre: el ModLoader no admite espacios en el id y, si
cambiara, el juego lo tomaría como otro mod. El menú Mods del juego muestra igual
"Be My Saviour" (`scripts/mod_display_name.gd`).

## Requisitos

- La cuenta de Steam que publica tiene que haber gastado al menos USD 5 (requisito de
  Steam para subir contenido al Workshop).
- Python 3 para armar el zip.

## 1. Armar el zip

```powershell
python tools/build_workshop_zip.py --version 1.0.0
```

Genera `dist/DonarMod-BrotatoOnline.zip` con `mods-unpacked/DonarMod-BrotatoOnline/`
adentro. Subí la versión en cada publicación (`1.0.1`, `1.1.0`...): el ModLoader solo
acepta el formato `X.Y.Z`.

## 2. Abrir el subidor

El subidor oficial es `GodotWorkshopUtility.exe`, en la carpeta del juego, y **se abre
desde Steam** (con doble clic no funciona). Según la guía de modding de Brotato en
Steam: clic derecho en Brotato → Propiedades → Betas → rama `modding`; al iniciar el
juego desde Steam aparece la opción del subidor. Después de publicar, volvé a la rama
normal.

## 3. Publicar

El subidor tiene tres campos y una lista de tags; no pide título ni descripción:

1. Primer campo: el zip de `dist/`.
2. Segundo campo: una imagen de vista previa (obligatoria la primera vez).
3. Tercer campo: el **ID del ítem del Workshop**. **Vacío** para publicarlo por primera
   vez; para actualizarlo, el número de `...filedetails/?id=NUMERO`.
4. Tags: `Utilities` y `New Mechanics`.
5. Upload. Anotá el ID que muestra el registro de la derecha.
6. En la página del ítem en Steam: poné el título `Be My Saviour`, pegá la descripción
   de abajo y cambiá la visibilidad de **Oculto** a **Solo amigos**.

## 4. Qué tienen que hacer tus amigos

1. Suscribirse al ítem desde el enlace.
2. En el menú Mods de Brotato, **desactivar Brotato Online oficial**. Si están los dos
   activos, Be My Saviour no arranca (queda un error en el log del ModLoader).
3. Todos con la misma versión de Be My Saviour. Si alguien entra con el oficial, el juego
   avisa que el protocolo de red es distinto.

## 5. Probar la donación

- **Tienda:** con el foco en un ítem de tu tienda, **mantené G** (teclado) o
  **Select/Back** (mando). Lo pagás vos y va al inventario del otro.
- **Cajas de fin de oleada:** con una caja abierta, mantené la misma tecla. El otro
  recibe el ítem como si lo hubiera sacado de una caja y vos pasás a la siguiente; no
  cobrás el oro del reciclaje.
- Con 3 o 4 jugadores, un toque corto cambia el destinatario.
- El aviso (en el popup de la tienda o debajo de los botones de la caja) tiene el mismo
  estilo que los avisos del juego: el ícono de la tecla, una barra que se llena mientras
  la mantenés y a quién se lo das, o por qué no se puede. El juego no trae íconos para G
  ni para Select: el mod los arma con la tecla del aviso de desmantelar del mismo tipo de
  control.

## 6. Actualizar el ítem

1. Armá el zip con una versión mayor a la publicada (por ejemplo `1.1.0`):

   ```powershell
   python tools/build_workshop_zip.py --version 1.1.0
   ```

2. En el subidor: el zip nuevo, la misma imagen y, en el tercer campo, el ID del ítem
   (`3847588431`). Los tags quedan como estaban.
3. Steam actualiza el ítem a los suscriptos la próxima vez que abren Steam o el juego.
   Si a alguien no le baja, en Steam: Biblioteca → Brotato → Propiedades → Workshop, o
   desuscribirse y volver a suscribirse.
4. Todos tienen que tener la misma versión: si cambió el protocolo de red, el juego
   avisa al unirse que el protocolo es distinto.
5. El título y la descripción se editan en la página del ítem en Steam; el subidor no
   los toca.

## Por qué no hay instalación manual

En la versión de Steam, el ModLoader de Brotato solo carga los ítems del Workshop a los
que estás suscrito: un zip copiado a otra carpeta no se carga.

## Descripción para la página del Workshop

En la página del ítem, **Editar título y descripción** tiene un selector de idioma: se
elige el idioma, se pega el texto y se guarda. Steam le muestra a cada persona la versión
de su idioma, y la principal a los que no tienen una.

### Español

```text
[h1]Be My Saviour[/h1]
Versión [b]no oficial[/b] de Brotato Online que agrega una opción para [b]donar ítems[/b] a otro jugador, desde la tienda (vos pagás y el ítem va al inventario de tu amigo) o desde las cajas de fin de oleada.

[h2]Cómo se usa[/h2]
[list]
[*]En la tienda, con el foco en un ítem de tu tienda, mantené [b]G[/b] (teclado) o [b]Select/Back[/b] (mando).
[*]En las cajas de fin de oleada, con la caja abierta, mantené la misma tecla: tu amigo recibe el ítem y vos pasás a la siguiente caja (sin el oro del reciclaje).
[*]Con 3 o 4 jugadores, un toque corto cambia a quién se lo das.
[*]El aviso del ítem muestra a quién se lo das o por qué no se puede (oro, lugar para armas, restricciones del personaje).
[/list]

[h2]Importante[/h2]
[list]
[*]Desactivá Brotato Online oficial: no pueden estar los dos activos.
[*]Todos los jugadores de la partida tienen que usar Be My Saviour, en la misma versión.
[/list]

[h2]Créditos[/h2]
Basado en Brotato Online de six666 ([url=https://steamcommunity.com/sharedfiles/filedetails/?id=3741034628]Workshop[/url], [url=https://github.com/xx666zz/BrotatoOnline]GitHub[/url]), con licencia GPL-3.0. El código fuente va incluido en el mod.
```

### English

```text
[h1]Be My Saviour[/h1]
An [b]unofficial[/b] version of Brotato Online that lets you [b]give items[/b] to another player, from the shop (you pay and the item goes to your friend's inventory) or from the end-of-wave crates.

[h2]How to use it[/h2]
[list]
[*]In the shop, with one of the items in your shop selected, hold [b]G[/b] (keyboard) or [b]Select/Back[/b] (controller).
[*]At the end-of-wave crates, with a crate open, hold the same key: your friend gets the item and you move on to your next crate (you don't get the materials for recycling it).
[*]With 3 or 4 players, a short tap changes who receives it.
[*]The item hint shows who will get it, or why it can't be given (materials, weapon slots, character restrictions).
[/list]

[h2]Important[/h2]
[list]
[*]Disable the official Brotato Online: the two can't be active at the same time.
[*]Every player in the match must use Be My Saviour, on the same version.
[/list]

[h2]Credits[/h2]
Based on Brotato Online by six666 ([url=https://steamcommunity.com/sharedfiles/filedetails/?id=3741034628]Workshop[/url], [url=https://github.com/xx666zz/BrotatoOnline]GitHub[/url]), licensed under GPL-3.0. The source code is included in the mod.
```

### 中文（简体）

```text
[h1]Be My Saviour[/h1]
这是 Brotato Online 的[b]非官方[/b]版本，新增了把[b]物品赠送[/b]给其他玩家的功能：可以在商店里赠送（由你付钱，物品进入队友的背包），也可以在波次结束时的宝箱里赠送。

[h2]使用方法[/h2]
[list]
[*]在商店中选中你自己商店里的物品，按住 [b]G[/b]（键盘）或 [b]Select/Back[/b]（手柄）。
[*]在波次结束的宝箱界面，打开宝箱后按住同一个键：队友获得该物品，你直接进入下一个宝箱（不会获得回收该物品的材料）。
[*]3 或 4 名玩家时，短按一下可以切换赠送对象。
[*]物品提示会显示要送给谁，或者为什么不能赠送（材料不足、武器栏已满、角色限制等）。
[/list]

[h2]注意[/h2]
[list]
[*]请先停用官方的 Brotato Online：两者不能同时启用。
[*]同一局的所有玩家都必须使用 Be My Saviour，并且版本相同。
[/list]

[h2]致谢[/h2]
基于 six666 的 Brotato Online（[url=https://steamcommunity.com/sharedfiles/filedetails/?id=3741034628]创意工坊[/url]、[url=https://github.com/xx666zz/BrotatoOnline]GitHub[/url]），采用 GPL-3.0 许可证。Mod 中附带源代码。
```

# Tacos el Paisa: documento de diseño

Arcade de puesto de tacos de la Ciudad de México para Android 12+. Godot 4.7.2, renderer Mobile (Vulkan), GDScript y Godot Shading Language. Los números de este documento son los que usa el juego; viven en `data/*.json` y se pueden cambiar sin tocar código.

![El puesto en el motor](captura-puesto.png)

**Nombre.** Dentro del juego y en el teléfono es «Tacos el Paisa». «Simulador» va solo en la ficha de la tienda. Google Play acepta [30 caracteres](https://support.google.com/googleplay/android-developer/answer/9859152) y «Tacos el Paisa: Simulador de Taquería» tiene 37: cabe «Tacos el Paisa: Simulador» (25) y lo demás va en la descripción corta (80).

## 1. Investigación Taquera CDMX

### Las siete carnes

El juego comprime el tiempo: una tripa real tarda de 12 a 15 minutos en dorarse por tanda; aquí son 14 segundos con la manteca a punto. Se conserva el orden de las fases y qué tan angosta es cada ventana. Los segundos son «segundos-lumbre»: si echas mucha carne fría de golpe, la manteca baja de temperatura y todo tarda más.

| Carne | Estación | Punto crítico | Error fatal | Truco del maestro |
|---|---|---|---|---|
| **Pastor** | Trompo, con la piña arriba y la lumbre atrás | Orilla dorada; la cara que da al cuchillo ya pasó por la lumbre | Rebanar crudo por la prisa, o tajo chueco que saca un cacho grueso | Cortar vertical y pegado, empezar por donde ya doró, y bajar la lumbre entre rachas para no quemar el trompo |
| **Suadero** | Choricera (cazo con bola al centro) | 5.0 a 11.5 s: jugoso y sellado | Dejarlo hasta que se seca (después de 11.5 s) | Confitar en manteca y sellar en la orilla solo lo que se va a picar |
| **Longaniza** | Choricera | 7.5 a 13.0 s: tronada por fuera, jugosa por dentro | Sacarla antes de tiempo: se deshace en el tronco | Suelta su grasa roja y sazona la manteca donde va el suadero |
| **Campechano** | Tronco (suadero y longaniza picados juntos) | Mitad y mitad, con tolerancia de ±18 puntos | «Este campechano trae pura longaniza» | Picar las dos carnes en el mismo montón para que se mezclen |
| **Cabeza** | Vaporera | Caliente y húmeda, bajo su plástico | Dejarla destapada: se va el vapor y se enfría | Destapar y servir lo de varios tacos: el plástico se tapa solo antes de que se reseque |
| **Lengua** | Vaporera | Suave, sin orilla seca | Hacer esperar a quien vino solo por ella | Es la que mejor paga: sacarla en cuanto la piden |
| **Tripa** | Choricera | **Suave** 6.0 a 10.5 s; **bien dorada** 14.0 a 18.5 s | Antes de 6 s está chiclosa y se tira; pasando 20.5 s es carbón | Dorar en tandas chicas y guiarse por el sonido: cuando truena agudo, ya está |

Entre suave y dorada hay un hueco (10.5 a 14.0 s) donde la tripa no le sirve a nadie que la pidió con término. Es la trampa principal del juego.

### El puesto

- **Trompo.** Piña con penacho arriba, quemador vertical atrás. Doce caras que se doran por separado mientras gira.
- **Choricera.** Cazo ancho con la bola al centro y la manteca hirviendo en el canal. Ahí conviven suadero, longaniza y tripa.
- **Vaporera.** Charola de acero con el fondo perforado, llena hasta el borde: a la izquierda la cabeza, en pedazos macizos que se abren por la fibra; a la derecha la lengua, en trozos gruesos y rebanadas. No lleva tapa: la cubre un plástico transparente, arrugado, con unas tortillas calentándose encima. Al destapar se pela hacia atrás.
- **Tronco.** Rodaja de madera con el machete y tres montones a la vez.
- **Comal y montón de tortillas.** Se calienta en 2.2 s y truena después de 11 s. Si tocas una fría se va otra que ya esté, y si ninguna está, se queda calentando.
- **Barra.** Cebolla picada, cilantro, limones, verde cruda, roja asada y de árbol. Los platos son de plástico y llevan su bolsa.

### Reglas de armado

Con todo es cebolla y cilantro; existe «pura cebolla», «puro cilantro» y «sin verdura». «Con copia» son dos tortillas y va por cuenta de la casa: te cuesta otra tortilla, no se cobra. La piña es del pastor. Salsa y limones van por plato.

### Riesgos y folklore de banqueta

La ráfaga que llega junta, el cliente que cambia a medio corte, el conteo de memoria («¿Cuántos fueron, güero?»), la lluvia y la lona, el tanque en reserva, la verificación y el apagón. Los públicos cambian con la hora: godínez en la tarde, crudos el domingo, salida del antro de madrugada. A toda hora puede caer una pareja de policías en su rondín: uniforme genérico, sin escudo de ninguna corporación, y a lo más una pareja a la vez.

Quedan fuera a propósito la extorsión y la alerta sísmica: no dan una mecánica que valga lo que costaría tratarlas a la ligera.

### Fuentes

- Tripa, término y tiempos: [Gran Receta](https://granreceta.com/tacos-de-tripa), [Chilango](https://www.chilango.com/comida-y-tragos/mejores-tacos-de-tripa-en-la-cdmx), [El Economista](https://www.eleconomista.com.mx/bistronomie/receta-tacos-tripa-secreto-limpieza-lograr-dorado-perfecto-20260413-808319.html), [Animal Gourmet](https://www.animalgourmet.com/2018/11/14/como-reconocer-unas-tripas-bien-cocinadas)
- Suadero y choricera: [Grupo Animal](https://grupoanimal.mx/gastronomia/recetas/como-preparar-suadero-como-taqueros), [Chilango](https://www.chilango.com/comida/mejores-tacos-de-suadero-de-la-cdmx/)
- Pastor y trompo: [Milenio](https://www.milenio.com/estilo/gastronomia/sabes-cuantos-kilos-de-carne-tiene-un-trompo-de-tacos-al-pastor), [El Universal](https://www.eluniversal.com.mx/menu/como-nacieron-los-tacos-al-pastor-orgullo-gastronomico-mexicano/)
- Cabeza: [Chilango](https://www.chilango.com/comida-y-tragos/los-mejores-tacos-de-cabeza-en-la-cdmx/). El plástico y la charola perforada: [Animal Gourmet](https://www.animalgourmet.com/2014/01/31/la-taqueria-de-los-hermanos-luna-unos-de-cabeza-por-favor), [Larousse Cocina](https://laroussecocina.mx/palabra/tacos-de-cabeza-de-res) y una foto de un puesto de Iztapalapa que mandó el autor del juego
- Carne picada: fotos de tacos de Open Images y [Tourme](https://www.tourme.app/mx/blog/tacos-de-suadero-mexico-city-guide)
- Jornada del taquero: [Posta](https://www.posta.com.mx/cdmx/video-lo-que-nadie-ve-de-los-taqueros-en-cdmx-desde-armar-el-trompo-hasta-atender-a-los-clientes/v-vl2238666). Taquero y chalán: [Eater](https://www.eater.com/2016/3/21/11150664/mexico-city-taco-stand-how-order). Platos con bolsa: [tesis UNAM](https://ru.dgb.unam.mx/server/api/core/bitstreams/ebad8a4e-0acb-43bb-b97e-bcb637c9fd9f/content)
- Precios 2026: [Sabor Ciudad](https://saborciudad.com/guia/cuanto-cuesta-un-taco). Costos y merma: [Parrot](https://parrotsoftware.com.mx/blog/negocio-de-tacos), [Repos](https://repos.mx/contenido/costo-de-una-orden-de-tacos)
- Insumos, diciembre de 2026. Tortilla: [SNIIM](https://www.economia-sniim.gob.mx/TortillaMesPorDia.asp). Suadero, longaniza y pastor: carnicerías de CDMX en DiDi (San Antonio), [Supermeat](https://supermeat.mx) y Central de Abasto. Lengua: Supermeat y El Arca de Noé. Tripa: Abarrotes México. Cabeza: Kasa Villalobos. Verdura: [Central de Abasto](https://abastosmexico.com/centrales/cdmx). Gas: tope de la CNE para CDMX, 27 de diciembre a 2 de enero. Porciones y gas por taco: surtetulista y estudiarcocina
- Permisos y vía pública: [Chilango](https://www.chilango.com/noticias/vender-en-la-calle-sin-permiso/), [El Economista](http://www.eleconomista.com.mx/bistronomie/3-000-20-000-pesos-disputa-puestos-comida-callejera-cdmx-20261021-839575.html)

Sin fuente publicada: la temperatura exacta de la manteca, el detalle de las verificaciones y la técnica para cachar la piña. Son decisiones de diseño y conviene validarlas con un taquero.

## 2. Core Loop, Mecánicas Táctiles y Curva de Dificultad

### Un turno

Vender se siente en el instante y **regarla también**: lo que se tira, se quema o se devuelve se descuenta de lo vendido en el turno. Lo guardado y las estrellas ganadas nunca se tocan. Los insumos se compran solos y se descuentan de cada entrega; no hay renta, deudas ni cambio que contar.

1. **Un toque y ya estás vendiendo.** La primera vez, «¡Pásele!» abre directo con un cliente en la barra. Sin tarjetas, tiendas ni menús.
2. **Servicio (100 a 180 s).** Llegan clientes a la barra (3 lugares al empezar, 4 con la barra larga y 6 con local propio). Dicen su pedido, corre la paciencia y cocinas para todos a la vez. Los ingredientes no se acaban, pero lo que tiras se paga.
3. **Amarillo, verde y rojo.** La carne y la tortilla llevan un aro que dice si van medio crudas, en su punto o ya se están pasando. Con los tres colores se puede servir; en verde dejan más propina y el puesto agarra fama.
4. **Al entregar cae el dinero.** Las monedas vuelan al marcador en ese instante. A un lado sale cuánto costaron los insumos y cuánto dejó de propina.
5. **Combo.** Cada tres pedidos sin fallar sube un escalón, de x1 a x5, y hace crecer la propina. El precio nunca cambia. Un error baja un escalón; perder un cliente lo regresa a x1.
6. **Fiesta.** Cada entrega llena un medidor. Lleno, arranca sola: 12 s en los que dejan más propina, se cocina volando, se pica de un golpe, todo se queda en verde y nadie se desespera.
7. **La banda.** Del día 2 en adelante, a medio turno se junta la gente y todo se acelera. Quien la despacha completa se lleva un bono.
8. **Tres estrellas.** Cada día tiene tres metas de ganancia, a la vista en la barra del marcador. Con una se abre el día siguiente; cualquier día se puede repetir.
9. **Se acaba el día.** Al cerrar solo se ven las estrellas y la ganancia de hoy, y cuántas estrellas y cuánto dinero llevas; a un lado, tu taquero con lo que trae puesto. Abajo, qué tan cerca queda la siguiente compra. «Ver cuentas» abre la nota: lo que vendiste (tacos, refrescos, propinas y premios), lo que gastaste por renglón (carne, tortillas, verdura, refrescos, gas, bolsas y lo que regaste), lo que te queda, cuánto salió en su punto y cómo se movió la fama.

### Dinero

Todo taco cuesta **$13** y el refresco **$45**. La única excepción es la lengua, a $35: sus puros insumos salen en unos $20.

La propina es lo que pagó el cliente por su tasa (10 a 40 % según quién es), por el punto (x0.6 sin nada en verde, x1.4 con todo en verde) y por la suma de esto. Nunca pasa de lo que pagó:

| Qué suma | Cuánto |
|---|---|
| Combo | 1 a 5 |
| «¡De volada!»: con más del 70 % de paciencia | 0.5 |
| «El que sí sabe» | 1 |
| Fiesta | 2 |

**Insumos.** `data/insumos.json` tiene el precio de compra, los gramos por taco y lo que rinde cada cosa ya limpia y cocida. `core/costs.gd` saca la ración. En la tienda, la pestaña «Insumos» enseña esta misma tabla.

| Taco | Se vende | Cuesta | Deja |
|---|---|---|---|
| Suadero | $13 | $8.53 | $4.47 |
| Longaniza | $13 | $5.33 | $7.67 |
| Campechano | $13 | $6.93 | $6.07 |
| Pastor | $13 | $6.08 | $6.92 |
| Tripa | $13 | $8.28 | $4.72 |
| Cabeza | $13 | $8.54 | $4.46 |
| Lengua | $35 | $20 | $15 |
| Refresco | $45 | $25 | $20 |

| Insumo | Precio | Va en cada taco | Rinde |
|---|---|---|---|
| Suadero | $150 el kilo | 30 g ya cocido | 65 % |
| Longaniza | $93 el kilo | 30 g | 75 % |
| Pastor adobado | $105 el kilo | 30 g | 70 % |
| Tripa | $89 el kilo | 30 g | 40 % |
| Cabeza con hueso | $85 el kilo | 30 g | 35 % |
| Lengua | $340 el kilo | 30 g | 55 % |
| Manteca | $70 el kilo | 5 g | 100 % |
| Tortilla taquera | $22.25 el kilo | 15 g cada una | 100 % |
| Cebolla y cilantro | $17 y $22 el kilo | 8 y 4 g | 85 y 70 % |
| Limón | $19.50 el kilo | 40 g por plato | 100 % |
| Tomate, jitomate y chile de árbol | $13, $37 y $175 el kilo | 25, 25 y 3 g por plato | 85, 85 y 100 % |
| Gas | $21.21 el kilo | 30 g | 100 % |
| Refresco de vidrio | $25 la pieza | | |

Los precios salen de las fuentes de arriba. Lo que rinde cada carne, la piña ($20 el kilo) y las bolsas y servilletas ($1.20 por orden) son estimaciones nuestras: falta que las revise un taquero.

### Gestos

Todo se juega con toques. Cada toque sabe a qué plato va: usa los pedidos pendientes para decidir.

| Acción | Gesto | Falla posible |
|---|---|---|
| Echar carne | Tocar la charola: cae la tanda que piden los clientes | Enfriar la manteca |
| Sacar carne | Tocarla cuando el aro está en verde: brinca al tronco. También se arrastra | Sacarla en amarillo o en rojo deja menos propina; cruda o seca no sirve |
| Picar | Tocar el montón, un golpe cada 0.15 a 0.9 s | Aporrear lo vuelve puré |
| Tortillas | Tocar el montón: salen al comal justo las del pedido que sigue, dobles si va con copia. Otro toque, las del siguiente; si ya están todas, no sale ninguna | Olvidada se quema: ya no sirve y hay que tirarla |
| Emplatar | Tocar una tortilla en verde: se va al plato de su cliente con las demás que ya estén | En amarillo o en rojo deja menos propina; fría se rompe |
| Servir carne | Tocar el montón ya picado: llena los tacos que la esperan | Falta tortilla |
| Rebanar pastor | Tocar el trompo dorado, o deslizar hacia abajo | Tajo antes de dorar |
| Verdura, salsas y limones | Tocar el tazón: solo cae en los tacos que lo pidieron. Arrastrar deja decidir a mano | Con arrastre, cae en todo taco que cruces |
| Refresco | Tocar la botella: va al plato de quien lo pidió. Otro toque la regresa | Sabor equivocado |
| Entregar | Tocar el plato completo o al cliente | Falta algo |
| Tirar | Tocar un montón frío o carne quemada, o arrastrar a la basura | Cuesta lo que vale |

**Puntos de ayuda.** Tres puntos numerados marcan lo que sigue: el 1, en verde, es el toque de este momento; el 2 y el 3 adelantan los que vienen. Abajo sale la instrucción del 1. Vienen prendidos y se apagan en Opciones. `ui/coach.gd` decide los puntos y `tests/follow.gd` comprueba que tocando solo el 1 se termina cada día.

**Avance del pedido.** Abajo de cada plato, una barra con el color de su cliente: cuántos tacos van, un tramo por taco que se llena con la tortilla, la carne y la verdura, y un punto por cada salsa, limón o refresco. Completo se pone verde y dice «¡Listo! Tócalo». Lo calcula `TacoQueue.progress`.

**Refrescos.** Con la hielera, unos cuatro de cada diez clientes piden de cola, toronja o manzana, a $45. El Chalán los sirve solo.

**Pantalla de carga.** Es lo primero que se ve y ya es parte del puesto. El rótulo baja colgado de sus cadenas y rebota; las letras de «Paisa» caen una por una sacando chispas (la «i» es un trompo que gira), se abre el listón «Tacos el», cae la piña y prenden los focos en fila. La barra de avance es un quemador: cada boquilla que prende es carga de verdad, y mientras un paso tarda la lumbre sigue avanzando despacito: nunca se queda quieta. Atrás está el puesto desenfocado, con humo y chispas. Al terminar, el fondo se enfoca hasta empatar con la primera toma del inicio y el rótulo vuela a su lugar, sin corte.

Son dos escenas que se ven como una: `scenes/boot.tscn` pesa casi nada, sale enseguida y lee el juego en otro hilo; `scenes/main.tscn` sigue con la misma pantalla mientras compila los shaders. Comparten reloj (`Rotulo.clock`) y avance (`LoadingScreen.shown`). `tests/boot.gd` revisa que la barra nunca retroceda y que el rótulo aterrice exacto.

**Inicio y pausa.** El juego abre como una película de la taquería: siete tomas lentas que se van turnando (la calle con la clientela de espaldas, el coche tuneado con el puesto al fondo, el taquero picando, las caras del otro lado de la barra, el trompo, la choricera y la esquina). Están en `view/cinema.gd` y son el puesto de verdad, no un video. Encima va el rótulo pintado, una cartulina de estrella que dice «¡Pásele!» y abre el puesto, y otras colgadas con pinzas de un cable: «Aprende a taquear», «Opciones» y «Ya me voy». La música es un disco que gira: al tocar el nombre de la canción se apaga y «Otra rola» cambia. El botón de pausa está abajo a la izquierda; detiene todo y permite abrir Opciones o volver al inicio. El turno a medias no cuenta.

**Opciones.** Se abre desde el inicio y desde la pausa (`ui/options_screen.gd`). Gráficos, cuadros por segundo, música y sonidos (no, bajo o normal), vibración, puntos de ayuda y, solo desde el inicio, repetir el tutorial y empezar de cero, con doble toque. Se guarda aparte de la partida, en `user://ajustes.cfg` (`autoload/ajustes.gd`), así que empezar de cero no lo borra.

**Lista «Siguen».** Arriba a la derecha salen los próximos cinco tacos en orden de llegada: carne, término, verdura, copia y salsas. Descuenta lo que ya está en los platos y avisa «¡Entrega!» cuando el pedido está completo. La franja de color de cada renglón es la misma del globo del cliente. La lógica está en `core/taco_queue.gd`.

**Tacto.** El dedo agarra lo más cercano, no lo que atina exacto. Cada cosa ocupa en pantalla lo que se ve de ella y su zona crece hasta 4.5 mm afuera, o hasta la mitad del hueco con la vecina: nunca se enciman y nunca hay que adivinar cuál ganó. Dentro del cazo, del comal y del tronco cuenta cualquier punto. Si el dedo cae en medio de dos cosas, gana la que ya toca: la carne lista, la tortilla caliente o lo que señalan los puntos. Un toque aguanta que el pulgar resbale 4 mm, o 1 cm si fue rápido; un arrastre que no llegó a ningún lado se toma como toque. Lo que agarraste destella y vibra tantito. Todo está en `TouchInput.targets()` y `pick()`.

El mostrador se acomodó para eso: salsas, limones y botellas repartidos por toda la barra; la piña junto a su trompo; cebolla y cilantro, más grandes, pegados a los platos. `tests/zones.gd` mide cada zona en milímetros de un teléfono de 6.1", en pantalla ancha y en 4:3, y falla si alguna baja de 7 mm. Antes los refrescos quedaban a 5 mm uno del otro. Con un dedo simulado que cae hasta a 4 mm de donde apunta y además resbala, el mismo robot sirvió 147 tacos en dos turnos del día 6; con el tacto anterior, 119 (sin temblor, 154 y 156). `TEMBLOR=4 DIA=6 TURNO=3` lo repite con `tests/follow.gd`.

Lo que se toca queda a más de 6 % de las orillas, y una prueba lo revisa.

Cada dedo lleva su propio gesto: se puede picar con una mano mientras la otra arrastra la tripa.

### El punto: amarillo, verde y rojo

La ventana en la que algo se puede servir se parte en tres. La regla es la misma para la carne del cazo y para la tortilla del comal, y vive en `core/punto.gd`.

| Color | Qué es | Tramo de la ventana | Seña en el aro |
|---|---|---|---|
| Amarillo | Medio crudo | El primer 22 % | Tres puntos: espera |
| Verde | En su punto | Del 22 al 76 % | Una palomita |
| Rojo | Ya se está pasando | Lo que queda, parpadeando | Una exclamación |

Antes del amarillo está crudo y después del rojo ya no sirve. En segundos con la manteca a punto:

| | Amarillo | Verde | Rojo | Ya no sirve |
|---|---|---|---|---|
| Suadero | 5 | 6.4 | 9.9 | 11.5 |
| Longaniza | 7.5 | 8.7 | 11.7 | 13 |
| Tripa suave | 6 | 7 | 9.4 | 10.5 |
| Tripa bien dorada | 14 | 15 | 17.4 | 18.5 |
| Tortilla, día 1 | 2.2 | 4.1 | 8.9 | 11 |
| Tortilla, día 6 | 2.2 | 3.6 | 7 | 8.5 |

- **Lo que vale.** Cada taco lleva mitad del punto de la carne y mitad del de la tortilla; el pedido es el promedio de sus tacos. Pastor, cabeza y lengua no llevan aro en la carne: ahí cuenta la tortilla. El amarillo y el rojo no son un error: no tiran el combo, solo dejan menos.
- **El punto perfecto.** Desde la etapa 3 hay una franja clara, más gorda, a la mitad de lo verde. Sacarla ahí dice «¡Perfecto!» y si al menos medio pedido salió así la propina sube 50 % más, fuera del tope. Fallarle no castiga: sigue siendo verde. La franja se va haciendo chica de una etapa a otra. La Fiesta y el Chalán dejan la comida justo ahí.
- **Se ve y se oye.** Al sacarla sale «¡En su punto!», «Medio cruda» o «Ya se pasaba» en su color, y el cliente lo comenta. La tortilla se infla en lo verde. La manteca truena agudo en verde y suena áspera en rojo. Cada color lleva su seña para quien no los distingue.
- **Quién lo cuida solo.** En la Fiesta y con el Chalán la comida se detiene en verde.
- **El aro no se apaga con los días**, porque de él sale la propina. Es un solo rectángulo por comida con `shaders/punto.gdshader`, y todos salen en una llamada de dibujo.

**La fama** va de 0 a 100 y es del puesto: se guarda entre días. Cada pedido la jala 2.5 % de la distancia que hay hasta lo bien que salió: 100 si todo iba en verde, 0 si nada, y menos de la mitad si además llevaba un error. Un cliente que se va cuenta como 0. Por eso sube rápido cuando nadie te conoce y cuesta trabajo sostenerla arriba.

| Escalón | Fama | Qué trae |
|---|---|---|
| Puesto nuevo | 0 | |
| Ya te ubican | 15 | Empieza a venir «el que sí sabe», el que mejor propina deja |
| Famoso en la cuadra | 35 | Viene el doble de seguido |
| Famoso en la colonia | 55 | El triple |
| Leyenda del barrio | 80 | El cuádruple |

Además, la gente llega hasta 25 % más seguido con la fama al tope. En el turno se ve en una roseta junto al reloj; en la tienda, junto a las estrellas. Quien ya tenía partida empieza con la fama que le daban sus estrellas.

### Curva

| Día | Turno | Dura | Nuevo | Pedido visible | Avance del picado y paciencia | Llega cliente cada | Paciencia | Máx. tacos | Estrellas |
|---|---|---|---|---|---|---|---|---|---|
| 1 Martes flojo | Noche | 100 s | Suadero, longaniza | Siempre | Completos | 19 s | +30 % | 3 | $120, $240 y $380 |
| 2 Miércoles de campechano | Tarde | 120 s | Campechano | 15 s | Completos | 18 s | +30 % | 4 | $150, $330 y $560 |
| 3 Jueves de tianguis | Tarde | 140 s | | 10 s | Completos | 17 s | +50 % | 5 | $200, $430 y $700 |
| 4 Viernes de quincena | Noche | 160 s | | 8 s | Al 70 % | 17 s | +60 % | 5 | $280, $700 y $1,150 |
| 5 Domingo de crudos | Mañana | 170 s | | 7 s | Al 50 % | 17 s | +65 % | 5 | $300, $750 y $1,300 |
| 6 Salida del antro | Madrugada | 180 s | | 6 s | Al 35 % | 17 s | +85 % | 6 | $400, $950 y $1,800 |
| 7 en adelante | Rota | 180 s | | 6 s | Al 35 % | Baja 0.25 s por día, hasta 10.5 s | +85 % | 6 | Las de su etapa, ver «El camino» |

Una tortilla aguanta en el comal de 11 s el día 1 a 8.5 s del sexto en adelante. Las demás carnes no llegan por día: aparecen cuando compras su estación. Entre más vendes, más gente se para. Todo está en `data/levels.json`.

### El camino

Son **60 días en diez etapas y una noche final** (`data/etapas.json`). Cada etapa abre con candado: hay que haber comprado su accesorio y juntado sus estrellas. Cuando se abre trae su reto, que se anuncia al empezar el día, y las metas suben poco a poco de una etapa a la otra.

| Etapa | Días | Se abre con | Estrellas | Reto | Tercera estrella |
|---|---|---|---|---|---|
| 1 Puesto de banqueta | 1 a 6 | | | Aprender | $380 a $1,800 |
| 2 Huele a pastor | 7 a 12 | Trompo | 8 | Esperan menos (paciencia al 94 %) | $1,850 |
| 3 Crece la barra | 13 a 18 | Barra más larga | 16 | Aparece la franja del punto perfecto: 46 % de lo verde | $2,150 |
| 4 Tripa bien dorada | 19 a 24 | Charola de tripa | 24 | Los aros corren 6 % más; paciencia al 90 % | $2,400 |
| 5 Domingo de cabeza | 25 a 30 | Vaporera | 32 | La franja baja a 38 % | $2,650 |
| 6 La fina: lengua | 31 a 36 | Lengua | 40 | La banda cae una vez más, hasta tres; paciencia al 86 % | $2,900 |
| 7 Cazo de doble bola | 37 a 42 | Doble bola 1, letreros 3 | 48 | Aros 12 % más; paciencia al 80 % | $3,150 |
| 8 Ya somos dos | 43 a 48 | Chalán 1, bote 3 | 56 | La franja baja a 30 % | $3,600 |
| 9 Local en la esquina | 49 a 54 | Local propio, bocina 3 | 64 | Aros 18 % más; paciencia al 74 % | $4,100 |
| 10 Rumbo a la leyenda | 55 a 59 | Doble bola 2, letreros 4, marchante 4 | 72 | Franja de 26 %, aros 22 % más, paciencia al 70 % | $4,500 |
| La gran noche | 60 | Las 37 compras | 81 | Todo junto | $4,800 |

- **El candado siempre dice cómo se abre.** La tienda se abre en lo que falta. El día cerrado sale con candado, al lado dice qué pide, y el botón grande hace lo que sigue: «Comprar $900» si ya alcanza, o «Repetir día 6» para juntar dinero, o el primer día sin sus tres estrellas si lo que falta son estrellas. La pestaña «Camino» enseña las once tarjetas con lo que ya se cumplió palomeado.
- **Nadie se queda atorado.** Repetir un día siempre deja dinero, y volver a uno fácil con mejor equipo da las estrellas que faltaban. Ninguna compra que pide una etapa cuesta más estrellas que la etapa misma; lo revisa `tests/unit.gd`.
- **El final.** Con las 37 compras se abre la gran noche. Al sacarle una estrella se ve el puesto completo con su gente y confeti, lo que juntaste, y «Seguir vendiendo»: los días siguen, ya sin candados.
- **Partidas de antes.** El día en el que iban y los anteriores no se cierran; el candado les toca desde el siguiente.

### La banda

Sale «¡Ya está llegando toda la banda! ¡Apúrale para ganar más feria!», suenan la tambora, la trompeta y el murmullo de la gente, y las orillas de la pantalla laten en naranja. Se llenan todos los lugares y atrás se queda gente formada, que se sienta en cuanto alguien se va. Arriba de la lista «Siguen» dice cuántos faltan y una barra se va acabando.

Mientras dura:

- **Los aros van más rápido**, de 1.3 veces el día 2 a 1.5 del día 10 en adelante. Vale para la carne, la tortilla y el trompo: el amarillo, el verde y el rojo pasan más pronto.
- **La propina vale 1.5 veces.** El precio no cambia.
- **Piden poco:** uno o dos tacos cada quien.
- **Bono de $6 por persona** si los despachas a todos antes de que se acabe el tiempo, que son 19 s más 4.8 por cada uno. También llena un poco la Fiesta. Si no alcanzas, se va la gente que seguía formada y todo vuelve a su paso, sin castigo.
- No cae ningún evento, y hay cinco segundos de respiro al terminar.

| Tipo de día | Cuántas veces cae | Cuándo |
|---|---|---|
| Día 1 y tutorial | 0 | Para agarrarle la onda |
| Normal | 1 | A media jornada |
| Fin de semana | 2 | Al 30 y 66 % del turno |
| Quincena | 3 | Al 20, 46 y 72 % |
| Día festivo | 3 | Igual que la quincena |

La tienda avisa en rosa antes de abrir («Quincena: la banda cae 3 veces») y también el letrero con que empieza el día. Del día 7 en adelante, `data/calendario.json` va dando vuelta a catorce días: martes de albañiles, partido en el estadio, quincena en puente, fiesta patronal, Noche del Grito, Día de Muertos y otros. Más de la mitad son de banda grande.

Los robots de prueba despachan completa la banda 3 de cada 10 veces (aprendiz) y 6 de cada 10 (maestro).

### Tutorial

Sale solo la primera vez que se abre el puesto y también al empezar de cero. Una hoja arriba a la izquierda dice en qué lección vas y palomea cada paso: echar la carne, sacarla, picarla, calentar la tortilla, servir, la verdura y cobrar (`ui/lesson_card.gd`). Abajo quedan a la vista los tres colores. Aquí solo se puede sacar en verde: si tocas antes, el compadre te dice que esperes.

Son los primeros tres clientes de la vida del puesto y ya pagan: uno de suadero con todo; dos de longaniza con copia, pura cebolla, limones y salsa verde; y tres de suadero a media Fiesta, para que todos la prueben en el primer minuto. No hay reloj, nada se quema y lo que no va con el pedido se corrige solo. Un dedo animado hace cada gesto en el lugar exacto. Se puede saltar, y se repite desde el inicio con «Aprende a taquear».

**La cuarta lección es comprar** (`ui/buy_lesson.gd`). Con lo que dejaron esos tres clientes se abre la tienda, oscura menos el precio de la hielera, y el dedo lo señala. Si no alcanza, el compadre pone lo que falta. Después señala «Abrir día 1» y explica para qué sirven las estrellas. El día 1 empieza con la hielera ya puesta en la barra: ahí arranca la partida de verdad. Quien salta el tutorial va directo al día 1, y la misma lección le sale la primera vez que abre la tienda y ya le alcanza.

Después siguen los puntos de ayuda. Aunque se apaguen, vuelven en el primer pedido de cada carne nueva. `tests/guide.gd` juega haciendo solo lo que señala el dedo: termina la práctica, arma la Fiesta, compra la hielera, abre el día 1 y despacha campechano, pastor, tripa suave, tripa dorada, cabeza y lengua sin error.

La cocción también se lee en la comida: el color, el humo y el chisporroteo.

### Idiomas

Español, inglés, náhuatl, japonés y chino simplificado. Recién instalado, y cada vez que se empieza de cero, lo primero es escogerlo: el taquero pregunta «¿En qué idioma le sirvo?» en un globo que va pasando por los cinco, y del tendedero cuelgan cinco cartulinas, cada una con su propio «¡Pásele!». Al tocar una, el taquero pregunta en ese idioma y la cartulina queda encerrada en plumón; la estrella confirma y el rótulo vuela a su lugar en el inicio (`ui/language_screen.gd`). La primera vez ya viene marcado el idioma del teléfono. Después se cambia en Opciones, también a media venta: lo que ya pidieron se traduce al momento. Quien ya tenía partida sigue en español.

![Idioma](captura-idioma.png)

- `data/idiomas.json` tiene cada frase en español con sus cuatro traducciones; el español es la llave, así que un texto nuevo sin traducir sale en español y no en blanco.
- `data/habla.json` arma los pedidos: cada idioma tiene su orden de palabras. El español se queda con su forma chilanga en `core/habla.gd`.
- El rótulo, los letreros pintados del puesto y los nombres de las canciones no se traducen: es una taquería de la Ciudad de México.
- Las letras japonesas y chinas (`assets/fonts/ja_*`, `zh_*`, 460 KB) traen solo los caracteres que usa el juego. **Al cambiar un texto en japonés o chino hay que volver a correr `tools/fuentes_asia.py`.**
- El náhuatl es del centro, con ortografía tradicional, y deja en español lo que en la calle se dice en español (taco, pastor, propina). **Es un borrador: falta que lo revise una persona nahuahablante antes de vender el juego.** También conviene una lectura de alguien nativo en japonés y chino.

`tests/idiomas.gd` revisa que no falte ninguna frase ni ningún carácter, que cada traducción conserve sus datos y que la pantalla funcione con toques; `tests/cabe.gd` pasa por 23 pantallas en los cinco idiomas y avisa si algo se sale o se corta.

### Eventos chilangos

| Evento | Señal | Qué haces | Si fallas |
|---|---|---|---|
| Se soltó el agua | Lluvia sobre la calle | Deslizar la lona 3 veces en 6 s. Si sale, se refugian más clientes | 25 s con la manteca fría y el trompo casi parado |
| Tanque en reserva | Aviso de 14 s | Tres toques en el letrero: cierra, cambia, prende. Lo avanzado no se pierde | Se apaga la lumbre hasta que lo cambies; al prender, la manteca vuelve de inmediato al 75 % y a punto en 5 s |
| «No, espérame, mejor…» | El cliente habla | Memorizar el cambio | Taco equivocado |
| ¡Ahí viene la camioneta! | La pantalla se oscurece y se ve a la camioneta acercarse durante 8 s | Recoger el puesto: ocho toques en cualquier parte de la pantalla | 5 s sin manos y el combo vuelve a x1 |
| Apagón | 18 s a oscuras | Cocinar de oído | Tanda quemada |

Librar un evento da un premio de $15 por el combo que traigas. Durante la Fiesta no cae ninguno.

Los que piden las manos salen en una sola tarjeta (`ui/event_card.gd`): un botón grande que late, un dedo que hace el gesto y una casilla que se palomea con cada toque. Con la camioneta y la lluvia toda la pantalla sirve de botón, menos la pausa. La primera vez que sale cada uno, el reloj se detiene hasta el primer toque. Mientras la tarjeta está puesta, el compadre no pide otra cosa.

### Consecuencias

| La regada | Cuesta |
|---|---|
| Tortilla quemada o rota | $0.33 cada una |
| Carne tirada o quemada | Lo que valía la ración, de $4 a $19 |
| Taco devuelto o sobrante | Todos sus insumos |
| Cliente que se va | $13, el taco que ya no vendiste |
| Lo que quede hecho al cerrar | Sus insumos |

Todo sale junto en el corte como «Lo que regaste». Un turno puede cerrar en rojo, pero lo guardado no se toca. En el tutorial no se cobra.

| Resultado | Propina | Combo |
|---|---|---|
| Pedido exacto | +25 % | Un tercio de escalón más |
| Tripa cruda o quemada | −40 %, y no se cobra ese taco | Baja un escalón |
| Carne y tortilla en verde | +40 % | |
| Carne y tortilla en amarillo o en rojo | −40 % | |
| Verdura donde no iba | −40 % | Baja un escalón |
| Tripa en el término equivocado | −50 % | Baja un escalón |
| Cliente que se va | No paga lo que faltaba | Vuelve a x1 |

«El que sí sabe» aparece cuando ya te ubican, siempre pide tripa o lengua si están en el menú, y es quien mejor propina deja.

### Progresión

Se empieza en $0 con suadero, longaniza, dos platos, tres lugares y dos canciones. Todo lo demás se compra con la ganancia y **aparece en el puesto**: el mostrador empieza casi vacío y se va llenando. Un turno sin estrella no abre el día siguiente, pero lo ganado se queda. Cada seis días hay un candado que pide comprar lo principal y juntar estrellas («El camino»).

La idea es que haya juego para rato. Son **37 compras** para el puesto, 21 prendas para el taquero y cinco canciones: el equipo se compra por niveles y cada nivel cuesta más. Las compras grandes piden, además de dinero, **estrellas juntadas**. Repetir un día fácil da dinero pero no estrellas nuevas, así que para crecer hay que abrir días.

| El puesto | Precio | Estrellas | Qué trae |
|---|---|---|---|
| Hielera con refrescos | $100 | | Cola, toronja y manzana. Es la del tutorial |
| Trompo de pastor | $900 | 3 | El pastor, su piña y su lumbre |
| Barra más larga | $2,000 | 8 | Un plato y un lugar más |
| Charola de tripa | $2,600 | 12 | Suave o bien dorada |
| Vaporera de cabeza | $4,000 | 18 | Cabeza al vapor |
| Lengua en la vaporera | $5,500 | 25 | Pide tener la vaporera |
| Local propio en la esquina | $12,000 | 45 | Dos lugares más; pide la barra larga |

| Equipo | Precio de cada nivel | Estrellas | Efecto en cada nivel |
|---|---|---|---|
| Machete de acero al carbón | $300, $1,600 | 1, 10 | Uno y dos golpes menos por montón |
| Letreros para el puesto | $600, $1,900, $4,200, $6,500, $8,500 | 4, 14, 28, 44, 62 | La gente llega 5, 10, 15, 18 y 21 % más seguido |
| Marchante en la Central | $750, $2,400, $5,000, $7,000, $9,000 | 5, 16, 31, 48, 66 | Insumos 5, 10, 15, 18 y 20 % más baratos |
| Bote con calcomanías | $1,100, $2,800, $5,500, $7,500, $9,500 | 7, 20, 35, 52, 70 | 15, 30, 50, 60 y 70 % más de propina |
| Bocina de sonidero | $1,400, $3,000, $5,000, $7,000, $9,000 | 9, 22, 38, 56, 74 | La Fiesta dura 2, 4, 6, 7 y 8 segundos más |
| Tanque de respaldo | $1,700, $3,300 | 11, 24 | 50 y 100 % más de tiempo para cambiar el gas |
| Permiso en regla | $3,600 | 17 | La camioneta pasa, saluda y te deja tu bono |
| Focos LED con batería | $4,400 | 27 | El apagón ya no te deja a oscuras |
| Doble bola | $4,500, $7,500 | 29, 42 | Caben 7 y 9 tandas, y la manteca se enfría menos |
| Contratar al Chalán | $6,000, $8,000 | 32, 48 | Calienta las tortillas y las deja en su punto; después también sirve los refrescos |

**Lo que se compra se ve.** Cada nivel pone algo que se reconoce desde la vista de juego, y la tarjeta lo dice:

| Equipo | Qué aparece en cada nivel |
|---|---|
| Machete | Mango rojo; con oro |
| Letreros | Cartulina de «Tacos $13»; «¡Pásele!» en la barra; banderines; foquitos; neón |
| Marchante | Huacal con limón; con cebolla; con cilantro; con jitomate y chile; con piña |
| Bote | Calcomanías; más grande; con billetes; hasta el tope; con trofeo |
| Bocina | Chica y roja; doble con luces; torre en la banqueta; luces que bailan; bola disco |
| Tanque | El azul; el verde, los dos al lado del tronco |
| Permiso, focos LED, doble bola | Cuadro en la barra; tira de luz; las dos bolas, y luego de cobre |
| Chalán | Se para en la esquina con su chiquihuite; después carga también los refrescos |

Al comprar, la tienda se quita, la cámara se acerca a lo nuevo con su nombre y confeti, y regresa (`ui/estreno.gd`; un toque lo salta). «Ver mi puesto» da la vuelta completa con el taquero ya vestido. `tests/seen.gd` compra los 35 niveles que van al mostrador, uno por uno, y falla si alguno cambia menos de 1,500 pixeles de la pantalla de juego, con todo y letreros. El que menos cambia pone 2,419.

**La ropa del taquero** (`data/atuendos.json`, pestaña «Taquero»). Empieza con mandil mugroso, playera percudida, pantalón gastado y sin sombrero. Son cuatro piezas que se combinan como quieras, y todo se puede probar antes de pagar: el taquero sale de cuerpo entero en el probador y se gira con el dedo. Cada prenda comprada, la traiga puesta o no, sube 1 % la propina: así nadie juega vestido de lo que no le gusta. Él sale con lo que trae puesto en el inicio, al fin de cada día junto a la cuenta y en la vuelta por el puesto.

| Mandil | Camisa | Pantalón | Sombrero |
|---|---|---|---|
| Mugroso, o sin mandil: ya los trae | Playera percudida: ya la trae | Gastado: ya lo trae | Sin nada |
| Limpio, $80 | Playera limpia, $90 | De mezclilla, $120 | Gorra roja, $150 |
| De cuadritos, $350 | Playera mundialista, $400 | Caqui, $450 | Paliacate, $300 |
| «El Paisa», $900 y 5 estrellas | De cuadros, $1,100 y 7 | De vestir, $1,200 y 8 | Gorro de cocinero, $800 y 4 |
| De mezclilla, $2,200 y 12 | Filipina de chef, $2,600 y 15 | De chef, $2,400 y 13 | De palma, $1,500 y 10 |
| De piel, $5,500 y 34 | Chaqueta charra, $7,000 y 42 | Charro, $7,500 y 44 | Tejana, $4,000 y 28; charro, $9,000 y 50 |

De lo más caro, de pies a cabeza, son $29,000; todo el ropero, $47,640.

| Canción | Precio |
|---|---|
| El sazón de la esquina, Noche en San Felipe | Vienen con el puesto |
| Fiesta en la esquina | $300 |
| Sabor del comal | $900 |
| Fuego en el asfalto | $2,000 |
| Sabor y herencia | $3,500 |
| Odore Tomodachi | $5,000 |

**La muestra.** De una canción que no es tuya, «Oír muestra» pone solo 12 segundos (`Sfx.taste`), con entrada y salida suaves; la tuya espera callada y sigue donde iba. Una rayita en el botón enseña cuánto falta. Al terminar, la tarjeta dice «¿Te gustó? Cómprala y suena completa en tu puesto», y el precio late; si no te alcanza, dice cuánto te falta. Completa solo suena comprada. En qué segundo empieza cada muestra está en `data/canciones.json` (`muestra`); se escogió midiendo qué parte se repite más, suena más fuerte y entra con cambio de sección, así que conviene confirmarla de oído.

**Que se note que hay más** (`ui/carousel.gd`). Las tarjetas se recorren de lado. La fila sigue hasta la orilla de la pantalla y siempre se asoma cortada la siguiente: en cada ancho de teléfono la separación se ajusta para que nunca quepan exactas. Una flecha dice cuántas faltan («5 más») y al tocarla avanza casi una pantalla; al llegar al final se quita y queda la de regreso. Una barrita abajo marca por dónde vas. Los días ya jugados también se asoman cuando son más de tres.

Las partidas de versiones anteriores se conservan: siguen en su día, con sus mejoras, las estaciones que ya usaban y las cinco canciones que había entonces; *Sabor y herencia* y *Odore Tomodachi* se compran. De antes de la 0.11, su dinero y sus récords se dividen entre diez, porque todo valía unas diez veces más. De antes de la 0.13, el equipo ya comprado queda en el nivel 3 o en el último, que es lo que hacía antes; el dinero no se toca, así que para sentir el ritmo nuevo conviene empezar de cero.

### Dificultad medida

Tres jugadores artificiales usan las mismas acciones que los dedos. 12 carreras de 12 días cada uno (`tests/run_balance.sh 12 12`), ya con la hielera del tutorial, ganancia promedio:

| Jugador | Cómo juega | Estrellas por día | Día 1 | Día 4 | Día 8 | Día 12 | Compras al final, de 37 |
|---|---|---|---|---|---|---|---|
| Machacador | Toca 6 veces por segundo sin mirar | 0.0 | en rojo | en rojo | en rojo | en rojo | 1.0 |
| Aprendiz | Le falla al verde por más de 1 s y olvida verduras | 1.2 a 2.1 | $306 | $651 | $803 | $1,001 | 8.6 |
| Maestro | 3 acciones por segundo, lee la carne | 1.7 a 2.8 | $439 | $1,194 | $1,447 | $1,623 | 11.1 |

El aprendiz se quedó sin estrella en 1 de 144 turnos. Quien sigue los puntos con toda calma, un toque por segundo y sin hielera, saca $155 el día 1 y su primera estrella.

**Cuánto dura.** Dos carreras de 115 turnos por jugador (`tests/balance.gd -- 1 115 maestro`; dice en qué turno cae cada compra, cuántos se jugaron con candado y cuándo llega el final):

| Jugador | Trompo | Barra larga | Vaporera | Chalán | Turnos con candado | Final con el puesto completo |
|---|---|---|---|---|---|---|
| Maestro | Turno 4 | Turno 10 | Turno 23 | Turno 43 | 7 u 8 | **Turno 68** |
| Aprendiz | Turno 4 o 5 | Turno 11 | Turno 23 a 30 | Turno 70 | 50 | **Turno 110 u 111** |

Ninguno se quedó atorado. El maestro cierra cada turno tardío con dos o tres estrellas y el aprendiz con una o dos.

Los robots no compran ropa: el ropero completo son otros 13 a 15 días de un maestro.

Falta contrastarlo con personas: un robot no se distrae, no se cansa y tampoco mejora con los días.

## 3. Pipeline Gráfico Fotorrealista

### Materiales

Todo es PBR metálico-rugoso con albedo, normal y ORM (oclusión en R, rugosidad en G, metálico en B). El acero, el asfalto, la banqueta, la pared y la tela usan materiales CC0 de ambientCG; carne, trompo, tortilla, salsa, madera, lona y lámina son procedurales. Catorce shaders propios:

| Shader | Qué resuelve |
|---|---|
| `carne_grasa` | Cocción progresiva y película de grasa, un estado distinto por trozo |
| `manteca` | Aceite con espuma y burbujas alrededor de cada tanda |
| `trompo` | Doce caras con dorado independiente y merma de volumen |
| `tortilla` | Cruda, moteada y quemada |
| `vapor` | Humo suave que cambia con la humedad y la lluvia |
| `asfalto_mojado` | Charcos que reflejan la luz del poste |
| `lluvia` | Gotas por GPU, sin partículas de CPU |
| `cortina`, `lumbre` y `brillo` | La pantalla de carga: fondo desenfocado con humo y chispas, el quemador que marca el avance y el reflejo que cruza las letras |
| `equipo` | Lo comprado: una sola malla y una sola textura para todo; el color de vértice trae rugosidad, metal, luz propia y si parpadea |
| `punto` y `refresco` | Los aros de tres colores, y el vidrio con su etiqueta |
| `plastico` | El plástico de la vaporera: pliegues con brillo, gotas y cómo se pela al destapar |

**Carne picada.** En las fotos no hay cubitos iguales: hay migajas y trozos de hasta centímetro y medio, revueltos con hebras desgarradas, gordito claro y orillas tostadas. Aquí son dos mallas, `Trozo` y `Hebra`, y cada carne tiene su mezcla en `CUT` (`view/puesto_view.gd`): el pastor es casi pura hebra; la longaniza, casi puro trozo. La carne al vapor va aparte: `Cabeza` y `Lengua` son los pedazos enteros de la charola y `Maciza`, los cubos gruesos en que quedan al picarlos. Llevan menos brillo que la frita, porque no traen manteca, y se dibujan menos pero más grandes.

Se escriben en Godot Shading Language, el dialecto de GLSL ES 3.0 que Godot compila a SPIR-V para Vulkan. Un `.glsl` suelto no funciona como material en Godot.

### `shaders/carne_grasa.gdshader` completo

```glsl
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Carne en manteca: cruda -> suave -> dorada -> carbón, con película de grasa caliente.
// Un solo material para tripa, suadero, longaniza, cabeza, lengua y pastor picado: cada
// trozo es una instancia de MultiMesh y trae su estado en INSTANCE_CUSTOM:
//   x = cocción 0..1   y = grasa 0..1   z = índice de carne / 8   w = semilla
// Lenguaje: Godot Shading Language (dialecto de GLSL ES 3.0 que Godot compila a SPIR-V).

const int CARNES = 6;   // 0 tripa, 1 suadero, 2 longaniza, 3 cabeza, 4 lengua, 5 pastor

uniform vec3 color_crudo[CARNES] : source_color;
uniform vec3 color_suave[CARNES] : source_color;
uniform vec3 color_dorado[CARNES] : source_color;
uniform vec3 color_gordo[CARNES] : source_color;      // la grasita y el nervio: claros, casi translúcidos
uniform vec3 color_carbon : source_color = vec3(0.020, 0.015, 0.012);
uniform sampler2D tex_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_orm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float relieve : hint_range(0.0, 2.0) = 1.0;
uniform float burbujeo : hint_range(0.0, 1.0) = 0.0;   // lo sube la temperatura de la manteca

varying flat vec4 v_estado;
varying flat float v_lote;

void vertex() {
	v_estado = INSTANCE_CUSTOM;
	v_lote = fract(INSTANCE_CUSTOM.w * 7.31);
	// La carne se encoge y se enrosca al dorarse; el carbón ya no brinca en la manteca.
	float encoge = 1.0 - 0.16 * smoothstep(0.35, 1.0, v_estado.x);
	VERTEX *= encoge;
	float brinca = burbujeo * v_estado.y * (1.0 - smoothstep(0.75, 1.0, v_estado.x));
	VERTEX.y += brinca * 0.0011 * sin(TIME * 31.0 + v_estado.w * 57.0);
}

void fragment() {
	float coccion = v_estado.x;
	float grasa = v_estado.y;
	int k = int(v_estado.z * 8.0 + 0.5);
	vec2 uv = UV + v_estado.w * vec2(3.7, 5.3);
	vec3 det = texture(tex_albedo, uv).rgb;
	vec3 orm = texture(tex_orm, uv).rgb;

	// Las crestas se doran antes que los valles: el dorado avanza desigual, no como tinte.
	float cresta = det.g * 0.65 + orm.r * 0.35;
	float orilla = 1.0 - COLOR.r;                              // punta o filo del trozo picado: se tuesta primero
	float local = clamp(coccion + ((cresta - 0.62) * 0.34 + orilla * 0.10) * smoothstep(0.05, 0.5, coccion), 0.0, 1.0);
	vec3 base = mix(color_crudo[k], color_suave[k], smoothstep(0.05, 0.36, local));
	base = mix(base, color_dorado[k], smoothstep(0.40, 0.68, local));
	float carbon = smoothstep(0.76, 0.98, local);
	base = mix(base, color_carbon, carbon);
	// Ningún pedazo es igual a otro: unos más grasos, otros más tostados.
	base = mix(base, color_suave[k] * 1.12, 0.65 * smoothstep(0.45, 0.80, v_lote) * COLOR.r * (1.0 - carbon));
	bool vapor = k == 3 || k == 4;                              // al vapor no hay costra: más lisa y más gordito
	float gordo = smoothstep(k == 3 ? 0.55 : 0.80, k == 3 ? 0.70 : 0.90, v_lote) * smoothstep(0.30, 0.50, coccion) * (1.0 - carbon);
	base = mix(base, color_gordo[k], gordo * mix(0.35, 0.80, COLOR.r));
	base *= mix(1.0, 0.42, orilla * smoothstep(0.35, 0.60, coccion));
	ALBEDO = base * mix(vapor ? 0.80 : 0.55, vapor ? 1.12 : 1.25, det.g) * mix(0.66, 1.18, fract(v_estado.w * 3.17));

	// Curva de rugosidad pedida por diseño: 0.22 manteca -> 0.35 dorado -> 0.85 carbón.
	float rug = mix(0.58, 0.22, smoothstep(0.02, 0.30, coccion));
	rug = mix(rug, 0.35, smoothstep(0.42, 0.66, local));
	rug = mix(rug, 0.85, carbon);
	rug = mix(mix(0.60, rug, 0.55), rug, grasa);              // sin grasa pierde el brillo
	ROUGHNESS = clamp(rug + (orm.g - 0.55) * 0.22, 0.06, 1.0);
	SPECULAR = mix(0.45, 0.72, grasa * (1.0 - carbon));       // IOR de la grasa, ~1.46
	METALLIC = 0.0;
	AO = orm.r;

	NORMAL_MAP = texture(tex_normal, uv).rgb;
	// La película de grasa rellena el relieve; lo crujiente lo devuelve con creces.
	NORMAL_MAP_DEPTH = relieve * mix(0.55, 1.45, smoothstep(0.40, 0.85, local)) * (vapor ? 0.40 : 1.0);

}
```

Curva de rugosidad: 0.22 en la manteca, 0.35 al dorar, 0.85 en carbón.

### Iluminación

- Foco cálido colgado (única luz omni con sombra) contra noche fría y luz de poste sobre banqueta mojada.
- Lumbre naranja del trompo, que parpadea con ruido y baja con la perilla.
- Una sonda de reflejos que se captura una vez. El renderer Mobile no tiene SSR: los charcos usan esa sonda más rugosidad.
- La cámara es la del taquero. Encuadra manos y torso; las caras casi no se ven detrás de los pedidos. En las tomas del inicio sí salen, con desenfoque y luz cálida.
- **Gente.** Un taquero, cinco clientes y una pareja de policías con esqueleto, ropa y animación: esperan recargados en la barra, comen con el taco en la mano y el taquero pica en el tronco. Los clientes llegan caminando por la banqueta (el pie de apoyo no patina), saludan, miran a la calle, se desesperan si te tardas, sacan el billete y, según cómo les fue, se despiden o reniegan antes de voltearse e irse y ceden el paso. `tools/blender/build_people.py` los arma y `view/person.gd` los anima.
- **Caras** (`tools/blender/caras.py`). Cada quien tiene sus facciones, su tono y su gesto de reposo: el godín trae lentes, el taxista y el policía bigote, la vecina y la antrera aretes y labios pintados, el antrero barba de unos días. La cara ocupa la mitad del lienzo de piel, el doble que antes, sin gastar más memoria. Encima de la foto se pinta según la forma de cada cabeza: sombra de cuencas, nariz y labios, chapas, barba, cejas, lunares y la orilla del pelo. Se mueven con cuatro gestos (`parpadea`, `feliz`, `molesto` y `abre`): saludan y se van sonriendo, fruncen la cara si te tardas y mastican. `tests/people.gd` los revisa uno por uno.
- **Coche de enfrente** (`tools/blender/build_coche.py`). Un sedán noventero de los que hay en cada cuadra (medidas reales: 4.21 x 1.66 m, 2.43 entre ejes), medio tuneado: bajado, rines de cinco rayos dobles, cofre negro con toma de aire, alerón, faros con aro de luz, vinil, escape de bote, neón morado y «El Consentido» en el parabrisas. Sin marca ni escudo. Todo va en un material de 2048 x 1024; con el resplandor del neón son dos dibujos, tres menos que el sedán anterior. Lo alumbran dos faroles que no tocan el puesto.

### Presupuesto

| Concepto | Límite | Medido |
|---|---|---|
| Draw calls por cuadro | 120 | **107** en la toma más cargada, 111 en el turno, 117 con la banda encima, 117 con gente llegando y yéndose, 111 al fin del día |
| Triángulos por cuadro, con pasadas de sombra | 300 000 | **291 165** en la toma más cargada, 290 175 con gente llegando y yéndose, 280 515 al fin del día |
| Memoria de texturas | 120 MB | **117 MB** al fin del día, 112 MB en el turno |
| Memoria de video total | 200 MB | **124.3 MB** (medido en la 0.5) |
| Cuadros por segundo | 60 | **Sin medir en teléfono** |

Medido en Godot 4.7.2 con el renderer Mobile a 1600x720, con todo comprado, la ropa más cara y cuatro clientes, sobre un Vulkan por software. `tests/budget.gd` mide el turno y cada toma del inicio y falla si alguna se pasa. Los draw calls son de la escena 3D con sombras; el probador de ropa es otro visor chico, aparte de esta cuenta; la interfaz 2D suma unos 29 en el inicio y hasta 126 en el turno; en la Fiesta, con papel picado y focos, llega a unos 280. Conteos y memoria son válidos ahí; los FPS no, y hay que medirlos en un Snapdragon.

- **Instanciado:** carne, cebolla, cilantro, tortillas, piña y limón son `MultiMesh`: cada tipo cuesta un solo draw call aunque haya mil pedazos.
- **LOD:** los genera el importador de Godot; la gente usa `lod_bias` 0.35 (la cara y el pelo, 0.55) y solo la ropa echa sombra. Los trastes chicos de la mesa no se dibujan desde la calle.
- **Texturas:** ASTC 4x4 (8 bpp) en lo que se ve de cerca: carne, trompo, tortilla, madera y salsa. ETC2 en el entorno. **Godot no exporta ASTC 6x6**, solo 4x4 y 8x8; ETC2 RGB (4 bpp) queda casi igual de ligero que 6x6 (3.56 bpp).
- **Niveles de gráficos** (`scenes/calidad.gd`). Lo medido arriba es «Máximo». El juego lee el nombre del chip de gráficos y la memoria para recomendar uno; nada de eso sale del teléfono.

  | Nivel | Líneas del 3D | Suavizado | Sombras | Resplandor y vapor | Pedacitos de comida | Se ofrece en |
  |---|---|---|---|---|---|---|
  | Mínimo | 540 | No | No | No | 55 % | Todos |
  | Medio | 810 | 2x | 1024, duras | Sí | 80 % | Todos |
  | Máximo | 1080 | 2x | 2048, suaves | Sí | 100 % | Todos |
  | Ultra | 1440 | 4x | 4096, más suaves | Sí | 100 % | Teléfonos fuertes, como Adreno 660 o 730 en adelante, Mali-G710 en adelante |

  30 y 60 cuadros salen en todos; 90 y 120, solo en teléfonos fuertes con pantalla que los dé. Mínimo dibuja 66 mil triángulos en el mismo turno en que Máximo dibuja 236 mil. Ultra usa unos 50 MB más de memoria por las sombras.
- **Ritmo estable:** en «Automático», `scenes/ritmo.gd` baja la resolución interna a 85, 72 y 60 % si el cuadro no llega. Quien escoge un nivel a mano lo recibe tal cual. La interfaz sigue nítida.
- **Batería.** Lo que se ve al jugar es lo mismo; lo que se quitó es trabajo que nadie veía:

  | Medido con `tests/gasto.gd` | 0.15.0 | 0.15.1 |
  |---|---|---|
  | Procesador por cuadro, en el turno | 5.6 ms | 1.7 ms |
  | Procesador por cuadro, en el inicio | 3.7 ms | 0.7 ms |
  | Procesador por cuadro, en la tienda | 2.9 ms | 0.1 ms |
  | Tirón al repasar la comida, 12 veces por segundo | 12.1 ms | 0.4 ms |
  | Sombras rehechas de cada 60 cuadros, con todo comprado | 60 | 24 |
  | Cuadros dibujados de cada 60, en pausa | 60 | 2 |
  | Cuadros dibujados de cada 60, en la tienda | 60, con el puesto atrás | 2 a 30, sin el puesto |

  1. La comida se arma por pedazos (un taco, un montón, una charola) y cada uno se rehace solo si cambió (`PuestoView._block`). `tests/follow.gd` compara la mesa contra una armada de cero durante todo un turno.
  2. Las sombras se guardan mientras nada se mueva. Antes las repetía en cada cuadro lo que se anima solo (la carne que brinca, la manteca, el machete), así que ahora su sombra la echa un gemelo quieto que no se ve; el del trompo gira 12 veces por segundo.
  3. Las pistas y la lista se repasan diez veces por segundo y en cuanto tocas algo, y el marcador se vuelve a escribir solo si dice otra cosa.
  4. `scenes/ahorro.gd`: la tienda tapa todo, así que atrás ni se dibuja ni se mueve el puesto. En la pausa se dibuja cuando tocas la pantalla.
  5. La pantalla se queda prendida mientras atiendes. En los menús, en la pausa o tras 90 s sin tocar nada, se apaga cuando diga el teléfono.

  Son medidas en una computadora: sirven para comparar, no para saber cuántas horas dura la pila. Eso hay que medirlo en un teléfono. Quien quiera más, en Opciones están 30 cuadros por segundo y los niveles más ligeros.
- **Carga sin pausas.** El hilo que dibuja nunca espera al disco ni a la tarjeta gráfica, en este orden:
  1. `surtido.gd` lee modelos, texturas, shaders y la ropa que trae puesta el taquero en otros hilos, de a 2 a 4 archivos, durante la entrada del rótulo.
  2. Los materiales se crean de a tres por cuadro (`MaterialLib.mix()`), y la calidad de gráficos se fija antes de armar: si cambia después, todo se compila otra vez.
  3. El puesto se arma por pasos, uno por cuadro. Entre paso y paso `fila.gd` espera a que se vacíe la fila de compilación del motor: dibujar algo que sigue formado congela la imagen.
  4. `precalienta.gd` enseña un puesto lleno de a un material por cuadro. Luego pasan dos vueltas por todas las tomas y una más a la resolución de verdad. Al salir todo se repite el reflejo de la calle: si se queda el primero, el acero refleja una calle vacía.
- **Shaders ya hechos en el APK.** El exportador (Shader Baker) solo ve lo que está en una escena, y aquí los materiales se crean con código: por eso existe `assets/materiales.tscn`, que hace `tools/hornear.gd`. Hay que correrlo al agregar un material. `check_apk.sh` avisa si faltan.

| Recién instalado, en una computadora sin tarjeta gráfica | 0.14.0 | 0.14.1 |
|---|---|---|
| Lo más que se congela la imagen | 13.9 s | 1.3 a 1.9 s |
| Lo más que se queda quieta la barra | 10.6 s | 2.5 s |
| Tiempo total | 42 s | 59 s |
| Sin dibujar: lo más que se congela | 327 ms | 36 ms |
| Sin dibujar: lo más que se queda quieta la barra | 1.7 s | 0.5 s |
| Sin dibujar: tiempo total | 7.8 s | 7.1 s |
| Shaders del puesto que ya vienen en el APK | 0 de 22 | 22 de 22 |

  Son medidas de `tests/tirones.gd`. El total sube cuando dibuja el procesador porque ahora salen 310 cuadros y no 106, y ahí cada uno tarda unos 190 ms; en un teléfono un cuadro tarda 16. Falta verlo en teléfono.

### `export_presets.cfg`

```ini
[preset.0]

name="Android"
platform="Android"
runnable=true
advanced_options=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="data/*.json"
exclude_filter="tests/*, tools/*, docs/*"
export_path="build/tacos-el-paisa.apk"
patches=PackedStringArray()
encryption_include_filters=""
encryption_exclude_filters=""
seed=0
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.0.options]

custom_template/debug=""
custom_template/release=""
gradle_build/use_gradle_build=true
gradle_build/gradle_build_directory="res://android"
gradle_build/android_source_template=""
gradle_build/compress_native_libraries=false
gradle_build/export_format=0
gradle_build/min_sdk="31"
gradle_build/target_sdk="35"
architectures/armeabi-v7a=false
architectures/arm64-v8a=true
architectures/x86=false
architectures/x86_64=false
version/code=26
version/name="0.17.0"
package/unique_name="mx.barrio.laultimaynosvamos"
package/name="Tacos el Paisa"
package/signed=true
package/app_category=2
package/retain_data_on_uninstall=false
package/exclude_from_recents=false
package/show_in_android_tv=false
package/show_in_app_library=true
package/show_as_launcher_app=false
launcher_icons/main_192x192="res://assets/icon/icon_192.png"
launcher_icons/adaptive_foreground_432x432="res://assets/icon/adaptive_fg_432.png"
launcher_icons/adaptive_background_432x432="res://assets/icon/adaptive_bg_432.png"
graphics/opengl_debug=false
shader_baker/enabled=true
xr_features/xr_mode=0
gesture/swipe_to_dismiss=false
screen/immersive_mode=true
screen/edge_to_edge=false
screen/support_small=false
screen/support_normal=true
screen/support_large=true
screen/support_xlarge=true
user_data_backup/allow=false
command_line/extra_args=""
apk_expansion/enable=false
permissions/custom_permissions=PackedStringArray()
permissions/internet=false
permissions/vibrate=true
```

La firma de publicación se pasa por variables de entorno (`GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER`, `_PASSWORD`) y nunca va al repositorio.

**Sobre `targetSdk 35`:** es lo pedido y sirve para instalar el APK directo. Desde el 31 de agosto de 2026 [Google Play exige API 36](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en) a las apps nuevas; para publicar hay que cambiar esa línea a `"36"` y volver a probar. Las bibliotecas ya cumplen con [páginas de 16 KB](https://developer.android.com/guide/practices/page-sizes).

## 4. Arquitectura del Proyecto en Godot 4.3+

La cocina es una simulación pura (`core/`, sin nodos). La vista, el tacto, los bots y las pruebas usan las mismas funciones, así que lo que se prueba es lo que se juega.

```text
taqueria-cdmx/
├── project.godot               Vulkan Mobile, 1600x720 expandible, horizontal
├── export_presets.cfg          Android 12+, arm64-v8a, Gradle
├── data/                       meats, levels, archetypes, events, upgrades, insumos, canciones, atuendos, calendario, idiomas, habla (JSON)
├── core/                       Simulación sin nodos
│   ├── shift.gd                Turno: llegadas, entregas, combo, Fiesta, la banda, estrellas
│   ├── practice.gd             Tutorial: tres clientes sin reloj, que ya pagan, y la primera compra
│   ├── costs.gd                Lo que cuesta cada ración, según data/insumos.json
│   ├── kitchen.gd              Choricera, tronco, comal, platos
│   ├── cook_model.gd           Fases y ventanas de cocción
│   ├── punto.gd                Amarillo, verde y rojo: lo que valen
│   ├── trompo.gd  vaporera.gd  chop_pile.gd  meat_piece.gd
│   ├── order.gd                Pedido y contrato JSON
│   ├── order_generator.gd      Pedidos al azar
│   ├── habla.gd                Cómo se pide de viva voz en cada idioma
│   ├── idioma.gd               Los cinco idiomas y sus letras
│   ├── taco_queue.gd           Los tacos que siguen y a dónde va cada toque
│   ├── order_evaluator.gd      Compara plato contra pedido
│   ├── customer.gd             Paciencia y memoria
│   └── career.gd               Dinero, fama, estrellas, récords, lo que ya tiene el puesto, ropa, canciones, guardado
├── view/                       puesto_view, layout, swarm, material_lib, touch_input, person, equipo, cinema
├── ui/                         hud, score_bar, juice (monedas y letreros), loading_screen, rotulo, language_screen, title, ending, cartulina, next_list, bubble, coach, overlay, punto_rings, lesson_card, options_screen, shop, carousel, buy_lesson, dressing_room, estreno, upgrade_icon, result
├── autoload/                   ajustes.gd (opciones guardadas), sfx.gd (mezcla diegética y música)
├── scenes/                     boot.tscn (arranque), main.tscn, puesto.tscn, surtido.gd, fila.gd y precalienta.gd (carga sin pausas), ritmo.gd, ahorro.gd (batería), calidad.gd
├── shaders/                    15 .gdshader
├── assets/                     models, textures, ui, audio, music, fonts, icon, materiales.tscn (solo para el exportador)
├── tools/                      Generadores: Blender (puesto y gente), texturas, letreros, audio, materiales para el exportador
└── tests/                      unit, idiomas, cabe, touch, zones, guide, menu, follow, people, boot, balance, budget, gasto, seen, tirones, capturas, check_apk.sh
```

```text
Main (Node, main.gd)
├── Puesto (Node3D, puesto_view.gd)
│   ├── Ambiente (WorldEnvironment)
│   ├── Camera (Camera3D)
│   ├── Cinema (Camera3D del inicio)
│   ├── Luces: Foco, LumbreTrompo, LuzCliente, Arbotante, Contraluz
│   ├── ReflejoCalle (ReflectionProbe)
│   └── Enjambres MultiMesh: Trozo, Hebra, Suadero, Tripa, Longaniza, Tortilla, Cebolla…
├── Tacto (Node, touch_input.gd)
└── Capa (CanvasLayer)
    ├── Hud, Mejoras, Resultado, Inicio, Idiomas
    └── Cortina (pantalla de carga; atrás se compilan los shaders)
```

### Gestor de pedidos (`core/shift.gd`, extracto)

```gdscript
func deliver(plate_i: int, c: Customer) -> Dictionary:
	var plate := kitchen.plates[plate_i]
	if c.phase != Customer.Phase.WAITING or plate.tacos.is_empty():
		return {}
	var res := OrderEvaluator.evaluate(c.order, plate)
	var base := 0
	var drinks := 0
	var cost := 0.0
	for spec: Order.Item in res["accepted"]:
		c.order.pending.erase(spec)
		career.learn(spec.meat)
		base += Order.price_of(spec.meat)
		c.eaten += 1
	served += (res["accepted"] as Array).size()
	for t: Taco in (res["rejected"] as Array) + (res["unasked"] as Array):
		spill(Costs.taco(t), "Taco devuelto")
	for t in plate.tacos:
		if t not in res["rejected"] and t not in res["unasked"]:
			c.judged += 1
			c.green += t.punto()
			c.lean += t.lean()
			judged += 1
			green += t.punto()
			cost += _spend("carne", Costs.meat(t.meat)) + _spend("tortillas", Costs.tortilla(t.tortilla == "con_copia")) + _spend("verdura", Costs.toppings(t)) + _spend("gas", Costs.each("gas"))
	# Lo que ya se le dio no se vuelve a pedir; el refresco se cobra al entregarlo.
	kitchen.return_drinks(plate_i, c.order.extras)
	for x in plate.extras:
		cost += _spend("refrescos", Costs.each("refresco")) if x in Db.DRINKS else _spend("verdura", Costs.each(x))
		if x in c.order.extras:
			c.order.extras.erase(x)
			if x in Db.DRINKS:
				c.drinks += 1
				drinks_sold += 1
				drinks += Db.DRINK_PRICE
	c.tip_mult *= res["tip_mult"]
	if res["breaks_streak"]:
		c.flawless = false
	for q: String in res["quotes"]:
		spoke.emit(c, q)
	plate.clear()
	var done := c.order.pending.is_empty()
	var fast := done and c.flawless and c.patience > c.patience_max * FAST
	if done and c.flawless:
		perfects += 1
		_set_streak(streak + 1)      # primero sube el combo: este pedido ya lo cobra
	if base + drinks > 0:
		cost += _spend("platos", Costs.each("plato"))
		taco_sales += base
		drink_sales += drinks
		c.paid += base + drinks
		paid.emit(c, base + drinks, cost)
	if done:
		_tip(c, fast)
		_rate(100.0 * c.point() * (1.0 if c.flawless else FAME_FAULT))
		if (res["quotes"] as Array).is_empty():
			_praise(c)
	_check_stars()
	if res["breaks_streak"]:
		_drop_combo()
	if done:
		c.phase = Customer.Phase.EATING
		c.eat_left = EAT_SEC
		_fill_party((0.13 if c.flawless else 0.06) + (0.05 if fast else 0.0))
	else:
		c.patience = minf(c.patience + 3.0 * (res["accepted"] as Array).size(), c.patience_max)
	return res
```

### Memoria del cliente (`core/customer.gd`)

```gdscript
class_name Customer
extends RefCounted
## Cliente parado en la barra: paciencia, memoria del pedido y lo que va pagando.

enum Phase { WAITING, EATING, PAYING, GONE }

const REPEAT_COST := 5.0   ## segundos de paciencia que cuesta «¿de qué me dijo, joven?»
const PAY_SEC := 1.3       ## saca el billete, deja la propina y se va solo

var archetype := ""
var data := {}
var order: Order
var phase := Phase.WAITING
var patience := 60.0
var patience_max := 60.0
var heard_ago := 0.0       ## segundos desde que dijo (o repitió) el pedido
var eat_left := 0.0
var pay_left := 0.0
var seat := 0
var paid := 0              ## lo que ya pagó: de aquí sale la propina
var eaten := 0
var drinks := 0
var tip_mult := 1.0
var judged := 0            ## tacos calificados por su punto
var green := 0.0           ## y cuántos iban en verde
var lean := 0.0            ## de qué lado fallaron los demás: medio crudos o pasados
var flawless := true
var rain := false

func _init(p_arch: String, p_order: Order, p_seat: int, patience_mult: float) -> void:
	archetype = p_arch
	data = Db.archetypes[p_arch]
	order = p_order
	seat = p_seat
	# Quien pide siete tacos sabe que se va a tardar más que quien pide uno.
	patience_max = (float(data["paciencia"]) + 7.0 * order.taco_count()) * patience_mult
	patience = patience_max

## Qué tan en su punto le llegó todo, de 0 a 1.
func point() -> float:
	return green / judged if judged > 0 else 1.0

## Qué tan legible está el pedido: 1 completo, 0 ya se te fue de la cabeza.
func memory_alpha() -> float:
	if order.memory_fade_sec <= 0.0:
		return 1.0
	return clampf(1.0 - (heard_ago - order.memory_fade_sec) / 0.8, 0.0, 1.0)

func repeat_order() -> void:
	heard_ago = 0.0
	patience -= REPEAT_COST

## `happy`: en la Fiesta nadie se desespera.
func tick(dt: float, happy := false) -> void:
	heard_ago += dt
	match phase:
		Phase.WAITING:
			if not happy:
				patience -= dt
		Phase.EATING:
			eat_left -= dt
			if eat_left <= 0.0:
				phase = Phase.PAYING
				pay_left = PAY_SEC
		Phase.PAYING:
			pay_left -= dt
```

### Contrato de un pedido

```json
{
  "order_id": "ORD_ANTRO_07",
  "archetype": "antrero",
  "dialogue_cdmx": "¡Qué onda, jefe!, échame dos de tripa bien dorada con todo y un campechano con pura cebolla. Y limones.",
  "memory_fade_sec": 4.0,
  "items": [
    {"meat": "tripa", "qty": 2, "cook_state_required": "bien_dorada", "cook_window_sec": [14.0, 18.5], "tortilla": "sencilla", "toppings": ["cebolla", "cilantro"]},
    {"meat": "campechano", "qty": 1, "cook_state_required": "jugoso_sellado", "ratio_suadero_longaniza": [0.5, 0.5], "tortilla": "sencilla", "toppings": ["cebolla"]}
  ],
  "extras": ["limon"]
}
```

### Sonido

El chisporroteo son tres capas que se mezclan con la cocción real: grave cuando está cruda, agudo y crujiente (`sizzle_high_pitch_crisp`) mientras está en verde, y áspero desde que entra a lo rojo. Los audios actuales son sintéticos y las frases chilangas salen en texto; faltan las grabaciones.

**Dinero.** Cada cobro suena más agudo según el combo, así que se oye cómo vas subiendo. La Fiesta empieza con el grito «¡Es hora de la fiesta!»; al acabar entran las trompetas y la música sube y se acelera 7 %. Con la banda suenan tambora y trompeta, y se oye el murmullo de una taquería llena, un poco abajo de la canción. El grito y el murmullo los dio el autor del juego (`tools/grabados.py` los limpia y empareja). **Nada de voces hechas con código**: sonaban a fantasma.

**Música.** Siete canciones del autor del juego: *El sazón de la esquina*, *Noche en San Felipe*, *Fiesta en la esquina*, *Sabor del comal*, *Fuego en el asfalto*, *Sabor y herencia* y *Odore Tomodachi*. Las dos primeras vienen con el puesto y las otras cinco se compran. Suenan revueltas (`Sfx.shuffled`): al abrir el juego, al empezar cada día y al terminar una canción se saca otra al azar de las que ya son tuyas, y no se repite ninguna hasta que sonaron todas. Están emparejadas a −16 LUFS y suenan por debajo de la manteca, que es la que avisa cuándo sacar la carne. Se apagan en el inicio o en la pausa y el ajuste se guarda.

## 5. Reporte del Árbitro Adversarial

| Falla encontrada | Corrección |
|---|---|
| **Cultura.** La piña aparecía enterrada en la base del trompo, no arriba | Corregida la posición; ahora corona el trompo, con penacho, y también es el icono de la app |
| **Trampa económica.** Dejar esperando a quien pagó con $500 te dejaba el billete completo | Si se harta, recoge su billete y no paga. Hay prueba automática |
| **Dificultad injusta.** El trompo se quemaba solo en 20 s y no había forma de limpiarlo | La cara dorada aguanta, hay perilla de lumbre y un tajo sin tortilla quita lo quemado |
| **Avance imposible.** Desde el día 6 hasta el jugador experto perdía dinero y fama | Demanda por antojo real (pastor y suadero mandan), ajuste de merma, llegadas y fama. El experto pasó de perder dinero casi todos los días desde el 6, con fama en 0, a no quebrar en 20 carreras y promediar 296 de fama |
| **Sin salida.** Si se acababa una carne, el cliente se iba furioso sin que pudieras avisar | Botón «Ya no hay, joven» |
| **Realismo.** La carne picada parecía frijoles | Trozos con caras de cuchillo y tono distinto por pedazo |
| **Realismo.** Materiales negros mientras compilaban los shaders | Cortina con el puesto lleno y precompilado al exportar |
| **Android.** El APK aceptaba teléfonos sin Vulkan y caía a OpenGL | Vulkan obligatorio en el manifiesto y sin respaldo a GLES |
| **Android.** En 16:9 se cortaban el trompo y el cilantro | La cámara fija el ancho del puesto y gana altura hacia el mostrador |
| **Memoria.** 443 MB de video | 114 MB con texturas comprimidas y una sola sonda |
| **Retención.** Cerrar la app deshacía un mal turno | La compra se guarda al abrir: pierdes el turno, no el mandado |
| **Curva de entrada.** No había tutorial y el cobro a mano estorbaba más de lo que divertía | Práctica guiada, lección por cada carne nueva y cobro de un toque |
| **Manos.** Un arrastre de menos de 0.16 s se ignoraba y había que atinarle a una tortilla de 5 cm | Un toque saca y sirve la carne; el arrastre acepta cualquier velocidad |
| **Complicado.** Había que recordar gestos distintos y adivinar el siguiente | Todo con toques y tres puntos numerados. Un robot que solo toca el punto 1 termina los seis días |
| **Atorado.** Sin tortillas, el cliente esperaba para siempre un taco imposible | «Ya no hay» también aplica a tortillas, y una sencilla saca del apuro |
| **Promesa falsa.** El Chalán decía vender refrescos y no existían | Hay tres sabores y él los sirve |
| **Contabilidad.** Mandado, renta, merma, cambio y préstamos frenaban la diversión, y el primer cliente llegaba tras tres pantallas | Cobro al instante, combo, Fiesta y estrellas. Un toque y ya hay cliente |
| **Sin reto.** El día 1 alcanzaba para cuatro mejoras y fallar no dolía | Se gana 60 % menos, las tortillas se queman y regarla cuesta |
| **Ayuda tramposa.** Los puntos mandaban a calentar tortillas y luego las dejaban quemarse | La tortilla que se pasa es ahora el punto 1 |
| **Atorado.** Con ingredientes sin límite, la vaporera abierta se secaba y ya no salía nada bueno | Se tapa sola antes de resecar la carne |
| **Realismo.** La cabeza estaba en una olla con tapa y la carne picada eran cubitos iguales | Charola con plástico y mezcla de trozos, hebras y gordito, comparadas con fotos |
| **Desperdicio.** Un toque sacaba siempre una tortilla aunque nadie la pidiera, y luego se cobraba quemada | Sale justo lo que lleva el pedido |
| **Primera impresión.** La carga era un título quieto sobre negro, y salía hasta que ya se había leído casi todo el juego | Escena de arranque ligera, rótulo animado y quemador que marca el avance real |
| **Carga que parecía trabada.** A la mitad se leía y compilaba todo el puesto de un jalón: la imagen y la barra se quedaban congeladas | Otros hilos leen, el puesto sale de a poquito y la barra siempre se mueve |
| **Tacto.** Cada cosa tenía su círculo fijo y ganaba el primero de una lista: entre dos vecinas se agarraba la equivocada o ninguna, y un pulgar que rodaba 3 mm ya no contaba como toque | Se agarra lo más cercano, con zonas de 7 mm o más, medidas por una prueba |
| **Realismo.** La cabeza y la lengua eran migajas redondas y brillosas: parecían tripa | Pedazos grandes y macizos, con fibra y sin barniz |
| **Primera vez.** «Empezar de cero» se saltaba el tutorial, y Android podía regresar una partida vieja al reinstalar | De cero es de cero, y la partida ya no se respalda en la nube |
| **Dinero sin sentido.** Tacos a $22 que con combo valían $110, y mejoras de cien mil pesos | Precio fijo, insumos a precio de CDMX y corte de caja que cuadra peso por peso en las pruebas |
| **Punto sin premio.** Sacar la carne al primer segundo de lo verde o al último valía igual, y la tortilla solo avisaba al quemarse | Tres colores para las dos, que mueven la propina y una fama que se guarda |
| **Dinero sin fin.** La vuelta extra multiplicaba el bote y repetir días daba para comprar todo en una semana | El día se acaba y ya. El equipo va por niveles y lo grande pide estrellas, que solo salen de abrir días |
| **Todos con la misma cara.** Mismo gesto, ojos rojizos, cejas de enojo y la malla recortada justo en la cabeza | Facciones, tono y arreglo de cada quien, y caras que parpadean, sonríen, se enojan y mastican |
| **Coche de relleno.** Una caja guinda con letrero de taxi | Sedán noventero medio tuneado, con su propia toma en el inicio |
| **Mejoras escondidas.** Cabían cinco tarjetas exactas y nada decía que había más a la derecha | La siguiente se asoma, y una flecha dice cuántas faltan |
| **Compras que no se veían.** La cartulina era un cartoncito oscuro en una orilla y el tanque quedaba atrás del mostrador | Cada nivel es una pieza que se reconoce, la cámara te la enseña al comprarla y una prueba cuenta cuánto cambia la pantalla |
| **Música repetida.** Siempre abría la misma canción y las demás casi no salían | Baraja: suenan todas antes de repetir |
| **Canción regalada.** En la tienda se oía completa sin comprarla, y entonces para qué comprarla | Muestra de 12 segundos y, al terminar, la invitación a comprarla |
| **Batería.** El puesto se rearmaba 12 veces por segundo y se dibujaba completo hasta detrás de la tienda y en la pausa | Solo se rehace y se dibuja lo que cambia |
| **Voces que espantaban.** Al juntarse la gente sonaban voces sintéticas, el aviso era un chiflido que resbalaba y la calle murmuraba | Murmullo de una taquería llena, tambora y trompeta; la calle es solo tráfico |
| **Todo desde el principio.** El puesto salía completo el día 1 y crecer no se notaba | Empieza con dos charolas; cada compra aparece en el mostrador |
| **Sin meta.** Se abrían días para siempre, casi iguales, y comprar era opcional | Diez etapas con candado, cada una con su accesorio, sus estrellas y su reto, y un final con el puesto completo |
| **Genérico.** El inicio era una lista de botones sobre fondo oscuro y los clientes no tenían cara | Tomas del puesto vivo con gente de verdad, rótulo pintado y cartulinas colgadas |

## 6. Hoja de Ruta hacia el APK (Vertical Slice)

Hecho:

1. Simulación completa con pruebas y bots de dificultad.
2. Puesto 3D, ocho shaders e instanciado dentro del presupuesto.
3. Tacto, combo, Fiesta, eventos, estrellas, mejoras y guardado. Una prueba juega el día 1 entero con toques.
4. APK firmado para Android 12+, verificado con `tests/check_apk.sh`.

Falta, en este orden:

1. **Teléfono real.** Instalar en un Snapdragon 7 y uno 8. Medir 20 minutos con AGI o Perfetto. Aprobado: 60 FPS sostenidos y percentil 99 bajo 20 ms.
2. **Sensación del tacto.** Diez personas que no conozcan el juego. Aprobado: 8 terminan el día 1 sin ayuda y 6 quieren jugar el día 2.
3. **Taquero de verdad.** Una sesión con un taquero y otra con clientes de banqueta para corregir léxico, tiempos y colores.
4. **Sonido grabado.** Choricera, machete y calle en campo; 40 frases con actores de la ciudad.
5. **Escaneos de comida.** Sustituir las texturas procedurales de carne, trompo, tortilla y salsa por fotogrametría propia. El acero, el asfalto, la banqueta, la pared y la tela ya usan materiales CC0 de ambientCG.
6. **Publicación.** `target_sdk="36"`, formato AAB, llave propia, ficha de Play y prueba cerrada.

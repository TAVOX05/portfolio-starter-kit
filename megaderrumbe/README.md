# Megaderrumbe

Juego 3D de demolición urbana. Corre sin internet, como APK de Android o como un solo archivo HTML.

## Jugar

- **Android (8.0 o superior):** copia `dist/megaderrumbe.apk` al teléfono, ábrelo y permite instalar apps de origen desconocido.
- **Computadora:** abre `dist/megaderrumbe.html` en Chrome, Edge o Firefox.

| Acción | Táctil | Teclado |
| --- | --- | --- |
| Conducir | Palanca izquierda | WASD o flechas |
| Cámara y puntería | Arrastrar a la derecha | Ratón |

En teclado: Espacio y E son las dos acciones de la máquina, Q lanza C4, F detona y Esc pausa.

### Cabina

El botón «Cabina» (tecla V) cambia a primera persona en cualquier momento y se queda guardado. Ahí cada palanca se mueve con el dedo:

| Máquina | Palancas | Teclado |
| --- | --- | --- |
| Todas | Orugas: un dedo mueve las dos y a los lados gira; con dos dedos, cada uno la suya | WASD |
| Bulldozer | Hoja: jala para subirla, un jalón rápido da el palazo. Turbo: se queda prendido | I y K, Espacio |
| Excavadora | Izquierda: giro y brazo. Derecha: pluma y cucharón. Pega según la velocidad real del cucharón | J y L, Y y H, I y K, U y O |
| Grúa | Izquierda: giro y cable. Bola: jala para tensarla y suelta | J y L, I y K, Espacio |

Arrastra fuera de las palancas para mirar alrededor. En Ajustes o en la pausa se pueden usar los mandos simples dentro de la cabina, o invertir la pluma.

Los botones de la vista exterior cambian según la máquina: turbo y palazo, golpe y barrido, o impulso y cable. La C4 se lanza y luego se detona.

## Modos

- **Contratos:** 30, en cinco zonas que se abren con estrellas. Cada contrato da una estrella por cumplirlo y dos por retos propios, que se pueden lograr en intentos distintos. Siempre hay dos abiertos por zona.
- **Experto:** al cumplir un contrato se abre su versión con menos tiempo, estructuras reforzadas, más daño a tu máquina y el doble de pago.
- **Maratón:** un edificio tras otro. Cada uno suma segundos, cada vez menos.
- **Contrarreloj** y **Caos libre**.

Demoler un objetivo repara parte del blindaje.

## Compilar

```sh
npm install
npm run build   # dist/megaderrumbe.html
npm test        # física y reglas de los contratos, sin gráficos
ANDROID_HOME=/ruta/al/sdk npm run apk   # requiere build-tools 35 y android-35
```

`node test/e2e.cjs` recorre el juego con toques reales y `node test/cabina.cjs` prueba la cabina; necesitan Playwright con Chromium.

`node test/bot.mjs dozer m1,n4 experto` juega contratos sin gráficos y reporta tiempo, blindaje y daños. Con `palancas` maneja como en la cabina. Sirve para ajustar la dificultad; corre `npm test` antes para compilar.

La primera compilación del APK crea `android/local.keystore`, que no se sube al repositorio. Si la firma cambia, desinstala la versión anterior antes de instalar la nueva.

## Código

- `src/sim.js`: estructuras, cargas, fractura y explosiones (Rapier).
- `src/buildings.js`, `src/patterns.js`: tipos de edificio y patrones de fractura.
- `src/machines.js`: bulldozer, excavadora, grúa y C4.
- `src/levers.js`, `src/cab.js`: palancas de la cabina y su interior.
- `src/textures.js`, `src/shade.js`, `src/post.js`: materiales, sombreado y postproceso.
- `src/view.js`, `src/models.js`: escena, partículas, luz y modelos.
- `src/missions.js`, `src/city.js`: contratos y trazado de la ciudad.
- `src/rules.js`: objetivos, condiciones de derrota, retos y modo Experto.
- `src/rival.js`: conductor automático de las máquinas rivales.

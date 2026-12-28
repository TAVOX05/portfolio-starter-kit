# Tacos el Paisa

Puesto de tacos de la Ciudad de México para Android 12+. Godot 4.7.2, renderer Mobile (Vulkan), GDScript.

![Inicio](docs/captura-inicio.png)

![Captura](docs/captura-puesto.png)

En español, inglés, náhuatl, japonés y chino simplificado.

El diseño completo está en [docs/GDD.md](docs/GDD.md).

## Jugar en la computadora

Abre `project.godot` con Godot 4.7.2 y presiona F5. El ratón hace de dedo.

## Exportar el APK

1. Instala JDK 17 y el SDK de Android (plataforma 36, build-tools 36.1.0) y pon sus rutas en *Editor > Configuración del editor > Exportar > Android*.
2. Descarga las plantillas: *Editor > Administrar plantillas de exportación*.
3. Define tu llave:

   ```bash
   export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=/ruta/llave.jks
   export GODOT_ANDROID_KEYSTORE_RELEASE_USER=alias
   export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=...
   ```

4. Exporta. Necesita pantalla (o `xvfb-run`) porque precompila los shaders en Vulkan:

   ```bash
   godot --path . --rendering-method mobile --editor --install-android-build-template \
         --export-release Android build/tacos-el-paisa.apk
   BUILD_TOOLS=$ANDROID_HOME/build-tools/36.1.0 tests/check_apk.sh build/tacos-el-paisa.apk
   adb install -r build/tacos-el-paisa.apk
   ```

## Pruebas

```bash
GODOT=godot tests/run_all.sh            # reglas, idiomas, un día con toques, zonas de tacto, tutorial, menús y un día siguiendo solo los puntos
GODOT=godot tests/run_balance.sh 20 12  # dificultad: tres bots, 20 carreras de 12 días
godot --path . --rendering-method mobile --resolution 1600x720 -s tests/capture.gd -- salida.png   # captura del puesto
godot --path . --rendering-method mobile --resolution 1600x720 -s tests/budget.gd   # presupuesto gráfico de cada toma y del turno, con todo comprado
godot --path . --rendering-method mobile --resolution 1600x720 -s tests/seen.gd     # que cada compra se vea en la pantalla de juego
godot --headless --fixed-fps 60 --path . -s tests/gasto.gd                          # lo que gasta batería en cada pantalla; con pantalla cuenta los cuadros que se dibujan
godot --headless --path . -s tests/tirones.gd                                       # cuánto se detiene la pantalla de carga; sin --headless incluye los shaders
```

## Regenerar los recursos

```bash
python3 tools/textures/make_textures.py
python3 tools/textures/import_scans.py carpeta_con_scans   # después del anterior: encima van los escaneos
blender -b --python tools/blender/build_models.py -- "$PWD/assets/models"
python3 tools/make_audio.py
python3 tools/fuentes_asia.py carpeta_con_ttf             # letras japonesas y chinas, al cambiar esos textos; necesita fonttools y brotli
python3 tools/make_signs.py carpeta_con_ttf               # rótulos y cartulinas; necesita pillow y numpy
blender -b --python tools/blender/build_people.py -- /ruta/makehuman/data   # también las caras (caras.py) y la ropa del taquero (atuendos.py)
blender -b --python tools/blender/build_coche.py                             # el coche de enfrente: modelo y texturas
godot --path . --rendering-method mobile --resolution 680x532 -s tools/ropa_iconos.gd   # las fotos de cada prenda
godot --headless --path . -s tools/hornear.gd                # al agregar materiales: para que sus shaders vayan ya hechos en el APK
```

El puesto, sus texturas, los letreros y los sonidos se generan con esos scripts. Lo demás viene de aquí:

- **Música:** *El sazón de la esquina*, *Noche en San Felipe*, *Fiesta en la esquina*, *Sabor del comal*, *Fuego en el asfalto*, *Sabor y herencia* y *Odore Tomodachi*, canciones del autor del juego.
- **Voces:** el murmullo de la gente y «¡Es hora de la fiesta!», audios del autor del juego (`tools/grabados.py`).
- **Gente:** cuerpo, piel, ropa y pelo base de MakeHuman (paquete `makehuman-data` 1.1.1 de Ubuntu). Los encabezados del paquete dicen AGPL; sus autores publicaron después esos mismos recursos como CC0.
- **Materiales:** acero, asfalto, banqueta, pared y tela de [ambientCG](https://ambientcg.com), CC0: Metal009, Asphalt031, Concrete034, PaintedPlaster015 y Fabric066 (versión 1K-JPG).
- **Fuentes:** Passion One, Barlow Condensed y Shrikhand con licencia OFL; Permanent Marker con licencia Apache 2.0. En japonés, M PLUS Rounded 1c, Noto Sans JP y Yusei Magic; en chino, Noto Sans SC y ZCOOL KuaiLe, todas OFL y recortadas a los caracteres que usa el juego. Los textos de las que viajan en el juego están en `assets/fonts`; Shrikhand solo se usa para pintar los letreros.

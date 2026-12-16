# Gundam Battle Assault 2 Recompiled para macOS

[English](README.en.md)

Receta comunitaria de compilación para **Mac con Apple Silicon**, basada en la [recompilación de omegakatana92](https://github.com/omegakatana92/GundamBattleAssault2Recomp) y en [PSXRecomp](https://github.com/RetroPortingToolKit/psxrecomp), creado por mstan. No es un lanzamiento oficial.

La edición probada es **USA (SLUS-01418)**. Debes aportar tu propio archivo **CUE con un único BIN**, con la pista 01 de datos (MODE2/2352) y la pista 02 de audio. Una ISO sola o la edición japonesa no son compatibles con esta receta. El script verifica la huella SHA-1 de la pista de datos antes de extraer el ejecutable; no mueve ni copia el disco al paquete final.

## Compilar y jugar

1. En Terminal, instala las herramientas de Apple con `xcode-select --install` si aún no las tienes.
2. Con [Homebrew](https://brew.sh/) instalado, prepara las dependencias: `brew install cmake ninja python pkgconf sdl3`. Git viene con las herramientas de Apple. Se requiere conexión a Internet para obtener las fuentes y las dependencias.
3. Clona este repositorio o descárgalo como ZIP. Abre la carpeta en Terminal y ejecuta:
   
   ```bash
   bash ./Compilar.command "/ruta/a/Gundam Battle Assault 2.cue"
   ```

   También puedes escribir `bash `, arrastrar `Compilar.command` a Terminal, añadir un espacio, arrastrar el CUE y pulsar Enter.

Abre **Gundam Battle Assault 2.app** desde la carpeta que imprime el script. Mantén la aplicación y la carpeta **Runtime** juntas. Si moviste el disco, el lanzador te pedirá que elijas de nuevo el CUE. Usa OpenGL y resolución interna 3× por defecto. Menú (☰) del mando Xbox y Enter se probaron como Start en la compilación original.

Cada intento crea su propia carpeta bajo `.work/`. Para trabajar en otra unidad, por ejemplo M2Lenovo, antepón `GUNDAM_OUTPUT_DIR="/Volumes/M2Lenovo/PSX"` al comando. El registro `compilacion.*` queda en el directorio del intento; el registro de juego queda en `Runtime/ultimo-arranque.log`. La app se firma localmente para uso propio, no está notarizada.

## Qué se descarga y qué se genera

- Proyecto del juego en `078f730a76ed3d8f7225ae4e5c75efb3592d3d80`.
- PSXRecomp en `001ea94717874704a925b85be9739265e0d60477`, según el submódulo del proyecto.
- SHA-1 de la pista de datos de 243.822.432 bytes: `e586735b7da7d9097968aa29d514afd33092d5cd`.
- El ejecutable y el código recompilado se generan localmente. El script prepara OpenBIOS desde la distribución del motor y conserva su licencia. No tienes que aportar una BIOS de Sony.
- Este repositorio contiene solo los scripts, el lanzador, el icono original y la documentación. No contiene imágenes de disco, archivos del juego, ejecutables recompilados ni material de Bandai.

**Validación:** la compilación ARM64 base fue probada en un Mac mini M4 con OpenGL a 3× y mando Xbox. La receta pública reutiliza esas revisiones y esos parámetros; su empaquetado desde cero se debe comprobar en macOS antes de anunciarlo como una versión estable.

Los derechos del juego y las marcas pertenecen a sus titulares. Las dependencias conservan sus licencias respectivas.

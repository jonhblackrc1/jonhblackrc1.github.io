# CRISS VS JOSE

Juego de combate 2D **top‑down** para dos jugadores, estética **cartoon**, hecho
con **Godot 4.7 + GDScript** y exportado a **Android (APK)**. Criss
(hechicería estelar) contra Jose (furia volcánica) en una arena de fantasía, en
tiempo real, contra la CPU o **online desde cualquier lugar** mediante código de
sala.

## Cómo se juega

| Control | Móvil | PC (pruebas) |
|---|---|---|
| Mover 360° | Joystick virtual flotante (abajo a la izquierda) | WASD / flechas |
| Ataque básico (mantén para disparar seguido) | Botón grande (abajo a la derecha) | J / Espacio |
| Ataque especial | Botón 2 | K |
| Defensa (escudo) | Botón 3 | L |
| Definitiva | Botón 4 | I |

Las habilidades apuntan solas al rival. Gana quien deja al rival sin vida
(K.O.) o, si se acaban los 90 s, quien conserve más porcentaje de vida.

### Personajes

| | Criss – *Hechicería estelar* | Jose – *Furia volcánica* |
|---|---|---|
| Vida / Velocidad | 950 / 300 | 1150 / 275 (5 % defensa) |
| Básico | Orbe Arcano (52, 0,45 s) | Bola de Fuego (66, 0,55 s) |
| Especial | Rayo Prismático: atraviesa (130, 4,5 s) | Cometa Ígneo: explota en área (120, 5 s) |
| Defensa | Barrera de Cristal: −75 % daño 2,5 s | Escudo de Magma: −65 % daño 2,8 s |
| Definitiva | Lluvia Estelar sobre el rival (260, 16 s) | Erupción Volcánica alrededor + empuje (240, 16 s) |

Todo es configurable sin tocar código en
`characters/criss/criss_stats.tres` y `characters/jose/jose_stats.tres`
(vida, velocidad, daño, cooldown, alcance, radio, colores, sonidos...).
Equilibrio medido con 60 combates CPU contra CPU: 31 – 29.

## Estructura

```
criss-vs-jose/
├── project.godot          Configuración (renderer Compatibility, horizontal, 1280x720 expandible)
├── export_presets.cfg     Presets: "Android" (APK) y "Linux Server" (servidor dedicado)
├── scenes/                main.tscn: arranque (juego o servidor según argumentos)
├── scripts/
│   ├── autoload/          Game (estado, ajustes, navegación) y Audio
│   └── combat/            MatchSim (reglas autoritativas) y BotAI (CPU)
├── characters/            CharacterStats, CharacterDB, CharacterView (arte procedural animado), .tres
├── abilities/             AbilityData, ProjectileView y efectos visuales (vfx/)
├── network/               Net (ENet + RPC), Protocol, server/ (GameServer, ServerRoom, server_main)
├── ui/                    Tema, HUD, joystick táctil, botones de habilidad, barras de vida, screens/
├── maps/                  Arena (escena de combate), ArenaGeometry (colisiones), ArenaMap (escenario)
├── assets/fonts/          Lilita One (SIL OFL 1.1)
├── audio/                 sfx/ y music/ (WAV originales generados por tools/gen_audio.py)
├── tests/                 test_sim.gd, run_net_test.sh, visual_tour (capturas)
├── tools/                 gen_audio.py, android_smoke_test.sh
└── server/                Dockerfile, servicio systemd y guía de despliegue
```

Separación de responsabilidades:

- **Combate** (`MatchSim`, `ArenaGeometry`): lógica pura sin nodos; la usan el
  modo local, el servidor y la predicción del cliente.
- **Personajes y habilidades**: datos (`.tres`) + presentación (`CharacterView`,
  `ProjectileView`, `VFX`).
- **Interfaz**: `ui/` (no conoce la red ni las reglas).
- **Red**: `network/` (no dibuja nada).

## Multijugador online

Arquitectura **cliente‑servidor con autoridad del servidor**
(ver [`server/README.md`](server/README.md)):

1. Crear partida → el servidor genera un **código único** de 5 caracteres.
2. Se comparte el código (botón *Copiar código*).
3. El rival lo introduce en *Unirse con código*.
4. Ambos eligen personaje (exclusivo) y pulsan **¡LISTO!**.
5. El servidor simula el combate a 60 Hz, valida todo (anti‑trampas) y envía
   20 instantáneas/s + eventos fiables (habilidades, daño, vida, K.O.).
6. El cliente predice su propio movimiento con reconciliación e interpola al
   rival (100 ms) para que se vea fluido aunque haya latencia.
7. Revancha o vuelta al menú.

Como los dos móviles se conectan hacia un servidor público, funciona entre
redes distintas y detrás de NAT sin abrir puertos.

## Probar y compilar

```bash
# Importar y ejecutar en PC
godot --path criss-vs-jose

# Pruebas de reglas (incluye 6 combates CPU vs CPU)
godot --headless --path criss-vs-jose --script res://tests/test_sim.gd

# Prueba online real: servidor + 2 clientes + intruso, por ENet/UDP
bash criss-vs-jose/tests/run_net_test.sh godot

# Servidor dedicado
godot --headless --path criss-vs-jose -- --server --port=7777
```

**APK**: lo genera GitHub Actions (`.github/workflows/criss-vs-jose.yml`) en
cada cambio: descarga Godot 4.7.2 y sus plantillas oficiales, ejecuta las
pruebas, exporta el APK *release* (armeabi‑v7a y arm64‑v8a) y el servidor Linux, y
después instala el APK en un **emulador Android** y comprueba que llega al
combate sin errores. El APK aparece como artefacto `criss-vs-jose-apk` de la
ejecución. Ejecutando el workflow a mano con *publicar* activado se crea además
el Release `criss-vs-jose-latest` con enlace directo de descarga.

Para publicar en Play Store hace falta una clave de firma propia: guarda el
keystore en base64 en el secreto `CVJ_KEYSTORE_BASE64`, y `CVJ_KEY_ALIAS` /
`CVJ_KEYSTORE_PASSWORD`. Sin ellos se genera un APK de depuración instalable.

## Optimización para Android

- Renderer *Compatibility* (OpenGL ES 3), compatible con la mayoría de móviles.
- Sin texturas grandes: todo el arte se dibuja con primitivas vectoriales y el
  escenario se dibuja una sola vez; partículas en CPU con pocas unidades.
- Orientación horizontal con sensor, pantalla siempre encendida, modo inmersivo,
  márgenes para notch (área segura), interfaz escalable a cualquier relación de
  aspecto, multitáctil (joystick + botones a la vez) y vibración al recibir daño.
- Red: entradas sin fiabilidad ordenadas (canal 1), instantáneas en canal 2 y
  eventos fiables en el canal 0; mensajes compactos.

## Créditos

Arte, sonidos y música originales generados para este proyecto. Fuente Lilita
One © Juan Montoreano, SIL Open Font License 1.1 (`assets/fonts/LilitaOne-OFL.txt`).

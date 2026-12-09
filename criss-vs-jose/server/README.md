# Servidor online de CRISS VS JOSE

Para jugar **desde cualquier lugar** (redes distintas, 4G, Wi‑Fi detrás de NAT)
los dos móviles se conectan a un **servidor dedicado** con IP pública. El
servidor:

- hace de **intermediario (matchmaking)**: crea salas con un código de 5
  caracteres y empareja a quien introduce ese código;
- es la **autoridad del combate**: ejecuta la simulación (`MatchSim`) a 60 Hz,
  valida cada entrada (velocidad, cooldowns, frecuencia de mensajes, versión) y
  envía a ambos jugadores el estado (20 instantáneas/s) y los eventos;
- funciona detrás de NAT sin abrir puertos en los móviles, porque son los
  móviles quienes inician la conexión UDP saliente hacia el servidor.

```
 Móvil A (Criss) ──UDP/ENet──┐                ┌── sala K7P2Q: MatchSim (60 Hz)
                             ├──► SERVIDOR ───┤
 Móvil B (Jose)  ──UDP/ENet──┘   (IP pública)  └── sala ...  (muchas a la vez)
```

## 1. Conseguir el binario

Cada vez que se sube código, GitHub Actions compila el servidor Linux
(`criss-vs-jose-server.x86_64`). Descárgalo desde la pestaña **Actions** →
última ejecución de *CRISS VS JOSE* → artefacto **criss-vs-jose-servidor-linux**.

También puedes ejecutarlo desde el código fuente con Godot 4.7:

```bash
godot --headless --path criss-vs-jose -- --server --port=7777
```

## 2. Desplegarlo en un VPS (cualquier proveedor con IP pública)

Requisitos: Linux x86_64, ~100 MB de RAM y el puerto **UDP 7777** abierto en
el cortafuegos del proveedor.

**Con Docker**

```bash
cp criss-vs-jose-server.x86_64 server/
cd server
docker build -t criss-vs-jose-server .
docker run -d --restart unless-stopped -p 7777:7777/udp criss-vs-jose-server
```

**Con systemd**

```bash
sudo mkdir -p /opt/criss-vs-jose
sudo cp criss-vs-jose-server.x86_64 /opt/criss-vs-jose/
sudo chmod +x /opt/criss-vs-jose/criss-vs-jose-server.x86_64
sudo cp server/criss-vs-jose.service /etc/systemd/system/
sudo systemctl enable --now criss-vs-jose
journalctl -u criss-vs-jose -f      # ver el registro
```

## 3. Configurar el juego

En el móvil: **Ajustes → Servidor** = IP pública o dominio del VPS, puerto 7777
→ **Probar conexión**. Para que el APK ya venga configurado, cambia en
`project.godot`:

```
[criss_vs_jose]
network/default_server_host="tu-servidor.com"
network/default_server_port=7777
```

## Escalabilidad (siguiente paso)

- Un proceso gestiona hasta `Protocol.MAX_ROOMS` salas (256 por defecto).
- Para crecer: varios procesos/servidores, cada uno con un prefijo de código
  de sala, y un pequeño servicio HTTP de directorio que diga a qué
  `host:puerto` pertenece cada código. El cliente sólo necesita consultar ese
  directorio antes de `Net.connect_to_server()`; el resto del protocolo no
  cambia.
- Opción de pago por uso: servicios de *game server hosting* que ejecutan
  contenedores UDP (el `Dockerfile` ya sirve).

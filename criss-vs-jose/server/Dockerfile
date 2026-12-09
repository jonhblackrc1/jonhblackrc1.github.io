# Servidor dedicado de CRISS VS JOSE.
# 1) Descarga el artefacto "criss-vs-jose-servidor-linux" de GitHub Actions
#    (o el Release) y deja criss-vs-jose-server.x86_64 junto a este archivo.
# 2) docker build -t criss-vs-jose-server .
# 3) docker run -d --restart unless-stopped -p 7777:7777/udp criss-vs-jose-server
FROM ubuntu:24.04
RUN useradd --create-home cvj
WORKDIR /home/cvj
COPY criss-vs-jose-server.x86_64 ./criss-vs-jose-server
RUN chmod +x ./criss-vs-jose-server
USER cvj
ENV CVJ_PORT=7777
EXPOSE 7777/udp
CMD ["./criss-vs-jose-server", "--headless", "--server"]

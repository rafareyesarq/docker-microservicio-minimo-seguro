# microservicio-minimo-seguro

> Separar el entorno de compilación del de ejecución para obtener una imagen final mínima.

## El problema de negocio

Una empresa opera decenas de microservicios. Cada imagen pesa cientos de MB y los escáneres de seguridad reportan vulnerabilidades en paquetes que los servicios ni siquiera usan. Cuando sube la demanda, los nodos nuevos tardan minutos en descargar las imágenes antes de poder atender tráfico.

**Lo que está en juego:** tiempo de reacción ante picos de demanda, horas del equipo dedicadas a parchear vulnerabilidades que no aplican y costo de almacenamiento y transferencia.

**La decisión de arquitectura:** **entregar a producción solo el binario**, sin sistema operativo ni herramientas. Imágenes de pocos MB que arrancan rápido y casi no tienen nada que atacar.

## ¿Qué hace?

Un servidor HTTP en Go que responde *"Hola desde una imagen mínima"* en el puerto 8080. Se compila en una imagen con todo el toolchain de Go y se ejecuta en `scratch`, **una imagen completamente vacía**: sin shell, sin sistema operativo, solo el binario.

```
microservicio-minimo-seguro/
├── Dockerfile
├── go.mod
└── main.go
```

## Cómo ejecutarlo

```bash
docker build -t go-minima .
docker run --rm -p 8080:8080 go-minima
```

Abre http://localhost:8080.

## El Dockerfile, etapa por etapa

```dockerfile
# Etapa 1: compilar (imagen grande, con compilador)
FROM golang:1.23-alpine AS build
WORKDIR /src
COPY go.mod main.go ./
RUN CGO_ENABLED=0 go build -o /hola .

# Etapa 2: ejecutar (imagen vacía)
FROM scratch
COPY --from=build /hola /hola
EXPOSE 8080
ENTRYPOINT [ "/hola" ]
```

- **`AS build`** le da nombre a la etapa para poder referenciarla después.
- **`CGO_ENABLED=0`** genera un binario estático que no depende de librerías del sistema. Es imprescindible para que funcione en `scratch`, donde no hay ninguna.
- **`COPY --from=build`** toma solo el binario. El compilador, el código fuente y las herramientas se quedan atrás y no llegan a la imagen final.

Compara los tamaños con `docker images`: la imagen de compilación pesa cientos de MB y la final, unos pocos.

## La mirada del arquitecto

**Separar *build* de *runtime*** es un principio que va más allá de Docker. Lo que necesitas para construir un sistema no es lo que necesitas para operarlo.

| Beneficio | Por qué importa |
|---|---|
| Imagen diminuta | Despliegues y escalado más rápidos (los nodos descargan menos) |
| Superficie de ataque casi nula | Sin shell ni paquetes, no hay nada que explotar ni que parchear |
| Sin herramientas en producción | Un atacante no encuentra `curl`, `sh` ni un compilador |

### Trade-offs de `scratch`

| Ganas | Pierdes |
|---|---|
| Mínimo tamaño y máxima seguridad | No puedes hacer `docker exec ... sh` para depurar |
| Cero dependencias del SO | Sin certificados CA: las llamadas HTTPS salientes fallan si no los copias |
| | Sin zona horaria ni usuarios: hay que añadirlos a mano si se necesitan |

Alternativas intermedias: `gcr.io/distroless/static` (incluye certificados CA y un usuario no root, sin shell) o `alpine` (más pesada, pero depurable). **Elegir entre ellas es una decisión de arquitectura**: seguridad frente a operabilidad.

## Para practicar

1. Quita `CGO_ENABLED=0`, reconstruye y ejecuta. ¿Por qué falla?
2. Intenta `docker exec -it <id> sh`. ¿Qué pasa y qué implica para la operación?
3. Haz que la app llame a `https://example.com` y observa el error de certificados. Corrígelo copiando `/etc/ssl/certs/ca-certificates.crt` desde la etapa de build.
4. Cambia `scratch` por `gcr.io/distroless/static:nonroot` y compara tamaño y seguridad.
5. Pregunta de arquitectura: ¿en qué tipo de servicio aceptarías perder la capacidad de depurar dentro del contenedor? ¿Qué pondrías a cambio? (Pistas: logs estructurados, métricas, trazas.)

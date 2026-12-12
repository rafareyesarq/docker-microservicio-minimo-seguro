#Etapa 1: compilar
FROM golang:1.23-alpine AS build
WORKDIR /src
COPY go.mod main.go ./
RUN CGO_ENABLED=0 go build -o /hola .

#Etapa 2: ejecutar
FROM scratch 
COPY --from=build /hola /hola
EXPOSE 8080
ENTRYPOINT [ "/hola" ]
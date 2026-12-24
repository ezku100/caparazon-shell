# Caparazón backend (Go)

Backend de Caparazón Shell escrito en Go estándar (sin dependencias externas).
Los ejecutables viven en `backend/cmd/<nombre>` y se compilan a `backend/bin/`
con `scripts/build-backend.sh`. Los tests siguen en Python y validan tanto la
lógica pura como los ejecutables compilados.

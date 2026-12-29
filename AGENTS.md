# Reglas para agentes (OpenCode y cualquier otro)

## Identidad de los commits — REGLA OBLIGATORIA

- Todos los commits de este repositorio se firman ÚNICAMENTE como
  `ezku100 <ezku100@users.noreply.github.com>`.
- PROHIBIDO commitear con otro nombre o correo. Nada de `Ezku`,
  `ezku@users.noreply.github.com` (sin el 100) ni identidades
  inventadas: ese correo pertenece a otra persona en GitHub y ya
  causó que un contribuidor ajeno apareciera en el proyecto,
  obligando a reescribir el historial completo.
- Antes de commitear, verifica la identidad:
  `git config user.name` debe decir `ezku100` y
  `git config user.email` debe decir
  `ezku100@users.noreply.github.com`. Si no coinciden, corrige la
  configuración local del repo antes de commitear; nunca uses
  `--author` ni variables de entorno para firmar como otro.
- PROHIBIDO agregar coautores (`Co-authored-by:`) que Ezku no haya
  pedido expresamente en esa conversación.
- Si la identidad no se puede verificar, no commitees: avisa a Ezku.

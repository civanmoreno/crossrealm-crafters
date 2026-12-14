# Recetario

Addon de World of Warcraft (Interface 16001) para ver las recetas de profesión de otros jugadores cuando el enlace normal del chat no muestra nada.

## Uso
No hay nada que configurar ni pulsar:
1. Tus recetas se guardan solas (al iniciar sesión y al abrir cada profesión).
2. Enlaza tu profesión como siempre (botón/enlace nativo de la ventana de profesión o Mayús+clic).
3. Quien tenga el addon y haga clic en un enlace de profesión (propio o de otro jugador) ve solo la ventana de Recetario; la ventana de profesión del juego no se abre.
4. Si el otro jugador no tiene el addon (o aún no tiene datos), el chat avisa y entonces se abre la ventana normal del juego como respaldo.

Los clics con Mayús/Ctrl/Alt o con el botón derecho conservan el comportamiento normal del juego (p. ej. Mayús+clic para pegar el enlace).

La ventana se mueve arrastrándola, se cierra con Escape o con «Cerrar», tiene buscador (recetas, categorías y reactivos), iconos reales, colores de dificultad y barra de habilidad.

Técnica: el addon envuelve el script OnHyperlinkClick de las ventanas de chat; no toca ni oculta ningún marco de Blizzard, para evitar «acción bloqueada»/taint.

Opcional (depuración): `/rec` abre tus recetas guardadas y `/rec ver Nombre` pide las de un jugador.

Jugadores de otro reino (v0.7.0): el servidor no entrega sus profesiones enlazadas, así que solo funciona si el otro tiene Recetario. La petición va por susurro de addon a `Nombre-Reino` (reino normalizado, sin espacios) y, a la vez, por un canal oculto compartido `RecetarioNet` (se une solo y no aparece en el chat; `/rec canal` muestra su número). Si el dueño no está, quien tenga guardadas sus recetas puede responder; la ventana lo avisa en naranja («DATOS DE CACHÉ…» con la fecha). Ambos jugadores deben tener la misma versión.

Los datos se guardan en `RecetarioDB` (SavedVariables).
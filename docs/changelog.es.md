# Registro de cambios (en español)

Los cambios de LG-USB-2-ETH0 en español, para la pantalla Novedades de la aplicación después de una actualización.  La lista completa en inglés: [CHANGELOG.md](../CHANGELOG.md).  Los títulos de sección (`### Added`, `### Fixed`, `### Changed`) quedan en inglés: la aplicación los traduce sola.

## [2.13.5] - 2026-12-31

### Changed

- **Actualizar ahora reinicia el vigilante en segundo plano, así que una corrección surte efecto enseguida en vez de en el siguiente reinicio.**  Antes de esto, actualizar la aplicación (o el script) dejaba el vigilante ya en marcha con el código antiguo hasta reiniciar el televisor o cambiar un ajuste, así que una corrección como la recuperación tras la espera de 2.13.4 no se activaba solo con actualizar.  Ahora una actualización detiene el vigilante antiguo y arranca uno nuevo con la versión nueva; el hook de arranque es un enlace simbólico al script instalado, así que el reinicio siempre ejecuta el código al que acabas de actualizar (gracias a ZeoKen por notar que el vigilante seguía con la versión antigua tras una actualización, #102).

## [2.13.4] - 2026-12-31

### Fixed

- **La recuperación del ASIX tras la espera de 2.13.3 ahora sí se activa.**  La recuperación añadida en 2.13.3 se perdía el despertar en la práctica: la caída del enlace al despertar dura solo unos segundos, así que sondear el cable cada 5 segundos podía pasarla por alto, y solo actuaba cuando eth0 seguía siendo la ruta por defecto, lo cual no ocurre una vez que webOS abandona el adaptador muerto y pasa al Wi-Fi.  Ahora vigila el contador `carrier_changes` del kernel, que no puede perderse una caída corta, y prueba la conexión atada al propio eth0, así que detecta el despertar y recupera el adaptador use la conexión que use el televisor (gracias a ZeoKen por probarlo en un C1 y señalar ambos fallos, #102).

## [2.13.3] - 2026-12-30

### Fixed

- **El adaptador ASIX ahora se recupera solo después de la espera en webOS 5 y 6.**  En algunos televisores (como el C1 y el G1 con el kernel 4.4.84), al salir de la espera el adaptador `ax88179_178a` quedaba levantado, con enlace y dirección, y con ping y DHCP funcionando, pero con TCP y DNS muertos, así que no había internet hasta volver a enchufar el adaptador.  El kernel reinicia el dispositivo USB al despertar, pero el controlador antiguo no hace su reinicio completo, así que la descarga de sumas de verificación queda desactivada.  El vigilante en segundo plano ahora lo detecta: cuando el enlace vuelve con ese controlador y eth0 no puede hacer una conexión real, baja y sube eth0 para hacer el reinicio completo, y eso lo recupera en unos segundos.  Solo lo hace cuando la conexión está realmente muerta, así que una reconexión normal no se toca (gracias a ZeoKen por el diagnóstico, #102).

## [2.13.2] - 2026-12-29

### Changed

- **El controlador ASIX del K6Lp de webOS 5 (jimna.1) está confirmado, y ahora se ofrece a todos.**  El experimental `ax88179_178a` para el kernel `4.4.84-612.40.jimna.1` (K6Lp) se confirmó en un UN6950 de 2020 (65UN6950ZUA): un adaptador ASIX AX88179 subió como `eth0` a 1000 Mbit/s con dirección y ping (stevenrinard, #100).  Pasa de "necesita un probador" a un controlador conocido, así que **Faster driver** y `get-driver` ahora lo ofrecen en ese kernel.

## [2.13.1] - 2026-12-28

### Changed

- **El controlador ASIX del K24 de webOS 24 (okapi.5) está confirmado, y ahora se ofrece a todos.**  El experimental `ax88179_178a` para el kernel `5.4.268-223.29.okapi.5` (K24) se confirmó en un B4 de 2024 (OLED65B46LA): un adaptador ASIX AX88179 subió como `eth0` a 1000 Mbit/s con dirección y ping (ruarimcgill-afk, #97).  Pasa de "necesita un probador" a un controlador conocido, así que **Faster driver** y `get-driver` ahora lo ofrecen en ese kernel.

## [2.13.0] - 2026-12-28

### Added

- **Un botón de Diagnóstico completo, para no tener que entrar por SSH.**  Cuando algo va mal, la aplicación ahora reúne todo lo que vale la pena enviar en un solo lugar: el informe completo, un registro del kernel recortado (las líneas de USB y Ethernet de `dmesg`) y una comprobación de conexión paso a paso.  Está todo en pantalla para desplazarse con Arriba y Abajo y fotografiarlo, con las direcciones MAC ocultas, así que no hace falta telnet ni línea de comandos para enviar un buen informe de error.  Lo encuentra en Más, junto a Informe para GitHub.

## [2.12.6] - 2026-12-28

### Changed

- **Los controladores del K8Hp de webOS 22 (mirima.2) están confirmados, y ahora se ofrecen a todos.**  Los experimentales `ax88179_178a` y `r8152_oot` añadidos en 2.12.5 para el kernel `5.4.96-115.28.1.27.mirima.2` (K8Hp) se confirmaron ambos en un OLED-A65: un adaptador ASIX AX88179 subió con `ax88179_178a` y un Realtek RTL8153 con `r8152_oot`, cada uno como `eth0` a 1000 Mbit/s con dirección y ping (3908620-sys, #89, #92, #93, #94).  Pasan de "necesita un probador" a controladores conocidos, así que **Faster driver** y `get-driver` ahora los ofrecen en ese kernel.

## [2.12.5] - 2026-12-28

### Added

- **Controladores para probar en un kernel K8Hp de webOS 22 de 2022.**  El kernel `5.4.96-115.28.1.27.mirima.2` (un OLED-A65, webOS 22) solo lleva integrados el viejo controlador `asix` y `usbnet`, así que no se detecta ni un adaptador Realtek RTL8153 ni un ASIX AX88179 (3908620-sys, #89 y #92).  **Test a new driver** ahora ofrece el `r8152_oot` de Realtek y el propio `ax88179_178a` del kernel, ambos compilados aquí para el kernel exacto del televisor.  Este firmware no está en el archivo EPK, así que la configuración vino del propio televisor (`zcat /proc/config.gz`); los módulos coinciden con el vermagic del kernel e importan solo símbolos que él exporta, pero los desplazamientos de estructuras USB no se verifican, así que todavía necesitan un probador.

## [2.12.4] - 2026-12-27

### Added

- **Cambio automático de configuración USB para el nuevo ASIX AX88179B.**  El AX88179B (el chip de los TP-Link UE306 más nuevos) expone varias configuraciones USB y por defecto elige una CDC-NCM, no la suya propia.  En un kernel sin `cdc_ncm`, como el qilian.6 de webOS 26, no se enlaza nada con él, así que el controlador `ax88179_178a` nunca lo ve.  Cuando ese controlador está cargado, LG-USB-2-ETH0 ahora cambia ese adaptador a la configuración USB 1 para que aparezca su interfaz de fabricante y `ax88179_178a` lo tome, el mismo paso que ya hace con los adaptadores Realtek (gracias a sakshambhattrai por el diagnóstico, #90).

### Changed

- **El controlador ASIX del K8LpN2 de 2026 está confirmado, y ahora se ofrece a todos.**  El `ax88179_178a` experimental añadido en 2.12.3 para el kernel `6.12.44-67.18.qilian.6` (K8LpN2) se confirmó en un 75QNED80TUC: subió como `eth0` a 1000 Mbit/s, 292 Mbit/s de bajada, 276 de subida, 6 ms (sakshambhattrai, #90).  Pasa de "necesita un probador" a controlador conocido, así que **Faster driver** y `get-driver` ahora lo ofrecen en ese kernel.

## [2.12.3] - 2026-12-27

### Added

- **Controladores para probar en el chip K8LpN2 de 2026 (webOS 26).**  El kernel de webOS 26 `6.12.44-67.18.qilian.6` en el chip K8LpN2 (modelos UT80, UT83 y QNED80T, como el 75QNED80TUC) solo lleva integrados el viejo controlador `asix` y `usbnet`, así que un TP-Link UE306 (ASIX AX88179) se ve pero no tiene controlador (sakshambhattrai, #90).  **Test a new driver** ahora ofrece el propio `ax88179_178a` del kernel (con la corrección de recepción de 2022 y los ajustes de recepción de USB 2.0) y el `r8152_oot` de Realtek, ambos compilados aquí para el kernel exacto del televisor.  Se cargan sin firma y cada símbolo que importan está exportado por la imagen del kernel del televisor; los desplazamientos de estructuras USB no se verifican contra ella, así que todavía necesitan un probador.

## [2.12.2] - 2026-12-22

### Changed

- **El controlador Realtek del C1 de 2021 (O20N) está confirmado, y ahora se ofrece a todos.**  El `r8152_oot` experimental añadido en 2.12.1 para el kernel `4.4.84-229.kcl4tv.6` del C1 se confirmó funcionando en un C1 real (CaliostRa, #83): cargó, subió como `eth0` a 1000 Mbit/s y resolvió el fallo de juego en streaming de #82 sin pérdidas en recepción ni tramas Ethernet PAUSE.  Pasa de "necesita un probador" a controlador conocido, así que **Faster driver** y `get-driver` ahora lo ofrecen en todos los C1.

## [2.12.1] - 2026-12-22

### Added

- **Un controlador Realtek para probar en el C1 de 2021 (O20N).**  El C1 lleva el `r8152` propio del kernel integrado, así que los adaptadores funcionan de inmediato, pero con el controlador integrado el juego en streaming por UDP de baja latencia (Moonlight, Aurora) puede fallar: pérdidas en recepción y una avalancha de tramas Ethernet PAUSE (CaliostRa, #82).  **Test a new driver** ahora ofrece el `r8152_oot` más nuevo de Realtek (v2.22.1), compilado aquí para el kernel `4.4.84-229.kcl4tv.6` del C1 con sus líneas `EXPORT_SYMBOL` eliminadas para que se cargue junto al `r8152` integrado.  Es una prueba reversible con reinicio; aún necesita un probador, ya que sus desplazamientos de estructuras USB no se han verificado contra la imagen del kernel del propio C1.

## [2.12.0] - 2026-12-20

### Added

- **Ocultar el aviso de "Conexión por cable" de webOS.**  Cuando el adaptador pasa a ser `eth0`, la propia app de Ajustes de webOS muestra un aviso de "Conexión por cable", en cada arranque rápido (y en cada reconexión).  Un nuevo interruptor, **Ocultar el aviso de "Conexión por cable"** (desactivado por defecto, `--hide-wired-toast`), cierra ese aviso en cuanto aparece.  Solo afecta a ese aviso (el origen `com.palm.app.settings` de la app de Ajustes), así que no toca los mensajes de esta app, y se ejecuta en segundo plano, por lo que no retrasa el arranque (byertsy, discusión #80).

## [2.11.69] - 2026-12-16

### Added

- **Un controlador para el kernel de los B4/B5 de 2026, confirmado funcionando.**  El `r8152_oot` para el kernel `6.12.44-67.18.qilian.6` (el chip K24N de los OLED B4 de 2024 y B5 de 2025 actualizados a webOS 26) hizo funcionar un adaptador Realtek RTL8153 (`0bda:8153`) en un B5 de 2025 (OLED48B56LA): subió como `eth0` a 1000 Mbit/s y en línea, así que **Faster driver** y `get-driver` ahora lo ofrecen (wouterdedroog, #77).  Este kernel no tiene ningún controlador Realtek integrado, por lo que antes el adaptador no se detectaba; se compiló aquí sobre mainline 6.12.44 con la propia configuración del TV, ya que LG no ha publicado el código fuente.  Es el primer controlador propio confirmado en un kernel qilian.6.

## [2.11.68] - 2026-12-10

### Added

- **Un controlador más confirmado funcionando, ahora lo ofrece Faster driver.**  El `r8152_oot` para el kernel `4.4.84-612.40.jimna.1` hizo funcionar un adaptador Realtek RTL8153 (`0bda:8153`) en un NANO81 de 2020 (49NANO816NA, webOS 5), en línea a 1000 Mbit/s, así que **Faster driver** y `get-driver` ahora lo ofrecen para el chip K6Lp de ese kernel (El-Che-Mos, #74).

## [2.11.67] - 2026-12-10

### Added

- **Un controlador de webOS 26 confirmado funcionando, ahora lo ofrece Faster driver.**  El `r8152_oot` para el kernel `6.12.44-352` hizo funcionar un Realtek RTL8159 (10G, `0bda:815a`) en un C4 de 2024 (OLED65C41LA, webOS 26, chip o22n2): subió como `eth0` a 1000 Mbit/s y en línea, así que **Faster driver** y `get-driver` ahora lo ofrecen (DonZoomik, #72).  Es el primer controlador compilado aquí confirmado en un OLED lg1k con webOS 26, y cubre los adaptadores Realtek de 5G (RTL8157) y 10G (RTL8159) que el viejo `r8152` integrado no conoce.
- **Un televisor más funcionando sin más.**  Un G1 de 2021 (OLED65G1PTZ, webOS 6) hace funcionar un adaptador ASIX AX88179 (`0b95:1790`) con el controlador `ax88179_178a` propio del TV, hecho `eth0` (#71).

## [2.11.66] - 2026-12-10

### Fixed

- **El controlador de webOS 26 para los OLED lg1k ahora carga (esta vez de verdad).**  El dmesg del C4 mostró la razón real del rechazo: ese kernel mantiene el `r8152` propio de LG integrado, y exporta los símbolos de Realtek, así que la compilación externa que también los exportaba era rechazada con "exports duplicate symbol rtl8152_get_version (owned by kernel)".  Ahora la compilación quita las líneas `EXPORT_SYMBOL` del controlador externo, así que no exporta nada y carga junto al integrado.

## [2.11.65] - 2026-12-10

### Fixed

- **El controlador de webOS 26 para los OLED lg1k ahora carga.**  La primera compilación (2.11.64) fue rechazada por el TV con "Invalid module format" (DonZoomik, un C4 con firmware 43.21.96).  Su kernel evita la errata ARM64 843419 a la manera antigua (sin module PLT), mientras que una compilación de mainline usa PLT, así que el cargador del TV no podía resolverlo.  Se recompiló `r8152_oot` para el kernel `6.12.44-352` como ese kernel lo espera, con el modelo de código grande y sin module PLT, así que no lleva reubicaciones que el cargador rechace.

## [2.11.64] - 2026-12-09

### Added

- **Un controlador por probar para los OLED lg1k actualizados a webOS 26.**  Los OLED de LG de 2022 a 2025 (el chip lg1k, como el C4) que tomaron la actualización a webOS 26 usan el kernel `6.12.44-352`, cuyo `r8152` integrado es una versión antigua v1.12.13 que solo llega hasta el RTL8156.  El `r8152_oot` de Realtek ahora [espera a quien lo pruebe](#more-drivers-on-the-way) ahí, compilado para ese kernel, y conoce los adaptadores Realtek de 5G (RTL8157) y 10G (RTL8159, `0bda:815a`) para los que el controlador integrado recurre a `cdc_ncm`.

## [2.11.63] - 2026-12-07

### Fixed

- **El controlador rápido vuelve a funcionar tras el modo de espera cuando al TV le falta memoria.**  Después de horas de uso, un adaptador RTL8156 (2,5 Gbit/s) con `r8152_oot` no podía levantarse al despertar un C2 («RTNETLINK answers: Cannot allocate memory») y volvía al controlador genérico más lento.  Ese controlador necesita diez trozos de memoria de 64 KB al levantar el enlace.  Ahora, antes de mover el adaptador y cuando levantar el enlace falla por falta de memoria, el script le pide al kernel que junte la memoria libre en trozos más grandes y lo vuelve a intentar.

### Changed

- **De vuelta en línea más rápido cuando el adaptador se cae del USB un momento.**  Sacar una memoria USB de un C2 también desconectaba el adaptador del USB (la alimentación de los puertos bajaba) y volvía con el controlador genérico.  El script esperaba a que webOS lo conectara ahí y luego lo pasaba al controlador rápido, unos 20 segundos sin red.  Ahora, tras perder el enlace con el TV encendido, revisa cada segundo durante 8 segundos y, si el adaptador vuelve antes de que webOS empiece con él, lo mueve enseguida.

## [2.11.62] - 2026-12-01

### Added

- **Los primeros controladores para webOS 26 por probar.**  Los LCD UT83, UT93 y QNED80T de 2024 (chip K8LpN2) con el firmware webOS 26 43.22.13, el único firmware webOS 26 para ellos que aún se puede rootear, tienen controladores Realtek (`r8152_oot`, `r8152`), ASIX AX88179, Davicom, Aquantia y Microchip, compilados con las fuentes de webOS 26 de LG.  Su kernel solo tiene el controlador ASIX antiguo.
- **Controladores por probar para los LCD tipo UR73 de 2023 con el firmware webOS 23 03.31** (kernel `5.4.96-955.15.nameri.2`, chip LM21ANN), que no tienen ningún controlador de red USB.

### Changed

- **El bloqueo de actualizaciones avisa cuando el TV no tiene cortafuegos.**  En un kernel sin la tabla filter de iptables, `status` y la app ahora dicen que el bloqueo no puede añadir su regla para el servidor al que el actualizador de LG llega por IP, y que el resto funciona.
- **Las tablas de controladores indican los dos chips para los kernels `4.4.84-899`.**  Funcionan en TV con LM21A y LM21U, y las tablas solo decían LM21A.

## [2.11.61] - 2026-11-30

### Added

- **Un controlador más confirmado, ahora ofrecido por el controlador más rápido.**  El `r8152_oot` de Realtek para el kernel `4.4.84-899.kcl4tv.22` hizo funcionar un adaptador RTL8153 en un A1 de 2021 (OLED55A13LA, webOS 6), en línea a 1000 Mbit/s (krisztian123, issue #67).

## [2.11.60] - 2026-11-28

### Added

- **Un controlador más confirmado, ahora ofrecido por el controlador más rápido.**  El `r8152_oot` de Realtek para el kernel `4.4.84-150.glacier.2` hizo funcionar un adaptador RTL8153 en un C8 de 2018 (OLED77C8PUA, webOS 4), en línea a 1000 Mbit/s (mnksauce, issue #65).
- **Auditoría de firmware: webOS 26 43.22.77 en los LCD UR de 2023 y UT de 2024** (chips K8LpN y K8LpN2), el mismo kernel `6.12.44-67.18.qilian.6` con solo `asix` incluido.  Está parcheada contra el root, y la tabla de webOS 26 del README lo indica (issues #63, #64).

## [2.11.59] - 2026-11-27

### Changed

- **Los adaptadores ASIX descargan cerca de un 60% más rápido en un puerto USB 2.0.**  En USB 2.0, el controlador hacía que el adaptador enviara los paquetes en lotes de 24 KB y solo mantenía 3 en espera, así que el bus USB del TV quedaba parado entre ellos.  Todos los `ax88179_178a` compilados aquí (64) usan ahora lotes de 10 KB en USB 2.0, lo que llevó un NANO91 de 2020 de unos 134 a 212 Mbit/s de bajada, con una subida cerca de un 7% más lenta (Shintech19, issue #62).  USB 3.0 no cambia.  El tamaño es un ajuste del módulo (`hs_size`) para quien quiera ajustarlo.  A un TV con una compilación anterior se le ofrece la nueva, como la corrección de recepción de 2.11.58.

## [2.11.58] - 2026-11-26

### Fixed

- **Los controladores ASIX contaban errores de recepción y paquetes descartados que no eran reales.**  Todos los `ax88179_178a` compilados con las fuentes 4.4 y 5.4.96 de LG (45, incluidos los probados) tenían el código de recepción de antes de la corrección de Linux de 2022, que cuenta mal las entradas extra que envía el firmware actual del AX88179, así que `ip -s link` mostraba cerca de un 1% de errores y algunos descartes aunque todos los paquetes llegaban (Shintech19, issue #62).  Se recompilaron con el código corregido.  A un TV configurado con una compilación antigua se le ofrece la corregida: **Controlador más rápido** dice que está lista, y `status` explica cómo obtenerla.
- **El bloqueo de actualizaciones decía que faltaba su regla del cortafuegos en kernels sin la tabla filter.**  Algunos TV tienen `iptables` pero no `ip_tables` en el kernel (un NANO91 de 2020 con webOS 5, issue #62), así que la regla nunca se puede añadir.  El bloqueo ya no la cuenta como ausente allí.

## [2.11.57] - 2026-11-25

### Added

- **Un controlador más confirmado, ahora ofrecido por el controlador más rápido.**  El `ax88179_178a` de ASIX para el kernel `5.4.268-223.29.okapi.5` con el chip K8LpN2 hizo funcionar un adaptador AX88179 en un NANO81 de 2024 (65NANO81T6A, webOS 24), en línea a 1000 Mbit/s (alvarofer0020priv, issue #60).

## [2.11.56] - 2026-11-25

### Fixed

- **La app decía que Bloquear actualizaciones a fondo apaga la comprobación de actualizaciones de webOS.**  Apaga los ajustes de actualización de webOS, que no detienen la comprobación que el actualizador de LG hace justo después de cada reinicio.  La app ahora habla de ajustes de actualización, y su ayuda dice que solo bloquear los servidores de actualización de LG en el router detiene esa comprobación.

## [2.11.55] - 2026-11-25

### Added

- **Avisa cuando pasó la comprobación de actualizaciones de LG al encender el TV.**  El actualizador de LG comprueba una vez justo después de cada reinicio, hacia el segundo 23, antes de que nada que arranque un TV con root pueda bloquearlo, y los ajustes de actualización de webOS no detienen esa comprobación (el actualizador siempre lee el ajuste como activado; encontrado en un C2 por FW Block 1.3.0).  Cuando pasa, el bloqueo ahora lo nota por el registro del actualizador, quita lo que encontró y lo dice en el registro, en `status` y en la app, con la versión que ofreció LG.  La nueva sección del README **Block LG on your router too** lista los seis nombres que bloquear en el router, lo único que detiene esa comprobación.

### Fixed

- **El README decía que el bloqueo detiene la comprobación de actualizaciones al principio del arranque.**  No es así: nada en el TV puede, y el README ahora lo dice y remite a la lista para el router.
- **Las reglas del cortafuegos podían parecer ausentes mientras otra herramienta usaba iptables.**  iptables 1.8.7 sale con 4 sin `-w` mientras otra herramienta tiene su bloqueo, así que una comprobación podía dar una regla por perdida.  Ahora el bloqueo espera al bloqueo de iptables, donde el iptables del TV lo permite.

## [2.11.54] - 2026-11-25

### Added

- **Un controlador más confirmado, ahora ofrecido por el controlador más rápido.**  El `ax88179_178a` de ASIX para el kernel `4.4.84-612.40.jimna.1` con el chip K6Hp hizo funcionar un adaptador AX88179 como `eth0` en un NANO91 de 2020 (55NANO916NA, webOS 5), en línea a 1000 Mbit/s (Shintech19, issue #59).

## [2.11.53] - 2026-11-24

### Changed

- **Listo para el Homebrew Channel 0.8.0.**  La 0.8.0 incluye el propio arreglo del Homebrew Channel para webOS 26, así que en webOS 26 la app ahora indica actualizar el Homebrew Channel y reiniciar el TV, lo que devuelve el acceso a todas las apps.  El comando `app-access` se queda para el Homebrew Channel 0.7.3 o anterior, y nunca toca el archivo de permisos que la 0.8.0 crea por sí misma.  La nueva forma de bloquear actualizaciones de la 0.8.0 (apagar la comprobación de actualizaciones de webOS, PR #264) ya era compatible: Bloquear actualizaciones a fondo funciona junto a ella y nunca vuelve a encender la comprobación mientras el Homebrew Channel la mantenga apagada.  Una diferencia de la 0.8.0: apagar su Block system updates vuelve a encender la comprobación de actualizaciones de webOS, incluso con Bloquear actualizaciones a fondo activado.  Ahora el bloqueo lo nota en 30 segundos y vuelve a apagar la comprobación, en vez de en su siguiente comprobación de 10 minutos (gracias a FW Block 1.2.2 por notarlo).

## [2.11.52] - 2026-11-23

### Added

- **Novedades antes de actualizar, y una fila Novedades.**  El aviso de actualización ahora muestra qué cambió desde su versión, del registro de cambios de la nueva versión, en el idioma de la app, antes de pulsar OK.  Y la pestaña Más tiene una fila **Novedades** que muestra las notas de esta versión cuando quiera.

### Fixed

- **Las novedades tras una actualización no siempre aparecían.**  La app marcaba la nueva versión como vista antes de comprobar si había otra cosa en pantalla, y si la había, las novedades se saltaban para siempre.  Ahora espera a la siguiente comprobación del estado, y pulsar un botón en su primer momento ya no las cierra antes de que las vea.

## [2.11.51] - 2026-11-23

### Fixed

- **Los servidores ocultos al arrancar vuelven en 30 segundos, no en 10 minutos.**  El bloqueador de anuncios de Glasshouse monta su propia tabla sobre `/etc/hosts` en segundo plano al arrancar, y si lo hace justo después de que el bloqueo de actualizaciones o de soporte remoto añadiera sus líneas, quedan ocultas debajo hasta la siguiente comprobación, hasta 10 minutos después.  Ahora la tarea en segundo plano lee `/etc/hosts` cada 30 segundos y, si a alguno de los servidores del bloqueo le falta su línea, las vuelve a poner enseguida, bajo el encabezado de Glasshouse (encontrado por FW Block 1.1.1 en un C2).

## [2.11.50] - 2026-11-21

### Added

- **Un controlador más confirmado, ahora ofrecido por el controlador más rápido.**  El `r8152_oot` de Realtek para el kernel `4.4.84-899.19.koli.1` hizo funcionar un TP-Link UE300 (RTL8153) en un NANO85 de 2021 (NANO85APA, webOS 6), a 296 Mbit/s de bajada (pdroidix, issue #57).

### Fixed

- **La app de TV decía que no podía llegar a root en televisores con un BusyBox antiguo.**  Una vez que el TV había registrado una reconexión del cable, una línea del historial de conexión usaba una forma de `awk` que el `awk` del BusyBox antiguo de algunos televisores lee como una llamada a una función que no existe.  Su error quedaba en medio del estado, así que la app no podía leerlo y mostraba "No se puede acceder al televisor como root" o "El script dio una respuesta inesperada", mientras el adaptador seguía funcionando (un NANO85 de 2021 con webOS 6, pdroidix, issue #57).  Corregido, y una nueva comprobación mantiene cada `awk` del script legible para ese BusyBox.

## [2.11.49] - 2026-11-20

### Fixed

- **Los servidores del bloqueo de actualizaciones siguen bloqueados con el bloqueador de anuncios de Glasshouse.**  [Glasshouse](https://github.com/rorygallagher2024/glasshouse) monta su propia tabla sobre `/etc/hosts` y, cuando cambian sus ajustes, solo conserva las líneas de otras herramientas bajo su encabezado "Kept from /etc/hosts".  El bloqueo de actualizaciones añadía sus líneas sin él, así que Glasshouse las quitaba hasta la siguiente comprobación de 10 minutos.  Ahora van bajo ese encabezado.

## [2.11.48] - 2026-11-20

### Fixed

- **Las apps podían quedarse sin DNS con el encendido por Wi-Fi activado.**  El encendido por Wi-Fi mantiene el Wi-Fi conectado a la misma red que el adaptador, y el TV respondía al "quién tiene esta dirección" del router desde ambos, así que el router podía mandar el tráfico de `eth0` a la radio Wi-Fi.  El relé DNS del TV solo escucha respuestas en `eth0`, así que cada consulta caducaba y las apps no encontraban nada por nombre (visto en un C2: Netflix, TiviBro y la terminal fallaban mientras el router respondía bien).  Ahora cada conexión solo responde por su propia dirección, y el TV se lo dice al router justo después del cambio.  Desinstalar lo deja como estaba.

## [2.11.47] - 2026-11-20

### Changed

- **Bloquear actualizaciones desde el teléfono dice cuándo hace falta reiniciar el TV.**  La conexión con el teléfono solo lee su lista al encender el TV, así que el interruptor ahora dice "funciona tras el próximo reinicio del TV" hasta que el bloqueo esté en su sitio, en vez de prometerlo en 10 minutos.
- **Bloquear actualizaciones a fondo funciona junto a FW Block y al bloqueo del Homebrew Channel.**  Si FW Block ya apagó la comprobación de actualizaciones y las actualizaciones automáticas de webOS, el bloqueo de aquí ahora guarda los valores originales de FW Block en vez de "apagado", y al apagar este bloqueo ambos ajustes siguen apagados mientras FW Block o Block system updates del Homebrew Channel los mantengan apagados, y lo dice.  Un ajuste guardado solo se borra cuando de verdad ha vuelto, así que si webOS no deja cambiarlo, apagar el bloqueo otra vez (o uninstall) lo vuelve a intentar, y al quitar la app se sigue intentando hasta devolverlo todo.  El estado dice cuándo es FW Block quien bloquea las actualizaciones.

### Added

- **Un controlador más confirmado, ahora ofrecido por el controlador más rápido.**  `ax88179_178a` de ASIX para el kernel `4.4.84-899.19.koli.1`, con el `usbnet` que ese kernel no trae, hizo funcionar un adaptador AX88179 en un B1 de 2021 (OLED55B16LA, webOS 6), en línea a 1000 Mbit/s (lun3x, issue #55).

## [2.11.46] - 2026-11-19

### Changed

- **Un menú nuevo, hecho para televisores grandes.**  El menú se divide en pestañas (Conexión, Bloqueo de actualizaciones, Controlador, Red y Más), con texto más grande y una descripción más larga en cada fila.  ARRIBA desde la primera fila de una pestaña va a las pestañas, IZQUIERDA y DERECHA cambian entre ellas, y una barra de desplazamiento fina aparece cuando una pestaña tiene más filas de las que caben.

### Added

- **Cinco herramientas nuevas en la pestaña Red, y por SSH.**  Comprobar conexión prueba el cable, la dirección, el router, el DNS e internet paso a paso y dice dónde falla, además de si las apps usan `eth0` y si los servidores de LG que bloqueó siguen bloqueados (`netcheck`).  Detalles de red muestra la dirección, el router, los servidores DNS, la dirección MAC y el MTU (`netinfo`).  Tráfico en vivo muestra a qué velocidad pasan los datos por el adaptador y el Wi-Fi, cada segundo (`traffic`).  Salud del enlace muestra cuánto lleva activo el enlace por cable, sus cortes y errores, y los cambios recientes.  Historial de pruebas de velocidad muestra sus pruebas anteriores con el controlador de cada una, frente a lo que puede llevar la conexión.
- **Bloquear actualizaciones a fondo ahora cubre las apps del teléfono y detiene una descarga que empiece de todos modos, como FW Block.**  La app de LG en el teléfono (LG ThinQ) puede hacer que el TV descargue una actualización de firmware directamente desde el teléfono, saltándose cualquier bloqueo de servidores: la conexión del TV con el teléfono ya no lo ofrece, desde el próximo encendido (Bloquear actualizaciones desde el teléfono, `--no-block-phone-updates` para dejarlo abierto).  Y cada 30 segundos mientras el actualizador de LG trabaja, se cancela una descarga de firmware con un mensaje en el TV, sin tocar una instalación ni una actualización por USB (Detener descargas de firmware, `--no-stop-downloads`).  Ambas se activan con el bloqueo, tienen su propio interruptor en la app y aparecen en Comprobar conexión y en el informe.
- **Un controlador más confirmado, ahora ofrecido por “Controlador más rápido”.**  El `r8152_oot` de Realtek para el kernel `5.4.268-329.ptl4tv.2` hizo funcionar un adaptador RTL8153 como `eth0` en un G2 de 2022 (OLED65G26LA, webOS 25), conectado a 1000 Mbit/s (lasharor, issue #53).
- **“Bloquear el soporte remoto de LG”, un ajuste nuevo y opcional (`--block-remote-support`), desactivado por defecto.**  Durante una sesión de soporte remoto de LG, su personal puede enviar una actualización de firmware que se salta la comprobación de actualizaciones que detiene el bloqueo (encontrado en el firmware del C2, igual en webOS 26).  Bloquea los servidores de soporte remoto de LG en `/etc/hosts` y los dos a los que el televisor llega por IP, y lo comprueba cada 10 minutos como el bloqueo de actualizaciones.  Mientras está activado, el soporte de LG no puede conectarse al televisor, y la aplicación lo avisa antes de activarlo.
- **Cada ajuste de la aplicación pregunta antes.**  “Ejecutar en cada arranque”, “Seguir conexión y desconexión”, “Modo Realtek”, “Wi-Fi como respaldo” y “Encendido por Wi-Fi en reposo” cambiaban al momento, en un sentido o en los dos.  Ahora cada ajuste, al activarlo y al desactivarlo, explica qué hace y cómo deshacerlo, y solo sigue con OK.

### Fixed

- **Apagar todo ya no deja nada atrás, y quitar la app también limpia.**  `uninstall` dejaba el registro, los contadores del bloqueo de actualizaciones, el historial de conexión y los controladores descargados.  Ahora borra todos los archivos del script y deshace todas las opciones.  Y como webOS no ejecuta nada al quitar una app, la tarea de fondo ahora revisa cada 30 segundos que la app siga ahí: si falta durante cerca de un minuto, lo deshace todo igual.  También se corrigió que las líneas del bloqueo de actualizaciones en `/etc/hosts` se quedaran cuando eran las únicas del archivo.
- **“Bloquear actualizaciones a fondo” también desactiva las actualizaciones automáticas de webOS.**  El actualizador lee un segundo ajuste (`automaticUpdate`) junto con la comprobación de actualizaciones y, si está activado, instala sin preguntar una actualización que encuentre.  Ahora también se desactiva, se comprueba cada 10 minutos y vuelve a como estaba al desactivar la opción.
- **Ya no hay aviso por el indicador de servidor del actualizador.**  2.11.44 avisaba cuando aparecía uno de los archivos indicadores de servidor, pero el actualizador crea uno él mismo, y todos los servidores que elige los cubre el bloqueo.  Ahora solo aparecen en el informe.

## [2.11.45] - 2026-11-19

### Added

- **Novedades en su idioma.**  Después de una actualización, la pantalla Novedades de la aplicación muestra ahora los cambios en ruso o en español cuando la aplicación está en uno de esos idiomas, en lugar de solo en inglés.  Los cambios en cada idioma están en `docs/changelog.ru.md` y `docs/changelog.es.md`, y una comprobación se asegura de que cada versión los tenga.

## [2.11.44] - 2026-11-19

### Changed

- **La comprobación del bloqueo de actualizaciones empieza enseguida.**  Antes, activar “Bloquear actualizaciones a fondo”, o cambiar cualquier ajuste, detenía la tarea en segundo plano hasta el siguiente arranque, y estos televisores pueden pasar semanas en reposo sin reiniciarse.  Ahora la tarea vuelve a empezar en cuanto se guardan los ajustes.  Si ya estaba en marcha, sigue como antes.  Si no, solo empieza lo que no puede esperar (la comprobación del bloqueo de actualizaciones, IPv6 desactivado, EEE desactivado y el historial de conexión); seguir el adaptador, pasarlo al controlador más rápido y el respaldo Wi-Fi siguen empezando en el siguiente arranque, como siempre.

### Added

- **Un aviso si el actualizador de webOS se cambia a otro servidor.**  El actualizador guarda archivos indicadores que pueden apuntarlo a un servidor distinto de los que bloquean las líneas de hosts (en un C2 con webOS 25 no hay ninguno).  La comprobación cada 10 minutos ahora los busca, anota uno en el registro, y `status`, la aplicación y el informe lo señalan.  No toca el archivo de LG.  La comprobación de actualizaciones de webOS sigue desactivada, así que el actualizador no puede comprobar de ninguna forma.

## [2.11.43] - 2026-11-19

### Added

- **“Bloquear actualizaciones a fondo” ahora sigue comprobando.**  Antes solo actuaba al arrancar, y estos televisores pueden pasar semanas en reposo sin un arranque.  Ahora comprueba cada 10 minutos que nada lo haya deshecho: la comprobación de actualizaciones de webOS activada de nuevo, sus servidores fuera de `/etc/hosts` o su regla de firewall eliminada.  Lo que falte se vuelve a poner enseguida y se anota en el registro.  Una actualización que webOS encontró o descargó se quita en cuanto aparece, no solo en el siguiente arranque.
- **Prueba de que el bloqueo funciona.**  La regla de firewall cuenta cada vez que el actualizador de LG intenta llegar a su servidor por IP, y la fila “Bloquear actualizaciones a fondo” de la aplicación ahora dice cuántas veces lo detuvo y cuándo, o que quitó una actualización que webOS encontró.  `status` señala todo lo que tuvo que volver a poner en la última semana, y el informe muestra la cuenta.
- **Historial de conexión.**  La tarea en segundo plano anota cada vez que el enlace por cable del adaptador se cae y vuelve, cuánto tiempo faltó y a qué velocidad volvió.  Las caídas cuando el televisor entra en reposo no cuentan, porque el reposo apaga el adaptador.  La aplicación muestra cuántas caídas hubo en el último día, `status` lo señala a partir de dos, y el informe lista las últimas, para ayudar a encontrar un cable, puerto o adaptador defectuoso.
- **“Desactivar Energy Efficient Ethernet” (`--eee-off`), desactivado por defecto.**  EEE es una causa frecuente de que el enlace se caiga unos segundos con algunos adaptadores y routers.  Necesita `ethtool`, que webOS no trae (con Entware: `opkg install ethtool`), así que la aplicación solo muestra la fila donde está `ethtool`.  Desactiva EEE cada vez que se activa el enlace del adaptador.

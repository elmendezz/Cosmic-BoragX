# Cosmic — Investigación para la familia Motorola Moto E22

Documentación comunitaria sobre la plataforma MediaTek de la familia Moto E22, el análisis de particiones, `mtkclient` y pruebas experimentales con imágenes GSI.

El alcance previsto va desde el **Moto E22 hasta el Moto E22i**. Esto no significa que cada variante, región o versión de firmware esté verificada: comprueba el modelo y la compilación exactos antes de tomar como aplicable cualquier observación.

## Entorno de referencia

| Elemento | Valor |
|---|---|
| Dispositivos de interés | Motorola Moto E22 a Moto E22i |
| Plataforma observada | MediaTek MT6765 / MT8768t |
| Código de hardware observado | `0x766` |
| Herramienta | `mtkclient` |
| Download Agent indicado | `DA_BORAG.bin` |
| Sistema operativo | **Linux Mint 22.3** |

## Estado de GSI

El soporte GSI sigue siendo experimental. En las pruebas registradas, Launcher3 se cierra inesperadamente en todas las configuraciones GSI probadas. Que una GSI arranque no garantiza que el resto del sistema funcione correctamente.

## Antes de empezar

- Haz una copia de tus datos personales.
- Verifica el modelo, región y versión de firmware.
- Mantén una copia privada de los respaldos originales.
- No publiques volcados de particiones que puedan contener IMEI, número de serie, calibración u otros identificadores.
- Una operación de escritura incorrecta puede dejar el teléfono sin arrancar o causar pérdida de datos.
- El desbloqueo puede provocar un restablecimiento de fábrica.
- Usa únicamente un dispositivo propio o para el que tengas autorización.

## Documentación

- [Procedimiento en español](docs/PROCEDIMIENTO.es.md)
- [Procedure in English](docs/PROCEDURE.md)

## Alcance y validación

Los datos de plataforma y el nombre del DA proceden de las notas de laboratorio disponibles. La compatibilidad de `DA_BORAG.bin` y de cualquier procedimiento de bajo nivel debe comprobarse por separado para cada variante y firmware. No se presenta como una herramienta universal.

## Aviso

Este proyecto no es una herramienta oficial de Motorola ni de MediaTek. La documentación se ofrece con fines de investigación y se proporciona sin garantías.

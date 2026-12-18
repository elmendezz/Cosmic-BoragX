# Cosmic — Motorola Moto E22 family research

Community documentation on the MediaTek platform used in the Moto E22 family, partition analysis, `mtkclient`, and experimental GSI testing.

The intended scope is the **Moto E22 through Moto E22i**. This does not mean every variant, region, or firmware build has been verified. Check the exact model and build before treating any observation as applicable.

## Reference environment

| Item | Value |
|---|---|
| Devices of interest | Motorola Moto E22 through Moto E22i |
| Observed platform | MediaTek MT6765 / MT8768t |
| Observed hardware code | `0x766` |
| Tool | `mtkclient` |
| Stated Download Agent | `DA_BORAG.bin` |
| Operating system | **Linux Mint 22.3** |

## GSI status

GSI support remains experimental. In the recorded tests, Launcher3 crashes in every tested GSI configuration. A successful GSI boot does not guarantee that the rest of the system works correctly.

## Before starting

- Back up personal data.
- Verify the exact model, region, and firmware build.
- Keep original backups private and secure.
- Do not publish partition dumps that may contain IMEIs, serial numbers, calibration data, or other identifiers.
- An incorrect write can make the phone unbootable or cause data loss.
- Bootloader unlocking may trigger a factory reset.
- Work only on a device you own or are explicitly authorized to service.

## Documentation

- [Spanish procedure](docs/PROCEDIMIENTO.es.md)
- [English procedure](docs/PROCEDURE.md)

## Scope and validation

Platform details and the DA filename come from the available lab notes. Compatibility of `DA_BORAG.bin` and any low-level workflow must be verified separately for each device variant and firmware. It is not presented as universal.

## Disclaimer

This is not an official Motorola or MediaTek tool. This documentation is provided for research purposes, without warranties.

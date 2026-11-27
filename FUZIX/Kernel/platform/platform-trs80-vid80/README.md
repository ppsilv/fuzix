# Fuzix for a TRS80 model 3 with a Holmes VID-80 VX-3

## Supported Hardware

- TRS80 model 3		(model 1 version is an unknown)
- Holmes VID-80 with 112K RAM option

## TODO

- Sort out video modes and mode switching
- Model 1 support (needs SD media and some other bits sorting)

## Options

- Floppy disk (pretty basic)
- Lower case (built in, mod or Tandy 26-1104)
- Tandy 26-1145 or similar RS232 (no interrupt so very limited)
- Percom style doubler
- Holmes speeed up board (or anything else using port FE bit 0)
- RTC at 0xB0
- Alpha Products style Joystick

## Unsupported
- Tandy double density kit
- Graphics interfaces

## Installation

make diskimage will build a TRS80 disk image for a FreHD or emulator, along with a
boot disk in .jv3 format. These can be turned into real disks using the FreHD or
fed to an emulator with VID-80 support (eg sdltrs)


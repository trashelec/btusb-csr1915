# btusb-csr1915

Linux driver for one very common and very bad USB Bluetooth dongle: a CSR
clone that identifies itself as `0a12:0001` with
**`bcdDevice` 0x1915**. With the stock `btusb` it usually does not even come up.

Is it yours?

```sh
lsusb -v -d 0a12:0001 2>/dev/null | grep bcdDevice     # 19.15
dmesg | grep CSR      # HCI ver=3 rev=0044, LMP ver=3 subver=0003
```

The same `0a12:0001` is used by many other dongles, good and bad. Anything
that is not 19.15 is left alone.

The module, `btusb_csr1915`, is `btusb` from Linux 7.3.8 with the fixes below
and with this dongle as its only device ID. It lives next to the kernel's own
`btusb`, which may even be built in: a udev rule hands the dongle over when it
is plugged.

## What is wrong with it

| symptom | cause | fix |
|---|---|---|
| `hci0` does not come up; commands fail with -32, later -110, until it is unplugged | the control endpoint stalls 2-10% of the HCI commands at random, and after some dozens of stalls the firmware hangs | a standard USB `GET_STATUS` before each HCI command, sent synchronously, with the pair repeated on an error |
| `Controller not accepting commands anymore` during name requests | it reports 0 free command slots while paging (5.12 s); the kernel resets it after 4 s | report 1 |
| pairing works only when started from the Linux side | after a role switch while accepting a connection, it fails every authentication by itself, never asking for the PIN or the key | hide the role switch feature |
| a phone pairs and the connection dies at once | the link key arrives before Connection Complete and `hci_link_key_notify_evt()` then cancels the connection. This is in the kernel, not in the dongle | deliver the key after Connection Complete |

Why `GET_STATUS` helps is not known; it was found by trial. From user space,
about 12500 commands per run and power cut between runs: 4 of 4 runs survived
with it, 0 of 4 without it (they hung within 7 seconds).

## Results

Amlogic S905W TV box (xHCI, arm64), Linux 7.3.8:

| | stock `btusb` | this one |
|---|---|---|
| up/down cycles | 0 of 5 | 60 of 60 |
| pairing, started by either side | - | works (legacy PIN only: it is a Bluetooth 2.0 chip) |
| encrypted RFCOMM | - | 50 kB/s sending, 145 kB/s receiving, data verified |
| PAN, both as client and as access point of an Android phone | - | works; about 0.3 Mbit/s as client |

On an RK3229 TV box (armv7, `btusb` built in), an Android phone using the
internet of the box, against a newer CSR8510 clone (`8891`, stock driver) in
the same box:

| iperf3, TCP over PAN | this dongle | the newer one |
|---|---|---|
| box to phone | 0.39 Mbit/s | 0.92 Mbit/s |
| phone to box | 1.0-1.1 Mbit/s | 0.86 Mbit/s |

Audio, keyboards, mice and gamepads have not been tested. No Bluetooth LE:
the chip does not have it.

## Install

The [deb workflow](.github/workflows/deb.yml) makes one `.deb` for each kernel
of the [tvbox-wrapfirst](https://github.com/trashelec/tvbox-wrapfirst) images
(RK322x, S805, S905W). Install it and plug the dongle. The module only works
with the exact kernel it was built for.

## Build

```sh
make                # needs the headers of the running kernel
sudo make install   # module, udev rule and its helper
```

Cross build: `make KDIR=/path/to/headers ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-`.

Other kernel versions may not build these sources. For those, try
[`btusb-csr1915.patch`](btusb-csr1915.patch) on their own
`drivers/bluetooth/btusb_main.c`: it puts the fixes in `btusb` itself, with no
extra module. The first commit of this repository is the unmodified driver.

## License

GPL-2.0-or-later, as `btusb`.

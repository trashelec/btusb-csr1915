# btusb-csr1915

Linux `btusb` with a fix for one very common and very bad USB Bluetooth
dongle: a CSR clone that identifies itself as `0a12:0001` with
**`bcdDevice` 0x1915**. With the stock driver it usually does not even come up.

Is it yours?

```sh
lsusb -v -d 0a12:0001 2>/dev/null | grep bcdDevice     # 19.15
dmesg | grep CSR      # HCI ver=3 rev=0044, LMP ver=3 subver=0003
```

The same `0a12:0001` is used by many other dongles, good and bad. Anything
that is not 19.15 takes the original `btusb` path and is not changed.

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

Audio, keyboards, mice and gamepads have not been tested. No Bluetooth LE:
the chip does not have it.

## Build

```sh
make                # needs the headers of the running kernel
sudo make install   # /lib/modules/$(uname -r)/updates/btusb.ko
sudo modprobe -r btusb && sudo modprobe btusb
```

Cross build: `make KDIR=/path/to/headers ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-`.
To go back, delete that file and run `depmod`. It must be rebuilt for each
kernel.

The sources are those of Linux 7.3.8 and other kernel versions may not build.
For those, try [`btusb-csr1915.patch`](btusb-csr1915.patch) on their own
`drivers/bluetooth/btusb_main.c`. The first commit of this repository is the
unmodified driver.

## License

GPL-2.0-or-later, as `btusb`.

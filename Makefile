KREL ?= $(shell uname -r)
KDIR ?= /lib/modules/$(KREL)/build
DESTDIR ?=

all:
	$(MAKE) -C $(KDIR) M=$(CURDIR) modules

install-files:
	install -D -m 0644 btusb_csr1915.ko $(DESTDIR)/lib/modules/$(KREL)/updates/btusb_csr1915.ko
	install -D -m 0755 claim $(DESTDIR)/usr/lib/btusb-csr1915/claim
	install -D -m 0644 60-btusb-csr1915.rules $(DESTDIR)/usr/lib/udev/rules.d/60-btusb-csr1915.rules

install: install-files
	depmod $(KREL)
	udevadm control --reload

clean:
	$(MAKE) -C $(KDIR) M=$(CURDIR) clean

.PHONY: all install-files install clean

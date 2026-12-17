# The launcher needs Qt's headers. They are unpacked into deps/ from Fedora's own
# packages, so nothing has to be installed system-wide. One folder per Qt version:
# after Fedora updates Qt, the next build fetches the matching headers.
ROOT := $(CURDIR)
QTV  := $(shell rpm -q --qf '%{VERSION}' qt6-qtbase)
DEPS := $(ROOT)/deps/qt-$(QTV)
INC  := $(DEPS)/usr/include/qt6
LIBS := Core Gui Widgets DBus Network Qml QmlIntegration Quick
SO   := Core Gui Widgets DBus Qml Quick
OVERLAY := $(DEPS)/usr/share/plasma-wayland-protocols/kde-lockscreen-overlay-v1.xml
CPPFLAGS := -Ibuild -I$(DEPS)/usr/include -I$(INC) $(foreach l,$(LIBS),-I$(INC)/Qt$(l)) \
	-I$(INC)/QtGui/$(QTV) -I$(INC)/QtGui/$(QTV)/QtGui -I$(DEPS)/usr/include/KF6/KGlobalAccel
APPS := $(HOME)/.local/share/applications
BIN  := $(HOME)/.local/bin/gauge-screen
AUTO := $(HOME)/.config/autostart/local.gaugescreen.desktop

.PHONY: all test install uninstall autostart no-autostart clean
all: build/gauge-screen

$(DEPS)/.ready:
	mkdir -p $(DEPS)/rpms
	v() { rpm -q --qf "$$2-%{VERSION}" $$1; }; cd $(DEPS)/rpms && \
		dnf download --repo=fedora,updates --arch x86_64 \
		$$(v qt6-qtbase qt6-qtbase-devel) $$(v qt6-qtbase qt6-qtbase-private-devel) \
		$$(v qt6-qtdeclarative qt6-qtdeclarative-devel) $$(v kf6-kglobalaccel kf6-kglobalaccel-devel) \
		$$(v layer-shell-qt layer-shell-qt-devel) $$(v libwayland-client wayland-devel) \
		plasma-wayland-protocols </dev/null
	rpmkeys --checksig $(DEPS)/rpms/*.rpm
	cd $(DEPS) && for r in rpms/*.rpm; do rpm2cpio $$r | cpio -idmu --quiet; done
	touch $@

build/gauge-screen: src/main.cpp $(DEPS)/.ready
	mkdir -p build
	$(DEPS)/usr/bin/wayland-scanner client-header $(OVERLAY) build/lockscreen-overlay-client.h
	$(DEPS)/usr/bin/wayland-scanner private-code $(OVERLAY) build/lockscreen-overlay.c
	gcc -O2 -fPIC -I$(DEPS)/usr/include -c build/lockscreen-overlay.c -o build/lockscreen-overlay.o
	$(DEPS)/usr/lib64/qt6/libexec/moc $(CPPFLAGS) src/main.cpp -o build/main.moc
	g++ -std=c++20 -O2 -Wall -fPIC -DQML_DIR='"$(ROOT)/qml"' $(CPPFLAGS) \
		src/main.cpp build/lockscreen-overlay.o -o $@ $(foreach l,$(SO),/usr/lib64/libQt6$(l).so.6) \
		/usr/lib64/libKF6GlobalAccel.so.6 /usr/lib64/libLayerShellQtInterface.so.6 /usr/lib64/libwayland-client.so.0

test:
	node --test tests/*.test.js

install: all
	mkdir -p $(APPS) $(dir $(BIN))
	ln -sfn $(ROOT)/build/gauge-screen $(BIN)
	sed 's|@BIN@|$(BIN)|' local.gaugescreen.desktop.in > $(APPS)/local.gaugescreen.desktop
	kpackagetool6 --type Plasma/Applet --upgrade plasmoid 2>/dev/null \
		|| kpackagetool6 --type Plasma/Applet --install plasmoid
	tools/shortcuts.sh take
	kbuildsycoca6

# Open at login. Stays hidden until the small monitor is connected.
autostart: install
	mkdir -p $(dir $(AUTO))
	sed 's|@BIN@|$(BIN)|' local.gaugescreen.desktop.in > $(AUTO)

no-autostart:
	rm -f $(AUTO)

uninstall: no-autostart
	-busctl --user call local.gaugescreen /GaugeScreen local.gaugescreen1 Quit
	-kpackagetool6 --type Plasma/Applet --remove local.gaugescreen
	tools/shortcuts.sh restore
	rm -f $(BIN) $(APPS)/local.gaugescreen.desktop
	kbuildsycoca6

clean:
	rm -rf build deps

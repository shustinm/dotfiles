APP := bin/WiFiSSID.app
BIN := $(APP)/Contents/MacOS/wifi_ssid
PLIST := $(APP)/Contents/Info.plist

all: $(BIN)

$(BIN): wifi_ssid.swift Info.plist | $(APP)/Contents/MacOS
	xcrun swiftc -O -o $@ wifi_ssid.swift
	cp Info.plist $(PLIST)
	codesign -s - --force --deep $(APP) >/dev/null 2>&1 || true

$(APP)/Contents/MacOS:
	mkdir -p $@

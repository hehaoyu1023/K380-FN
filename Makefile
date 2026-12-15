all: k380

CC=gcc
COBJS=k380.o
OBJS=$(COBJS)
CFLAGS+=-I. -Wall -c
LIBS=libhidapi.a -framework IOKit -framework CoreFoundation -framework AppKit
ARM64_LIBS=libhidapi-arm64.a -framework IOKit -framework CoreFoundation -framework AppKit
HIDAPI_LIB?=
MACOS_MIN_VERSION?=15.0
SWIFT_TARGET?=$(shell uname -m)-apple-macosx$(MACOS_MIN_VERSION)


k380: $(OBJS)
	$(CC) -Wall $(OBJS) $(LIBS) -o k380

$(COBJS): %.o: %.c
	$(CC) $(CFLAGS) $< -o $@

clean:
	rm -f *.o k380
	rm -rf K380Menu.app

k380_hid.o: k380_hid.c k380_hid.h
	$(CC) $(CFLAGS) -Wextra -O2 k380_hid.c -o $@

K380Menu.app: K380Menu.swift k380_hid.h k380_hid.o Makefile
	@if [ -n "$(ARCH_FLAGS)" ]; then \
		lipo $(HIDAPI_LIB) -verify_arch $(ARCH_NAME) || exit 1; \
	fi
	rm -rf K380Menu.app
	mkdir -p K380Menu.app/Contents/MacOS K380Menu.app/Contents/Resources K380Menu.app/Contents/Resources/AppIcon.iconset
	swiftc -O -target $(SWIFT_TARGET) -import-objc-header k380_hid.h K380Menu.swift k380_hid.o $(HIDAPI_LIB) -framework IOKit -framework CoreFoundation -framework AppKit -o K380Menu.app/Contents/MacOS/K380Menu
	swift -e 'import AppKit; let s: CGFloat = 1024; let image = NSImage(size: NSSize(width: s, height: s)); image.lockFocus(); NSColor(calibratedRed: 0.10, green: 0.36, blue: 0.82, alpha: 1).setFill(); NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: s, height: s), xRadius: 210, yRadius: 210).fill(); NSColor.white.setStroke(); let body = NSBezierPath(roundedRect: NSRect(x: 120, y: 225, width: 784, height: 510), xRadius: 84, yRadius: 84); body.lineWidth = 35; body.stroke(); NSColor.white.setFill(); for row in 0..<3 { for col in 0..<5 { let r = NSRect(x: 205 + CGFloat(col) * 126, y: 615 - CGFloat(row) * 120, width: 68, height: 52); NSBezierPath(roundedRect: r, xRadius: 13, yRadius: 13).fill() } }; NSBezierPath(roundedRect: NSRect(x: 350, y: 270, width: 325, height: 48), xRadius: 16, yRadius: 16).fill(); image.unlockFocus(); let data = image.tiffRepresentation!; let rep = NSBitmapImageRep(data: data)!; try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "K380Menu.app/Contents/Resources/AppIcon.iconset/icon_512x512@2x.png"));'
	for size in 16 32 128 256 512; do sips -z $$size $$size K380Menu.app/Contents/Resources/AppIcon.iconset/icon_512x512@2x.png --out K380Menu.app/Contents/Resources/AppIcon.iconset/icon_$${size}x$${size}.png >/dev/null; done
	for size in 16 32 128 256; do doubled=$$((size * 2)); sips -z $$doubled $$doubled K380Menu.app/Contents/Resources/AppIcon.iconset/icon_512x512@2x.png --out K380Menu.app/Contents/Resources/AppIcon.iconset/icon_$${size}x$${size}@2x.png >/dev/null; done
	iconutil -c icns K380Menu.app/Contents/Resources/AppIcon.iconset -o K380Menu.app/Contents/Resources/AppIcon.icns
	rm -rf K380Menu.app/Contents/Resources/AppIcon.iconset
	printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>' '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">' '<plist version="1.0"><dict><key>CFBundleName</key><string>K380 Menu</string><key>CFBundleIdentifier</key><string>local.k380.menu</string><key>CFBundleExecutable</key><string>K380Menu</string><key>CFBundleIconFile</key><string>AppIcon</string><key>CFBundleIconName</key><string>AppIcon</string><key>CFBundlePackageType</key><string>APPL</string><key>LSMinimumSystemVersion</key><string>$(MACOS_MIN_VERSION)</string><key>LSUIElement</key><true/></dict></plist>' > K380Menu.app/Contents/Info.plist
	codesign --force --sign - --identifier local.k380.menu --requirements '=designated => identifier "local.k380.menu"' K380Menu.app

arm64:
	$(MAKE) -B CC='clang -arch arm64' LIBS='$(ARM64_LIBS)' k380

app:
	rm -f k380_hid.o
	$(MAKE) SWIFT_TARGET=$(shell uname -m)-apple-macosx$(MACOS_MIN_VERSION) K380Menu.app

app-x86_64:
	rm -f k380_hid.o
	$(MAKE) CC='clang -arch x86_64' ARCH_FLAGS='-arch x86_64' ARCH_NAME=x86_64 ARCH_FLAGS_LIB=libhidapi.a HIDAPI_LIB=libhidapi.a SWIFT_TARGET=x86_64-apple-macosx$(MACOS_MIN_VERSION) MACOS_MIN_VERSION=$(MACOS_MIN_VERSION) K380Menu.app

app-arm64:
	rm -f k380_hid.o
	$(MAKE) CC='clang -arch arm64' ARCH_FLAGS='-arch arm64' ARCH_NAME=arm64 ARCH_FLAGS_LIB=libhidapi-arm64.a HIDAPI_LIB=libhidapi-arm64.a SWIFT_TARGET=arm64-apple-macosx$(MACOS_MIN_VERSION) MACOS_MIN_VERSION=$(MACOS_MIN_VERSION) K380Menu.app

clean-app-and-objects:
	rm -f k380_hid.o
	rm -rf K380Menu.app

release-zip:
	ditto -c -k --sequesterRsrc --keepParent K380Menu.app K380Menu-$(RELEASE_ARCH).zip

.PHONY: clean arm64 app app-x86_64 app-arm64 clean-app-and-objects release-zip

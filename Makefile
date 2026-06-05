APP_NAME := ENHANCE
DIST := dist
BUNDLE := $(DIST)/$(APP_NAME).app
BIN := .build/release/$(APP_NAME)

.PHONY: app build bundle sign run clean

app: build bundle sign

build:
	swift build -c release

bundle:
	rm -rf $(BUNDLE)
	mkdir -p $(BUNDLE)/Contents/MacOS $(BUNDLE)/Contents/Resources
	cp $(BIN) $(BUNDLE)/Contents/MacOS/$(APP_NAME)
	cp Resources/Info.plist $(BUNDLE)/Contents/Info.plist

# Prefer the stable self-signed identity (scripts/make-signing-cert.sh) so the
# Screen Recording TCC grant survives rebuilds; fall back to ad-hoc.
SIGN_ID := $(shell security find-identity -v -p codesigning 2>/dev/null | grep -q enhance-dev && echo enhance-dev || echo -)

sign:
	codesign --force --sign $(SIGN_ID) $(BUNDLE)

run:
	open $(BUNDLE)

clean:
	rm -rf .build $(DIST)

APP      := Kajo
BUNDLE   := $(APP).app
EXEC     := $(BUNDLE)/Contents/MacOS/$(APP)
PLIST    := $(BUNDLE)/Contents/Info.plist
LSREG    := /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
SIGN_ID  ?= Kajo Self-Signed
DEV_APP  := Kajo Dev.app
VIEWER   := Kajo Viewer.app
VERSION  := $(shell /usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Info.plist)

.PHONY: build viewer run install reload dev check clean distclean dmg notarize

# Sign every build with a stable self-signed identity so macOS TCC grants
# (Spotify automation, Bluetooth, Location) persist across rebuilds.
build: $(EXEC) $(PLIST) viewer
	@mkdir -p $(BUNDLE)/Contents/Resources && cp assets/Kajo.icns $(BUNDLE)/Contents/Resources/Kajo.icns
	@codesign --force --sign "$(SIGN_ID)" $(BUNDLE) && echo "[codesign] $(BUNDLE) signed with '$(SIGN_ID)'"

# Kajo Viewer.app: the same binary in a second bundle (Info-Viewer.plist, own bundle id) — the
# "Open with…" target for text files. Separate app so Cmd+Tab/AltTab list it while Kajo stays hidden.
viewer: $(EXEC)
	@mkdir -p "$(VIEWER)/Contents/MacOS" "$(VIEWER)/Contents/Resources"
	@cp $(EXEC) "$(VIEWER)/Contents/MacOS/Kajo Viewer"
	@cp assets/Kajo.icns "$(VIEWER)/Contents/Resources/Kajo.icns"
	@sed 's#@VERSION@#$(VERSION)#' Info-Viewer.plist > "$(VIEWER)/Contents/Info.plist"
	@codesign --force --sign "$(SIGN_ID)" "$(VIEWER)" && echo "[codesign] $(VIEWER) signed"

# Build via SwiftPM (Package.swift): deployment target = platforms .macOS(.v14), language
# mode = Swift 5 (swiftLanguageVersions). SwiftTerm (terminal window) is the only dependency;
# first build fetches + compiles it once (~1 min), later builds are incremental in .build/.
# --build-system native: the Swift 6.4 default (swiftbuild) compiles SwiftTerm's Shaders.metal and
# needs Xcode's separately-downloaded Metal toolchain; the legacy build system just skips it.
SWIFT_BUILD := swift build --build-system native

$(EXEC): Sources/*.swift Package.swift
	$(SWIFT_BUILD) -c release
	@mkdir -p $(BUNDLE)/Contents/MacOS
	@cp .build/release/Kajo $(EXEC)

$(PLIST): Info.plist
	@mkdir -p $(BUNDLE)/Contents
	cp Info.plist $(PLIST)
	# NB: do NOT lsregister the repo bundle here — only `install` registers the
	# /Applications copy for kajo://. Otherwise the repo build also claims the
	# scheme and can shadow the live app → duplicate instances (the Lumo trap).

# Build, kill any running instance, relaunch (registers URL scheme too).
run: build
	@killall $(APP) 2>/dev/null || true
	@open $(BUNDLE)
	@echo "Kajo running. Try:  open 'kajo://tab/music'"

# Rebuild + relaunch in one step during development.
reload: run

# Replace the bundle whole (cp -R over a running app swaps the Mach-O under it →
# "Code Signature Invalid"), then relaunch so you're actually running the new build.
install: build
	@rm -rf /Applications/$(BUNDLE) "/Applications/$(VIEWER)"
	@cp -R $(BUNDLE) "$(VIEWER)" /Applications/
	@$(LSREG) -f /Applications/$(BUNDLE) 2>/dev/null || true
	@$(LSREG) -f "/Applications/$(VIEWER)" 2>/dev/null || true
	@killall "Kajo Viewer" 2>/dev/null || true
	@killall $(APP) 2>/dev/null || true
	@open /Applications/$(BUNDLE)
	@echo "Installed + relaunched /Applications/$(BUNDLE)"

# Parallel dev build: separate bundle id / exec / URL scheme / config dir so it
# runs alongside the installed daily driver without clobbering it. No LaunchAgent.
dev:
	@mkdir -p "$(DEV_APP)/Contents/MacOS" "$(DEV_APP)/Contents/Resources"
	$(SWIFT_BUILD) -c debug          # debug config defines DEBUG
	@cp .build/debug/Kajo "$(DEV_APP)/Contents/MacOS/Kajo Dev"
	@cp assets/Kajo.icns "$(DEV_APP)/Contents/Resources/Kajo.icns"
	@sed -e 's#<string>Kajo</string>#<string>Kajo Dev</string>#g' \
	     -e 's#fi\.mangusti\.kajo#fi.mangusti.kajo.dev#g' \
	     -e 's#<string>kajo</string>#<string>kajodev</string>#g' \
	     Info.plist > "$(DEV_APP)/Contents/Info.plist"
	@codesign --force --sign "$(SIGN_ID)" "$(DEV_APP)"
	@$(LSREG) -f "$(DEV_APP)" 2>/dev/null || true
	@killall "Kajo Dev" 2>/dev/null || true
	@open "$(DEV_APP)"
	@echo "Kajo Dev running — bundle fi.mangusti.kajo.dev · scheme kajodev:// · config ~/.config/kajo-dev/"

# Headless self-check: a -DDEBUG binary runs the asserts, then exits via --clean-url.
check:
	$(SWIFT_BUILD) -c debug
	@.build/debug/Kajo --clean-url "https://example.com/?utm_source=x" >/dev/null && echo "check OK"

# Release DMG: copies of the two bundles in dist/, re-signed with a Developer ID identity and
# the hardened runtime. The repo bundles keep the local SIGN_ID signature (TCC grants stay put).
# DIST_ID, not SIGN_ID: `dmg` depends on `build`, and SIGN_ID set on the command line would
# re-sign the local build too. Override: make dmg DIST_ID="Developer ID Application: …"
DIST_ID        ?= $(shell security find-identity -v -p codesigning | grep -o '"Developer ID Application: [^"]*"' | head -1 | tr -d '"')
NOTARY_PROFILE ?= kajo-notary
DIST           := dist
DMG            := $(DIST)/Kajo-$(VERSION).dmg
DIST_SIGN       = codesign --force --options runtime --timestamp --sign "$(DIST_ID)"

dmg: build
	@[ -n "$(DIST_ID)" ] || { echo "dmg: no 'Developer ID Application' identity in the keychain (or set DIST_ID=…)"; exit 1; }
	@rm -rf $(DIST)/root $(DMG) && mkdir -p $(DIST)/root
	@ditto $(BUNDLE) $(DIST)/root/$(BUNDLE) && ditto "$(VIEWER)" "$(DIST)/root/$(VIEWER)"
	@# Inner code first. Today both bundles hold only the main executable (SwiftTerm links
	@# statically); this signs anything a later change adds under Frameworks/ or Helpers/.
	@for f in $(DIST)/root/*.app/Contents/Frameworks/* $(DIST)/root/*.app/Contents/Helpers/*; do \
	  if [ -e "$$f" ]; then $(DIST_SIGN) "$$f" || exit 1; fi; done
	$(DIST_SIGN) --entitlements Kajo.entitlements $(DIST)/root/$(BUNDLE)
	$(DIST_SIGN) "$(DIST)/root/$(VIEWER)"
	codesign --verify --strict --deep --verbose=2 $(DIST)/root/$(BUNDLE) "$(DIST)/root/$(VIEWER)"
	@ln -s /Applications $(DIST)/root/Applications
	hdiutil create -volname "Kajo $(VERSION)" -srcfolder $(DIST)/root -fs HFS+ -format UDZO -ov $(DMG)
	codesign --force --timestamp --sign "$(DIST_ID)" $(DMG)
	@echo "[dmg] $(DMG) signed with '$(DIST_ID)' — next: make notarize"

# Needs a notarytool keychain profile (stored once by the user, see README → Building a release).
notarize:
	@[ -f $(DMG) ] || { echo "notarize: $(DMG) missing, run make dmg first"; exit 1; }
	@xcrun notarytool history --keychain-profile $(NOTARY_PROFILE) >/dev/null 2>&1 || { echo "notarize: profile '$(NOTARY_PROFILE)' missing or unusable; run: xcrun notarytool store-credentials $(NOTARY_PROFILE) --apple-id <id> --team-id <team>"; exit 1; }
	xcrun notarytool submit $(DMG) --keychain-profile $(NOTARY_PROFILE) --wait
	xcrun stapler staple $(DMG)
	spctl -a -vv -t open --context context:primary-signature $(DMG)

clean:
	@rm -rf $(BUNDLE) "$(DEV_APP)" "$(VIEWER)" .check
	@echo "cleaned (SwiftPM cache in .build/ kept; \`make distclean\` removes it)"

distclean: clean
	@rm -rf .build
	@echo "removed .build/"

PROJECT := OneSwitch.xcodeproj
SCHEME := OneSwitch
DERIVED := build
APP_DEBUG := $(DERIVED)/Build/Products/Debug/OneSwitch.app
APP_RELEASE := $(DERIVED)/Build/Products/Release/OneSwitch.app

.PHONY: build release run clean icon

build:
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration Debug -derivedDataPath $(DERIVED) build

release:
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration Release -derivedDataPath $(DERIVED) build

run: build
	open -na "$(APP_DEBUG)"

icon:
	swift Scripts/make_icon.swift

clean:
	rm -rf $(DERIVED)

APP=Hollow
VERSION=0.3.0

.PHONY: build app run install clean zip
build:
	swift build -c release --arch arm64
app:
	./scripts/build_app.sh
run: app
	open .build/release/Hollow.app
install: app
	ditto .build/release/Hollow.app /Applications/Hollow.app
clean:
	swift package clean
	rm -rf .build/release/Hollow.app
zip: app
	cd /home/user && zip -qr /mnt/user-data/outputs/Hollow-v$(VERSION).zip Hollow -x 'Hollow/.build/*'

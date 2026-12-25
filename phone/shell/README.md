# phone_shell

The pages the Android phone apps (`games-phone`) share. A page takes plain data and callbacks plus the
game's own widgets (panel, background, buttons), so each app keeps its look, its saved data and its test IDs.
Change a page here, push, then move the `phone_shell` ref in each app's `pubspec.yaml`.

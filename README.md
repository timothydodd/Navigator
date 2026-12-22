# Navigator

A tabbed file browser for macOS, written in Swift and SwiftUI. It gives you a
details-style file list, a folder tree, and an address bar you can type into,
all in one window with tabs.

<img src="Resources/AppIcon-1024.png" alt="Navigator icon" width="128">

## Features

- **Tabs**: open folders in tabs, switch between them from the keyboard, and
  drag a tab out to make a new window.
- **Details view**: a sortable table with name, date modified, type and size.
  Folders are always listed first.
- **Sidebar**: pinned "Quick access" folders plus a "This Mac" folder tree,
  including mounted volumes. Drag the divider to resize it.
- **Address bar**: click a breadcrumb to jump up the path, or press ⌘L to type
  a path.
- **Filter**: narrow the current folder by name as you type.
- **Live updates**: the list refreshes when the folder changes on disk.
- **Context menu**: Open, Open With, Open in New Tab, Show in Finder, Copy
  Path, Pin to Quick access, New Folder, Open in Terminal and Move to Trash.
- **Hidden files**: toggle with ⇧⌘. (shown dimmed).

## Requirements

- macOS 14 (Sonoma) or later
- Swift 5.10 or later (Xcode 15.3+ or the Swift toolchain)

## Build and run

Run it straight from the package while developing:

```sh
swift run
```

Build a proper `Navigator.app` in `build/`:

```sh
scripts/bundle.sh          # release build; pass "debug" for a debug build
open build/Navigator.app
```

Build and install to `/Applications`:

```sh
scripts/install.sh
```

`bundle.sh` signs the app with an Apple Development or Developer ID
certificate if one is in your keychain, and falls back to ad-hoc signing
otherwise. Set `SIGN_IDENTITY="..."` to pick a specific certificate. With
ad-hoc signing, macOS treats every rebuild as a new app and forgets the
permissions you granted.

## Releases

Releases are built and published on Tim's Mac, not in CI. Tag the version
(`git tag -a v1.2.0 -m "What's new" && git push origin v1.2.0`), then run
`scripts/release-mac.sh`: it builds a universal `Navigator.app` with the
updater, zips it as `Navigator-<version>-macos-universal.zip`, makes a
`Navigator-<version>-macos-universal.dmg` installer and publishes both
to Drydock (`https://registry.dodd.rocks/p/navigator`). Notes come from the
GitHub release body, the annotated tag message or the commits since the
previous tag.

Only that build checks Drydock for updates (at launch and from Navigator →
Check for Updates…). The updater is compiled in with `-DDRYDOCK_UPDATES`;
`swift run`, `bundle.sh` and `install.sh` builds leave it out. To try it
locally: `SWIFT_BUILD_FLAGS="-Xswiftc -DDRYDOCK_UPDATES" APP_VERSION=0.0.1 scripts/bundle.sh`.

## Permissions

macOS asks before an app can read folders such as Desktop, Documents and
Downloads. To browse everything without prompts, turn on **Full Disk Access**
for Navigator in System Settings → Privacy & Security. Navigator's Settings
window (⌘,) shows whether it is on and links to the right pane (on macOS 27.3 and later, to Privacy &
Security, where you open Full Disk Access yourself: Apple removed the direct link).

When you launch with `swift run` or from Xcode, macOS gives the permissions to
Terminal or Xcode instead, so use the built `Navigator.app` to set them up.

## Keyboard shortcuts

| Shortcut | Action |
| --- | --- |
| ⌘T | New tab |
| ⌘W | Close tab |
| ⇧⌘W | Close window |
| ⇧⌘] / ⇧⌘[ | Next / previous tab |
| ⌘[ / ⌘] | Back / forward |
| ⌘↑ | Enclosing folder |
| ⌘L | Go to folder |
| ⌘R | Refresh |
| ⇧⌘. | Toggle hidden files |
| ⇧⌘H | Home |
| ⇧⌘D | Desktop |
| ⌥⌘L | Downloads |
| ⇧⌘A | Applications |
| Return | Open the selection |

## Project layout

```
Sources/Navigator/App      App entry point and menu commands
Sources/Navigator/Models   Tabs, windows, directory loading and watching
Sources/Navigator/Views    SwiftUI views and theme
Resources                  Info.plist and app icon
scripts                    Bundle, install and icon scripts
```

The app icon is `Resources/AppIcon-1024.png`, packed into `Resources/AppIcon.icns` with `iconutil`.

## License

[MIT](LICENSE)

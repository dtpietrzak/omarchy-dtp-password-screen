# omarchy-dtp-password-screen

A nicer Omarchy lock screen.

![The lock screen with the clock, the date and the password field](screenshot.png)

- A big clock and the date above the field, in your language's format.
- A frosted, see-through password field with the same corner rounding as your windows. Its border takes the accent color while it has focus, and a faint red glow shows on a wrong password, during the usual shake.
- Dots that pop in as you type and shrink away when you delete. They shrink to fit once a long password outgrows the field.
- A **Caps Lock is on** warning under the field.
- The battery along the bottom, on a laptop.
- A softer blur with a dark vignette, so the wallpaper still looks like your wallpaper.

Colors come from the theme's lock colors, and the field and badge take the same corner rounding as your windows.

## How it works

The plugin is a clone of Omarchy's built-in `omarchy.lock`, so it takes the lock's place, and turning it off brings the stock one back. Only `LockView.qml` (the look) and `LockModel.js` (its helpers) are new. `Service.qml`, `FingerprintModel.js` and `poster.sh` are Omarchy's own lock files, copied unchanged, so the password and fingerprint checks are exactly Omarchy's.

When Omarchy updates its lock, `tests/upstream-drift.sh` fails. That means copy the three files again from `/usr/share/omarchy/shell/plugins/lock/` and check that the view still has every property the service sets.

## Install

With [omarchy-dtp-install](https://github.com/dtpietrzak/omarchy-dtp-install), pick `password-screen`. Or by hand:

```bash
omarchy plugin add https://github.com/dtpietrzak/omarchy-dtp-password-screen
omarchy plugin enable io.github.dtpietrzak.password-screen
omarchy restart shell
```

Preview it without locking: `omarchy-shell lock preview` (click to close).

Back to the stock lock: `omarchy plugin disable io.github.dtpietrzak.password-screen`, then `omarchy restart shell`.

## Tests

```bash
node tests/lock-model.test.js
tests/upstream-drift.sh
```

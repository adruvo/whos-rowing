extends Node
## Global signal bus. Only signals, no state and no logic.
## Use it for events that cross scene boundaries; inside one scene prefer direct signals.

## A setting changed and was applied. key is the SettingsData property name.
signal setting_changed(key: StringName)
## Show a short message. text is a translation key or plain text.
signal toast_requested(text: String)
## The last used input device changed. device is InputGlyphs.Device.
signal input_device_changed(device: int)
## The game was paused or resumed.
signal pause_changed(paused: bool)
## Ownership changed (purchase, DLC, restore).
signal entitlements_changed
## The game ends right now, by its own button or because somebody closed the window. Platform
## and sockets still work: the last moment for a goodbye.
signal game_closing

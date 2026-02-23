import AppKit

// Load .env file before anything else
EnvLoader.load()

let app = NSApplication.shared
app.setActivationPolicy(.accessory) // Menu bar only, no dock icon

let delegate = AppDelegate()
app.delegate = delegate

app.run()

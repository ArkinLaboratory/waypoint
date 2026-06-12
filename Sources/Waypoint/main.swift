import AppKit

if let flagIx = CommandLine.arguments.firstIndex(of: "--snapshot"),
   CommandLine.arguments.count > flagIx + 1 {
    let dir = URL(fileURLWithPath: CommandLine.arguments[flagIx + 1], isDirectory: true)
    MainActor.assumeIsolated {
        Snapshot.run(dir: dir)
    }
    exit(0)
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)   // no Dock icon, no menu bar takeover
    app.run()
}

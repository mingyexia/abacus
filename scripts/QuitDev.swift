import AppKit

for app in NSRunningApplication.runningApplications(withBundleIdentifier: "com.mingyexia.abacus.dev") {
    guard app.terminate() else { print("Abacus Dev declined to quit."); exit(1) }
    let deadline = Date.now.addingTimeInterval(30)
    while !app.isTerminated && Date.now < deadline {
        RunLoop.current.run(until: Date.now.addingTimeInterval(0.1))
    }
    if !app.isTerminated {
        print("Abacus Dev is still running. Kept the current build.")
        exit(1)
    }
}

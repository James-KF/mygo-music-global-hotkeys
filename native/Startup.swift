import Foundation

let job = "dev.mygo.global-hotkeys"
let agentFile = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent("Library/LaunchAgents/\(job).plist")
let installedHelper = base.appendingPathComponent("plugins/global-hotkeys/bin/hotkeys")
let domain = "gui/\(getuid())"

func launchctl(_ arguments: [String]) throws -> Bool {
    let command = Process()
    command.executableURL = URL(fileURLWithPath: "/bin/launchctl")
    command.arguments = arguments
    command.standardOutput = FileHandle.nullDevice
    command.standardError = FileHandle.nullDevice
    try command.run()
    command.waitUntilExit()
    return command.terminationStatus == 0
}

func setStartup(_ enable: Bool) throws {
    let fm = FileManager.default
    guard Bundle.main.executableURL?.resolvingSymlinksInPath() == installedHelper.resolvingSymlinksInPath() else {
        throw Failure.unavailable
    }
    let exists = fm.fileExists(atPath: agentFile.path)
    if exists {
        let data = try Data(contentsOf: agentFile)
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String:Any]
        guard plist?["Label"] as? String == job,
              plist?["ProgramArguments"] as? [String] == [installedHelper.path] else {throw Failure.refused}
    }
    let loaded = try launchctl(["print",domain+"/"+job])
    if !enable {
        guard exists else { return }
        if loaded {guard try launchctl(["bootout",domain+"/"+job]) else {throw Failure.refused}}
        try fm.removeItem(at: agentFile)
        return
    }
    if !exists {
        guard !loaded else {throw Failure.refused}
        try fm.createDirectory(at: agentFile.deletingLastPathComponent(),withIntermediateDirectories:true)
        let spec: [String:Any] = [
            "Label": job, "ProgramArguments": [installedHelper.path],
            "WatchPaths": [socketURL.path, dataDir.path], "RunAtLoad": true, "ThrottleInterval": 2
        ]
        try PropertyListSerialization.data(fromPropertyList:spec,format:.xml,options:0)
            .write(to:agentFile,options:.withoutOverwriting)
    }
    if !loaded {
        do {
            guard try launchctl(["bootstrap",domain,agentFile.path]) else {throw Failure.refused}
        } catch {
            if !exists {try? fm.removeItem(at:agentFile)}
            throw error
        }
    }
}

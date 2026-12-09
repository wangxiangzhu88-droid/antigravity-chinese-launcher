import Foundation
import CryptoKit
import Darwin

struct InstallError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

let files = FileManager.default
let google = URL(fileURLWithPath: "/Applications/Antigravity.app", isDirectory: true)
let store = files.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/HanDock/managed")
let appName = "Antigravity 中文启动"
let installed = files.homeDirectoryForCurrentUser.appendingPathComponent("Applications").appendingPathComponent(appName + ".app")
let repo = "antigravity-cn-community/Antigravity-Chinese-Localization"
let nodeVersion = "24.23.0"
#if arch(arm64)
let architecture = "arm64"
let nodeDigest = "fceeebf57c1f4f18aa6aa92114e60e3a55fa8a31210fffac52a2886b24a957c6"
#elseif arch(x86_64)
let architecture = "x64"
let nodeDigest = "fea7684ed898b204119a840a8283e7062eb61c5a185c1965996d2ebfc36ef666"
#endif
let nodeFolder = "node-v" + nodeVersion + "-darwin-" + architecture
let runtime = store.appendingPathComponent(nodeFolder).appendingPathComponent("bin/node")
let packages = store.appendingPathComponent("packages")
let currentFile = store.appendingPathComponent("current")

func run(_ binary: String, _ arguments: [String], output: URL? = nil) throws {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: binary)
    p.arguments = arguments
    p.standardError = FileHandle.standardError
    var handle: FileHandle?
    if let output {
        guard files.createFile(atPath: output.path, contents: nil) else { throw InstallError("无法写入临时文件") }
        handle = try FileHandle(forWritingTo: output)
    }
    defer { try? handle?.close() }
    p.standardOutput = handle ?? FileHandle.nullDevice
    try p.run()
    p.waitUntilExit()
    guard p.terminationStatus == 0 else { throw InstallError("文件校验或解包失败（" + p.executableURL!.lastPathComponent + "）。请重新安装。") }
}

func withTemp<T>(in parent: URL, _ action: (URL) throws -> T) throws -> T {
    let tmp = parent.appendingPathComponent(".install-" + UUID().uuidString)
    try files.createDirectory(at: tmp, withIntermediateDirectories: true)
    defer { try? files.removeItem(at: tmp) }
    return try action(tmp)
}

func locked<T>(_ body: () throws -> T) throws -> T {
    try files.createDirectory(at: store, withIntermediateDirectories: true)
    let fd = open(store.appendingPathComponent("install.lock").path, O_CREAT | O_RDWR, 0o600)
    guard fd >= 0 else { throw InstallError("无法写入当前用户的资源库。") }
    defer { close(fd) }
    guard flock(fd, LOCK_EX | LOCK_NB) == 0 else { throw InstallError("另一个安装或更新正在进行，请稍后再试。") }
    return try body()
}

func validVersion(_ value: String) -> Bool {
    value.range(of: #"^[0-9]+(?:\.[0-9]+){2,3}$"#, options: .regularExpression) != nil
}

func clientVersion() throws -> String {
    guard let app = Bundle(url: google), app.bundleIdentifier == "com.google.antigravity",
          let v = app.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String, validVersion(v)
    else { throw InstallError("请先将 Google 原版 Antigravity 安装到「应用程序」，再重新打开安装器。") }
    return v
}

func fetch(_ address: String, timeout: TimeInterval, maxBytes: Int) throws -> Data {
    guard let url = URL(string: address), url.scheme == "https" else { throw InstallError("下载地址无效。") }
    let config = URLSessionConfiguration.ephemeral
    config.timeoutIntervalForRequest = min(20, timeout)
    config.timeoutIntervalForResource = timeout
    let session = URLSession(configuration: config)
    defer { session.finishTasksAndInvalidate() }
    var req = URLRequest(url: url)
    req.setValue("Antigravity-Chinese-Launcher-Installer", forHTTPHeaderField: "User-Agent")
    let done = DispatchSemaphore(value: 0)
    final class Box: @unchecked Sendable { var result: Result<Data, Error>? }
    let box = Box()
    let task = session.dataTask(with: req) { data, response, error in
        defer { done.signal() }
        if let error { box.result = .failure(error); return }
        guard let http = response as? HTTPURLResponse, http.statusCode == 200, http.url?.scheme == "https",
              let data, !data.isEmpty, data.count <= maxBytes else {
            box.result = .failure(InstallError("无法取得 " + (url.host ?? "") + " 的发布文件（HTTP " + String((response as? HTTPURLResponse)?.statusCode ?? 0) + "）。"))
            return
        }
        box.result = .success(data)
    }
    task.resume()
    guard done.wait(timeout: .now() + timeout + 2) == .success, let result = box.result else {
        task.cancel(); throw InstallError("下载超时，请检查网络后重试。")
    }
    return try result.get()
}

func download(_ url: String, sha: String, output: URL, limit: Int, timeout: TimeInterval = 120) throws {
    let data = try fetch(url, timeout: timeout, maxBytes: limit)
    let actual = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    guard actual == sha.lowercased() else { throw InstallError("下载文件的 SHA-256 不匹配。请稍后重试。") }
    try data.write(to: output)
}

func ensureNode() throws {
    if files.isExecutableFile(atPath: runtime.path) { return }
    try withTemp(in: store) { tmp in
        let archive = tmp.appendingPathComponent("runtime.tar.gz")
        try download("https://nodejs.org/dist/v" + nodeVersion + "/" + nodeFolder + ".tar.gz",
                     sha: nodeDigest, output: archive, limit: 100 * 1024 * 1024)
        try run("/usr/bin/tar", ["-xzf",archive.path,"-C",tmp.path,nodeFolder+"/bin/node",nodeFolder+"/LICENSE"])
        let staged = tmp.appendingPathComponent(nodeFolder)
        try run(staged.appendingPathComponent("bin/node").path, ["--version"])
        try files.moveItem(at: staged, to: runtime.deletingLastPathComponent().deletingLastPathComponent())
    }
}

struct Asset: Decodable { let name: String; let browser_download_url: String; let digest: String? }
struct Release: Decodable { let tag_name: String; let draft: Bool; let prerelease: Bool; let assets: [Asset] }

func findRelease(_ v: String) throws -> Release {
    let api = "https://api.github.com/repos/" + repo + "/releases"
    let raw = try fetch(api+"?per_page=100", timeout: 16, maxBytes: 8*1024*1024)
    let entries = try JSONDecoder().decode([Release].self, from: raw)
    let tag = "v"+v
    func revision(_ r: Release) -> Int? {
        if r.draft || r.prerelease {return nil}
        if r.tag_name == tag {return 0}
        guard r.tag_name.hasPrefix(tag+".") else {return nil}
        let suffix = r.tag_name.dropFirst(tag.count+1)
        guard !suffix.isEmpty, suffix.allSatisfy({$0.isASCII && $0.isNumber}) else {return nil}
        return Int(suffix)
    }
    if let candidate = entries.compactMap({ r in revision(r).map { ($0,r) } }).max(by: { $0.0 < $1.0 }) {return candidate.1}
    if entries.count == 100, let raw = try? fetch(api+"/tags/"+tag, timeout: 12, maxBytes: 1024*1024),
       let direct = try? JSONDecoder().decode(Release.self, from: raw), direct.tag_name == tag, revision(direct) != nil {return direct}
    throw InstallError("社区尚未发布适配 Antigravity " + v + " 的汉化包。请等对应版本发布后重试。")
}

let requiredFiles = ["localize.js","LICENSE","src/macos-launch.js","src/dom-translator.js","src/dictionary.js","src/build-injection.js"]
func complete(_ v: String) -> URL? {
    guard validVersion(v) else {return nil}
    let dir = packages.appendingPathComponent(v)
    return requiredFiles.allSatisfy { files.fileExists(atPath: dir.appendingPathComponent($0).path) } ? dir : nil
}

func previousPackage() -> URL? {
    guard let v = try? String(contentsOf: currentFile, encoding: .utf8) else {return nil}
    return complete(v)
}

func selectPackage(_ version: String) throws -> URL {
    try files.createDirectory(at: packages, withIntermediateDirectories: true)
    let dest = packages.appendingPathComponent(version)
    do {
        let r = try findRelease(version)
        let url = "https://github.com/"+repo+"/releases/download/"+r.tag_name+"/default.zip"
        guard let a = r.assets.first(where: {$0.name == "default.zip" && $0.browser_download_url == url}),
              let digest = a.digest, digest.range(of: #"^sha256:[a-fA-F0-9]{64}$"#, options: .regularExpression) != nil
        else { throw InstallError("该发布缺少可验证的 default.zip。") }
        let receipt = ".asset-sha256"
        if complete(version) != nil, (try? String(contentsOf: dest.appendingPathComponent(receipt), encoding: .utf8)) == digest {
            try Data(version.utf8).write(to: currentFile, options: .atomic)
            return dest
        }
        try withTemp(in: packages) { tmp in
            let zip = tmp.appendingPathComponent("default.zip")
            try download(url, sha: String(digest.dropFirst(7)), output: zip, limit: 64*1024*1024)
            let stage = tmp.appendingPathComponent("package")
            try files.createDirectory(at: stage.appendingPathComponent("src"), withIntermediateDirectories: true)
            for name in requiredFiles {
                try run("/usr/bin/unzip", ["-p",zip.path,name], output: stage.appendingPathComponent(name))
            }
            let js = try String(contentsOf: stage.appendingPathComponent("localize.js"), encoding: .utf8)
            let pattern = #"(?m)^const CURRENT_VERSION\s*=\s*['"]"# + NSRegularExpression.escapedPattern(for: version) + #"['"]"#
            guard js.range(of: pattern, options: .regularExpression) != nil && js.contains("--launch-signed") else {
                throw InstallError("汉化包声明的版本与客户端不匹配。")
            }
            try Data(digest.utf8).write(to: stage.appendingPathComponent(receipt))
            if files.fileExists(atPath: dest.path) {
                guard renamex_np(stage.path, dest.path, UInt32(RENAME_SWAP)) == 0 else {throw InstallError("汉化包替换失败。")}
            } else {try files.moveItem(at: stage, to: dest)}
        }
    }
    try Data(version.utf8).write(to: currentFile, options: .atomic)
    return dest
}

let launcherRepo = "wangxiangzhu88-droid/antigravity-chinese-launcher"
let launcherAsset = "Antigravity-Chinese-Launcher-macOS.dmg"

func bundleVersion(_ app: URL) throws -> String {
    let data = try Data(contentsOf: app.appendingPathComponent("Contents/Info.plist"))
    guard let info = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
          info["CFBundleIdentifier"] as? String == "community.handock.launcher",
          let version = info["CFBundleShortVersionString"] as? String, validVersion(version)
    else {throw InstallError("启动器标识或版本无效。")}
    return version
}

func updateLauncher() throws -> Bool {
    let current = try bundleVersion(installed)
    let metadata = try fetch("https://api.github.com/repos/"+launcherRepo+"/releases/latest", timeout: 5, maxBytes: 1024*1024)
    let release = try JSONDecoder().decode(Release.self, from: metadata)
    let version = String(release.tag_name.dropFirst())
    guard !release.draft, !release.prerelease, release.tag_name == "v"+version, validVersion(version),
          current.compare(version, options: .numeric) == .orderedAscending else {return false}
    let url = "https://github.com/"+launcherRepo+"/releases/download/"+release.tag_name+"/"+launcherAsset
    guard let asset = release.assets.first(where: {$0.name == launcherAsset && $0.browser_download_url == url}),
          let digest = asset.digest, digest.range(of: #"^sha256:[a-fA-F0-9]{64}$"#, options: .regularExpression) != nil
    else {throw InstallError("新版启动器缺少校验信息。")}
    try withTemp(in: installed.deletingLastPathComponent()) { tmp in
        let image = tmp.appendingPathComponent("update.dmg")
        try download(url, sha: String(digest.dropFirst(7)), output: image, limit: 64*1024*1024)
        try applyLauncherImage(image, version: version, destination: installed, temporary: tmp)
    }
    return true
}

func applyLauncherImage(_ image: URL, version: String, destination: URL, temporary: URL) throws {
    let mount = temporary.appendingPathComponent("volume")
    try run("/usr/bin/hdiutil", ["attach","-readonly","-nobrowse","-mountpoint",mount.path,image.path])
    defer {try? run("/usr/bin/hdiutil", ["detach", mount.path])}
    let installer = mount.appendingPathComponent("安装 Antigravity 中文启动.app")
    try run("/usr/bin/codesign", ["--verify","--strict",installer.path])
    let template = installer.appendingPathComponent("Contents/Resources/LauncherTemplate")
    guard try bundleVersion(template) == version else {throw InstallError("安装包版本与发布标签不符。")}
    let stage = temporary.appendingPathComponent(appName+".app")
    try files.copyItem(at: template, to: stage)
    let icon = "Contents/Resources/HanDock.icns"
    try Data(contentsOf: destination.appendingPathComponent(icon)).write(to:stage.appendingPathComponent(icon), options:.atomic)
    try run("/usr/bin/codesign", ["--force","--sign","-",stage.path])
    try run("/usr/bin/codesign", ["--verify","--strict",stage.path])
    guard renamex_np(stage.path, destination.path, UInt32(RENAME_SWAP)) == 0 else {throw InstallError("启动器更新失败。")}
}

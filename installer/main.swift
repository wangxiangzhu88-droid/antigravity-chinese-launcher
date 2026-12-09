import AppKit
import Darwin

func requireOfficial() throws {
    guard let p = Bundle(url: google), p.bundleIdentifier == "com.google.antigravity" else {throw InstallError("未检测到 Google 原版客户端。")}
    try run("/usr/bin/codesign", ["--verify","--strict","-R=identifier \"com.google.antigravity\" and anchor apple generic and certificate leaf[subject.OU] = \"EQHXZ8M8AV\"",google.path])
}

func nativeIcon() throws -> URL {
    guard let name = Bundle(url: google)?.object(forInfoDictionaryKey: "CFBundleIconFile") as? String,
          !name.isEmpty, (name as NSString).lastPathComponent == name else {throw InstallError("未找到本机原图标，请选择「引语」。")}
    let url = google.appendingPathComponent("Contents/Resources").appendingPathComponent(name.hasSuffix(".icns") ? name : name+".icns")
    guard try Data(contentsOf: url).prefix(4) == Data("icns".utf8) else {throw InstallError("本机图标格式不受支持，请选择「引语」。")}
    return url
}

func install(useLocal: Bool, progress: (String) -> Void) throws {
    let version = try clientVersion()
    try requireOfficial()
    let template = Bundle.main.resourceURL!.appendingPathComponent("LauncherTemplate")
    let icon = useLocal ? try nativeIcon() : nil
    let parent = installed.deletingLastPathComponent()
    try files.createDirectory(at: parent,withIntermediateDirectories:true)
    if files.fileExists(atPath: installed.path) {
        guard (try installed.resourceValues(forKeys:[.isSymbolicLinkKey])).isSymbolicLink != true,
              Bundle(url:installed)?.bundleIdentifier=="community.handock.launcher" else {throw InstallError("个人应用程序文件夹中已有同名应用。请先移走它，再安装。")}
        if NSWorkspace.shared.runningApplications.contains(where: {$0.bundleURL?.standardizedFileURL == installed.standardizedFileURL}) { throw InstallError("请先保存工作并正常退出正在使用的中文启动器。") }
    }
    try locked {
        progress("正在匹配并校验 Antigravity " + version + " 的汉化包…")
        _ = try selectPackage(version)
        progress("正在准备本机运行环境，首次安装需要联网…")
        try ensureNode()
        progress("正在安装所选图标并验证启动器…")
        try withTemp(in: parent) { tmp in
            let staged = tmp.appendingPathComponent(appName+".app")
            try files.copyItem(at: template, to: staged)
            if let icon {
                let dest = staged.appendingPathComponent("Contents/Resources/HanDock.icns")
                try Data(contentsOf:icon).write(to:dest,options:.atomic)
            }
            try run("/usr/bin/codesign",["--force","--sign","-",staged.path])
            try run("/usr/bin/codesign",["--verify","--strict",staged.path])
            if files.fileExists(atPath: installed.path) {
                guard renamex_np(staged.path, installed.path, UInt32(RENAME_SWAP)) == 0 else {throw InstallError("替换旧版本失败，现有启动器仍可使用。")}
            } else { try files.moveItem(at: staged, to: installed) }
        }
    }
}

if CommandLine.arguments.dropFirst().first == "--update-launcher" {
    do {exit(try locked {try updateLauncher()} ? 0 : 1)}
    catch {FileHandle.standardError.write(Data(error.localizedDescription.utf8));exit(1)}
}

if CommandLine.arguments.dropFirst().first == "--session-paths" {
    do {
        let v = try clientVersion()
        guard files.isExecutableFile(atPath: runtime.path) else {throw InstallError("运行环境缺失，请重新运行图形安装器。")}
        let pack: URL
        do {pack = try locked {try selectPackage(v)}}
        catch {guard let previous = complete(v) ?? previousPackage() else {throw error};pack = previous}
        print(runtime.path);print(pack.path)
    } catch {FileHandle.standardError.write(Data(error.localizedDescription.utf8));exit(1)}
    exit(0)
}

final class Installer: NSObject, NSApplicationDelegate {
    var panel: NSPanel?
    let status = NSTextField(labelWithString:"")
    func message(_ title: String, _ detail: String) {
        let alert = NSAlert();alert.messageText=title;alert.informativeText=detail;alert.addButton(withTitle:"好");alert.runModal()
    }
    func applicationDidFinishLaunching(_ notice: Notification) {
        NSApp.activate(ignoringOtherApps:true)
        do {_ = try clientVersion()} catch {message("未找到反重力原版",error.localizedDescription); NSApp.terminate(nil);return}
        let alert=NSAlert()
        alert.messageText="选择中文启动器的图标"
        alert.informativeText="安装器会为本机反重力匹配社区汉化包，校验后安装到个人「应用程序」。首次安装需要联网。"
        alert.addButton(withTitle:"用「引语」安装");alert.addButton(withTitle:"用本机原图标安装");alert.addButton(withTitle:"取消")
        let preview=NSStackView();preview.orientation = .horizontal;preview.spacing=24
        let own=Bundle.main.resourceURL!.appendingPathComponent("HanDock.icns")
        for (title,icon) in [("引语",NSImage(contentsOf:own)),("本机原图标",NSWorkspace.shared.icon(forFile:google.path))] {
            let im=NSImageView();im.image=icon;im.imageScaling = .scaleProportionallyUpOrDown
            im.widthAnchor.constraint(equalToConstant:56).isActive=true;im.heightAnchor.constraint(equalToConstant:56).isActive=true
            let col=NSStackView(views:[im,NSTextField(labelWithString:title)]);col.orientation = .vertical;col.spacing=4;preview.addArrangedSubview(col)
        }
        preview.frame=NSRect(x:0,y:0,width:240,height:82);alert.accessoryView=preview
        let answer=alert.runModal()
        guard answer == .alertFirstButtonReturn || answer == .alertSecondButtonReturn else {NSApp.terminate(nil);return}
        let local=answer == .alertSecondButtonReturn
        let window=NSPanel(contentRect:NSRect(x:0,y:0,width:440,height:100),styleMask:[.titled],backing:.buffered,defer:false)
        window.title="安装 Antigravity 中文启动"
        let spinner=NSProgressIndicator();spinner.style = .spinning;spinner.startAnimation(nil)
        let row=NSStackView(views:[spinner,status]);row.spacing=12;row.frame=NSRect(x:20,y:25,width:400,height:48)
        status.stringValue="正在验证 Google 原版客户端…";status.lineBreakMode = .byWordWrapping;status.maximumNumberOfLines=2
        window.contentView?.addSubview(row);panel=window;window.center();window.makeKeyAndOrderFront(nil)
        DispatchQueue.global(qos:.userInitiated).async {
            do {
                try install(useLocal:local) { text in DispatchQueue.main.async {self.status.stringValue=text} }
                DispatchQueue.main.async {self.finish()}
            } catch {
                DispatchQueue.main.async {self.panel?.orderOut(nil);self.message("安装未完成",error.localizedDescription);NSApp.terminate(nil)}
            }
        }
    }
    func finish() {
        panel?.orderOut(nil)
        let a=NSAlert();a.messageText="安装完成"
        a.informativeText="已安装到个人「应用程序」。如果 Google 原版正在运行，请先正常退出，再打开中文版。需要固定图标时，右键运行中的 Dock 图标，选「选项 → 在程序坞中保留」。"
        a.addButton(withTitle:"打开中文版");a.addButton(withTitle:"完成")
        if a.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.openApplication(at:installed,configuration:NSWorkspace.OpenConfiguration()){ _,error in
                DispatchQueue.main.async { if let error {self.message("打开失败",error.localizedDescription)};NSApp.terminate(nil) }
            }
        } else {NSApp.terminate(nil)}
    }
}
let application=NSApplication.shared
application.setActivationPolicy(.regular)
let delegate=Installer()
application.delegate=delegate
application.run()

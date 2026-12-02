import SwiftUI

struct TerminalView: View {
    let font: AppFont; let onExit: () -> Void
    @State private var lines: [String] = []
    @State private var input = ""
    @State private var showMatrix = false
    @State private var panicGen = 0
    var body: some View {
        VStack(spacing: 0) {
            HStack { Button(action: onExit) { Text("←").font(font.font(size: 24)).foregroundStyle(.white).frame(width: 48, height: 48) }.buttonStyle(.plain); Text("Shhware / terminal").font(font.font(size: 15)).foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading) }.frame(height: 48).background(Color.black)
            Divider().background(Color(hex: "333333"))
            CatView(theme: .shhware, onTap: {}).frame(height: 64)
            Divider().background(Color(hex: "333333"))
            if !showMatrix { ScrollViewReader { pr in ScrollView { Text(lines.joined(separator: "\n")).font(font.font(size: 13)).foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 8).id("bot") }.background(Color.black).onChange(of: lines.count) { pr.scrollTo("bot", anchor: .bottom) } } }
            Divider().background(Color(hex: "333333"))
            HStack(spacing: 0) { Text("$ ").font(font.font(size: 15)).foregroundStyle(.white).padding(.leading, 12); TextField("help", text: $input, onCommit: submit).font(font.font(size: 15)).foregroundStyle(.white).tint(.white).textInputAutocapitalization(.never).disableAutocorrection(true).frame(height: 48).padding(.horizontal, 4); Button(action: submit) { Text("↵").font(font.font(size: 22)).foregroundStyle(.white).frame(width: 48, height: 48) }.buttonStyle(.plain) }.background(Color.black)
        }.background(Color.black).onAppear { append("shh-schedule / virtual shell\nType 'help' to list commands.\nNo system shell access.\n") }.fullScreenCover(isPresented: $showMatrix) { MatrixRainView(onExit: { showMatrix = false }) }
    }
    func submit() { let cmd = input.trimmingCharacters(in: .whitespacesAndNewlines); input = ""; guard !cmd.isEmpty else { return }; let l = cmd.lowercased(); if showMatrix && l == "q" { showMatrix = false; return }; append("$ \(cmd)"); switch l { case "help": append("help      list commands\ncat       meow\nsleep     let the cat sleep\npanic     simulate a kernel panic\nfastfetch show device info\ncmatrix   digital rain (q to stop)\npropaganda GNU/Linux department\nclear     clear screen\nexit      return to schedule"); case "cat": append("meow"); case "sleep": append("zzz... (30s)"); case "fastfetch": append(fastfetch()); case "cmatrix": showMatrix = true; case "propaganda", "propoganda": append(propaganda()); case "panic": simulatePanic(); case "clear": panicGen += 1; lines.removeAll(); case "exit": onExit(); default: append("command not found: \(cmd)") } }
    func append(_ s: String) { lines.append(contentsOf: s.split(separator: "\n").map(String.init)); while lines.count > 160 { lines.removeFirst() } }
    func fastfetch() -> String { let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown"; let mem = ProcessInfo.processInfo.physicalMemory; let gib = 1024.0*1024*1024; let up = ProcessInfo.processInfo.systemUptime; let h = Int(up/3600), m = Int(up.truncatingRemainder(dividingBy: 3600)/60); return "shh@ios\n-------\nOS: iOS \(UIDevice.current.systemVersion)\nHost: \(UIDevice.current.model)\nKernel: \(ProcessInfo.processInfo.operatingSystemVersionString)\nApp: shh-schedule \(v)\nTheme: Shhware\nShell: virtual\nCPU: \(ProcessInfo.processInfo.activeProcessorCount) available processors\nMemory: \(String(format: "%.1f", Double(mem)/gib)) GiB\nUptime: \(h)h \(m)m" }
    func propaganda() -> String { "GNU/Linux Department\n====================\nUnofficial student department.\n\nRead the man pages.\nCompile your dreams.\nFree your software.\nKeep your system simple.\n\nWindows updates? We have lectures.\nmacOS? Nice terminal. Almost.\n\nStudents of all distros, unite!\nGNU/Linux Department is accepting recruits." }
    func simulatePanic() { let g = panicGen+1; panicGen = g; append("[ simulated ] Kernel panic - not syncing"); append("[ simulated ] Attempted to kill init!"); DispatchQueue.main.asyncAfter(deadline: .now()+1) { if self.panicGen == g { self.append("[ recovery ] virtual shell restored") } } }
}
struct MatrixRainView: View { let onExit: () -> Void; var body: some View { ZStack { Color.black.ignoresSafeArea(); VStack { Spacer(); Button(action: onExit) { Text("[ q / stop ]").font(.system(size: 13, design: .monospaced)).foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 12) }.buttonStyle(.plain).background(Color.black) } } }
}

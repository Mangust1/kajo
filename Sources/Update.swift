import AppKit
import SwiftUI

// "New version available": asks GitHub once a day for the latest release and, when it is newer
// than the running app, the panel shows one row with a link to the release page.
// No download or self-replace; the user installs the DMG by hand.
// `"updateCheck": false` in config.json turns it off (read once at launch, like the other keys).
let updateCheck = (appConfig["updateCheck"] as? Bool) ?? true

final class UpdateModel: ObservableObject {
    struct Release: Equatable { let version: String; let url: URL }
    @Published private(set) var available: Release?

    private static let api = URL(string: "https://api.github.com/repos/Mangust1/kajo/releases/latest")!
    private static let skippedKey = "updateSkippedVersion"
    private var timer: Timer?

    init() {
        guard updateCheck else { return }
        check()
        timer = Timer.scheduledTimer(withTimeInterval: 24 * 60 * 60, repeats: true) { [weak self] _ in self?.check() }
    }

    /// One GET, silent on every failure (no release yet = 404), no retries; the next try is tomorrow.
    func check() {
        var req = URLRequest(url: Self.api, timeoutInterval: 10)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        URLSession.shared.dataTask(with: req) { [weak self] data, resp, _ in
            guard (resp as? HTTPURLResponse)?.statusCode == 200, let data,
                  let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tag = j["tag_name"] as? String,
                  let link = (j["html_url"] as? String).flatMap(URL.init(string:)),
                  link.scheme == "https", link.host?.lowercased() == "github.com"   // never open arbitrary URLs from the reply
            else { return }
            let remote = tag.hasPrefix("v") || tag.hasPrefix("V") ? String(tag.dropFirst()) : tag
            let local = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
            guard Self.isNewer(remote, than: local),
                  UserDefaults.standard.string(forKey: Self.skippedKey) != remote else { return }
            DispatchQueue.main.async { self?.available = Release(version: remote, url: link) }
        }.resume()
    }

    func skip() {
        guard let a = available else { return }
        UserDefaults.standard.set(a.version, forKey: Self.skippedKey)
        available = nil
    }

    /// Numeric per dot-separated component, missing components count as 0.
    /// Any non-numeric component (e.g. "0.51.0-beta.1") makes the remote not newer: pre-releases are ignored.
    /// No "v" prefix handling here; the caller strips it.
    static func isNewer(_ remote: String, than local: String) -> Bool {
        func parts(_ s: String) -> [Int]? {
            let p = s.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
            return p.contains(where: { $0 == nil }) ? nil : p.map { $0! }
        }
        guard let r = parts(remote), let l = parts(local) else { return false }
        for i in 0..<max(r.count, l.count) {
            let a = i < r.count ? r[i] : 0, b = i < l.count ? l[i] : 0
            if a != b { return a > b }
        }
        return false
    }
}

/// Thin row at the bottom of the panel's content column, only while a newer release is offered.
struct UpdateRow: View {
    @ObservedObject var model: UpdateModel

    var body: some View {
        if let a = model.available {
            HStack(spacing: 8) {
                Image(systemName: "arrow.down.circle").frame(width: 20)
                Text("Kajo \(a.version) is available").lineLimit(1)
                Spacer(minLength: 0)
                Button("Download") { NSWorkspace.shared.open(a.url) }
                    .buttonStyle(.plain)
                    .foregroundStyle(Gruv.aqua)
                Button { model.skip() } label: { Image(systemName: "xmark") }
                    .buttonStyle(.plain)
                    .foregroundStyle(Gruv.fg4)
                    .help("Skip this version")
            }
            .font(.callout)
            .foregroundStyle(Gruv.yellow)
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
        }
    }
}

#if DEBUG
func _updateVersionSelfCheck() {
    assert(UpdateModel.isNewer("0.51.0", than: "0.50.5"))
    assert(UpdateModel.isNewer("0.50.10", than: "0.50.9"))
    assert(!UpdateModel.isNewer("0.50.5", than: "0.50.5"))
    assert(!UpdateModel.isNewer("0.50", than: "0.50.5"))
    assert(UpdateModel.isNewer("0.51", than: "0.50.5"))
    assert(!UpdateModel.isNewer("0.51.0-beta.1", than: "0.50.5"))
    assert(!UpdateModel.isNewer("v0.51.0", than: "0.50.5"), "the caller strips the v")
}
#endif

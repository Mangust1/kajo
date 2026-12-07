import Foundation

// MARK: - Hours TL;DR: what the Hours window shows, sorted into themes by the local model, as a table for Scratch
//
// The model only sorts task numbers into themes and writes the texts. Kajo adds up the hours, so the
// rows always sum to the total. Task texts go to the oMLX server from ai.json (the Mac itself by default).

enum HoursSummary {
    struct Item { let text: String; let seconds: TimeInterval }
    struct Row { let theme: String; let seconds: TimeInterval; let what: String }
    struct Fail: LocalizedError { let errorDescription: String?; init(_ s: String) { errorDescription = s } }

    /// Distinct task texts (trimmed, case-insensitive) with their summed time, longest first.
    static func items(from entries: [TimeEntry]) -> [Item] {
        var order: [String] = [], sum: [String: TimeInterval] = [:], shown: [String: String] = [:]
        for e in entries where e.end != nil {
            let t = e.task.trimmingCharacters(in: .whitespacesAndNewlines), k = t.lowercased()
            if sum[k] == nil { order.append(k); shown[k] = t }
            sum[k, default: 0] += e.seconds
        }
        return order.map { Item(text: shown[$0]!, seconds: sum[$0]!) }.sorted { $0.seconds > $1.seconds }
    }

    static func hours(_ s: TimeInterval) -> String {
        let str = String(format: "%.1f", s / 3600)
        return str.hasSuffix(".0") ? String(str.dropLast(2)) : str
    }

    static func prompt(_ items: [Item]) -> String {
        let list = items.enumerated().map { "\($0.offset + 1). \($0.element.text.isEmpty ? "(no description)" : $0.element.text) (\(hours($0.element.seconds)) h)" }
        return """
        Below are a consultant's logged work tasks for one period, numbered, with hours.
        Sort them into themes for a monthly report: as many as the work really has (usually 5 to 12), each one a distinct
        piece of work, not a vague bucket. Every task number goes into exactly one theme.
        For each theme write "what": the concrete things that were done, naming the systems, components, tickets and
        outcomes that appear in the tasks. Up to 45 words, specific, no filler such as "various tasks" or "worked on".
        Reply with JSON only, in this shape:
        {"themes":[{"name":"specific theme name, at most 5 words","what":"...","tasks":[1,2]}],"oneliner":"one sentence naming the two or three biggest things of the period"}
        Write in English. No text outside the JSON.

        \(list.joined(separator: "\n"))
        """
    }

    /// The model's reply → rows, largest first. A task counts once (the first theme that names it);
    /// tasks the model left out land in Misc. nil = the reply was not the JSON asked for.
    static func rows(reply: String, items: [Item]) -> (rows: [Row], oneliner: String)? {
        guard let a = reply.firstIndex(of: "{"), let b = reply.lastIndex(of: "}"), a < b,
              let j = try? JSONSerialization.jsonObject(with: Data(reply[a...b].utf8)) as? [String: Any],
              let themes = j["themes"] as? [[String: Any]] else { return nil }
        var used = Set<Int>(), rows: [Row] = []
        for t in themes {
            let idx = (t["tasks"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.intValue }
                .filter { $0 >= 1 && $0 <= items.count && used.insert($0).inserted }
            guard !idx.isEmpty else { continue }
            rows.append(Row(theme: t["name"] as? String ?? "—", seconds: idx.reduce(0) { $0 + items[$1 - 1].seconds },
                            what: t["what"] as? String ?? ""))
        }
        rows.sort { $0.seconds > $1.seconds }
        let left = items.indices.filter { !used.contains($0 + 1) }
        if !left.isEmpty {
            let names = left.prefix(4).map { items[$0].text.isEmpty ? "—" : items[$0].text }.joined(separator: "; ")
            rows.append(Row(theme: "Misc", seconds: left.reduce(0) { $0 + items[$1].seconds }, what: names + (left.count > 4 ? " …" : "")))
        }
        return (rows, j["oneliner"] as? String ?? "")
    }

    /// Word wrap; a word longer than the width is cut.
    static func wrap(_ s: String, _ width: Int) -> [String] {
        var lines: [String] = [], line = ""
        for var word in s.split(whereSeparator: { $0.isWhitespace }).map(String.init) {
            while word.count > width {
                if !line.isEmpty { lines.append(line); line = "" }
                lines.append(String(word.prefix(width))); word = String(word.dropFirst(width))
            }
            if line.isEmpty { line = word }
            else if line.count + 1 + word.count <= width { line += " " + word }
            else { lines.append(line); line = word }
        }
        if !line.isEmpty || lines.isEmpty { lines.append(line) }
        return lines
    }

    // ponytail: widths count characters, so an emoji or a CJK character in a task pushes its row's border one cell out.
    static func table(_ rows: [Row]) -> String {
        let head = ["Theme", "~h", "What"]
        let cells = rows.map { [wrap($0.theme, 28), [hours($0.seconds)], wrap($0.what, 90)] }
        let w = (0..<3).map { c in max(head[c].count, cells.map { $0[c].map(\.count).max() ?? 0 }.max() ?? 0) }
        func rule(_ l: String, _ m: String, _ r: String) -> String { l + w.map { String(repeating: "─", count: $0 + 2) }.joined(separator: m) + r }
        func pad(_ s: String, _ n: Int, centre: Bool = false) -> String {
            let gap = max(0, n - s.count), lead = centre ? gap / 2 : 0
            return String(repeating: " ", count: lead) + s + String(repeating: " ", count: gap - lead)
        }
        func line(_ c: [String], centre: Bool = false) -> String { "│" + (0..<3).map { " " + pad(c[$0], w[$0], centre: centre || $0 == 1) + " " }.joined(separator: "│") + "│" }
        var out = [rule("┌", "┬", "┐"), line(head, centre: true)]
        for r in cells {
            out.append(rule("├", "┼", "┤"))
            for i in 0..<(r.map(\.count).max() ?? 1) { out.append(line(r.map { i < $0.count ? $0[i] : "" })) }
        }
        out.append(rule("└", "┴", "┘"))
        return out.joined(separator: "\n")
    }

    /// One chat completion from the oMLX server of the AI tab (ai.json "omlxURL", key from oMLX's own settings).
    static func ask(_ prompt: String) async throws -> String {
        let cfg = loadConfigJSON("ai.json")
        guard let url = URL(string: (cfg["omlxURL"] as? String ?? "http://127.0.0.1:8000") + "/v1/chat/completions") else { throw Fail("bad oMLX URL in ai.json") }
        var req = URLRequest(url: url, timeoutInterval: 180)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let data = FileManager.default.contents(atPath: NSHomeDirectory() + "/.omlx/settings.json"),
           let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let key = (j["auth"] as? [String: Any])?["api_key"] as? String, !key.isEmpty {
            req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": cfg["summaryModel"] as? String ?? "gemma-4-26b-a4b-it-4bit",
            "messages": [["role": "user", "content": prompt]],
            "temperature": 0.2, "max_tokens": 6000,
        ] as [String: Any])
        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else { throw Fail("HTTP \(code) \(String(data: data.prefix(120), encoding: .utf8) ?? "")") }
        guard let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let text = ((j["choices"] as? [[String: Any]])?.first?["message"] as? [String: Any])?["content"] as? String
        else { throw Fail("no text in the reply") }
        return text
    }

    /// The whole text for Scratch. project: nil = all projects, "" = entries without one.
    /// If the model fails, the heading and total still come back, with the reason.
    static func make(period: String, project: String?, entries: [TimeEntry]) async -> String {
        let items = items(from: entries)
        let scope = project.map { " for " + ($0.isEmpty ? "entries without a project" : $0) } ?? ", all projects"
        var out = "\(period)\(scope), \(hours(items.reduce(0) { $0 + $1.seconds })) h total."
        guard !items.isEmpty else { return out + " No entries." }
        do {
            guard let r = rows(reply: try await ask(prompt(items)), items: items) else { throw Fail("its reply was not the JSON asked for") }
            out += " By theme (hours approximate: each task counts in one theme):\n\n" + table(r.rows) + "\n\nOne-liner: " + r.oneliner
        } catch {
            out += "\n(No themes: the local model failed: \(error.localizedDescription))"
        }
        return out
    }
}

#if DEBUG
func _hoursSummarySelfCheck() {
    let items = [HoursSummary.Item(text: "alpha", seconds: 7200), .init(text: "beta", seconds: 3600), .init(text: "gamma", seconds: 1800)]
    // fenced reply, task 1 named twice (counts once), task 9 does not exist, task 3 left out → Misc
    let reply = "```json\n{\"themes\":[{\"name\":\"B\",\"what\":\"b\",\"tasks\":[2,1]},{\"name\":\"A\",\"what\":\"a\",\"tasks\":[1,9]}],\"oneliner\":\"x\"}\n```"
    let r = HoursSummary.rows(reply: reply, items: items)!
    assert(r.rows.map(\.theme) == ["B", "Misc"] && r.oneliner == "x", "themes, duplicates and leftovers")
    assert(r.rows.reduce(0) { $0 + $1.seconds } == 12600, "rows add up to the total")
    assert(HoursSummary.rows(reply: "sorry", items: items) == nil, "not JSON")
    assert(HoursSummary.wrap("aa bb cccccc", 5) == ["aa bb", "ccccc", "c"], "wrap and cut")
    assert(Set(HoursSummary.table(r.rows).split(separator: "\n").map(\.count)).count == 1, "every table line has the same width")
    assert(HoursSummary.hours(5400) == "1.5" && HoursSummary.hours(7200) == "2", "hours text")
}
#endif

import AppKit
import SwiftUI
import Combine
import CoreAudio
import CoreBluetooth
import IOBluetooth
import IOKit
import IOKit.ps
import CoreWLAN
import CoreLocation
import EventKit
import UniformTypeIdentifiers
import ApplicationServices   // Accessibility API (AXUIElement) for quake window control
import QuartzCore            // CADisplayLink — vsync-synced panel animation

// MARK: - Currency converter

struct Ccy { let code: String; let flag: String }

// The single source of truth (API request, rate table, field rows, Tab/Shift-Tab
// wrap all derive from it). Loaded from currency.json { "currencies": [{code,flag}…] };
// falls back to sane defaults. Codes must be ones open.er-api.com serves
// (~160 ISO codes incl. VND, which the ECB/Frankfurter set lacks).
// EUR is the base and is forced first regardless of config order.
let currencies: [Ccy] = {
    let defaults = [Ccy(code: "EUR", flag: "🇪🇺"), Ccy(code: "GBP", flag: "🇬🇧"),
                    Ccy(code: "THB", flag: "🇹🇭"), Ccy(code: "MYR", flag: "🇲🇾")]
    guard let data = try? Data(contentsOf: URL(fileURLWithPath: kajoConfigDir + "/currency.json")),
          let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let arr = j["currencies"] as? [[String: Any]] else { return defaults }
    var list = arr.compactMap { d -> Ccy? in
        guard let code = (d["code"] as? String)?.uppercased(), !code.isEmpty else { return nil }
        return Ccy(code: code, flag: d["flag"] as? String ?? "")
    }
    guard !list.isEmpty else { return defaults }
    if let i = list.firstIndex(where: { $0.code == "EUR" }) {           // move EUR to front
        if i != 0 { list.insert(list.remove(at: i), at: 0) }
    } else {
        list.insert(Ccy(code: "EUR", flag: "🇪🇺"), at: 0)                // EUR is the base — always present
    }
    return list
}()

final class CurrencyModel: ObservableObject {
    @Published var rates: [String: Double] = ["EUR": 1]   // units per 1 EUR
    @Published var eur: Double = 1                         // source of truth
    @Published var asOf: String = ""                      // rate date from API
    @Published var error: String?                          // shown in the footer instead of silent 0.00s
    private var lastFetch = Date.distantPast

    func refresh(force: Bool = false) {
        // Rates update once a day (free ExchangeRate-API tier, no key) — cache 6h (force bypasses).
        guard force || rates.count < 2 || Date().timeIntervalSince(lastFetch) > 21600 else { return }
        guard let url = URL(string: "https://open.er-api.com/v6/latest/EUR") else { return }
        lastFetch = Date()
        URLSession.shared.dataTask(with: url) { [weak self] data, resp, err in
            guard let data, (resp as? HTTPURLResponse)?.statusCode == 200,
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let r = obj["rates"] as? [String: Double] else {
                let code = (resp as? HTTPURLResponse)?.statusCode
                let why = err?.localizedDescription ?? (code.map { "HTTP \($0)" } ?? "bad response")
                DispatchQueue.main.async { self?.error = "Rates unavailable: \(why)" }
                return
            }
            var table = r; table["EUR"] = 1
            // "Mon, 26 Oct 2026 00:02:31 +0000" → "26 Oct 2026"
            let date = ((obj["time_last_update_utc"] as? String) ?? "").split(separator: " ").dropFirst().prefix(3).joined(separator: " ")
            let missing = currencies.map(\.code).filter { table[$0] == nil }
            DispatchQueue.main.async {
                self?.rates = table; self?.asOf = date
                self?.error = missing.isEmpty ? nil : "No rate for \(missing.joined(separator: ", ")) — check currency.json"
            }
        }.resume()
    }

    func amount(_ code: String) -> Double { eur * (rates[code] ?? 0) }
    // No rate yet → ignore the edit rather than silently treating the field as EUR.
    func set(_ code: String, _ v: Double) { if let r = rates[code], r > 0 { eur = v / r } }
}

// A typed or pasted amount in any common notation: "3.632.727,00", "3,632,727.00",
// "3 632 727,00", "250.000", "1,5". Both separators present → the last one is the
// decimal mark. One kind repeated → grouping. One separator alone → decimal, unless
// it is not this Mac's decimal mark and exactly three digits follow ("250.000" → 250000).
func parseAmount(_ raw: String, decimalMark: String = Locale.current.decimalSeparator ?? ",") -> Double? {
    var s = raw.filter { !$0.isWhitespace && $0 != "'" && $0 != "\u{2019}" }
    let dots = s.filter { $0 == "." }.count, commas = s.filter { $0 == "," }.count
    var decimal: Character?
    if dots > 0 && commas > 0 {
        decimal = s.lastIndex(of: ".")! > s.lastIndex(of: ",")! ? "." : ","
    } else if dots + commas == 1 {
        let sep: Character = dots == 1 ? "." : ","
        let after = s.distance(from: s.firstIndex(of: sep)!, to: s.endIndex) - 1
        if String(sep) == decimalMark || after != 3 { decimal = sep }
    }
    if let d = decimal, let i = s.lastIndex(of: d) {
        s = s[..<i].filter { $0 != "." && $0 != "," } + "." + s[s.index(after: i)...]
    } else {
        s.removeAll { $0 == "." || $0 == "," }
    }
    return Double(s)
}

#if DEBUG
func _parseAmountSelfCheck() {
    assert(parseAmount("3.632.727,00", decimalMark: ",") == 3632727)
    assert(parseAmount("3,632,727.50", decimalMark: ",") == 3632727.5)
    assert(parseAmount("3\u{a0}632\u{202f}727,25", decimalMark: ",") == 3632727.25)
    assert(parseAmount("250.000", decimalMark: ",") == 250000)
    assert(parseAmount("1,500", decimalMark: ",") == 1.5)
    assert(parseAmount("1,500", decimalMark: ".") == 1500)
    assert(parseAmount("1.5", decimalMark: ",") == 1.5)
    assert(parseAmount("1.234.567", decimalMark: ",") == 1234567)
    assert(parseAmount("42", decimalMark: ",") == 42)
    assert(parseAmount("abc", decimalMark: ",") == nil)
}
#endif

// AppKit field: Tab + Shift-Tab both work in the borderless panel (SwiftUI
// TextField only does forward), and parsing/formatting respects the locale
// decimal separator (comma on a Finnish Mac).
struct CurrencyField: NSViewRepresentable {
    var code: String
    var value: Double
    var onChange: (Double) -> Void

    private static let nf: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f
    }()
    // The borderless panel's key-view loop only links forward, so Shift-Tab is
    // dead. Register each field by code and move focus ourselves.
    // ponytail: 3 entries, process-lifetime, overwritten on rebuild — fine.
    private static var fields: [String: NSTextField] = [:]

    func makeNSView(context: Context) -> NSTextField {
        let tf = NSTextField()
        tf.isBordered = false
        tf.drawsBackground = false
        tf.focusRingType = .none
        tf.alignment = .right
        tf.font = .monospacedDigitSystemFont(ofSize: 18, weight: .medium)
        tf.textColor = NSColor(Gruv.fg0)
        tf.delegate = context.coordinator
        tf.stringValue = Self.nf.string(from: value as NSNumber) ?? ""
        Self.fields[code] = tf
        return tf
    }
    func updateNSView(_ tf: NSTextField, context: Context) {
        context.coordinator.onChange = onChange
        // Don't stomp the field being typed in — only refresh the others.
        if tf.currentEditor() == nil {
            tf.stringValue = Self.nf.string(from: value as NSNumber) ?? ""
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(code: code, onChange: onChange) }

    static func focus(from code: String, step: Int) {
        let codes = currencies.map(\.code)
        guard let i = codes.firstIndex(of: code) else { return }
        let next = codes[(i + step + codes.count) % codes.count]
        guard let tf = fields[next] else { return }
        tf.window?.makeFirstResponder(tf)
        tf.selectText(nil)
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        let code: String
        var onChange: (Double) -> Void
        init(code: String, onChange: @escaping (Double) -> Void) {
            self.code = code; self.onChange = onChange
        }
        func controlTextDidChange(_ note: Notification) {
            guard let tf = note.object as? NSTextField else { return }
            if let v = parseAmount(tf.stringValue) { onChange(v) }
        }
        func control(_ c: NSControl, textView: NSTextView, doCommandBy sel: Selector) -> Bool {
            if sel == #selector(NSResponder.insertBacktab(_:)) {
                CurrencyField.focus(from: code, step: -1); return true
            }
            if sel == #selector(NSResponder.insertTab(_:)) {
                CurrencyField.focus(from: code, step: 1); return true
            }
            return false
        }
    }
}

struct CurrencyTab: View {
    @ObservedObject var model: CurrencyModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(currencies, id: \.code) { c in
                HStack {
                    Text(c.flag + "  " + c.code)
                        .foregroundColor(Gruv.fg2)
                        .frame(width: 76, alignment: .leading)
                    CurrencyField(code: c.code, value: model.amount(c.code)) { model.set(c.code, $0) }
                }
                .padding(10)
                .background(Gruv.bg1)
                .cornerRadius(8)
            }

            Spacer()

            HStack {
                Text(model.error ?? (model.asOf.isEmpty ? "" : "Rates by ExchangeRate-API · \(model.asOf)"))
                    .font(.system(size: 11))
                    .foregroundColor(model.error == nil ? Gruv.fg4 : Gruv.red)
                    .lineLimit(2)
                Spacer()
                Button { model.refresh(force: true) } label: {
                    Image(systemName: "arrow.clockwise")
                        .foregroundColor(Gruv.fg2)
                }
                .buttonStyle(.plain)
                .help("Refresh rates")
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .onAppear { model.refresh() }
    }
}

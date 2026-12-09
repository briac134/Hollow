import Foundation

enum URLParser {
    static func parse(_ input: String, engine: String) -> URL? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if text.contains("://") || text.hasPrefix("about:") {
            guard let url = URL(string: text), url.scheme != nil else { return nil }
            return url
        }
        if !text.contains(where: { $0.isWhitespace }) && (text == "localhost" || text.hasPrefix("localhost:") || text.hasPrefix("127.") || text.hasPrefix("[::1]")) {
            return URL(string: "http://" + text)
        }
        if !text.contains(where: { $0.isWhitespace }) && (text.contains(":") || text.contains(".")) {
            return URL(string: "https://" + text) ?? URL(string: "http://" + text)
        }
        let templates: [String: String] = ["Google":"https://www.google.com/search?q=%@", "DuckDuckGo":"https://duckduckgo.com/?q=%@", "Bing":"https://www.bing.com/search?q=%@"]
        let template = engine == "Custom" ? Settings.shared.customSearchURL : (templates[engine] ?? templates["Google"]!)
        let encoded = text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        return URL(string: template.replacingOccurrences(of: "%@", with: encoded))
    }
}

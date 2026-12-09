import Foundation

enum URLParser {
    static func parse(_ input: String, engine: String) -> URL? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if text.contains("://") || text.hasPrefix("about:") { return URL(string: text) }
        if !text.contains(where: { $0.isWhitespace }) && (text == "localhost" || text.hasPrefix("localhost:") || text.hasPrefix("127.") || text.hasPrefix("[::1]")) {
            return URL(string: "http://" + text)
        }
        if !text.contains(where: { $0.isWhitespace }) && (text.contains(":") || text.contains(".")) {
            return URL(string: "https://" + text) ?? URL(string: "http://" + text)
        }
        let templates: [String: String] = ["Google":"https://www.google.com/search?q=", "DuckDuckGo":"https://duckduckgo.com/?q=", "Bing":"https://www.bing.com/search?q=", "Brave":"https://search.brave.com/search?q=", "Ecosia":"https://www.ecosia.org/search?q="]
        return URL(string: (templates[engine] ?? templates["Google"]!) + (text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""))
    }
}

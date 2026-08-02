import Foundation

struct FillWordFilter {
    // Wörter aus Lars' Anforderungen + häufige deutsche Füllwörter
    private static let words = [
        "ähm", "äh", "hmm", "hm", "öhm", "eh",
        "also", "ne", "nee", "genau", "eigentlich",
        "sozusagen", "quasi", "halt", "irgendwie",
        "eben", "ehrlich gesagt"
    ]

    func filter(_ text: String) -> String {
        var result = text
        for word in Self.words {
            let pattern = "(?i)(?<![\\w])(\(NSRegularExpression.escapedPattern(for: word)))[,]?(?![\\w])"
            if let regex = try? NSRegularExpression(pattern: pattern) {
                let range = NSRange(result.startIndex..., in: result)
                result = regex.stringByReplacingMatches(in: result, range: range, withTemplate: "")
            }
        }
        // Mehrfach-Leerzeichen und führende/nachfolgende Satzzeichen bereinigen
        result = result.replacingOccurrences(of: "\\s{2,}", with: " ", options: .regularExpression)
        result = result.trimmingCharacters(in: .whitespacesAndNewlines.union(.init(charactersIn: ",.")))
        return result
    }
}

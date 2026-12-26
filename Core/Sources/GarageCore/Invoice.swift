import Foundation

// Reading an invoice: from the lines of text a photo, a scan or a PDF gave, the day, the amount to pay and the
// workshop. Only ever a suggestion: the visit form shows what was found and he decides. Swedish and English words.

public enum Invoice {
    public struct Found: Equatable, Sendable {
        public var day: String?
        public var cost: Double?
        public var workshop: String?
        public init(day: String? = nil, cost: Double? = nil, workshop: String? = nil) { self.day = day; self.cost = cost; self.workshop = workshop }
        public var isEmpty: Bool { day == nil && cost == nil && workshop == nil }
    }

    /// `known`: the workshops' names in the app (one of them in the text wins over a guess). `today`: no day after it.
    public static func read(_ lines: [String], known: [String] = [], today: String = Day.today) -> Found {
        let clean = lines.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return Found(day: day(clean, today: today), cost: cost(clean), workshop: workshop(clean, known: known))
    }

    // MARK: The amount

    /// The words that stand before the sum to pay, the surest first.
    static let payWords = ["att betala", "belopp att betala", "to pay", "amount due", "total due", "totalt", "total", "summa", "sum"]
    /// A line with one of these is a part of the sum, not the sum.
    static let partWords = ["exkl", "excl", "netto", "net ", "moms", "vat", "öresavrundning", "rabatt", "discount"]

    static func cost(_ lines: [String]) -> Double? {
        let low = lines.map { $0.lowercased() }
        for word in payWords {
            // From the bottom: the sum to pay stands last.
            for i in low.indices.reversed() {
                guard let at = lines[i].range(of: word, options: .caseInsensitive) else { continue }
                // What follows the word on its line: "Totalt 3 450,00 varav moms 690,00" is 3 450, and
                // "Summa exkl. moms 2 760,00" is not what he paid.
                var after = String(lines[i][at.upperBound...])
                // "… 3 450 kr varav moms 690,00": what follows "varav" is a part of the sum.
                if let cut = after.range(of: "varav", options: .caseInsensitive) ?? after.range(of: "of which", options: .caseInsensitive) { after = String(after[..<cut.lowerBound]) }
                let lead = leadingWords(after.lowercased())
                if partWords.contains(where: { lead.contains($0) }), !lead.contains("inkl"), !lead.contains("incl") { continue }
                let here = amounts(after)
                if let v = amounts(after, needsDecimals: true).first ?? here.first { return v }
                // The amount often stands alone on the line after its word (two columns read one after the other).
                if i + 1 < lines.count {
                    let next = low[i + 1].replacingOccurrences(of: "kr", with: "").replacingOccurrences(of: "sek", with: "")
                    if !hasLetters(next), !next.contains("-"), !next.contains(":"), let v = amounts(lines[i + 1]).first { return v }
                }
            }
        }
        // No word found: the biggest amount written with öre.
        return lines.flatMap { amounts($0, needsDecimals: true) }.max()
    }

    /// The words before the first digit.
    private static func leadingWords(_ s: String) -> String { String(s.prefix { !$0.isNumber }) }

    private static func hasLetters(_ s: String) -> Bool { s.contains(where: \.isLetter) }

    /// Every amount in a line, left to right: "1 249,50", "1249.50", "1.249,50", "3 450". Days are taken out first.
    static func amounts(_ line: String, needsDecimals: Bool = false) -> [Double] {
        // Every kind of space (narrow, thin, no-break) is a space.
        var text = String(line.map { $0.isWhitespace ? " " : $0 })
        // "249:50" is the old way to write öre.
        text = text.replacingOccurrences(of: #"(?<!\d)(\d{3,}):(\d{2})(?!\d)"#, with: "$1,$2", options: .regularExpression)
        // A time ("14:32") and an account number ("123-4567") are never amounts.
        text = text.replacingOccurrences(of: #"(?<!\d)\d{1,2}:\d{2}(?!\d)"#, with: " | ", options: .regularExpression)
        text = text.replacingOccurrences(of: #"\d+-\d+(-\d+)*"#, with: " | ", options: .regularExpression)
        for p in dayPatterns { text = text.replacingOccurrences(of: p, with: " | ", options: .regularExpression) }
        // A percentage is never an amount.
        text = text.replacingOccurrences(of: #"\d+([.,]\d+)?\s*%"#, with: " | ", options: .regularExpression)
        guard let rx = try? NSRegularExpression(pattern: #"(?<![\d.,])\d{1,3}(?:[ .,]\d{3})+(?:[.,]\d{2})?(?![\d])|(?<![\d.,])\d+(?:[.,]\d{2})?(?![\d])"#) else { return [] }
        let ns = text as NSString
        return rx.matches(in: text, range: NSRange(location: 0, length: ns.length)).compactMap { m in
            var s = ns.substring(with: m.range).replacingOccurrences(of: " ", with: "")
            var decimals = false
            if let mark = s.lastIndex(where: { $0 == "." || $0 == "," }), s.distance(from: mark, to: s.endIndex) == 3 {
                // Two digits after the last mark: öre.
                let whole = s[..<mark].filter(\.isNumber), part = s[s.index(after: mark)...]
                s = whole + "." + part; decimals = true
            } else { s = s.filter(\.isNumber) }
            if needsDecimals && !decimals { return nil }
            guard let v = Double(s), v > 0, v < 10_000_000 else { return nil }
            return v
        }
    }

    // MARK: The day

    static let dayPatterns = [#"20\d{2}-\d{1,2}-\d{1,2}"#, #"\d{1,2}[./]\d{1,2}[./]20\d{2}"#, #"\d{1,2}[./]\d{1,2}[./]\d{2}(?!\d)"#]
    static let months: [(String, Int)] = [
        ("jan", 1), ("feb", 2), ("mar", 3), ("apr", 4), ("maj", 5), ("may", 5), ("jun", 6), ("jul", 7), ("aug", 8), ("sep", 9), ("okt", 10), ("oct", 10), ("nov", 11), ("dec", 12),
    ]
    /// A line with one of these names the invoice's day.
    static let dayWords = ["fakturadatum", "invoice date", "orderdatum", "datum", "date"]
    /// … and with one of these another day (when to pay).
    static let otherDayWords = ["förfallo", "forfallo", "due", "betalas senast", "senast", "leverans", "delivery"]

    static func days(_ line: String) -> [String] {
        var out: [String] = []
        func add(_ y: Int, _ m: Int, _ d: Int) {
            let text = String(format: "%04d-%02d-%02d", y, m, d)
            if (1...12).contains(m), (1...31).contains(d), Day.date(text) != nil, Day.date(text).map({ Day.text($0) }) == text { out.append(text) }
        }
        let ns = line as NSString
        func each(_ pattern: String, _ body: ([Int]) -> Void) {
            guard let rx = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return }
            for m in rx.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                body((1..<m.numberOfRanges).map { m.range(at: $0).location == NSNotFound ? 0 : Int(ns.substring(with: m.range(at: $0))) ?? 0 })
            }
        }
        each(#"(20\d{2})-(\d{1,2})-(\d{1,2})"#) { add($0[0], $0[1], $0[2]) }
        each(#"(?<!\d)(\d{1,2})[./](\d{1,2})[./](20\d{2})"#) { add($0[2], $0[1], $0[0]) }
        each(#"(?<!\d)(\d{1,2})[./](\d{1,2})[./](\d{2})(?!\d)"#) { add(2000 + $0[2], $0[1], $0[0]) }
        // "14 mars 2027", "14 March 2027"
        if let rx = try? NSRegularExpression(pattern: #"(?<!\d)(\d{1,2})\.?\s+([a-zåäö]{3,9})\.?\s+(20\d{2})"#, options: .caseInsensitive) {
            for m in rx.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                let word = ns.substring(with: m.range(at: 2)).lowercased()
                if let month = months.first(where: { word.hasPrefix($0.0) })?.1 {
                    add(Int(ns.substring(with: m.range(at: 3))) ?? 0, month, Int(ns.substring(with: m.range(at: 1))) ?? 0)
                }
            }
        }
        return out
    }

    /// A line without what it says about another day (when to pay, when delivered): that word and the day after it.
    private static func ownPart(_ line: String) -> String {
        var out = line
        for word in otherDayWords {
            out = out.replacingOccurrences(of: "\\S*" + NSRegularExpression.escapedPattern(for: word) + #"\S*[\s:]*(\d[\d./-]*\d)?"#, with: " ", options: [.regularExpression, .caseInsensitive])
        }
        return out
    }

    static func day(_ lines: [String], today: String) -> String? {
        func fits(_ d: String) -> Bool { d <= today && d >= String((Int(today.prefix(4)) ?? 2000) - 5) }
        // "Fakturadatum 2026-12-20  Förfallodatum 2027-01-19" on one line: only what stands before "Förfallo" counts.
        let own = lines.map(ownPart)
        for word in dayWords {
            for i in own.indices {
                guard let at = own[i].range(of: word, options: .caseInsensitive) else { continue }
                let after = String(own[i][at.upperBound...])
                if let d = days(after).first(where: fits) { return d }
                if !after.contains(where: \.isNumber), i + 1 < own.count, let d = days(own[i + 1]).first(where: fits) { return d }
            }
        }
        // No word: the earliest day on the paper that is not ahead (the day to pay comes later).
        return own.flatMap { days($0) }.filter(fits).min()
    }

    // MARK: The workshop

    /// Whole words that show a line is not a name, and marks that do so anywhere in it.
    static let notAName: Set<String> = ["faktura", "invoice", "kvitto", "receipt", "kopia", "copy", "original", "sida", "page", "datum", "date", "kund", "customer", "order", "tel", "telefon", "org", "orgnr", "nr"]
    static let notANameStarts = ["faktura", "kund", "order", "organisation", "orgnr", "invoice", "customer"]
    static let notANameMarks = ["www", "http", "@"]

    static func workshop(_ lines: [String], known: [String]) -> String? {
        let all = lines.joined(separator: "\n").lowercased()
        let names = known.map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.count >= 3 }
        if let hit = names.filter({ all.contains($0.lowercased()) }).max(by: { $0.count < $1.count }) { return hit }
        // A guess: the first line near the top that reads like a name.
        for line in lines.prefix(6) {
            let low = line.lowercased()
            let letters = line.filter(\.isLetter).count
            let words = low.split { !$0.isLetter }.map(String.init)
            guard letters >= 3, line.count <= 40, letters * 2 > line.count, !words.contains(where: notAName.contains),
                  !words.contains(where: { w in notANameStarts.contains(where: w.hasPrefix) || w.hasSuffix("nummer") || w.hasSuffix("datum") }),
                  !notANameMarks.contains(where: { low.contains($0) }) else { continue }
            return line
        }
        return nil
    }
}

public extension Garage {
    /// One line of the workshops page: a workshop he keeps, or a name that only stands in visits.
    struct WorkshopRow: Equatable, Identifiable, Sendable {
        public var name: String
        /// nil = the name only stands in visits; it has no phone number yet.
        public var workshop: Workshop?
        public var visits: Int
        public var lastDay: String?
        public var id: String { workshop?.id ?? "name-" + name.lowercased() }
    }

    /// Every workshop, by name: the ones he keeps, and every other name written in a visit.
    static func workshopRows(_ data: GarageData) -> [WorkshopRow] {
        func key(_ s: String) -> String { s.trimmingCharacters(in: .whitespaces).lowercased() }
        var used: [String: (name: String, count: Int, last: String)] = [:]
        for v in data.visits(of: nil) where !key(v.workshop).isEmpty {
            let k = key(v.workshop)
            let old = used[k]
            used[k] = (old?.name ?? v.workshop.trimmingCharacters(in: .whitespaces), (old?.count ?? 0) + 1, max(old?.last ?? "", v.day))
        }
        var rows = data.liveWorkshops.map { w in WorkshopRow(name: w.name, workshop: w, visits: used[key(w.name)]?.count ?? 0, lastDay: used[key(w.name)]?.last) }
        let kept = Set(data.liveWorkshops.map { key($0.name) })
        rows += used.filter { !kept.contains($0.key) }.map { WorkshopRow(name: $0.value.name, workshop: nil, visits: $0.value.count, lastDay: $0.value.last) }
        return rows.sorted { ($0.name.lowercased(), $0.id) < ($1.name.lowercased(), $1.id) }
    }

    /// A workshop got another name: the visits written with the old one follow.
    static func renamingWorkshop(from old: String, to new: String, in data: GarageData, now: Date = .stamp) -> GarageData {
        let key = old.trimmingCharacters(in: .whitespaces).lowercased()
        guard !key.isEmpty, key != new.trimmingCharacters(in: .whitespaces).lowercased() else { return data }
        var out = data
        for i in out.visits.indices where !out.visits[i].isRemoved && out.visits[i].workshop.trimmingCharacters(in: .whitespaces).lowercased() == key {
            out.visits[i].workshop = new; out.visits[i].meta.modifiedAt = now
        }
        return out
    }
}

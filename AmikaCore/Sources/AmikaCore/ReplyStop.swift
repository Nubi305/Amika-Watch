import Foundation

// bar-fix (docs/briefs/bar-fix.md): with a small real mind on the bar (run 50983076882) her replies carried
// "<endofturn> <startofturn>user ..." and "End of what you know. What he says now:". llama.cpp ends a reply on the
// model's own end token; a model that writes the marker as words, or goes on to write the next turn itself, was read
// out to the end. Here the reply ends where the first such thing starts: nothing from there on is handed on, so it
// reaches neither Chat, her voice nor her memory, and the model is stopped as a Stop stops it.

/// What ends her reply: a turn marker in any spelling, or a line of her own prompt.
public struct ReplyStop: Sendable {
    /// A chat template's markers as letters only. `<` or `[` before, `>` or `]` after.
    static let markers: Set<String> = [
        "startofturn", "endofturn", "endofofturn", "turn", "imstart", "imend", "eos", "bos", "s", "endoftext", "eotid", "endofmessage",
        "startheaderid", "endheaderid", "inst", "systemprompt", "sys",
    ]
    /// Markers said without brackets: nobody writes these as words. With spaces ("the end of turn three") they are.
    static let bareMarkers = ["startofturn", "endofturn", "imstart", "imend"]

    /// Lines of her prompt, letters only, in lower case.
    let lines: [[Unicode.Scalar]]
    /// Lines the prompt writes in brackets, matched only after one: "[He says:]" is ours, "He says" may be hers.
    let bracketed: [[Unicode.Scalar]]

    public init(lines: [String] = []) {
        var (plain, inBrackets) = (Set<String>(), Set<String>())
        for line in lines {
            // Up to where the line is filled in: the rest differs from turn to turn.
            let fixed = String(line.prefix { $0 != "{" && !$0.isNumber })
            let letters = String(String.UnicodeScalarView(Self.letters(fixed).prefix(Self.longest)))
            if letters.count >= Self.shortestLine { plain.insert(letters) }
            if line.first == "[" || line.first == "(", letters.count >= 6 { inBrackets.insert(letters) }
        }
        self.lines = plain.sorted().map { Array($0.unicodeScalars) }
        bracketed = inBrackets.sorted().map { Array($0.unicodeScalars) }
    }

    public init(persona: BrainPersona) { self.init(lines: persona.promptLines()) }

    static let longest = 40
    /// Shorter lines are matched only in their brackets.
    static let shortestLine = 22

    static func letters(_ text: String) -> [Unicode.Scalar] { text.unicodeScalars.compactMap(lowerLetter) }

    /// An ASCII letter in lower case; her prompt and every marker are written in them.
    static func lowerLetter(_ s: Unicode.Scalar) -> Unicode.Scalar? {
        switch s.value {
        case 0x61...0x7A: s
        case 0x41...0x5A: Unicode.Scalar(s.value + 32)
        default: nil
        }
    }

    enum Match { case no, maybe, yes }

    /// Whether something that ends the reply starts at `at`. `maybe`: it may, once more text has come.
    func match(_ text: [Unicode.Scalar], at: Int) -> Match {
        let first = text[at]
        let opens = first == "<" || first == "["
        let wordStart = Self.lowerLetter(first) != nil && (at == 0 || !Self.inWord(text[at - 1]))
        guard opens || first == "(" || wordStart else { return .no }
        var best = Match.no
        func seen(_ m: Match) -> Bool {
            if m == .maybe { best = .maybe }
            return m == .yes
        }
        if opens, seen(Self.marker(text, at: at)) { return .yes }
        if wordStart, seen(Self.bareMarker(text, at: at)) { return .yes }
        for line in lines where seen(Self.line(line, text, at: at)) { return .yes }
        if first == "[" || first == "(" {
            for line in bracketed where seen(Self.line(line, text, at: at)) { return .yes }
        }
        return best
    }

    static func inWord(_ s: Unicode.Scalar) -> Bool { s.properties.isAlphabetic || s == "'" || s == "’" || s == "_" }

    /// `<end_of_turn>`, `<|im_end|>`, `</s>`, `< End of turn >`, `[/INST]`; also one that is never closed, when it is
    /// long enough that it can be nothing else.
    static func marker(_ text: [Unicode.Scalar], at: Int) -> Match {
        var name = ""
        var i = at + 1
        while i < text.count {
            let s = text[i]
            if let letter = lowerLetter(s) {
                name.unicodeScalars.append(letter)
                guard markers.contains(where: { $0.hasPrefix(name) }) else {
                    // "<end_of_turnuser": a whole long marker, then the next role with nothing between.
                    return bareMarkers.contains { name.hasPrefix($0) } ? .yes : .no
                }
            } else if s == ">" || s == "]" {
                return markers.contains(name) ? .yes : .no
            } else if !(s == "_" || s == "|" || s == "/" || s == "-" || s.properties.isWhitespace) || i - at > 40 {
                return bareMarkers.contains(name) ? .yes : .no
            }
            i += 1
        }
        return .maybe
    }

    /// `end_of_turn` or `endofturn` with its bracket lost.
    static func bareMarker(_ text: [Unicode.Scalar], at: Int) -> Match {
        var name = ""
        var i = at
        while i < text.count {
            if let letter = lowerLetter(text[i]) {
                name.unicodeScalars.append(letter)
                guard bareMarkers.contains(where: { $0.hasPrefix(name) }) else { return .no }
            } else if text[i] != "_" {
                return .no
            }
            if bareMarkers.contains(name) { return .yes }
            i += 1
        }
        return .maybe
    }

    /// The line's letters, whatever stands between them: a bracket, a new line, a lost full stop.
    static func line(_ line: [Unicode.Scalar], _ text: [Unicode.Scalar], at: Int) -> Match {
        var (i, next, between) = (at, 0, 0)
        while i < text.count {
            if let letter = lowerLetter(text[i]) {
                guard letter == line[next] else { return .no }
                next += 1
                between = 0
                if next == line.count { return .yes }
            } else {
                between += 1
                if between > 4 { return .no }
            }
            i += 1
        }
        return .maybe
    }
}

/// Reads her reply as it is written and hands on what is certainly hers. Text that may be the start of a marker or of
/// a prompt line waits for the next tokens (a word or two), so none of it is ever shown and then taken back.
public struct ReplyStopReader: Sendable {
    let stop: ReplyStop
    private var waiting: [Unicode.Scalar] = []
    /// Scalars of `waiting` already handed on, kept to know whether a word starts.
    private var given = 0
    public private(set) var ended = false

    public init(_ stop: ReplyStop) { self.stop = stop }

    /// The part of her reply that is now certain; "" while nothing is. After `ended`, always "".
    public mutating func feed(_ text: String) -> String {
        guard !ended else { return "" }
        waiting += text.unicodeScalars
        return read(final: false)
    }

    /// Her reply ended by itself: what still waited is hers, unless it is a marker cut off by the end.
    public mutating func finish() -> String { ended ? "" : read(final: true) }

    private mutating func read(final: Bool) -> String {
        var out = String.UnicodeScalarView()
        var at = given
        scan: while at < waiting.count {
            switch stop.match(waiting, at: at) {
            case .no: break
            case .yes:
                ended = true
                break scan
            case .maybe:
                if !final { break scan }
                if Self.cutMarker(waiting[at...]) { ended = true; break scan }
            }
            out.append(waiting[at])
            at += 1
        }
        // One handed-on scalar stays, for the word start of the next.
        let keep = max(0, at - 1)
        waiting.removeFirst(keep)
        given = at - keep
        return String(out)
    }

    /// "<end_of_tu" at the very end: a marker the reply's length limit cut. "<", "<s" or "[in" may be hers.
    static func cutMarker(_ rest: ArraySlice<Unicode.Scalar>) -> Bool {
        guard rest.first == "<" || rest.first == "[" else { return false }
        let name = String(String.UnicodeScalarView(rest.compactMap(ReplyStop.lowerLetter)))
        return name.count >= 3 && ReplyStop.markers.contains { $0.hasPrefix(name) }
    }
}

/// Her model with `stop` on each reply. Outside BoundedBrainModel, so a word that waits here never counts as a stall.
public final class ReplyStopModel: BrainModel, @unchecked Sendable {
    public let inner: BrainModel
    let stop: ReplyStop

    public init(_ inner: BrainModel, stop: ReplyStop) { (self.inner, self.stop) = (inner, stop) }

    public func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
        let upstream = UncheckedBox(inner.stream(messages))
        return AsyncThrowingStream { go in
            let task = Task { [stop] in
                var reader = ReplyStopReader(stop)
                do {
                    for try await token in upstream.value {
                        let hers = reader.feed(token)
                        if !hers.isEmpty { go.yield(hers) }
                        guard reader.ended else { continue }
                        TurnStages.mark("mind-marker")
                        break
                    }
                    if !reader.ended {
                        let rest = reader.finish()
                        if !rest.isEmpty { go.yield(rest) }
                    }
                    go.finish()
                } catch {
                    go.finish(throwing: error)
                }
                guard reader.ended else { return }
                // The model is stopped as a Stop stops it: reading on while cancelled ends its stream as cancelled.
                withUnsafeCurrentTask { $0?.cancel() }
                var rest = upstream.value.makeAsyncIterator()
                _ = try? await rest.next()
            }
            go.onTermination = { _ in task.cancel() }
        }
    }
}

extension BrainPersona {
    /// The lines of her prompt that are ours, never hers to say: what is known this moment (now.md), the bracketed
    /// lines of the example turns, the note lead, the headings, and what the prompt tells her to do ("You ..."). Lines
    /// with quoted words are left out: those are examples of how she talks.
    func promptLines() -> [String] {
        let now: [String] = Self.pyLines(nowTemplate) + ["[Context for this moment; you simply know it, he did not say it]", "[End of context]"]
        let shown: [String] = examples.flatMap { (pair: (String, String)) -> [String] in Self.pyLines(pair.0) }.filter { $0.first == "[" }
        let told: [String] = Self.pyLines(stablePrompt()).map { $0.pyStrip() }.filter { (line: String) -> Bool in
            guard !line.contains("\"") else { return false }
            if line.first == "[" { return line.last == "]" }
            return line.pySplit().contains { ["you", "your"].contains($0.lowercased()) }
        }
        return now + shown + [BrainRules.noteLead] + told
    }
}

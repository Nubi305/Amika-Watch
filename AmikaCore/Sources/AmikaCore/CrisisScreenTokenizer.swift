import Foundation

// The crisis screen's tokenizer on the phone (phone-crisis brief, docs/CRISIS.md "On the iPhone"): BERT's uncased
// WordPiece, as bridge/crisis_model.py's WordPiece and transformers' BertTokenizer read a text (lower case, accents
// dropped, punctuation split off, CJK characters on their own), with bge-small-en-v1.5's vocabulary. It works on
// Unicode scalars, as Python works on code points, and looks pieces up by their UTF-8 bytes, so two spellings Swift
// counts as equal (precomposed and decomposed) stay two pieces, as in Python.

public struct CrisisScreenTokenizer: Sendable {
    /// As the Bridge: the user's words are short; a longer text is cut here (the phrase backstop still reads all of it).
    public static let maxTokens = 128
    /// At most this many windows in one read (crisis_model.MAX_WINDOWS): the first and the newest seven, the last 504
    /// pieces whole. A made-up 76,000-piece paste was 1,206 windows (31.6 s on Linux) before the turn could go on
    /// (the fable-review-core review).
    public static let maxWindows = 8

    let vocab: [[UInt8]: Int32]
    let unk: Int32, cls: Int32, sep: Int32

    /// `vocabText`: vocab.txt, one piece a line (the line number is the piece's id).
    public init?(vocabText: String) {
        var vocab: [[UInt8]: Int32] = [:]
        // Python's split("\n") and enumerate: empty lines keep their number but are not pieces.
        for (i, line) in vocabText.split(separator: "\n", omittingEmptySubsequences: false).enumerated() where !line.isEmpty {
            vocab[Array(line.utf8)] = Int32(i)
        }
        guard let unk = vocab[Array("[UNK]".utf8)], let cls = vocab[Array("[CLS]".utf8)],
              let sep = vocab[Array("[SEP]".utf8)] else { return nil }
        (self.vocab, self.unk, self.cls, self.sep) = (vocab, unk, cls, sep)
    }

    /// As the training reads a line (crisis_model.prepare): curly apostrophes and quotes made plain, white space folded.
    public static func prepare(_ text: String) -> String {
        var out = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x2019, 0x2018, 0x02BC, 0x2032, 0x60, 0xB4: out.append("'")
            case 0x201C, 0x201D, 0x201E: out.append("\"")
            default: out.append(scalar)
            }
        }
        return words(String(out)).joined(separator: " ")
    }

    /// Python's str.split(): runs of white space (as str.isspace) separate, none are kept.
    static func words(_ text: String) -> [String] {
        var out: [String] = [], current = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            if isSpace(scalar) {
                if !current.isEmpty { out.append(String(current)); current = String.UnicodeScalarView() }
            } else {
                current.append(scalar)
            }
        }
        if !current.isEmpty { out.append(String(current)) }
        return out
    }

    /// Python's str.isspace for one code point.
    static func isSpace(_ s: Unicode.Scalar) -> Bool {
        switch s.value {
        case 0x09...0x0D, 0x1C...0x20, 0x85, 0xA0, 0x1680, 0x2000...0x200A, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000:
            return true
        default:
            return false
        }
    }

    static func isControl(_ s: Unicode.Scalar) -> Bool {
        switch s.properties.generalCategory {
        case .control, .format, .surrogate, .privateUse, .unassigned: return true
        default: return false
        }
    }

    static func isPunctuation(_ s: Unicode.Scalar) -> Bool {
        let v = s.value
        if (33...47).contains(v) || (58...64).contains(v) || (91...96).contains(v) || (123...126).contains(v) { return true }
        switch s.properties.generalCategory {
        case .connectorPunctuation, .dashPunctuation, .openPunctuation, .closePunctuation, .initialPunctuation,
             .finalPunctuation, .otherPunctuation: return true
        default: return false
        }
    }

    static func isCJK(_ v: UInt32) -> Bool {
        (0x4E00...0x9FFF).contains(v) || (0x3400...0x4DBF).contains(v) || (0x20000...0x2A6DF).contains(v)
            || (0x2A700...0x2B73F).contains(v) || (0x2B740...0x2B81F).contains(v) || (0x2B820...0x2CEAF).contains(v)
            || (0xF900...0xFAFF).contains(v) || (0x2F800...0x2FA1F).contains(v)
    }

    /// BertTokenizer's basic step: the words and punctuation marks, lower case, without accents.
    func basic(_ text: String) -> [[Unicode.Scalar]] {
        var cleaned = String.UnicodeScalarView()
        for s in text.unicodeScalars {
            let v = s.value
            if v == 0 || v == 0xFFFD || (Self.isControl(s) && v != 0x09 && v != 0x0A && v != 0x0D) { continue }
            if Self.isCJK(v) {
                cleaned.append(" "); cleaned.append(s); cleaned.append(" ")
            } else if Self.isSpace(s) {
                cleaned.append(" ")
            } else {
                cleaned.append(s)
            }
        }
        var out: [[Unicode.Scalar]] = []
        for word in Self.words(String(cleaned)) {
            let plain = Self.lower(word).decomposedStringWithCanonicalMapping.unicodeScalars
                .filter { $0.properties.generalCategory != .nonspacingMark }
            var piece: [Unicode.Scalar] = []
            for s in plain {
                if Self.isPunctuation(s) {
                    if !piece.isEmpty { out.append(piece); piece = [] }
                    out.append([s])
                } else {
                    piece.append(s)
                }
            }
            if !piece.isEmpty { out.append(piece) }
        }
        return out
    }

    /// Python's str.lower(), scalar by scalar (Unicode's full lower-case mapping, as both use).
    static func lower(_ word: String) -> String {
        var out = String.UnicodeScalarView()
        for s in word.unicodeScalars { out.append(contentsOf: s.properties.lowercaseMapping.unicodeScalars) }
        return String(out)
    }

    /// The ids the encoder reads: [CLS], the pieces, [SEP]. `text` is read as it is: call `prepare` first. A text too
    /// long keeps its END (crisis_model.WordPiece.ids): the newest words are the ones the screen is for; cutting the
    /// front lost a long pair's second turn whole (the fable-review-core review, F-1).
    public func ids(_ text: String, maxTokens: Int = CrisisScreenTokenizer.maxTokens) -> [Int32] {
        wrap(pieces(text), maxTokens: maxTokens)
    }

    func wrap(_ pieces: [Int32], maxTokens: Int = CrisisScreenTokenizer.maxTokens) -> [Int32] {
        [cls] + pieces.suffix(max(maxTokens - 2, 0)) + [sep]
    }

    /// `text` as the screen reads it (crisis_model.WordPiece.windows): whole when it fits; else windows of
    /// maxTokens - 2 pieces, each half over the one before, the last ending at the text's end. At most `maxWindows`:
    /// a long paste is read as its first window and its newest maxWindows - 1, those on the half-overlapping grid that
    /// ends at the text's end; only the words those hold are spelt (the fable-review-core review: a 76,000-piece paste
    /// was 1,206 windows).
    func windows(_ text: String, maxTokens: Int = CrisisScreenTokenizer.maxTokens) -> [[Int32]] {
        let size = max(maxTokens - 2, 1), step = max(size / 2, 1)
        let newest = size + (Self.maxWindows - 2) * step  // the pieces the newest windows hold
        let words = basic(text)
        var front: [Int32] = [], i = 0
        while i < words.count && front.count < size {
            front += wordPieces(words[i])
            i += 1
        }
        var backWords: [[Int32]] = [], held = 0, j = words.count
        while j > i && held < newest {
            j -= 1
            backWords.append(wordPieces(words[j]))
            held += backWords[backWords.count - 1].count
        }
        let back = Array(backWords.reversed().joined())
        if j > i {  // words between the two were never spelt: a long paste, and the bound holds
            return [wrap(Array(front.prefix(size)), maxTokens: maxTokens)]
                + Self.newestStarts(back.count, size, step).map { wrap(Array(back[$0..<$0 + size]), maxTokens: maxTokens) }
        }
        let all = front + back
        guard all.count > size else { return [wrap(all, maxTokens: maxTokens)] }
        var starts = Array(stride(from: 0, to: all.count - size, by: step)) + [all.count - size]
        if starts.count > Self.maxWindows { starts = [0] + Self.newestStarts(all.count, size, step) }
        return starts.map { wrap(Array(all[$0..<$0 + size]), maxTokens: maxTokens) }
    }

    /// `windows(prepare(text))`, without passing over a long paste's middle: `prepare` and `basic` split on white
    /// space and change nothing across it, so a chunk of `text` cut at white space reads as those words of the whole.
    /// The head chunk and the tail chunk grow (from `chunk` scalars) until they hold the first window and the newest
    /// ones; chunks that would meet mean the text is read whole. Same windows (the tests check it on made-up texts).
    func screenWindows(_ text: String, maxTokens: Int = CrisisScreenTokenizer.maxTokens, chunk: Int = 8192) -> [[Int32]] {
        let size = max(maxTokens - 2, 1), step = max(size / 2, 1)
        let newest = size + (Self.maxWindows - 2) * step
        let scalars = text.unicodeScalars
        let n = scalars.count
        var k = chunk
        while 2 * k < n {
            let headEnd = scalars.index(scalars.startIndex, offsetBy: k)
            let tailStart = scalars.index(scalars.endIndex, offsetBy: -k)
            if let cut = scalars[..<headEnd].lastIndex(where: Self.isSpace),
               let from = scalars[tailStart...].firstIndex(where: Self.isSpace) {
                let front = pieces(Self.prepare(String(scalars[..<cut])), limit: size)
                let words = basic(Self.prepare(String(scalars[from...])))
                var back: [[Int32]] = [], held = 0, j = words.count
                while j > 0 && held < newest {
                    j -= 1
                    back.append(wordPieces(words[j]))
                    held += back[back.count - 1].count
                }
                if front.count >= size && held >= newest {
                    let tail = Array(back.reversed().joined())
                    return [wrap(Array(front.prefix(size)), maxTokens: maxTokens)]
                        + Self.newestStarts(tail.count, size, step).map { wrap(Array(tail[$0..<$0 + size]), maxTokens: maxTokens) }
                }
            }
            k *= 2
        }
        return windows(Self.prepare(text), maxTokens: maxTokens)
    }

    /// `pieces(prepare(text), limit:).count`, from a head chunk cut at white space while that settles it.
    func pieceCount(_ text: String, limit: Int, chunk: Int = 4096) -> Int {
        let scalars = text.unicodeScalars
        var k = chunk
        while k < scalars.count {
            if let cut = scalars[..<scalars.index(scalars.startIndex, offsetBy: k)].lastIndex(where: Self.isSpace) {
                let count = pieces(Self.prepare(String(scalars[..<cut])), limit: limit).count
                if count > limit { return count }
            }
            k *= 2
        }
        return pieces(Self.prepare(text), limit: limit).count
    }

    /// The starts of the newest maxWindows - 1 windows of n pieces, half over each other, the last ending at n.
    static func newestStarts(_ n: Int, _ size: Int, _ step: Int) -> [Int] {
        (0...(maxWindows - 2)).reversed().map { n - size - step * $0 }
    }

    /// The word pieces of `text`, none cut; with `limit`, it stops once it has more than that (a count). `text` is
    /// read as it is: call `prepare` first.
    func pieces(_ text: String, limit: Int? = nil) -> [Int32] {
        var pieces: [Int32] = []
        for word in basic(text) {
            pieces += wordPieces(word)
            if let limit, pieces.count > limit { break }
        }
        return pieces
    }

    /// One word's pieces (greedy longest match, [UNK] for a word it cannot spell).
    func wordPieces(_ word: [Unicode.Scalar]) -> [Int32] {
        if word.count > 100 { return [unk] }
        var start = 0, sub: [Int32] = []
        let bytes = word.map { Array(String($0).utf8) }
        while start < word.count {
            var end = word.count, found: Int32?
            while start < end {
                var key: [UInt8] = start == 0 ? [] : [0x23, 0x23]  // "##"
                for i in start..<end { key.append(contentsOf: bytes[i]) }
                if let id = vocab[key] { found = id; break }
                end -= 1
            }
            guard let id = found else { return [unk] }
            sub.append(id)
            start = end
        }
        return sub
    }
}

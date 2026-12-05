// amika-phone-turn: her brain in Swift behind the character eval's channel (docs/briefs/phone-eval.md).
// `python -m amika_evals.character run --brain swift` starts it and speaks JSON lines on its stdin and stdout;
// anything else it has to say goes to stderr. Not shipped in the apps.
import AmikaPhoneTurnKit
import Foundation

let out = FileHandle.standardOutput
Channel(pieces: .core).run(read: { readLine(strippingNewline: true) },
              write: { line in out.write(Data((line + "\n").utf8)) })

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Her mind through llama.cpp's `llama-server` (OpenAI-style `/v1/chat/completions`, the GGUF's own chat template),
/// the same GGUF file the phone runs. A stand-in until phone-mind's `Mind` protocol lands; its sampling is the
/// eval's (temperature 0.8, 220 tokens, the variant's options), not yet proved identical to the phone's.
public final class LlamaServerMind: EvalMind {
    public let name: String
    let model: String
    let url: URL
    let timeout: TimeInterval

    public init(baseURL: URL, model: String, timeout: TimeInterval = 900) {
        self.url = baseURL.appendingPathComponent("v1/chat/completions")
        // phone-mind (via the lead): the phone always runs from a restored prefix (MindLlamaEngine), which differs from
        // llama-server's one-pass prefill on gemma3 (same top token, logit gap about 1.2-1.5). Wiring only until then.
        self.name = "llama-server \(model) (one-pass prefill: wiring only, not the phone's engine path)"
        self.model = model
        self.timeout = timeout
    }

    /// The request body: her messages, the run's seed, and Ollama's option names mapped to llama-server's.
    /// The defaults are what her Python mind gets from Ollama for gemma3: temperature 0.8 and 220 tokens (OllamaMind),
    /// top_k 64 and top_p 0.95 (the gemma3 Modelfile), min_p 0 (Ollama's default). phone-mind owns the phone's sampling;
    /// until it lands this is the eval's best match, not a proved one. `model` names it for Ollama's OpenAI endpoint
    /// (llama-server ignores it).
    public static func body(_ messages: [Message], seed: Int, options: [String: JSON], model: String = "") -> JSON {
        var body: [String: JSON] = ["messages": .array(messages.map(\.json)), "seed": .number(Double(seed)),
                                    "temperature": 0.8, "max_tokens": 220, "top_k": 64, "top_p": 0.95, "min_p": 0,
                                    "stream": false, "cache_prompt": true]
        if !model.isEmpty { body["model"] = .string(model) }
        let names = ["temperature": "temperature", "top_p": "top_p", "top_k": "top_k", "min_p": "min_p",
                     "repeat_penalty": "repeat_penalty", "num_predict": "max_tokens", "presence_penalty": "presence_penalty",
                     "frequency_penalty": "frequency_penalty", "stop": "stop"]
        for (key, value) in options {
            if let mapped = names[key] { body[mapped] = value }
        }
        return .object(body)
    }

    /// Her raw text and Ollama-named stats from llama-server's answer.
    public static func read(_ answer: JSON) throws -> MindReply {
        guard let raw = answer["choices"]?.array?.first?["message"]?["content"]?.string else {
            throw MindError("llama-server gave no message: \(answer.line().prefix(200))")
        }
        var stats: [String: JSON] = [:]
        if let n = answer["usage"]?["completion_tokens"] { stats["eval_count"] = n }
        if let n = answer["usage"]?["prompt_tokens"] { stats["prompt_eval_count"] = n }
        if let ms = answer["timings"]?["predicted_ms"]?.double { stats["eval_duration"] = .number((ms * 1e6).rounded()) }
        if let ms = answer["timings"]?["prompt_ms"]?.double { stats["prompt_eval_duration"] = .number((ms * 1e6).rounded()) }
        if let n = answer["timings"]?["prompt_n"] { stats["prompt_read"] = n }  // tokens read now (the rest was cached)
        return MindReply(raw: raw, stats: stats)
    }

    public func reply(_ messages: [Message], seed: Int, options: [String: JSON]) throws -> MindReply {
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(Self.body(messages, seed: seed, options: options, model: model).line().utf8)
        let box = Box()
        let done = DispatchSemaphore(value: 0)
        URLSession.shared.dataTask(with: request) { data, response, error in
            box.set(data, (response as? HTTPURLResponse)?.statusCode, error)
            done.signal()
        }.resume()
        done.wait()
        let (data, status, error) = box.get()
        if let error { throw MindError("llama-server is not answering at \(url): \(error.localizedDescription)") }
        guard let data, status == 200 else {
            throw MindError("llama-server answered \(status ?? -1): \(String(decoding: (data ?? Data()).prefix(200), as: UTF8.self))")
        }
        return try Self.read(try JSONDecoder().decode(JSON.self, from: data))
    }

    private final class Box: @unchecked Sendable {
        private let lock = NSLock()
        private var value: (Data?, Int?, Error?) = (nil, nil, nil)
        func set(_ data: Data?, _ status: Int?, _ error: Error?) { lock.lock(); value = (data, status, error); lock.unlock() }
        func get() -> (Data?, Int?, Error?) { lock.lock(); defer { lock.unlock() }; return value }
    }
}

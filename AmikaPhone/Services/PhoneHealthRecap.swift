// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// research idea #7: what her recap and her morning read from HealthKit, read only. A recap never asks iOS for access
// (only a question of theirs does, PhoneHealth.line): without it, iOS answers with no data and the section says
// nothing. Each number carries the names of the sources it came from ("iPhone", "Apple Watch").
import Foundation
import HealthKit
import AmikaCore

extension PhoneHealth {
    private static let recapStore = HKHealthStore()

    /// Steps and sleep over [start, end]: of the day, or a daily average over `days`. Failed: a query failed.
    static func recap(from start: Date, to end: Date, days: Int) async -> RecapRead<[RecapHealthNumber]> {
        guard HKHealthStore.isHealthDataAvailable() else { return .off }
        let span = DateInterval(start: start, end: max(start, end))
        let per = Double(max(days, 1))
        var numbers: [RecapHealthNumber] = []
        guard let steps = await stepsBySource(span) else { return .failed }
        if steps.total > 0 { numbers.append(RecapHealthNumber(.steps, steps.total / per, source: label(steps.sources))) }
        // The nights that end in the span: from 6 p.m. before it starts.
        let nights = DateInterval(start: span.start.addingTimeInterval(-6 * 3600), end: span.end)
        guard let asleep = await asleepSamples(nights) else { return .failed }
        let minutes = HandsHealth.asleepMinutes(asleep.map(\.0), within: nights)
        if minutes > 0 {
            numbers.append(RecapHealthNumber(.sleepMinutes, Double(minutes) / per, source: label(asleep.map(\.1))))
        }
        return .read(numbers)
    }

    /// When last night's sleep ended, once its samples have arrived (the last asleep sample in the 14 hours before
    /// `now`); nil: none yet, or the read failed.
    static func lastSleepEnd(before now: Date) async -> Date? {
        guard HKHealthStore.isHealthDataAvailable(),
              let asleep = await asleepSamples(DateInterval(start: now.addingTimeInterval(-14 * 3600), end: now)) else { return nil }
        return asleep.map(\.0.end).max()
    }

    /// "iPhone", "Apple Watch and iPhone"; "Apple Health" when iOS names none.
    static func label(_ names: [String]) -> String {
        var seen: [String] = []
        for n in names where !n.isEmpty && !seen.contains(n) { seen.append(n) }
        switch seen.count {
        case 0: return "Apple Health"
        case 1: return seen[0]
        default: return seen.prefix(2).joined(separator: " and ")
        }
    }

    private struct StepsRead: @unchecked Sendable { let total: Double; let sources: [String] }

    private static func stepsBySource(_ span: DateInterval) async -> StepsRead? {
        let predicate = HKQuery.predicateForSamples(withStart: span.start, end: span.end)
        return await withCheckedContinuation { (done: CheckedContinuation<StepsRead?, Never>) in
            let query = HKStatisticsQuery(quantityType: HKQuantityType(.stepCount), quantitySamplePredicate: predicate,
                                          options: [.cumulativeSum, .separateBySource]) { @Sendable _, stats, error in
                if let error, (error as? HKError)?.code != .errorNoData { done.resume(returning: nil); return }
                let total = stats?.sumQuantity()?.doubleValue(for: .count()) ?? 0
                done.resume(returning: StepsRead(total: total, sources: (stats?.sources ?? []).map(\.name)))
            }
            recapStore.execute(query)
        }
    }

    /// The asleep samples in the span (never "in bed" or awake), each with its source's name; nil: the query failed.
    private static func asleepSamples(_ span: DateInterval) async -> [(DateInterval, String)]? {
        let asleep: Set<Int> = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
        let predicate = HKQuery.predicateForSamples(withStart: span.start, end: span.end)
        return await withCheckedContinuation { (done: CheckedContinuation<[(DateInterval, String)]?, Never>) in
            let query = HKSampleQuery(sampleType: HKCategoryType(.sleepAnalysis), predicate: predicate, limit: HKObjectQueryNoLimit,
                                      sortDescriptors: nil) { @Sendable _, samples, error in
                if let error, (error as? HKError)?.code != .errorNoData { done.resume(returning: nil); return }
                let found = (samples ?? []).compactMap { $0 as? HKCategorySample }.filter { asleep.contains($0.value) }
                done.resume(returning: found.map {
                    (DateInterval(start: $0.startDate, end: max($0.startDate, $0.endDate)), $0.sourceRevision.source.name)
                })
            }
            recapStore.execute(query)
        }
    }
}

import AmikaCore
import Foundation
import HealthKit

// docs/briefs/hands-more.md item 2: "how did I sleep", "how many steps today", "what was my heart rate this
// morning", read from HealthKit on this iPhone after AGENT.md's `health.read` let it (ask first by default). Only
// sleep analysis, step count and heart rate are asked for, read only, the first time one is needed. Nothing is
// written, nothing leaves the phone, nothing is kept: the numbers become her line (AmikaCore HandsHealth) and her
// history files HandsHealth.historyLine instead. iOS never tells an app whether a read was refused, so no data is
// said as "nothing found", with where to allow it.

@MainActor
enum PhoneHealth {
    private static let store = HKHealthStore()

    /// A statistics query that answered: `stats` nil when nothing was recorded.
    private struct StatsRead: @unchecked Sendable { let stats: HKStatistics? }

    /// What she says, as an errand result: filed as HandsHealth.historyLine, never the numbers.
    static func result(_ ask: HealthAsk) async -> HandsErrandResult { HandsHealth.result(await line(ask)) }

    static func line(_ ask: HealthAsk) async -> String {
        guard HKHealthStore.isHealthDataAvailable() else { return HandsHealth.unavailable }
        let sleep = HKCategoryType(.sleepAnalysis), steps = HKQuantityType(.stepCount), heart = HKQuantityType(.heartRate)
        // Asked in context (they just asked); iOS shows its sheet once, then answers at once.
        do { try await store.requestAuthorization(toShare: [], read: [sleep, steps, heart]) } catch { return HandsHealth.failed }
        let span = HandsHealth.interval(ask.span, clock: HandsClock(now: Date(), timeZone: .current))
        switch ask.kind {
        case .sleep:
            guard let asleep = await Deadline.value(within: AwaitBound.health, { await asleepIntervals(sleep, span) }) else { return HandsHealth.failed }
            let minutes = HandsHealth.asleepMinutes(asleep, within: span)
            return minutes == 0 ? HandsHealth.nothing(ask) : HandsHealth.sleepLine(minutes: minutes, span: ask.span)
        case .steps:
            guard let read = await Deadline.value(within: AwaitBound.health, { await statistic(steps, span, .cumulativeSum) }) else { return HandsHealth.failed }
            guard let sum = read.stats?.sumQuantity() else { return HandsHealth.nothing(ask) }
            return HandsHealth.stepsLine(Int(sum.doubleValue(for: .count())), span: ask.span)
        case .heartRate:
            guard let read = await Deadline.value(within: AwaitBound.health, {
                await statistic(heart, span, [.discreteAverage, .discreteMin, .discreteMax])
            }) else { return HandsHealth.failed }
            let bpm = HKUnit.count().unitDivided(by: .minute())
            guard let stats = read.stats, let average = stats.averageQuantity(), let low = stats.minimumQuantity(),
                  let high = stats.maximumQuantity() else {
                return HandsHealth.nothing(ask)
            }
            return HandsHealth.heartLine(average: average.doubleValue(for: bpm), low: low.doubleValue(for: bpm),
                                         high: high.doubleValue(for: bpm), span: ask.span)
        }
    }

    /// The asleep samples in the span (core, deep, REM, or asleep unspecified; never "in bed" or awake). nil: the
    /// query failed. No data is an empty list (iOS answers that way too when the read was not allowed).
    private static func asleepIntervals(_ type: HKCategoryType, _ span: DateInterval) async -> [DateInterval]? {
        let asleep: Set<Int> = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
        let predicate = HKQuery.predicateForSamples(withStart: span.start, end: span.end)
        return await withCheckedContinuation { (done: CheckedContinuation<[DateInterval]?, Never>) in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { @Sendable _, samples, error in
                if let error, (error as? HKError)?.code != .errorNoData { done.resume(returning: nil); return }
                let found = (samples ?? []).compactMap { $0 as? HKCategorySample }.filter { asleep.contains($0.value) }
                done.resume(returning: found.map { DateInterval(start: $0.startDate, end: max($0.startDate, $0.endDate)) })
            }
            store.execute(query)
        }
    }

    /// One statistics read over the span (sums and averages merge a Watch's and the phone's samples without counting
    /// any twice). nil: the query failed; `stats` nil: nothing recorded in the span.
    private static func statistic(_ type: HKQuantityType, _ span: DateInterval, _ options: HKStatisticsOptions) async -> StatsRead? {
        let predicate = HKQuery.predicateForSamples(withStart: span.start, end: span.end)
        return await withCheckedContinuation { (done: CheckedContinuation<StatsRead?, Never>) in
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: options) { @Sendable _, stats, error in
                if let error, (error as? HKError)?.code != .errorNoData { done.resume(returning: nil); return }
                done.resume(returning: StatsRead(stats: stats))  // no data: stats is nil, said as "nothing found"
            }
            store.execute(query)
        }
    }
}

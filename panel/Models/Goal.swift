import Foundation
import SwiftData

@Model
final class Goal {
    var name: String = ""
    var measurementTypeRaw: String = MeasurementType.occurrence.rawValue
    var unit: String?
    var polarityRaw: String = Polarity.moreBetter.rawValue
    var targetKindRaw: String = TargetKind.none.rawValue
    var targetValue: Double?
    var targetHigh: Double?
    var periodKindRaw: String = PeriodKind.day.rawValue
    var periodRollingN: Int?
    var createdAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \Entry.goal)
    var entries: [Entry]? = []

    init(
        name: String,
        measurementType: MeasurementType,
        unit: String? = nil,
        polarity: Polarity,
        target: Target,
        period: Period
    ) {
        self.name = name
        self.measurementTypeRaw = measurementType.rawValue
        self.unit = unit
        self.polarityRaw = polarity.rawValue
        self.createdAt = Date()
        self.entries = []
        self.setTarget(target)
        self.setPeriod(period)
    }

    var measurementType: MeasurementType {
        get { MeasurementType(rawValue: measurementTypeRaw) ?? .occurrence }
        set { measurementTypeRaw = newValue.rawValue }
    }

    var polarity: Polarity {
        get { Polarity(rawValue: polarityRaw) ?? .moreBetter }
        set { polarityRaw = newValue.rawValue }
    }

    var target: Target {
        get {
            switch TargetKind(rawValue: targetKindRaw) ?? .none {
            case .none: return .none
            case .floor: return .floor(targetValue ?? 0)
            case .ceiling: return .ceiling(targetValue ?? 0)
            case .window: return .window(targetValue ?? 0, targetHigh ?? 0)
            }
        }
        set { setTarget(newValue) }
    }

    private func setTarget(_ target: Target) {
        targetKindRaw = target.kind.rawValue
        switch target {
        case .none:
            targetValue = nil
            targetHigh = nil
        case .floor(let v), .ceiling(let v):
            targetValue = v
            targetHigh = nil
        case .window(let lo, let hi):
            targetValue = lo
            targetHigh = hi
        }
    }

    var period: Period {
        get {
            switch PeriodKind(rawValue: periodKindRaw) ?? .day {
            case .day: return .day
            case .week: return .week
            case .month: return .month
            case .rollingN: return .rollingN(periodRollingN ?? Period.rollingDefault)
            case .allTime: return .allTime
            }
        }
        set { setPeriod(newValue) }
    }

    private func setPeriod(_ period: Period) {
        periodKindRaw = period.kind.rawValue
        if case .rollingN(let n) = period {
            periodRollingN = n
        } else {
            periodRollingN = nil
        }
    }

    var entryList: [Entry] { entries ?? [] }
}

#if DEBUG
import AppKit

/// Task 232 (DEBUG only): regression cases for `KeyMatch`, the key acknowledgement matcher shared by the readiness V probe, BlankRepro v2 and G4.
/// Executed by `KeyboardReadiness.establish` before the readiness window opens; a failing case stops the gate (MATCHER_REGRESSION_FAILED) and every
/// result line is kept in the readiness record. Pure: synthetic and recorded trace records only; nothing is posted or recorded. One NSEvent is
/// created and never posted.
///
/// Task 234 = inventory `keymatch-regression-v2` (`expectedRows` rows). The task 232 inventory (35 rows, recorded in tasks 232/233) is history:
/// 30 rows keep their names and expectations; `representation.readBack` and the five `round.*` rows are replaced (pre-post read-back, truncation);
/// new: record-side exactness, the retained task 231/233 events (`KeyMatchCorpus`), fraction classes and corpus-wide negative cases.
@MainActor
enum KeyMatchRegression {
    static let version = "keymatch-regression-v2"
    static let expectedRows = 109
    struct Outcome { var ok: Bool; var lines: [String] }
    /// Task 231 observed pair (Results/SpExportE4d-V2Verify-T231-01, analysis/g1-probe-analysis.txt): key code 9, localMonitor, consumed.
    static let t231SentBits: UInt64 = 4675439481817297224       // 37883.497382375004 s (requested; pre-post read-back)
    static let t231ObservedBits: UInt64 = 4675439481817297223   // 37883.497382375 s (KeyRouting record, delivered)
    static let t231Ns: Int64 = 37_883_497_382_375
    static let cmd = KeyMatch.modsValue([.command])

    static func ev(_ seq: Int, op: Int = 1, code: UInt16, mods: UInt = 0, bits: UInt64, layer: String = "localMonitor", result: String) -> EditTrace.Event {
        EditTrace.Event(seq: seq, t: UInt64(seq) * 1000, op: op, kind: "key.route", gen: 0, applied: 0, epoch: 0, g: nil, request: nil, item: nil,
                        detail: "code=\(code) mods=\(mods) ts=\(bits) layer=\(layer) result=\(result)")
    }
    /// begin + consumed at one layer (seq s, s + 1)
    static func ack(_ s: Int, op: Int = 1, code: UInt16, mods: UInt = 0, bits: UInt64, layer: String = "localMonitor") -> [EditTrace.Event] {
        [ev(s, op: op, code: code, mods: mods, bits: bits, layer: layer, result: "begin"), ev(s + 1, op: op, code: code, mods: mods, bits: bits, layer: layer, result: "consumed")]
    }
    static func expect(_ code: UInt16, mods: UInt = 0, t: TimeInterval, op: Int = 1) -> KeyMatch.Expected {
        KeyMatch.Expected(code: code, mods: mods, ns: KeyMatch.nanoseconds(t), op: op)
    }
    /// Recorded `key.route` records of the corpus, verbatim (sequence, operation, modifiers, ts bits, layer, result).
    static func events(_ rs: [KeyMatchCorpus.Rec], code: UInt16) -> [EditTrace.Event] {
        rs.map { ev($0.seq, op: $0.op, code: code, mods: $0.mods, bits: $0.bits, layer: $0.layer, result: $0.result) }
    }
    static func expected(_ p: KeyMatchCorpus.Pair) -> KeyMatch.Expected {
        KeyMatch.Expected(code: p.code, mods: p.mods, ns: KeyMatch.nanoseconds(Double(bitPattern: p.sentBits)), op: p.op)
    }

    static func run() -> Outcome {
        var lines: [String] = [], ok = true
        func check(_ name: String, _ cond: Bool, _ detail: String) {
            ok = ok && cond
            lines.append(cond ? "PASS \(name)" : "FAIL \(name): \(detail)")
        }
        func verdict(_ name: String, _ events: [EditTrace.Event], _ x: KeyMatch.Expected, _ want: KeyMatch.Verdict, used: Set<Int> = []) {
            let r = KeyMatch.attribute(events, expected: x, used: used)
            check(name, r.verdict == want, "got \(r.verdict.rawValue) (\(r.detail)), want \(want.rawValue)")
        }
        func ns(_ t: TimeInterval) -> String { KeyMatch.nanoseconds(t).map(String.init) ?? "nil" }
        func rns(_ t: TimeInterval) -> String { KeyMatch.recordedNanoseconds(t).map(String.init) ?? "nil" }

        // Task 231 pair: different Double bits, same integer nanosecond; the probe record is attributed.
        let sent = Double(bitPattern: t231SentBits), seen = Double(bitPattern: t231ObservedBits)
        check("t231.bitsDiffer", t231SentBits != t231ObservedBits && sent != seen, "fixture changed")
        check("t231.normalise", KeyMatch.nanoseconds(sent) == t231Ns && KeyMatch.recordedNanoseconds(seen) == t231Ns, "\(ns(sent)) / \(rns(seen))")
        verdict("t231.probeConsumed", ack(1, code: 9, bits: t231ObservedBits), expect(9, t: sent), .consumed)
        // Pre-post representation: an NSEvent built (never posted) with the task 231 requested value returns that value unchanged. This records the
        // object behaviour only; it is not evidence of the delivered conversion (that comes from the recorded events below).
        if let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: sent, windowNumber: 0, context: nil,
                                    characters: "v", charactersIgnoringModifiers: "v", isARepeat: false, keyCode: 9) {
            check("representation.prePostReadBackIsRequested", e.timestamp.bitPattern == t231SentBits, "read back \(e.timestamp) (bits \(e.timestamp.bitPattern))")
        } else {
            check("representation.prePostReadBackIsRequested", false, "NSEvent not created")
        }

        // Positive: ordinary exact match, modifiers, other layers.
        let t0 = 1234.5, b0 = t0.bitPattern
        verdict("exact.consumed", ack(1, code: 9, bits: b0), expect(9, t: t0), .consumed)
        verdict("mods.command.consumed", ack(1, code: 40, mods: cmd, bits: b0), expect(40, mods: cmd, t: t0), .consumed)
        verdict("multiLayer.alreadyAfterConsumed",
                ack(1, code: 40, mods: cmd, bits: b0) + [ev(3, code: 40, mods: cmd, bits: b0, layer: "performKeyEquivalent", result: "already")],
                expect(40, mods: cmd, t: t0), .consumed)
        verdict("passedThenConsumedOtherLayer",
                [ev(1, code: 6, mods: cmd, bits: b0, result: "begin"), ev(2, code: 6, mods: cmd, bits: b0, result: "passed")]
                    + ack(3, code: 6, mods: cmd, bits: b0, layer: "performKeyEquivalent"),
                expect(6, mods: cmd, t: t0), .consumed)

        // Negative: wrong key, wrong modifiers, other operation, stale, reused, duplicate, ambiguous, not consumed, missing.
        verdict("wrongCode.missing", ack(1, code: 40, mods: cmd, bits: b0), expect(6, mods: cmd, t: t0), .missing)
        verdict("wrongMods.ambiguous", ack(1, code: 40, mods: 0, bits: b0), expect(40, mods: cmd, t: t0), .ambiguous)
        verdict("otherOperation.ambiguous", ack(1, op: 3, code: 40, mods: cmd, bits: b0), expect(40, mods: cmd, t: t0, op: 4), .ambiguous)
        verdict("staleEarlierEvent.missing", ack(1, code: 40, mods: cmd, bits: (t0 - 0.5).bitPattern), expect(40, mods: cmd, t: t0), .missing)
        verdict("reusedAcknowledgement.ambiguous", ack(1, code: 9, bits: b0), expect(9, t: t0), .ambiguous, used: [2])
        verdict("duplicateConsumed.ambiguous", ack(1, code: 9, bits: b0) + ack(3, code: 9, bits: b0, layer: "timelineKeyDown"), expect(9, t: t0), .ambiguous)
        verdict("consumedWithoutBegin.ambiguous", [ev(1, code: 9, bits: b0, result: "consumed")], expect(9, t: t0), .ambiguous)
        verdict("alreadyOnly.ambiguous", [ev(1, code: 9, bits: b0, result: "already")], expect(9, t: t0), .ambiguous)
        verdict("passed.notConsumed", [ev(1, code: 9, bits: b0, result: "begin"), ev(2, code: 9, bits: b0, result: "passed")], expect(9, t: t0), .passed)
        verdict("noRecord.missing", [], expect(9, t: t0), .missing)
        verdict("beginOnly.missing", [ev(1, code: 9, bits: b0, result: "begin")], expect(9, t: t0), .missing)
        verdict("unrelatedKeysOnly.missing", ack(1, code: 49, bits: (t0 + 0.25).bitPattern), expect(9, t: t0), .missing)
        verdict("malformedRecord.ambiguous",
                ack(1, code: 9, bits: b0) + [EditTrace.Event(seq: 9, t: 9, op: 1, kind: "key.route", gen: 0, applied: 0, epoch: 0, g: nil, request: nil, item: nil,
                                                             detail: "code=9 mods=0 ts=x layer=localMonitor result=consumed")],
                expect(9, t: t0), .ambiguous)
        verdict("recordTimestampNaN.ambiguous", ack(1, code: 9, bits: Double.nan.bitPattern), expect(9, t: t0), .ambiguous)

        // Invalid posted values.
        for (name, v) in [("nan", Double.nan), ("infinity", Double.infinity), ("negative", -1.0), ("overflow", 1e10)] {
            check("invalid.\(name).normalise", KeyMatch.nanoseconds(v) == nil, ns(v))
            verdict("invalid.\(name).verdict", ack(1, code: 9, bits: v.bitPattern), expect(9, t: v), .invalidTimestamp)
        }

        // Truncation boundaries (posted side): the sub-nanosecond part is dropped, never rounded up; adjacent nanoseconds stay distinct; no tolerance.
        let base = Double(t231Ns)
        check("trunc.fractionDropped", KeyMatch.nanoseconds((base + 0.4) / 1e9) == t231Ns && KeyMatch.nanoseconds((base + 0.9) / 1e9) == t231Ns,
              "\(ns((base + 0.4) / 1e9)) / \(ns((base + 0.9) / 1e9))")
        check("trunc.belowIntegerIsPreviousNs", KeyMatch.nanoseconds((base - 0.4) / 1e9) == t231Ns - 1, ns((base - 0.4) / 1e9))
        check("trunc.adjacentDistinct", KeyMatch.nanoseconds((base + 1) / 1e9) == t231Ns + 1 && KeyMatch.nanoseconds((base - 1) / 1e9) == t231Ns - 1,
              "\(ns((base + 1) / 1e9)) / \(ns((base - 1) / 1e9))")
        verdict("adjacentNs.missing", ack(1, code: 9, bits: ((base + 1) / 1e9).bitPattern), expect(9, t: base / 1e9), .missing)
        let day10: Int64 = 864_000_000_000_000
        check("trunc.tenDaysRoundTrip",
              KeyMatch.nanoseconds(Double(day10) / 1e9) == day10 && KeyMatch.nanoseconds(Double(day10 + 1) / 1e9) == day10 + 1
                && KeyMatch.recordedNanoseconds(Double(day10) / 1e9) == day10 && KeyMatch.recordedNanoseconds(Double(day10 + 1) / 1e9) == day10 + 1,
              "\(ns(Double(day10) / 1e9)) / \(ns(Double(day10 + 1) / 1e9)) / \(rns(Double(day10) / 1e9)) / \(rns(Double(day10 + 1) / 1e9))")
        check("trunc.zero", KeyMatch.nanoseconds(0) == 0 && KeyMatch.recordedNanoseconds(0) == 0, "\(ns(0)) / \(rns(0))")

        // Record side: exact integer-nanosecond representation required; recovered without truncation loss; anything else is malformed.
        let nb: Int64 = 34_493_635_975_818   // uptime range where trunc(Double(N) / 1e9 * 1e9) = N - 1 (arithmetic, task 234 corpus/exactness-analysis.txt)
        check("record.binadeRecovery", KeyMatch.recordedNanoseconds(Double(nb) / 1e9) == nb && KeyMatch.nanoseconds(Double(nb) / 1e9) == nb - 1,
              "\(rns(Double(nb) / 1e9)) / \(ns(Double(nb) / 1e9))")
        check("record.nonCanonical.normalise", KeyMatch.recordedNanoseconds((base + 0.4) / 1e9) == nil, rns((base + 0.4) / 1e9))
        verdict("record.nonCanonical.ambiguous", ack(1, code: 9, bits: ((base + 0.4) / 1e9).bitPattern), expect(9, t: base / 1e9), .ambiguous)
        check("record.invalid.normalise",
              [Double.nan, .infinity, -1.0, 1e10].allSatisfy { KeyMatch.recordedNanoseconds($0) == nil }, "a NaN/infinite/negative/overflow record normalised")

        // Retained real events (task 231 + task 233, KeyMatchCorpus): each pair — the record normalises to the integer the posted value truncates to,
        // the verbatim records are attributed `consumed` to the posted key, and the historical rule explains the historical outcome
        // (task 231: exact bits; task 233: rounding to nearest).
        let pairs = KeyMatchCorpus.pairs, spaces = KeyMatchCorpus.spaceKeys
        let accepted: Int = pairs.filter(\.acceptedThen).count
        let opPairs: [KeyMatchCorpus.Pair] = pairs.filter { $0.label.hasPrefix("T233.op") }
        let opAccepted: Int = opPairs.filter(\.acceptedThen).count
        let spaceRecords: Int = spaces.reduce(0) { $0 + $1.records.count }
        let inventoryOK: Bool = [pairs.count == 42, accepted == 24, opPairs.count == 40, opAccepted == 23, spaces.count == 20, spaceRecords == 40].allSatisfy { $0 }
        check("corpus.inventory", inventoryOK,
              "pairs \(pairs.count) accepted \(accepted) operations \(opPairs.count)/\(opAccepted) spaces \(spaces.count) records \(spaceRecords)")
        var classN: [String: Int] = [:], classOK: [String: Int] = [:]
        for p in pairs {
            let s = Double(bitPattern: p.sentBits)
            let recordNs = Set(p.records.map { KeyMatch.recordedNanoseconds(Double(bitPattern: $0.bits)) })
            let r = KeyMatch.attribute(events(p.records, code: p.code), expected: expected(p))
            let roundedOld: Int64? = Int64((s * 1e9).rounded(.toNearestOrAwayFromZero))
            let historical: Bool = p.label.hasPrefix("T231")
                ? p.records.contains { $0.result == "consumed" && $0.bits == p.sentBits }
                : recordNs.contains(roundedOld)
            let postedNs: Int64? = KeyMatch.nanoseconds(s)
            let single: Int64? = recordNs.count == 1 ? recordNs.first ?? nil : nil
            let sameInteger: Bool = single != nil && single == postedNs
            let good: Bool = sameInteger && r.verdict == .consumed && historical == p.acceptedThen
            let recordText: String = recordNs.map { $0.map(String.init) ?? "nil" }.joined(separator: ",")
            check("corpus.\(p.label)", good,
                  "record [\(recordText)] posted \(ns(s)) verdict \(r.verdict.rawValue) (\(r.detail)) historical \(historical) then \(p.acceptedThen)")
            let f = s * 1e9 - (s * 1e9).rounded(.down)
            let c = f < 0.1 ? "integerTick" : f < 0.5 ? "oneThird" : "twoThirds"
            classN[c, default: 0] += 1; if good { classOK[c, default: 0] += 1 }
        }
        for (c, want) in [("integerTick", 13), ("oneThird", 12), ("twoThirds", 17)] {
            let n = classN[c] ?? 0, k = classOK[c] ?? 0
            check("corpus.class.\(c)", n == want && k == want, "n \(n) ok \(k), want \(want)")
        }
        // Corpus-wide negatives: another key's records, another operation id, an acknowledgement already used.
        let crossBad = pairs.indices.filter { i in
            let other = pairs[(i + 1) % pairs.count]
            return KeyMatch.attribute(events(other.records, code: other.code), expected: expected(pairs[i])).verdict != .missing
        }
        check("corpus.otherKeyRecords.missing", crossBad.isEmpty, "not missing: \(crossBad.map { pairs[$0].label })")
        let opBad = pairs.filter { p in
            var x = expected(p); x.op = p.op + 1000
            return KeyMatch.attribute(events(p.records, code: p.code), expected: x).verdict != .ambiguous
        }
        check("corpus.otherOperation.ambiguous", opBad.isEmpty, "not ambiguous: \(opBad.map(\.label))")
        let usedBad = pairs.filter { p in
            let used = Set(p.records.filter { $0.result == "consumed" }.map(\.seq))
            return KeyMatch.attribute(events(p.records, code: p.code), expected: expected(p), used: used).verdict != .ambiguous
        }
        check("corpus.reusedAcknowledgement.ambiguous", usedBad.isEmpty, "not ambiguous: \(usedBad.map(\.label))")
        // Space keys: record side only (the posted value was not retained). The record is an exact integer-nanosecond representation and its
        // verbatim begin/consumed records are attributed to a key with that integer (structure and record-side normalisation, not the posted side).
        for (i, k) in spaces.enumerated() {
            let n = KeyMatch.recordedNanoseconds(Double(bitPattern: k.recordBits))
            let r = KeyMatch.attribute(events(k.records, code: 49), expected: KeyMatch.Expected(code: 49, mods: 0, ns: n, op: k.records.first?.op ?? -1))
            check("corpus.T233.space\(i < 10 ? "0" : "")\(i).recordOnly", n != nil && r.verdict == .consumed, "record \(n.map(String.init) ?? "nil") verdict \(r.verdict.rawValue) (\(r.detail))")
        }

        if lines.count != expectedRows { ok = false; lines.append("FAIL inventory.rowCount: \(lines.count) rows, want \(expectedRows) (\(version))") }
        return Outcome(ok: ok, lines: lines)
    }
}
#endif

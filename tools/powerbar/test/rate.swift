import Foundation
func check(_ c: Bool, _ s: String) { if !c { print("FAIL", s); exit(1) } }
let L: RateState.Say = { z, _ in z }
let base: [String: Any] = ["WJRateBoot": 0, "WJMenu": true, "WJRateReady": true, "WJRateBegun": true]
func st(_ x: [String: Any] = [:]) -> RateState { RateState(base.merging(x) { $1 }) }
let a120 = st(), a60 = st(["WJRateAsked": true, "WJRateLow": true]), pend = st(["WJRateAsked": true, "WJRateWait": true])
func lock(_ w: Int, _ asked: Bool = true) -> RateState { st(["WJRateAsked": asked, "WJRateLocked": true, "WJRateWhy": w]) }
/// plays (state, seconds, awake) at two steps a second with a rate measured only over time after `clean`
func play(_ script: [(RateState, Double, Bool)], hzOf: (RateState) -> Double? = { $0.low ? 59.89 : 119.78 }) -> [(Double, RateFollower.Act)] {
    var f = RateFollower(), t = 100.0, out: [(Double, RateFollower.Act)] = []; let t0 = t
    for (s, secs, awake) in script { for _ in 0..<Int(secs * 2) { for x in f.step(s, hz: t - f.clean > 0.9 ? hzOf(s) : nil, awake: awake, now: t, L) { out.append((t - t0, x)) }; t += 0.5 } }
    return out
}
func same(_ x: [(Double, RateFollower.Act)], _ y: [RateFollower.Act]) -> Bool { x.map { $0.1 } == y }
var r = play([(a120, 5, true), (a60, 20, true), (a120, 20, true)])
check(same(r, [.good(60, 59.89), .good(120, 119.78)]) && r[0].0 - 5 <= 2 && r[1].0 - 25 <= 2, "there and back \(r)")
print("PASS each switch gets one note within 2 s, with the rate measured after it")
for w in [3, 4, 5, 6, 9] { r = play([(a120, 5, true), (a60, 10, true), (lock(w), 0.5, true), (lock(w, false), 10, true)]); check(r.count == 4 && r[1].1 == .bad(lock(w).reason(L)) && r[2].1 == .to120 && r[1].0 == 15 && r[3].1 == .good(120, 119.78), "fault \(w) \(r)") }
r = play([(lock(6, false), 5, true), (lock(6), 0.5, true), (lock(6, false), 5, true)]); check(r.prefix(2).map { $0.1 } == [.bad("屏幕连接中断"), .to120], "60 chosen while it is off \(r)")
print("PASS a fault, or 60 Hz chosen while it is off: says why at once and puts the setting and the desktop back to 120 Hz")
r = play([(a120, 5, true), (pend, 8, true), (a60, 10, true)]); check(same(r, [.later("屏幕刚点亮或接着外屏，稍后切到 60 Hz"), .good(60, 59.89)]), "just lit \(r)")
r = play([(a120, 5, true), (pend, 90, true)]); check(r.map { $0.1 } == [.later("屏幕刚点亮或接着外屏，稍后切到 60 Hz"), .bad("屏幕暂时不满足条件"), .to120], "never \(r)")
r = play([(a60, 5, true), (pend, 1200, false), (pend, 9, true), (a60, 10, true)]); check(same(r, [.good(60, 59.89)]), "screen off for 20 min \(r)")
r = play([(a60, 30, true), (a60, 5, true)]); check(r.isEmpty, "no note without a change"); r = play([(st(["WJRateBegun": false]), 3, true), (st(["WJRateBegun": false, "WJRateAsked": true]), 3, true), (a120, 30, true)]); check(r.isEmpty, "nothing at the start \(r)")
r = play([(a120, 5, true), (a60, 10, true)], hzOf: { _ in 119.78 }); check(r.count == 1 && r[0].1 == .bad("实测 119.8 Hz，与所选不符"), "a claim the measurement does not bear out \(r)")
r = play([(a120, 5, true), (a60, 20, true)], hzOf: { _ in nil }); check(r.count == 1 && r[0].1 == .bad("读不到实际频率"), "no measurement \(r)")
print("PASS waiting after the screen came on, giving up after a minute awake, 20 min of dark screen, a rate that does not match or cannot be read, silence at the start")
func raw(_ ns: UInt64, _ f: UInt32, _ l: UInt32, _ v: UInt32 = 2) -> [UInt8] { var b = [UInt8](repeating: 0, count: 216); func p(_ x: UInt32, _ o: Int) { for i in 0..<4 { b[o + i] = UInt8(x >> (8 * i) & 255) } }; p(v, 0); p(216, 4); p(UInt32(ns & 0xffffffff), 8); p(UInt32(ns >> 32), 12); p(f, 16); p(l, 20); p(1700, 24); return b }
let s0 = ScanStamp(raw(5_000_000_000, 0xfffff0, 1000))!, s1 = ScanStamp(raw(6_000_000_000, (0xfffff0 + 60) & 0xffffff, 813))!
check(abs(s1.rate(since: s0)! - 59.89) < 0.01 && ScanStamp(raw(1, 1, 1, 3)) == nil && ScanStamp(raw(1, 1, 1700)) == nil && s0.rate(since: s1) == nil && s0.rate(since: s0) == nil, "measuring")
print("PASS measuring: fractions of a frame, the counter's wrap, unknown layouts refused")
func start(_ x: [String: Any], _ boot: String, _ seen: String, _ n: Int = 0) -> RateStart { rateStart(st(["WJRateBegun": false].merging(x) { $1 }), boot: boot, seen: seen, tries: n) }
check(start(["WJRateAsked": true], "b", "a") == .to120 && start([:], "b", "a") == .tell && start(["WJRateAsked": true], "b", "b") == .tell && start(["WJRateBegun": true, "WJRateAsked": true], "b", "a") == .none && start(["WJMenu": false], "b", "a") == .none && start(["WJRateAsked": true], "b", "a", 10) == .none && rateStart(st([:]), boot: "b", seen: "a", tries: 0) == .none, "start")
print("PASS every start: a 60 Hz mode brought back by macOS is set to 120 first, only then may the panel follow; never told otherwise")
let m = [(1280,800,2560,1600),(1440,900,2880,1800),(1920,1200,3840,2400),(2560,1600,2560,1600),(2880,1800,2880,1800),(3840,2400,3840,2400)].flatMap { x in [120.0, 60.0].map { RateMode(w: x.0, h: x.1, pw: x.2, ph: x.3, hz: $0) } }
for c in m { for hz in [60.0, 120.0] { let i = rateTwin(c, m, hz)!; check(m[i].hz == hz && m[i].w == c.w && m[i].pw == c.pw && m[i].ph == c.ph, "twin") } }
check(rateTwin(m[0], [m[0]], 60) == nil && rateTwin(m[0], m + m, 60) == nil, "no guess")
print("PASS switching keeps the size and the backing in all six sizes, and does nothing without exactly one match")
for (s, w) in [(RateState([:]), "没有提供"), (RateState(["WJRateBoot": 1]), "上次启动"), (RateState(["WJRateBoot": 4]), "连续两次"), (RateState(["WJRateBoot": 5]), "已关闭"), (a120, "实测 119.8 Hz"), (pend, "等待切到 60"), (lock(4), "数据供应不上"), (st(["WJRateAsked": true, "WJRateReady": false]), "1 分钟")] { let t = s.text(119.78, L); check(t.contains(w) && t.contains("119.8"), "\(t) / \(w)") }
print("PASS the line always shows the measured rate, with the reason when it is not the one chosen")

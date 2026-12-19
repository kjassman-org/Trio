import Foundation
import Swinject
import Testing

@testable import Trio

/// Tests for the optional "Limit Bolus for Older Carbs" setting.
/// In these tests, `loopInsulinRequired: nil` means the setting is off.
@Suite("Limit Bolus for Older Carbs Tests") struct LimitOlderCarbsBolusTests: Injectable {
    @Injected() var calculator: BolusCalculationManager!
    @Injected() var apsManager: APSManager!
    let resolver = TrioApp.resolver

    init() {
        injectServices(resolver)
    }

    /// Calculator input with neutral defaults: BG at target, flat, no IOB, no COB, 100 %.
    private func makeInput(
        carbs: Decimal = 0,
        currentBG: Decimal = 110,
        deltaBG: Decimal = 0,
        target: Decimal = 110,
        isf: Decimal = 50,
        carbRatio: Decimal = 10,
        iob: Decimal = 0,
        cob: Int16 = 0,
        maxIOB: Decimal = 30,
        loopInsulinRequired: Decimal? = nil,
        recentCarbs: Decimal = 0
    ) -> CalculationInput {
        CalculationInput(
            carbs: carbs,
            currentBG: currentBG,
            deltaBG: deltaBG,
            target: target,
            isf: isf,
            carbRatio: carbRatio,
            iob: iob,
            cob: cob,
            useFattyMealCorrectionFactor: false,
            fattyMealFactor: 0.7,
            useSuperBolus: false,
            sweetMealFactor: 1,
            basal: 1,
            fraction: 1,
            maxBolus: 20,
            maxIOB: maxIOB,
            maxCOB: 120,
            minPredBG: 100,
            lastLoopDate: Date(),
            loopInsulinRequired: loopInsulinRequired,
            recentCarbs: recentCarbs
        )
    }

    @Test("Setting is off by default, also in saved settings without it") func testDefaultOff() throws {
        let saved = try JSONDecoder().decode(TrioSettings.self, from: Data("{}".utf8))
        #expect(saved.limitOlderCarbsBolus == false)
    }

    @Test("Slow meal: adding carbs doses the new carbs plus the loop's insulin required") func testSlowMeal() async {
        // 100 g slow meal with 6 U up front. An hour later: 85 g COB, 5 U IOB, BG 160 rising 10.
        // A 10 g drink is added. The loop says 1.2 U more is needed. Max IOB 10.
        func input(loopInsulinRequired: Decimal?) -> CalculationInput {
            makeInput(
                carbs: 10, currentBG: 160, deltaBG: 10, iob: 5, cob: 85,
                maxIOB: 10, loopInsulinRequired: loopInsulinRequired
            )
        }

        // Off: (85 + 10) / 10 + 1.0 correction + 0.2 trend - 5 IOB = 5.7 U, cut to 5 U by Max IOB
        let off = await calculator.calculateInsulin(input: input(loopInsulinRequired: nil))
        #expect(off.insulinCalculated == apsManager.roundBolus(amount: 5))

        // On: 10 / 10 = 1 U for the drink + 1.2 U for the meal already in progress = 2.2 U
        let on = await calculator.calculateInsulin(input: input(loopInsulinRequired: Decimal(string: "1.2")))
        #expect(on.wholeCalc == off.wholeCalc, "The Full Bolus card still shows the plain sum")
        #expect(on.loopLimitedCalc == Decimal(string: "2.2"))
        #expect(on.insulinCalculated == apsManager.roundBolus(amount: 2.2))
    }

    @Test("Glucose below target: older carbs are ignored") func testBelowTarget() async {
        // 93 g COB left from a large meal hours ago, BG 70 falling 6, target 100, 3 U IOB, CR 4.2.
        func input(carbs: Decimal, cob: Int16, loopInsulinRequired: Decimal?) -> CalculationInput {
            makeInput(
                carbs: carbs, currentBG: 70, deltaBG: -6, target: 100, isf: 45, carbRatio: 4.2,
                iob: 3, cob: cob, loopInsulinRequired: loopInsulinRequired
            )
        }

        // No new carbs. Off: about 18 U for the old COB. On: nothing.
        let off = await calculator.calculateInsulin(input: input(carbs: 0, cob: 93, loopInsulinRequired: nil))
        let on = await calculator.calculateInsulin(input: input(carbs: 0, cob: 93, loopInsulinRequired: 0))
        #expect(off.insulinCalculated > 10)
        #expect(on.insulinCalculated == 0)

        // 10 g of new (e.g. rescue) carbs: same full bolus as with no COB at all, so IOB still counts.
        let newCarbs = await calculator.calculateInsulin(input: input(carbs: 10, cob: 93, loopInsulinRequired: 0))
        let noCob = await calculator.calculateInsulin(input: input(carbs: 10, cob: 0, loopInsulinRequired: nil))
        let difference = (newCarbs.loopLimitedCalc ?? 99) - noCob.wholeCalc
        #expect(abs(difference) < 0.0001)
        #expect(newCarbs.insulinCalculated == 0)
    }

    @Test("A correction is not limited below what it would be without COB") func testCorrectionKept() async {
        // BG 250, target 100, ISF 50: 3 U correction. 5 g COB left. The loop only asks for 1 U.
        let result = await calculator.calculateInsulin(
            input: makeInput(currentBG: 250, target: 100, cob: 5, loopInsulinRequired: 1)
        )
        #expect(result.wholeCalc == 3.5)
        #expect(result.loopLimitedCalc == 3)
    }

    @Test("Carbs logged in the last 30 minutes are not limited") func testRecentCarbs() async {
        // 60 g logged 10 minutes ago without a bolus: 6 U, even though the loop only asks for 2 U.
        let result = await calculator.calculateInsulin(
            input: makeInput(cob: 60, loopInsulinRequired: 2, recentCarbs: 60)
        )
        #expect(result.loopLimitedCalc == nil)
        #expect(result.insulinCalculated == apsManager.roundBolus(amount: 6))
    }

    @Test(
        "The setting never raises a recommendation",
        arguments: [Decimal(60), 110, 220], [Decimal(0), 1, 8]
    ) func testNeverRaises(currentBG: Decimal, loopInsulinRequired: Decimal) async {
        for cob: Int16 in [0, 20, 90] {
            for carbs: Decimal in [0, 15, 60] {
                for iob: Decimal in [-1, 0, 4, 12] {
                    let off = await calculator.calculateInsulin(
                        input: makeInput(carbs: carbs, currentBG: currentBG, deltaBG: 4, iob: iob, cob: cob)
                    )
                    let on = await calculator.calculateInsulin(
                        input: makeInput(
                            carbs: carbs, currentBG: currentBG, deltaBG: 4, iob: iob, cob: cob,
                            loopInsulinRequired: loopInsulinRequired
                        )
                    )
                    #expect(on.insulinCalculated <= off.insulinCalculated, "COB \(cob), carbs \(carbs), IOB \(iob)")
                }
            }
        }
    }
}

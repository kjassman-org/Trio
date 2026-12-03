import Foundation

extension TrioRemoteControl {
    static let remoteMealNote = "📡"

    /// Rejection message for the values of a `meal` command, or nil when they may be stored.
    ///
    /// At least one of carbs, fat and protein must be given; none may be negative or above its maximum. A meal time
    /// must lie within the window `edit_meal` accepts (`validateMealAge`): no more than one day back, 12 hours ahead.
    static func validateMealInput(
        carbs: Int?,
        fat: Int?,
        protein: Int?,
        scheduledTime: TimeInterval?,
        maxCarbs: Decimal,
        maxFat: Decimal,
        maxProtein: Decimal,
        now: Date = Date()
    ) -> String? {
        guard carbs != nil || fat != nil || protein != nil else {
            return "Command rejected: meal data is incomplete or invalid."
        }
        guard (carbs ?? 0) >= 0, (fat ?? 0) >= 0, (protein ?? 0) >= 0 else {
            return "Command rejected: meal amounts cannot be negative."
        }
        if let carbs, Decimal(carbs) > maxCarbs {
            return "Command rejected: carbs amount (\(carbs)g) exceeds the maximum allowed (\(maxCarbs)g)."
        }
        if let fat, Decimal(fat) > maxFat {
            return "Command rejected: fat amount (\(fat)g) exceeds the maximum allowed (\(maxFat)g)."
        }
        if let protein, Decimal(protein) > maxProtein {
            return "Command rejected: protein amount (\(protein)g) exceeds the maximum allowed (\(maxProtein)g)."
        }
        if let scheduledTime {
            return validateMealAge(Date(timeIntervalSince1970: scheduledTime), now: now, label: "meal time")
        }
        return nil
    }

    func handleMealCommand(_ payload: CommandPayload) async throws {
        let settings = await TrioApp.resolver.resolve(SettingsManager.self)?.settings
        if let rejection = Self.validateMealInput(
            carbs: payload.carbs,
            fat: payload.fat,
            protein: payload.protein,
            scheduledTime: payload.scheduledTime,
            maxCarbs: settings?.maxCarbs ?? Decimal(0),
            maxFat: settings?.maxFat ?? Decimal(0),
            maxProtein: settings?.maxProtein ?? Decimal(0)
        ) {
            await logError(rejection, payload: payload)
            return
        }

        let carbsDecimal = payload.carbs.map { Decimal($0) }
        let fatDecimal = payload.fat.map { Decimal($0) }
        let proteinDecimal = payload.protein.map { Decimal($0) }

        if let bolusAmount = payload.bolusAmount, let rejection = bolusLimitRejection(bolusAmount: bolusAmount) {
            await logError(rejection, payload: payload)
            return
        }

        if let rejection = try await treatmentGuardRejection(
            for: payload,
            bolusAmount: payload.bolusAmount,
            checkCarbs: true
        ) {
            await logError(rejection, payload: payload)
            return
        }

        let actualDate = payload.scheduledTime.map { Date(timeIntervalSince1970: $0) }

        let mealEntry = CarbsEntry(
            id: UUID().uuidString, createdAt: Date(), actualDate: actualDate,
            carbs: carbsDecimal ?? 0, fat: fatDecimal ?? 0, protein: proteinDecimal ?? 0,
            note: Self.remoteMealNote, enteredBy: CarbsEntry.local, isFPU: false,
            fpuID: fatDecimal ?? 0 > 0 || proteinDecimal ?? 0 > 0 ? UUID().uuidString : nil
        )

        try await carbsStorage.storeCarbs([mealEntry], areFetchedFromRemote: false)

        if let bolusAmount = payload.bolusAmount {
            await enactRemoteBolus(payload, bolusAmount: bolusAmount, carbsStored: true)
            return
        }

        await logSuccess(
            "Remote command processed successfully. \(payload.humanReadableDescription())",
            payload: payload,
            customNotificationMessage: "Meal logged"
        )
    }
}

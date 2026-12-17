import SwiftUI
import Swinject

extension BolusCalculatorConfig {
    struct RootView: BaseView {
        let resolver: Resolver

        @StateObject var state = StateModel()

        @State private var shouldDisplayHint: Bool = false
        @State var hintDetent = PresentationDetent.large
        @State var selectedVerboseHint: AnyView?
        @State var hintLabel: String?
        @State private var decimalPlaceholder: Decimal = 0.0
        @State private var booleanPlaceholder: Bool = false

        @Environment(\.colorScheme) var colorScheme
        @Environment(AppState.self) var appState

        var body: some View {
            List {
                SettingInputSection(
                    decimalValue: $decimalPlaceholder,
                    booleanValue: $state.displayPresets,
                    shouldDisplayHint: $shouldDisplayHint,
                    selectedVerboseHint: Binding(
                        get: { selectedVerboseHint },
                        set: {
                            selectedVerboseHint = $0.map { AnyView($0) }
                            hintLabel = String(localized: "Display Meal Presets")
                        }
                    ),
                    units: state.units,
                    type: .boolean,
                    label: String(localized: "Display Meal Presets"),
                    miniHint: String(localized: "Allow the creation of saved, preset meals."),
                    verboseHint: VStack(alignment: .leading, spacing: 10) {
                        Text("Default: ON").bold()
                        Text("Enabling this feature allows you to create and save preset meals.")
                    }
                )

                SettingInputSection(
                    decimalValue: $state.overrideFactor,
                    booleanValue: $booleanPlaceholder,
                    shouldDisplayHint: $shouldDisplayHint,
                    selectedVerboseHint: Binding(
                        get: { selectedVerboseHint },
                        set: {
                            selectedVerboseHint = $0.map { AnyView($0) }
                            hintLabel = String(localized: "Recommended Bolus Percentage")
                        }
                    ),
                    units: state.units,
                    type: .decimal("overrideFactor"),
                    label: String(localized: "Recommended Bolus Percentage"),
                    miniHint: String(localized: "Percentage of bolus suggested in bolus calculator."),
                    verboseHint:
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Default: 80%").bold()
                        Text(
                            "Recommended Bolus Percentage is a safety feature built into Trio. Trio first calculates an insulin required value, which is the full dosage. That dosage is then multiplied by your Recommended Bolus Percentage to display your suggested insulin dose in the bolus calculator."
                        )
                        Text(
                            "Because Trio utilizes SMBs and UAM SMBs to help you reach your target glucose and other AID systems do not bolus for COB the same way Trio does, this is initially set to below the full calculated amount (80%). When SMBs and UAM SMBs are enabled, you may find your current CR results in lows and needs to be increased before you increase this setting closer to or at 100%."
                        )
                        Text(
                            "Tip: If you are a new Trio user, it is not advised to set this to 100% until you have verified that your core settings (basal rates, ISF, and CR) do not need adjusting."
                        )
                    },
                    headerText: String(localized: "Calculator Configuration")
                )

                Section {
                    VStack {
                        Picker(String(localized: "Calculator Style"), selection: $state.bolusCalculatorStyle) {
                            ForEach(BolusCalculatorStyle.allCases) { style in
                                Text(style.displayName).tag(style)
                            }
                        }
                        .padding(.top)

                        SettingHintRow(
                            miniHint: String(localized: "Choose how meal boluses are recommended."),
                            shouldDisplayHint: $shouldDisplayHint,
                            selectedVerboseHint: Binding(
                                get: { selectedVerboseHint },
                                set: {
                                    selectedVerboseHint = $0.map { AnyView($0) }
                                    hintLabel = String(localized: "Calculator Style")
                                }
                            ),
                            verboseHint: VStack(alignment: .leading, spacing: 10) {
                                Text("Default: Standard").bold()
                                Text(
                                    "Standard: recommends insulin for the carbs you enter plus carbs on board (COB), adds or subtracts for current glucose and the 15-minute glucose trend, and subtracts insulin on board (IOB)."
                                )
                                Text("Simplified").bold()
                                Text(
                                    "Recommends insulin for the new carbs you enter, divided by your carb ratio. It does not bolus for carbs on board (COB) from earlier entries, even when they are not yet covered by insulin. This is useful for large meals that digest slowly, where the Standard calculator can recommend more insulin for carbs that are still being absorbed."
                                )
                                Text(
                                    "It does not subtract for a falling glucose trend or for insulin on board, so it allows a full meal bolus even when glucose is falling."
                                )
                                Text(
                                    "The main bolus calculator settings still apply: Recommended Bolus Percentage, the Reduced Bolus and Super Bolus options, and Fat and Protein. If Fat and Protein is enabled in Meal Settings, the fat and protein you enter are converted to carb equivalents and included in the bolus at mealtime; the delayed fat/protein carb entries are still logged, so the loop may add more insulin when they come due."
                                )
                                Text(
                                    "Once you enter carbs (or fat and protein, if enabled), the Bolus field is filled in with the recommendation and follows it as you change the meal. You can edit the amount; once you do, it is no longer changed for you. Tap the recommendation to use it again. You can also enter a bolus without logging any carbs."
                                )
                                Text(
                                    "A \"Correction\" option appears in the bolus calculator. Select it to add a correction when glucose is above target by more than insulin on board already covers: (glucose − target) ÷ ISF − IOB. If IOB already covers it, or glucose is at or below target, nothing is added. It never subtracts from the meal dose."
                                )
                                Text(
                                    "The safety limits still apply: no recommendation when glucose or forecasted glucose is very low or the loop is stale, and never more than Max Bolus or Max IOB allows. Because insulin on board is not subtracted, back-to-back meal boluses add up."
                                )
                            },
                            label: String(localized: "Calculator Style")
                        )
                    }
                }
                .settingsSearchTarget(label: String(localized: "Calculator Style"))

                SettingInputSection(
                    decimalValue: $state.fattyMealFactor,
                    booleanValue: $state.fattyMeals,
                    shouldDisplayHint: $shouldDisplayHint,
                    selectedVerboseHint: Binding(
                        get: { selectedVerboseHint },
                        set: {
                            selectedVerboseHint = $0.map { AnyView($0) }
                            hintLabel = String(localized: "Reduced Bolus")
                        }
                    ),
                    units: state.units,
                    type: .conditionalDecimal("fattyMealFactor"),
                    label: String(localized: "Enable Reduced Bolus Option"),
                    conditionalLabel: String(localized: "Reduced Bolus Percentage"),
                    miniHint: String(localized: "Add and set a bolus option for meals that absorb slowly."),
                    verboseHint:
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Default: OFF").bold()
                        Text("Default Percent: 70%").bold()
                        Text("Do not enable this feature until you have optimized your CR (carb ratio) setting.").bold()
                        Text(
                            "Enabling this setting adds a \"Reduced Bolus\" option to the bolus calculator. Once this feature is enabled, a percentage setting will appear for you to select."
                        )
                        Text(
                            "When \"Reduced Bolus\" is selected in the bolus calculator, the recommended bolus will be multiplied by the \"Reduced Bolus Percentage\" as well as the \"Recommended Bolus Percentage\"."
                        )
                        Text(
                            "If you have a \"Recommended Bolus Percentage\" of 80%, and a \"Reduced Bolus Percentage\" of 70%, your recommended bolus will be multiplied by: (80 × 70) / 100 = 56%."
                        )
                        Text(
                            "This is useful for slow-absorbing meals where high fat, protein, or fiber can delay carb absorption and cause a slower rise in blood sugar, so a reduced bolus helps match insulin to the delayed effect."
                        )
                    }
                )

                SettingInputSection(
                    decimalValue: $state.sweetMealFactor,
                    booleanValue: $state.sweetMeals,
                    shouldDisplayHint: $shouldDisplayHint,
                    selectedVerboseHint: Binding(
                        get: { selectedVerboseHint },
                        set: {
                            selectedVerboseHint = $0.map { AnyView($0) }
                            hintLabel = String(localized: "Super Bolus")
                        }
                    ),
                    units: state.units,
                    type: .conditionalDecimal("sweetMealFactor"),
                    label: String(localized: "Enable Super Bolus Option"),
                    conditionalLabel: String(localized: "Super Bolus Percentage"),
                    miniHint: String(localized: "Add and set a bolus option for meals that absorb quickly."),
                    verboseHint:
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Default: OFF").bold()
                        Text("Default Percent: 100%").bold()
                        Text("Do not enable this feature until you have optimized your CR (carb ratio) setting.").bold()
                        Text(
                            "Enabling this setting adds a \"Super Bolus\" option to the bolus calculator. Once this feature is enabled, a percentage setting will appear for you to select."
                        )
                        Text(
                            "When \"Super Bolus\" is selected in the bolus calculator, your current basal rate multiplied by \"Super Bolus Percentage\" will be added to your bolus recommendation."
                        )
                        Text(
                            "If your current basal rate is 0.8 U/hr and \"Super Bolus Percentage\" is set to 200%: 0.8 × (200 / 100) = 1.6 units will be added to your bolus recommendation."
                        )
                        Text("This could be useful for fast absorbing meals like sugary cereal.")
                    }
                )

                SettingInputSection(
                    decimalValue: $decimalPlaceholder,
                    booleanValue: $state.confirmBolusWhenVeryLowGlucose,
                    shouldDisplayHint: $shouldDisplayHint,
                    selectedVerboseHint: Binding(
                        get: { selectedVerboseHint },
                        set: {
                            selectedVerboseHint = $0.map { AnyView($0) }
                            hintLabel = String(localized: "Very Low Glucose Bolus Warning")
                        }
                    ),
                    units: state.units,
                    type: .boolean,
                    label: String(localized: "Very Low Glucose Warning"),
                    miniHint: String(
                        localized: "Warning when bolusing with a very low or forecasted very low glucose."
                    ),
                    verboseHint: VStack(alignment: .leading, spacing: 10) {
                        Text("Default: OFF").bold()
                        Text(
                            "Triggers a confirmation dialog if you attempt to bolus when glucose is < \(54.formatted(for: state.units)) \(state.units.rawValue)."
                        )
                        Text(
                            "Also triggered when the lowest forecasted glucose (minPredBG) is < \(54.formatted(for: state.units)) \(state.units.rawValue)."
                        )
                        Text(
                            "Note: The forecast used for this warning does not include carbs or insulin that have been logged but not yet effective."
                        )
                    }
                )

                Section {
                    VStack {
                        HStack {
                            Toggle(isOn: $state.mealTimeReminderEnabled) {
                                Text("Enable Meal-Time Reminder Option")
                            }
                        }.padding(.top)

                        SettingHintRow(
                            miniHint: String(
                                localized: "Set a lead time between bolusing and eating, with an alarm when it is time to eat."
                            ),
                            shouldDisplayHint: $shouldDisplayHint,
                            selectedVerboseHint: Binding(
                                get: { selectedVerboseHint },
                                set: {
                                    selectedVerboseHint = $0.map { AnyView($0) }
                                    hintLabel = String(localized: "Meal-Time Reminder")
                                }
                            ),
                            verboseHint: VStack(alignment: .leading, spacing: 10) {
                                Text("Default: OFF").bold()
                                Text(
                                    "Enabling this option adds a \"Remind Me to Eat\" row to the bolus calculator. When enabled for a meal, it lets you set a timer based on your configured presets."
                                )
                                Text(
                                    "Set how many minutes before eating you want to bolus. The reminder starts off for each meal. Once the bolus is confirmed, an alarm counts down until it is time to eat."
                                )
                            },
                            label: String(localized: "Enable Meal-Time Reminder Option")
                        )
                    }
                } header: {
                    Text("Meal-Time Reminder")
                }
                .settingsSearchTarget(label: String(localized: "Enable Meal-Time Reminder Option"))

                if state.mealTimeReminderEnabled {
                    Section {
                        ForEach($state.mealTimeReminderPresets, id: \.self) { $preset in
                            // Presets are deduplicated on save, so matching by value (rather than
                            // a captured array index, which can go stale mid swipe-to-delete
                            // animation and crash) is safe.
                            let position = (state.mealTimeReminderPresets.firstIndex(of: preset) ?? 0) + 1
                            PickerSettingRow(
                                label: String(
                                    localized: "Preset \(position)",
                                    comment: "Numbered meal-time reminder preset button"
                                ),
                                decimalValue: $preset,
                                setting: PickerSettingsProvider.shared.settings.mealTimeReminderPreset,
                                units: state.units
                            )
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                if state.mealTimeReminderPresets.count > 1 {
                                    Button(role: .destructive) {
                                        state.mealTimeReminderPresets.removeAll { $0 == preset }
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                    .tint(.red)
                                }
                            }
                        }

                        let presetLimitReached = state.mealTimeReminderPresets.count >= TrioSettings.mealTimeReminderPresetLimit
                        Button {
                            let next = min((state.mealTimeReminderPresets.max() ?? 5) + 5, 60)
                            guard !state.mealTimeReminderPresets.contains(next) else { return }
                            state.mealTimeReminderPresets.append(next)
                        } label: {
                            Label("Add Preset", systemImage: "plus.circle.fill")
                        }
                        .disabled(presetLimitReached)
                        .foregroundStyle(presetLimitReached ? Color.secondary : Color.accentColor)
                    } footer: {
                        Text("Quick buttons for the reminder lead time. Add up to 3 presets, swipe to delete.")
                    }
                    .listRowBackground(Color.chart)
                }
            }
            .listSectionSpacing(sectionSpacing)
            .sheet(isPresented: $shouldDisplayHint) {
                SettingInputHintView(
                    hintDetent: $hintDetent,
                    shouldDisplayHint: $shouldDisplayHint,
                    hintLabel: hintLabel ?? "",
                    hintText: selectedVerboseHint ?? AnyView(EmptyView()),
                    sheetTitle: String(localized: "Help", comment: "Help sheet title")
                )
            }
            .scrollContentBackground(.hidden).background(appState.trioBackgroundColor(for: colorScheme))
            .onAppear(perform: configureView)
            .navigationBarTitle("Bolus Calculator")
            .navigationBarTitleDisplayMode(.automatic)
            .settingsHighlightScroll()
        }
    }
}

import SwiftUI

struct CheckInSheet: View {
    @Environment(Store.self) private var store

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "sunrise.fill")
                .font(.system(size: 56))
                .foregroundStyle(.orange)
            Text("Morning check-in")
                .font(.title.bold())
            Text("Any shin, arch or heel ache that's still there this morning?\n\nGeneral muscle tiredness doesn't count.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button {
                store.checkIn(sore: false)
            } label: {
                Text("Feeling fine").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            Button {
                store.checkIn(sore: true)
            } label: {
                Text("Still sore").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
        .padding(24)
        .presentationDetents([.medium])
    }
}

struct LogBoutSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    /// Set when adjusting a walk Health spotted, to start from its length and time.
    var suggestion: WalkSuggestion?

    @State private var minutes = 20
    @State private var endedAt = Date.now

    var body: some View {
        NavigationStack {
            Form {
                Stepper("\(minutes) min", value: $minutes, in: 1...240, step: 5)
                DatePicker("Ended at", selection: $endedAt, in: ...Date.now,
                           displayedComponents: [.date, .hourAndMinute])
            }
            .navigationTitle("Log a walk")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.logBout(minutes: minutes, endingAt: endedAt)
                        if let suggestion { store.markAnswered(suggestion) }
                        dismiss()
                    }
                }
            }
            .onAppear {
                guard let suggestion else { return }
                minutes = suggestion.minutes
                endedAt = suggestion.interval.end
            }
        }
        .presentationDetents([.medium])
    }
}

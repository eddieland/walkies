import SwiftUI

struct TodayView: View {
    @Environment(Store.self) private var store
    @Environment(Health.self) private var health
    @Environment(\.scenePhase) private var scenePhase

    @State private var showingLog = false
    /// Refreshed when the app comes to the foreground, so the check-in appears on a new day.
    @State private var foregroundedAt = Date.now

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                content(now: context.date)
            }
            .navigationTitle("WalkQuest")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Log a bout", systemImage: "plus") { showingLog = true }
                }
            }
            .sheet(isPresented: $showingLog) { LogBoutSheet() }
        }
        .sheet(isPresented: checkInBinding) {
            CheckInSheet().interactiveDismissDisabled()
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active else { return }
            foregroundedAt = .now
            store.startIfFirstLaunch()
            Task { await health.refresh() }
        }
    }

    private var checkInBinding: Binding<Bool> {
        Binding(get: { store.needsCheckIn(now: foregroundedAt) }, set: { _ in })
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        if let today = store.todayRecord(now: now) {
            List {
                Section {
                    VStack(spacing: 20) {
                        header(today)
                        ProgressRing(minutes: store.minutesToday(now: now), target: today.plan.totalMinutes)
                        boutButton(now: now)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical)
                }
                .listRowBackground(Color.clear)

                Section {
                    stats(now: now)
                } footer: {
                    Text("Ring and watch step counts run low on a treadmill desk. Your bout minutes are what count.")
                }

                Section("Today's bouts") {
                    if today.bouts.isEmpty {
                        Text("None yet").foregroundStyle(.secondary)
                    }
                    ForEach(today.bouts.sorted { $0.start > $1.start }) { bout in
                        BoutRow(bout: bout, fullBoutMinutes: today.plan.boutMinutes)
                            .swipeActions {
                                Button("Delete", role: .destructive) { store.deleteBout(id: bout.id) }
                            }
                    }
                }
            }
        } else {
            ContentUnavailableView(
                "Morning check-in",
                systemImage: "sunrise",
                description: Text("Answer one question to set today's target.")
            )
        }
    }

    private func header(_ today: DayRecord) -> some View {
        VStack(spacing: 4) {
            Text(today.planDay <= Plan.days.count
                 ? "Day \(today.planDay) of \(Plan.days.count)"
                 : "Day \(today.planDay)")
                .font(.title2.bold())
            Text("\(today.plan.bouts) × \(today.plan.boutMinutes) min · \(today.plan.speed)")
                .foregroundStyle(.secondary)
            if let note = today.plan.note {
                Text(note).font(.footnote).foregroundStyle(.secondary)
            }
            if let previous = store.previousRecord(before: today), previous.planDay == today.planDay {
                Text(today.soreAtCheckIn == true
                     ? "Repeating this day because you were sore."
                     : "Repeating this day to lock it in.")
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }
        }
        .multilineTextAlignment(.center)
    }

    @ViewBuilder
    private func boutButton(now: Date) -> some View {
        if let start = store.state.activeBoutStart {
            let elapsed = Duration.seconds(max(0, now.timeIntervalSince(start)))
            Button {
                store.stopBout()
            } label: {
                Label("Stop · \(elapsed.formatted(.time(pattern: .minuteSecond)))", systemImage: "stop.fill")
                    .monospacedDigit()
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .controlSize(.large)
        } else {
            Button {
                store.startBout()
            } label: {
                Label("Start bout", systemImage: "figure.walk")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
    }

    private func stats(now: Date) -> some View {
        let xp = store.totalXP
        let intoLevel = xp % Progression.xpPerLevel
        return HStack {
            StatTile(value: "\(store.level)", label: "Level")
            StatTile(value: "\(intoLevel)/\(Progression.xpPerLevel)", label: "XP")
            StatTile(value: "\(store.streak(now: now))", label: "Streak")
            StatTile(value: health.stepsToday.map { $0.formatted() } ?? "—", label: "Steps")
        }
    }
}

struct ProgressRing: View {
    let minutes: Double
    let target: Int

    private var progress: Double {
        target > 0 ? min(minutes / Double(target), 1) : 0
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.2), lineWidth: 18)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(progress >= Progression.targetTolerance ? Color.green : Color.accentColor,
                        style: StrokeStyle(lineWidth: 18, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut, value: progress)
            VStack(spacing: 2) {
                Text("\(Int(minutes))")
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("of \(target) min")
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 200, height: 200)
    }
}

struct StatTile: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value).font(.headline).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct BoutRow: View {
    let bout: Bout
    let fullBoutMinutes: Int

    var body: some View {
        HStack {
            Text(bout.start, format: .dateTime.hour().minute())
            Spacer()
            Text("\(Int(bout.minutes)) min").monospacedDigit()
            if bout.minutes >= Double(fullBoutMinutes) * Progression.targetTolerance {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            }
        }
    }
}

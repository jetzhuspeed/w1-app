import SwiftUI

struct CalendarView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) var colorScheme
    @State private var tab: Tab = .all
    @State private var month: Date = CalendarView.startOfMonth(Date())

    enum Tab { case all, marked }

    private var colors: EditorColors { EditorColors.resolve(for: colorScheme) }
    private var calendar: Calendar { Calendar.current }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                tabButton("All", tab: .all)
                tabButton("Marked", tab: .marked)
                Spacer()
            }

            if tab == .all {
                monthGrid
            } else {
                markedList
            }
        }
        .padding(16)
        .frame(width: 340)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(nsColor: colors.background))
                .shadow(color: .black.opacity(0.28), radius: 18, y: 6)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
        )
    }

    private func tabButton(_ label: String, tab target: Tab) -> some View {
        Button {
            tab = target
        } label: {
            Text(label)
                .font(.system(size: 12, weight: tab == target ? .semibold : .regular))
                .foregroundStyle(tab == target ? .primary : .secondary)
                .padding(.bottom, 3)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(Color(nsColor: colors.text).opacity(tab == target ? 0.7 : 0))
                        .frame(height: 1.5)
                }
        }
        .buttonStyle(.plain)
    }

    private var monthGrid: some View {
        VStack(spacing: 10) {
            HStack {
                Button { shiftMonth(-1) } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                Spacer()
                Text(month.formatted(.dateTime.year().month(.wide)))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.primary)
                Spacer()
                Button { shiftMonth(1) } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 0) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 4) {
                ForEach(Array(dayCells().enumerated()), id: \.offset) { _, cell in
                    dayCell(cell)
                }
            }
        }
    }

    private var markedList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                if appState.markedPages.isEmpty {
                    Text("No marked pages")
                        .font(.system(size: 12))
                        .foregroundStyle(.tertiary)
                        .padding(.vertical, 12)
                }
                ForEach(appState.markedPages, id: \.url) { page in
                    Button {
                        appState.openPage(date: page.date)
                    } label: {
                        Text(Self.displayDate(page.date))
                            .font(.system(size: 13))
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(Color.primary.opacity(0.05))
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxHeight: 300)
    }

    private func dayCell(_ date: Date?) -> some View {
        Group {
            if let date {
                let key = PageMetadataStore.dateString(from: date)
                let entry = appState.pagesByDate[key]
                let isToday = calendar.isDateInToday(date)
                let enabled = isToday || (entry?.hasContent ?? false)
                Button {
                    appState.openPage(date: key)
                } label: {
                    VStack(spacing: 3) {
                        Text("\(calendar.component(.day, from: date))")
                            .font(.system(size: 12, weight: isToday ? .bold : .regular))
                            .foregroundStyle(enabled ? .primary : .tertiary)
                            .opacity(enabled ? 1 : 0.45)
                            .frame(width: 24, height: 24)
                            .background(
                                Circle().fill(Color.primary.opacity(isToday ? 0.10 : 0))
                            )
                        Circle()
                            .fill(Color(nsColor: colors.text).opacity(entry?.marked == true ? 0.85 : 0))
                            .frame(width: 3.5, height: 3.5)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!enabled)
            } else {
                Color.clear.frame(height: 31)
            }
        }
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    private func dayCells() -> [Date?] {
        guard let interval = calendar.dateInterval(of: .month, for: month) else { return [] }
        let weekday = calendar.component(.weekday, from: interval.start)
        let leading = (weekday - calendar.firstWeekday + 7) % 7
        var cells: [Date?] = Array(repeating: nil, count: leading)
        let days = calendar.range(of: .day, in: .month, for: month)?.count ?? 30
        for offset in 0..<days {
            cells.append(calendar.date(byAdding: .day, value: offset, to: interval.start))
        }
        return cells
    }

    private func shiftMonth(_ delta: Int) {
        if let next = calendar.date(byAdding: .month, value: delta, to: month) {
            month = next
        }
    }

    static func startOfMonth(_ date: Date) -> Date {
        Calendar.current.dateInterval(of: .month, for: date)?.start ?? date
    }

    static func displayDate(_ key: String) -> String {
        guard let date = PageMetadataStore.date(from: key) else { return key }
        return date.formatted(.dateTime.year().month(.abbreviated).day())
    }
}
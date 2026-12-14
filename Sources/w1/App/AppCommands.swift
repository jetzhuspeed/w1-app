import SwiftUI

struct ViewMenuCommands: View {
    @ObservedObject var state = AppState.shared

    var body: some View {
        Button("Open Calendar") {
            state.toggleCalendar()
        }
        .keyboardShortcut("j", modifiers: .command)

        Button {
            state.toggleMark()
        } label: {
            HStack {
                if state.markedCurrent {
                    Image(systemName: "checkmark")
                }
                Text("Mark Page")
            }
        }
        .keyboardShortcut("m", modifiers: [.shift, .command])

        Divider()

        Button("Previous Page") {
            state.previousPage()
        }
        .keyboardShortcut(.leftArrow, modifiers: [.control, .command])

        Button("Next Page") {
            state.nextPage()
        }
        .keyboardShortcut(.rightArrow, modifiers: [.control, .command])

        Button("Go to Today") {
            state.openToday()
        }
        .keyboardShortcut(.upArrow, modifiers: [.control, .command])
    }
}
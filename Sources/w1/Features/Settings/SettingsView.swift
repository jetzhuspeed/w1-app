import AppKit
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @State private var language = AppLanguage.stored

    var body: some View {
        Form {
            Picker("Language", selection: $language) {
                ForEach(AppLanguage.allCases) { lang in
                    Text(lang.label).tag(lang)
                }
            }
            .onChange(of: language) { _, newValue in newValue.apply() }

            if language != AppLanguage.running {
                HStack {
                    Text("Restart to apply")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Restart Now") { AppRelauncher.restart() }
                }
            }

            Picker("Appearance", selection: Binding(
                get: { appState.appearance },
                set: { appState.setAppearance($0) }
            )) {
                ForEach(AppearanceMode.allCases) { mode in
                    Text(LocalizedStringKey(mode.label)).tag(mode)
                }
            }

            Picker("Text Size", selection: Binding(
                get: { appState.textSize },
                set: { appState.setTextSize($0) }
            )) {
                ForEach([17, 19, 21, 23], id: \.self) { size in
                    Text(LocalizedStringKey(Self.sizeLabel(size))).tag(size)
                }
            }

            Picker("Line Spacing", selection: Binding(
                get: { appState.lineSpacingPreset },
                set: { appState.setLineSpacing($0) }
            )) {
                ForEach(LineSpacingPreset.allCases) { preset in
                    Text(LocalizedStringKey(preset.label)).tag(preset)
                }
            }

            Picker("Day starts at", selection: Binding(
                get: { appState.dayStartHour },
                set: { appState.setDayStartHour($0) }
            )) {
                ForEach(0..<24, id: \.self) { hour in
                    Text(String(format: "%02d:00", hour)).tag(hour)
                }
            }

            LabeledContent("Writing Folder") {
                VStack(alignment: .trailing, spacing: 6) {
                    Text(appState.store.folderURL.path)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    HStack {
                        Button("Reveal in Finder") {
                            NSWorkspace.shared.activateFileViewerSelecting([appState.store.folderURL])
                        }
                        Button("Change…") { chooseFolder() }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
    }

    static func sizeLabel(_ size: Int) -> String {
        switch size {
        case 17: return "Small"
        case 19: return "Default"
        case 21: return "Large"
        case 23: return "Extra Large"
        default: return "\(size) pt"
        }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = NSLocalizedString("Choose", comment: "")
        panel.message = NSLocalizedString("Choose the folder where w.1 keeps your writing.", comment: "")
        if panel.runModal() == .OK, let url = panel.url {
            appState.changeWritingFolder(to: url)
        }
    }
}
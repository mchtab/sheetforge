import SwiftUI
import SheetForgeCore

/// Clean Mode panel for data cleaning with preview workflow
public struct CleanModePanel: View {
    @ObservedObject var document: SpreadsheetDocument
    @Binding var isPresented: Bool

    @State private var selectedRules: Set<String> = ["trim_whitespace"]
    @State private var preview: CleaningPreview?
    @State private var isProcessing = false

    private let engine = CleaningEngine()
    private let availableRules: [any CleaningRule]

    public init(document: SpreadsheetDocument, isPresented: Binding<Bool>) {
        self.document = document
        self._isPresented = isPresented
        self.availableRules = CleaningEngine().availableRules()
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            headerView

            Divider()

            HStack(spacing: 0) {
                // Rules selection
                rulesSelectionView
                    .frame(width: 240)

                Divider()

                // Preview area
                previewAreaView
            }

            Divider()

            // Footer with actions
            footerView
        }
        .frame(width: 700, height: 450)
        .background(Color(NSColor.windowBackgroundColor))
    }

    private var headerView: some View {
        HStack {
            Image(systemName: "wand.and.stars")
                .foregroundColor(.accentColor)
            Text("Clean Mode")
                .font(.headline)
            Spacer()
            Button(action: { isPresented = false }) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding()
    }

    private var rulesSelectionView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Cleaning Rules")
                .font(.subheadline)
                .foregroundColor(.secondary)

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(availableRules, id: \.id) { rule in
                        RuleToggleRow(
                            rule: rule,
                            isSelected: selectedRules.contains(rule.id),
                            onToggle: { isSelected in
                                if isSelected {
                                    selectedRules.insert(rule.id)
                                } else {
                                    selectedRules.remove(rule.id)
                                }
                                preview = nil
                            }
                        )
                    }
                }
            }

            Spacer()

            Button("Select All") {
                selectedRules = Set(availableRules.map { $0.id })
                preview = nil
            }
            .buttonStyle(.link)

            Button("Clear All") {
                selectedRules.removeAll()
                preview = nil
            }
            .buttonStyle(.link)
        }
        .padding()
    }

    private var previewAreaView: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Preview")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                Spacer()

                if let preview = preview {
                    Text("\(preview.affectedCells) changes in \(preview.affectedRows) rows")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            if isProcessing {
                VStack {
                    Spacer()
                    ProgressView()
                        .progressViewStyle(.circular)
                    Text("Analyzing...")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else if let preview = preview {
                if preview.changes.isEmpty {
                    VStack {
                        Spacer()
                        Image(systemName: "checkmark.circle")
                            .font(.largeTitle)
                            .foregroundColor(.green)
                        Text("No changes needed")
                            .font(.headline)
                        Text("Your data is already clean based on the selected rules.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    List(preview.changes) { change in
                        PreviewChangeRow(change: change)
                    }
                }
            } else {
                VStack {
                    Spacer()
                    Image(systemName: "eye")
                        .font(.largeTitle)
                        .foregroundColor(.secondary)
                    Text("Click Preview to see changes")
                        .font(.headline)
                        .foregroundColor(.secondary)
                    Text("Select the cleaning rules you want to apply,\nthen click Preview to see what will change.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding()
    }

    private var footerView: some View {
        HStack {
            Button("Cancel") {
                isPresented = false
            }
            .keyboardShortcut(.escape)

            Spacer()

            Button("Preview") {
                generatePreview()
            }
            .disabled(selectedRules.isEmpty)

            Button("Apply") {
                applyChanges()
            }
            .disabled(preview?.changes.isEmpty ?? true)
            .keyboardShortcut(.return)
        }
        .padding()
    }

    private func generatePreview() {
        guard let sheet = document.activeSheet else { return }

        isProcessing = true

        let rules = availableRules.filter { selectedRules.contains($0.id) }

        // Use selection range if available, otherwise whole sheet
        let range: RangeAddress?
        if let selRange = document.selection.range,
           !document.selection.isSingleCell {
            range = selRange
        } else {
            range = nil
        }

        // Run on background thread
        DispatchQueue.global(qos: .userInitiated).async {
            let result = engine.preview(rules: rules, on: sheet, range: range)

            DispatchQueue.main.async {
                self.preview = result
                self.isProcessing = false
            }
        }
    }

    private func applyChanges() {
        guard let preview = preview, !preview.changes.isEmpty else { return }

        engine.apply(
            preview: preview,
            to: document.workbook,
            sheetIndex: document.activeSheetIndex,
            history: document.opHistory
        )

        document.recalculate()
        document.objectWillChange.send()

        self.preview = nil
        isPresented = false
    }
}

struct RuleToggleRow: View {
    let rule: any CleaningRule
    let isSelected: Bool
    let onToggle: (Bool) -> Void

    var body: some View {
        HStack {
            Toggle("", isOn: Binding(
                get: { isSelected },
                set: { onToggle($0) }
            ))
            .toggleStyle(.checkbox)
            .labelsHidden()

            VStack(alignment: .leading, spacing: 2) {
                Text(rule.name)
                    .font(.system(size: 12, weight: .medium))
                Text(rule.description)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            onToggle(!isSelected)
        }
    }
}

struct PreviewChangeRow: View {
    let change: CellChange

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(change.address.description)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundColor(.accentColor)

                Text(change.ruleName)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.1))
                    .cornerRadius(4)
            }

            HStack(spacing: 8) {
                Text(change.oldValue.isEmpty ? "(empty)" : change.oldValue)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.red)
                    .strikethrough()
                    .lineLimit(1)

                Image(systemName: "arrow.right")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)

                Text(change.newValue.isEmpty ? "(empty)" : change.newValue)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.green)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 4)
    }
}

import SwiftUI

struct TomorrowView: View {
    @ObservedObject var store: DayStore
    @State private var editor: Editor?
    @EnvironmentObject private var auth: AuthViewModel

    var body: some View {
        NavigationStack {
            Group {
                if store.isLoading {
                    ProgressView()
                } else if store.sortedInbox.isEmpty {
                    ContentUnavailableView(
                        "明日の置き場",
                        systemImage: "tray",
                        description: Text("夜のうちに、明日やることを置いておく")
                    )
                } else {
                    List {
                        ForEach(store.sortedInbox) { item in
                            Button {
                                editor = Editor(item: item)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.title)
                                        .foregroundStyle(.primary)
                                    if !item.note.isEmpty {
                                        Text(item.note)
                                            .font(.footnote)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                        }
                        .onDelete { offsets in
                            Task { await store.deleteInbox(at: offsets) }
                        }
                    }
                }
            }
            .navigationTitle("明日")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 0) {
                        Text("明日")
                            .font(.headline)
                        Text(JST.displayDate(addingDays: 1))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button("サインアウト") {
                        auth.signOut()
                    }
                    .font(.footnote)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        editor = Editor(item: nil)
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("置き場に追加")
                }
            }
            .sheet(item: $editor) { item in
                InboxEditorView(editor: item) { title, note in
                    Task {
                        if let existing = item.item {
                            var updated = existing
                            updated.title = title
                            updated.note = note
                            await store.updateInbox(updated)
                        } else {
                            await store.addInbox(title: title, note: note)
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if let errorMessage = store.errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .padding()
                }
            }
        }
    }
}

struct Editor: Identifiable {
    let id = UUID()
    let item: InboxItem?
}

struct InboxEditorView: View {
    let editor: Editor
    let onSave: (String, String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var note: String

    init(editor: Editor, onSave: @escaping (String, String) -> Void) {
        self.editor = editor
        self.onSave = onSave
        _title = State(initialValue: editor.item?.title ?? "")
        _note = State(initialValue: editor.item?.note ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("やること", text: $title)
                TextField("メモ（任意）", text: $note, axis: .vertical)
                    .lineLimit(3...6)
            }
            .navigationTitle(editor.item == nil ? "追加" : "編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        onSave(trimmed, note.trimmingCharacters(in: .whitespacesAndNewlines))
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

import SwiftUI

struct TodayView: View {
    @ObservedObject var store: DayStore
    @State private var isAdding = false
    @State private var draftTitle = ""

    private var canGenerate: Bool {
        !store.inbox.isEmpty && store.generationStatus != .generated
    }

    private var addsToInbox: Bool {
        store.generationStatus != .generated && store.generationStatus != .skipped
    }

    var body: some View {
        NavigationStack {
            Group {
                if store.isLoading {
                    ProgressView()
                } else if !store.sortedTodos.isEmpty {
                    todoList
                } else {
                    pendingList
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 0) {
                        Text("今日")
                            .font(.headline)
                        Text(JST.displayDate())
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        draftTitle = ""
                        isAdding = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel(addsToInbox ? "置き場に追加" : "今日のTODOを追加")
                }
            }
            .alert(addsToInbox ? "置き場に追加" : "TODOを追加", isPresented: $isAdding) {
                TextField("やること", text: $draftTitle)
                Button("追加") {
                    let title = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !title.isEmpty else { return }
                    Task {
                        if addsToInbox {
                            await store.addInbox(title: title, note: "")
                        } else {
                            await store.addTodo(title: title)
                        }
                    }
                }
                Button("キャンセル", role: .cancel) {}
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

    private var todoList: some View {
        List(store.sortedTodos) { item in
            Button {
                Task { await store.toggleTodo(item) }
            } label: {
                Text(item.title)
                    .strikethrough(item.completed)
                    .foregroundStyle(item.completed ? .secondary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var pendingList: some View {
        List {
            if store.sortedInbox.isEmpty {
                Section {
                    Text("8:00 に作成されます")
                        .foregroundStyle(.secondary)
                }
            } else {
                Section {
                    ForEach(store.sortedInbox) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title)
                            if !item.note.isEmpty {
                                Text(item.note)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: {
                    Text("置き場")
                } footer: {
                    Text("朝 8:00 に TODO へ変換されます")
                }
            }

            if canGenerate {
                Section {
                    Button {
                        Task { await store.generateNow() }
                    } label: {
                        HStack {
                            Text("今すぐ作成")
                            if store.isGenerating {
                                Spacer()
                                ProgressView()
                            }
                        }
                    }
                    .disabled(store.isGenerating)
                }
            }
        }
    }
}

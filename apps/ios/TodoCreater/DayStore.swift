import FirebaseFirestore
import FirebaseFunctions
import Foundation

@MainActor
final class DayStore: ObservableObject {
    @Published var inbox: [InboxItem] = []
    @Published var todos: [TodoItem] = []
    @Published var generationStatus: GenerationStatus?
    @Published var isLoading = true
    @Published var isGenerating = false
    @Published var errorMessage: String?

    let date: String
    private let uid: String
    private var listener: ListenerRegistration?

    init(uid: String, date: String) {
        self.uid = uid
        self.date = date
        listen()
    }

    deinit {
        listener?.remove()
    }

    var sortedTodos: [TodoItem] {
        todos.sorted { lhs, rhs in
            if lhs.completed != rhs.completed {
                return !lhs.completed && rhs.completed
            }
            return lhs.createdAt < rhs.createdAt
        }
    }

    var sortedInbox: [InboxItem] {
        inbox.sorted { $0.createdAt < $1.createdAt }
    }

    func addInbox(title: String, note: String) async {
        var next = inbox
        next.append(InboxItem(title: title, note: note))
        await saveInbox(next)
    }

    func updateInbox(_ item: InboxItem) async {
        var next = inbox
        guard let index = next.firstIndex(where: { $0.id == item.id }) else { return }
        next[index] = item
        await saveInbox(next)
    }

    func deleteInbox(at offsets: IndexSet) async {
        var sorted = sortedInbox
        offsets.sorted(by: >).forEach { sorted.remove(at: $0) }
        await saveInbox(sorted)
    }

    func addTodo(title: String) async {
        var next = todos
        next.append(TodoItem(title: title))
        await saveTodos(next, resetGeneration: false)
    }

    func toggleTodo(_ item: TodoItem) async {
        var next = todos
        guard let index = next.firstIndex(where: { $0.id == item.id }) else { return }
        next[index].completed.toggle()
        await saveTodos(next, resetGeneration: false)
    }

    func generateNow() async {
        isGenerating = true
        defer { isGenerating = false }
        do {
            let functions = Functions.functions(region: "asia-northeast1")
            _ = try await functions.httpsCallable("generateTodosNow").call(["date": date])
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func listen() {
        listener = dayRef.addSnapshotListener { [weak self] snapshot, error in
            Task { @MainActor in
                guard let self else { return }
                self.isLoading = false
                if let error {
                    self.errorMessage = error.localizedDescription
                    return
                }
                let data = snapshot?.data() ?? [:]
                self.inbox = Self.parseInbox(data["inbox"])
                self.todos = Self.parseTodos(data["todos"])
                if let generation = data["generation"] as? [String: Any],
                   let status = generation["status"] as? String {
                    self.generationStatus = GenerationStatus(rawValue: status)
                } else {
                    self.generationStatus = nil
                }
            }
        }
    }

    private var dayRef: DocumentReference {
        Firestore.firestore()
            .collection("users")
            .document(uid)
            .collection("days")
            .document(date)
    }

    private func saveInbox(_ items: [InboxItem]) async {
        do {
            try await dayRef.setData(
                [
                    "date": date,
                    "inbox": items.map(\.firestore),
                    "generation": [
                        "status": GenerationStatus.pending.rawValue,
                    ],
                ],
                merge: true
            )
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func saveTodos(_ items: [TodoItem], resetGeneration: Bool) async {
        var payload: [String: Any] = [
            "date": date,
            "todos": items.map(\.firestore),
        ]
        if resetGeneration {
            payload["generation"] = ["status": GenerationStatus.pending.rawValue]
        }
        do {
            try await dayRef.setData(payload, merge: true)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private static func parseInbox(_ raw: Any?) -> [InboxItem] {
        guard let rows = raw as? [[String: Any]] else { return [] }
        return rows.compactMap(InboxItem.init(dict:))
    }

    private static func parseTodos(_ raw: Any?) -> [TodoItem] {
        guard let rows = raw as? [[String: Any]] else { return [] }
        return rows.compactMap(TodoItem.init(dict:))
    }
}

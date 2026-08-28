import Foundation
import FirebaseFirestore

struct InboxItem: Identifiable, Equatable {
    var id: String
    var title: String
    var note: String
    var createdAt: Date

    init(id: String = UUID().uuidString, title: String, note: String = "", createdAt: Date = Date()) {
        self.id = id
        self.title = title
        self.note = note
        self.createdAt = createdAt
    }

    init?(dict: [String: Any]) {
        guard let id = dict["id"] as? String, let title = dict["title"] as? String else {
            return nil
        }
        self.id = id
        self.title = title
        self.note = dict["note"] as? String ?? ""
        if let timestamp = dict["createdAt"] as? Timestamp {
            self.createdAt = timestamp.dateValue()
        } else {
            self.createdAt = Date()
        }
    }

    var firestore: [String: Any] {
        [
            "id": id,
            "title": title,
            "note": note,
            "createdAt": Timestamp(date: createdAt),
        ]
    }
}

struct TodoItem: Identifiable, Equatable {
    var id: String
    var title: String
    var completed: Bool
    var sourceInboxId: String
    var createdAt: Date

    init(
        id: String = UUID().uuidString,
        title: String,
        completed: Bool = false,
        sourceInboxId: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.completed = completed
        self.sourceInboxId = sourceInboxId
        self.createdAt = createdAt
    }

    init?(dict: [String: Any]) {
        guard let id = dict["id"] as? String, let title = dict["title"] as? String else {
            return nil
        }
        self.id = id
        self.title = title
        self.completed = dict["completed"] as? Bool ?? false
        self.sourceInboxId = dict["sourceInboxId"] as? String ?? ""
        if let timestamp = dict["createdAt"] as? Timestamp {
            self.createdAt = timestamp.dateValue()
        } else {
            self.createdAt = Date()
        }
    }

    var firestore: [String: Any] {
        [
            "id": id,
            "title": title,
            "completed": completed,
            "sourceInboxId": sourceInboxId,
            "createdAt": Timestamp(date: createdAt),
        ]
    }
}

enum GenerationStatus: String {
    case pending
    case generated
    case skipped
}

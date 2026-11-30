//
//  DuplicateMonitorTests.swift
//  Persistence
//

import CoreData
import Foundation
import Testing
@testable import Persistence

/// Time limits throughout: a regression here would otherwise hang rather than fail, since the
/// wait for a merge never ends.
@Suite(.timeLimit(.minutes(1)))
struct DuplicateMonitorTests {
    private let controller: PersistenceController

    init() throws {
        controller = try TestModel.makeController(syncedManagedObjects: [SyncedEntity.self])
    }
}

// MARK: - Survivor

extension DuplicateMonitorTests {
    @Test("Copies of one id reduce to the copy with the lowest uuid")
    func survivorHasTheLowestUUID() async throws {
        let uuids = [UUID(), UUID(), UUID()]

        try await insertCopies(of: SyncedEntity.self, id: "1", uuids: uuids)
        try await waitForMerge(of: "1")

        #expect(try await snapshots(of: "1").map(\.uuid) == [uuids.min()])
    }
}

// MARK: - Winner

extension DuplicateMonitorTests {
    @Test func whenLoserIsNewest_shouldCopyItsTitleOntoTheSurvivor() async throws {
        try await insert(
            [
                CopySeed(uuid: try uuid(1), title: "survivor", lastUserEditDate: date(1)),
                CopySeed(uuid: try uuid(2), title: "loser", lastUserEditDate: date(2))
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await snapshots(of: "1").map(\.title) == ["loser"])
    }

    @Test func whenLoserIsNewest_shouldKeepTheSurvivorsUUID() async throws {
        let survivorUUID = try uuid(1)

        try await insert(
            [
                CopySeed(uuid: survivorUUID, lastUserEditDate: date(1)),
                CopySeed(uuid: try uuid(2), lastUserEditDate: date(2))
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await snapshots(of: "1").map(\.uuid) == [survivorUUID])
    }

    @Test func whenLoserIsNewest_shouldCopyItsLastUserEditDate() async throws {
        try await insert(
            [
                CopySeed(uuid: try uuid(1), lastUserEditDate: date(1)),
                CopySeed(uuid: try uuid(2), lastUserEditDate: date(2))
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await snapshots(of: "1").map(\.lastUserEditDate) == [date(2)])
    }

    @Test func whenSurvivorStampIsNewer_shouldKeepItsTitle() async throws {
        try await insert(
            [
                CopySeed(uuid: try uuid(1), title: "survivor", lastUserEditDate: date(2)),
                CopySeed(uuid: try uuid(2), title: "loser", lastUserEditDate: date(1))
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await snapshots(of: "1").map(\.title) == ["survivor"])
    }

    @Test func whenOnlyLoserIsUnstamped_shouldKeepTheSurvivorsTitle() async throws {
        try await insert(
            [
                CopySeed(uuid: try uuid(1), title: "survivor", lastUserEditDate: date(1)),
                CopySeed(uuid: try uuid(2), title: "loser")
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await snapshots(of: "1").map(\.title) == ["survivor"])
    }

    @Test func whenSurvivorIsUnstamped_whenLoserIsStamped_shouldCopyTheLosersTitle() async throws {
        try await insert(
            [
                CopySeed(uuid: try uuid(1), title: "survivor"),
                CopySeed(uuid: try uuid(2), title: "loser", lastUserEditDate: date(1))
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await snapshots(of: "1").map(\.title) == ["loser"])
    }

    @Test func whenNoCopyIsStamped_shouldKeepTheSurvivorsTitle() async throws {
        try await insert(
            [
                CopySeed(uuid: try uuid(1), title: "survivor"),
                CopySeed(uuid: try uuid(2), title: "loser")
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await snapshots(of: "1").map(\.title) == ["survivor"])
    }

    @Test func whenSurvivorIsUnstamped_whenTwoLosersShareTheNewestStamp_shouldCopyTheLowerUUIDsTitle() async throws {
        try await insert(
            [
                CopySeed(uuid: try uuid(3), title: "higher", lastUserEditDate: date(2)),
                CopySeed(uuid: try uuid(2), title: "lower", lastUserEditDate: date(2)),
                CopySeed(uuid: try uuid(1), title: "survivor")
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await snapshots(of: "1").map(\.title) == ["lower"])
    }

    @Test func whenSurvivorIsUnstamped_whenThreeLosersShareTheNewestStamp_shouldCopyTheLowestUUIDsTitle() async throws {
        try await insert(
            [
                CopySeed(uuid: try uuid(4), title: "highest", lastUserEditDate: date(2)),
                CopySeed(uuid: try uuid(2), title: "lowest", lastUserEditDate: date(2)),
                CopySeed(uuid: try uuid(3), title: "middle", lastUserEditDate: date(2)),
                CopySeed(uuid: try uuid(1), title: "survivor")
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await snapshots(of: "1").map(\.title) == ["lowest"])
    }
}

// MARK: - Relationships

extension DuplicateMonitorTests {
    @Test func whenWinnerHasNoTag_shouldClearTheSurvivorsTag() async throws {
        try await insert(
            [
                CopySeed(uuid: try uuid(1), lastUserEditDate: date(1), tagID: "survivor"),
                CopySeed(uuid: try uuid(2), lastUserEditDate: date(2))
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await snapshots(of: "1").map(\.tagID) == [nil])
    }

    @Test func whenWinnerHasATag_shouldPointTheSurvivorAtIt() async throws {
        try await insert(
            [
                CopySeed(uuid: try uuid(1), lastUserEditDate: date(1)),
                CopySeed(uuid: try uuid(2), lastUserEditDate: date(2), tagID: "loser")
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await snapshots(of: "1").map(\.tagID) == ["loser"])
    }

    @Test func whenWinnersAttachmentReplacesTheSurvivors_shouldDeleteThePreviousAttachment() async throws {
        try await insert(
            [
                CopySeed(uuid: try uuid(1), lastUserEditDate: date(1), attachmentID: "survivor"),
                CopySeed(uuid: try uuid(2), lastUserEditDate: date(2), attachmentID: "loser")
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await countRows(ofEntityNamed: "AttachmentEntity", id: "survivor") == 0)
    }

    @Test func whenWinnerHasAnAttachment_shouldMoveItToTheSurvivor() async throws {
        try await insert(
            [
                CopySeed(uuid: try uuid(1), lastUserEditDate: date(1)),
                CopySeed(uuid: try uuid(2), lastUserEditDate: date(2), attachmentID: "loser")
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await snapshots(of: "1").map(\.attachmentID) == ["loser"])
    }

    @Test func whenWinnersTagReplacesTheSurvivors_shouldKeepThePreviousTag() async throws {
        try await insert(
            [
                CopySeed(uuid: try uuid(1), lastUserEditDate: date(1), tagID: "survivor"),
                CopySeed(uuid: try uuid(2), lastUserEditDate: date(2), tagID: "loser")
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await countRows(ofEntityNamed: "TagEntity", id: "survivor") == 1)
    }

    @Test func whenLosersHaveChildren_shouldMoveEveryChildToTheSurvivor() async throws {
        try await insert(
            [
                CopySeed(uuid: try uuid(1), childIDs: ["survivor"]),
                CopySeed(uuid: try uuid(2), childIDs: ["second-a", "second-b"]),
                CopySeed(uuid: try uuid(3), childIDs: ["third"])
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await snapshots(of: "1").map(\.childIDs) == [["second-a", "second-b", "survivor", "third"]])
    }

    @Test func whenLoserIsNewest_whenBothCopiesHaveChildren_shouldKeepEveryChildOnTheSurvivor() async throws {
        try await insert(
            [
                CopySeed(uuid: try uuid(1), lastUserEditDate: date(1), childIDs: ["survivor"]),
                CopySeed(uuid: try uuid(2), lastUserEditDate: date(2), childIDs: ["loser"])
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await snapshots(of: "1").map(\.childIDs) == [["loser", "survivor"]])
    }

    @Test func whenCopiesShareACascadingGroup_shouldKeepTheGroup() async throws {
        try await insert(
            [
                CopySeed(uuid: try uuid(1), groupID: "shared"),
                CopySeed(uuid: try uuid(2), groupID: "shared")
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await countRows(ofEntityNamed: "GroupEntity", id: "shared") == 1)
    }

    @Test func whenCopiesShareACascadingGroup_shouldKeepTheSurvivor() async throws {
        try await insert(
            [
                CopySeed(uuid: try uuid(1), groupID: "shared"),
                CopySeed(uuid: try uuid(2), groupID: "shared")
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await snapshots(of: "1").map(\.uuid) == [try uuid(1)])
    }

    @Test func whenWinnersGroupReplacesTheSurvivors_shouldKeepThePreviousGroup() async throws {
        try await insert(
            [
                CopySeed(uuid: try uuid(1), lastUserEditDate: date(1), groupID: "survivor"),
                CopySeed(uuid: try uuid(2), lastUserEditDate: date(2), groupID: "loser")
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await countRows(ofEntityNamed: "GroupEntity", id: "survivor") == 1)
    }

    @Test func whenLoserHasCascadingLabels_shouldMoveEveryLabelToTheSurvivor() async throws {
        try await insert(
            [
                CopySeed(uuid: try uuid(1), labelIDs: ["survivor"]),
                CopySeed(uuid: try uuid(2), labelIDs: ["loser"])
            ],
            id: "1"
        )
        try await waitForMerge(of: "1")

        #expect(try await snapshots(of: "1").map(\.labelIDs) == [["loser", "survivor"]])
    }
}

// MARK: - Untouched

extension DuplicateMonitorTests {
    @Test("A group with a copy that has no uuid is left untouched")
    func groupWithoutUUIDIsUntouched() async throws {
        try await insertCopies(of: SyncedEntity.self, id: "withoutUUID", uuids: [UUID(), nil])
        try await insertCopies(of: SyncedEntity.self, id: "withUUID", uuids: [UUID(), UUID()])
        try await waitForMerge(of: "withUUID")

        #expect(try await snapshots(of: "withoutUUID").count == 2)
    }

    @Test("A row with a unique id is left untouched")
    func uniqueRowIsUntouched() async throws {
        try await insertCopies(of: SyncedEntity.self, id: "unique", uuids: [UUID()])
        try await insertCopies(of: SyncedEntity.self, id: "duplicated", uuids: [UUID(), UUID()])
        try await waitForMerge(of: "duplicated")

        let unique = try await snapshots(of: "unique")

        #expect(unique.count == 1)
    }

    @Test("A type not listed in syncedManagedObjects is left untouched")
    func unlistedTypeIsUntouched() async throws {
        try await insertCopies(of: UnlistedSyncedEntity.self, id: "1", uuids: [UUID(), UUID()])
        try await insertCopies(of: SyncedEntity.self, id: "1", uuids: [UUID(), UUID()])
        try await waitForMerge(of: "1")

        #expect(try await countCopies(of: UnlistedSyncedEntity.self, id: "1") == 2)
    }
}

// MARK: - Helpers

extension DuplicateMonitorTests {
    private struct CopySnapshot: Sendable {
        let uuid: UUID?
        let title: String
        let lastUserEditDate: Date?
        let tagID: String?
        let attachmentID: String?
        let childIDs: [String]
        let groupID: String?
        let labelIDs: [String]
    }

    private struct CopySeed: Sendable {
        let uuid: UUID
        var title = ""
        var lastUserEditDate: Date?
        var tagID: String?
        var attachmentID: String?
        var childIDs: [String] = []
        var groupID: String?
        var labelIDs: [String] = []
    }

    private func uuid(_ value: Int) throws -> UUID {
        try #require(UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", value)))
    }

    private func date(_ value: TimeInterval) -> Date {
        Date(timeIntervalSinceReferenceDate: value)
    }

    private func insert(_ seeds: [CopySeed], id: String) async throws {
        try await controller.performInBackground { context in
            var groupsByID: [String: GroupEntity] = [:]

            for seed in seeds {
                let copy = SyncedEntity(context: context)
                copy.id = id
                copy.uuid = seed.uuid
                copy.title = seed.title
                copy.lastUserEditDate = seed.lastUserEditDate

                if let tagID = seed.tagID {
                    let tag = TagEntity(context: context)
                    tag.id = tagID
                    copy.tag = tag
                }

                if let attachmentID = seed.attachmentID {
                    let attachment = AttachmentEntity(context: context)
                    attachment.id = attachmentID
                    copy.attachment = attachment
                }

                for childID in seed.childIDs {
                    let child = ChildEntity(context: context)
                    child.id = childID
                    child.parent = copy
                }

                if let groupID = seed.groupID {
                    let group = groupsByID[groupID] ?? GroupEntity(context: context)
                    group.id = groupID
                    groupsByID[groupID] = group
                    copy.group = group
                }

                for labelID in seed.labelIDs {
                    let label = LabelEntity(context: context)
                    label.id = labelID
                    copy.labels.insert(label)
                }
            }

            try context.saveIfNeeded()
        }
    }

    private func countRows(ofEntityNamed entityName: String, id: String) async throws -> Int {
        try await controller.performInBackground { context in
            let request = NSFetchRequest<NSManagedObject>(entityName: entityName)
            request.predicate = NSPredicate(format: "id == %@", id)
            return try context.count(for: request)
        }
    }

    private func insertCopies<T: SyncedManagedObject>(of managedObjectType: T.Type, id: String, uuids: [UUID?]) async throws {
        try await controller.performInBackground { context in
            for uuid in uuids {
                let copy = NSManagedObject(entity: T.entity(), insertInto: context)
                copy.setValue(id, forKey: "id")
                copy.setValue(uuid, forKey: "uuid")
            }

            try context.saveIfNeeded()
        }
    }

    private func countCopies<T: SyncedManagedObject>(of managedObjectType: T.Type, id: String) async throws -> Int {
        try await controller.performInBackground { context in
            let request = NSFetchRequest<T>()
            request.entity = T.entity()
            request.predicate = NSPredicate(format: "id == %@", id)
            return try context.count(for: request)
        }
    }

    private func snapshots(of id: String) async throws -> [CopySnapshot] {
        try await controller.performInBackground { context in
            let request = NSFetchRequest<SyncedEntity>(entityName: "SyncedEntity")
            request.predicate = NSPredicate(format: "id == %@", id)

            return try context.fetch(request).map { copy in
                CopySnapshot(
                    uuid: copy.uuid,
                    title: copy.title,
                    lastUserEditDate: copy.lastUserEditDate,
                    tagID: copy.tag?.id,
                    attachmentID: copy.attachment?.id,
                    childIDs: copy.children.map(\.id).sorted(),
                    groupID: copy.group?.id,
                    labelIDs: copy.labels.map(\.id).sorted()
                )
            }
        }
    }

    /// The monitor registers its observers in tasks of its own, so the save that creates the
    /// duplicates can land before anything is listening. Each poll saves another unique row to
    /// trigger a run regardless.
    private func waitForMerge(of id: String) async throws {
        while try await countCopies(of: SyncedEntity.self, id: id) > 1 {
            try await insertCopies(of: SyncedEntity.self, id: "nudge-\(UUID())", uuids: [UUID()])
            try await Task.sleep(for: .milliseconds(10))
        }
    }
}

//
//  SyncedEntity.swift
//  Persistence
//

import CoreData
import Foundation
@testable import Persistence

/// Listed in `syncedManagedObjects:`, so its duplicates are merged.
@objc(SyncedEntity)
final class SyncedEntity: NSManagedObject, SyncedManagedObject {
    @NSManaged var id: String
    @NSManaged var uuid: UUID?
    @NSManaged var lastUserEditDate: Date?
    @NSManaged var title: String
    @NSManaged var children: Set<ChildEntity>
    @NSManaged var attachment: AttachmentEntity?
    @NSManaged var tag: TagEntity?
    @NSManaged var group: GroupEntity?
    @NSManaged var labels: Set<LabelEntity>
}

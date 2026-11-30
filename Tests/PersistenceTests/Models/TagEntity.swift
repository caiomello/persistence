//
//  TagEntity.swift
//  Persistence
//

import CoreData
import Foundation

/// The destination of `SyncedEntity.tag`, a to-one relationship that nullifies.
@objc(TagEntity)
final class TagEntity: NSManagedObject {
    @NSManaged var id: String
    @NSManaged var entities: Set<SyncedEntity>
}

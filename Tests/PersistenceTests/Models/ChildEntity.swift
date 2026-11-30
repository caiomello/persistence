//
//  ChildEntity.swift
//  Persistence
//

import CoreData
import Foundation

/// The destination of `SyncedEntity.children`, a to-many relationship.
@objc(ChildEntity)
final class ChildEntity: NSManagedObject {
    @NSManaged var id: String
    @NSManaged var parent: SyncedEntity?
}

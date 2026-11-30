//
//  TagEntity.swift
//  Persistence
//

import CoreData
import Foundation

@objc(TagEntity)
final class TagEntity: NSManagedObject {
    @NSManaged var id: String
    @NSManaged var entities: Set<SyncedEntity>
}

//
//  GroupEntity.swift
//  Persistence
//

import CoreData
import Foundation

@objc(GroupEntity)
final class GroupEntity: NSManagedObject {
    @NSManaged var id: String
    @NSManaged var entities: Set<SyncedEntity>
}

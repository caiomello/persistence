//
//  LabelEntity.swift
//  Persistence
//

import CoreData
import Foundation

@objc(LabelEntity)
final class LabelEntity: NSManagedObject {
    @NSManaged var id: String
    @NSManaged var entities: Set<SyncedEntity>
}

//
//  ChildEntity.swift
//  Persistence
//

import CoreData
import Foundation

@objc(ChildEntity)
final class ChildEntity: NSManagedObject {
    @NSManaged var id: String
    @NSManaged var parent: SyncedEntity?
}

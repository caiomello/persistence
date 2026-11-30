//
//  AttachmentEntity.swift
//  Persistence
//

import CoreData
import Foundation

@objc(AttachmentEntity)
final class AttachmentEntity: NSManagedObject {
    @NSManaged var id: String
    @NSManaged var owner: SyncedEntity?
}

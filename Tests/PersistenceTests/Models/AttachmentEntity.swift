//
//  AttachmentEntity.swift
//  Persistence
//

import CoreData
import Foundation

/// The destination of `SyncedEntity.attachment`, a one-to-one relationship that cascades.
@objc(AttachmentEntity)
final class AttachmentEntity: NSManagedObject {
    @NSManaged var id: String
    @NSManaged var owner: SyncedEntity?
}

//
//  SyncedManagedObject.swift
//  Persistence
//
//  Created by Caio Mello on 17.10.26.
//

import Foundation
import CoreData

/// A managed object synced through CloudKit whose duplicate copies are merged into one.
///
/// Copies arise when the same item is created on two devices before they sync. Copies are grouped
/// by the entity's attribute named `id`. The copy with the lowest `uuid` survives, so every device
/// keeps the same copy. Its attributes and to-one relationships come from the winner: the copy with
/// the newest `lastUserEditDate`, equal dates resolving to the lowest `uuid`. A copy with no
/// `lastUserEditDate` never wins, and when no copy has one the survivor keeps its own attributes and
/// to-one relationships. A to-one destination the survivor gives up is deleted when the relationship
/// cascades. The to-many destinations of every copy move to the survivor, whatever the dates,
/// except across a cascading many-to-many relationship, whose destinations are deleted with the
/// other copies. List conforming types in `PersistenceController`'s `syncedManagedObjects:` to have
/// their duplicates merged.
public protocol SyncedManagedObject: NSManagedObject, SendableMetatype {
    associatedtype Identifier: Hashable

    /// The value shared by every copy of the same item, read from the entity's attribute named `id`.
    var id: Identifier { get }

    /// A value unique to each copy, set when the copy is created. A group in which any copy has no
    /// `uuid` is not merged.
    var uuid: UUID? { get }

    /// When the user last edited this copy, which decides whose state survives a merge.
    ///
    /// Set to `.now` only by user actions, on every row the action writes user state to, whether
    /// or not the value changes. API refreshes and incidental row creation never set it.
    var lastUserEditDate: Date? { get }
}

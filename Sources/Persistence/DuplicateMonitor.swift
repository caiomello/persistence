//
//  DuplicateMonitor.swift
//  Persistence
//
//  Created by Caio Mello on 17.10.26.
//

import Foundation
import CoreData
import OSLog

/// Merges duplicate copies of the listed types whenever any of them changes.
///
/// A run merges every listed type, one at a time, in list order. Changes that arrive during a run
/// collapse into a single follow-up run. A failure stops the run until the next change. The monitor
/// holds the controller strongly and runs for the life of the process.
final class DuplicateMonitor: Sendable {
    private let persistenceController: PersistenceController
    private let syncedManagedObjects: [any SyncedManagedObject.Type]

    private let logger = Logger(subsystem: "Persistence", category: "DuplicateMonitor")

    init(persistenceController: PersistenceController, syncedManagedObjects: [any SyncedManagedObject.Type]) {
        self.persistenceController = persistenceController
        self.syncedManagedObjects = syncedManagedObjects
    }

    /// Starts observing changes to the listed types. Call once.
    func start() {
        let (pendingRuns, continuation) = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))

        for managedObjectType in syncedManagedObjects {
            Task.detached {
                for await _ in self.persistenceController.changes(for: managedObjectType) {
                    continuation.yield()
                }
            }
        }

        Task.detached {
            for await _ in pendingRuns {
                for managedObjectType in self.syncedManagedObjects {
                    do {
                        try await self.mergeDuplicates(of: managedObjectType)
                    } catch {
                        self.logger.error("Failed to merge duplicates of \(managedObjectType): \(error)")
                        break
                    }
                }
            }
        }
    }
}

// MARK: - Merging

extension DuplicateMonitor {
    /// Merges the duplicates of one type in a background context.
    private func mergeDuplicates<T: SyncedManagedObject>(of managedObjectType: T.Type) async throws {
        try await persistenceController.performInBackground { context in
            try self.mergeDuplicates(of: managedObjectType, in: context)
        }
    }

    /// Merges each group of copies sharing an `id` into the copy with the lowest `uuid`, the
    /// survivor, deletes the other copies, and saves.
    ///
    /// A group in which any copy has no `uuid` is skipped. The winner is the copy with the newest
    /// `lastUserEditDate`, equal dates resolving to the lowest `uuid`, or the survivor when no copy
    /// has one. When the winner is not the survivor, every attribute except `uuid` and every to-one
    /// relationship, nil included, is copied from the winner onto the survivor, and a to-one
    /// destination this replaces is deleted when the relationship cascades and its inverse is to-one.
    /// Every other copy then moves its to-many destinations to the survivor and is unlinked from every
    /// to-one destination it shares through a to-many inverse or reaches through a relationship with
    /// no inverse, so deleting it reaches only what it owned alone.
    private func mergeDuplicates<T: SyncedManagedObject>(of managedObjectType: T.Type, in context: NSManagedObjectContext) throws {
        let copiesByID = Dictionary(grouping: try duplicates(of: managedObjectType, in: context), by: \.id)

        for copies in copiesByID.values {
            let copiesWithUUID = copies.compactMap { copy in copy.uuid.map { (uuid: $0, copy: copy) } }

            guard copiesWithUUID.count == copies.count else { continue }

            let copiesInUUIDOrder = copiesWithUUID.sorted { $0.uuid < $1.uuid }.map(\.copy)

            guard let survivor = copiesInUUIDOrder.first else { continue }

            let losers = copiesInUUIDOrder.dropFirst()

            let winner = copiesWithUUID
                .compactMap { entry in
                    entry.copy.lastUserEditDate.map { lastUserEditDate in
                        (uuid: entry.uuid, copy: entry.copy, lastUserEditDate: lastUserEditDate)
                    }
                }
                .min { candidate, other in
                    if candidate.lastUserEditDate != other.lastUserEditDate {
                        return candidate.lastUserEditDate > other.lastUserEditDate
                    }

                    return candidate.uuid < other.uuid
                }?
                .copy ?? survivor

            if winner !== survivor {
                copyState(of: winner, onto: survivor, in: context)
            }

            for loser in losers {
                detach(loser, movingToManyDestinationsTo: survivor)
            }

            for loser in losers {
                context.delete(loser)
            }
        }

        context.processPendingChanges()

        try context.saveIfNeeded()
    }

    private func copyState(of winner: NSManagedObject, onto survivor: NSManagedObject, in context: NSManagedObjectContext) {
        for attributeName in survivor.entity.attributesByName.keys where attributeName != "uuid" {
            survivor.setValue(winner.value(forKey: attributeName), forKey: attributeName)
        }

        for (relationshipName, relationship) in survivor.entity.relationshipsByName where relationship.isToMany == false {
            let previousDestination = survivor.value(forKey: relationshipName) as? NSManagedObject
            let destination = winner.value(forKey: relationshipName) as? NSManagedObject

            survivor.setValue(destination, forKey: relationshipName)

            if let previousDestination,
               previousDestination !== destination,
               relationship.deleteRule == .cascadeDeleteRule,
               relationship.inverseRelationship?.isToMany == false {
                context.delete(previousDestination)
            }
        }
    }

    private func detach(_ loser: NSManagedObject, movingToManyDestinationsTo survivor: NSManagedObject) {
        for (relationshipName, relationship) in loser.entity.relationshipsByName {
            if relationship.isToMany {
                let loserDestinations = loser.mutableSetValue(forKey: relationshipName)
                let destinations = loserDestinations.allObjects

                survivor.mutableSetValue(forKey: relationshipName).addObjects(from: destinations)
                loserDestinations.removeAllObjects()
            } else if relationship.inverseRelationship?.isToMany ?? true {
                loser.setValue(nil, forKey: relationshipName)
            }
        }
    }

    /// Every row whose `id` appears more than once, found with a grouped fetch so unique rows are
    /// never loaded. Rows with no `id` are never returned.
    private func duplicates<T: SyncedManagedObject>(of managedObjectType: T.Type, in context: NSManagedObjectContext) throws -> [T] {
        let copyCount = NSExpressionDescription()
        copyCount.name = "copyCount"
        copyCount.expression = NSExpression(forFunction: "count:", arguments: [NSExpression(forKeyPath: "id")])
        copyCount.expressionResultType = .integer64AttributeType

        let repeatedIDsRequest = NSFetchRequest<NSDictionary>()
        repeatedIDsRequest.entity = managedObjectType.entity()
        repeatedIDsRequest.resultType = .dictionaryResultType
        repeatedIDsRequest.propertiesToFetch = ["id", copyCount]
        repeatedIDsRequest.propertiesToGroupBy = ["id"]
        repeatedIDsRequest.havingPredicate = NSPredicate(format: "%@ > 1", NSExpression(forVariable: "copyCount"))

        let repeatedIDs = try context.fetch(repeatedIDsRequest).compactMap { $0["id"] }

        guard repeatedIDs.isEmpty == false else { return [] }

        let copiesRequest = NSFetchRequest<T>()
        copiesRequest.entity = managedObjectType.entity()
        copiesRequest.predicate = NSPredicate(format: "id IN %@", argumentArray: [repeatedIDs])

        return try context.fetch(copiesRequest)
    }
}

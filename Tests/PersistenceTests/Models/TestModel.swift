//
//  TestModel.swift
//  Persistence
//

import CoreData
import Foundation
@testable import Persistence

enum TestModel {
    static let configurationName = "Test"

    /// One shared instance, deliberately. A managed object model is immutable once in use and
    /// safe to share, and building a fresh one per test would leave several live models all
    /// claiming the `TestEntity` class — which makes `+entity` ambiguous and silently inserts
    /// objects against the wrong entity.
    ///
    /// `nonisolated(unsafe)` because `NSManagedObjectModel` is not `Sendable`. It is built once
    /// here and only ever read afterwards, which is exactly the contract Core Data already
    /// requires of a model once it is attached to a coordinator.
    nonisolated(unsafe) static let model = makeModel()

    /// Built in code rather than loaded from a `.xcdatamodeld`, so the tests carry no resources
    /// and no bundle lookup.
    private static func makeModel() -> NSManagedObjectModel {
        let entity = NSEntityDescription()
        entity.name = "TestEntity"
        entity.managedObjectClassName = "TestEntity"

        let id = NSAttributeDescription()
        id.name = "id"
        id.attributeType = .stringAttributeType
        id.isOptional = false

        // Mandatory and unset on insert, which is how the tests provoke a save failure.
        let name = NSAttributeDescription()
        name.name = "name"
        name.attributeType = .stringAttributeType
        name.isOptional = false

        let sortIndex = NSAttributeDescription()
        sortIndex.name = "sortIndex"
        sortIndex.attributeType = .integer64AttributeType
        sortIndex.isOptional = false
        sortIndex.defaultValue = 0

        entity.properties = [id, name, sortIndex]

        let other = NSEntityDescription()
        other.name = "OtherEntity"
        other.managedObjectClassName = "OtherEntity"

        let otherID = NSAttributeDescription()
        otherID.name = "id"
        otherID.attributeType = .stringAttributeType
        otherID.isOptional = false

        other.properties = [otherID]

        let synced = NSEntityDescription()
        synced.name = "SyncedEntity"
        synced.managedObjectClassName = "SyncedEntity"

        let syncedID = NSAttributeDescription()
        syncedID.name = "id"
        syncedID.attributeType = .stringAttributeType
        syncedID.isOptional = false

        let syncedUUID = NSAttributeDescription()
        syncedUUID.name = "uuid"
        syncedUUID.attributeType = .UUIDAttributeType
        syncedUUID.isOptional = true

        let syncedLastUserEditDate = NSAttributeDescription()
        syncedLastUserEditDate.name = "lastUserEditDate"
        syncedLastUserEditDate.attributeType = .dateAttributeType
        syncedLastUserEditDate.isOptional = true

        let syncedTitle = NSAttributeDescription()
        syncedTitle.name = "title"
        syncedTitle.attributeType = .stringAttributeType
        syncedTitle.isOptional = false
        syncedTitle.defaultValue = ""

        synced.properties = [syncedID, syncedUUID, syncedLastUserEditDate, syncedTitle]

        let unlisted = NSEntityDescription()
        unlisted.name = "UnlistedSyncedEntity"
        unlisted.managedObjectClassName = "UnlistedSyncedEntity"

        let unlistedID = NSAttributeDescription()
        unlistedID.name = "id"
        unlistedID.attributeType = .stringAttributeType
        unlistedID.isOptional = false

        let unlistedUUID = NSAttributeDescription()
        unlistedUUID.name = "uuid"
        unlistedUUID.attributeType = .UUIDAttributeType
        unlistedUUID.isOptional = true

        let unlistedLastUserEditDate = NSAttributeDescription()
        unlistedLastUserEditDate.name = "lastUserEditDate"
        unlistedLastUserEditDate.attributeType = .dateAttributeType
        unlistedLastUserEditDate.isOptional = true

        unlisted.properties = [unlistedID, unlistedUUID, unlistedLastUserEditDate]

        let child = NSEntityDescription()
        child.name = "ChildEntity"
        child.managedObjectClassName = "ChildEntity"

        let childID = NSAttributeDescription()
        childID.name = "id"
        childID.attributeType = .stringAttributeType
        childID.isOptional = false

        let attachment = NSEntityDescription()
        attachment.name = "AttachmentEntity"
        attachment.managedObjectClassName = "AttachmentEntity"

        let attachmentID = NSAttributeDescription()
        attachmentID.name = "id"
        attachmentID.attributeType = .stringAttributeType
        attachmentID.isOptional = false

        let tag = NSEntityDescription()
        tag.name = "TagEntity"
        tag.managedObjectClassName = "TagEntity"

        let tagID = NSAttributeDescription()
        tagID.name = "id"
        tagID.attributeType = .stringAttributeType
        tagID.isOptional = false

        let syncedChildren = NSRelationshipDescription()
        syncedChildren.name = "children"
        syncedChildren.destinationEntity = child
        syncedChildren.minCount = 0
        syncedChildren.maxCount = 0
        syncedChildren.deleteRule = .cascadeDeleteRule

        let childParent = NSRelationshipDescription()
        childParent.name = "parent"
        childParent.destinationEntity = synced
        childParent.minCount = 0
        childParent.maxCount = 1
        childParent.deleteRule = .nullifyDeleteRule

        syncedChildren.inverseRelationship = childParent
        childParent.inverseRelationship = syncedChildren

        let syncedAttachment = NSRelationshipDescription()
        syncedAttachment.name = "attachment"
        syncedAttachment.destinationEntity = attachment
        syncedAttachment.minCount = 0
        syncedAttachment.maxCount = 1
        syncedAttachment.deleteRule = .cascadeDeleteRule

        let attachmentOwner = NSRelationshipDescription()
        attachmentOwner.name = "owner"
        attachmentOwner.destinationEntity = synced
        attachmentOwner.minCount = 0
        attachmentOwner.maxCount = 1
        attachmentOwner.deleteRule = .nullifyDeleteRule

        syncedAttachment.inverseRelationship = attachmentOwner
        attachmentOwner.inverseRelationship = syncedAttachment

        let syncedTag = NSRelationshipDescription()
        syncedTag.name = "tag"
        syncedTag.destinationEntity = tag
        syncedTag.minCount = 0
        syncedTag.maxCount = 1
        syncedTag.deleteRule = .nullifyDeleteRule

        let tagEntities = NSRelationshipDescription()
        tagEntities.name = "entities"
        tagEntities.destinationEntity = synced
        tagEntities.minCount = 0
        tagEntities.maxCount = 0
        tagEntities.deleteRule = .nullifyDeleteRule

        syncedTag.inverseRelationship = tagEntities
        tagEntities.inverseRelationship = syncedTag

        let group = NSEntityDescription()
        group.name = "GroupEntity"
        group.managedObjectClassName = "GroupEntity"

        let groupID = NSAttributeDescription()
        groupID.name = "id"
        groupID.attributeType = .stringAttributeType
        groupID.isOptional = false

        let syncedGroup = NSRelationshipDescription()
        syncedGroup.name = "group"
        syncedGroup.destinationEntity = group
        syncedGroup.minCount = 0
        syncedGroup.maxCount = 1
        syncedGroup.deleteRule = .cascadeDeleteRule

        let groupEntities = NSRelationshipDescription()
        groupEntities.name = "entities"
        groupEntities.destinationEntity = synced
        groupEntities.minCount = 0
        groupEntities.maxCount = 0
        groupEntities.deleteRule = .cascadeDeleteRule

        syncedGroup.inverseRelationship = groupEntities
        groupEntities.inverseRelationship = syncedGroup

        let label = NSEntityDescription()
        label.name = "LabelEntity"
        label.managedObjectClassName = "LabelEntity"

        let labelID = NSAttributeDescription()
        labelID.name = "id"
        labelID.attributeType = .stringAttributeType
        labelID.isOptional = false

        let syncedLabels = NSRelationshipDescription()
        syncedLabels.name = "labels"
        syncedLabels.destinationEntity = label
        syncedLabels.minCount = 0
        syncedLabels.maxCount = 0
        syncedLabels.deleteRule = .cascadeDeleteRule

        let labelEntities = NSRelationshipDescription()
        labelEntities.name = "entities"
        labelEntities.destinationEntity = synced
        labelEntities.minCount = 0
        labelEntities.maxCount = 0
        labelEntities.deleteRule = .nullifyDeleteRule

        syncedLabels.inverseRelationship = labelEntities
        labelEntities.inverseRelationship = syncedLabels

        synced.properties += [syncedChildren, syncedAttachment, syncedTag, syncedGroup, syncedLabels]
        child.properties = [childID, childParent]
        attachment.properties = [attachmentID, attachmentOwner]
        tag.properties = [tagID, tagEntities]
        group.properties = [groupID, groupEntities]
        label.properties = [labelID, labelEntities]

        let entities = [entity, other, synced, unlisted, child, attachment, tag, group, label]

        let model = NSManagedObjectModel()
        model.entities = entities
        model.setEntities(entities, forConfigurationName: configurationName)

        return model
    }

    /// A controller backed by the shared model and a fresh in-memory store.
    static func makeController(syncedManagedObjects: [any SyncedManagedObject.Type] = []) throws -> PersistenceController {
        try PersistenceController(
            modelName: "Test",
            managedObjectModel: model,
            stores: [.inMemory(modelConfiguration: configurationName)],
            syncedManagedObjects: syncedManagedObjects
        )
    }

    /// A fresh in-memory container per call, so suites running in parallel never share state.
    static func makeContainer() throws -> NSPersistentContainer {
        let container = NSPersistentContainer(name: "Test", managedObjectModel: model)

        let description = NSPersistentStoreDescription()
        description.type = NSInMemoryStoreType
        description.shouldAddStoreAsynchronously = false
        container.persistentStoreDescriptions = [description]

        var loadError: (any Error)?
        container.loadPersistentStores { _, error in loadError = error }
        if let loadError { throw loadError }

        return container
    }
}

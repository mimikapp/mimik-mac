import CoreData

@testable import Replcat

final class InMemoryCoreDataStack {
  let container: NSPersistentContainer

  init() throws {
    container = NSPersistentContainer(name: "AppModels")
    try container.persistentStoreCoordinator.addPersistentStore(
      ofType: NSInMemoryStoreType,
      configurationName: nil,
      at: nil
    )
  }

  func makeContext() -> NSManagedObjectContext {
    let context = container.newBackgroundContext()
    context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    context.undoManager = nil
    return context
  }
}

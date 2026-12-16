//
//  WorkspaceController.swift
//  Replcat
//
//  Created by Mohammad Fayaz on 23/05/25.
//

import CoreData
import Foundation

class DataController : ObservableObject {
  static let shared = DataController()
  
  let container = NSPersistentContainer(name: "AppModels")
  
  init() {
    container.loadPersistentStores { description, error in
      if let error = error {
        print("Core Data failed to load: \(error.localizedDescription)")
      }
    }
  }
  
  var viewContext: NSManagedObjectContext {
    let context = container.viewContext
    context.automaticallyMergesChangesFromParent = true
    context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    return context
  }

  func makeBackgroundContext() -> NSManagedObjectContext {
    let context = container.newBackgroundContext()
    context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    context.undoManager = nil
    return context
  }
}

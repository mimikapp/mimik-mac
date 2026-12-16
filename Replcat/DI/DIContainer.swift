//
//  DIContainer.swift
//  Replcat
//
//  Created by Mohammad Fayaz on 09/06/25.
//

import FactoryKit
import CoreData

extension Container {
  var managedObjectContext: Factory<NSManagedObjectContext> {
    self { DataController.shared.viewContext }
  }

  var homeViewModel: Factory<HomeViewModel> {
    self { HomeViewModel(workspacesRepo: self.workspaceRepository()) }
      .scope(.shared)
  }
}


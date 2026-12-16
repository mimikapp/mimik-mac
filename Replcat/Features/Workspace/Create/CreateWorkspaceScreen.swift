//
//  CreateWorkspace.swift
//  Replcat
//
//  Created by Mohammad Fayaz on 10/06/25.
//

import SwiftUI
import FactoryKit

struct CreateWorkspaceScreen: View {
  @EnvironmentObject private var router: AppNavigationRouter
  
  @Injected(\.createWorkspaceViewModel)
  private var viewModel: CreateWorkspaceVM
  
  var body: some View {
    VStack {
      CreateWorkspaceForm()
    }
    .background(.white)
    .navigationTitle("New Workspace")
    .toolbar {
      BackNavButton {
        router.pop()
      }
    }
    .onChange(of: viewModel.viewEvents) { _, newEvent in
      guard let eventData = newEvent.data else { return }
      
      switch eventData {
        case .created(let id):
          router.push(to: .workspace(.detail(id: id)), replace: true)
      }
    }
  }
}

//#Preview {
//  CreateWorkspaceScreen()
//}

//
//  CreateWorkspaceForm.swift
//  Replcat
//
//  Created by Mohammad Fayaz on 11/08/25.
//

import SwiftUI
import FactoryKit

struct CreateWorkspaceForm: View {
  @Injected(\.createWorkspaceViewModel)
  var viewModel: CreateWorkspaceVM
  
  var body: some View {
    @Bindable var vm = viewModel
    
    VStack {
      Form {
        Section {
          AppTextField(
            label: "Name",
            value: $vm.name,
            error: $vm.nameError
          ).padding(.bottom, 8)
          
          AppTextEditor(
            label: "Description",
            value: $vm.description,
            error: $vm.descriptionError,
            height: 100
          )
        }
        
        FilledButton(text: "Save", width: .infinity) {
          viewModel.saveWorkspace()
        }
        .padding(.top, 16)
      }
      Spacer()
    }
    .padding()
  }
}

#Preview {
  CreateWorkspaceForm()
}

//
//  WorkspaceTranslationsScreen.swift
//  Replcat
//
//  Created by Fayaz Mohammad on 14/10/25.
//

import SwiftUI
import CoreData
import FactoryKit

struct WSTranslationsScreen: View {
  var data: WorkspaceDTO

  /// Scoped to this tab, not the app-wide router - see TranslationsNavigator
  /// for why: pushing nested groups through the global router would replace
  /// the whole WorkspaceDetailScreen, including its sidebar.
  @State private var navigator = TranslationsNavigator()

  @Injected(\.trlsnScreenViewModel)
  var viewModel: WSTranslationsViewModel

  @Injected(\.importAppTranslationsUsecase)
  private var importUsecase: ImportAppTranslationsUsecase

  var body: some View {
    @Bindable var navigator = navigator

    Group {
      if let review = navigator.importReview {
        AppTranslationImportReviewView(
          store: review.store,
          isApplying: navigator.isApplyingImport,
          onCancel: {
            navigator.importReview = nil
          },
          onImport: { plan in
            applyImportedTranslations(plan)
          }
        )
      } else {
        if let topRoute = navigator.path.last {
          WorkspaceTranslationsNavigationView(route: topRoute)
            .id(topRoute)
        } else {
          ViewStateUIBuilder(state: viewModel.groups) {
            ProgressView()
          } forError: { error in
            Text(error)
          } forData: { allGroups in
            return TrslnGroupDetailView(
              workspaceId: data.id,
              currentGroup: allGroups.0,
              parentGroups: [],
            )
          } forNoData: {
            Text("No groups, please add a group")
          }
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .transition(.asymmetric(
      insertion: .move(edge: .trailing).combined(with: .opacity),
      removal: .move(edge: .leading).combined(with: .opacity)
    ))
    .animation(.easeInOut(duration: 0.25), value: navigator.path.count)
    .onAppear {
      viewModel.fetchGroups(workspaceId: data.id)
    }
    .environment(navigator)
  }

  private func applyImportedTranslations(_ plan: AppTranslationImportPlan) {
    navigator.isApplyingImport = true
    Task {
      do {
        _ = try await importUsecase.apply(plan)
        await MainActor.run {
          navigator.isApplyingImport = false
          navigator.importReview = nil
          navigator.contentRefreshToken &+= 1
          viewModel.fetchGroups(workspaceId: data.id)
        }
      } catch {
        await MainActor.run {
          navigator.isApplyingImport = false
        }
      }
    }
  }
}

#Preview {
  //  WorkspaceTranslationsScreen(id: UUID())
}

//
//  ReplcatRootView.swift
//  Replcat
//

import SwiftUI

struct ReplcatRootView: View {
  @EnvironmentObject var router: AppNavigationRouter
  @State private var termsAccepted = ReplcatTermsPreferences.hasAcceptedCurrentTerms

  var body: some View {
    Group {
      if termsAccepted {
        AppNavigationView()
          .replcatIssueReporting()
      } else {
        TermsOfUseScreen {
          termsAccepted = true
        }
      }
    }
  }
}
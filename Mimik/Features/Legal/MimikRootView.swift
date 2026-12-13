//
//  MimikRootView.swift
//  Mimik
//

import SwiftUI

struct MimikRootView: View {
  @EnvironmentObject var router: AppNavigationRouter
  @State private var termsAccepted = MimikTermsPreferences.hasAcceptedCurrentTerms

  var body: some View {
    Group {
      if termsAccepted {
        AppNavigationView()
          .mimikIssueReporting()
      } else {
        TermsOfUseScreen {
          termsAccepted = true
        }
      }
    }
  }
}
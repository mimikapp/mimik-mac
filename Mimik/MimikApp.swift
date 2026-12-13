//
//  MimikApp.swift
//  Mimik
//
//  Created by Mohammad Fayaz on 16/03/25.
//

import SwiftUI
import SwiftData

@main
struct MimikApp: App {

  @NSApplicationDelegateAdaptor(MimikAppDelegate.self) private var appDelegate

  @StateObject private var controller = DataController()
  @StateObject var navRouter = AppNavigationRouter()

  var body: some Scene {
    Window("Mimik", id: "main") {
      AppNavigationView()
        .environmentObject(navRouter)
        .mimikIssueReporting()
    }
    .commands {
      CommandGroup(replacing: .newItem) { }

      CommandGroup(after: .help) {
        Button("Report an Issue…") {
          NotificationCenter.default.post(name: .mimikOpenReportIssueSheet, object: nil)
        }
      }
    }

    Settings {
      TabView {
        TranslationAISettingsView()
          .tabItem {
            Label("Translation AI", systemImage: "sparkles")
          }

        MimikAboutSettingsView()
          .tabItem {
            Label("About", systemImage: "info.circle")
          }
      }
      .frame(minWidth: 500, minHeight: 420)
    }
  }
}

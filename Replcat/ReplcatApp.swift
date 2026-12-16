//
//  ReplcatApp.swift
//  Replcat
//
//  Created by Mohammad Fayaz on 16/03/25.
//

import SwiftUI
import SwiftData

@main
struct ReplcatApp: App {

  @NSApplicationDelegateAdaptor(ReplcatAppDelegate.self) private var appDelegate

  @StateObject var navRouter = AppNavigationRouter()

  var body: some Scene {
    Window("Replcat", id: "main") {
      ReplcatRootView()
        .environmentObject(navRouter)
    }
    .commands {
      CommandGroup(replacing: .newItem) { }

      CommandGroup(after: .help) {
        Button("Report an Issue…") {
          NotificationCenter.default.post(name: .replcatOpenReportIssueSheet, object: nil)
        }
      }
    }

    Settings {
      TabView {
        TranslationAISettingsView()
          .tabItem {
            Label("Translation AI", systemImage: "sparkles")
          }

        ReplcatAboutSettingsView()
          .tabItem {
            Label("About", systemImage: "info.circle")
          }
      }
      .frame(minWidth: 500, minHeight: 420)
    }
  }
}

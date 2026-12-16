//
//  SplashScreen.swift
//  Replcat
//
//  Created by Mohammad Fayaz on 07/09/25.
//

import SwiftUI

struct SplashScreen: View {
  @EnvironmentObject var router: AppNavigationRouter
  
  var body: some View {
    HStack {
      Spacer()
      VStack {
        Spacer()
        Image(Assets.Images.logo)
          .resizable()
          .interpolation(.high)
          .scaledToFit()
          .frame(width: 150, height: 150)
          .background(Color.white)
        
        Text(Constants.appName)
          .font(.title)
          .bold()
          .padding(.top, Padding.sm)
        
        ProgressView() // Default spinner
          .progressViewStyle(CircularProgressViewStyle())
          .scaleEffect(0.75)
          .padding(.top, Padding.sm)
          .padding(.bottom, Padding.sm)
        
        Spacer()
      }
      Spacer()
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.white)
    .ignoresSafeArea()
    .onAppear {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
//      DispatchQueue.main.async {
        // navigate to home
        router.setRoot(to: .home)
      }
    }
  }
}

#Preview {
  SplashScreen()
}

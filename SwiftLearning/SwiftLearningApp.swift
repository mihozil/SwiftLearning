//
//  SwiftLearningApp.swift
//  SwiftLearning
//
//  Created by Minh Nguyen's Mac on 3/28/26.
//

import SwiftUI

@main
struct SwiftLearningApp: App {
    var worker : WorkModule = WorkModule()
    var body: some Scene {
        WindowGroup {
            ContentView(worker: worker)
                .onAppear {
                    worker.startWork()
                }
                .onDisappear {
                    
                }
        }
    }
}
